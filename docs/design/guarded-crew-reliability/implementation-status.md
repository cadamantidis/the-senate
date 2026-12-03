# Guarded crew reliability implementation

The 2026-10-09 reliability release added task contracts, authoritative prompt binding, revisioned artifact/check evidence, schema-2 completion and durable synthetic acceptance records.

## Source behavior

- An operator contract names required tasks, ownership, required artifacts, checks and dependencies before model turns begin.
- Independent role sessions receive an authoritative root and task envelope. The model’s own completion sentence remains outside the evaluator’s inputs.
- Coder must produce attributed writes and current required checks. Foreman’s Reviewer needs a successful current diff and independent check. Changes after the evidence invalidate it.
- Matching completion waits for already accepted callbacks within the existing deadline. Late callbacks are refused. Tool authorization, operation outcome and response delivery are distinct.
- Final audit consumers now require separate `transport_status` and `task_status`. Readiness and input acceptance retain their independent protocol. A successful contract-free transfer remains task-unverified.

## Source validation and remaining gates

The original candidate passed 45 broker, six launch-gate, one tool-catalog and 17 installer tests, plus isolated Claude regressions. Initial guarded review requested correction of installed-document links and inconsistent status. A focused independent follow-up found no remaining issues. Checks exercised empty completion, preexisting artifacts, malformed contracts, failed and stale checks, skipped review, transport failures and failure-safe attempt retention.

## Installed rollout and acceptance

The installed Senate package verified 59 payload files and the manifest, and doctor reported ready. Native-boundary and automatic launch acceptance passed. A separate contracted fixture passed all 18 assertions, including Coder implementation and checks, Foreman-owned Reviewer diff and checks, policy denials and unchanged global configuration. The historical failed attempts remain failed. Crash-atomic persistence and the earlier unexplained model abstention remained unproven.

See the [source outcomes](evidence/source-acceptance-20261009.json) and [installed outcomes](evidence/installed-acceptance-20261009.json). The original source checks covered their respective versions of the fixtures and packages.
