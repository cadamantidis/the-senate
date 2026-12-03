# Repeatable runtime qualification

Use `status` to inspect exact-runtime admission without launching a model.
The public source distribution includes offline broker and installer checks.
Fresh runtime qualification additionally requires the owner-maintained native
boundary verifier. The public native entry point exits without a report.

To prepare a private qualification package, restore the reviewed verifier at
`deploy/codex/accept-native-boundary.py` in the owner's private source checkout
before running the ordinary package plan. Review and verify the installer plan
for that source. The package inventory and qualification fingerprint bind the
actual verifier bytes. Archived receipts qualify only the exact installation and
assertions they cover. A different fingerprint requires fresh evidence.

Run `python3 -B ~/.agents/skills/senate/scripts/senate_upgrade.py run` from the
owner-reviewed installation after an Orca or Codex update. The normal `run`
checks installed packages, streams each phase and returns a structured summary.
It reuses exact accepted runtime and adapter evidence when present.

A new runtime must pass the exact native tool catalog, native write denials,
automatic policy/input and wrong-nonce checks, and contracted crew assertions.
Private candidate admission applies only to exact generated Git fixtures, expires,
and is removed after testing. It never admits a user's project. Accepted receipts
bind executable/interpreter/OS identities, broker/qualifier/assertion code and role
bytes. Document-only and Git commit changes do not invalidate runtime evidence.
Runtime receipt promotion follows all runtime gates and an unchanged fingerprint.
The separately owned installed adapter then performs or reuses its actual Orca
smoke probe. Integration failure does not retroactively claim runtime failure;
the overall command remains blocked until integration evidence passes.

Raw attempts and bounded diagnostic excerpts are retained under the private
qualification recovery root; the last JSON line names the exact record. A failed
or interrupted attempt is preserved and is never silently replayed. Inspect the
reported phase before a fresh attempt. After reconciling a terminal failed attempt,
use `run --retry-record /absolute/private/attempt-directory` to acknowledge that
exact inspected record; a running/uncertain attempt cannot be retried this way. Login, package drift,
unsupported native tools or host API changes remain genuine blockers. Do not
rewrite an acceptance record, expand a version range, edit the other owner's
package, or relax sandbox policy to force a pass. Repair an incompatible source
through its owner and run appropriate changed-code tests once.

For a terminal Orca phase failure, the outer command passes the exact probe
record from that attempt to the adapter. The adapter independently validates
whether that particular failure is safe to retry; uncertain launches remain
blocked. The explicit outer retry does not itself establish that a retry is safe.

The shared readiness consumer binds the exact protocol-1 admission at prepare and
rechecks it before launching. Readiness must match that admission, actual version,
nonce, requested role/model/worktree and enforced policy. Runtime admission is
separate from Task success: a contract-free Orca fixture remains unverified and
nonaccepted, while the separate contracted crew must actually succeed.

Existing conversations, source worktrees, global config/auth and unrelated skills
are preserved. This is an on-demand operation; no background schedule or tool
update is installed. The first deployment of this protocol is a normal reviewed
package release. Subsequent compatible runtime updates create only private
receipts and disposable lifecycle records. A skill cannot suppress host sandbox
approval; a user-granted prefix for the copied narrow command can avoid repeated
execution prompts without granting a generic Python or shell exemption.
