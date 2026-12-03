# Senate installation and deployment

The installer offers a copied Codex skill package and an independent Claude Code reference installation. Start from a reviewed, clean Senate checkout. The Codex package owns only the Senate skill directory. A shared persona-dispatch adapter, where available, has its own maintainer and release lifecycle.

## Codex operator commands

Use Python 3.11 or later and Git. From the checkout, inspect a plan in a new private directory before applying it.

```sh
./install.sh codex plan --plan <plan-directory>
./install.sh codex apply --plan <plan-directory> --backup <new-backup-directory>
./install.sh codex verify
./install.sh codex doctor
```

Review the source identity, exact payload and before/after hashes, modes and ownership recorded by the plan. Apply requires the target to match its recorded prior state. The managed target is `~/.agents/skills/senate/`. The package preserves source references and Claude manifests without exposing them as a second discoverable Codex skill. The copied verifier and rollback helper survive removal of the source checkout.

`verify` checks managed file integrity. `doctor` also checks alignment with a separately installed shared adapter, including eligibility and audited source snapshots. Adapter drift requires a separate review and update by its maintainer. Installation and doctor results establish file integrity and alignment. Runtime and task acceptance require separate evidence. See the [original package deployment](design/codex-install-deploy/deployment.md) and [Codex 0.163.0 source acceptance](design/codex-guarded-roles/upgrade-0163.md).

## Repeats, updates, drift and rollback

Repeating the same successful plan is a no-op. Whole-package updates prune removed owned resources and preserve resource modes. Plans and backups retain exact inventories. Unexpected files, symlinks, hard links, changed modes, stale targets and tampered copied payloads stop the operation. Preserve an unexpected state and review it before attempting a new apply.

```sh
./install.sh codex rollback --backup <backup-directory>
```

Rollback requires the exact installed state from that apply. A first-install rollback removes the owned package. An update rollback restores the previous package. Verify afterward. The staged directory replacement handles a caught replacement error. An abrupt process or machine interruption can require inspection of the staged copy and retained backup.

## Guarded runtime and version qualification

The [guarded runtime guide](design/codex-guarded-roles/runtime.md) describes broker boundaries, role ownership and the distinction between transport and accepted work. [Historical qualification](design/codex-guarded-roles/upgrade-qualification-protocol.md) records the tested runtime pair and the required evidence. Offline checks establish fixture behavior. The reviewed owner-side verifier is required when fresh native evidence is needed. The public refusal entry point fails closed without it. Existing matching complete qualification records can be reused under the original fingerprint and receipt gates. See [runtime upgrade operations](../deploy/codex/senate/references/runtime-upgrades.md). The file installer makes no live compatibility determination.

## Isolated acceptance before deployment

```sh
python3 deploy/codex/test-install.py
python3 deploy/codex/test-launch-gate.py
bash deploy/claude/test-hooks.sh
bash deploy/claude/test-launcher.sh
bash deploy/claude/test-arm.sh
bash deploy/claude/test-doctor.sh
```

The [installer acceptance record](design/codex-install-deploy/acceptance.md) records the original fixture checks and scope. Review current source and fixture support for the runtime version you intend to operate.

## Claude Code references

```sh
./install.sh claude
```

The Claude installer links persona, lens and reference files against the retained checkout and backs up conflicts. Keep the linked source available. Protected launcher and policy publication has an independent operator-controlled review procedure. Reference installation does not publish the protected core.

## Mentor resource

The canonical passive resource is `skills/mentor.md`. Codex installation packages it as a source asset. Claude installs it alongside the Senate references. Mentor uses a reviewed instruction block in an authorized brief. New tasks default to brief teaching and disabled learning checks. An existing conversation requires explicit activation or a fresh read to pick up an updated block. See the [Mentor design](design/mentor/tsd.md).
