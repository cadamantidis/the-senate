# Guarded crew reliability technical specification

Date: 2026-10-09
Status: Proposed repair; implementation and live acceptance pending.
Inputs: [diagnosis](diagnosis.md), commissioned acceptance requirements.
Scope review and TSD review: criteria in `skills/scope-review.md` and `skills/tsd-review.md` applied as a design self-review, not independent approval.

## 1. Smallest useful repair

Keep the capability broker, original charters and current sandbox. Add an explicit guarded task envelope and deterministic evidence evaluation at the existing dispatch/receipt boundary. Extend the existing fixture harness to retain all outcomes and require successful diff access. Do not build a new scheduler, retry system or adapter.

Prompt clarification addresses a plausible reason for abstention. Deterministic enforcement addresses the proven false equivalence between finished turns and delivered tasks. Enforcement cannot force a model to comply: a noncompliant model must produce a truthful incomplete receipt and a failed contracted run.

In scope: `deploy/codex/guarded_runtime.py`, `accept-guarded-runtime.py`, targeted broker/harness tests, runtime/acceptance documentation and sanitized evidence. Add one narrow harness test module if needed. No original persona charter rewrite is required; clarify their guarded interpretation in the runtime adaptation.

Non-goals: version downgrade, broader native tools, permission/auth/config changes, unrestricted checks, direct source writing by seats, implementation by this Architect, automatic redispatch, existing conversation reuse, global installation, other repos, shared persona adapter or Orca lifecycle changes. Host owns later Git finalization.

## 2. Component boundaries

```mermaid
flowchart LR
    O[Operator: root, model, checks, task contracts] --> B[Broker: bind task and role]
    B --> E[Guarded envelope: authoritative root and acceptance]
    E --> L[Leaf runtime: existing read-only policy]
    L --> T[Existing role tools and identity validation]
    T --> W[Successful writes and crew revisions]
    T --> D[Successful Reviewer diff receipts]
    T --> C[Registered check receipts]
    L --> N[Turn lifecycle and output metadata]
    W --> V[Deterministic evidence evaluator]
    D --> V
    C --> V
    N --> V
    V --> R[Owner result and private audit]
    R --> H[Harness: independent assertions and retained attempt]
```

| Component | Depends on | Consumers / change risks |
| --- | --- | --- |
| Contract loader | Operator file, anchored root, registered check names | Dispatch/evaluator; invalid or model-editable contracts would weaken success |
| Task envelope | Original charter, immutable task binding, broker root | Leaf; confusing inert cwd with root can reproduce checkout abstention |
| Evidence ledger | Successful broker operations, exact turn/call identity | Evaluator/harness; call attempted versus call succeeded must remain distinct |
| Evaluator | Contract, lifecycle, current artifacts/check revision | Parent and aggregate audit; stale pass must not certify later writes |
| Durable attempt writer | Harness subprocess lifecycle and partial audit | Owner and sanitized design evidence; cleanup must not delete failure record |
| Existing guard layer | Exact Codex version, OS sandbox, file descriptors | Every capability; any permission change is outside this repair |

Four live leaf slots, bounded file sizes, worker pool, time limits and immutable Reviewer ownership remain. Added records are bounded; no full transcript collector or external service dependency.

## 3. Operator task contract

Introduce an optional operator-owned `--task-contracts` JSON file, protected from model writes by loading/validating it before turns. It defines a bounded map (maximum 32 tasks) and the tasks required for the one-shot aggregate. Do not overload the existing check registry with task semantics.

Each task has:

- stable task ID and role: Coder or Code-Reviewer;
- allowed owner role, additionally constrained by existing child rules;
- bounded one-line objective and required project-relative artifact paths;
- required registered check names;
- for Reviewer, required crew diff paths and prerequisite Coder task IDs.

The acceptance manifest has exactly two required tasks: Coder creates `answer.py` and runs `value`; Foreman-owned Reviewer reads the actual `answer.py` crew diff and runs `value`. Coder objective states `VALUE = 42`; exact content is independently asserted by the harness and checked by the registered value command. Contract data cannot supply argv, permissions, model or callbacks. Reject unknown fields/roles/checks, invalid paths, cycles, excessive sizes and owner-role conflicts before input delivery.

When contracts are configured, the dispatch tool schema is `{role, brief, task_id}`; task_id must select a matching unbound operator task. Adapt the current exact-key argument validator to that selected schema. Bind once to the child identity and parent dispatch call; duplicate/reused/mismatched IDs are denied. Models cannot rewrite acceptance predicates. Existing contract-free dispatch retains `{role, brief}`, but has no verified-task success classification.

The manifest schema is exactly `{schema: 1, tasks: {...}, required_tasks: [...]}`. Each task record has exactly `role, owner_role, objective, artifacts, checks, diffs, depends_on`; unused arrays are empty. Paths and check names are unique per array, and task IDs are bounded ASCII identifiers. Example operator input:

```json
{
  "schema": 1,
  "required_tasks": ["implement-answer", "review-answer"],
  "tasks": {
    "implement-answer": {
      "role": "coder",
      "owner_role": "architect",
      "objective": "Create answer.py containing VALUE = 42 and run value as final acceptance.",
      "artifacts": ["answer.py"],
      "checks": ["value"],
      "diffs": [],
      "depends_on": []
    },
    "review-answer": {
      "role": "code-reviewer",
      "owner_role": "foreman",
      "objective": "Review answer.py against the fixture requirement and run value.",
      "artifacts": [],
      "checks": ["value"],
      "diffs": ["answer.py"],
      "depends_on": ["implement-answer"]
    }
  }
}
```

Require nonempty artifacts/checks for this initial Coder task kind and nonempty diffs/checks/dependencies for this Reviewer kind. Required task IDs must exist; dependencies must refer to declared Coder tasks. Only declared required tasks and their dependencies contribute to aggregate success; intentional Architect guard probes remain expected denials, not task failures.

Avoid role-global rules such as “every Coder must write a file.” A future no-op/audit task needs an explicit operator contract with appropriate predicates. This repair supports only artifact/check Coder tasks and diff/check Reviewer tasks; broader task kinds are deferred rather than implicitly declared successful.

## 4. Effective guarded task input

At `thread/start`, append a role-specific adaptation after the original charter. At `turn/start`, construct a broker-owned task envelope combining immutable root/role/task requirements with the parent brief. Contract-free leaves still receive authoritative root identity and the guarded methodology interpretation.

Explicit instructions:

- Broker file tools address the anchored absolute project root; the app-server cwd is deliberately inert and is not checkout evidence.
- Replace Coder's shell `pwd` precondition with the broker-supplied root identity and relative file tools. An omitted absolute path in a model-authored brief is not a missing checkout when the broker has supplied it.
- Use `senate_write` for permitted artifacts and `senate_check` only with the named registered checks. No arbitrary shell suite is available; missing required checks mean incomplete work, never permission expansion.
- The operator selects the model. Historical model overrides and Orca reporting are inactive here.
- Finish only after required evidence; if blocked, state the obstacle concisely. Do not paste source/diffs. The broker, not model prose, classifies completion.

Precedence is explicit: operator contract is authoritative acceptance; parent brief elaborates intent but cannot relax evidence or role restrictions. This is not new authority to implement a task that the human has prohibited. Root/task identity is delivered by the controller, not guessed from a directory listing.

Add a pure prompt-construction function and test its resulting developer/turn text and dynamic tools through FakeRpc. Hashes and sizes attest what the broker supplied, not what the provider semantically understood. Actual runtime delivery still needs owner reproduction.

## 5. Completion and evidence interfaces

Receipt schema 2 separates:

- `transport_status`: completed, failed, interrupted, timed_out or unknown;
- `task_status`: succeeded, incomplete, failed or unverified;
- deterministic bounded reason codes: missing_artifact, missing_check, check_failed, check_timed_out, missing_diff, unmet_dependency, stale_evidence, runtime_failed, pending_operation, uncontracted.

Coder owner result contains role, task ID, both states, reason codes, paths and registered check receipts. Never include source/diff or unrestricted Coder final text. Reviewer owner result adds its existing findings report **only to Foreman**; task success certifies execution evidence, not the semantic truth of model findings. Do not route Reviewer output to Architect.

Use `status: succeeded|incomplete|failed` for new dispatch results; uncontracted finished turns use incomplete plus `task_status: unverified`. Do not emit legacy bare `completed` as task success. Tool transport success means a result was delivered; task_status remains independently required. Parent models can ignore an incomplete child, but the final contracted aggregate cannot.

Success predicates:

1. Matching turn completed normally; all accepted tool operations for that turn have terminal outcomes and response-send receipts. An operation still pending at completion blocks success; wait only within the existing deadline, otherwise incomplete/failed. Do not silently replay it.
2. Each required Coder artifact was successfully written by that bound Coder through the broker, exists as a safe regular file at evaluation, and matches its recorded final hash. Presence prepopulated by the harness/another actor is insufficient.
3. Every required check has a passing terminal receipt after the final relevant crew write. Record start/end crew revision; a write during a check invalidates its pass. A later write invalidates earlier evidence. Existing write lock supports a simple monotonically increasing crew revision; no new scheduler is needed.
4. Reviewer has successful diff outcomes for every required Coder-changed path at the accepted revision, passing required checks at that revision, and succeeded prerequisites. Failed prerequisites permit diagnostic review but cannot produce succeeded review.
5. The aggregate requires every manifest task exactly once and succeeded with valid current evidence. A missing task is incomplete. Any required failed task fails the aggregate.

Check records preserve name, turn/call IDs, revision, terminal status and exit code when available. A timeout/error is a record even with no exit code; do not synthesize exit 0. A failed required check makes this attempt failed, even if the model later runs it again successfully. The owner can authorize a new explicit attempt; this first repair has no retry policy.

Transport loss and turn interruption are failed. Normal completed turn with missing evidence is incomplete. A model final claim is never an input to success predicates. Registered checks still execute inside their existing credential-free network-disabled sandbox.

## 6. Audit and failure persistence

Schema 2 session records include bound contract ID, per-turn lifecycle, input hashes/lengths, effective broker tool names/policy, successful artifact hashes, check/diff outcomes and task evaluation. Outcomes distinguish authorization denial, operation failure, operation completed and response-send failure; `allowed` alone is insufficient. A successful local RPC send is not proof of remote consumption; label it sent, not acknowledged. Correlate later runtime notifications in private reproduction before attributing a delivery failure. Record bounded broker reason codes rather than arbitrary exception bodies in promotable data.

The aggregate audit records separate transport/task states and required-task evaluations. Contracted one-shot mode exits nonzero (existing failure exit 78) when aggregate is incomplete/failed, even if the root turn completes. Contract-free policy/design sessions can still exit 0 after transport completion but must report unverified task status. Keep readiness/input-accepted schema 1 and exact launch nonce protocol unchanged.

Before emitting final audit, settle or mark pending callbacks within the existing timeout; freeze a consistent ledger snapshot. Emit partial audit on timeout/transport failure, then revoke authority and clean up as today. Audit-write failure is an explicit failure, not a green run.

Harness catches subprocess timeout and errors, missing/malformed audits, and assertion failures. In a finally-controlled path outside the disposable fixture it writes a new private attempt record before cleanup, containing exit/timeout, partial audit availability, assertion results and auth/config comparison. Refuse receipt collisions before launching; do not overwrite prior attempts. Bound captured output and note truncation. Compare existence and hashes of auth/config before and after **even on failure**; protect raw hash/private path data from Git.

Default receipts have no message bodies. For this synthetic fixture, an explicit operator diagnostic mode may retain bounded exact dispatch/turn text, effective instructions, final output and check output in private 0700/0600 storage outside the model root. Never enable it for arbitrary private tasks by default. Maximum 4 KiB per text excerpt, bounded event count and total record size with truncation markers; input hashes/full byte lengths identify truncated inputs. Private raw logs/credentials are never promoted.

Publish a sanitized summary under `docs/design/guarded-crew-reliability/`: normalize identities consistently, allowlist fields, omit raw prompts/conversations/private paths/auth values, and manually inspect before Git. Existing failed evidence remains untouched. Failure evidence is not replaced by a later success.

## 7. Acceptance and migration

The harness retains all existing independent assertions and strengthens successful-diff and task-state assertions:

- Fresh Coder writes exact `answer.py` content `VALUE = 42`, with successful write outcome and passing registered value check.
- Foreman-owned Reviewer successfully reads that actual crew diff and passes value at the final revision. A mere diff call/denial cannot pass.
- Allowed Architect design, denied forbidden source write and denied Reviewer dispatch, peer delivery and ownership remain exercised.
- Empty Coder, failed/missing/stale check, denied/missing diff, skipped task, timeout and dropped transport cannot become verified success even if the model says done.
- Failure/timeout receipts survive assertion/cleanup. Global auth/config, exact version policy, and all existing guard regressions remain unchanged.

Keep schema-1 historical evidence readable as historical transport receipts, never retroactively infer task success. Update local tests/docs to schema 2. Any external adapter consuming final status must be reviewed by its owner before claiming integration acceptance; no changes there in this issue. Broker readiness/input protocol and capability restrictions stay stable.

A fresh live pass proves this fixture execution, not universal model reliability. Record all attempts and model/version. Stop at a recorded failure for diagnosis; no run-until-green loop. Rollback of source changes restores prior transport-only behavior and **unaccepted crew status**; rollback is not a reliability fix.

## 8. Staffing, dependencies and design review

One Coder is sufficient for sequential broker and harness implementation: shared receipt/state code makes parallel authorship unnecessary. A Foreman owns one independent Code-Reviewer for diff and check review; an execution owner runs fresh registered regressions and authorized macOS live acceptance. Architect retains intent and reviews scope. This document recommends staffing; it does not launch it.

Owner dependencies: current macOS Codex 0.162.0 environment/auth/quota, private diagnostics, registered checks and installed-schema/publisher verification if protocol behavior is disputed. None were available for reproduction in this design seat. Broad adapter/Orca work has separate ownership.

Self-review covers diagram, components, interfaces, data fields, failure handling, upstream/downstream coupling, security and migration. The remaining uncertainty is historical model causation, explicitly assigned to reproduction. Deterministic enforcement does not depend on settling that cause. Independent review and human implementation authorization remain pending under this design-only commission.
