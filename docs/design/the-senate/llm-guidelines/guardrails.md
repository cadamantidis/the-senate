# Development Guardrails

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2026-09-23 -->

> **Superseded in part:** the GitHub Copilot deployment was removed in September
> 2026; `src/.github/` and `src/.vscode/` no longer exist. The root `install.sh`
> now selects Claude or Codex explicitly. Claude remains supported; the additive
> Codex reference-package path is documented in `docs/deploy.md`, with guarded
> seats disabled. Copilot dual-location sync and `context-map.md` requirements
> have been removed from the list below.

## Non-Negotiable Requirements

### Agent File Requirements

✅ **MUST** include Research First principle  
✅ **MUST** have handoff configuration (except terminal agents)  

### Documentation Requirements

✅ **MUST** follow Living Architecture Pattern for feature documentation  

### Standards Agent Requirements

✅ **MUST** offer interactive fixes (not auto-fix by default)  
✅ **MUST** report violations before applying changes  
✅ **MUST** ask user permission before modifying files  

### Tool Grant Requirements (Claude Code)

✅ **MUST** pair any `mcp__` tool named on a charter's `tools:` line with `ToolSearch`
on the same line — without it the tool's full schema loads every turn instead of on
first use  
✅ **MUST** measure per-turn context cost using an isolated, version-matched fixture before changing a charter’s tool grants or connector settings. See the [historical measurements](../features/orca-native-senate/verification.md).  
✅ **MUST** measure the proposed limited grant before applying it to published charters. Use a dedicated fixture and compare the same prompt under the same runtime.  
✅ **MUST** compare the before-and-after deltas from the same measurement run. Report version and scope next to each result.  
✅ **MUST** manually inspect promoted evidence after any automated redaction. Structured output may contain escaped data and nested fields. Prefer constructing public records from approved fields.  
✅ **MUST** verify effective permission scope with positive and negative controls. Observe the actual denial or prompt layer before asserting runtime behavior. Validate capability reach across each admitted execution route.  

### Guarded-Seat Boundary

✅ **MUST** stop, not route around, when `/wrap-up` (or any skill) can't run from a
guarded seat (`architect`, `foreman`) because its own `PreToolUse` guard blocks the
git/gh/script calls the skill needs — including the wrap-up outcome-row script and the
`git pull` in the primary checkout. Hand off to the human to run it from an unguarded
session (a plain Claude session or a worker) in the same worktree; do not dispatch a
Coder to perform the merge on the guarded seat's behalf, which is the evasion the guard
exists to prevent  

## Consequences of Violations

- Broken agent discovery workflows
- Inconsistent documentation structure
- Loss of user control over automated changes

## Verification

Check compliance by reading the structure against the Living Architecture Pattern
templates in `templates/living-architecture/`. (The `@documentation-standards` agent that
used to verify this was part of the removed Copilot deployment.)
