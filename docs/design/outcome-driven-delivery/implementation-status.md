# Outcome-driven delivery: source result

Historical source checkpoint. Later installed qualification and narrow actual
frozen-review acceptance are recorded in [final closeout](closeout.md).
The earlier pending/held gaps below remain historical evidence, not current
claims about the final installed adapter.

2026-11-12 source checkpoint. See [closeout](closeout.md) for later installed verification.
The tracked [brief](brief.md), actual guarded [Architect design](design.md),
[coordinator decision](coordinator-review.md), [v1 contract](contract.md),
[integrated static review](integrated-review.md) and synthetic fixtures are retained.
This status supersedes design-time proposed sequencing, not historical failures.

## Implemented source behavior

- An existing operator-owned goal state and pinned policy digest bind original
  identity, criteria, authority, ceiling and deadline across brokers/task names.
  Stable local-file locking, fsynced atomic replacement and single-use in-process
  permits prevent oversubscription/replay; uncertain reservations remain spent.
- The root reservation precedes app-server entry; child, peer and later model
  turns consume the same allowance before `turn/start`. Deadline gates cover
  launch, turns, callbacks, check launch/wait and final evaluation. Expired work
  fails policy/task acceptance while observed completed transport is preserved.
- No model-facing creation, extension, reset or refund capability exists. Changed
  policy/provenance and unknown parents reject. Valid extension support is
  deliberately absent in v1; any future extension needs separately trusted
  operator authorization binding old/new policy, issuer, reason and time.
- Schema-2 frozen Reviewer tasks use operator-pinned current/baseline bytes and
  provenance, live Foreman ownership, attributed diff/check delivery and current
  hashes. No new Coder write is needed; ordinary artifact contracts retain their
  own-write requirement. A successful new review cannot erase an earlier failure.
- `senate_observe` reports only safe final-component ENOENT as absent. Missing
  parents, policy denials, links and actual I/O errors fail; `senate_read` stays
  strict. The motivating historical failed read's cause remains unknown.
- Audit schema 2 and automatic protocol 1 retain transport/task semantics with
  additive goal/usage evidence and explicit v1 capabilities. Installer inventory
  and qualification fingerprints include runtime dependencies and fixture bytes.
  Role charters require a goal-progress decision after local success.

## Validation and correction

The owner ran 17 new outcome boundary tests, 45 guarded runtime tests, 18 installer
(including source disposal), 11 runtime qualification tests, 6 launch-gate tests,
5 Socrates tests, 254 Claude hook cases, 196 launcher cases, 94 arm assertions and
113 doctor assertions. Original upstream result counts are retained in
[evidence/validation.json](evidence/validation.json). No live candidate model
acceptance is inferred from these source/synthetic checks.

The single consolidated correction repaired harness argument collisions, updated
peer mocks for lineage, removed a deliberately failed runtime read from a success
fixture while preserving denial tests/failure poisoning, preserved transport
classification on late policy failure, and made partial-turn bookkeeping honest.
A baseline hook check also exposed case 242's `printf | grep -q` SIGPIPE race under
`pipefail`; a focused reproduction observed exit 141 on genuine entries, and
consuming the pipe fixed the test without modifying production guards.

## Crew evidence and acceptance boundaries

One guarded Architect actually wrote the design. One Foreman/Coder build failed
at its existing 600-second outer timeout; its failed/unverified evidence remains
retained privately. One supported review-only recovery used an owned Reviewer
with read-only access to pinned existing artifacts, no product writes and no
candidate installation. It reported no blocking conformance defect; its task and
Architect's task remain contract-free unverified/nonaccepted. No receipt was
manufactured and no additional review/build chain was launched. Owner correction
and host checks are independent source-delivery evidence, not a repair of those
native task outcomes.

The final peer evidence records actual prepare -> guarded argv -> this
`launch`/`Goal` consumer -> actual Broker receipt -> actual adapter classifier
compatibility, with provider `_launch` replaced and package/Orca fixtures synthetic.
The closeout owner independently verified all eight recorded producer/consumer
hashes against worktree bytes and committed blobs. This is connected source
compatibility, not independent mirror tests or installed/provider acceptance;
see [compatibility evidence](evidence/compatibility.md). This documentation-only
successor does not change the tested Senate source identity or rerun its suites.

## Usage, enforcement scope and held rollout

Provider token observation and cost are unavailable: input/output/total are null
and coverage unknown, not zero. No numeric user token budget exists; no token cap is
claimed. Attempt reservations are distinct from token estimates/observations.
Three broker launches and five role sessions were observed for this delivery;
there was no retrospective runtime accounting of their manual original envelope.

The new enforcement covers cooperating candidate controllers on one trusted local
host with trusted operator storage/time. Legacy mode explicitly reports absent
coverage. Unrelated native Orca/model launch routes are not fenced. Provider
cancellation is not hard real-time compute termination; semantic progress remains
an accountable coordinator judgment. Clock/host tampering is outside the model
boundary. The source design does not create an AI supervision layer.

The shared adapter does not forward frozen-artifact or operator task/check
manifests; contracted frozen-review recovery through that adapter remains separately
scoped. Independent guarded acceptance remains absent. Candidate live qualification,
installed package/adapter acceptance and deployment are held. Native Orca application
integration outside these repositories is a named uncovered launch path, not authorization to edit it. Installation, global
activation and merge were not performed. Future rollout needs its own authority,
trusted prior-consumption reconciliation and exact candidate acceptance evidence.
