#!/usr/bin/env python3
"""Qualify the current installation once; unchanged installations reuse evidence."""
from __future__ import annotations
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import stat
import subprocess
import sys
import time

sys.dont_write_bytecode = True
import runtime_qualification as q

SCRIPTS = Path(__file__).resolve().parent
BROKER = SCRIPTS / 'guarded_runtime.py'


def emit(value):
    print(json.dumps(value, sort_keys=True), flush=True)


def verify_package(root, marker_name, owner_field, owner, structured):
    root = Path(root).expanduser().absolute()
    for part in (*reversed(root.parents), root):
        q.require(not part.is_symlink(), 'Installed package path contains a symlink')
    marker = root / marker_name
    q.require(marker.is_file() and not marker.is_symlink(), 'Owner-installed package is missing')
    record = json.loads(marker.read_text())
    q.require(record.get('schema') == 1 and record.get(owner_field) == owner, 'Installed ownership differs')
    actual = {}
    for path in root.rglob('*'):
        info = path.lstat()
        q.require(stat.S_ISDIR(info.st_mode) or stat.S_ISREG(info.st_mode), 'Linked/special package file')
        if stat.S_ISREG(info.st_mode) and path != marker:
            q.require(info.st_nlink == 1, 'Hardlinked package file')
            actual[path.relative_to(root).as_posix()] = ({'sha256': q.digest(path),
                'mode': stat.S_IMODE(info.st_mode)} if structured else q.digest(path))
    q.require(actual == record.get('files'), 'Installed package drift; preserve it before owner repair')
    return record


def installed():
    package = SCRIPTS.parent
    manifest = verify_package(package, '.senate-manifest.json', 'owner',
                              'the-senate/codex-reference-v1', True)
    q.require(manifest.get('runtime_qualification_protocol') == 1, 'Package lacks qualification protocol 1')
    return package


def adapter(package):
    root = package.parent / 'persona-dispatch'
    # Retain the adapter's existing ownership marker for installed-package compatibility.
    verify_package(root, '.codex-persona-managed.json', 'managed_by',
                   'claude-files/persona-dispatch', False)
    probe = root / 'scripts/upgrade_probe.py'
    q.require(probe.is_file(), 'Shared adapter needs its one-time upgrade-probe protocol installation')
    return probe


def snapshot():
    return {str(p): {'exists': p.exists(), 'sha256': q.digest(p) if p.exists() else None}
            for p in (Path.home() / '.codex/auth.json', Path.home() / '.codex/config.toml')}


def lock(root):
    fd = os.open(root / '.lock', os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
    info = os.fstat(fd)
    q.require(stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid()
              and info.st_nlink == 1 and stat.S_IMODE(info.st_mode) == 0o600, 'Unsafe qualification lock')
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        os.close(fd)
        raise ValueError('Another qualification is running; no duplicate attempt started')
    return fd


def stop(process):
    if process.poll() is not None:
        return
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        return
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait(timeout=5)


def child(command, phase, attempt, record, env, timeout):
    phase_record = {'phase': phase, 'state': 'running', 'exit_code': None, 'timed_out': False}
    record['phases'].append(phase_record)
    q.write_private(attempt / 'attempt.json', record)
    emit({'phase': phase, 'state': 'running', 'record': str(attempt)})
    process = None
    paths = [attempt / (phase + suffix) for suffix in ('.stdout', '.stderr')]
    try:
        handles = [os.fdopen(os.open(p, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600), 'wb')
                   for p in paths]
        try:
            process = subprocess.Popen(command, stdout=handles[0], stderr=handles[1],
                env=env, start_new_session=True)
            phase_record['pid'] = process.pid
            q.write_private(attempt / 'attempt.json', record)
            try:
                process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                phase_record['timed_out'] = True
                stop(process)
            phase_record['exit_code'] = process.returncode
        finally:
            for handle in handles:
                handle.close()
        # Keep bounded excerpts in structured receipts; private disk logs remain available.
        for path, name in zip(paths, ('stdout', 'stderr')):
            with path.open('rb') as stream:
                content = stream.read(65537)
            phase_record[name] = {'text': content[:65536].decode('utf-8', 'replace'),
                                  'truncated': len(content) > 65536}
        phase_record['state'] = 'passed' if process.returncode == 0 and not phase_record['timed_out'] else 'failed'
        q.require(phase_record['state'] == 'passed', phase + ' failed; inspect retained private attempt')
        return paths[0]
    except BaseException as error:
        phase_record.update(state='failed', error=type(error).__name__ + ': ' + str(error))
        raise
    finally:
        try:
            if process is not None:
                stop(process)
                phase_record['exit_code'] = process.returncode
        except BaseException as cleanup_error:
            phase_record.update(state='failed', cleanup_error=str(cleanup_error))
        finally:
            if phase_record['state'] == 'running':
                phase_record['state'] = 'failed'
            q.write_private(attempt / 'attempt.json', record)
            emit({'phase': phase, 'state': phase_record['state'], 'exit_code': phase_record['exit_code']})


def fixture(attempt):
    root = attempt / 'fixture'
    q.private_dir(root, create=True)
    scripts = root / 'deploy/codex'
    scripts.mkdir(parents=True)
    (root / '.scratch').mkdir()
    for name in q.PROBES:
        shutil.copyfile(SCRIPTS / name, scripts / name)
        q.require(q.digest(scripts / name) == q.digest(SCRIPTS / name), 'Probe copy differs')
    for name in ('guarded_runtime.py', 'runtime_qualification.py'):
        (scripts / name).symlink_to(SCRIPTS / name)
    return root, scripts


def qualify_runtime(value, root, attempt, record, env, retry_record=None):
    current = q.accepted(value)
    if current:
        emit({'phase': 'runtime', 'state': 'cached', 'fingerprint': value['fingerprint']})
        return True
    auth = Path.home() / '.codex/auth.json'
    q.require(auth.is_file() and not auth.is_symlink(), 'Existing Codex file login required; no authentication changes made')
    previous = root / ('last-' + value['fingerprint'] + '.json')
    if previous.exists():
        prior = q.read_private(previous)
        if prior.get('status') != 'passed':
            inspected = Path(retry_record).expanduser().resolve() if retry_record else None
            q.require(prior.get('status') == 'blocked' and inspected == Path(prior['record']).resolve(),
                'Prior incomplete/failed qualification retained; inspect it and use --retry-record for a terminal failed attempt')
            old = q.read_private(inspected / 'attempt.json')
            q.require(old.get('status') == 'blocked' and all(p.get('state') in ('passed', 'failed')
                and not p.get('cleanup_error') for p in old.get('phases', [])),
                'Prior process state is uncertain; reconcile the retained attempt before retry')
    q.write_private(previous, {'status': 'running', 'record': str(attempt)})
    candidate = None
    try:
        generated, scripts = fixture(attempt)
        candidate = attempt / 'candidate.json'
        q.create_candidate(value, candidate, generated)
        env = {**env, q.ENV_CANDIDATE: str(candidate), q.ENV_CODEX: value['codex_path']}
        reports = q.private_dir(attempt / 'reports', create=True)
        paths = {}
        q.ensure_identity(BROKER, value)
        output = child([sys.executable, '-B', str(scripts / 'test-tool-catalog.py')],
                       'catalog', attempt, record, env, 90)
        # unittest writes its result to stderr; preserve and bind both streams.
        catalog_log = (attempt / 'catalog.stderr').read_text()
        q.require('Ran 1 test' in catalog_log and '\nOK\n' in catalog_log,
                  'Native catalog did not execute its required assertion test')
        paths['catalog'] = reports / 'catalog.json'
        q.write_private(paths['catalog'], {'exit_code': 0, 'tests': 1,
            'stdout_sha256': q.digest(output), 'stderr_sha256': q.digest(attempt / 'catalog.stderr')})
        for phase, script, timeout in (('native', 'accept-native-boundary.py', 180),
                ('automatic', 'accept-automatic-launch.py', 300), ('crew', 'accept-guarded-runtime.py', 300)):
            q.ensure_identity(BROKER, value)
            paths[phase] = reports / (phase + '.json')
            command = [sys.executable, '-B', str(scripts / script), '--run-live', '--report', str(paths[phase])]
            if phase == 'crew':
                command.append('--diagnostics')
            child(command, phase, attempt, record, env, timeout)
            q.ensure_identity(BROKER, value)
        q.promote(BROKER, value, paths)
        q.write_private(previous, {'status': 'passed', 'record': str(attempt)})
        return False
    except BaseException:
        q.write_private(previous, {'status': 'blocked', 'record': str(attempt)})
        raise
    finally:
        # Revocation is independent from fixture disposal; no production root was admitted.
        if candidate is not None and candidate.exists():
            candidate.unlink()


def integration_retry(retry_record):
    if not retry_record:
        return None
    path = Path(retry_record).expanduser()
    q.require(path.is_absolute(), 'Retry record must be an absolute attempt directory')
    old = q.read_private(path / 'attempt.json')
    phases = old.get('phases', [])
    q.require(old.get('status') == 'blocked' and isinstance(phases, list)
              and all(p.get('state') in ('passed', 'failed') and not p.get('cleanup_error')
                      for p in phases), 'Prior process state is uncertain; cannot retry integration')
    matches = [p for p in phases if p.get('phase') == 'orca']
    if not matches:
        return None
    q.require(len(matches) == 1, 'Ambiguous prior Orca phase')
    phase = matches[0]
    stdout = phase.get('stdout', {})
    q.require(phase.get('state') == 'failed' and phase.get('exit_code') == 1
              and phase.get('timed_out') is False and not stdout.get('truncated'),
              'Prior Orca phase is uncertain; cannot retry integration')
    try:
        lines = stdout['text'].splitlines()
        result = next(json.loads(line) for line in reversed(lines) if line.startswith('{'))
        probe_record = result['record']
    except (KeyError, TypeError, ValueError, StopIteration):
        raise ValueError('Prior Orca phase lacks an exact probe record')
    q.require(result.get('protocol') == 1 and result.get('status') == 'blocked'
              and isinstance(probe_record, str) and Path(probe_record).is_absolute(),
              'Prior Orca phase lacks an exact blocked probe record')
    return probe_record


def run(args):
    package = installed()
    probe = None if args.runtime_only else adapter(package)
    value = q.identity(BROKER)
    q.require(value['platform'] == 'darwin', 'This qualification is accepted on macOS only')
    root = q.private_dir(q.home(), create=True)
    fd = lock(root)
    attempt = None
    record = None
    before = snapshot()
    env = os.environ.copy()
    env['PYTHONDONTWRITEBYTECODE'] = '1'
    try:
        if probe is not None:
            orca = os.environ.get('ORCA_CLI_COMMAND') or ('orca-dev' if os.environ.get('ORCA_DEV_REPO_ROOT') else 'orca')
            status_ = subprocess.run([orca, 'status', '--json'], capture_output=True, text=True, timeout=30)
            data = json.loads(status_.stdout)
            q.require(status_.returncode == 0 and data.get('ok') is True
                and data.get('result', {}).get('runtime', {}).get('state') == 'ready',
                'Orca runtime is unavailable; no live qualification started')
        runs = q.private_dir(root / 'runs', create=True)
        attempt = q.private_dir(runs / (time.strftime('%Y%m%dT%H%M%SZ', time.gmtime()) + '-' + os.urandom(4).hex()), create=True)
        record = {'schema': 1, 'status': 'running', 'identity': value, 'phases': []}
        q.write_private(attempt / 'attempt.json', record)
        cached = qualify_runtime(value, root, attempt, record, env, args.retry_record)
        integration = None
        if probe is not None:
            probe_records = q.private_dir(root / 'orca-probes', create=True)
            command = [sys.executable, '-B', str(probe), 'run', '--senate-package', str(package),
                       '--record-root', str(probe_records)]
            retry = integration_retry(args.retry_record)
            if retry:
                command += ['--retry-record', retry]
            if args.repo:
                command += ['--repo', str(Path(args.repo).resolve())]
            output = child(command, 'orca', attempt, record, env, 480)
            lines = output.read_text().splitlines()
            integration = next((json.loads(line) for line in reversed(lines) if line.startswith('{')), None)
            q.require(isinstance(integration, dict) and integration.get('protocol') == 1
                      and integration.get('status') == 'passed', 'Orca integration probe did not pass')
        q.ensure_identity(BROKER, value)
        q.require(snapshot() == before, 'Global config/auth changed during qualification')
        record.update(status='passed', runtime_cached=cached,
            integration=integration, global_config_auth_unchanged=True)
        result = {'schema': 1, 'protocol': 1, 'status': 'passed',
            'runtime_cached': cached, 'orca_cached': bool(integration and integration.get('cached')),
            'codex_version': value['codex_version'], 'fingerprint': value['fingerprint'],
            'record': str(attempt), 'scope': 'runtime only' if args.runtime_only else 'runtime and Orca adapter'}
        q.write_private(attempt / 'summary.json', result)
        return result
    except BaseException as error:
        if record is not None:
            record.update(status='blocked', reason=str(error), global_config_auth_unchanged=snapshot() == before)
        raise
    finally:
        if record is not None:
            q.write_private(attempt / 'attempt.json', record)
        os.close(fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('status', 'run'))
    parser.add_argument('--repo', help='Optional existing Git/Orca fixture anchor; defaults to current checkout')
    parser.add_argument('--retry-record', help='Explicit inspected terminal-failure record; never retries uncertain running attempts')
    parser.add_argument('--runtime-only', action='store_true', help='Qualify runtime without claiming Orca adapter acceptance')
    args = parser.parse_args()
    try:
        if args.action == 'status':
            installed()
            emit(q.status(BROKER))
        else:
            emit(run(args))
        return 0
    except KeyboardInterrupt:
        emit({'schema': 1, 'protocol': 1, 'status': 'blocked', 'reason': 'Interrupted; inspect retained attempt before retry'})
        return 130
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        emit({'schema': 1, 'protocol': 1, 'status': 'blocked', 'reason': str(error)})
        return 78


if __name__ == '__main__':
    raise SystemExit(main())
