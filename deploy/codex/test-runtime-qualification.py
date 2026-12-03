#!/usr/bin/env python3
"""Behavioral qualification tests; fake binaries and private fixture-only receipts."""
import importlib.util
import json
import os
from pathlib import Path
import stat
import signal
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
(ROOT / '.scratch').mkdir(exist_ok=True)
for name, filename in (('q', 'runtime_qualification.py'), ('upgrade', 'senate_upgrade.py')):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).with_name(filename))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    globals()[name] = module
# The operator driver and tests share the same policy module instance.
upgrade.q = q


class QualificationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT / '.scratch')
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name)
        self.state = self.area / 'state';q.private_dir(self.state, create=True)
        self.source = self.area / 'source'
        self.scripts = self.source / 'deploy/codex';self.scripts.mkdir(parents=True)
        self.broker = self.scripts / 'guarded_runtime.py';self.broker.write_text('broker fixture')
        for name in (*q.PROBES, *q.DEPENDENCIES, 'senate_upgrade.py'):
            (self.scripts / name).parent.mkdir(parents=True, exist_ok=True)
            (self.scripts / name).write_text(name + ' assertion fixture')
        agents = self.source / 'agents';agents.mkdir()
        for role in ('architect', 'foreman', 'coder', 'code-reviewer'):
            (agents / (role + '.md')).write_text(role + ' policy fixture')
        self.codex = self.area / 'codex'
        self.binary('0.164.0')
        self.environment = patch.dict(os.environ, {'SENATE_QUALIFICATION_HOME': str(self.state),
            q.ENV_CODEX: str(self.codex)}, clear=False)
        self.environment.start();self.addCleanup(self.environment.stop)
        self.platform = patch.object(q.sys, 'platform', 'darwin')
        self.platform.start();self.addCleanup(self.platform.stop)
        self.value = q.identity(self.broker)
        self.repo = self.area / 'user-project';self.repo.mkdir();(self.repo / '.git').mkdir()

    def binary(self, version):
        self.codex.write_text('#!' + sys.executable + '\nprint("codex-cli ' + version + '")\n')
        self.codex.chmod(0o755)

    def reports(self):
        parent = q.private_dir(self.area / 'reports', create=True)
        data = {'catalog': {'exit_code': 0, 'tests': 1},
            'native': {'codex_version': self.value['codex_version'], 'assertions': 'passed',
                'global_config_auth_unchanged': True, 'broker_write_succeeded': True,
                'native_source_config_writes_denied': True, 'observed_patch_denial': True},
            'automatic': {'codex_version': self.value['codex_version'], 'assertions': 'passed',
                'global_config_auth_unchanged': True, 'launches': [
                    {'request': 'matching', 'transport_status': 'completed', 'task_status': 'unverified',
                     'source_write_denied': True, 'exit_code': 0, 'policy_ready_before_input': True},
                    {'request': 'mismatched', 'task_status': 'failed', 'exit_code': 78, 'input_receipt': None}]},
            'crew': {'status': 'passed', 'global_config_auth_unchanged': True,
                'assertions': [{'name': str(i), 'passed': True} for i in range(18)],
                'receipt': {'codex_version': self.value['codex_version'],
                    'transport_status': 'completed', 'task_status': 'succeeded'}}}
        paths = {}
        for name, value in data.items():
            paths[name] = parent / (name + '.json');q.write_private(paths[name], value)
        return paths

    def test_no_version_only_admission_including_historical_baseline(self):
        for version in ('0.163.0', '0.164.0'):
            self.binary(version)
            self.assertEqual(q.status(self.broker)['status'], 'unqualified')
            with self.assertRaisesRegex(ValueError, 'unqualified'):
                q.admit(self.broker, self.repo)

    def test_passed_exact_fingerprint_admits_and_reuses_evidence(self):
        paths = self.reports();q.promote(self.broker, self.value, paths)
        self.assertEqual(q.admit(self.broker, self.repo), self.value)
        self.assertEqual(q.status(self.broker)['admission'], q.admission_fields(self.value))
        with patch.object(upgrade, 'fixture', side_effect=AssertionError('live probe repeated')):
            self.assertTrue(upgrade.qualify_runtime(self.value, self.state, self.area, {}, {}))

    def test_binary_policy_charter_and_assertion_change_invalidate_but_docs_do_not(self):
        q.promote(self.broker, self.value, self.reports())
        (self.source / 'README.md').write_text('Documentation-only update')
        self.assertEqual(q.identity(self.broker), self.value)
        for path in (self.broker, *(self.scripts / name for name in q.DEPENDENCIES), self.scripts / q.PROBES[0], self.scripts / 'senate_upgrade.py',
                     self.source / 'agents/architect.md'):
            before = path.read_text();path.write_text(before + ' changed')
            self.assertEqual(q.status(self.broker)['status'], 'unqualified')
            path.write_text(before)
        self.binary('0.165.0')
        self.assertEqual(q.status(self.broker)['status'], 'unqualified')

    def test_candidate_exact_fixture_only_and_expired_token_denied(self):
        fixture = q.private_dir(self.area / 'fixture', create=True)
        candidate = self.area / 'candidate.json';q.create_candidate(self.value, candidate, fixture)
        allowed = fixture / 'generated';allowed.mkdir();(allowed / '.git').mkdir()
        sibling = fixture / 'sibling';sibling.mkdir();(sibling / '.git').mkdir()
        with patch.dict(os.environ, {q.ENV_CANDIDATE: str(candidate)}):
            q.register_candidate(allowed)
            self.assertEqual(q.admit(self.broker, allowed), self.value)
            for root in (self.repo, sibling, fixture):
                with self.assertRaises(ValueError):q.admit(self.broker, root)
            with self.assertRaises(ValueError):q.register_candidate(self.repo)
            data = q.read_private(candidate);data['expires_at'] = 1;q.write_private(candidate, data)
            with self.assertRaisesRegex(ValueError, 'expired'):q.admit(self.broker, allowed)
        self.assertEqual(q.status(self.broker)['status'], 'unqualified')

    def test_failed_missing_or_changed_evidence_cannot_promote(self):
        paths = self.reports();data = q.read_private(paths['crew']);data['assertions'][0]['passed'] = False
        q.write_private(paths['crew'], data)
        with self.assertRaises(ValueError):q.promote(self.broker, self.value, paths)
        self.assertFalse(q.record_path(self.value).exists())
        paths = self.reports();self.broker.write_text('changed while probes ran')
        with self.assertRaisesRegex(ValueError, 'changed'):q.promote(self.broker, self.value, paths)
        self.assertFalse(q.record_path(self.value).exists())

    def test_receipt_tampering_permissions_and_symlinks_fail_closed(self):
        paths = self.reports();q.promote(self.broker, self.value, paths)
        paths['native'].chmod(0o644)
        with self.assertRaisesRegex(ValueError, 'Unsafe'):q.status(self.broker)
        paths['native'].chmod(0o600)
        data = q.read_private(paths['native']);data['assertions'] = 'changed';q.write_private(paths['native'], data)
        with self.assertRaisesRegex(ValueError, 'changed'):q.status(self.broker)

    def test_atomic_failure_leaves_no_partial_accepted_receipt(self):
        paths = self.reports()
        with patch.object(q.os, 'replace', side_effect=OSError('injected publish failure')):
            with self.assertRaises(OSError):q.promote(self.broker, self.value, paths)
        self.assertFalse(q.record_path(self.value).exists())
        self.assertFalse(list((self.state / 'accepted').glob('*.tmp')))

    def test_fixture_setup_failure_is_terminal_and_recoverable(self):
        attempt = q.private_dir(self.area / 'setup-failure', create=True)
        auth = self.area / '.codex/auth.json';auth.parent.mkdir();auth.write_text('{}')
        with patch.object(upgrade.Path, 'home', return_value=self.area), patch.object(upgrade, 'fixture', side_effect=OSError('injected setup failure')):
            with self.assertRaisesRegex(OSError, 'setup failure'):
                upgrade.qualify_runtime(self.value, self.state, attempt, {'phases': []}, {})
        prior = q.read_private(self.state / ('last-' + self.value['fingerprint'] + '.json'))
        self.assertEqual(prior['status'], 'blocked')
        self.assertEqual(prior['record'], str(attempt))

    def test_duplicate_run_lock_prevents_second_operator(self):
        fd = upgrade.lock(self.state)
        try:
            with self.assertRaisesRegex(ValueError, 'Another qualification'):upgrade.lock(self.state)
        finally:os.close(fd)

    def test_integration_retry_extracts_only_terminal_exact_probe_record(self):
        attempt = q.private_dir(self.area / 'prior', create=True)
        probe = str(self.area / 'probe-failed')
        result = {'protocol': 1, 'status': 'blocked', 'record': probe}
        phase = {'phase': 'orca', 'state': 'failed', 'exit_code': 1, 'timed_out': False,
                 'stdout': {'text': json.dumps(result), 'truncated': False}}
        record = {'status': 'blocked', 'phases': [phase]}
        q.write_private(attempt / 'attempt.json', record)
        self.assertEqual(upgrade.integration_retry(str(attempt)), probe)
        self.assertIsNone(upgrade.integration_retry(None))
        for field, value in (('timed_out', True), ('exit_code', None), ('state', 'running')):
            previous = phase[field];phase[field] = value
            q.write_private(attempt / 'attempt.json', record)
            with self.assertRaises(ValueError):upgrade.integration_retry(str(attempt))
            phase[field] = previous
        phase['stdout']['truncated'] = True
        q.write_private(attempt / 'attempt.json', record)
        with self.assertRaises(ValueError):upgrade.integration_retry(str(attempt))

    def test_interrupted_ignoring_child_is_killed_and_final_record_is_saved(self):
        attempt = q.private_dir(self.area / 'interrupted', create=True)
        record = {'phases': []}
        class Process:
            pid = 424242
            returncode = None
            waits = 0
            def poll(self):return self.returncode
            def wait(self, timeout=None):
                self.waits += 1
                if self.waits == 1:raise KeyboardInterrupt()
                if self.waits == 2:raise subprocess.TimeoutExpired('fixture', timeout)
                self.returncode = -signal.SIGKILL
                return self.returncode
        process = Process()
        with patch.object(upgrade.subprocess, 'Popen', return_value=process), patch.object(upgrade.os, 'killpg') as kill:
            with self.assertRaises(KeyboardInterrupt):
                upgrade.child(['fixture'], 'interrupt', attempt, record, {}, 1)
        self.assertEqual(kill.call_args_list[0].args, (424242, signal.SIGTERM))
        self.assertEqual(kill.call_args_list[1].args, (424242, signal.SIGKILL))
        saved = q.read_private(attempt / 'attempt.json')['phases'][0]
        self.assertEqual(saved['state'], 'failed')
        self.assertEqual(saved['exit_code'], -signal.SIGKILL)

    def test_child_failure_and_timeout_are_retained_before_cleanup(self):
        for name, code, timeout in (('failure', 'raise SystemExit(3)', 5),
                                   ('timeout', 'import time;time.sleep(2)', .05)):
            attempt = q.private_dir(self.area / name, create=True);record = {'phases': []}
            with self.assertRaises(ValueError):
                upgrade.child([sys.executable, '-c', code], name, attempt, record, os.environ.copy(), timeout)
            saved = q.read_private(attempt / 'attempt.json')['phases'][0]
            self.assertEqual(saved['state'], 'failed')
            self.assertIsNotNone(saved['exit_code'])
            self.assertEqual(saved['timed_out'], name == 'timeout')


if __name__ == '__main__':
    unittest.main(verbosity=2)
