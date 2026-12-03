#!/usr/bin/env python3
"""Real CLI acceptance in isolated homes/repos; no runtime launch or global install."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
CLI = ROOT / 'deploy/codex/senate_install.py'
PYTHON = os.sys.executable
os.sys.dont_write_bytecode = True


class InstallTests(unittest.TestCase):
    def setUp(self):
        (ROOT / '.scratch').mkdir(exist_ok=True)
        self.workspace = tempfile.TemporaryDirectory(dir=ROOT / '.scratch', prefix='senate-install-')
        self.addCleanup(self.workspace.cleanup)
        self.area = Path(self.workspace.name)
        self.source, self.home = self.area / 'source', self.area / 'home'
        self.source.mkdir()
        for name in ('agents', 'lenses', 'skills', 'templates', 'deploy/codex'):
            shutil.copytree(ROOT / name, self.source / name, ignore=shutil.ignore_patterns('__pycache__'))
        for name in ('docs/deploy.md', 'docs/design/codex-guarded-roles/assessment.md',
                     'docs/design/codex-guarded-roles/runtime.md',
                     'docs/design/codex-guarded-roles/acceptance.md',
                     'docs/design/codex-guarded-roles/upgrade-0163.md',
                     'docs/design/codex-guarded-roles/evidence/upgrade-0163.json',
                     'docs/design/codex-guarded-roles/evidence/crew-acceptance.json',
                     'docs/design/codex-guarded-roles/evidence/automatic-0162.json',
                     'docs/design/codex-guarded-roles/evidence/native-0162.json',
                     'docs/design/codex-guarded-roles/evidence/protocol-0162.json',
                     'docs/design/codex-guarded-roles/evidence/crew-0162-attempt.json',
                     'docs/design/codex-guarded-roles/evidence/native-boundary.json',
                     'docs/design/codex-guarded-roles/evidence/automatic-launch.json',
                     'docs/design/codex-install-deploy/acceptance.md',
                     'docs/design/codex-install-deploy/deployment.md'):
            p = self.source / name
            p.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, p)
        nested = self.source / 'templates/living-architecture/fixtures/nested/tool.sh'
        nested.parent.mkdir(parents=True)
        nested.write_text('#!/bin/sh\nprintf complete-resource\n')
        nested.chmod(0o755)
        self.git('init', '-q')
        self.commit()
        self.home.mkdir()
        self.shared = self.home / '.agents/skills/persona-dispatch'
        self.seed_shared()
        self.config = self.home / '.codex/config.toml'
        self.config.parent.mkdir()
        self.config.write_text('model = "preserved-fixture"\n')
        self.foreign = self.home / '.claude/agents/original.md'
        self.foreign.parent.mkdir(parents=True)
        self.foreign.write_text('preserved-original')
        self.target = self.home / '.agents/skills/senate'
        self.plan = self.area / 'plan'
        self.backup = self.area / 'backup'
        self.shared_before = self.snapshot(self.shared)

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.source), *args], stderr=subprocess.STDOUT)

    def commit(self):
        self.git('add', '.')
        self.git('-c', 'core.hooksPath=/dev/null', '-c', 'user.name=Fixture',
                 '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'fixture')

    def seed_shared(self):
        self.shared.mkdir(parents=True)
        catalog = {'schema': 1, 'instruction_layer': 'task', 'personas': {}, 'lenses': {}, 'resources': {}}
        import hashlib
        for group, folder in [('personas','agents'), ('lenses','lenses'), ('resources','skills')]:
            for src in (self.source / folder).glob('*.md'):
                dest = self.shared / 'assets' / group / src.name
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dest)
                catalog[group][src.stem] = {'file': dest.relative_to(self.shared).as_posix(),
                    'sha256': hashlib.sha256(dest.read_bytes()).hexdigest(),
                    'enabled': src.stem not in ('architect','foreman','code-reviewer')}
        (self.shared / 'catalog.json').write_text(json.dumps(catalog))

    def snapshot(self, root):
        return {str(p.relative_to(root)): (p.read_bytes(), p.stat().st_mode & 0o777)
                for p in root.rglob('*') if p.is_file()}

    def run_cli(self, *args, code=0, cli=CLI):
        result = subprocess.run([PYTHON, str(cli), *map(str,args)], capture_output=True,
                                text=True, timeout=20)
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        self.assertEqual(self.shared_before, self.snapshot(self.shared))
        self.assertEqual(self.config.read_text(), 'model = "preserved-fixture"\n')
        self.assertEqual(self.foreign.read_text(), 'preserved-original')
        return json.loads(result.stdout) if result.stdout else result.stderr

    def make_plan(self, output=None, code=0):
        return self.run_cli('plan', '--source', self.source, '--home', self.home,
                            '--plan', output or self.plan, code=code)

    def apply(self, plan=None, backup=None, code=0):
        return self.run_cli('apply', '--plan', plan or self.plan, '--backup', backup or self.backup, code=code)

    def install(self):
        self.make_plan()
        return self.apply()

    def test_plan_is_target_read_only_and_complete_install_is_repeatable(self):
        before = self.snapshot(self.home)
        result = self.make_plan()
        self.assertEqual(before, self.snapshot(self.home))
        self.assertGreater(result['counts']['new'], 35)
        self.apply()
        self.run_cli('verify', '--home', self.home)
        self.run_cli('doctor', '--home', self.home)
        tool = self.target / 'assets/source/templates/living-architecture/fixtures/nested/tool.sh'
        self.assertEqual(subprocess.check_output([str(tool)]), b'complete-resource')
        self.assertEqual(self.apply()['status'], 'already-current')
        unused = self.area / 'unused-backup'
        self.assertEqual(self.apply(backup=unused)['backup_created'], False)
        self.assertFalse(unused.exists())
        result = self.make_plan(self.area / 'plan-again')
        self.assertEqual(result['counts'], {'new':0, 'changed':0, 'removed':0})

    def test_reference_doctrine_is_preserved_without_second_discoverable_skill(self):
        self.install()
        self.assertEqual([p.relative_to(self.target).as_posix()
                          for p in self.target.rglob('SKILL.md')], ['SKILL.md'])
        reference = self.target/'assets/source/skills/senate/SKILL.md.source'
        self.assertEqual(reference.read_bytes(), (self.source/'skills/senate/SKILL.md').read_bytes())
        receipt = json.loads((self.target/'.senate-manifest.json').read_text())
        self.assertEqual(receipt['reference_source_paths'][reference.relative_to(self.target).as_posix()],
                         'skills/senate/SKILL.md')
        acceptance = (self.target/'references/acceptance.md').read_text()
        self.assertIn('[The deployment guide](deployment.md)', acceptance)
        self.assertIn('[the deployment record](deployment-record.md)', acceptance)
        self.assertTrue((self.target/'references/deployment-record.md').is_file())
        for name in ('guarded-runtime.md', 'guarded-acceptance.md', 'deployment.md'):
            self.assertIn('(upgrade-0163.md)', (self.target/'references'/name).read_text())
        upgrade = self.target/'references/upgrade-0163.md'
        self.assertEqual(upgrade.read_bytes(), (self.source/'docs/design/codex-guarded-roles/upgrade-0163.md').read_bytes())
        evidence = json.loads((self.target/'references/evidence/upgrade-0163.json').read_text())
        self.assertEqual(evidence['codex_version'], '0.163.0')

    def test_mentor_is_passive_exact_payload_without_shared_catalog_entry(self):
        mentor = self.source / 'skills/mentor.md'
        self.assertTrue(mentor.is_file(), 'Canonical passive Mentor resource is required')
        expected = mentor.read_bytes()
        self.assertFalse(expected.startswith(b'---'), 'Mentor must not have skill frontmatter')
        catalog_path = self.shared / 'catalog.json'
        catalog = json.loads(catalog_path.read_text())
        entry = catalog['resources'].pop('mentor')
        (self.shared / entry['file']).unlink()
        catalog_path.write_text(json.dumps(catalog))
        self.shared_before = self.snapshot(self.shared)
        self.make_plan()
        relative = 'assets/source/skills/mentor.md'
        self.assertEqual((self.plan / 'payload' / relative).read_bytes(), expected)
        shutil.rmtree(self.source)
        self.apply()
        self.assertEqual((self.target / relative).read_bytes(), expected)
        receipt = json.loads((self.target / '.senate-manifest.json').read_text())
        import hashlib
        self.assertEqual(receipt['files'][relative]['sha256'], hashlib.sha256(expected).hexdigest())
        self.assertEqual([p.relative_to(self.target).as_posix()
                          for p in self.target.rglob('SKILL.md')], ['SKILL.md'])
        helper = self.target / 'scripts/senate_install.py'
        self.assertFalse(self.run_cli('verify', '--home', self.home, cli=helper)['live_verified'])
        report = self.run_cli('doctor', '--home', self.home, cli=helper)
        self.assertEqual(report['status'], 'ready')
        self.assertEqual(report['issues'], [])

    def test_upgrade_removes_legacy_discovery_path_with_exact_backup(self):
        self.install()
        reference = self.target/'assets/source/skills/senate/SKILL.md.source'
        legacy = reference.with_name('SKILL.md')
        reference.rename(legacy)
        receipt_path = self.target/'.senate-manifest.json'
        receipt = json.loads(receipt_path.read_text())
        old_key = reference.relative_to(self.target).as_posix()
        receipt['files'][legacy.relative_to(self.target).as_posix()] = receipt['files'].pop(old_key)
        receipt.pop('reference_source_paths')
        receipt_path.write_text(json.dumps(receipt))
        receipt_path.chmod(0o600)
        self.run_cli('verify', '--home', self.home)
        before = self.snapshot(self.target)
        update_plan, update_backup = self.area/'discovery-plan', self.area/'discovery-backup'
        self.make_plan(update_plan)
        changes = json.loads((update_plan/'plan.json').read_text())['changes']
        self.assertIn('assets/source/skills/senate/SKILL.md', changes['removed'])
        self.apply(update_plan, update_backup)
        self.assertEqual([p.relative_to(self.target).as_posix()
                          for p in self.target.rglob('SKILL.md')], ['SKILL.md'])
        self.assertEqual(before, self.snapshot(update_backup/'before'))
        self.assertEqual(reference.read_bytes(), (self.source/'skills/senate/SKILL.md').read_bytes())

    def test_payload_and_copied_helpers_survive_source_disposal(self):
        self.make_plan()
        shutil.rmtree(self.source)
        self.apply()
        helper = self.target / 'scripts/senate_install.py'
        self.run_cli('verify', '--home', self.home, cli=helper)
        self.run_cli('doctor', '--home', self.home, cli=helper)
        gate = self.target / 'scripts/senate-codex-launch.sh'
        status = subprocess.run([str(gate), 'status'], capture_output=True)
        self.assertEqual(status.returncode, 0)
        self.assertTrue(json.loads(status.stdout)['guarded_roles_enabled'])
        self.assertEqual(json.loads(status.stdout)['automatic_launch_protocol'], 1)
        runtime = self.target / 'scripts/guarded_runtime.py'
        self.assertTrue(runtime.is_file())
        standalone = subprocess.run([PYTHON, str(runtime), 'status'], capture_output=True)
        self.assertEqual(standalone.returncode, 0)
        self.assertTrue(json.loads(standalone.stdout)['guarded_roles_enabled'])
        self.assertTrue((self.target / 'references/guarded-runtime.md').is_file())
        socrates = subprocess.run([PYTHON, str(self.target / 'scripts/senate-socrates.py'),
                                  '--print-prompt'], capture_output=True, text=True)
        self.assertEqual(socrates.returncode, 0, socrates.stderr)
        self.assertIn(str(self.target / 'assets/source/lenses/engineering.md'), socrates.stdout)
        verified=self.run_cli('verify','--home',self.home,cli=helper)
        self.assertTrue(verified['guarded_roles_enabled'])
        self.assertFalse(verified['shared_guarded_roles_enabled'])
        self.assertEqual(verified['automatic_launch_protocol'], 1)
        charters=subprocess.check_output([PYTHON,'-c',
            'import runpy,sys,json; print(json.dumps(sorted(runpy.run_path(sys.argv[1])["charters"]())))',str(runtime)])
        self.assertEqual(json.loads(charters),['architect','code-reviewer','coder','explore','foreman'])
        self.run_cli('rollback', '--backup', self.backup, cli=helper)
        self.assertFalse(self.target.exists())

    def test_conflicting_package_and_linked_ancestors_are_not_taken_over(self):
        self.target.mkdir()
        (self.target / 'user.md').write_text('mine')
        self.make_plan(code=1)
        self.assertEqual((self.target/'user.md').read_text(), 'mine')
        shutil.rmtree(self.target)
        foreign = self.area / 'foreign'
        foreign.mkdir()
        self.target.symlink_to(foreign)
        self.make_plan(code=1)
        self.assertEqual(list(foreign.iterdir()), [])
        self.target.unlink()
        (self.home / 'linked-home').symlink_to(foreign)
        self.run_cli('plan', '--source', self.source, '--home', self.home / 'linked-home',
                     '--plan', self.area / 'p', code=1)

    def test_owned_drift_is_refused_and_not_repaired(self):
        self.install()
        p = self.target/'assets/source/lenses/engineering.md'
        p.write_text('local change')
        self.run_cli('verify', '--home', self.home, code=1)
        self.make_plan(self.area / 'replan', code=1)
        self.run_cli('rollback', '--backup', self.backup, code=1)
        self.assertEqual(p.read_text(), 'local change')

    def test_extra_missing_and_mode_drift_are_detected(self):
        self.install()
        p = self.target/'SKILL.md'
        old = p.read_bytes()
        p.unlink()
        self.run_cli('verify', '--home', self.home, code=1)
        p.write_bytes(old)
        p.chmod(0o755)
        self.run_cli('verify', '--home', self.home, code=1)
        p.chmod(0o644)
        extra = self.target/'unexpected'
        extra.write_text('unexpected')
        self.run_cli('verify', '--home', self.home, code=1)
        extra.unlink()
        self.run_cli('verify', '--home', self.home)

    def test_stale_plan_and_tampered_payload_are_refused(self):
        self.make_plan()
        self.target.mkdir()
        self.apply(code=1)
        self.assertFalse(self.backup.exists())
        self.target.rmdir()
        p = self.plan/'payload/SKILL.md'
        p.write_text('tamper')
        self.apply(code=1)
        self.assertFalse(self.target.exists())

    def test_dirty_source_cannot_apply(self):
        (self.source/'lenses/engineering.md').write_text('uncommitted change')
        result = self.make_plan()
        self.assertTrue(result['source']['dirty'])
        self.apply(code=1)
        self.assertFalse(self.target.exists())

    def test_update_prunes_removed_assets_and_rollback_restores_exact_package(self):
        self.install()
        before = self.snapshot(self.target)
        old = self.source/'templates/living-architecture/fixtures/nested/tool.sh'
        old.unlink()
        (self.source/'templates/living-architecture/new.txt').write_text('new')
        self.commit()
        plan2, backup2 = self.area/'update-plan', self.area/'update-backup'
        result = self.make_plan(plan2)
        self.assertIn('assets/source/templates/living-architecture/fixtures/nested/tool.sh',
                      json.loads((plan2/'plan.json').read_text())['changes']['removed'])
        self.apply(plan2, backup2)
        self.assertFalse((self.target/'assets/source/templates/living-architecture/fixtures/nested/tool.sh').exists())
        self.run_cli('rollback', '--backup', self.backup, code=1)
        self.run_cli('rollback', '--backup', backup2)
        self.assertEqual(before, self.snapshot(self.target))
        self.assertEqual(self.run_cli('rollback', '--backup', backup2)['status'], 'already-rolled-back')

    def test_tampered_backup_is_refused(self):
        self.install()
        (self.source/'templates/living-architecture/new.txt').write_text('new')
        self.commit()
        plan2, backup2 = self.area/'update-plan', self.area/'update-backup'
        self.make_plan(plan2)
        self.apply(plan2, backup2)
        (backup2/'before/SKILL.md').write_text('tampered backup')
        current = self.snapshot(self.target)
        self.run_cli('rollback', '--backup', backup2, code=1)
        self.assertEqual(current, self.snapshot(self.target))

    def test_wrong_home_override_and_concurrent_lock_are_refused(self):
        self.make_plan()
        self.run_cli('apply', '--plan', self.plan, '--backup', self.backup,
                     '--home', self.area/'different-home', code=1)
        lock = self.home/'.agents/skills/.senate-install.lock'
        lock.mkdir()
        self.apply(code=1)
        self.assertFalse(self.backup.exists())
        lock.rmdir()
        self.apply()

    def test_source_symlink_and_target_hardlink_are_refused(self):
        (self.source/'templates/linked').symlink_to(self.source/'lenses/engineering.md')
        self.make_plan(code=1)
        (self.source/'templates/linked').unlink()
        self.install_plan = self.area/'clean-plan'
        self.make_plan(self.install_plan)
        self.apply(self.install_plan)
        os.link(self.target/'SKILL.md', self.target/'linked.md')
        self.run_cli('verify', '--home', self.home, code=1)

    def test_shared_snapshot_drift_reports_owner_without_rewriting(self):
        (self.source/'lenses/engineering.md').write_text('reviewed lens change')
        self.commit()
        self.install()
        result = self.run_cli('doctor', '--home', self.home, code=2)
        self.assertTrue(any('lenses/engineering' in i and 'persona-dispatch' in i for i in result['issues']))

    def test_missing_shared_adapter_does_not_block_reference_install(self):
        shutil.rmtree(self.shared)
        self.shared_before = {}
        self.install()
        self.run_cli('verify', '--home', self.home)
        result = self.run_cli('doctor', '--home', self.home, code=2)
        self.assertIn('missing', result['issues'][0])

    def test_guarded_eligibility_is_not_accepted_even_with_correct_hashes(self):
        p = self.shared/'catalog.json'
        data = json.loads(p.read_text())
        data['personas']['architect']['enabled'] = True
        p.write_text(json.dumps(data))
        self.shared_before = self.snapshot(self.shared)
        self.install()
        result = self.run_cli('doctor', '--home', self.home, code=2)
        self.assertTrue(any('guarded roles' in i for i in result['issues']))

    def test_replacement_failure_restores_old_tree(self):
        spec = importlib.util.spec_from_file_location('senate_installer', CLI)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.install()
        before = self.snapshot(self.target)
        payload = self.plan/'payload'
        rename = Path.rename
        def fail_next(path, dest):
            if path.name == 'next':
                raise OSError('fixture replacement failure')
            return rename(path, dest)
        with patch.object(Path, 'rename', fail_next):
            with self.assertRaises(OSError):
                module.replace(self.target, payload)
        self.assertEqual(before, self.snapshot(self.target))


if __name__ == '__main__':
    unittest.main(verbosity=2)
