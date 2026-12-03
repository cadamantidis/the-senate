#!/usr/bin/env python3
"""Launcher boundary checks; model behavior needs separate live acceptance."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('socrates', ROOT / 'deploy/codex/senate-socrates.py')
launch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(launch)


class SocratesTests(unittest.TestCase):
    def setUp(self):
        (ROOT / '.scratch').mkdir(exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(dir=ROOT / '.scratch', prefix='socrates-')
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name)

    def test_custom_execution_preserves_worktree_and_literal_topic(self):
        worktree = self.area / 'work tree with spaces'
        worktree.mkdir()
        topic = 'a "$HOME" and $(touch should-not-exist) goal\nsecond line'
        with patch.object(launch.os, 'execvp') as execute:
            launch.main(['--worktree', str(worktree), '--topic', topic])
        command = execute.call_args.args[1]
        self.assertEqual(command[:3], ['codex', '--cd', str(worktree)])
        self.assertEqual(command[-1], 'Initial user goal:\n' + topic)
        self.assertNotIn('--model', command)
        self.assertFalse((worktree / 'should-not-exist').exists())
        config = tomllib.loads(command[4])
        self.assertIn('Mentor instructions for this task only:', config['developer_instructions'])
        self.assertIn('ask one useful', config['developer_instructions'])
        self.assertIn('question at a time', config['developer_instructions'])
        self.assertIn('provided concrete authorization for the next work, reuse it', config['developer_instructions'])
        self.assertIn('ask once for the specific missing permission', config['developer_instructions'])
        self.assertIn('native independent Orca session/worktree', config['developer_instructions'])
        self.assertIn('explicit execution assignment', config['developer_instructions'])
        self.assertIn('preserve the original interview and evidence', config['developer_instructions'])
        self.assertNotIn('default to Analyst', config['developer_instructions'])

    def test_discovery_and_handoff_contracts_are_explicit_in_composed_prompt(self):
        prompt = launch.compose(ROOT)
        required = [
            'discovery mode',
            'do not create a worker or implement anything',
            'provided concrete authorization for the next work, reuse it',
            'ask once for the specific missing permission',
            'explicit execution assignment',
            'native independent Orca session/worktree',
            'supervised worker dispatch',
            'requested agent/team/model',
            'already supported and appropriate',
        ]
        for value in required:
            self.assertIn(value, prompt)
        self.assertIn(str(ROOT / 'lenses/engineering.md'), prompt)
        self.assertIn(str(ROOT / 'lenses/business.md'), prompt)
        self.assertIn(str(ROOT / 'lenses/academic.md'), prompt)
        self.assertIn(str(ROOT / 'lenses/personal.md'), prompt)

    def test_native_orca_route_uses_single_launch_and_exact_target(self):
        with patch.dict(os.environ, {'ORCA_CLI_COMMAND': 'custom-orca'}), \
                patch.object(launch.subprocess, 'run') as run:
            run.return_value.returncode = 7
            self.assertEqual(launch.main(['--orca', '--worktree', str(self.area),
                                         '--model', 'gpt-6.1-sol']), 7)
        run.assert_called_once()
        command = run.call_args.args[0]
        self.assertEqual(command[:5], ['custom-orca', 'agent', 'launch', '--agent', 'codex'])
        self.assertEqual(command[command.index('--worktree') + 1], 'path:' + str(self.area))
        self.assertEqual(command[-2:], ['--model', 'gpt-6.1-sol'])
        self.assertIn(launch.START, command[command.index('--prompt') + 1])

    def test_generated_config_and_native_prompt_preserve_complete_contract(self):
        # Inspect the actual serialized config and native argv, not just compose().
        # This proves transport/coverage; receiver behavior requires a native trial.
        for lens, topic in (
            ('engineering', 'Implement the accepted design in its repository'),
            ('business', 'Prepare the agreed strategy in an independent session'),
            ('academic', 'Research the agreed question and cite primary evidence'),
            ('personal', 'Create the agreed practice plan without a Git repository'),
        ):
            with self.subTest(lens=lens), patch.object(launch.os, 'execvp') as execute, \
                    patch.object(launch.subprocess, 'run') as run:
                run.return_value.returncode = 0
                launch.main(['--worktree', str(self.area), '--topic', topic])
                local = execute.call_args.args[1]
                instructions = tomllib.loads(local[4])['developer_instructions']
                self.assertEqual(launch.main(['--orca', '--worktree', str(self.area),
                                             '--topic', topic]), 0)
                native = run.call_args.args[0]
                self.assertEqual(native[native.index('--prompt') + 1],
                                 instructions + '\n' + local[-1])
                self.assertNotIn('--config', native)
                self.assertNotIn('--model', native)
                charter = (ROOT / 'agents/socrates.md').read_text().split('\n---\n', 1)[1]
                charter = charter.split('## Filing to the backlog', 1)[0].strip()
                self.assertIn(charter, instructions)
                self.assertIn('without repeating approval', instructions)
                self.assertIn('it does not restart discovery unless a material new gap', instructions)
                self.assertIn('independently read back the destination', instructions)
                self.assertIn('original conversation still\nsurvives', instructions)
                self.assertIn('Git is not\na universal prerequisite', instructions)
                self.assertIn('No model request means retain the configured model', instructions)
                self.assertIn('explicit execution assignment or established role takes precedence',
                              instructions)

    def test_uncertain_native_delivery_is_not_retried(self):
        with patch.object(launch.subprocess, 'run', side_effect=OSError('uncertain delivery')) as run, \
                patch.object(launch.os, 'execvp') as execute:
            self.assertEqual(launch.main(['--orca', '--worktree', str(self.area)]), 1)
        run.assert_called_once()
        execute.assert_not_called()

    def test_source_and_copied_package_use_their_own_resources(self):
        installed = self.area / 'package'
        (installed / 'scripts').mkdir(parents=True)
        destination = installed / 'scripts/senate-socrates.py'
        shutil.copyfile(spec.origin, destination)
        for group in ('agents', 'lenses', 'skills'):
            shutil.copytree(ROOT / group, installed / 'assets/source' / group)
        with patch.object(launch, '__file__', str(destination)):
            self.assertEqual(launch.resources(), installed / 'assets/source')
            prompt = launch.compose(launch.resources())
        self.assertIn(str(installed / 'assets/source/lenses/business.md'), prompt)
        self.assertIn(str(installed / 'assets/source/lenses/engineering.md'), prompt)
        self.assertIn(str(installed / 'assets/source/lenses/academic.md'), prompt)
        self.assertIn(str(installed / 'assets/source/lenses/personal.md'), prompt)
        self.assertNotIn('tools: Read', prompt)
        self.assertNotIn('Filing to the backlog', prompt)
        self.assertNotIn('default to Analyst', prompt)
        self.assertIn('next role or destination', prompt)
        self.assertIn('provided concrete authorization for the next work, reuse it', prompt)
        self.assertIn('explicit execution assignment', prompt)
        self.assertIn('native independent Orca session/worktree', prompt)
        mentor = (ROOT / 'skills/mentor.md').read_text().split('```text\n')[1].split('\n```')[0]
        self.assertIn(mentor, prompt)

    def test_missing_lens_refuses_before_runtime_launch(self):
        for group in ('agents', 'lenses', 'skills'):
            shutil.copytree(ROOT / group, self.area / group)
        (self.area / 'lenses/personal.md').unlink()
        with patch.object(launch, 'resources', return_value=self.area), \
                patch.object(launch.os, 'execvp') as execute:
            self.assertEqual(launch.main([]), 1)
        execute.assert_not_called()

    def test_inspection_never_launches(self):
        with patch('builtins.print') as output, patch.object(launch.os, 'execvp') as execute, \
                patch.object(launch.subprocess, 'run') as run:
            self.assertEqual(launch.main(['--print-prompt', '--orca']), 0)
        execute.assert_not_called()
        run.assert_not_called()
        self.assertIn('Initial lens: none', output.call_args.args[0])


if __name__ == '__main__':
    unittest.main()
