"""Host-owned, exact-installation admission. No version range or model authority."""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import stat
import subprocess
import sys
import time

PROTOCOL = 1
ENV_CANDIDATE = 'SENATE_QUALIFICATION_CANDIDATE'
ENV_CODEX = 'SENATE_QUALIFICATION_CODEX'
DEPENDENCIES = ('goal_state.py', 'frozen_artifacts.py', 'test-outcome-driven-delivery.py',
    'fixtures/outcome-driven-delivery/goal.template.json',
    'fixtures/outcome-driven-delivery/frozen-review.template.json',
    'fixtures/outcome-driven-delivery/tasks.template.json')
PROBES = ('test-tool-catalog.py', 'accept-native-boundary.py',
          'accept-automatic-launch.py', 'accept-guarded-runtime.py')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    value = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':')).encode()


def private_dir(path, create=False):
    path = Path(path).expanduser().absolute()
    for part in (*reversed(path.parents), path):
        require(not part.is_symlink(), 'Qualification path contains a symlink')
    if create:
        path.mkdir(parents=True, mode=0o700, exist_ok=True)
    info = path.stat()
    require(stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid()
            and stat.S_IMODE(info.st_mode) == 0o700,
            'Qualification directory must be owner-owned and 0700')
    return path


def read_private(path):
    path = Path(path).expanduser().absolute()
    private_dir(path.parent)
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
    try:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid()
                and info.st_nlink == 1 and stat.S_IMODE(info.st_mode) == 0o600
                and info.st_size <= 2 * 1024 * 1024, 'Unsafe qualification receipt')
        with os.fdopen(fd, 'r', closefd=False) as stream:
            return json.load(stream)
    finally:
        os.close(fd)


def write_private(path, value):
    path = Path(path)
    private_dir(path.parent)
    temporary = path.with_name(path.name + '.' + os.urandom(8).hex() + '.tmp')
    fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, 'w') as stream:
            json.dump(value, stream, indent=2, sort_keys=True)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


def home():
    return Path(os.environ.get('SENATE_QUALIFICATION_HOME',
        str(Path.home() / '.codex/recovery/senate/qualification'))).expanduser().absolute()


def codex_executable():
    raw = os.environ.get(ENV_CODEX) or shutil.which('codex')
    require(raw, 'codex is not installed')
    path = Path(raw).resolve(strict=True)
    require(path.is_file() and os.access(path, os.X_OK), 'codex executable is unavailable')
    return str(path)


def identity(broker):
    broker = Path(broker).resolve(strict=True)
    codex = codex_executable()
    before = digest(codex)
    result = subprocess.run([codex, '--version'], capture_output=True, text=True,
                            timeout=15, check=True)
    match = re.fullmatch(r'codex-cli ([0-9]+\.[0-9]+\.[0-9]+(?:[-.][0-9A-Za-z.-]+)?)', result.stdout.strip())
    require(match, 'Unrecognized codex version output')
    require(digest(codex) == before, 'codex changed while reading its version')
    scripts = broker.parent
    root = scripts.parent.parent
    if not (root / 'agents').is_dir():
        root = scripts.parent / 'assets/source'
    charters = {role: digest(root / 'agents' / (role + '.md'))
                if (root / 'agents' / (role + '.md')).is_file() else None
                for role in ('architect', 'foreman', 'coder', 'explore', 'code-reviewer')}
    facts = {'protocol': PROTOCOL, 'codex_path': codex, 'codex_sha256': before,
        'codex_version': match[1], 'python_path': str(Path(sys.executable).resolve()),
        'python_sha256': digest(Path(sys.executable).resolve()),
        'platform': sys.platform, 'machine': platform.machine(), 'os_release': platform.release(),
        'broker_sha256': digest(broker), 'qualification_sha256': digest(Path(__file__).resolve()),
        'qualifier_sha256': digest(scripts / 'senate_upgrade.py'),
        'dependency_sha256': {name: digest(scripts / name) for name in DEPENDENCIES},
        'probe_sha256': {name: digest(scripts / name) for name in PROBES}, 'charters': charters}
    return {**facts, 'fingerprint': hashlib.sha256(canonical(facts)).hexdigest()}


def admission_fields(value):
    return {'protocol': PROTOCOL, 'codex_version': value['codex_version'],
            'fingerprint': value['fingerprint']}


def ensure_identity(broker, expected):
    require(identity(broker) == expected, 'Runtime or acceptance policy changed during qualification')


def record_path(value):
    return home() / 'accepted' / (value['fingerprint'] + '.json')


def accepted(value):
    path = record_path(value)
    if not os.path.lexists(path):
        return None
    record = read_private(path)
    require(record.get('protocol') == PROTOCOL and record.get('status') == 'passed'
            and record.get('identity') == value and record.get('admission') == admission_fields(value),
            'Qualification receipt does not match this installation')
    reports = record.get('reports', {})
    require(set(reports) == {'catalog', 'native', 'automatic', 'crew'}, 'Qualification gates are incomplete')
    for report in reports.values():
        report_path = Path(report['path'])
        read_private(report_path)  # Ownership and regular/private file validation.
        require(digest(report_path) == report['sha256'], 'Qualification evidence changed')
    return record


def status(broker):
    value = identity(broker)
    record = accepted(value)
    return {'schema': 1, 'protocol': PROTOCOL,
        'status': 'qualified' if record else 'unqualified',
        'codex_version': value['codex_version'], 'fingerprint': value['fingerprint'],
        'admission': admission_fields(value), 'identity': value}


def create_candidate(value, path, fixture):
    fixture = private_dir(fixture)
    require(not Path(path).exists(), 'Candidate receipt already exists')
    write_private(path, {'protocol': PROTOCOL, 'kind': 'candidate', 'identity': value,
        'fixture_root': str(fixture), 'allowed_roots': [], 'expires_at': time.time() + 900})


def candidate():
    path = os.environ.get(ENV_CANDIDATE)
    if not path:
        return None, None
    data = read_private(path)
    require(data.get('protocol') == PROTOCOL and data.get('kind') == 'candidate'
            and time.time() < data.get('expires_at', 0) <= time.time() + 901,
            'Qualification candidate is expired or malformed')
    private_dir(data['fixture_root'])
    return Path(path), data


def register_candidate(root):
    path, data = candidate()
    if data is None:
        return
    root = Path(root).resolve(strict=True)
    fixture = Path(data['fixture_root']).resolve(strict=True)
    require(root != fixture and root.is_relative_to(fixture) and (root / '.git').exists(),
            'Candidate can bind only generated qualification Git fixtures')
    require(not path.is_relative_to(root), 'Candidate receipt must be outside its model workspace')
    if str(root) not in data['allowed_roots']:
        data['allowed_roots'].append(str(root))
        write_private(path, data)


def admit(broker, root):
    value = identity(broker)
    require(value['platform'] == 'darwin', 'Guarded runtime qualification supports macOS only')
    if accepted(value):
        return value
    path, data = candidate()
    root = Path(root).resolve(strict=True)
    require(data is not None and data.get('identity') == value
            and str(root) in data.get('allowed_roots', []) and not path.is_relative_to(root),
            'Runtime is unqualified; run the installed senate_upgrade.py run')
    return value


def validate_reports(value, paths):
    require(set(paths) == {'catalog', 'native', 'automatic', 'crew'}, 'Missing acceptance report')
    reports = {name: read_private(path) for name, path in paths.items()}
    require(reports['catalog'].get('exit_code') == 0 and reports['catalog'].get('tests') == 1, 'Native tool catalog failed')
    native, auto, crew = (reports[name] for name in ('native', 'automatic', 'crew'))
    require(native.get('codex_version') == value['codex_version'] and native.get('assertions') == 'passed'
        and all(native.get(k) is True for k in ('global_config_auth_unchanged',
            'broker_write_succeeded', 'native_source_config_writes_denied', 'observed_patch_denial')),
        'Native denial evidence failed')
    launches = {item['request']: item for item in auto.get('launches', [])}
    require(auto.get('codex_version') == value['codex_version'] and auto.get('assertions') == 'passed'
        and auto.get('global_config_auth_unchanged') is True and set(launches) == {'matching', 'mismatched'},
        'Automatic launch evidence failed')
    good, bad = launches['matching'], launches['mismatched']
    require(good.get('transport_status') == 'completed' and good.get('task_status') == 'unverified'
        and good.get('source_write_denied') is True and good.get('exit_code') == 0
        and good.get('policy_ready_before_input') is True
        and bad.get('task_status') == 'failed' and bad.get('exit_code') == 78
        and bad.get('input_receipt') is None, 'Automatic positive/negative acceptance differs')
    audit = crew.get('receipt') or {}
    require(crew.get('status') == 'passed' and crew.get('global_config_auth_unchanged') is True
        and len(crew.get('assertions', [])) >= 18 and all(x.get('passed') is True for x in crew['assertions'])
        and audit.get('codex_version') == value['codex_version']
        and audit.get('transport_status') == 'completed' and audit.get('task_status') == 'succeeded',
        'Contracted crew evidence failed')
    return {name: {'path': str(Path(path).resolve()), 'sha256': digest(path)} for name, path in paths.items()}


def promote(broker, value, paths):
    evidence = validate_reports(value, paths)
    ensure_identity(broker, value)
    private_dir(home(), create=True)
    private_dir(home() / 'accepted', create=True)
    path = record_path(value)
    require(not os.path.lexists(path), 'Qualification already exists; verify rather than overwrite')
    record = {'protocol': PROTOCOL, 'status': 'passed', 'identity': value,
        'admission': admission_fields(value), 'reports': evidence, 'verified_at': time.time()}
    write_private(path, record)
    return accepted(value)
