#!/usr/bin/env python3
"""Capture the installed runtime's model-visible tools using a local fake provider.

No real model, authentication, MCP, apps or existing conversations are used.
"""
import importlib.util
import json
import os
from pathlib import Path
import queue
import re
import shutil
import sys
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer

sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parents[2]
(ROOT/'.scratch').mkdir(exist_ok=True)
spec=importlib.util.spec_from_file_location('guarded_runtime',ROOT/'deploy/codex/guarded_runtime.py')
g=importlib.util.module_from_spec(spec);sys.modules[spec.name]=g;spec.loader.exec_module(g)


class CatalogTests(unittest.TestCase):
    def test_only_broker_read_patch_clock_and_control_wrappers(self):
        expected_identity=g.qualification.identity(g.__file__)
        captured=queue.Queue()
        class Handler(BaseHTTPRequestHandler):
            def log_message(self,*a):pass
            def do_POST(self):
                captured.put(json.loads(self.rfile.read(int(self.headers['Content-Length']))))
                self.send_response(400);self.end_headers()
                self.wfile.write(b'{"error":{"message":"local acceptance complete"}}')
        server=HTTPServer(('127.0.0.1',0),Handler)
        threading.Thread(target=server.serve_forever,daemon=True).start()
        self.addCleanup(server.server_close);self.addCleanup(server.shutdown)
        with tempfile.TemporaryDirectory(dir=ROOT/'.scratch') as td:
            area=Path(td);home=area/'home';home.mkdir();cwd=area/'inert';cwd.mkdir()
            flags=[*g.config_args(),'-c','features.enable_request_compression=false',
                '-c','model_provider="probe"','-c','model_providers.probe.name="Probe"',
                '-c',f'model_providers.probe.base_url="http://127.0.0.1:{server.server_port}"',
                '-c','model_providers.probe.wire_api="responses"',
                '-c','model_providers.probe.requires_openai_auth=false']
            with (area/'stderr').open('w') as log:
                g.qualification.ensure_identity(g.__file__, expected_identity)
                rpc=g.Rpc([expected_identity['codex_path'],'app-server',*flags],cwd,g.clean_env(home),log)
                try:
                    rpc.call('initialize',{'clientInfo':{'name':'senate_catalog_test','version':'1'},
                                          'capabilities':{'experimentalApi':True}})
                    rpc.send({'method':'initialized','params':{}})
                    thread=rpc.call('thread/start',{'model':'gpt-6.1-sol','sandbox':'read-only',
                        'approvalPolicy':'never','ephemeral':True,'dynamicTools':[g.TOOLS['senate_read']]})['thread']['id']
                    self.assertEqual(rpc.call('mcpServerStatus/list', {'threadId':thread})['data'], [])
                    rpc.call('turn/start',{'threadId':thread,'input':[{'type':'text','text':'Catalog acceptance.'}]})
                    request=captured.get(timeout=20)
                    specs=[t for i in request['input'] if i.get('type')=='additional_tools' for t in i['tools']]
                    self.assertEqual([(t['type'],t['name']) for t in specs],[('namespace','functions')])
                    outer=specs[0]['tools']
                    self.assertEqual({t['name'] for t in outer},{'exec','wait','request_user_input','request_user_input_async'})
                    description=next(t['description'] for t in outer if t['name']=='exec')
                    nested=set(re.findall(r'^### `([^`]+)`',description,re.M))
                    self.assertEqual(nested,{'apply_patch','senate_read','clock__curr_time',
                        'list_mcp_resources','list_mcp_resource_templates','read_mcp_resource'})
                finally:rpc.close()


if __name__=='__main__':unittest.main(verbosity=2)
