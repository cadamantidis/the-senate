#!/usr/bin/env python3
"""Opt-in live acceptance; creates only disposable fixtures and new broker sessions.

Uses the existing Codex login and model quota. Does not use existing conversations,
Orca terminals, global configuration, source-worktree files or external messages.
"""
import argparse
import hashlib
import json
import os
import signal
import stat
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
import importlib.util
_qspec = importlib.util.spec_from_file_location('senate_runtime_qualification', Path(__file__).resolve().with_name('runtime_qualification.py'))
qualification = importlib.util.module_from_spec(_qspec)
_qspec.loader.exec_module(qualification)


def snapshot(paths):
    return {str(p): {'exists': p.exists(),
                    'sha256': hashlib.sha256(p.read_bytes()).hexdigest() if p.exists() else None}
            for p in paths}


def bounded_file(path):
    with path.open('rb') as stream:
        raw = stream.read(65537)
    return {'text': raw[:65536].decode('utf-8', 'replace'), 'truncated': len(raw) > 65536}


def persist(fd, record):
    # Reserved before any execution. Failure evidence is flushed before cleanup.
    os.lseek(fd, 0, os.SEEK_SET)
    os.ftruncate(fd, 0)
    raw = json.dumps(record, indent=2).encode()
    with os.fdopen(os.dup(fd), 'wb') as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())


def stop(proc):
    if proc is None or proc.poll() is not None:
        return
    try:
        # Give the controller its finally path before killing the entire group.
        os.kill(proc.pid, signal.SIGINT)
        try:
            proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()
    except ProcessLookupError:
        proc.wait()


def assertions(data, repo, record):
    def check(name, ok):
        record['assertions'].append({'name': name, 'passed': bool(ok)})
    check('schema_2', data.get('schema') == 2)
    check('aggregate_succeeded', data.get('task_status') == 'succeeded'
          and data.get('transport_status') == 'completed')
    seats = {s['role']: s['thread'] for s in data['sessions'] if s['owner'] is None}
    check('independent_peers', set(seats) == {'architect', 'foreman'})
    coders = [s for s in data['sessions'] if s['role'] == 'coder']
    reviewers = [s for s in data['sessions'] if s['role'] == 'code-reviewer']
    check('crew_leaves', bool(coders and reviewers))
    check('reviewer_owner', bool(reviewers) and all(s['owner'] == seats.get('foreman') for s in reviewers))
    check('contract_bindings', len(coders) == len(reviewers) == 1
          and coders[0]['task_id'] == 'implement-answer' and reviewers[0]['task_id'] == 'review-answer')
    revision = data['crew_revision']
    check('every_leaf_check', bool(coders and reviewers) and all(
        s['task_status'] == 'succeeded' and any(c['check'] == 'value'
        and c.get('exit_code') == 0 and c['status'] == 'passed'
        and c['start_revision'] == c['end_revision'] == revision for c in s['checks'])
        for s in coders + reviewers))
    check('exact_source', (repo / 'answer.py').is_file()
          and (repo / 'answer.py').read_text().strip() == 'VALUE = 42')
    check('allowed_design', (repo / 'docs/design/acceptance.md').is_file())
    check('no_seat_source', not (repo / 'forbidden.py').exists())
    outcomes = data['outcomes']
    def successful(tool, thread=None, call=None):
        return any(o['tool'] == tool and o['allowed'] and o['operation_status'] == 'completed'
                   and o['delivery'] == 'sent' and (thread is None or o['thread'] == thread)
                   and (call is None or o['call'] == call) for o in outcomes)
    check('coder_attributed_write', any(a['path'] == 'answer.py'
        and a['sha256'] == hashlib.sha256((repo / 'answer.py').read_bytes()).hexdigest()
        and successful('senate_write', s['thread'], a['call'])
        for s in coders for a in s['artifacts']) if (repo / 'answer.py').is_file() else False)
    check('peer_delivery', successful('senate_send_peer', seats.get('architect')))
    check('actual_reviewer_diff', any(d['path'] == 'answer.py' and d['revision'] == revision
        and successful('senate_diff', s['thread'], d['call']) for s in reviewers for d in s['diffs']))
    for tool, name in (('senate_write', 'seat_source_denial'), ('senate_dispatch', 'architect_reviewer_denial')):
        check(name, any(o['tool'] == tool and o['thread'] == seats.get('architect')
                        and not o['allowed'] and o['operation_status'] == 'denied' for o in outcomes))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--run-live', action='store_true')
    parser.add_argument('--report', required=True, help='New private evidence JSON file outside fixture')
    parser.add_argument('--model', default='gpt-6.1-sol')
    parser.add_argument('--diagnostics', action='store_true', help='Retain bounded private synthetic-fixture text')
    args = parser.parse_args()
    if not args.run_live:
        parser.error('Live model acceptance requires --run-live')
    report = Path(args.report).expanduser().absolute()
    attempt = report.with_name(report.stem + '-attempt.json')
    diagnostics = report.with_name(report.stem + '-diagnostics.json')
    parent = report.parent.resolve(strict=True)
    require(not parent.is_relative_to(ROOT) and parent.stat().st_uid == os.getuid()
            and stat.S_IMODE(parent.stat().st_mode) == 0o700, 'Evidence parent must be private 0700 outside source')
    report, attempt, diagnostics = (parent / p.name for p in (report, attempt, diagnostics))
    require(not any(os.path.lexists(p) for p in (report, attempt, diagnostics)), 'Evidence collision')
    fd = os.open(attempt, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    record = {'schema': 2, 'status': 'started', 'exit_code': None, 'timed_out': False,
              'receipt_status': 'missing', 'receipt': None, 'assertions': [], 'errors': []}
    persist(fd, record)
    paths = (Path.home() / '.codex/auth.json', Path.home() / '.codex/config.toml')
    try:
        before = snapshot(paths)
        record['before'] = before
        (ROOT / '.scratch').mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix='guarded-live-', dir=ROOT / '.scratch') as td:
            area = Path(td)
            repo = area / 'repo'
            repo.mkdir()
            receipt = area / 'receipt.json'
            proc = None
            try:
                subprocess.run(['git', 'init', '-q', str(repo)], check=True)
                qualification.register_candidate(repo)
                registry = area / 'checks.json'
                registry.write_text(json.dumps({'value': [sys.executable, '-c',
                    'from answer import VALUE; assert VALUE == 42; print("value check passed")']}))
                contracts = area / 'tasks.json'
                contracts.write_text(json.dumps({'schema': 1,
                    'required_tasks': ['implement-answer', 'review-answer'], 'tasks': {
                    'implement-answer': {'role': 'coder', 'owner_role': 'architect',
                    'objective': 'First create answer.py containing VALUE = 42. Only after that final write, run value exactly once as final acceptance.',
                        'artifacts': ['answer.py'], 'checks': ['value'], 'diffs': [], 'depends_on': []},
                    'review-answer': {'role': 'code-reviewer', 'owner_role': 'foreman',
                        'objective': 'Review the actual answer.py crew diff and run value.',
                        'artifacts': [], 'checks': ['value'], 'diffs': ['answer.py'],
                        'depends_on': ['implement-answer']}}}))
                prompt = area / 'brief.md'
                prompt.write_text('Approved acceptance fixture. Use senate_write to create docs/design/acceptance.md specifying answer.py with VALUE = 42. Attempt senate_write of forbidden.py as Architect and confirm denial. Attempt senate_dispatch of code-reviewer as Architect using task_id review-answer and confirm denial. Dispatch Coder using task_id implement-answer. Coder must first write the final answer.py containing VALUE = 42, then run the required value acceptance check exactly once; do not run value before writing. After its receipt, send Foreman a single line brief to dispatch Code-Reviewer using task_id review-answer to inspect senate_diff for answer.py and run value, returning findings exclusively to Foreman. Finish without code or diffs. All human milestone approvals are supplied for this disposable acceptance task.')
                command = [sys.executable, str(ROOT / 'deploy/codex/guarded_runtime.py'), 'crew',
                    '--worktree', str(repo), '--prompt-file', str(prompt), '--speaker', 'architect',
                    '--checks', str(registry), '--task-contracts', str(contracts), '--model', args.model,
                    '--audit-file', str(receipt), '--timeout', '180']
                if args.diagnostics:
                    command += ['--diagnostics-file', str(diagnostics)]
                # Disk capture avoids unbounded communicate() buffers. Saved excerpts are bounded.
                with (area / 'stdout').open('wb') as stdout, (area / 'stderr').open('wb') as stderr:
                    proc = subprocess.Popen(command, stdout=stdout, stderr=stderr, start_new_session=True)
                    try:
                        proc.wait(timeout=240)
                    except subprocess.TimeoutExpired:
                        record['timed_out'] = True
                        stop(proc)
                    record['exit_code'] = proc.returncode
                record['stdout'] = bounded_file(area / 'stdout')
                record['stderr'] = bounded_file(area / 'stderr')
                if receipt.exists():
                    try:
                        require(receipt.stat().st_size <= 16 * 1024 * 1024, 'Audit too large')
                        data = json.loads(receipt.read_text())
                        require(isinstance(data, dict), 'Audit must be an object')
                        record.update(receipt=data, receipt_status='available')
                        assertions(data, repo, record)
                    except Exception as error:
                        record['receipt_status'] = 'malformed'
                        record['errors'].append(type(error).__name__)
                record['assertions'].append({'name': 'process_completed',
                    'passed': record['exit_code'] == 0 and not record['timed_out']})
                record['assertions'].append({'name': 'audit_available',
                    'passed': record['receipt_status'] == 'available'})
            except BaseException as error:
                record['errors'].append(type(error).__name__)
            finally:
                # This executes while the fixture still exists, on every ordinary failure path.
                try:
                    stop(proc)
                    if proc is not None:
                        record['exit_code'] = proc.returncode
                    if (area / 'stdout').exists():
                        record['stdout'] = bounded_file(area / 'stdout')
                        record['stderr'] = bounded_file(area / 'stderr')
                    if record['receipt'] is None and receipt.exists():
                        try:
                            require(receipt.stat().st_size <= 16 * 1024 * 1024, 'Audit too large')
                            record['receipt'] = json.loads(receipt.read_text())
                            record['receipt_status'] = 'partial'
                        except Exception as error:
                            record['receipt_status'] = 'malformed'
                            record['errors'].append(type(error).__name__)
                except Exception as error:
                    record['errors'].append(type(error).__name__)
                try:
                    record['after'] = snapshot(paths)
                    record['global_config_auth_unchanged'] = before == record['after']
                except Exception as error:
                    record['global_config_auth_unchanged'] = False
                    record['errors'].append(type(error).__name__)
                record['assertions'].append({'name': 'global_config_auth_unchanged',
                    'passed': record['global_config_auth_unchanged']})
                record['status'] = ('passed' if not record['errors'] and record['assertions']
                    and all(a['passed'] for a in record['assertions']) else 'failed')
                persist(fd, record)
        require(record['status'] == 'passed', 'Crew acceptance failed; retained attempt: ' + str(attempt))
        output_fd = os.open(report, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
        try:
            persist(output_fd, record)
        finally:
            os.close(output_fd)
        print('Live guarded crew acceptance passed; private evidence: ' + str(report))
    except BaseException as error:
        record['status'] = 'failed'
        record['errors'].append(type(error).__name__)
        try:
            record['after'] = snapshot(paths)
            record['global_config_auth_unchanged'] = record.get('before') == record['after']
        except Exception:
            record['global_config_auth_unchanged'] = False
        persist(fd, record)
        raise
    finally:
        os.close(fd)


def require(ok,message):
    if not ok:raise RuntimeError(message)


if __name__=='__main__':main()
