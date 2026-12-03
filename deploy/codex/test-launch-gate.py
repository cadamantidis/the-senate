#!/usr/bin/env python3
"""Operator entrypoint tests; no live model/Orca or existing session mutations."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
GATE = ROOT / 'deploy/codex/senate-codex-launch.sh'


class LaunchTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(dir=ROOT/'.scratch');self.addCleanup(self.temp.cleanup)
        self.area=Path(self.temp.name);self.sentinel=self.area/'called'
        self.env=os.environ.copy()
        self.env['PATH']=str(self.area)+os.pathsep+self.env['PATH']
        self.env['SENATE_SENTINEL']=str(self.sentinel)
        for name in ('codex','orca','sudo'):
            path=self.area/name
            path.write_text('#!/bin/sh\nprintf called >> "$SENATE_SENTINEL"\nexit 91\n');path.chmod(0o755)

    def invoke(self,*args):
        result=subprocess.run(['/bin/sh',str(GATE),*args],env=self.env,capture_output=True,text=True,timeout=5)
        self.assertFalse(self.sentinel.exists(),'invalid request invoked a runtime')
        return result

    def test_status_is_available_without_launch(self):
        got=self.invoke('status');self.assertEqual(got.returncode,0)
        d=json.loads(got.stdout);self.assertTrue(d['guarded_roles_enabled'])
        self.assertEqual(d['roles']['code-reviewer'],'foreman-owned-only')
        self.assertEqual(d['transport'],'private-stdio')
        self.assertEqual(d['automatic_launch_protocol'], 1)
        self.assertFalse(d['advisory_launcher_available'])

    def test_help(self):
        for flag in ('-h','--help'):
            r=self.invoke(flag);self.assertEqual(r.returncode,0);self.assertIn('--worktree',r.stdout)

    def test_reviewer_cannot_launch_with_claimed_owner(self):
        for args in ((),('--owner','foreman'),('--session','fake'),('--worktree',str(ROOT))):
            r=self.invoke('code-reviewer',*args);self.assertEqual(r.returncode,78)
            self.assertIn('live Foreman',r.stderr)

    def test_invalid_role_arguments_are_inert(self):
        for role in ('architect','foreman','crew'):
            for args in ((),('--enable-guarded',),('--owner','foreman'),('--advisory',),
                         ('--unsupported-runtime-option',)):
                r=self.invoke(role,*args);self.assertNotEqual(r.returncode,0)

    def test_partial_automatic_launch_contract_is_inert(self):
        for args in (('--ready-file', '/abs/ready'), ('--control-file', '/abs/control'),
                     ('--launch-nonce', 'a-launch-nonce-1234'),
                     ('--ready-file', '/abs/ready', '--control-file', '/abs/control',
                      '--launch-nonce', 'short', '--audit-file', '/abs/audit')):
            result = self.invoke('architect', '--worktree', str(ROOT), *args)
            self.assertEqual(result.returncode, 78)

    def test_no_terminal_or_session_passthrough(self):
        for args in ((),('send','--handle','term_fake'),('bind',),('resume',),('fork',),('close',),
                     ('worker-start',),('status','--enable-guarded'),('--help','foreman'),
                     ('status; codex',),('$(orca status)',),('status\nforeman',),('sh','-c','codex')):
            self.assertEqual(self.invoke(*args).returncode,64)


if __name__=='__main__':unittest.main(verbosity=2)
