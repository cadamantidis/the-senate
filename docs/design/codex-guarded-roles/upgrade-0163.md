# Codex 0.163.0 upgrade acceptance

On 2026-10-20 the Senate source candidate passed on Codex 0.163.0 and macOS with the recorded model. Orca 1.4.232 reported a reachable runtime. This source checkpoint predates the [coordinated installed cutover](installation-0163.md).

The native tool catalog matched the expected inventory. Experimental thread and MCP inventory schemas matched the prior version. The turn schema changed, but the inspected policy, input and thread identity fields remained equivalent. No new role permissions were required. The primary reference was [OpenAI App Server documentation](https://learn.chatgpt.com/docs/app-server).

Forty-five broker tests, six launch-gate tests, one native catalog test and 17 installer tests passed. Native and automatic live fixtures established mediated writes, native denial, policy readiness and matching input acceptance. The contracted crew passed all 18 assertions, including Coder outputs, Foreman-owned review and current checks. Global authentication and configuration remained unchanged. Source checks and disposable fixtures do not establish installed compatibility on their own. See the [structured source summary](evidence/upgrade-0163.json).
