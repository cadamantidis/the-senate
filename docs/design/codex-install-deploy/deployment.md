# Senate Codex package deployment

The first live package installation on 2026-10-08 applied a reviewed clean-source package with 48 payload files and one ownership receipt. The installed standalone verifier matched all hashes and modes. Doctor reported ready with zero issues, and the independently maintained shared adapter’s 405-file verification passed before and after. Guarded-role availability remained disabled at this stage. No model task ran during package verification.

## Post-merge discovery correction

A refreshed catalog exposed both the Codex doctrine and the legacy nested manifest as skills named `senate`. The installer now preserves legacy manifests byte for byte as `SKILL.md.source`, records their original paths and requires exactly one discoverable manifest. A backed-up upgrade installed 49 payload files plus the receipt. The live package contained only the root manifest. Verify and doctor returned ready outcomes, and shared files remained unchanged.

The [installation acceptance](acceptance.md) details fixtures for package ownership, drift, source disposal and rollback. The [operator guide](../../deploy.md) describes planning and rollback using the backup from the exact apply. Historical package checks establish discovery layout and integrity at that point in time. Later runtime evidence lives in [guarded broker acceptance](../codex-guarded-roles/acceptance.md).
