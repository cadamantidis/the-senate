# Outcome goal consumer protocol 1

Source-only candidate, 2026-11-12. Actual entry points:
`deploy/codex/guarded_runtime.py:launch`, `goal_state.py:Goal`,
`frozen_artifacts.py:FrozenArtifacts`. Synthetic templates live in
`deploy/codex/fixtures/outcome-driven-delivery/`; runtime tests are
`deploy/codex/test-outcome-driven-delivery.py`. The single consolidated correction passed 17 host boundary tests. No candidate
installation occurred.

## Producer to trusted consumer

Pass exactly these operator-only CLI arguments to the broker launch:

```
--goal-record /absolute/private-goal/state.json
--goal-id stable-original-goal
--goal-policy-sha256 <64 lowercase hexadecimal characters>
--attempt-id unique-launch-attempt
--parent-attempt-id prior-attempt
```

Parent may be omitted only for the first reservation in an empty goal. Any goal
argument requires the first four. The record is existing, never created by the
broker. No creation, extension, refund or reset API is exposed. The adapter must
pin and retain these fields in its private journal, refuse changes/replay and
require `outcome_goal_protocol:1` in status/readiness. Legacy launches without
goal arguments remain explicitly `goal_enforcement:absent`; outcome mode must
reject this downgrade. Existing nonce/control schema 1 remains unchanged.

The descriptive `outcome-contract` v1 envelope (`goal_id`, `outcome`, `acceptance`,
`authority_refs`, `limits`, `usage`, `lineage`, `next_artifact`) is coordinator
context only. It does not authorize provisioning, establish trusted ceilings,
alter the pinned digest or grant a fresh root. The adapter may retain it in its
journal and prompt; consumer authority is exclusively the separately pinned
private reference/digest. Require matching descriptive/trusted goal identity.

`state.json` keys are exact: `schema:1`, `goal_id`, canonical `project_root`,
`authorization:{reference,provenance_sha256}`,
`acceptance:{reference,sha256}`, `started_at`, `deadline_at`, `attempt_ceiling`,
`policy_sha256`, `last_admitted_at`, `attempts`. Timestamps are UTC seconds
`YYYY-MM-DDTHH:MM:SSZ`; ceiling is a positive integer, never bool. Policy digest
is SHA-256 of ASCII UTF-8 JSON with sorted keys and separators `(',', ':')` over
`goal_id,project_root,authorization,acceptance,started_at,deadline_at,attempt_ceiling`.
See `goal_state.policy_digest`; do not hash mutable reservations into policy.

Goal directory must be user-owned 0700, on a recognized local filesystem, outside
the model root, with no symlink ancestry. Existing `lock`, `state.json` and
provenance files must be user-owned singly linked regular 0600 files; provenance
reference parents use the same private-directory rule. Referenced bytes must
match hashes. Stable `lock` is never replaced; reservations fsync/replace state
and fsync its directory while holding an exclusive lock. Duplicate/unknown keys,
identity mismatch, policy mutation, replay, unknown parent, exhausted cap or
expired deadline reject before model execution. Uncertain reservations stay spent.

Each attempt has exact keys `attempt_id,parent_attempt_id,broker_instance_id,
task_id,role,reserved_at,policy_sha256,terminal`. The first parent is null; later
parents must already exist in the same goal. Terminal is null or
`{recorded_at,transport_status,task_status,audit_sha256}`. Terminal observations
are one-way and cannot refund a reservation. One unit is a model turn, including
children, peers and later turns; the root unit is reserved before app-server
startup and consumed once. No operational numeric budget is invented by this
source deliverable or retrospectively applied to its build crew.

## Evidence returned

Automatic launch protocol and audit remain schemas 1 and 2 respectively.
Status/readiness add `outcome_goal_protocol:1` and `frozen_review_protocol:1`.
Audit adds `goal` with identity, original time envelope, ceiling, reserved count,
policy hash and `goal_enforcement:v1`, `admission_status:reserved`; legacy mode
contains only `goal_enforcement:absent`. Rejection audit has admission_status
`denied`, failed task, unknown transport and no accepted model execution. Existing
transport/task/controller flags retain their original meaning and must still be
validated. Goal fields alone cannot certify task or usable-delivery success.

Audit usage is `{coverage:"unknown",input_tokens:null,output_tokens:null,
total_tokens:null,receipt_sha256:null}`. No verified provider token observer or
token cap is implemented. Reservations count attempts, never tokens or estimates.

## Frozen review

`--frozen-artifacts /absolute/private/manifest.json` requires goal mode.
`frozen-review.template.json` specifies exact schema 1 fields. Each artifact
contains path, before absent/present text/hash, after present text/hash, and
provenance reference/hash. The referenced capture JSON independently binds schema,
goal/root/source revision/authorization/path/before/after. Current files and
manifest/provenance are rechecked; altered bytes stale review evidence. Text only,
32 artifacts, 256 KiB per text/diff, 8 MiB total. No deletion/binary review.

`--task-contracts` accepts strict schema 1 unchanged or schema 2 with an `input`
field on every task. A frozen task is a Foreman-owned `code-reviewer` task with
`input:{kind:"frozen_review",manifest_id,manifest_sha256}`, nonempty diffs/checks,
empty artifacts/dependencies. `tasks.template.json` is the synthetic example.
Live Foreman ownership, attributed successful diff/check delivery, unchanged
revision and current hashes remain necessary. Normal Coder tasks still require
their own successful writes. No original failed receipt is changed or imported
as a successful dependency. Frozen review needs no new product writes.

## Scope and compatibility

Admission is single trusted host, cooperating controllers and trusted operator
storage; it does not fence unrelated native Orca/model launch routes. Deadline
checks run at launch/turn/tool/check boundaries and polling; provider compute
cancellation is not a hard real-time guarantee. Semantic progress remains the
accountable coordinator's decision. No installation/global activation is claimed.

Shared fixture integration must use actual producer output unchanged through this
consumer and the actual producer-side audit classifier, with both source revisions
recorded. Independent tests of matching templates alone do not establish this.
