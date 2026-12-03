# Integration Patterns

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2026-09-23 -->

> **Superseded:** the patterns below describe the GitHub Copilot deployment (`.github/`,
> `src/.github/`, `#skill:` invocation), which was removed in September 2026. Claude Code
> remains supported: its reference skills are flat `.md` files under `skills/`, the
> activation doctrine lives in `skills/senate/SKILL.md`, and `deploy/claude/install.sh`
> symlinks them into `~/.claude/`. Codex packaging has a separate path in
> `docs/deploy.md`. Kept as the record of the Copilot-era conventions.

## Invoking Skills from Agents (Copilot deployment, removed)

**Pattern**: Agents reference skills in "Cardinal Skills" section and invoke via `#skill:` prefix

**Example**:
```markdown
## Cardinal Skills

**Deliberately invoke these skills when relevant** - they are reference knowledge, not automatic gates:

- **`#skill:bash-standards`** - Shell scripting best practices
- **`#skill:testing-standards`** - Test design and coverage requirements
```

**When to Invoke**:
- Standards skills: When implementing code that needs compliance checking
- Review skills: When validating artifacts at transition gates (Overseer primary user)

**Key Principle**: Skills are "table saws" - never auto-activate, deliberately invoked

## Adding a New Skill (Copilot deployment, removed)

**Steps**:
1. Create directory: `.github/skills/skill-name/`
2. Create `SKILL.md` with YAML frontmatter: `name` (lowercase, max 64 chars) + `description` (WHAT + WHEN, max 1024 chars)
3. Add content body (standards rules or review checklist)
4. Reference in relevant agent's Cardinal Skills section
5. Update [skill-authoring.md](../llm-interface/skill-authoring.md) if new pattern emerges

**See**: [Skill Authoring Guide](../llm-interface/skill-authoring.md)

## Adding a New Agent

TODO: Document when pattern established

## Modifying Agent Workflows

TODO: Document when pattern established

## Testing Agent Behavior

TODO: Document when pattern established

## MCP Server Integration (current, Claude Code)

**Steps to grant a charter one MCP tool:**

1. Name the tool individually on the charter's `tools:` line
   (`mcp__<server>__<tool>`), rather than the server wildcard, unless the whole
   server's surface is actually needed. A whole-server grant (`mcp__<server>`, no
   second `__`) is deliberately left out of `--allowedTools` by the launcher's
   `derive_allowed_tools`, so under `acceptEdits` every call to it prompts instead of
   being pre-approved. This pattern supports optional connectors
   without pre-approving a write against live CRM/Books data (TSD §2.38, D28).
2. Add `ToolSearch` to the same `tools:` line if it isn't already there. Without it,
   every named MCP tool's schema loads into context on every turn instead of on first
   use — this alone was a 27k-token/turn regression, caught only in review. See
   [Tool Reference](../llm-interface/tool-reference.md) for the mechanism.
3. Run a version-matched context-cost fixture
   (under `docs/design/the-senate/features/orca-native-senate/`) before merging, and
   compare against the prior baseline.
4. If the charter is one of the two guarded seats (`architect`, `foreman`), check
   whether the new server needs its own entry in the launcher's `allowedMcpServers`
   `--settings` file — `--strict-mcp-config` does not apply to claude.ai connectors and
   cannot be used to admit one.
5. Remember a dispatched or forked subagent inherits the whole session's loaded MCP
   surface, not just its dispatching charter's `tools:` whitelist — the load-time
   allowlist in step 4 is what actually bounds a guarded seat's subagents, not the
   whitelist.

Full record and evidence: TSD §2.37 (D27) and TSD §2.38 (D28),
`docs/design/the-senate/features/orca-native-senate/tsd.md`.
