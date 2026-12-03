# Implementation Plan Document (IPD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## Documentation Normalization

**Version**: 1.0  
**Status**: Ready for Implementation  
**Owner**: Architect  
**Date**: December 18, 2025  
**References**: [PRD](prd.md) | [TSD](tsd.md)

---

## Overview

This IPD defines the execution plan for normalizing The Senate's documentation structure to follow the Living Architecture Pattern v1.1. The work consists of file migrations, cross-reference updates, and minimal LLM documentation creation.

**Approach**: Single atomic phase to avoid partial migration states.

**Executor**: @coder

**Estimated Effort**: 2-3 hours

---

## Phase 1: Complete Documentation Normalization

### Objective

Migrate all feature documentation from flat `{prds,tsds,ipds}/` folders to `features/<name>/` structure, populate architecture docs, and create minimal LLM reference documentation.

### Prerequisites

- PRD and TSD approved
- Working directory: a local Senate checkout
- Git working tree clean (commit any pending changes first)

### Step 1: Create Directory Structure

```bash
# Create feature directories
mkdir -p docs/design/the-senate/features/custom-agents
mkdir -p docs/design/the-senate/features/living-architecture-pattern
mkdir -p docs/design/the-senate/features/installer
mkdir -p docs/design/the-senate/features/tool-capability-analysis
# documentation-normalization already exists

# Verify LLM doc directories exist
mkdir -p docs/design/the-senate/llm-interface
mkdir -p docs/design/the-senate/llm-guidelines
# architecture already exists
```

### Step 2: Migrate Custom Agents Feature

```bash
cd docs/design/the-senate

# Move files
git mv prds/phase-1-custom-agents.md features/custom-agents/prd.md
git mv tsds/phase-1-custom-agents.md features/custom-agents/tsd.md
git mv ipds/phase-1-custom-agents-ipd.md features/custom-agents/ipd.md
```

**Cross-reference updates** (in migrated files):
- Update any `[PRD](../prds/phase-1-custom-agents.md)` → `[PRD](prd.md)`
- Update any `[TSD](../tsds/phase-1-custom-agents.md)` → `[TSD](tsd.md)`
- Update any `[IPD](phase-1-custom-agents-ipd.md)` → `[IPD](ipd.md)`

### Step 3: Migrate Living Architecture Pattern Feature

```bash
cd docs/design/the-senate

# Move main docs
git mv prds/living-architecture-pattern.md features/living-architecture-pattern/prd.md
git mv tsds/living-architecture-pattern.md features/living-architecture-pattern/tsd.md
git mv ipds/living-architecture-pattern-ipd.md features/living-architecture-pattern/ipd.md

# Move phase archives
git mv ipds/living-architecture-pattern-phase1-archive.md features/living-architecture-pattern/phase1-archive.md
git mv ipds/living-architecture-pattern-phase2-archive.md features/living-architecture-pattern/phase2-archive.md
git mv ipds/living-architecture-pattern-phase3-archive.md features/living-architecture-pattern/phase3-archive.md
git mv ipds/living-architecture-pattern-phase4-archive.md features/living-architecture-pattern/phase4-archive.md
git mv ipds/living-architecture-pattern-phase5-archive.md features/living-architecture-pattern/phase5-archive.md
```

**Cross-reference updates** (in all moved files):
- `[PRD v1.1](../prds/living-architecture-pattern.md)` → `[PRD v1.1](prd.md)`
- `[TSD v1.0](../tsds/living-architecture-pattern.md)` → `[TSD v1.0](tsd.md)`
- `[Full IPD](living-architecture-pattern-ipd.md)` → `[Full IPD](ipd.md)`
- `[Phase 1 Archive](living-architecture-pattern-phase1-archive.md)` → `[Phase 1 Archive](phase1-archive.md)`
- `[Phase 2 Archive](living-architecture-pattern-phase2-archive.md)` → `[Phase 2 Archive](phase2-archive.md)`
- `[Phase 3 Archive](living-architecture-pattern-phase3-archive.md)` → `[Phase 3 Archive](phase3-archive.md)`
- `[Phase 4 Archive](living-architecture-pattern-phase4-archive.md)` → `[Phase 4 Archive](phase4-archive.md)`
- `[Phase 5 Archive](living-architecture-pattern-phase5-archive.md)` → `[Phase 5 Archive](phase5-archive.md)`

### Step 4: Migrate Installer Feature

```bash
cd docs/design/the-senate

# Move files
git mv prds/install-sh-modernization.md features/installer/prd.md
git mv tsds/install-sh-modernization.md features/installer/tsd.md
git mv ipds/install-sh-modernization-ipd.md features/installer/ipd.md
```

**Cross-reference updates** (in migrated files):
- Update any `[PRD](../prds/install-sh-modernization.md)` → `[PRD](prd.md)`
- Update any `[TSD](../tsds/install-sh-modernization.md)` → `[TSD](tsd.md)`
- Update any `[IPD](install-sh-modernization-ipd.md)` → `[IPD](ipd.md)`

### Step 5: Migrate Tool Capability Analysis Feature

```bash
cd docs/design/the-senate

# Move file (only PRD exists)
git mv prds/persona-tool-capability-analysis.md features/tool-capability-analysis/prd.md
```

**Cross-reference updates**: Check for any references to this PRD and update paths.

### Step 6: Delete Legacy PRD Mistake

```bash
cd docs/design/the-senate

# Delete the incorrectly placed PRD (correct one is in features/documentation-normalization/)
rm prds/documentation-normalization.md
git add prds/documentation-normalization.md
```

### Step 7: Update README References

Update all references in `README.md` to feature documentation:

**Search for these patterns and update**:
- `docs/design/the-senate/prds/living-architecture-pattern.md` → `docs/design/the-senate/features/living-architecture-pattern/prd.md`
- `docs/design/the-senate/tsds/living-architecture-pattern.md` → `docs/design/the-senate/features/living-architecture-pattern/tsd.md`
- `docs/design/the-senate/ipds/living-architecture-pattern-ipd.md` → `docs/design/the-senate/features/living-architecture-pattern/ipd.md`

Apply similar updates for any other feature references in README.

### Step 8: Populate Architecture Overview

Edit `docs/design/the-senate/architecture/overview.md`:

Replace template placeholders with content per TSD Section 2.3.1:

- **Purpose**: Custom GitHub Copilot agents for structured development workflows
- **Roadmap Vision**: Living Architecture Pattern adoption, MCP integration, standards automation  
- **System Architecture**: Add Mermaid diagram showing Socrates → Analyst → Architect → Coder → Archivist flow
- **Current State**: 8 custom agents, on-demand loading, persona workflows
- **Key Concepts**: Personas, handoffs, on-demand loading, standards verification
- **Relationships**: VS Code integration, MCP servers
- Update `Last Updated: 2025-12-18`

### Step 9: Create Agent Schema Reference

Create `docs/design/the-senate/llm-interface/agent-schema.md` per TSD Section 2.3.2:

- Include template version header: `<!-- Template Version: 1.0 -->`
- Document required fields (name, description, tools, model)
- Document optional fields (infer, handoffs)
- Minimal content with "TODO" markers for detailed examples
- Update `Last Updated: 2025-12-18`

### Step 10: Create Tool Reference

Create `docs/design/the-senate/llm-interface/tool-reference.md` per TSD Section 2.3.3:

- Include template version header: `<!-- Template Version: 1.0 -->`
- List tool namespaces (read/*, edit/*, search/*, MCP wildcards)
- Minimal content with "TODO" markers for detailed documentation
- Update `Last Updated: 2025-12-18`

### Step 11: Create Architectural Decisions

Create `docs/design/the-senate/llm-guidelines/architectural-decisions.md` per TSD Section 2.3.4:

- Include template version header: `<!-- Template Version: 1.0 -->`
- Document key decisions with "TODO" placeholders for detailed rationale
- Decisions: Dual location, markdown instructions, infer:true, context-map pattern
- Update `Last Updated: 2025-12-18`

### Step 12: Create Guardrails

Create `docs/design/the-senate/llm-guidelines/guardrails.md` per TSD Section 2.3.5:

- Include template version header: `<!-- Template Version: 1.0 -->`
- Non-negotiables for Senate development
- Requirements: Research First, handoffs, dual location sync, context-map updates, interactive fixes
- Update `Last Updated: 2025-12-18`

### Step 13: Create Integration Patterns Stub

Create `docs/design/the-senate/llm-guidelines/integration-patterns.md` per TSD Section 2.3.6:

- Include template version header: `<!-- Template Version: 1.0 -->`
- Placeholder sections for future patterns
- All sections marked "TODO: Document when needed"
- Update `Last Updated: 2025-12-18`

### Step 14: Verify No Broken Links

Run verification searches (should return 0 results):

```bash
cd docs/design/the-senate

# Search for old path patterns
grep -r '../prds/' features/
grep -r '../tsds/' features/
grep -r '../ipds/' features/
grep -r 'living-architecture-pattern-ipd\.md' features/
grep -r 'living-architecture-pattern-phase' features/
grep -r 'phase-1-custom-agents' features/
grep -r 'install-sh-modernization' features/
grep -r 'persona-tool-capability-analysis' features/
```

If any results found, update those references.

**Manual verification**: Click through cross-references in migrated files to ensure they resolve.

### Step 15: Verify Context Map

Verify `.github/context-map.md` is still accurate. It should already reference the correct structure:

```markdown
- **The Senate**: `docs/design/the-senate/`
  - Architecture: `architecture/`
  - LLM Interface: `llm-interface/`
  - LLM Guidelines: `llm-guidelines/`
  - Feature Archives: `features/`
```

No changes needed unless something is incorrect.

### Step 16: Delete Legacy Directories

**Only after all files migrated and verified**:

```bash
cd docs/design/the-senate

# Verify directories are empty
ls prds/
ls tsds/
ls ipds/

# If empty, delete
rmdir prds/
rmdir tsds/
rmdir ipds/

# Stage deletions
git add prds/ tsds/ ipds/
```

### Step 17: Final Verification

```bash
# Verify directory structure
ls -la docs/design/the-senate/features/*/
ls -la docs/design/the-senate/architecture/
ls -la docs/design/the-senate/llm-interface/
ls -la docs/design/the-senate/llm-guidelines/

# Count migrated files in features
find docs/design/the-senate/features/ -name "*.md" | wc -l
# Expected: 19 (14 migrated + 3 this feature docs + 2 when TSD/IPD created)

# Verify template headers
grep -r "Template Version" docs/design/the-senate/llm-*/*.md
grep -r "Template Version" docs/design/the-senate/architecture/*.md
# Should show headers in all new docs

# Verify legacy directories gone
ls docs/design/the-senate/prds/ 2>&1
ls docs/design/the-senate/tsds/ 2>&1
ls docs/design/the-senate/ipds/ 2>&1
# All should return "No such file or directory"
```

### Deliverables

- ✅ 19 files in `features/` directory structure
- ✅ 6 new documentation files created (1 architecture + 2 interface + 3 guidelines)
- ✅ All cross-references updated and verified
- ✅ Legacy directories deleted
- ✅ Zero broken markdown links
- ✅ Template version headers present in all new docs

---

## Success Criteria

| Criterion | Verification Method |
|-----------|-------------------|
| Feature directories created | `ls docs/design/the-senate/features/` shows 5 directories |
| Files migrated correctly | File count = 19 in features/ |
| Cross-references updated | `grep -r '../prds/' features/` returns 0 results |
| Architecture docs populated | overview.md has Senate details, not placeholders |
| LLM docs created | 5 files exist in llm-interface/ and llm-guidelines/ |
| Template headers present | All new docs have `<!-- Template Version: 1.0 -->` |
| Legacy directories removed | `ls prds/` returns "No such file or directory" |
| README updated | References point to `features/<name>/` paths |

---

## Rollback Plan

If issues discovered during or after implementation:

```bash
# Before committing:
git reset --hard HEAD

# After committing:
git revert <commit-hash>
```

All operations use `git mv` so file history is preserved for easy rollback.

---

## Notes

- This is a single atomic phase to avoid partial migration
- All file operations use `git mv` to preserve history
- Minimal content approach - "TODO" placeholders acceptable
- Manual link verification recommended after automated checks
- Legacy `prds/documentation-normalization.md` will be deleted (correct version in `features/`)

---

**Ready for @coder to execute. Estimated time: 2-3 hours.**
