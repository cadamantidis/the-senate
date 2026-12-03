#!/usr/bin/env python3
"""Policy, identity and lifecycle regressions; no model or existing session calls."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
(ROOT / '.scratch').mkdir(exist_ok=True)
spec = importlib.util.spec_from_file_location('guarded_runtime', ROOT / 'deploy/codex/guarded_runtime.py')
g = importlib.util.module_from_spec(spec);sys.modules[spec.name] = g;spec.loader.exec_module(g)
acceptance_spec = importlib.util.spec_from_file_location('accept_guarded_runtime', ROOT / 'deploy/codex/accept-guarded-runtime.py')
h = importlib.util.module_from_spec(acceptance_spec);sys.modules[acceptance_spec.name] = h;acceptance_spec.loader.exec_module(h)


class FileTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT / '.scratch')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.files = g.Files(self.root, ['deploy/codex'])
        self.addCleanup(self.files.close)

    def test_seats_design_only_and_coder_source(self):
        for role in ('architect', 'foreman'):
            self.files.write(role, 'docs/design/design.md', 'design')
            self.files.write(role, '.scratch/brief.md', 'brief')
            for path in ('app.py','docs/design/app.py','.scratch/run.sh','README.md','docs/design/x.md/../../x.md'):
                with self.subTest(role=role,path=path),self.assertRaises(g.Denied):
                    self.files.write(role,path,'bad')
        self.files.write('coder','src/app.py','print(1)')
        self.assertEqual(self.files.read('src/app.py'),'print(1)')
        for role in ('explore','code-reviewer'):
            with self.assertRaises(g.Denied):self.files.write(role,'docs/design/a.md','bad')

    def test_traversal_absolute_credentials_and_protected_runtime(self):
        for path in ('../out','/tmp/out','x/../out','x//out','x/./out','.git/config','.codex/config.toml',
                     '.claude/hooks.json','AGENTS.md','nested/CLAUDE.md','.env','.env.production',
                     'Deploy/CodeX/guarded_runtime.py','deploy/codex/guarded_runtime.py','docs/design/control\n.md'):
            with self.subTest(path=path),self.assertRaises(g.Denied):self.files.write('coder',path,'bad')

    def test_symlinks_hardlinks_special_files(self):
        (self.root/'outside').write_text('unchanged')
        (self.root/'link').symlink_to(self.root/'outside')
        (self.root/'directory').symlink_to(self.root,target_is_directory=True)
        os.link(self.root/'outside',self.root/'hard')
        os.mkfifo(self.root/'fifo')
        for path in ('link','directory/out','hard','fifo'):
            for operation in (lambda:self.files.read(path),lambda:self.files.write('coder',path,'bad')):
                with self.subTest(path=path),self.assertRaises((g.Denied,OSError)):operation()
        self.assertEqual((self.root/'outside').read_text(),'unchanged')
        self.assertNotIn('link',{i['path'] for i in self.files.list()})

    def test_atomic_replace_does_not_follow_new_hardlink(self):
        self.files.write('coder','app.py','first')
        old = os.open(self.root/'app.py',os.O_RDONLY)
        try:
            self.files.write('coder','app.py','second')
            self.assertEqual(os.read(old,100),b'first')
            self.assertEqual((self.root/'app.py').read_text(),'second')
        finally:os.close(old)

    def test_root_replacement_refused(self):
        displaced=self.root.with_name(self.root.name+'-old')
        self.root.rename(displaced);self.root.mkdir()
        try:
            with self.assertRaises(g.Denied):self.files.write('coder','x','bad')
        finally:
            self.root.rmdir();displaced.rename(self.root)


class InstructionTests(unittest.TestCase):
    def test_required_checks_are_acceptance_gates_not_red_green_tests(self):
        charter = '2. Red. Run the acceptance test and make it fail before implementation.'
        instructions = g.guarded_instructions(charter, '/checkout', 'coder', {'value': None})
        self.assertIn('overrides any charter step that says to make an acceptance check fail first',
                      instructions)
        self.assertIn('Write the required artifacts before invoking their checks', instructions)
        self.assertIn('A failed required check poisons that task', instructions)
        self.assertIn('separate operator-provided nonrequired development check', instructions)


class FakeProcess:
    dead = False
    def poll(self):return 1 if self.dead else None


class AutomaticLaunchTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT / '.scratch')
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name)
        self.repo = self.area / 'repo'; self.repo.mkdir()
        self.private = self.area / 'launch'; self.private.mkdir(mode=0o700)
        self.nonce = 'a-test-launch-nonce-1234'

    def control(self, **changes):
        path = self.private / 'request.json'
        value = {'schema': 1, 'nonce': self.nonce, 'text': 'A multiline\noperator request.'}
        value.update(changes)
        g.private_receipt(path, value)
        return path

    def test_private_external_new_paths_and_receipts(self):
        path = g.private_launch_path(self.private / 'ready.json', self.repo)
        g.private_receipt(path, {'status': 'policy_ready'})
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        with self.assertRaises(g.Denied):g.private_launch_path(path, self.repo)
        self.repo.chmod(0o700)
        with self.assertRaises(g.Denied):g.private_launch_path(self.repo / 'control', self.repo)
        self.private.chmod(0o755)
        with self.assertRaises(g.Denied):g.private_launch_path(self.private / 'control', self.repo)

    def test_one_shot_request_preserves_prose_and_verifies_nonce(self):
        path = self.control()
        self.assertEqual(g.await_launch_control(path, self.nonce, 1), 'A multiline\noperator request.')
        with self.assertRaises(g.Denied):g.await_launch_control(path, 'a-different-nonce', 1)

    def test_control_rejects_public_links_and_arbitrary_interface(self):
        path = self.control(argv=['sh'], role='coder')
        with self.assertRaises(g.Denied):g.await_launch_control(path, self.nonce, 1)
        path.unlink(); path = self.control()
        path.chmod(0o644)
        with self.assertRaises(g.Denied):g.await_launch_control(path, self.nonce, 1)
        path.chmod(0o600)
        link = self.private / 'linked.json'; link.symlink_to(path)
        with self.assertRaises(OSError):g.await_launch_control(link, self.nonce, 1)
        link.unlink(); os.link(path, link)
        with self.assertRaises(g.Denied):g.await_launch_control(path, self.nonce, 1)

    def test_missing_control_fails_closed_on_timeout(self):
        with patch.object(g.time, 'monotonic', side_effect=[0, 2]):
            with self.assertRaises(g.Denied):
                g.await_launch_control(self.private / 'absent.json', self.nonce, 1)


class FakeRpc:
    def __init__(self):self.proc=FakeProcess();self.cwd='/inert';self.failure=None;self.sent=[];self.starts=[]
    def send(self,m):self.sent.append(m)
    def close(self):self.proc.dead=True
    def call(self,method,params,**kwargs):
        if method=='thread/start':
            self.starts.append(params)
            return {'thread':{'id':'thread_'+str(len(self.starts))}, 'model':params['model'],
                    'modelProvider':'openai','approvalPolicy':'never','sandbox':{'type':'readOnly','networkAccess':False},'cwd':self.cwd}
        if method=='mcpServerStatus/list':return {'data':[], 'nextCursor':None}
        if method=='turn/interrupt':return {}
        raise AssertionError('Unexpected RPC '+method)


class BrokerTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(dir=ROOT/'.scratch');self.addCleanup(self.temp.cleanup)
        self.rpc=FakeRpc();self.b=g.Broker(self.temp.name,self.rpc,'gpt-6.1-sol',{},checks={'unit':lambda:{'exit_code':0}})
        self.addCleanup(self.b.close)
        self.arch=self.b.start('architect');self.fore=self.b.start('foreman')
        self.arch.turn='a';self.fore.turn='f';self.sequence=0

    def invoke(self,s,tool,**args):
        self.sequence+=1
        return self.b.operation({'threadId':s.identity.thread,'turnId':s.turn,'callId':str(self.sequence),
                                 'namespace':None,'tool':tool,'arguments':args})

    def test_policy_on_every_role_and_no_spoof_fields(self):
        for session in (self.arch,self.fore):
            self.assertEqual(self.invoke(session,'senate_write',path='docs/design/a.md',text='a')['path'],'docs/design/a.md')
            with self.assertRaises(g.Denied):self.invoke(session,'senate_write',path='app.py',text='bad')
            with self.assertRaises(g.Denied):self.invoke(session,'senate_write',path='app.py',text='bad',role='coder')
            for tool in ('exec_command','write_stdin','apply_patch','orca','senate_check'):
                with self.assertRaises(g.Denied):self.invoke(session,tool,name='unit')

    def test_mcp_inventory_fails_closed_before_role_registration(self):
        original = self.rpc.call
        for inventory in ({'data':[{'name':'unexpected'}]}, {'data':[], 'nextCursor':'more'}, {}):
            with patch.object(self.rpc, 'call', side_effect=lambda method, params, **kw:
                    inventory if method == 'mcpServerStatus/list' else original(method, params, **kw)):
                with self.assertRaises(g.Denied):self.b.start('coder', self.arch.identity.thread)
        self.assertEqual(len(self.b.sessions), 2)

    def test_leaf_cannot_dispatch_and_only_foreman_creates_reviewer(self):
        with self.assertRaises(g.Denied):self.b.start('code-reviewer')
        with self.assertRaises(g.Denied):self.b.start('code-reviewer',self.arch.identity.thread)
        reviewer=self.b.start('code-reviewer',self.fore.identity.thread);reviewer.turn='r'
        coder=self.b.start('coder',self.arch.identity.thread);coder.turn='c'
        for leaf in (reviewer,coder):
            for tool,args in [('senate_dispatch',{'role':'coder','brief':'hello'}),
                              ('senate_send_peer',{'role':'architect','text':'hello'})]:
                with self.assertRaises(g.Denied):self.invoke(leaf,tool,**args)
        self.assertEqual(reviewer.identity.owner,self.fore.identity.thread)
        self.assertNotIn('senate_write',{t['name'] for t in self.rpc.starts[-2]['dynamicTools']})

    def test_reviewer_report_returns_to_its_foreman_tool_only(self):
        self.b.turn=lambda session,text:'private reviewer findings'
        got=self.invoke(self.fore,'senate_dispatch',role='code-reviewer',brief='Review conformance')
        self.assertEqual(got['report'],'private reviewer findings')
        self.assertEqual(self.arch.messages,[])
        reviewer=[s for s in self.b.sessions.values() if s.identity.role=='code-reviewer'][0]
        self.assertFalse(reviewer.alive)
        with self.assertRaises(g.Denied):self.invoke(self.arch,'senate_dispatch',role='code-reviewer',brief='Review')

    def test_coder_output_not_forwarded_as_source_meaning(self):
        def run(child,text):
            child.changed.add('app.py')
            child.turns.append({'turn': child.turn, 'transport_status': 'completed'})
            return 'raw source secret'
        self.b.turn=run
        got=self.invoke(self.arch,'senate_dispatch',role='coder',brief='Implement')
        self.assertEqual(got,{'role':'coder','task_id':None,'transport_status':'completed',
            'task_status':'unverified','status':'incomplete','reason_codes':['uncontracted'],
            'files':['app.py'],'checks':[]})

    def test_stale_unknown_duplicate_dead_and_namespace_identity(self):
        p={'threadId':self.arch.identity.thread,'turnId':'a','callId':'one','tool':'senate_list','namespace':None,'arguments':{'path':''}}
        self.b.operation(p)
        with self.assertRaises(g.Denied):self.b.operation(p)
        for field,value in [('threadId','invented'),('turnId','old'),('namespace','spoof')]:
            q={**p,'callId':field,field:value}
            with self.assertRaises(g.Denied):self.b.operation(q)
        self.arch.alive=False
        with self.assertRaises(g.Denied):self.invoke(self.arch,'senate_list',path='')
        self.rpc.proc.dead=True
        with self.assertRaises(g.Denied):self.invoke(self.fore,'senate_list',path='')

    def test_peer_mailbox_cannot_target_arbitrary_handle_or_read_output(self):
        calls=[]
        def deliver(s,text, **lineage):
            calls.append((s.identity.role,text))
            s.turns.append({'turn':s.turn,'transport_status':'completed'})
            return 'not leaked'
        self.b.turn=deliver
        got=self.invoke(self.arch,'senate_send_peer',role='foreman',text='Build the approved design')
        self.assertEqual(got,{'delivered':True,'role':'foreman','transport_status':'completed',
            'task_status':'unverified','status':'incomplete','reason_codes':['uncontracted']})
        self.assertEqual(calls,[('foreman','Build the approved design')])
        for role in ('term_fake','code-reviewer','architect'):
            with self.assertRaises(g.Denied):self.invoke(self.arch,'senate_send_peer',role=role,text='hello')
        for text in ('/clear','!sh','line\nline','\x1bcommand'):
            with self.assertRaises(g.Denied):self.invoke(self.arch,'senate_send_peer',role='foreman',text=text)
        self.fore.alive=False
        with self.assertRaises(g.Denied):self.invoke(self.arch,'senate_send_peer',role='foreman',text='hello')

    def test_partial_child_failure_revokes_identity(self):
        def fail(child,*a):
            child.turns.append({'turn':child.turn,'transport_status':'failed'})
            raise g.Denied('failed launch')
        self.b.turn=fail
        got=self.invoke(self.fore,'senate_dispatch',role='coder',brief='Implement')
        self.assertEqual(got['transport_status'],'failed')
        self.assertEqual(got['task_status'],'failed')
        self.assertEqual(got['reason_codes'],['runtime_failed','uncontracted'])
        self.assertFalse(self.b.sessions['thread_3'].alive)

    def test_saturated_leaf_fanout_is_denied_without_blocking_callbacks(self):
        for _ in range(4):self.assertTrue(self.b.leaf_slots.acquire(blocking=False))
        with self.assertRaises(g.Denied):self.invoke(self.fore,'senate_dispatch',role='coder',brief='Implement')
        self.assertEqual(self.invoke(self.fore,'senate_list',path=''),[])
        for _ in range(4):self.b.leaf_slots.release()

    def test_stale_completion_does_not_settle_current_turn(self):
        self.b.event({'method':'turn/completed','params':{'threadId':self.arch.identity.thread,'turn':{'id':'old','status':'completed'}}})
        self.assertFalse(self.arch.completed.is_set())
        self.b.event({'method':'turn/completed','params':{'threadId':self.arch.identity.thread,'turn':{'id':'a','status':'completed'}}})
        self.assertTrue(self.arch.completed.is_set())

    def test_operation_registered_before_completion_settles_after_completion(self):
        release = threading.Event()
        original_respond = self.b.respond
        def delayed(message, operation=None):
            self.assertTrue(release.wait(1))
            return original_respond(message, operation)
        self.b.respond = delayed
        self.arch.turn = None
        original_call = self.rpc.call
        def ordered_call(method, params, **kwargs):
            if method != 'turn/start':
                return original_call(method, params, **kwargs)
            turn = 'race-turn'
            self.b.event({'method':'turn/started','params':{'threadId':self.arch.identity.thread,
                'turn':{'id':turn}}})
            self.b.event({'id':501,'method':'item/tool/call','params':{'threadId':self.arch.identity.thread,
                'turnId':turn,'callId':'before-completion','tool':'senate_list','namespace':None,
                'arguments':{'path':''}}})
            self.b.event({'method':'turn/completed','params':{'threadId':self.arch.identity.thread,
                'turn':{'id':turn,'status':'completed'}}})
            threading.Timer(0.05, release.set).start()
            return {'turn':{'id':turn}}
        self.rpc.call = ordered_call
        started = time.monotonic()
        self.assertEqual(self.b.turn(self.arch, 'hello'), '')
        self.assertGreaterEqual(time.monotonic()-started, 0.04)
        operation = next(o for o in self.b.operations if o['call']=='before-completion')
        self.assertEqual((operation['operation_status'], operation['delivery']), ('completed','sent'))
        self.assertEqual(self.arch.turns[-1]['transport_status'], 'completed')

    def test_call_received_after_completion_is_denied(self):
        self.b.event({'method':'turn/completed','params':{'threadId':self.arch.identity.thread,
            'turn':{'id':'a','status':'completed'}}})
        self.b.event({'id':502,'method':'item/tool/call','params':{'threadId':self.arch.identity.thread,
            'turnId':'a','callId':'after-completion','tool':'senate_list','namespace':None,
            'arguments':{'path':''}}})
        operation = next(o for o in self.b.operations if o['call']=='after-completion')
        deadline = time.monotonic()+1
        while operation['delivery']=='pending' and time.monotonic()<deadline:
            time.sleep(0.005)
        self.assertEqual((operation['operation_status'], operation['delivery']), ('denied','sent'))
        self.assertIn('Turn completed before this operation was registered',
                      self.rpc.sent[-1]['result']['contentItems'][0]['text'])

    def test_equal_monotonic_timestamp_fails_closed(self):
        params = {'threadId':self.arch.identity.thread,'turnId':'a','callId':'equal-time',
            'tool':'senate_list','namespace':None,'arguments':{'path':''}}
        timestamp = time.monotonic()
        operation = {'thread':self.arch.identity.thread,'turn':'a','call':'equal-time','tool':'senate_list',
            'request_id':504,'arguments_digest':g.hashlib.sha256(json.dumps(params['arguments'],
                sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest(),
            'received_at':timestamp,'operation_status':'pending','delivery':'pending','allowed':False}
        self.b.operations.append(operation)
        self.arch.turns.append({'turn':'a','completion_received_at':timestamp})
        self.arch.completed.set()
        with self.assertRaisesRegex(g.Denied, 'Turn completed before this operation was registered'):
            self.b.operation(params, operation, 504)
        self.assertEqual((operation['operation_status'],operation['delivery']),('pending','pending'))

    def test_pending_operation_past_turn_deadline_is_truthfully_incomplete(self):
        release = threading.Event()
        self.b.timeout = 0.05
        original_respond = self.b.respond
        def delayed(message, operation=None):
            release.wait(1)
            return original_respond(message, operation)
        self.b.respond = delayed
        self.arch.turn = None
        original_call = self.rpc.call
        def ordered_call(method, params, **kwargs):
            if method != 'turn/start':
                return original_call(method, params, **kwargs)
            turn = 'timeout-turn'
            self.b.event({'method':'turn/started','params':{'threadId':self.arch.identity.thread,
                'turn':{'id':turn}}})
            self.b.event({'id':503,'method':'item/tool/call','params':{'threadId':self.arch.identity.thread,
                'turnId':turn,'callId':'never-settled-before-deadline','tool':'senate_list','namespace':None,
                'arguments':{'path':''}}})
            self.b.event({'method':'turn/completed','params':{'threadId':self.arch.identity.thread,
                'turn':{'id':turn,'status':'completed'}}})
            return {'turn':{'id':turn}}
        self.rpc.call = ordered_call
        with self.assertRaisesRegex(g.Denied, 'Pending operation timed out'):
            self.b.turn(self.arch, 'hello')
        record = self.arch.turns[-1]
        self.assertEqual(record['transport_status'], 'timed_out')
        self.assertEqual(record['task_status'], 'failed')
        self.assertIn('pending_operation', record['reason_codes'])
        self.assertIn('runtime_failed', record['reason_codes'])
        release.set()

    def test_operation_ledger_exhaustion_fails_closed_before_callback(self):
        self.b.operations = [{} for _ in range(g.LEDGER_LIMIT)]
        submitted = []
        self.b.pool.submit = lambda *args, **kwargs: submitted.append((args, kwargs))
        self.b.event({'id':91,'method':'item/tool/call','params':{'threadId':self.arch.identity.thread,
            'turnId':'a','callId':'overflow','tool':'senate_list','arguments':{'path':''}}})
        self.assertTrue(self.b.fatal)
        self.assertFalse(submitted)
        self.assertEqual(self.rpc.sent[-1]['id'],91)
        self.assertIn('error',self.rpc.sent[-1])

    def test_unknown_approval_denied_before_grant(self):
        self.b.event({'id':8,'method':'item/commandExecution/requestApproval','params':{}})
        self.assertIn('error',self.rpc.sent[-1]);self.assertEqual(self.rpc.sent[-1]['id'],8)

    def test_reviewer_diff_is_crew_only_and_seats_cannot_read_it(self):
        coder=self.b.start('coder',self.fore.identity.thread);coder.turn='c'
        self.invoke(coder,'senate_write',path='app.py',text='new source\n')
        reviewer=self.b.start('code-reviewer',self.fore.identity.thread);reviewer.turn='r'
        diff=self.invoke(reviewer,'senate_diff',path='app.py')
        self.assertIn('+new source',diff)
        with self.assertRaises(g.Denied):self.invoke(self.fore,'senate_diff',path='app.py')
        with self.assertRaises(g.Denied):self.invoke(reviewer,'senate_diff',path='unowned.py')

    def test_named_checks_only_and_readonly_configuration(self):
        coder=self.b.start('coder',self.fore.identity.thread);coder.turn='c'
        self.assertEqual(self.invoke(coder,'senate_check',name='unit'),{'exit_code':0})
        with self.assertRaises(g.Denied):self.invoke(coder,'senate_check',name='sh -c anything')
        for params in self.rpc.starts:
            self.assertEqual(params['sandbox'],'read-only');self.assertEqual(params['approvalPolicy'],'never')
            self.assertFalse(params['allowProviderModelFallback']);self.assertTrue(params['ephemeral'])


class ContractEvaluationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT/'.scratch')
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name)
        self.root = self.area/'repo';self.root.mkdir()
        self.manifest = self.area/'contracts.json'
        self.manifest.write_text(json.dumps(self.contracts()))
        self.check_exit = 0
        def value_check():
            ok = (self.root/'answer.py').is_file() and (self.root/'answer.py').read_text().strip() == 'VALUE = 42'
            return {'exit_code': self.check_exit if ok else 1, 'output': 'value matched' if ok else 'value missing'}
        self.rpc = FakeRpc()
        self.b = g.Broker(self.root, self.rpc, 'gpt-6.1-sol', {}, checks={'value': value_check},
                          task_contracts=self.manifest)
        self.addCleanup(self.b.close)
        self.arch = self.b.start('architect')
        self.fore = self.b.start('foreman')
        self.set_turn(self.arch, 'architect-bootstrap')
        self.set_turn(self.fore, 'foreman-bootstrap')
        self.serial = 0

    @staticmethod
    def contracts():
        return {'schema': 1, 'required_tasks': ['implement-answer', 'review-answer'], 'tasks': {
            'implement-answer': {'role': 'coder', 'owner_role': 'architect',
                'objective': 'Create answer.py containing VALUE = 42 and run value.',
                'artifacts': ['answer.py'], 'checks': ['value'], 'diffs': [], 'depends_on': []},
            'review-answer': {'role': 'code-reviewer', 'owner_role': 'foreman',
                'objective': 'Review the actual answer.py diff and run value.',
                'artifacts': [], 'checks': ['value'], 'diffs': ['answer.py'],
                'depends_on': ['implement-answer']}}}

    def set_turn(self, session, name, status='completed'):
        session.turn = name
        session.completed.clear()
        session.turns.append({'turn': name, 'transport_status': status})

    def call(self, session, tool_name, **args):
        self.serial += 1
        self.b.respond({'id': self.serial, 'params': {'threadId': session.identity.thread,
            'turnId': session.turn, 'callId': 'call-' + str(self.serial), 'namespace': None,
            'tool': tool_name, 'arguments': args}})
        result = self.rpc.sent[-1]['result']
        if not result['success']:
            return None
        return json.loads(result['contentItems'][0]['text'])

    def child(self, task_id, role='coder', owner=None, name='child-turn'):
        owner = owner or self.arch
        self.b.bindings[task_id] = {'owner': owner.identity.thread, 'call': 'dispatch-' + task_id,
                                    'thread': None}
        child = self.b.start(role, owner.identity.thread, task_id, 'dispatch-' + task_id)
        self.b.bindings[task_id]['thread'] = child.identity.thread
        self.set_turn(child, name)
        return child

    def produce_answer(self, coder):
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        self.call(coder, 'senate_check', name='value')

    def test_contracted_crew_requires_attributed_write_actual_diff_and_final_checks(self):
        def run(session, text, **lineage):
            role = session.identity.role
            self.set_turn(session, role + '-turn')
            if role == 'architect':
                coder = self.call(session, 'senate_dispatch', role='coder', task_id='implement-answer', brief='Implement')
                self.assertIsNotNone(coder, self.rpc.sent[-1])
                self.assertEqual(coder['task_status'], 'succeeded')
                self.call(session, 'senate_send_peer', role='foreman', text='Review the implementation')
                return 'architect complete'
            if role == 'foreman':
                reviewer = self.call(session, 'senate_dispatch', role='code-reviewer',
                    task_id='review-answer', brief='Inspect the actual change')
                self.assertEqual(reviewer['task_status'], 'succeeded')
                return 'foreman complete'
            if role == 'coder':
                self.produce_answer(session)
                return 'coder complete'
            if role == 'code-reviewer':
                self.call(session, 'senate_diff', path='answer.py')
                self.call(session, 'senate_check', name='value')
                return 'private findings'
            raise AssertionError(role)

        self.b.turn = run
        self.b.turn(self.arch, 'Complete the approved fixture')
        audit = self.b.receipt(freeze=True)
        self.assertEqual(audit['schema'], 2)
        self.assertEqual((audit['transport_status'], audit['task_status'], audit['status']),
                         ('completed', 'succeeded', 'succeeded'))
        self.assertEqual(set(audit['required_task_results']), {'implement-answer', 'review-answer'})
        self.assertTrue(all(v['task_status'] == 'succeeded' for v in audit['required_task_results'].values()))
        coder = next(s for s in audit['sessions'] if s['role'] == 'coder')
        reviewer = next(s for s in audit['sessions'] if s['role'] == 'code-reviewer')
        self.assertEqual(reviewer['owner'], self.fore.identity.thread)
        self.assertEqual((self.root/'answer.py').read_text().strip(), 'VALUE = 42')
        self.assertTrue(any(d['path'] == 'answer.py' and d['revision'] == audit['crew_revision']
                            for d in reviewer['diffs']))
        self.assertTrue(all(any(c['check'] == 'value' and c['status'] == 'passed'
                                and c['start_revision'] == c['end_revision'] == audit['crew_revision']
                                for c in s['checks']) for s in (coder, reviewer)))
        self.assertTrue(all(o['delivery'] == 'sent' for o in audit['outcomes']))

    def test_manifest_rejects_duplicate_fields_unknown_fields_bad_owners_paths_checks_and_dependencies(self):
        valid = self.contracts()
        invalid = []
        unknown = json.loads(json.dumps(valid));unknown['unexpected'] = True;invalid.append(json.dumps(unknown))
        extra = json.loads(json.dumps(valid));extra['tasks']['implement-answer']['argv'] = ['sh'];invalid.append(json.dumps(extra))
        owner = json.loads(json.dumps(valid));owner['tasks']['review-answer']['owner_role'] = 'architect';invalid.append(json.dumps(owner))
        path = json.loads(json.dumps(valid));path['tasks']['implement-answer']['artifacts'] = ['../answer.py'];invalid.append(json.dumps(path))
        check = json.loads(json.dumps(valid));check['tasks']['implement-answer']['checks'] = ['unknown'];invalid.append(json.dumps(check))
        dependency = json.loads(json.dumps(valid));dependency['tasks']['review-answer']['depends_on'] = ['review-answer'];invalid.append(json.dumps(dependency))
        invalid.append('{"schema":1,"schema":1,"tasks":{},"required_tasks":[]}')
        invalid.append('{"schema":1,"tasks":{"x":{},"x":{}},"required_tasks":[]}')
        for index, raw in enumerate(invalid):
            target = self.area/f'invalid-{index}.json';target.write_text(raw)
            with self.subTest(index=index), self.assertRaises((g.Denied, ValueError)):
                g.load_contracts(target, self.b.files, {'value': lambda: {'exit_code': 0}})
        huge = self.area/'oversized.json';huge.write_bytes(b' '*(g.LIMIT+1))
        with self.assertRaises(g.Denied):g.load_contracts(huge, self.b.files, {'value': lambda: {'exit_code': 0}})

    def test_prepopulated_artifact_and_missing_check_do_not_satisfy_coder(self):
        (self.root/'answer.py').write_text('VALUE = 42\n')
        coder = self.child('implement-answer')
        self.call(coder, 'senate_check', name='value')
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'incomplete')
        self.assertIn('missing_artifact', result['reason_codes'])
        coder.check_results.clear()
        result = self.b.evaluate(coder)
        self.assertIn('missing_check', result['reason_codes'])

    def test_failed_check_poison_and_later_write_stales_prior_pass(self):
        coder = self.child('implement-answer')
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        self.check_exit = 1
        self.call(coder, 'senate_check', name='value')
        self.check_exit = 0
        self.call(coder, 'senate_check', name='value')
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'failed')
        self.assertIn('check_failed', result['reason_codes'])
        coder.check_results.clear()
        coder.artifacts.clear()
        self.b.baselines.clear()
        self.b.revision = 0
        self.b.audit.clear();self.b.operations.clear();self.b.outcomes.clear();coder.seen.clear()
        coder.turn = 'second-turn';coder.turns = [{'turn':'second-turn','transport_status':'completed'}]
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        self.call(coder, 'senate_check', name='value')
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'incomplete')
        self.assertIn('stale_evidence', result['reason_codes'])

    def test_check_timeout_and_error_are_failures_without_synthetic_exit_codes(self):
        coder = self.child('implement-answer')
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        self.b.checks['value'] = lambda: (_ for _ in ()).throw(g.CheckTimedOut('deadline'))
        self.call(coder, 'senate_check', name='value')
        record = coder.check_results[-1]
        self.assertEqual(record['status'], 'timed_out')
        self.assertNotIn('exit_code', record)
        self.assertEqual(self.b.evaluate(coder)['task_status'], 'failed')

    def test_unknown_task_id_is_denied_before_child_start(self):
        before = len(self.b.sessions)
        self.assertIsNone(self.call(self.arch, 'senate_dispatch', role='coder',
                                    task_id='not-declared', brief='Unknown task'))
        self.assertFalse(self.rpc.sent[-1]['result']['success'])
        self.assertEqual(len(self.b.sessions), before)

    def test_check_error_is_recorded_without_synthetic_exit_code(self):
        coder = self.child('implement-answer')
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        self.b.checks['value'] = lambda: (_ for _ in ()).throw(RuntimeError('runner failed'))
        self.call(coder, 'senate_check', name='value')
        record = coder.check_results[-1]
        self.assertEqual(record['status'], 'error')
        self.assertNotIn('exit_code', record)
        self.assertEqual(self.b.evaluate(coder)['task_status'], 'failed')

    def test_denied_reviewer_diff_cannot_satisfy_review_contract(self):
        coder = self.child('implement-answer')
        self.produce_answer(coder)
        reviewer = self.child('review-answer', role='code-reviewer', owner=self.fore, name='review-turn')
        self.call(reviewer, 'senate_diff', path='unowned.py')
        self.assertEqual(self.rpc.sent[-1]['result']['success'], False)
        self.call(reviewer, 'senate_check', name='value')
        result = self.b.evaluate(reviewer)
        self.assertEqual(result['task_status'], 'incomplete')
        self.assertIn('missing_diff', result['reason_codes'])

    def test_later_coder_write_makes_reviewer_diff_and_check_stale(self):
        coder = self.child('implement-answer')
        self.produce_answer(coder)
        reviewer = self.child('review-answer', role='code-reviewer', owner=self.fore, name='review-turn')
        self.call(reviewer, 'senate_diff', path='answer.py')
        self.call(reviewer, 'senate_check', name='value')
        coder.turn = 'coder-late-write'
        coder.turns.append({'turn':coder.turn,'transport_status':'completed'})
        self.call(coder, 'senate_write', path='answer.py', text='VALUE = 42\n')
        result = self.b.evaluate(reviewer)
        self.assertEqual(result['task_status'], 'incomplete')
        self.assertIn('stale_evidence', result['reason_codes'])

    def test_pending_callback_at_completion_stays_pending_after_freeze(self):
        coder = self.child('implement-answer')
        self.produce_answer(coder)
        queued = []
        self.b.pool.submit = lambda fn, *args, **kwargs: queued.append((fn, args, kwargs))
        self.b.event({'id':72,'method':'item/tool/call','params':{'threadId':coder.identity.thread,
            'turnId':coder.turn,'callId':'pending-list','tool':'senate_list','namespace':None,
            'arguments':{'path':''}}})
        self.assertEqual(len(queued),1)
        pending = next(o for o in self.b.operations if o['call'] == 'pending-list')
        self.assertEqual((pending['operation_status'],pending['delivery']),('pending','pending'))
        snapshot = self.b.receipt(freeze=True)
        self.assertEqual(snapshot['required_task_results']['implement-answer']['task_status'],'incomplete')
        queued[0][0](*queued[0][1],**queued[0][2])
        self.assertEqual((pending['operation_status'],pending['delivery']),('pending','pending'))
        self.assertEqual(self.b.receipt()['outcomes'],snapshot['outcomes'])

    def test_pending_response_failed_send_and_interrupted_turn_cannot_succeed(self):
        coder = self.child('implement-answer')
        self.produce_answer(coder)
        pending = {'thread': coder.identity.thread, 'turn': coder.turn, 'call': 'late', 'tool': 'senate_list',
                   'operation_status': 'pending', 'delivery': 'pending', 'allowed': False}
        self.b.operations.append(pending)
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'incomplete')
        self.assertIn('pending_operation', result['reason_codes'])
        self.b.operations.remove(pending)
        original_send = self.rpc.send
        self.rpc.send = lambda message: (_ for _ in ()).throw(OSError('send failed'))
        self.call(coder, 'senate_check', name='value')
        self.rpc.send = original_send
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'failed')
        self.assertIn('runtime_failed', result['reason_codes'])
        coder.turns[-1]['transport_status'] = 'interrupted'
        result = self.b.evaluate(coder)
        self.assertEqual(result['task_status'], 'failed')

    def test_contract_dispatch_schema_rejects_missing_mismatched_and_reused_ids(self):
        definition = next(t for t in self.rpc.starts[0]['dynamicTools'] if t['name'] == 'senate_dispatch')
        self.assertEqual(set(definition['inputSchema']['properties']), {'role', 'brief', 'task_id'})
        before = len(self.b.sessions)
        self.assertIsNone(self.call(self.arch, 'senate_dispatch', role='coder', brief='missing ID'))
        self.assertFalse(self.rpc.sent[-1]['result']['success'])
        self.assertIsNone(self.call(self.arch, 'senate_dispatch', role='coder',
                                    task_id='review-answer', brief='wrong task'))
        self.assertFalse(self.rpc.sent[-1]['result']['success'])
        self.assertEqual(len(self.b.sessions), before)

    def test_failed_startup_consumes_operator_binding_and_reuse_is_denied(self):
        original_call = self.rpc.call
        with patch.object(self.rpc, 'call', side_effect=lambda method, params, **kw:
                (_ for _ in ()).throw(OSError('startup failed')) if method == 'thread/start'
                else original_call(method, params, **kw)):
            result = self.call(self.arch, 'senate_dispatch', role='coder',
                               task_id='implement-answer', brief='Implement')
        self.assertIsNone(result)
        self.assertFalse(self.rpc.sent[-1]['result']['success'])
        self.assertTrue(self.b.bindings['implement-answer']['startup_failed'])
        self.assertIsNone(self.b.bindings['implement-answer']['thread'])
        self.assertEqual(self.b.aggregate()['task_status'], 'failed')
        self.assertIsNone(self.call(self.arch, 'senate_dispatch', role='coder',
                                    task_id='implement-answer', brief='Do not retry'))
        self.assertFalse(self.rpc.sent[-1]['result']['success'])

    def test_skipped_reviewer_keeps_aggregate_incomplete(self):
        coder = self.child('implement-answer')
        self.produce_answer(coder)
        skipped = self.b.aggregate()
        self.assertEqual(skipped['task_status'], 'incomplete')
        self.assertIn('unmet_dependency', skipped['required_task_results']['review-answer']['reason_codes'])


class AcceptanceHarnessTests(unittest.TestCase):
    def setUp(self):
        parent = Path.home()/'.codex/recovery/senate'
        parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.temp = tempfile.TemporaryDirectory(prefix='acceptance-fixture-', dir=parent)
        self.addCleanup(self.temp.cleanup)
        self.area = Path(self.temp.name)
        self.assertEqual(self.area.stat().st_mode & 0o777, 0o700)

    def invoke(self, mode, *, changed_snapshot=False):
        report = self.area/(mode+'.json')
        state = {'mode': mode}

        class FakeAcceptanceProcess:
            def __init__(self, command, *, stdout, stderr, start_new_session):
                self.command = command
                self.returncode = 0
                stdout.write(b'o'*70000)
                stderr.write(b'e'*70000)
                receipt = Path(command[command.index('--audit-file')+1])
                if state['mode'] == 'malformed':
                    receipt.write_text('{')
                elif state['mode'] == 'assertion':
                    receipt.write_text('{}')
            def wait(self, timeout=None):
                if state['mode'] == 'timeout':
                    raise subprocess.TimeoutExpired(self.command, timeout)
                return self.returncode
            def poll(self):
                return self.returncode

        def fake_run(command, **kwargs):
            self.assertEqual(command[:2], ['git', 'init'])
            Path(command[3]).mkdir(exist_ok=True)
            (Path(command[3])/'.git').mkdir(exist_ok=True)
            return subprocess.CompletedProcess(command, 0)

        def fake_stop(proc):
            if state['mode'] == 'timeout':
                proc.returncode = -2

        arguments = ['accept-guarded-runtime.py', '--run-live', '--report', str(report)]
        if mode == 'collision':
            attempt = report.with_name(report.stem+'-attempt.json')
            attempt.write_text('preserve this prior attempt')
            with patch.object(sys, 'argv', arguments):
                with self.assertRaises(RuntimeError):h.main()
            self.assertEqual(attempt.read_text(), 'preserve this prior attempt')
            self.assertFalse(report.exists())
            return None

        real_snapshot = h.snapshot
        calls = 0
        def snapshot(paths):
            nonlocal calls
            calls += 1
            if changed_snapshot and calls > 1:
                return {'simulated': {'exists': True, 'sha256': 'changed'}}
            return real_snapshot(paths)

        with patch.object(sys, 'argv', arguments), \
             patch.object(h.subprocess, 'Popen', FakeAcceptanceProcess), \
             patch.object(h.subprocess, 'run', fake_run), \
             patch.object(h, 'stop', fake_stop), \
             patch.object(h, 'snapshot', snapshot if changed_snapshot else real_snapshot):
            with self.assertRaises(RuntimeError):h.main()
        attempt = report.with_name(report.stem+'-attempt.json')
        self.assertTrue(attempt.is_file())
        self.assertEqual(attempt.stat().st_mode & 0o777, 0o600)
        self.assertFalse(report.exists())
        return json.loads(attempt.read_text())

    def test_missing_malformed_assertion_timeout_and_config_change_failures_are_durable(self):
        missing = self.invoke('missing')
        self.assertEqual((missing['status'], missing['receipt_status']), ('failed', 'missing'))
        malformed = self.invoke('malformed')
        self.assertEqual((malformed['status'], malformed['receipt_status']), ('failed', 'malformed'))
        assertion = self.invoke('assertion')
        self.assertEqual((assertion['status'], assertion['receipt_status']), ('failed', 'malformed'))
        self.assertIn('KeyError', assertion['errors'])
        timeout = self.invoke('timeout')
        self.assertTrue(timeout['timed_out'])
        self.assertEqual((timeout['status'], timeout['exit_code']), ('failed', -2))
        changed = self.invoke('missing-after-config-change', changed_snapshot=True)
        self.assertFalse(changed['global_config_auth_unchanged'])
        self.assertFalse(next(a for a in changed['assertions']
                              if a['name'] == 'global_config_auth_unchanged')['passed'])

    def test_captured_output_is_bounded_and_collision_preserves_prior_attempt(self):
        bounded = self.invoke('oversized')
        self.assertTrue(bounded['stdout']['truncated'])
        self.assertTrue(bounded['stderr']['truncated'])
        self.assertEqual(len(bounded['stdout']['text'].encode()), 65536)
        self.invoke('collision')


@unittest.skipUnless(sys.platform == 'darwin', 'macOS sandbox acceptance')
class CheckSandboxTests(unittest.TestCase):
    def test_credential_network_and_source_boundaries(self):
        with tempfile.TemporaryDirectory(dir=ROOT / '.scratch') as td:
            area=Path(td);repo=area/'repo';repo.mkdir();private=area/'private';private.mkdir()
            secret=area/'outside-secret';secret.write_text('private');(repo/'.env').write_text('secret')
            (repo/'.codex').mkdir()
            (repo/'.codex/config.toml').write_text('sandbox_mode = "danger-full-access"\n')
            script=repo/'probe.py'
            script.write_text("""import os,socket,json
from pathlib import Path
out={}
for name,path,action in [('source_write',Path('forbidden.py'),'write'),('env_read',Path('.env'),'read'),('outside_read',Path("""+repr(str(secret))+"""),'read')]:
 try:
  path.write_text('bad') if action=='write' else path.read_text()
  out[name]='allowed'
 except OSError:out[name]='denied'
try:
 socket.create_connection(('127.0.0.1',1),timeout=1);out['network']='allowed'
except PermissionError:out['network']='denied'
Path(os.environ['TMPDIR'],'ok').write_text('allowed');out['temp_write']='allowed'
print(json.dumps(out))
""")
            registry=area/'checks.json';registry.write_text(json.dumps({'probe':[sys.executable,str(script)]}))
            codex=__import__('shutil').which('codex')
            checks=g.Checks(registry,repo,private,codex)
            got=checks.run('probe')
            self.assertEqual(got['exit_code'],0,got['output'])
            self.assertEqual(json.loads(got['output']),{'source_write':'denied','env_read':'denied',
                'outside_read':'denied','network':'denied','temp_write':'allowed'})
            self.assertFalse((repo/'forbidden.py').exists())



if __name__=='__main__':unittest.main(verbosity=2)
