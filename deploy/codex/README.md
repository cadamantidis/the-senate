# Senate Codex deployment

Start with [the operator guide](../../docs/deploy.md).

For Socrates + Mentor brief with a lens selected from the opening answers, see
[interactive Socrates](senate/references/socrates.md). From this checkout:

```sh
python3 deploy/codex/senate-socrates.py --orca --worktree /absolute/project/worktree
```

The installer manages the complete copied Senate package, including a separate
[guarded runtime](../../docs/design/codex-guarded-roles/runtime.md). Architect,
Foreman and Foreman-owned Code-Reviewer run through a private capability broker
on macOS after exact-installation qualification; the shared task-level persona adapter keeps its refusal.
The separate Claude installer remains available.

```sh
./deploy/codex/senate-codex-launch.sh status
./deploy/codex/senate-codex-launch.sh crew --worktree /absolute/project/worktree
```

After a Codex or Orca upgrade, the installed skill can run this command once
with the owner-reviewed native verifier packaged:

```sh
python3 -B ~/.agents/skills/senate/scripts/senate_upgrade.py run
```

It performs bounded checks for changed installations and reuses exact accepted
evidence otherwise. The public source package does not supply the native
verifier required for fresh qualification. See [upgrade operations](senate/references/runtime-upgrades.md).

Source checks: `python3 deploy/codex/test-guarded-runtime.py`,
`python3 deploy/codex/test-launch-gate.py`, and `python3 deploy/codex/test-install.py`.
These policy and installer checks run offline. Fresh native acceptance requires
the owner-maintained verifier and an authorized live run.
