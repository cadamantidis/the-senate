# Outcome-driven delivery brief

## Assignment and outcome

Delivery owner: the-senate coordinator. Original
goal identity: `outcome-driven-delivery-2026-11-12`. This is an authorized source
design/build assignment; installation, global activation, merge and third-repo
changes are excluded. Preserve the existing conversation and unrelated work.
First-pass envelope began 2026-11-12 17:47 UTC and ends 18:47 UTC; finish safe
bookkeeping afterward without resetting the envelope. No numeric token budget
was authorized. Mentor brief, learning checks disabled; reporting to coordinator.

Deliver a guarded Architect design, a small connected trusted-host implementation,
synthetic contract fixtures, regression evidence, and committed/pushed source.
Success means an original goal retains launch allowance and deadline across new
task names and broker processes; reviews can examine operator-pinned existing
artifacts without artificial writes; earlier failures remain failures.

## Verified source leads

`deploy/codex/guarded_runtime.py` currently has per-Broker in-memory baselines,
set on first Coder write. `evaluate` marks failed operations as runtime failures,
requires attributed successful write receipts for contract artifacts, and checks
review diffs against current revision. `load_contracts`/dispatch constrain review
dependencies. These are source observations, not a diagnosis of the original
unknown failed read. Do not broadly swallow read failures or give Coder reviewer
tools. Existing transport/policy/task/acceptance distinctions must survive.

## Proposed minimal interface (provisional v1)

An operator-owned private goal record, outside the model worktree, carries a
stable goal ID, acceptance criteria, authorization reference/provenance, immutable
limits (attempt ceiling and absolute deadline), original start time, and durable
attempt reservations with parent lineage. Launcher supplies an existing record
reference and unique attempt identity; fresh task IDs never create allowance.
Trusted host atomically reserves before model execution, counts uncertain/crashed
launches conservatively, and rejects replay as a second execution. Models have
no goal creation/extension tool. Extensions require an explicit trusted operator
authority record, never model prose. Estimates/reservations/observations remain
separate; provider token coverage is unknown unless verified receipts supply it.

Frozen artifact input is an operator-owned manifest with anchored paths, pinned
current hashes, before-content/baseline hashes and provenance. A live Foreman
still owns Reviewer creation and findings. Frozen review is a new task with its
own evidence, never a rewrite of the failed original task. Explicit absent-file
observation may return absent only for safe expected ENOENT; actual I/O, policy
and transport errors remain failures.

the shared adapter owns adapter prepare/launch producers and common policy. Senate
owns goal state/admission and guarded review consumer. Publish the actual schema
and source entry points after Architect review. Use shared synthetic fixtures;
two independent fixture tests are not end-to-end compatibility. Native Orca
integration outside these owners remains a named gap, not permission to edit it.

## Crew and scope

One actual guarded Architect pass: planning only, no implementation or Foreman
spawn. Coordinator reviews its retained design then launches one peer Foreman,
normally one Coder plus its owned Reviewer. One integrated review and at most one
consolidated correction pass. Inspect startup/transport problems; no blind launch
retry or artificial same-byte product writes. Runtime source is protected from
its own broker, so design must identify any required operator-mediated patch
application while retaining genuine guarded planning/build/review evidence.

## Acceptance

- New broker/task identities cannot reset the original cap; concurrent admission
  cannot oversubscribe; exhaustion rejects before model execution.
- Unsafe extension and replay are rejected; crash reservations remain counted.
- Deadline enforced at useful launch/turn boundaries with exact scope stated.
- Frozen artifacts review without product writes, live review ownership intact,
  hash/provenance mismatch rejected; earlier failure unchanged.
- Unknown token coverage remains unknown, with no invented zero/observed usage.
- Native receipt attribution, role permissions and real failures stay intact.
- Current repository-required checks and meaningful synthetic boundary tests pass.

If the envelope cannot cover all requirements, deliver the smallest connected
usable slice with explicit unfinished acceptance and source-only rollout hold.
