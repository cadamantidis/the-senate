# Tool Reference

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2026-09-23 -->

> **Deployment note:** the sections below (`read/*`, `edit/*`, `search`, and the MCP
> wildcards) describe the VS Code AgentSkills tool namespaces used by the removed
> GitHub Copilot deployment. Claude Code is now the only supported target and uses a
> different tool surface entirely — see "Claude Code Tool Surface" below for current
> reality. Kept as a record of the Copilot-era naming.

## Claude Code Tool Surface

A charter's `tools:` frontmatter line is a comma-separated list of Claude Code tool
names, not namespaced wildcards. What actually appears across `agents/*.md` today:

- Built-in tools: `Read`, `Write`, `Edit`, `Bash`, `Glob`, `WebSearch`, `WebFetch`,
  `ToolSearch`. No charter holds `Skill` any more (TSD §2.38/D28, §2.39/D29): every
  charter reads supported reference files directly. These are resources attached to the Senate doctrine.
- Dispatch grants: `Agent(persona1, persona2, ...)` — names the specific personas a
  seat may dispatch (e.g. `Agent(coder, Explore)` on `architect`). A dispatched
  subagent has no `tools:` line of its own and inherits the whole session's loaded MCP
  surface regardless of the dispatching seat's whitelist — see "Granting an MCP tool"
  below.
- MCP tools: `mcp__<server>__<tool>` grants one tool from a connected server;
  `mcp__<server>` expresses a broad connector grant. Review the actual session inventory separately from the persona tool list.

### Connector scope and context

Grant capabilities tied to the charter's needs. Use deferred schema discovery and measure the cost change with a version-matched fixture. On the original profile, four eagerly loaded connector schemas added about 27,000 input tokens per turn, and deferred discovery with those four added about 930. These observations depend on the original model, runtime and connector. See [Orca-native verification](../features/orca-native-senate/verification.md).

### Before removing `Skill` from a seat, grep the whole charter body

A charter's "Cardinal Skills" section is not the only place it can name a skill.
Foreman's charter names the real `dispatch` skill's rubric in its Purpose section, not
its Cardinal Skills list, and D28's audit only found this while editing the charter —
its earlier pass over the Cardinal Skills sections alone had reported that every guarded
seat named only non-invocable senate checklist files. Grep the full body for every
backticked or `#skill:`-style name before deciding `Skill` is dead weight on a seat.
Where the found skill is real (unlike the senate checklist files), the fix is not to
drop the reference but to point the seat at reading the skill's `SKILL.md` directly
(`agents/foreman.md`). The lesson repeated on Sherpa: D28's audit fixed
four charters' non-invocable "invoke the X skill" references but missed Sherpa's own
"Consider invoking `tracer-log` ... and `scope-review`" line, caught only when D29
(TSD §2.39) removed `Skill` from Sherpa's charter and had to re-check every remaining
"invoke" in the body.

### Whole-server grants

A broad connector grant and individual tool approval are distinct. Review the actual loaded surface and approval behavior separately.

### Measured per-turn unit prices (claude 2.1.280, TSD §2.38/D28)

| Tool | Cost/turn |
| --- | --- |
| `Bash` | ~3.2k |
| `Skill` | ~2.6k |
| `Grep` | ~1.05k |
| `Write` + `Edit` (together) | ~0.75k |
| `ToolSearch` + four deferred connector tools | ~0.93k |
| `Glob` | ~0.25k |
| each extra deferred MCP tool (beyond the first, with `ToolSearch`) | ~17 |
| `WebSearch` + `WebFetch` (deferred) | ~0 |

Evidence: `docs/design/the-senate/features/orca-native-senate/evidence/d28-tool-audit/`.
`Skill`'s ~2.6k/turn is no longer paid anywhere: D29 (TSD §2.39, evidence in
`evidence/d29-sherpa-skill/`) confirmed no allow/deny/`skillOverrides` rule can shrink
that cost or close the tool to a named set, and dropped it from Sherpa, the last seat
holding it.

## Read Tools (`read/*`) — Copilot deployment, removed

- `read/readFile` - Read file contents
- `read/problems` - Get compile/lint errors
- `read/terminalLastCommand` - Get last terminal command executed

## Edit Tools (`edit/*`) — Copilot deployment, removed

- `edit/createFile` - Create new file
- `edit/createDirectory` - Create directory structure
- `edit/editFiles` - Modify existing files

## Search Tools (`search/*`) — Copilot deployment, removed

- `search` - Semantic and text search

## MCP Server Wildcards — Copilot deployment, removed

### `context7/*`

- Library documentation lookup
- Requires Context7-compatible library ID

### `azure-mcp/*`

- Azure operations and documentation
- Requires appropriate Azure permissions

### `microsoftdocs/mcp/*`

- Microsoft documentation search and fetch
- Code sample retrieval

## Tool Assignment Patterns

See "Granting an MCP tool to a charter" above, and `agents/*.md` for each charter's
current grant.

## References

- [Phase 1 Custom Agents TSD](../features/custom-agents/tsd.md) - Tool assignment by role
