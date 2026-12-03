# Technical Specification Document (TSD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## Documentation Normalization

**Version**: 1.0  
**Status**: Draft - Awaiting Approval  
**Owner**: Architect  
**Date**: December 18, 2025  
**References**: [PRD](prd.md)

---

## 1. Technical Approach

This normalization is primarily **file operations** (moves/renames) plus **minimal content creation** for new LLM docs. The key technical challenge is ensuring no broken references after restructuring.

### 1.1 Migration Strategy

**Use `git mv` for all operations** to preserve file history and enable easy rollback if issues arise.

**Atomic Migration Pattern**:

1. Create new directory structure
2. Move files with `git mv` (preserves history)
3. Update cross-references in moved files
4. Create new minimal docs
5. Verify no broken links
6. Delete legacy empty directories

### 1.2 Risk Mitigation

- **Broken links**: Systematic grep-based verification before directory deletion
- **Content loss**: Git mv preserves history, easy rollback
- **Reference updates**: Pattern-based search and replace

---

## 2. Component Design

### 2.1 File Migration Map

**Phase 1: Custom Agents Feature**

| Source | Destination | Command |
|--------|-------------|---------|
| `prds/phase-1-custom-agents.md` | `features/custom-agents/prd.md` | `git mv` |
| `tsds/phase-1-custom-agents.md` | `features/custom-agents/tsd.md` | `git mv` |
| `ipds/phase-1-custom-agents-ipd.md` | `features/custom-agents/ipd.md` | `git mv` |

**Phase 2: Living Architecture Pattern Feature**

| Source | Destination | Command |
|--------|-------------|---------|
| `prds/living-architecture-pattern.md` | `features/living-architecture-pattern/prd.md` | `git mv` |
| `tsds/living-architecture-pattern.md` | `features/living-architecture-pattern/tsd.md` | `git mv` |
| `ipds/living-architecture-pattern-ipd.md` | `features/living-architecture-pattern/ipd.md` | `git mv` |
| `ipds/living-architecture-pattern-phase1-archive.md` | `features/living-architecture-pattern/phase1-archive.md` | `git mv` |
| `ipds/living-architecture-pattern-phase2-archive.md` | `features/living-architecture-pattern/phase2-archive.md` | `git mv` |
| `ipds/living-architecture-pattern-phase3-archive.md` | `features/living-architecture-pattern/phase3-archive.md` | `git mv` |
| `ipds/living-architecture-pattern-phase4-archive.md` | `features/living-architecture-pattern/phase4-archive.md` | `git mv` |
| `ipds/living-architecture-pattern-phase5-archive.md` | `features/living-architecture-pattern/phase5-archive.md` | `git mv` |

**Phase 3: Installer Feature**

| Source | Destination | Command |
|--------|-------------|---------|
| `prds/install-sh-modernization.md` | `features/installer/prd.md` | `git mv` |
| `tsds/install-sh-modernization.md` | `features/installer/tsd.md` | `git mv` |
| `ipds/install-sh-modernization-ipd.md` | `features/installer/ipd.md` | `git mv` |

**Phase 4: Tool Capability Analysis Feature**

| Source | Destination | Command |
|--------|-------------|---------|
| `prds/persona-tool-capability-analysis.md` | `features/tool-capability-analysis/prd.md` | `git mv` |

**Phase 5: Documentation Normalization Feature**

| Source | Destination | Status |
|--------|-------------|--------|
| `features/documentation-normalization/prd.md` | (already in place) | ✅ Complete |
| `prds/documentation-normalization.md` | (delete - legacy mistake) | Delete after approval |

### 2.2 Cross-Reference Update Patterns

**Pattern 1: Relative PRD/TSD/IPD References**

Within same feature directory, references simplify:

```markdown
# Before (in ipds/living-architecture-pattern-ipd.md)
- [PRD v1.1](../prds/living-architecture-pattern.md)
- [TSD v1.0](../tsds/living-architecture-pattern.md)

# After (in features/living-architecture-pattern/ipd.md)
- [PRD v1.1](prd.md)
- [TSD v1.0](tsd.md)
```

**Pattern 2: Phase Archive References**

Within same feature directory:

```markdown
# Before (in ipds/living-architecture-pattern-phase2-archive.md)
- [Phase 1 Archive](living-architecture-pattern-phase1-archive.md)
- [Full IPD](living-architecture-pattern-ipd.md)

# After (in features/living-architecture-pattern/phase2-archive.md)
- [Phase 1 Archive](phase1-archive.md)
- [Full IPD](ipd.md)
```

**Pattern 3: README References**

From README.md to features:

```markdown
# Before
- [PRD: Living Architecture Pattern](docs/design/the-senate/prds/living-architecture-pattern.md)
- [TSD: Living Architecture Pattern](docs/design/the-senate/tsds/living-architecture-pattern.md)
- [IPD: Living Architecture Pattern](docs/design/the-senate/ipds/living-architecture-pattern-ipd.md)

# After
- [PRD: Living Architecture Pattern](docs/design/the-senate/features/living-architecture-pattern/prd.md)
- [TSD: Living Architecture Pattern](docs/design/the-senate/features/living-architecture-pattern/tsd.md)
- [IPD: Living Architecture Pattern](docs/design/the-senate/features/living-architecture-pattern/ipd.md)
```

**Pattern 4: Cross-Feature References**

Between different features:

```markdown
# Before (if exists)
[Custom Agents PRD](../prds/phase-1-custom-agents.md)

# After
[Custom Agents PRD](../custom-agents/prd.md)
```

### 2.3 New LLM Documentation Structure

**Template Source**: `templates/living-architecture/`

**Minimal Content Strategy**:

- Copy template structure
- Replace obvious placeholders (system name, dates)
- Leave "TODO" markers for detailed content
- Focus on structure, not comprehensive documentation

#### 2.3.1 Architecture Overview

**File**: `docs/design/the-senate/architecture/overview.md`  
**Status**: Template already copied (per user)  
**Action**: Populate with Senate details

**Content Requirements**:

```markdown
## Purpose
Custom GitHub Copilot agents providing structured development workflows through persona-based interactions

## Roadmap Vision
- Living Architecture Pattern adoption across all systems
- Enhanced MCP server integrations
- Standards verification automation
- Agent workflow optimization

## System Architecture
[Mermaid diagram: Socrates → Analyst → Architect → Coder → Standards Agents → Archivist]

## Current State
- 8 custom agents (5 personas + 3 standards)
- On-demand agent loading
- Workflow handoffs with context preservation
- MCP server integration (context7, azure-mcp, microsoftdocs)

## Key Concepts
- Personas: Specialized agents for workflow phases
- Handoffs: Seamless transitions between agents
- On-demand loading: Agents activate only when invoked
- Standards verification: Interactive compliance checking

## Relationships
- Integrates with: VS Code Custom Agents API
- Consumes: MCP servers for research
- Produces: PRDs, TSDs, IPDs, code implementations
```

#### 2.3.2 Agent Schema Reference

**File**: `docs/design/the-senate/llm-interface/agent-schema.md`

**Content Structure**:

```markdown
# Agent YAML Frontmatter Schema

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2025-12-18 -->

## Required Fields

### `name`
- Type: String
- Purpose: Agent display name in VS Code
- Example: `"Socrates"`

### `description`
- Type: String  
- Purpose: Shown in chat input placeholder
- Example: `"Interview users to define precise task scope"`

### `tools`
- Type: Array<String>
- Purpose: Available tool namespaces
- Examples: `['read/readFile', 'edit/editFiles', 'search', 'context7/*']`

### `model`
- Type: String
- Purpose: AI model preference
- Standard: `"Claude Sonnet 4.5"`

## Optional Fields

### `infer`
- Type: Boolean
- Purpose: Enable automatic delegation
- Default: `false`
- Senate Standard: `true` (allow agents to invoke each other)

### `handoffs`
- Type: Array<Object>
- Purpose: Next-step workflow suggestions
- Structure: `{ label, agent, prompt, send }`

## Tool Namespaces

See [Tool Reference](tool-reference.md) for complete tool listing.

## Examples

TODO: Add complete agent example when needed

## References

- [Phase 1 Custom Agents TSD](../features/custom-agents/tsd.md)
```

#### 2.3.3 Tool Reference

**File**: `docs/design/the-senate/llm-interface/tool-reference.md`

**Content Structure**:

```markdown
# Tool Reference

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2025-12-18 -->

## Read Tools (`read/*`)

- `read/readFile` - Read file contents
- `read/problems` - Get compile/lint errors

## Edit Tools (`edit/*`)

- `edit/createFile` - Create new file
- `edit/editFiles` - Modify existing files

## Search Tools (`search/*`)

- `search` - Semantic and text search

## MCP Server Wildcards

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

TODO: Document which tools each agent type typically needs

## References

- [Phase 1 Custom Agents TSD](../features/custom-agents/tsd.md) - Tool assignment by role
```

#### 2.3.4 Architectural Decisions

**File**: `docs/design/the-senate/llm-guidelines/architectural-decisions.md`

**Content Structure**:

```markdown
# Architectural Decisions

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2025-12-18 -->

## Dual Location (.github/ + src/.github/)

**Decision**: Agent files exist in both `.github/agents/` and `src/.github/agents/`

**Rationale**: TODO: Document when researched

**Impact**: Must maintain sync between both locations

## Agent Instructions in Markdown Body

**Decision**: Instructions in markdown, not YAML frontmatter

**Rationale**: TODO: Document when researched

**Impact**: Richer formatting, better readability

## Infer: True Default

**Decision**: All Senate agents have `infer: true`

**Rationale**: TODO: Document when researched

**Impact**: Agents can automatically delegate to each other

## Context Map Pattern

**Decision**: `.github/context-map.md` as stable registry

**Rationale**: See [Living Architecture Pattern](../features/living-architecture-pattern/prd.md)

**Impact**: Agents discover documentation locations dynamically
```

#### 2.3.5 Guardrails

**File**: `docs/design/the-senate/llm-guidelines/guardrails.md`

**Content Structure**:

```markdown
# Development Guardrails

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2025-12-18 -->

## Non-Negotiable Requirements

### Agent File Requirements

✅ **MUST** include Research First principle  
✅ **MUST** have handoff configuration (except terminal agents)  
✅ **MUST** maintain dual location sync (.github/ + src/.github/)  

### Documentation Requirements

✅ **MUST** update context-map.md when adding systems  
✅ **MUST** follow Living Architecture Pattern for feature documentation  

### Standards Agent Requirements

✅ **MUST** offer interactive fixes (not auto-fix by default)  
✅ **MUST** report violations before applying changes  
✅ **MUST** ask user permission before modifying files  

## Consequences of Violations

- Broken agent discovery workflows
- Inconsistent documentation structure
- Loss of user control over automated changes

## Verification

Run `@documentation-standards verify docs/design/the-senate/` to check compliance
```

#### 2.3.6 Integration Patterns

**File**: `docs/design/the-senate/llm-guidelines/integration-patterns.md`

**Content Structure**:

```markdown
# Integration Patterns

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2025-12-18 -->

## Adding a New Agent

TODO: Document when pattern established

## Modifying Agent Workflows

TODO: Document when pattern established

## Testing Agent Behavior

TODO: Document when pattern established

## MCP Server Integration

TODO: Document when pattern established
```

### 2.4 Verification Strategy

**Link Verification**:

```bash
# Find all markdown links in migrated files
grep -r '\[.*\](.*\.md)' docs/design/the-senate/features/

# Verify each link resolves to existing file
# Manual spot-check recommended
```

**Cross-Reference Verification**:

```bash
# Search for old path patterns (should return 0 results after migration)
grep -r '../prds/' docs/design/the-senate/features/
grep -r '../tsds/' docs/design/the-senate/features/
grep -r '../ipds/' docs/design/the-senate/features/
grep -r 'living-architecture-pattern-ipd\.md' docs/design/the-senate/features/
grep -r 'phase-1-custom-agents' docs/design/the-senate/features/
grep -r 'install-sh-modernization' docs/design/the-senate/features/
```

---

## 3. Implementation Phases

This work should be done in a single implementation phase to avoid partial migration states.

**Single Phase: Complete Normalization**

1. Create directory structure
2. Move all files with git mv
3. Update cross-references
4. Populate architecture overview
5. Create minimal LLM docs
6. Verify no broken links
7. Delete legacy directories
8. Delete legacy PRD mistake

**Estimated Effort**: 2-3 hours

---

## 4. Testing & Validation

### 4.1 Automated Verification

```bash
# Verify directory structure
ls -la docs/design/the-senate/features/*/
ls -la docs/design/the-senate/architecture/
ls -la docs/design/the-senate/llm-interface/
ls -la docs/design/the-senate/llm-guidelines/

# Verify file count
find docs/design/the-senate/features/ -name "*.md" | wc -l
# Expected: 19 (14 migrated + 1 this PRD + TSD + IPD when created)

# Verify no legacy directories
ls docs/design/the-senate/prds/ 2>&1
ls docs/design/the-senate/tsds/ 2>&1
ls docs/design/the-senate/ipds/ 2>&1
# All should return "No such file or directory"

# Verify template headers
grep -r "Template Version" docs/design/the-senate/llm-*/*.md
grep -r "Template Version" docs/design/the-senate/architecture/*.md
```

### 4.2 Manual Verification

- Click through all cross-references in migrated files
- Verify README links to features work
- Confirm phase archives reference each other correctly
- Spot-check that moved files have correct content

---

## 5. Rollback Plan

If issues arise:

```bash
# All operations use git mv, so rollback is:
git reset --hard HEAD

# Or if committed:
git revert <commit-hash>
```

Git history preservation means easy rollback at any point.

---

## 6. Success Criteria

- All files in correct locations per PRD
- Zero broken markdown links
- Legacy directories deleted
- New LLM docs exist with minimal content
- Architecture overview populated
- Template version headers present
- Context map remains accurate

---

**Ready for IPD design or should I clarify any technical details?**
