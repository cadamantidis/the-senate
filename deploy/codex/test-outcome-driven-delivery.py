#!/usr/bin/env python3
"""Synthetic host boundary tests. No model, external state, auth or live receipts."""
from __future__ import annotations
import copy
import hashlib
import importlib.util
import json
import multiprocessing
import os
from pathlib import Path
import pickle
import tempfile
import time
import sys
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
BASE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('outcome_guarded_runtime', BASE / 'guarded_runtime.py')
g = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = g
spec.loader.exec_module(g)
gs = g.goal_state
FIXTURES = BASE / 'fixtures/outcome-driven-delivery'


def template(name):
    return json.loads((FIXTURES / name).read_text())


def write_private(path, value):
    raw = value if isinstance(value, bytes) else json.dumps(value).encode()
    path.write_bytes(raw)
    path.chmod(0o600)
    return hashlib.sha256(raw).hexdigest()


def provision(area, ceiling=6):
    root = area / 'repo'
    root.mkdir()
    private = area / 'private'
    private.mkdir(mode=0o700)
    authorization = private / 'authorization.txt'
    acceptance = private / 'acceptance.txt'
    ad = write_private(authorization, b'synthetic authorization only')
    cd = write_private(acceptance, b'synthetic acceptance only')
    write_private(private / 'lock', b'')
    state = template('goal.template.json')
    state.update(project_root=str(root), attempt_ceiling=ceiling,
                 started_at=gs.stamp(time.time() - 60), deadline_at=gs.stamp(time.time() + 120))
    state['authorization'] = dict(reference=str(authorization), provenance_sha256=ad)
    state['acceptance'] = dict(reference=str(acceptance), sha256=cd)
    state['policy_sha256'] = gs.policy_digest(state)
    path = private / 'state.json'
    write_private(path, state)
    return root, path, state


def crash_process(path, root, expected):
    goal = gs.Goal(path, 'fixture-goal', expected, root)
    goal.reserve('original', None, 'architect')
    os._exit(19)  # Synthetic crash after durable reserve and before any model RPC.


def reserve_process(path, root, expected, attempt, barrier, results):
    goal = gs.Goal(path, 'fixture-goal', expected, root)
    try:
        barrier.wait(timeout=10)
        try:
            goal.reserve(attempt, 'original', 'coder', task_id=attempt)
            results.put('reserved')
        except ValueError:
            results.put('denied')
    finally:
        goal.close()


class Process:
    def poll(self):
        return None


class RPC:
    def __init__(self):
        self.cwd = '/synthetic/inert'
        self.proc = Process()
        self.failure = None
        self.handler = lambda value: None
        self.calls, self.sent = [], []
        self.serial = 0
        self.on_turn = None

    def call(self, method, params, **kwargs):
        self.calls.append((method, params))
        if method == 'thread/start':
            self.serial += 1
            return dict(model='fixture-model', modelProvider='openai', approvalPolicy='never',
                        sandbox=dict(type='readOnly', networkAccess=False), cwd=self.cwd,
                        thread=dict(id='thread-' + str(self.serial)))
        if method == 'mcpServerStatus/list':
            return dict(data=[], nextCursor=None)
        if method == 'turn/start':
            self.serial += 1
            turn = 'turn-' + str(self.serial)
            self.handler(dict(method='turn/started', params=dict(threadId=params['threadId'], turn=dict(id=turn))))
            if self.on_turn:
                self.on_turn(params['threadId'], turn)
            self.handler(dict(method='turn/completed',
                              params=dict(threadId=params['threadId'], turn=dict(id=turn, status='completed'))))
            return dict(turn=dict(id=turn))
        return {}

    def send(self, message):
        self.sent.append(message)

    def close(self):
        pass


class GoalFixture(unittest.TestCase):
    def setUp(self):
        scratch = BASE.parents[1] / '.scratch'
        scratch.mkdir(exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(prefix='senate-outcome-synthetic-', dir=scratch)
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name).resolve()
        self.root, self.path, self.state = provision(self.area)
        self.goal = self.open()
        self.addCleanup(self.goal.close)

    def open(self):
        return gs.Goal(self.path, self.state['goal_id'], self.state['policy_sha256'], self.root)

    def saved(self):
        return json.loads(self.path.read_text())

class GoalTests(GoalFixture):
    def test_restart_renamed_task_cap_replay_uncertain_and_single_use(self):
        first = self.goal.reserve('original', None, 'architect')
        self.assertEqual(self.goal.consume(first), 'original')
        with self.assertRaises(ValueError):
            self.goal.consume(first)
        with self.assertRaises(TypeError):
            pickle.dumps(first)
        with self.assertRaises(ValueError):
            self.goal.reserve('original', None, 'architect')
        with self.assertRaises(ValueError):
            self.goal.reserve('bad-parent', None, 'coder')
        for index in range(1, 6):
            other = self.open()
            try:
                other.reserve('attempt-' + str(index), 'original', 'coder', 'renamed-' + str(index))
            finally:
                other.close()
        other = self.open()
        try:
            with self.assertRaisesRegex(ValueError, 'ceiling'):
                other.reserve('exhausted', 'original', 'foreman')
        finally:
            other.close()
        self.assertEqual(len(self.saved()['attempts']), 6)
        self.assertTrue(all(a['terminal'] is None for a in self.saved()['attempts']))

    def test_crashed_launch_remains_spent_and_cannot_replay(self):
        process = multiprocessing.get_context('spawn').Process(target=crash_process,
            args=(str(self.path), str(self.root), self.state['policy_sha256']))
        process.start()
        try:
            process.join(timeout=10)
            self.assertEqual(process.exitcode, 19)
            self.assertEqual(len(self.saved()['attempts']), 1)
            with self.assertRaisesRegex(ValueError, 'replay'):
                self.goal.reserve('original', None, 'architect')
            self.goal.reserve('recovery', 'original', 'foreman')
            self.assertEqual(len(self.saved()['attempts']), 2)
        finally:
            if process.is_alive():
                process.terminate()
                process.join(timeout=5)

    def test_cross_process_last_slot_is_atomic(self):
        for index in range(5):
            self.goal.reserve('original' if index == 0 else 'prior-' + str(index),
                              None if index == 0 else 'original', 'architect')
        ctx = multiprocessing.get_context('spawn')
        barrier, results = ctx.Barrier(3), ctx.Queue()
        processes = [ctx.Process(target=reserve_process,
                                args=(str(self.path), str(self.root), self.state['policy_sha256'],
                                      'concurrent-' + str(i), barrier, results)) for i in range(3)]
        try:
            for process in processes:
                process.start()
            outcomes = [results.get(timeout=20) for _ in processes]
            for process in processes:
                process.join(timeout=10)
                self.assertEqual(process.exitcode, 0)
            self.assertEqual(outcomes.count('reserved'), 1)
            self.assertEqual(outcomes.count('denied'), 2)
            self.assertEqual(len(self.saved()['attempts']), 6)
        finally:
            for process in processes:
                if process.is_alive():
                    process.terminate()
                    process.join(timeout=5)
            results.close()

    def test_policy_tamper_extension_duplicate_json_and_private_storage_fail_closed(self):
        original = self.path.read_bytes()
        for change in (dict(attempt_ceiling=99), dict(deadline_at=gs.stamp(time.time() + 999)),
                       dict(extension='prose approval'), dict(schema=True),
                       dict(goal_id='renamed-goal')):
            bad = copy.deepcopy(self.state)
            bad.update(change)
            write_private(self.path, bad)
            with self.assertRaises(ValueError):
                self.open()
            self.assertEqual(self.saved()['attempts'], [])
        write_private(self.path, b'{"schema":1,"schema":1}')
        with self.assertRaises(ValueError):
            self.open()
        write_private(self.path, original)
        self.path.chmod(0o644)
        with self.assertRaises(ValueError):
            self.open()
        self.path.chmod(0o600)
        (self.path.parent / 'authorization.txt').write_text('altered operator bytes')
        with self.assertRaises(ValueError):
            self.open()

    def test_wrong_identity_root_digest_and_symlink_ancestry(self):
        for goal_id, digest, root in [('different', self.state['policy_sha256'], self.root),
                                      ('fixture-goal', '0' * 64, self.root),
                                      ('fixture-goal', self.state['policy_sha256'], self.area)]:
            with self.assertRaises(ValueError):
                gs.Goal(self.path, goal_id, digest, root)
        alias = self.area / 'alias'
        alias.symlink_to(self.path.parent, target_is_directory=True)
        with self.assertRaises(OSError):
            gs.Goal(alias / 'state.json', 'fixture-goal', self.state['policy_sha256'], self.root)

    def test_atomic_failure_counts_published_reservation_and_revokes_controller(self):
        # Fail directory fsync after replace: the uncertain reservation is spent.
        real = gs.os.fsync
        def fsync(fd):
            if fd == self.goal.fd:
                raise OSError('injected uncertain directory durability')
            return real(fd)
        with patch.object(gs.os, 'fsync', side_effect=fsync):
            with self.assertRaises(OSError):
                self.goal.reserve('original', None, 'architect')
        self.assertEqual(len(self.saved()['attempts']), 1)
        with self.assertRaises(ValueError):
            self.goal.assert_active()
        other = self.open()
        try:
            with self.assertRaisesRegex(ValueError, 'replay'):
                other.reserve('original', None, 'architect')
        finally:
            other.close()

    def test_deadline_exact_monotonic_rollback_and_terminal_no_refund(self):
        permit = self.goal.reserve('original', None, 'architect')
        with patch.object(gs.time, 'time', return_value=gs.timestamp(self.state['deadline_at'])):
            with self.assertRaises(ValueError):
                self.goal.consume(permit)
        with patch.object(gs.time, 'monotonic', return_value=self.goal.monotonic_deadline):
            with self.assertRaises(ValueError):
                self.goal.assert_active()
        with patch.object(gs.time, 'time', return_value=gs.timestamp(self.saved()['last_admitted_at']) - 1):
            with self.assertRaises(ValueError):
                self.goal.reserve('rollback', 'original', 'coder')
        terminal = dict(recorded_at=gs.stamp(time.time()), transport_status='failed',
                        task_status='failed', audit_sha256=None)
        self.goal.record_terminal(permit, terminal)
        before = self.path.read_bytes()
        self.goal.record_terminal(permit, terminal)
        self.assertEqual(self.path.read_bytes(), before)
        with self.assertRaises(ValueError):
            self.goal.record_terminal(permit, dict(terminal, task_status='succeeded'))
        self.assertEqual(len(self.saved()['attempts']), 1)

    def test_stable_lock_replacement_is_rejected(self):
        lock = self.path.parent / 'lock'
        lock.unlink()
        write_private(lock, b'')
        with self.assertRaisesRegex(ValueError, 'lock changed'):
            self.goal.reserve('original', None, 'architect')


class ConnectedTests(GoalFixture):
    def broker(self, *, manifest=None, tasks=None, checks=None):
        rpc = RPC()
        permit = self.goal.reserve('original', None, 'architect')
        broker = g.Broker(self.root, rpc, 'fixture-model', {}, checks=checks, goal=self.goal,
                          root_permit=permit, root_role='architect', task_contracts=tasks,
                          frozen_manifest=manifest)
        self.addCleanup(broker.close)
        return broker, rpc

    def call(self, broker, rpc, thread, turn, tool_name, **arguments):
        rpc.serial += 1
        broker.respond(dict(id=rpc.serial, params=dict(threadId=thread, turnId=turn,
            callId='call-' + str(rpc.serial), tool=tool_name, namespace=None, arguments=arguments)))
        response = rpc.sent[-1]['result']
        return response

    def frozen(self):
        (self.root / 'answer.py').write_text('VALUE = 42\n')
        manifest = template('frozen-review.template.json')
        manifest.update(project_root=str(self.root), authorization=self.state['authorization'])
        artifact = manifest['artifacts'][0]
        artifact['after'] = dict(state='present', text='VALUE = 42\n',
                                sha256=hashlib.sha256(b'VALUE = 42\n').hexdigest())
        capture = {key: manifest[key] for key in ('goal_id', 'project_root', 'source_revision', 'authorization')}
        capture.update(schema=1, path=artifact['path'], before=artifact['before'], after=artifact['after'])
        capture_path = self.path.parent / 'capture.json'
        artifact['provenance'] = dict(reference=str(capture_path), sha256=write_private(capture_path, capture))
        manifest_path = self.path.parent / 'manifest.json'
        digest = write_private(manifest_path, manifest)
        tasks = template('tasks.template.json')
        tasks['tasks']['review-existing']['input']['manifest_sha256'] = digest
        tasks_path = self.path.parent / 'tasks.json'
        write_private(tasks_path, tasks)
        return manifest_path, tasks_path

    def test_launch_reserves_before_app_server_entry_and_partial_flags_reject(self):
        from types import SimpleNamespace
        args = SimpleNamespace(worktree=str(self.root), role='architect', speaker=None,
                               goal_record=str(self.path), goal_id='fixture-goal',
                               goal_policy_sha256=self.state['policy_sha256'], attempt_id='launch',
                               parent_attempt_id=None)
        def host(args, goal, permit, role):
            self.assertEqual(self.saved()['attempts'][0]['attempt_id'], 'launch')
            self.assertFalse(permit._used)
            return 'host entered'
        with patch.object(g, '_launch', side_effect=host):
            self.assertEqual(g.launch(args), 'host entered')
        args.goal_policy_sha256 = None
        with self.assertRaises(g.Denied), patch.object(g, '_launch', side_effect=AssertionError('executed')):
            g.launch(args)

    def test_root_once_child_peer_and_subsequent_turns_inherit_lineage(self):
        broker, rpc = self.broker()
        architect = broker.start('architect')
        foreman = broker.start('foreman')
        broker.turn(architect, 'Original goal')
        self.assertEqual(len(self.saved()['attempts']), 1)
        child = broker.start('coder', architect.identity.thread)
        broker.turn(child, 'Implement')
        broker.turn(foreman, 'Peer delivery', parent_attempt=architect.attempt_id)
        previous = architect.attempt_id
        broker.turn(architect, 'Continue original goal')
        records = self.saved()['attempts']
        self.assertEqual(len(records), 4)
        self.assertEqual(records[1]['parent_attempt_id'], 'original')
        self.assertEqual(records[2]['parent_attempt_id'], 'original')
        self.assertEqual(records[3]['parent_attempt_id'], previous)

    def test_exhaustion_blocks_new_launch_and_child_before_model_execution(self):
        from types import SimpleNamespace
        broker, rpc = self.broker()
        architect = broker.start('architect')
        broker.turn(architect, 'Original goal')
        for index in range(5):
            self.goal.reserve('spent-' + str(index), 'original', 'coder')
        child = broker.start('coder', architect.identity.thread)
        model_calls = sum(method == 'turn/start' for method, _ in rpc.calls)
        with self.assertRaisesRegex(ValueError, 'ceiling'):
            broker.turn(child, 'Renamed child cannot reset allowance')
        self.assertEqual(sum(method == 'turn/start' for method, _ in rpc.calls), model_calls)
        args = SimpleNamespace(worktree=str(self.root), role='foreman', speaker=None,
            goal_record=str(self.path), goal_id='fixture-goal',
            goal_policy_sha256=self.state['policy_sha256'], attempt_id='fresh-broker',
            parent_attempt_id='original', audit_file=str(self.path.parent / 'denied.json'),
            model='fixture-model')
        with patch.object(g, '_launch', side_effect=AssertionError('provider executed')) as host:
            with self.assertRaisesRegex(ValueError, 'ceiling'):
                g.launch(args)
            host.assert_not_called()
        denial = json.loads(Path(args.audit_file).read_text())
        self.assertEqual(denial['goal']['admission_status'], 'denied')
        self.assertEqual(denial['sessions'], [])
        self.assertFalse(denial['turn_completed'])
        self.assertIsNone(denial['usage']['total_tokens'])

    def test_check_deadline_clamps_timeout_and_kills_owned_process_group(self):
        import subprocess
        registry = self.path.parent / 'checks.json'
        write_private(registry, {'fixture': [sys.executable, '-c', 'print("synthetic")']})
        checks = g.Checks(registry, self.root, self.area, sys.executable, goal=self.goal)
        self.addCleanup(checks.close)
        self.goal.monotonic_deadline = time.monotonic() + 5
        class Hanging:
            pid = 123456
            waits = []
            def wait(self, timeout=None):
                self.waits.append(timeout)
                if len(self.waits) == 1:
                    raise subprocess.TimeoutExpired('synthetic', timeout)
                return -9
        proc = Hanging()
        with patch.object(g.subprocess, 'Popen', return_value=proc), patch.object(g.os, 'killpg') as kill:
            with self.assertRaises(g.CheckTimedOut):
                checks.run('fixture')
            self.assertGreater(proc.waits[0], 0)
            self.assertLessEqual(proc.waits[0], 5)
            kill.assert_called_once_with(proc.pid, g.signal.SIGKILL)
        self.assertFalse(checks.active)

    def test_tool_and_completed_turn_after_deadline_cannot_succeed(self):
        broker, rpc = self.broker()
        session = broker.start('architect')
        def on_turn(thread, turn):
            with patch.object(gs.time, 'monotonic', return_value=self.goal.monotonic_deadline):
                response = self.call(broker, rpc, thread, turn, 'senate_write',
                                     path='docs/design/late.md', text='late')
                self.assertFalse(response['success'])
            self.goal.monotonic_deadline = time.monotonic() - 1
        rpc.on_turn = on_turn
        with self.assertRaises(g.Denied):
            broker.turn(session, 'Expire at callback')
        self.assertFalse((self.root / 'docs/design/late.md').exists())
        self.assertEqual(broker.evaluate(session)['task_status'], 'failed')
        self.assertEqual(session.turns[-1]['transport_status'], 'completed')
        self.assertIn('goal_deadline_expired', broker.evaluate(session)['reason_codes'])

    def test_frozen_review_without_product_writes_retains_old_failure(self):
        manifest, tasks = self.frozen()
        old = self.path.parent / 'old-failure.json'
        old_bytes = b'{"schema":2,"task_status":"failed"}'
        write_private(old, old_bytes)
        broker, rpc = self.broker(manifest=manifest, tasks=tasks,
                                  checks={'fixture': lambda: dict(exit_code=0, output='synthetic')})
        broker.files.protected = ('answer.py',)
        architect, foreman = broker.start('architect'), broker.start('foreman')
        broker.turn(architect, 'Keep original goal')
        def on_turn(thread, turn):
            session = broker.sessions[thread]
            if session.identity.role == 'foreman':
                result = self.call(broker, rpc, thread, turn, 'senate_dispatch',
                                   role='code-reviewer', task_id='review-existing', brief='Review pinned input')
                self.assertTrue(result['success'])
            elif session.identity.role == 'code-reviewer':
                # Inspect the guard directly: a denied runtime operation must still
                # poison its own task, so it does not belong in this success case.
                with self.assertRaises(g.Denied):
                    broker.files.read('answer.py')
                self.assertTrue(self.call(broker, rpc, thread, turn, 'senate_diff', path='answer.py')['success'])
                self.assertTrue(self.call(broker, rpc, thread, turn, 'senate_check', name='fixture')['success'])
        rpc.on_turn = on_turn
        broker.turn(foreman, 'Own the review', parent_attempt=architect.attempt_id)
        audit = broker.receipt()
        self.assertEqual(audit['schema'], 2)
        self.assertEqual(audit['task_status'], 'succeeded')
        reviewer = next(s for s in audit['sessions'] if s['role'] == 'code-reviewer')
        self.assertEqual(reviewer['owner'], foreman.identity.thread)
        self.assertEqual(reviewer['artifacts'], [])
        self.assertEqual(broker.baselines, {})
        self.assertEqual(reviewer['diffs'][0]['task_id'], 'review-existing')
        self.assertEqual(reviewer['diffs'][0]['manifest_sha256'], broker.snapshot.sha256)
        self.assertEqual(old.read_bytes(), old_bytes)
        self.assertIsNone(audit['usage']['total_tokens'])
        self.assertEqual(audit['usage']['coverage'], 'unknown')
        (self.root / 'answer.py').write_text('drift\n')
        self.assertEqual(broker.aggregate()['task_status'], 'incomplete')

    def test_frozen_provenance_drift_and_bad_task_kind_rejected(self):
        manifest, tasks = self.frozen()
        for mutate in (lambda t: t['tasks']['review-existing'].update(owner_role='architect'),
                       lambda t: t['tasks']['review-existing'].update(depends_on=['missing']),
                       lambda t: t['tasks']['review-existing'].update(input=None),
                       lambda t: t['tasks']['review-existing']['input'].update(manifest_sha256='0' * 64)):
            changed = json.loads(tasks.read_text())
            mutate(changed)
            write_private(tasks, changed)
            files = g.Files(self.root)
            try:
                snapshot = g.frozen_artifacts.FrozenArtifacts(manifest, files, self.goal, gs)
                with self.assertRaises(g.Denied):
                    g.load_contracts(tasks, files, {'fixture': None}, snapshot)
            finally:
                files.close()
            _, tasks = self.frozen()
        capture = self.path.parent / 'capture.json'
        write_private(capture, dict(invented='baseline'))
        files = g.Files(self.root)
        try:
            with self.assertRaises(ValueError):
                g.frozen_artifacts.FrozenArtifacts(manifest, files, self.goal, gs)
        finally:
            files.close()

    def test_successful_frozen_review_cannot_erase_required_failed_task(self):
        manifest, tasks_path = self.frozen()
        tasks = json.loads(tasks_path.read_text())
        tasks['tasks']['original-failed'] = dict(role='coder', owner_role='architect',
            objective='Synthetic original attempt', artifacts=['original.txt'],
            checks=['fixture'], diffs=[], depends_on=[], input=None)
        tasks['required_tasks'].append('original-failed')
        write_private(tasks_path, tasks)
        broker, rpc = self.broker(manifest=manifest, tasks=tasks_path,
            checks={'fixture': lambda: dict(exit_code=0, output='synthetic')})
        architect, foreman = broker.start('architect'), broker.start('foreman')
        broker.turn(architect, 'Original goal')
        failed = broker.start('coder', architect.identity.thread, 'original-failed')
        broker.bindings['original-failed'] = {'thread': failed.identity.thread}
        def on_turn(thread, turn):
            role = broker.sessions[thread].identity.role
            if role == 'coder':
                self.assertFalse(self.call(broker, rpc, thread, turn, 'senate_read',
                                          path='missing.txt')['success'])
            elif role == 'foreman':
                self.assertTrue(self.call(broker, rpc, thread, turn, 'senate_dispatch',
                    role='code-reviewer', task_id='review-existing', brief='Review pinned input')['success'])
            elif role == 'code-reviewer':
                self.assertTrue(self.call(broker, rpc, thread, turn, 'senate_diff', path='answer.py')['success'])
                self.assertTrue(self.call(broker, rpc, thread, turn, 'senate_check', name='fixture')['success'])
        rpc.on_turn = on_turn
        broker.turn(failed, 'Original failing read')
        prior = copy.deepcopy(broker.evaluate(failed))
        self.assertEqual(prior['task_status'], 'failed')
        broker.turn(foreman, 'Review existing artifact', parent_attempt=architect.attempt_id)
        audit = broker.receipt()
        self.assertEqual(audit['required_task_results']['review-existing']['task_status'], 'succeeded')
        self.assertEqual(broker.evaluate(failed), prior)
        self.assertEqual(audit['task_status'], 'failed')


class ObserveTests(unittest.TestCase):
    def test_only_final_enoent_is_absent_and_read_stays_strict(self):
        with tempfile.TemporaryDirectory(prefix='senate-observe-synthetic-', dir=BASE.parents[1] / '.scratch') as area:
            root = Path(area).resolve()
            files = g.Files(root, ['protected'])
            try:
                self.assertEqual(files.observe('missing.txt'), {'state': 'absent'})
                with self.assertRaises(FileNotFoundError):
                    files.read('missing.txt')
                with self.assertRaises(FileNotFoundError):
                    files.observe('missing-parent/file')
                (root / 'dangling').symlink_to(root / 'absent')
                with self.assertRaises(OSError):
                    files.observe('dangling')
                with self.assertRaises(g.Denied):
                    files.observe('protected/file')
                (root / 'present').write_text('hello\n')
                self.assertEqual(files.observe('present'), dict(state='present', text='hello\n',
                    sha256=hashlib.sha256(b'hello\n').hexdigest()))
                with patch.object(g.os, 'open', side_effect=PermissionError('injected EACCES')):
                    with self.assertRaises(PermissionError):
                        files.observe('missing.txt')
                with patch.object(g.os, 'open', side_effect=OSError('injected EIO')):
                    with self.assertRaises(OSError):
                        files.observe('missing.txt')
            finally:
                files.close()


if __name__ == '__main__':
    unittest.main(verbosity=2)
