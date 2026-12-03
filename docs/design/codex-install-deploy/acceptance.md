# Codex install/deploy recovery acceptance

Recorded 2026-10-08 on macOS with codex-cli 0.161.0 and Orca 1.4.222.
The inventory found three distinct contracts:

- Claude's installer links personas/references to retained source and points the
  convenience launcher at the protected core. Publication uses the existing
  root-owned/remote-reviewed arm procedure, independently of reference install.
- The adapter maintainer already owns portable persona dispatch and
  global Codex harness. Its installed source snapshot matches this Senate base.
- Senate lacked Codex activation doctrine/reference packaging and a repeatable
  deployment lifecycle. The new installer manages only `.agents/skills/senate`.
  It leaves the shared adapter untouched and detects future source/snapshot drift.

The shared 405-file verification is supplied existing acceptance from the
the shared adapter rollout, not rerun installation or a new Senate live-acceptance claim.
No shared adapter update was needed for this matching-source Senate release. A changed
charter/lens/used checklist needs a separately scoped adapter-owner refresh.

## Fresh acceptance

| Command/check | Observed result |
| --- | --- |
| `python3 deploy/codex/test-install.py` | All 15 tests passed, exit 0; final run 12.460 seconds |
| `python3 deploy/codex/test-launch-gate.py` | All five tests passed, exit 0 |
| `bash deploy/claude/test-hooks.sh` | All 254 cases passed for Architect and Foreman; exit 0 |
| `bash deploy/claude/test-launcher.sh` | All 196 launcher cases passed; exit 0 |
| `bash deploy/claude/test-arm.sh` | All 94 publication assertions passed; exit 0 |
| `bash deploy/claude/test-doctor.sh` | All 113 assertions passed, including failure-direction mutants; exit 0 |
| Installed skill-creator `quick_validate.py deploy/codex/senate` | `Skill is valid!`, exit 0 |
| Actual root `install.sh codex` integration in a fixture home | Plan/apply/verify/doctor/repeated apply passed against a copy of the real installed shared adapter; doctor reported ready and shared file bytes/modes stayed unchanged |
| Source disposal/standalone acceptance | Removed fixture source; copied verifier and doctor passed; copied rollback removed only the first-installed Senate package |

The integration package verified 49 payload files because the fixture adds one
nested executable resource. The initial release has 48 payload files plus its
ownership receipt. This is complete resource/file acceptance, not a model launch.
Tests cover new installation and no-op repeats, removed-resource pruning,
mode/byte/missing/extra drift, unowned conflicts, links/hardlinks, dirty-source and
stale-plan refusal, payload/backup tampering, backup restoration, newer-state
rollback refusal, lock conflict, replacement-error restoration, missing adapter,
changed source snapshot and guarded eligibility refusal. No tests contact a
model, publish a live core, reactivate a schedule or use existing sessions as probes.

## Documentation evidence and limits

Current official [skill documentation](https://learn.chatgpt.com/docs/build-skills)
was fetched through its official Codex redirect. Its local discovery section says:
“Codex reads skills from repository, user, admin, and system locations.” The user
location table names `$HOME/.agents/skills`. This supports the new package path;
it does not prove actual discovery in the operator’s running conversation. The recorded version was Codex 0.161.0.

## Operator deployment follow-up

[The deployment guide](../../deploy.md) provides exact retained-checkout plan,
review, apply, verify, doctor and rollback commands and describes the sole live
effect: adding/updating the copied Senate skill and its resources. Source tests
passed. the operator subsequently approved and requested deployment of the prepared
release; [the deployment record](deployment.md) reports the actual live package
apply and verification. PR review/merge remains separate. Guarded seats stay disabled; the copied
refusal gate is not a security boundary over unrelated Codex sessions.

## Post-merge correction acceptance

The discovery regression failed first with both root and nested `SKILL.md`.
After reference-only manifest renaming, all 17 installer tests and five refusal
gate tests passed. A fixture representing the previous owned layout verifies,
upgrades with an exact backup, and loses the discoverable legacy path while
retaining its bytes and original-path receipt mapping.

The root-entrypoint integration passed in an isolated home against a copy of
the real shared adapter: install, verify, doctor, repeat, source disposal and
standalone rollback all succeeded, with shared files unchanged. The fixture
verified 50 payload files (49 release files plus its nested executable). The
Codex doctrine passed the installed skill validator. No original Claude source
or deployment code changed in this correction. See the deployment record for
subsequent live acceptance.
