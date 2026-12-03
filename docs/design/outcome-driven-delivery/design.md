# Outcome-driven delivery: guarded v1 design

Date: 2026-11-12. Status: Architect proposal for coordinator review; planning only.
Goal: `outcome-driven-delivery-2026-11-12`. Delivery owner: Senate coordinator.
Original envelope: 2026-11-12T17:47:00Z through 2026-11-12T18:47:00Z. This document grants no extension, numeric attempt ceiling, token budget, installation, activation, merge or third-repository authority.

## 1. Outcome and smallest connected slice

Retain one original goal's allowance across task renames, broker restarts and adapter launches; admit model execution atomically; allow a new Foreman-owned review of operator-pinned existing artifacts without manufacturing Coder writes. Preserve failed attempts and all current role, receipt, transport, policy and task distinctions.

Build a local-host v1 with three connected capabilities: durable goal admission in the Senate controller; frozen-review contracts consuming trusted manifests; explicit safe absent-file observation. Publish common synthetic fixtures for the separately owned producer. Use one Coder and one Foreman-owned Reviewer sequentially. Native Orca integration, provider-wide token accounting, multi-host coordination, mid-computation hard termination and general file deletion/binary diff support are deferred. Missing producer integration or acceptance evidence means source-only rollout hold, not completion of the overall outcome.

The operator must supply the real attempt ceiling and existing goal record. None is authorized numerically in this brief: never derive it from a proposed crew size. This already-running design is not evidence that durable admission existed at its launch. Import any earlier consumed attempts conservatively from trusted records; unknown prior consumption blocks an asserted remaining allowance until operator reconciliation. Do not reset the original start/deadline to adoption time.

## 2. Source findings and dependencies

Inspected current source directly, rather than trusting dated design status:

| Existing entry point | Finding and required change |
| --- | --- |
| `deploy/codex/guarded_runtime.py:launch`, `main` | Owns qualification, private app-server, ready/control/accepted/audit lifecycle. Add operator goal inputs and admission before app-server spawn; keep nonce/control protocol strict. |
| `Broker.start`, `turn`, `operation`, `Checks.run` | Own identity, child ownership, model turns, callback and check boundaries. Enforce inherited goal/deadline here, including peer delivery and leaf turns. |
| `load_contracts`, `Broker.evaluate`, `aggregate`, `receipt` | Schema-1 task contracts; attributed writes, current revision checks/diffs, failed operations/checks persist. Add distinct frozen review; do not weaken ordinary contracts. |
| `Files.parts`, `parent`, `read`; `senate_diff` | Descriptor-anchored access; protected paths/links/special files rejected. Baselines are in-memory and begin on first successful Coder write. Add explicit observation and immutable snapshot consumer. |
| `deploy/codex/senate_install.py:build`, `inventory`, `verified` | Payload enumerates runtime dependencies explicitly. Include any new helper/schema/fixture resources and source-disposal tests. No installation in this assignment. |
| `deploy/codex/accept-automatic-launch.py` | Existing local acceptance driver, not the external adapter controller; validates readiness/control/audit correlation. Extend synthetic coverage without claiming native adapter acceptance. |

Read `test-guarded-runtime.py`, `test-launch-gate.py`, `test-install.py`, `test-tool-catalog.py`, launch shell, runtime/deployment docs, reliability TSD/status, original brief and Architect/Foreman/Coder/Code-Reviewer charters. `.github` is absent; no context map was available. Existing docs contain differing rollout statements, so installed status is not inferred. The adapter’s prepare/launch controller is outside the broker root and was not inspected; its owner must identify and publish exact producer source entry points before cross-owner acceptance. Historical charter shell/delegation examples are overridden by the guarded runtime adaptation.

Dependencies: trusted local filesystem and clock, Python/OS primitives already used by the controller, exact runtime qualification, operator-owned inputs and pinned check executables. Downstream consumers are adapter readiness/accepted/audit classifiers, installer inventory and reviewers. Schema or helper changes affect qualification identity and package contents; they require renewed evidence, never bypassing qualification.

```mermaid
sequenceDiagram
    participant O as Trusted operator / adapter
    participant G as Private goal store
    participant H as Senate host controller
    participant M as Guarded model threads
    participant R as Foreman-owned Reviewer
    O->>H: Existing goal reference + unique root attempt ID
    H->>G: Lock, validate, reserve durably
    G-->>H: Single-use in-process permit
    H->>M: Qualified startup then nonce-bound turn
    M->>H: Foreman dispatches review task
    H->>G: Reserve child attempt with lineage
    H->>R: New task + validated frozen snapshot
    R->>H: Diff/check receipts and findings
    H-->>M: Findings only to owning Foreman
    H->>G: Terminal observation; reservation remains spent
    H-->>O: Correlated audit; earlier failures unchanged
```

## 3. Goal interface and durable admission

Proposed Senate-owned helper: `deploy/codex/goal_state.py`. Interfaces: `load_goal(reference, expected_identity)`, `reserve(goal, attempt_request, now) -> permit`, `assert_active(permit, now)`, `record_terminal(permit, observation)`. These are trusted Python calls, never model tools. Add launcher options `--goal-record PATH`, `--goal-id ID`, `--goal-policy-sha256 HEX`, `--attempt-id ID`, `--parent-attempt-id ID` (last optional only for a root). Supplying any goal field requires record, goal ID, expected policy digest and attempt ID; only parent is conditionally optional. IDs use `[A-Za-z0-9_-]{1,128}`; digests use 64 lowercase hexadecimal characters. Existing legacy mode remains visibly `goal_enforcement: absent`; an outcome-driven adapter must require v1 and reject downgrade or missing references. No model-created task name or prose chooses a goal or creates state.

Private per-goal directory: operator-owned 0700, outside every model worktree and isolated check writable root. Files 0600, regular, singly linked, no symlinks in path ancestry. Stable `lock` inode plus atomically replaced `state.json`. Pin directory identity using descriptors. Reject filesystem types without supported local locking/durability; v1 is single trusted host. Lock with an exclusive OS advisory file lock shared by all cooperating processes; never lock the replaceable state inode and never unlink the lock. Same-user hostile host programs remain outside the existing trust boundary.

Every field listed here is required. Reject duplicate fields and any unrecognized field.

| Field | Type and invariant |
| --- | --- |
| `schema` | Integer 1, booleans rejected |
| `goal_id` | Nonempty stable opaque ID, max 128 ASCII identifier characters |
| `project_root` | Canonical anchored absolute root; model never supplies it |
| `authorization` | `{reference, provenance_sha256}` identifying retained trusted authorization bytes |
| `acceptance` | `{reference, sha256}` identifying immutable operator criteria bytes |
| `started_at`, `deadline_at` | Canonical UTC RFC3339 seconds with Z; start < deadline |
| `attempt_ceiling` | Positive integer; operator-established, no implicit default |
| `policy_sha256` | SHA-256 of canonical JSON of the preceding immutable identity/policy fields, excluding `schema` and this digest |
| `last_admitted_at` | UTC timestamp or null; used to reject observed wall-clock rollback |
| `attempts` | Array of reservation records below; bounded by ceiling and a host input-size limit |

Reservation keys: `attempt_id`, `parent_attempt_id` (null for original root), `broker_instance_id`, `task_id` (nullable diagnostic only), `role`, `reserved_at`, `policy_sha256`, `terminal`. IDs are unique within the goal; parent must already exist in that goal, except an operator-imported original root. A new launch for an existing nonempty goal must name a prior parent; only the first original reservation may have null parent. `terminal` is initially null; later exactly `{recorded_at, transport_status, task_status, audit_sha256}` with nullable audit digest when unavailable. A terminal write is one-way; a conflicting update is rejected. A missing terminal is uncertain, never free allowance. No natural-language authorization is accepted as provenance verification: validate pinned bytes against the trusted launch context.

One unit is one admitted model turn, including Architect, Foreman, every leaf, peer-delivered turns and correction turns. Tool calls, check processes, pure preparation and bookkeeping are not additional units. The first root turn's unit is conservatively reserved before spawning its app-server. A crew peer's first turn, subsequent interactive turns and every child turn reserve before `turn/start`. Host-generated child/next-turn IDs carry their actual parent's attempt identity, never fresh roots from model task IDs. Idle `thread/start` performs no model execution and is deadline-gated but does not spend another unit. Exactly one reservation covers the root's first turn: do not double count it at `turn/start`.

Under the stable lock: read/validate state and trusted expected policy digest; reject changed identity/limits/provenance, wall-clock rollback, expired deadline (`now >= deadline`), duplicate attempt ID, unknown parent, exhausted cap or malformed storage. Append the reservation, write new private temp, fsync it, atomic replace within the pinned directory, fsync directory, then return a nonserializable in-memory permit owned by this controller invocation. Only that invocation may use the permit once. Uncertain write/fsync errors fail closed before execution; never attempt automatic replay. Release the lock before RPC/check execution. Interrupted reservations remain counted forever; no refunds or garbage collection of spent records.

Replay of an existing attempt ID returns a structured rejection, even if its terminal is null. An audit lookup may inspect it but cannot execute it again. A new broker instance cannot recover a permit by reading state. A new authorized attempt with a new ID still shares the original cap/deadline. Failures before reservation do not spend a unit; failures after durable reservation do, including policy-ready/control/startup loss.

V1 exposes no creation, extension, reset or refund API. Reject extension fields/requests and altered policy digests. Provisioning is trusted operator work; root reference and expected policy digest must survive prepare/launch handoff. Supporting an extension later requires a distinct operator authority record binding old/new policy hashes, goal, issuer, reason and timestamp; it is not a v1 feature or a reason to accept a replacement goal. Preserve original limits/history even then. Deleting/replacing private state is operator tampering outside the model boundary, not a supported reset path.

## 4. Deadline, usage and failure semantics

At launch, derive a monotonic deadline from remaining UTC time. Enforce the earlier of that deadline and current wall-clock deadline, before thread/turn admission, before side-effecting tool execution and check launch, and in the existing turn polling/settlement loop. Recheck after lock waits. Checks receive `min(120 seconds, remaining)` and queued callbacks cannot write after expiry. Interrupt the active turn and revoke execution on expiry; terminate owned check groups using current cleanup. Record a deadline reason separately from transport/check failures; never invent exit codes. Completion received after expiry cannot establish success for that turn. Recheck final evidence hashes and time before success classification.

Scope: enforcement at host launch/turn/tool/check boundaries and existing polling cadence, not guaranteed provider compute cancellation, hard real-time kill or control of unrelated native Orca processes. Monotonic projection prevents a backward wall-clock step extending a live process; persisted last-admission detects observed rollback across processes. A malicious clock change/reboot with no reliable trusted time source is an explicit host assumption and rollout risk, not solved by timestamps alone. Bookkeeping/audit retention after expiry is permitted; it grants no model turn, product write or acceptance rerun.

Audit extension: bump final audit to schema 3; retain all schema-2 fields and add `goal` containing `schema:1`, `goal_id`, `attempt_id`, `parent_attempt_id`, `policy_sha256`, `started_at`, `deadline_at`, `attempt_ceiling`, `reserved_count`, `goal_enforcement` and `admission_status`. Readiness and accepted receipts retain protocol 1, adding this same bound goal identity subset (no mutable count required). Advertise `outcome_goal_protocol:1` and `frozen_review_protocol:1` in status/package metadata. The adapter must positively recognize schema 3 before rollout; schema 1/2 remain historical and cannot prove goal enforcement. Rejection before startup gets an operator-private rejection receipt, never synthetic model completion.

Add `usage: {coverage:"unknown", input_tokens:null, output_tokens:null, total_tokens:null, receipt_sha256:null}` until a verified provider receipt exists. Estimates, reservation counts and observations are separate concepts. No tokens are inferred from elapsed time, prose, missing receipts or number of attempts, and missing usage is never zero. This release adds no numeric token cap.

## 5. Frozen-review interface and task model

Operator-only `--frozen-artifacts PATH` references a bounded private schema-1 JSON manifest. Hash its raw bytes and bind that digest into new task contracts and audit. Keys: `schema`, `manifest_id`, `goal_id`, `project_root`, `source_revision`, `authorization`, `artifacts`. `authorization` has `{reference, provenance_sha256}`; source revision is a nonempty provenance string, never permission to run Git. Each artifact has exactly `path`, `before`, `after`, `provenance`. Path uses existing safe relative syntax. `before` is `{state:"present",text:UTF8,sha256:HEX}` or `{state:"absent"}`; `after` is `{state:"present",text:UTF8,sha256:HEX}`. Hash exact UTF-8 bytes without newline normalization; absent and empty are distinct. `provenance` has `{reference,sha256}` linking the retained baseline/current capture evidence. V1 limits each text/diff to existing LIMIT and total manifest to 8 MiB/32 artifacts; reject duplicates, unknown keys, inconsistent hashes and unsafe types. Deletions and binary artifacts are unsupported and fail explicitly.

Normal artifact entries must match descriptor-read current worktree bytes at load, diff delivery, check start/end and final evaluation. Before-content hashes/provenance must match operator capture records, not model assertions. For protected runtime sources, the operator creates a private read-only snapshot with these same before/after bytes plus original source hashes and path provenance; the controller verifies that snapshot through its trusted loader. This grants Reviewer a manifest-listed diff only, not a generic protected-path read/write capability. The operator validates current protected source hashes at export and final acceptance; snapshot review alone is explicitly review of that pinned version. Drift requires a new manifest/task, never silent repinning. Private snapshot contents stay outside the model filesystem; only bounded Reviewer diff results enter its context.

Task manifest schema 2 retains every schema-1 field and adds per-task `input` for all tasks: null for normal Coder/live review, or `{kind:"frozen_review", manifest_id:ID, manifest_sha256:HEX}`. New frozen tasks require role `code-reviewer`, owner `foreman`, empty `artifacts` and `depends_on`, nonempty `diffs` entirely within manifest, and nonempty registered `checks`. Ordinary review still requires successful prerequisite Coder tasks and their artifacts. No dependency relaxation applies to that branch. Top-level `schema`, `tasks`, `required_tasks` remain exact. Preserve strict schema-1 loading unchanged.

A frozen-review task is new evidence, not a replacement Coder delivery. A recovery manifest normally requires only its new review task; it references the earlier failed receipt in provenance without importing it as a successful prerequisite. The earlier task/audit remains failed and immutable. If that failed task is included in the new required aggregate, the aggregate remains failed.

Foreman remains the only Reviewer creator and findings recipient. Coder gains no diff/reviewer capability. For a frozen-bound Reviewer only, `senate_diff` reads the pinned snapshot, validates current identity as above, and records task/manifest digest/path/before hash/after hash/turn/call attribution after successful delivery. `evaluate` requires those receipts and final checks at the unchanged manifest and crew revision. Never append synthetic write receipts or seed ordinary crew baselines to satisfy a frozen review. Product changes after snapshot/check stale the evidence; one new correction task/manifest may be used within the original envelope. Failure receipts are retained.

## 6. Explicit absent-file observation

Add `Files.observe` and read-only `senate_observe({path})` to existing read-capable roles. Success returns exactly `{state:"present",text,sha256}` or `{state:"absent"}`. Apply the same protected-path, root-identity, no-link, regular-file, byte-bound and UTF-8 checks as `read`. Only final-component ENOENT beneath an already-open safe existing parent is an expected absence. Missing intermediate directory, dangling link, EACCES, EIO, decoding/size violation, root drift, policy denial and transport failure remain errors. Revalidate anchored root before returning absence. Keep `senate_read` strict: a missing file still fails. A declared absence is a successful observation receipt, never successful artifact evidence. Do not recategorize the historical unknown failed read; its cause remains unknown.

## 7. Verification and acceptance matrix

Use stdlib-only helpers consistent with current controller patterns; no new external service. Publish machine-readable v1 interface/schema and fixtures under `deploy/codex/fixtures/outcome-driven-delivery/`. Fixtures contain synthetic identities/provenance only. A single integrated test must pass the actual adapter prepare output unchanged through Senate admission/review loading and verify the returned receipt through the actual adapter classifier; retain both source revisions and exact fixture hash. Running the same fixture in independent unit tests is useful but is not that compatibility proof. Producer unavailable means explicitly unfinished acceptance.

| Boundary test | Required observation |
| --- | --- |
| Fresh broker/task IDs, same goal; cap N | At most N reservations execute; N+1 rejected before model execution |
| Multiprocess concurrent admissions, last slot | Exactly one permit; no oversubscription |
| Kill after reserve/before RPC; replay same ID | Reservation retained; replay denied; next unique attempt consumes another slot |
| Wrong goal/root/digest, changed limits, fake extension, malformed/private/link state | Fail closed without model execution; old state unchanged |
| Exact deadline, lock wait, queued tool, long check, peer/child/interactive turn | Reject/interrupt at specified boundary; no post-expiry product mutation |
| Unknown token data | Unknown/null persists across receipt serialization and adapter classification |
| Existing product file, frozen before/current hashes | Reviewer gets real diff and final checks, no product writes; attributed diff delivery |
| Baseline/after/provenance mismatch, root swap, current drift | Review rejected/stale, no silent repin |
| Protected-source snapshot | Diff only for listed pinned bytes; source protection unchanged; final operator hash validation required |
| Earlier failed task, new frozen review passes | Old receipt byte-identical and failed; new success makes no claim to repair it |
| Empty Coder, no writes, spoofed role/call, dead/busy owner, delivered-failed diff/check | Existing attribution, permissions and failure poison regressions remain |
| Observe final ENOENT vs intermediate ENOENT/EIO/EACCES/links | Only defined safe absence succeeds; strict read remains failure |

Coordinator registers exact existing repository source checks: `python3 deploy/codex/test-guarded-runtime.py`, `test-launch-gate.py`, `test-install.py` (same directory); also `test-runtime-qualification.py` for changed qualification binding and new outcome boundary test. Run remaining documented repository regression gates from `docs/deploy.md` (isolated Claude hooks/launcher/arm/doctor) and affected Socrates/runtime/upgrade tests as required by operator contract. Tool-catalog/native/live checks need appropriate host prerequisites and explicit existing authority; never equate synthetic fake RPC with live compatibility. Every check result states source revision, fixture revision and actual exit/status. This planning seat has no check registry/acceptance contract and ran no implementation checks.

Required acceptance checks run once on final artifacts; their failure poisons that task. Development Red/Green requires a distinct nonrequired check registered by the operator; otherwise implement before acceptance. Missing checks or unsupported host prerequisites are incomplete evidence, not authority for shell fallback. Preserve failed startup/transport evidence and diagnose before any new launch; no blind retries or same-byte product writes.

## 8. Implementation phases and Foreman handoff

The living phase list is `remaining-ipd.md`. Do not create `current-ipd.md` during planning.

1. Coordinator reviews design, supplies trusted existing goal record/ceiling and prior consumption, and pins producer/consumer fixture/schema hashes. This consumes no new authority and cannot retrospectively enforce the old launch. Publish the adapter’s exact source entry points once its owner inspects them.
2. Coordinator launches one peer Foreman under the inherited original goal; Foreman dispatches one Coder for helper/schema/fixtures and protected-source patch proposals. Coder can write only allowed source; protected changes are proposed as retained Markdown patch artifacts under `.scratch/`, with target preimage hashes and bounded scope. Never weaken protected directories or add a generic execution/apply tool. Coordinator applies reviewed exact patches through its authorized host path, checking preimages and retaining patch/application hashes.
3. Under the same goal, coordinator launches the candidate through existing qualification procedures; Foreman owns one Reviewer consuming operator snapshots for protected source and ordinary/frozen contracts for other artifacts. An old broker cannot itself prove new consumer behavior; retain genuine guarded planning/build/review receipts and label each running implementation. Operator-applied changes must never be attributed as Coder broker writes. Run registered final regressions and one connected producer-consumer fixture; one integrated review and at most one consolidated correction pass, each admission counted.
4. Coordinator records acceptance completed/unfinished, source-only hold and native integration gap; commits/pushes authorized source with unrelated work preserved. No installation, activation, merge or third-repo changes. At original deadline stop model/product work and perform safe bookkeeping only; do not reset the envelope.

Foreman brief: implement this spine with one Coder, stdlib durable locking and strict schemas; preserve source protections and receipt attribution; arrange operator application of protected patches and snapshot review; own Reviewer findings; count every turn/correction under the original goal; return concise coverage/evidence/unfinished-acceptance status. Coordinator owns git operations and cross-owner integration. This document recommends the handoff and does not launch any worker.

Design self-review: diagram, component boundaries, exact interfaces/data variants, upstream/downstream dependencies, replay/concurrency/partial-failure handling, trust boundary, migration and boundary-test mapping are present. Operational state grows only with the operator cap; bounded reads reject oversized records rather than prune history. No historical failure, installation status or check success is reclassified by this design.
