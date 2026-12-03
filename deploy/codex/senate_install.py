#!/usr/bin/env python3
"""Plan/apply/verify/doctor/rollback the Senate-owned Codex reference package.

Only ~/.agents/skills/senate is managed. No config, auth, hook, job or launch calls.
Plans and backups retain complete regular files; symlinks and drift are refused.
This is an operator installer, not a security boundary against same-user processes.
"""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile

OWNER = 'the-senate/codex-reference-v1'
RECEIPT = '.senate-manifest.json'
TARGET = '.agents/skills/senate'
GUARDED = {'architect', 'foreman', 'code-reviewer'}
SUPPORTED = {'analyst', 'archivist', 'coder', 'devil-advocate', 'editor', 'overseer',
             'researcher', 'sherpa', 'skeptic', 'socrates', 'synthesizer'}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def safe(path):
    """Refuse symlinks in any existing component before resolving a path."""
    path = Path(os.path.abspath(path.expanduser()))
    for component in [*reversed(path.parents), path]:
        require(not component.is_symlink(), f'Symlink refused: {component}')
    return path


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read_json(path):
    safe(path)
    require(path.is_file(), f'Missing JSON record: {path}')
    return json.loads(path.read_text())


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n')
    path.chmod(0o600)


def inventory(root):
    safe(root)
    if not root.exists():
        return None
    require(root.is_dir(), f'Expected directory: {root}')
    result = {}
    for path in sorted(root.rglob('*')):
        require(not path.is_symlink(), f'Symlink refused: {path}')
        require(path.is_dir() or path.is_file(), f'Special file refused: {path}')
        if path.is_file():
            require(path.stat().st_nlink == 1, f'Hardlink refused: {path}')
            result[path.relative_to(root).as_posix()] = {
                'sha256': sha(path.read_bytes()), 'mode': stat.S_IMODE(path.stat().st_mode)}
    return result


def verified(root):
    files = inventory(root)
    require(files is not None, f'Senate package missing: {root}')
    require(RECEIPT in files, f'Unowned package; refusing takeover: {root}')
    manifest = read_json(root / RECEIPT)
    require(manifest.get('owner') == OWNER and manifest.get('schema') == 1,
            'Unknown Senate ownership manifest; refusing takeover')
    actual = {k: v for k, v in files.items() if k != RECEIPT}
    require(actual == manifest['files'], 'Senate package drift (missing, extra, changed bytes or modes); preserve it before repair')
    return manifest


def source_metadata(source):
    commit = subprocess.check_output(['git', '-C', str(source), 'rev-parse', 'HEAD'], text=True).strip()
    paths = ['agents', 'lenses', 'skills', 'templates', 'deploy/codex', 'docs/deploy.md',
             'docs/design/codex-guarded-roles', 'docs/design/codex-install-deploy']
    dirty = subprocess.check_output(['git', '-C', str(source), 'status', '--porcelain', '--', *paths], text=True)
    return {'repository': 'the-senate', 'commit': commit, 'dirty': bool(dirty)}


def copy_resources(source, destination, reference_only=False):
    require(source.is_dir(), f'Missing resource directory: {source}')
    inventory(source)  # Reject links/special files rather than dereferencing them.
    renamed = {}
    for path in sorted(source.rglob('*')):
        if path.is_file() and path.name != '.DS_Store' and '__pycache__' not in path.parts:
            relative = path.relative_to(source)
            out = destination / relative
            if reference_only and path.name.casefold() == 'skill.md':
                out = out.with_name(path.name + '.source')
                renamed[out.relative_to(destination).as_posix()] = relative.as_posix()
            require(not out.exists(), f'Reference filename collision: {out}')
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, out)
            out.chmod(0o755 if path.stat().st_mode & 0o111 else 0o644)
    return renamed


def build(source, payload):
    source = safe(source)
    metadata = source_metadata(source)
    copy_resources(source / 'deploy/codex/senate', payload)
    reference_source_paths = {}
    for name in ('agents', 'lenses', 'skills', 'templates'):
        renamed = copy_resources(source / name, payload / 'assets/source' / name, reference_only=True)
        reference_source_paths.update({f'assets/source/{name}/{dest}': f'{name}/{src}'
                                       for dest, src in renamed.items()})
    for src, dest in (
        ('deploy/codex/senate_install.py', 'scripts/senate_install.py'),
        ('deploy/codex/senate-codex-launch.sh', 'scripts/senate-codex-launch.sh'),
        ('deploy/codex/senate-socrates.py', 'scripts/senate-socrates.py'),
        ('deploy/codex/guarded_runtime.py', 'scripts/guarded_runtime.py'),
        ('deploy/codex/goal_state.py', 'scripts/goal_state.py'),
        ('deploy/codex/frozen_artifacts.py', 'scripts/frozen_artifacts.py'),
        ('deploy/codex/fixtures/outcome-driven-delivery/goal.template.json', 'scripts/fixtures/outcome-driven-delivery/goal.template.json'),
        ('deploy/codex/fixtures/outcome-driven-delivery/frozen-review.template.json', 'scripts/fixtures/outcome-driven-delivery/frozen-review.template.json'),
        ('deploy/codex/fixtures/outcome-driven-delivery/tasks.template.json', 'scripts/fixtures/outcome-driven-delivery/tasks.template.json'),
        ('deploy/codex/test-outcome-driven-delivery.py', 'scripts/test-outcome-driven-delivery.py'),
        ('deploy/codex/runtime_qualification.py', 'scripts/runtime_qualification.py'),
        ('deploy/codex/senate_upgrade.py', 'scripts/senate_upgrade.py'),
        ('deploy/codex/test-tool-catalog.py', 'scripts/test-tool-catalog.py'),
        ('deploy/codex/accept-native-boundary.py', 'scripts/accept-native-boundary.py'),
        ('deploy/codex/accept-automatic-launch.py', 'scripts/accept-automatic-launch.py'),
        ('deploy/codex/accept-guarded-runtime.py', 'scripts/accept-guarded-runtime.py'),
        ('docs/design/codex-guarded-roles/runtime.md', 'references/guarded-runtime.md'),
        ('docs/design/codex-guarded-roles/acceptance.md', 'references/guarded-acceptance.md'),
        ('docs/design/codex-guarded-roles/upgrade-0163.md', 'references/upgrade-0163.md'),
        ('docs/design/codex-guarded-roles/evidence/upgrade-0163.json', 'references/evidence/upgrade-0163.json'),
        ('docs/design/codex-guarded-roles/evidence/crew-acceptance.json', 'references/evidence/crew-acceptance.json'),
        ('docs/design/codex-guarded-roles/evidence/native-boundary.json', 'references/evidence/native-boundary.json'),
        ('docs/design/codex-guarded-roles/evidence/automatic-launch.json', 'references/evidence/automatic-launch.json'),
        ('docs/design/codex-guarded-roles/evidence/automatic-0162.json', 'references/evidence/automatic-0162.json'),
        ('docs/design/codex-guarded-roles/evidence/native-0162.json', 'references/evidence/native-0162.json'),
        ('docs/design/codex-guarded-roles/evidence/crew-0162-attempt.json', 'references/evidence/crew-0162-attempt.json'),
        ('docs/design/codex-guarded-roles/evidence/protocol-0162.json', 'references/evidence/protocol-0162.json'),
        ('docs/deploy.md', 'references/deployment.md'),
        ('docs/design/codex-guarded-roles/assessment.md', 'references/guarded-roles.md'),
        ('docs/design/codex-install-deploy/acceptance.md', 'references/acceptance.md'),
        ('docs/design/codex-install-deploy/deployment.md', 'references/deployment-record.md'),
    ):
        path = source / src
        require(path.is_file() and not path.is_symlink(), f'Missing/linked source: {path}')
        out = payload / dest
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, out)
        out.chmod(0o755 if path.stat().st_mode & 0o111 else 0o644)
    guide = payload / 'references/deployment.md'
    guide.write_text(guide.read_text().replace('design/codex-guarded-roles/assessment.md', 'guarded-roles.md').replace('design/codex-guarded-roles/runtime.md', 'guarded-runtime.md').replace('design/codex-guarded-roles/upgrade-0163.md', 'upgrade-0163.md').replace('design/codex-install-deploy/acceptance.md', 'acceptance.md').replace('design/codex-install-deploy/deployment.md', 'deployment-record.md'))
    runtime = payload / 'references/guarded-runtime.md'
    runtime.write_text(runtime.read_text().replace('../../deploy.md', 'deployment.md').replace('(acceptance.md)', '(guarded-acceptance.md)'))
    guarded_acceptance = payload / 'references/guarded-acceptance.md'
    guarded_acceptance.write_text(guarded_acceptance.read_text().replace('(runtime.md)', '(guarded-runtime.md)'))
    assessment = payload / 'references/guarded-roles.md'
    assessment.write_text(assessment.read_text().replace('(runtime.md)', '(guarded-runtime.md)'))
    acceptance = payload / 'references/acceptance.md'
    acceptance.write_text(acceptance.read_text().replace('](deployment.md)', '](deployment-record.md)').replace('../../deploy.md', 'deployment.md'))
    record = payload / 'references/deployment-record.md'
    record.write_text(record.read_text().replace('../../deploy.md', 'deployment.md'))
    require([p.relative_to(payload).as_posix() for p in payload.rglob('*')
             if p.name.casefold() == 'skill.md'] == ['SKILL.md'],
            'Reference package must expose only its Codex SKILL.md')
    files = inventory(payload)
    write_json(payload / RECEIPT, {'owner': OWNER, 'schema': 1, 'source': metadata,
                                 'guarded_roles_enabled': True, 'shared_guarded_roles_enabled': False,
                                 'guarded_broker_available': True, 'automatic_launch_protocol': 1,
                                 'runtime_qualification_protocol': 1, 'outcome_goal_protocol': 1, 'frozen_review_protocol': 1,
                                 'reference_source_paths': reference_source_paths,
                                 'files': files})
    return verified(payload)


def outside(path, *roots):
    require(all(path != r and r not in path.parents and path not in r.parents for r in roots),
            f'Artifact path overlaps source/target/other artifact: {path}')


def fresh_dir(path):
    safe(path)
    require(not path.exists(), f'Use a fresh artifact directory: {path}')
    path.mkdir(parents=True, mode=0o700)
    path.chmod(0o700)


def plan(args):
    home, output, source = safe(args.home), safe(args.plan), safe(args.source)
    target = home / TARGET
    outside(output, target, source)
    before = inventory(target)
    if before is not None:
        verified(target)
    fresh_dir(output)
    payload = output / 'payload'
    payload.mkdir()
    manifest = build(source, payload)
    after = inventory(payload)
    changes = {'new': [], 'changed': [], 'removed': []}
    for name in sorted(set(before or {}) | set(after)):
        if name not in (before or {}):
            changes['new'].append(name)
        elif name not in after:
            changes['removed'].append(name)
        elif before[name] != after[name]:
            changes['changed'].append(name)
    record = {'schema': 1, 'owner': OWNER, 'home': str(home), 'target': TARGET,
              'source': manifest['source'], 'before': before, 'after': after,
              'changes': changes, 'live_verified': False}
    write_json(output / 'plan.json', record)
    return {'plan': str(output / 'plan.json'), 'source': manifest['source'],
            'counts': {k: len(v) for k, v in changes.items()}, 'target': str(target),
            'shared_files_changed': [], 'guarded_roles_enabled': True,
            'shared_guarded_roles_enabled': False, 'guarded_broker_available': True,
            'automatic_launch_protocol': 1}


@contextmanager
def lock(home):
    parent = safe(home / '.agents/skills')
    parent.mkdir(parents=True, exist_ok=True)
    path = parent / '.senate-install.lock'
    try:
        path.mkdir(mode=0o700)
    except FileExistsError:
        raise ValueError(f'Installer lock exists; inspect interrupted/concurrent operation: {path}')
    try:
        yield
    finally:
        path.rmdir()


def replace(target, payload):
    """Stage on the target filesystem; restore the previous tree on exceptions."""
    stage = Path(tempfile.mkdtemp(prefix='.senate-stage-', dir=target.parent))
    previous = stage / 'previous'
    try:
        if payload is not None:
            shutil.copytree(payload, stage / 'next')
        if target.exists():
            target.rename(previous)
        try:
            if payload is not None:
                (stage / 'next').rename(target)
        except BaseException:
            if previous.exists():
                previous.rename(target)
            raise
    finally:
        shutil.rmtree(stage)


def apply(args):
    directory, backup = safe(args.plan), safe(args.backup)
    record = read_json(directory / 'plan.json')
    require(record.get('owner') == OWNER and record.get('schema') == 1 and record.get('target') == TARGET,
            'Unknown plan contract')
    require(not record['source']['dirty'], 'Dirty source plan; commit/review source and re-plan before apply')
    home = safe(Path(record['home']))
    if args.home is not None:
        require(safe(args.home) == home, 'Plan belongs to a different home; re-plan')
    target = home / TARGET
    outside(backup, target, directory)
    payload = directory / 'payload'
    manifest = verified(payload)
    require(manifest['source'] == record['source'], 'Plan source metadata drift; re-plan')
    require(inventory(payload) == record['after'], 'Plan payload drift; re-plan')
    with lock(home):
        current = inventory(target)
        if current == record['after']:
            return {'status': 'already-current', 'backup_created': False}
        require(current == record['before'], 'Target changed since plan; refusing stale apply')
        if current is not None:
            verified(target)
        fresh_dir(backup)
        if current is not None:
            shutil.copytree(target, backup / 'before')
        write_json(backup / 'backup.json', {'schema': 1, 'owner': OWNER, 'home': str(home),
                   'target': TARGET, 'before': current, 'after': record['after']})
        replace(target, payload)
        installed = verified(target)
    return {'status': 'installed', 'backup': str(backup), 'files': len(record['after']),
            'live_verified': False, 'guarded_roles_enabled': installed.get('guarded_broker_available', False),
            'shared_guarded_roles_enabled': False,
            'automatic_launch_protocol': installed.get('automatic_launch_protocol', 0),
            'outcome_goal_protocol': installed.get('outcome_goal_protocol', 0),
            'frozen_review_protocol': installed.get('frozen_review_protocol', 0)}


def rollback(args):
    backup = safe(args.backup)
    record = read_json(backup / 'backup.json')
    require(record.get('owner') == OWNER and record.get('schema') == 1 and record.get('target') == TARGET,
            'Unknown backup contract')
    home = safe(Path(record['home']))
    if args.home is not None:
        require(safe(args.home) == home, 'Backup belongs to a different home')
    target = home / TARGET
    outside(backup, target)
    payload = backup / 'before' if record['before'] is not None else None
    if payload is not None:
        verified(payload)
        require(inventory(payload) == record['before'], 'Backup drift; refusing rollback')
    with lock(home):
        current = inventory(target)
        if current == record['before']:
            return {'status': 'already-rolled-back'}
        require(current == record['after'], 'Newer install or local drift; refusing rollback')
        replace(target, payload)
    return {'status': 'rolled-back', 'removed_package': payload is None}


def verify(args):
    target = safe(args.home) / TARGET
    manifest = verified(target)
    return {'status': 'verified', 'files': len(manifest['files']), 'source': manifest['source'],
            'guarded_roles_enabled': manifest.get('guarded_broker_available', False),
            'shared_guarded_roles_enabled': False, 'guarded_broker_available': manifest.get('guarded_broker_available', False),
            'automatic_launch_protocol': manifest.get('automatic_launch_protocol', 0),
            'outcome_goal_protocol': manifest.get('outcome_goal_protocol', 0),
            'frozen_review_protocol': manifest.get('frozen_review_protocol', 0), 'live_verified': False}


def doctor(args):
    home = safe(args.home)
    target = home / TARGET
    report = verify(args)
    package = safe(home / '.agents/skills/persona-dispatch')
    issues = []
    if not (package / 'catalog.json').is_file():
        issues.append('Shared persona-dispatch missing; its adapter owner supplies the installation')
    else:
        catalog = read_json(package / 'catalog.json')
        require(catalog.get('schema') == 1 and catalog.get('instruction_layer') == 'task', 'Unknown shared catalog contract')
        for group, folder in (('personas', 'agents'), ('lenses', 'lenses'), ('resources', 'skills')):
            entries = catalog[group]
            if group == 'lenses' and set(entries) != {p.stem for p in (target / 'assets/source/lenses').glob('*.md')}:
                issues.append('Shared lens set differs; refresh the shared persona-dispatch catalog')
            if group == 'personas':
                if set(entries) != SUPPORTED | GUARDED:
                    issues.append('Shared persona set differs; requires an eligibility audit')
                if {k for k,v in entries.items() if v.get('enabled') is True} != SUPPORTED:
                    issues.append('Shared task-level eligibility differs; its guarded roles must remain disabled')
            for name, entry in entries.items():
                relative = Path(entry['file'])
                require(not relative.is_absolute() and '..' not in relative.parts, 'Unsafe shared catalog path')
                asset = safe(package / relative)
                source = target / 'assets/source' / folder / f'{name}.md'
                if not asset.is_file() or sha(asset.read_bytes()) != entry['sha256']:
                    issues.append(f'Shared asset drift: {group}/{name}; the adapter owner supplies repairs')
                if not source.is_file() or sha(source.read_bytes()) != entry['sha256']:
                    issues.append(f'Senate source differs from shared snapshot: {group}/{name}; refresh the shared persona-dispatch catalog')
    report.update({'status': 'ready' if not issues else 'dependency-action-required',
                   'issues': issues, 'shared_files_changed': [],
                   'scope': 'file integrity and adapter/source alignment; no runtime launch or auth probe'})
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    for name in ('plan', 'apply', 'verify', 'doctor', 'rollback'):
        p = commands.add_parser(name)
        p.add_argument('--home', type=Path, default=Path.home() if name not in ('apply', 'rollback') else None,
                       help='Target home (apply/rollback use the exact recorded home)')
        if name == 'plan':
            p.add_argument('--source', type=Path, default=Path(__file__).resolve().parents[2], help='Retained Senate Git checkout; plan only')
        if name in ('plan', 'apply'):
            p.add_argument('--plan', type=Path, required=True, help='Fresh plan directory (plan) or existing plan directory (apply)')
        if name in ('apply', 'rollback'):
            p.add_argument('--backup', type=Path, required=True, help='Fresh backup directory (apply) or retained backup (rollback)')
    args = parser.parse_args()
    try:
        result = globals()[args.command](args)
        print(json.dumps(result, indent=2))
        return 2 if result.get('issues') else 0
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as e:
        print(f'Senate Codex: REFUSED: {e}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
