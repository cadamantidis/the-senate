# Product Requirements Document (PRD)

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
**Owner**: System Analyst  
**Date**: December 18, 2025

---

## 1. Overview

Normalize The Senate's documentation structure to follow its own Living Architecture Pattern v1.1. This is primarily housekeeping (making The Senate's docs match the pattern it evangelizes) while adding minimal valuable reference documentation.

**Key Benefits**:

- The Senate practices what it preaches (Living Architecture Pattern adoption)
- Standardized feature archive structure (`features/<name>/{prd,tsd,ipd}.md`)
- Minimal LLM reference docs for agent development
- Consistent documentation patterns across all projects using The Senate

---

## 2. Requirements

### 2.1 Feature Archive Restructuring

**FR-001**: Restructure feature documentation from flat folders to feature directories

**Current Structure**:

```
docs/design/the-senate/
├── prds/
│   ├── phase-1-custom-agents.md
│   ├── living-architecture-pattern.md
│   ├── install-sh-modernization.md
│   ├── persona-tool-capability-analysis.md
│   └── documentation-normalization.md  ← this PRD (wrong location!)
├── tsds/
│   ├── phase-1-custom-agents.md
│   ├── living-architecture-pattern.md
│   └── install-sh-modernization.md
└── ipds/
    ├── phase-1-custom-agents-ipd.md
    ├── living-architecture-pattern-ipd.md
    ├── living-architecture-pattern-phase1-archive.md
    ├── living-architecture-pattern-phase2-archive.md
    ├── living-architecture-pattern-phase3-archive.md
    ├── living-architecture-pattern-phase4-archive.md
    ├── living-architecture-pattern-phase5-archive.md
    └── install-sh-modernization-ipd.md
```

**Target Structure**:

```
docs/design/the-senate/
└── features/
    ├── custom-agents/
    │   ├── prd.md
    │   ├── tsd.md
    │   └── ipd.md
    ├── living-architecture-pattern/
    │   ├── prd.md
    │   ├── tsd.md
    │   ├── ipd.md
    │   ├── phase1-archive.md
    │   ├── phase2-archive.md
    │   ├── phase3-archive.md
    │   ├── phase4-archive.md
    │   └── phase5-archive.md
    ├── installer/
    │   ├── prd.md
    │   ├── tsd.md
    │   └── ipd.md
    ├── tool-capability-analysis/
    │   └── prd.md
    └── documentation-normalization/
        └── prd.md  ← this PRD (correct location!)
```

**FR-002**: Rename features to drop redundant prefixes

| Old Name | New Name |
|----------|----------|
| `phase-1-custom-agents` | `custom-agents` |
| `living-architecture-pattern` | `living-architecture-pattern` (no change) |
| `install-sh-modernization` | `installer` |
| `persona-tool-capability-analysis` | `tool-capability-analysis` |
| `documentation-normalization` | `documentation-normalization` (no change) |

**FR-003**: Rename files to Living Architecture Pattern standard names

| Old Suffix | New Name |
|------------|----------|
| `.md` (PRDs) | `prd.md` |
| `.md` (TSDs) | `tsd.md` |
| `-ipd.md` | `ipd.md` |
| `-phase{N}-archive.md` | `phase{N}-archive.md` |

**FR-004**: Delete empty legacy directories after migration

- Delete `docs/design/the-senate/prds/` (after files moved)
- Delete `docs/design/the-senate/tsds/` (after files moved)
- Delete `docs/design/the-senate/ipds/` (after files moved)

### 2.2 Cross-Reference Updates

**FR-005**: Update all cross-references in migrated files

Files that reference other documentation must be updated:

- References like `[PRD](../prds/phase-1-custom-agents.md)` → `[PRD](prd.md)`
- References like `[IPD](living-architecture-pattern-ipd.md)` → `[IPD](ipd.md)`
- References like `[Phase 1 Archive](living-architecture-pattern-phase1-archive.md)` → `[Phase 1 Archive](phase1-archive.md)`
- References from README.md to feature docs must update to new paths

**FR-006**: Verify no broken links after migration

Run verification to ensure all markdown links resolve correctly.

### 2.3 Architecture Documentation

**FR-007**: Populate `architecture/overview.md` with The Senate's details

Replace template placeholders with:

- **Purpose**: Custom GitHub Copilot agents for structured development workflows
- **Roadmap Vision**: Living Architecture Pattern adoption, MCP server integration, standards automation
- **System Architecture**: Agent workflow diagram (Socrates → Analyst → Architect → Coder → Archivist)
- **Current State**: 8 custom agents, on-demand loading, persona-based workflows
- **Key Concepts**: Personas, handoffs, on-demand loading, standards verification
- **Relationships**: VS Code integration, MCP servers (context7, azure-mcp, microsoftdocs)

**FR-008**: Use minimal viable content (high tolerance for placeholders)

- Sections can have "TODO: Document when needed" markers
- Focus on structure over comprehensive content
- Expand details only when beneficial

### 2.4 LLM Interface Documentation

**FR-009**: Create `llm-interface/agent-schema.md`

Document agent YAML frontmatter schema:

- Required fields (name, description, tools, model)
- Optional fields (infer, handoffs)
- Field value constraints and examples
- Minimal content, expand when needed

**FR-010**: Create `llm-interface/tool-reference.md`

Document available tool namespaces:

- `read/*` tools (readFile, problems, etc.)
- `edit/*` tools (createFile, editFiles, etc.)
- `search/*` tools
- MCP server wildcards (context7/*, azure-mcp/*, microsoftdocs/mcp/*)
- Minimal content, expand when needed

### 2.5 LLM Guidelines Documentation

**FR-011**: Create `llm-guidelines/architectural-decisions.md`

Document key design decisions with placeholders:

- Why dual location (.github/ + src/.github/)?
- Why agent instructions in markdown body vs YAML?
- Why infer:true vs false?
- Why context-map.md pattern?
- Minimal rationale, expand when needed

**FR-012**: Create `llm-guidelines/guardrails.md`

Document non-negotiables for Senate development:

- Agent files must include Research First principle
- Agent files must have handoff configuration
- Must maintain dual location sync (.github/ + src/.github/)
- Must update context-map.md when adding systems
- Standards agents must offer interactive fixes (not auto-fix by default)
- Minimal rules, expand when needed

**FR-013**: Create `llm-guidelines/integration-patterns.md` (minimal placeholder)

Stub file for future integration patterns:

- How to add a new agent (placeholder)
- How to modify agent workflows (placeholder)
- How to test agent behavior (placeholder)
- Marked as "TODO: Document when needed"

### 2.6 Context Map Verification

**FR-014**: Verify `.github/context-map.md` references are accurate

Current context map already references Living Architecture structure:

```markdown
- **The Senate**: `docs/design/the-senate/`
  - Architecture: `architecture/`
  - LLM Interface: `llm-interface/`
  - LLM Guidelines: `llm-guidelines/`
  - Feature Archives: `features/`
```

Ensure this matches actual implementation after migration.

### 2.7 Constraints

**NFR-001**: No content loss during migration

- All existing PRD/TSD/IPD content must be preserved
- No information should be deleted or lost
- Use git mv to maintain file history

**NFR-002**: High tolerance for placeholders

- "TODO: Document when needed" is acceptable
- Structure over content completion
- Anti-BDUF approach (minimal viable docs)

**NFR-003**: Avoid agent file confusion

- Don't use agent instruction files as source material when documenting agent schema
- Reference TSD and PRD documentation instead
- Maintain separation of concerns

**NFR-004**: This PRD follows the new pattern

- This PRD is created directly in `features/documentation-normalization/prd.md`
- Demonstrates the pattern it's defining
- Eating our own dog food

---

## 3. Acceptance Criteria

**AC-001**: Feature directories exist with standardized names

- ✅ `features/custom-agents/` contains prd.md, tsd.md, ipd.md
- ✅ `features/living-architecture-pattern/` contains prd.md, tsd.md, ipd.md + 5 phase archives
- ✅ `features/installer/` contains prd.md, tsd.md, ipd.md
- ✅ `features/tool-capability-analysis/` contains prd.md
- ✅ `features/documentation-normalization/` contains prd.md (this document)

**AC-002**: Legacy directories removed

- ✅ `prds/`, `tsds/`, `ipds/` folders no longer exist
- ✅ All files migrated to new structure

**AC-003**: Cross-references updated and verified

- ✅ No broken markdown links in migrated files
- ✅ README.md references point to new locations
- ✅ Phase archives reference each other correctly

**AC-004**: Architecture docs populated

- ✅ `architecture/overview.md` has The Senate's actual details (not template placeholders)
- ✅ Minimal viable content with placeholders for future expansion

**AC-005**: LLM interface docs exist

- ✅ `llm-interface/agent-schema.md` documents YAML frontmatter
- ✅ `llm-interface/tool-reference.md` documents available tools
- ✅ Minimal content with expansion markers

**AC-006**: LLM guidelines docs exist

- ✅ `llm-guidelines/architectural-decisions.md` has key decisions with placeholders
- ✅ `llm-guidelines/guardrails.md` has non-negotiables
- ✅ `llm-guidelines/integration-patterns.md` is minimal placeholder

**AC-007**: Context map verified

- ✅ `.github/context-map.md` accurately reflects structure
- ✅ Agents can discover documentation via Context Discovery workflow

**AC-008**: Template version headers present

- ✅ All new LLM docs have `<!-- Template Version: 1.0 -->` headers
- ✅ Architecture docs have template version headers

---

## 4. Dependencies & Assumptions

### Dependencies

- Living Architecture Pattern templates exist in `templates/living-architecture/`
- Context map already configured at `.github/context-map.md`
- Agent instructions already updated with Context Discovery (Phase 1 complete)

### Assumptions

- Git history preservation is important (use `git mv` not copy+delete)
- Minimal content is acceptable (high tolerance for "TODO" markers)
- Documentation will be expanded organically as needed
- This is primarily housekeeping, not a comprehensive documentation project

---

## 5. Out of Scope

The following are explicitly **NOT** included in this normalization:

- Comprehensive content for all LLM docs (minimal/placeholder acceptable)
- Agent instruction file modifications (already updated in Living Architecture Pattern Phase 1)
- New features or functionality changes
- Template updates or versioning changes
- Automated verification scripts (manual verification acceptable)
- Migration of other systems' documentation (only The Senate)

---

## 6. Success Metrics

| Metric | Target |
|--------|--------|
| Feature directories created | 5 (including documentation-normalization) |
| Files migrated | 14 (4 PRDs + 3 TSDs + 3 IPDs + 1 PRD-only + 5 phase archives) |
| New LLM docs created | 5 (2 interface + 3 guidelines) |
| Architecture docs populated | 1 |
| Broken links after migration | 0 |
| Legacy directories remaining | 0 |

---

## 7. Questions & Notes

### Open Questions

None - all clarifications received from Socrates interview.

### Notes

- This PRD practices what it preaches - created directly in new structure
- Phase archives use simple names (phase1-archive.md, not ipd-phase1-archive.md)
- Investigation stub (tool-capability-analysis) gets its own feature directory despite only having PRD
- Legacy PRD at `prds/documentation-normalization.md` should be deleted after this is approved

---

**Are you pleased with these requirements, or would you like any changes?**
