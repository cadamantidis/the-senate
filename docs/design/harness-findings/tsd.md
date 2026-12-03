# Phase 6 harness findings

The original design grouped ten findings by owner. Senate could improve its own guards and launcher, reduce reliance on uncertain orchestration behavior through coordinator doctrine, and report upstream runtime contract gaps to Orca. Those work packages were independent of approval for live deployment.

| Finding group | Design decision |
| --- | --- |
| Guard denial verbosity | Return compact, bounded denial evidence. Keep the diagnostic body in trusted logs to avoid leaking policy text into model context. |
| Role admission coverage | Review the entire privileged action family and default to refusal. Protect coordinator responsibility across runtime changes. |
| Launch registration race | Wait for authoritative registered identity before binding a task. Fail visibly on bounded timeout. |
| Task and gate consistency | Read task and gate together. Preserve human decision authority and reconcile the actual lifecycle before retrying. |
| Delivery, acknowledgements and caller routing | Treat typed messages as stateful evidence. Drain and acknowledge the correct consumer; reconcile unresolved sends and failed delivery before escalation. |
| Orchestration status and reporting | Distinguish tool responses, persisted state and assistant claims. Report state labels and missing information accurately. |

The groups were sequenced by ownership and dependency. Launcher and guard changes could be verified in isolated Senate fixtures. Any runtime change required Orca’s own release and native acceptance. Human approvals were left with a human operator when the underlying orchestration state alone could not prove them. See [Orca-native verification outcomes](../the-senate/features/orca-native-senate/verification.md).
