# Agent YAML Frontmatter Schema

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2026-09-23 -->

> **Deployment note:** the `tools`, `model` and `name`/`description` fields below
> describe the VS Code AgentSkills schema used by the removed GitHub Copilot
> deployment. Claude Code's actual `agents/*.md` frontmatter uses a different `tools:`
> syntax — see the "Claude Code" note under `tools` below, and
> [Tool Reference](tool-reference.md) for the full current tool surface and the MCP
> grant pattern.

## Required Fields

### `name`

- **Type**: String
- **Purpose**: Agent display name in VS Code
- **Example**: `"Socrates"`

### `description`

- **Type**: String  
- **Purpose**: Shown in chat input placeholder
- **Example**: `"Interview users to define precise task scope"`

### `tools`

- **Type**: Array<String>
- **Purpose**: Available tool namespaces
- **Examples**: `['read/readFile', 'edit/editFiles', 'search', 'context7/*']`
- **Claude Code**: a single comma-separated string, e.g.
  `Read, Write, Edit, Bash, ToolSearch`
  (Sherpa's grant — no charter holds `Skill` any more; see [Tool
  Reference](tool-reference.md) for the current per-seat grant and TSD §2.39 (D29) for
  why Sherpa `Read`s its vendor skills directly instead). Any `mcp__` tool named here
  must be accompanied by `ToolSearch` in the same list, or its full schema loads on
  every turn instead of on first use — see [Tool Reference](tool-reference.md) and TSD
  §2.37 (D27).

### `model`

- **Type**: String
- **Purpose**: AI model preference
- **Standard**: `"Claude Sonnet 4.5"`

## Optional Fields

### `infer`

- **Type**: Boolean
- **Purpose**: Enable automatic delegation
- **Default**: `false`
- **Senate Standard**: `true` (allow agents to invoke each other)

### `handoffs`

- **Type**: Array<Object>
- **Purpose**: Next-step workflow suggestions
- **Structure**: `{ label, agent, prompt, send }`

**Current Pattern** (post-AgentSkills integration):


```yaml
handoffs:
  - label: "Review with Overseer"
    agent: Overseer
    prompt: "Review my [artifact] for quality before proceeding to [next phase]."
    send: false
  - label: "Bypass → [Next Persona]"
    agent: NextPersona
    prompt: "Proceed directly with [next action]."
    send: false
```

**Rationale**: All personas route through Overseer quality gate, but offer bypass option for trusted workflows to prevent gate fatigue.

## Tool Namespaces

See [Tool Reference](tool-reference.md) for complete tool listing.

## Examples

TODO: Add complete agent example when needed

## References

- [Phase 1 Custom Agents TSD](../features/custom-agents/tsd.md)
