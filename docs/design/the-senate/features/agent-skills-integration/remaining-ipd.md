# Implementation Plan Document (IPD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## The Senate: AgentSkills Integration

**Version**: 1.0  
**Status**: ✅ Complete  
**Owner**: Architect  
**Date**: January 30, 2026  
**Completed**: February 2, 2026  
**References**: [PRD](prd.md), [TSD](tsd.md), [Archive](ipd-archive.md)

---

## Overview

All 6 phases of the AgentSkills integration have been successfully completed.

See [ipd-archive.md](ipd-archive.md) for complete implementation history.

---

## Original Plan - Phase 1: Foundation Setup

**Description**: Create the skills directory structure in both source (installable) and working (dogfooded) locations, and enable AgentSkills feature.

**Deliverables**:
- Feature branch `feature/agent-skills-integration`
- `src/.github/skills/` directory with 9 skill subdirectories (source templates)
- `.github/skills/` directory with 9 skill subdirectories (working copy)
- `.vscode/settings.json` updated with `chat.useAgentSkills: true`
- Empty `SKILL.md` placeholder files in both locations for structure validation

**Dependencies**: None (starting phase)

**Note**: The Senate is both a working system and an installable package. All changes must be made in:
- `src/.github/` - Source templates (distributed by `install.sh`)
- `.github/` - Working copy (this repo's dogfooded instance)

---

## Phase 2: Standards Skills Conversion

**Description**: Convert the 3 existing standards agents into portable skills in both source and working locations.

**Deliverables**:
- `src/.github/skills/bash-standards/SKILL.md` (source template)
- `src/.github/skills/testing-standards/SKILL.md` (source template)
- `src/.github/skills/documentation-standards/SKILL.md` (source template)
- `.github/skills/bash-standards/SKILL.md` (working copy)
- `.github/skills/testing-standards/SKILL.md` (working copy)
- `.github/skills/documentation-standards/SKILL.md` (working copy)

**Dependencies**: Phase 1 complete

---

## Phase 3: Review Skills Creation

**Description**: Create the 6 new review skills for Overseer gate checks in both source and working locations.

**Deliverables**:
- `src/.github/skills/scope-review/SKILL.md` (source template)
- `src/.github/skills/prd-review/SKILL.md` (source template)
- `src/.github/skills/tsd-review/SKILL.md` (source template)
- `src/.github/skills/ipd-review/SKILL.md` (source template)
- `src/.github/skills/implementation-review/SKILL.md` (source template)
- `src/.github/skills/archive-review/SKILL.md` (source template)
- `.github/skills/scope-review/SKILL.md` (working copy)
- `.github/skills/prd-review/SKILL.md` (working copy)
- `.github/skills/tsd-review/SKILL.md` (working copy)
- `.github/skills/ipd-review/SKILL.md` (working copy)
- `.github/skills/implementation-review/SKILL.md` (working copy)
- `.github/skills/archive-review/SKILL.md` (working copy)

**Dependencies**: Phase 2 complete (establishes skill format patterns)

---

## Phase 4: Overseer Agent Creation

**Description**: Create the new Overseer persona with Jeff Goldblum personality and gate-specific skill references in both source and working locations.

**Deliverables**:
- `src/.github/agents/overseer.agent.md` (source template)
- `.github/agents/overseer.agent.md` (working copy)
- Keyboard shortcut `Cmd+Shift+O` for Overseer in `.vscode/keybindings.json`
- Overseer personality guide in agent instructions

**Dependencies**: Phase 3 complete (review skills must exist)

---

## Phase 5: Persona Updates

**Description**: Update all 5 existing personas in both source and working locations to route through Overseer and reference cardinal skills.

**Deliverables**:
- Updated `src/.github/agents/socrates.agent.md` (source template)
- Updated `src/.github/agents/analyst.agent.md` (source template)
- Updated `src/.github/agents/architect.agent.md` (source template)
- Updated `src/.github/agents/coder.agent.md` (source template)
- Updated `src/.github/agents/archivist.agent.md` (source template)
- Updated `.github/agents/socrates.agent.md` (working copy)
- Updated `.github/agents/analyst.agent.md` (working copy)
- Updated `.github/agents/architect.agent.md` (working copy)
- Updated `.github/agents/coder.agent.md` (working copy)
- Updated `.github/agents/archivist.agent.md` (working copy)

**Changes per persona**:
- Handoff to Overseer instead of direct to next persona
- Bypass option for trivial changes
- Cardinal skill references (see PRD FR-019)

**Dependencies**: Phase 4 complete (Overseer must exist for handoffs)

---

## Phase 6: Documentation & Cleanup

**Description**: Update documentation, create skill authoring guide, and remove deprecated standards agents from both locations.

**Deliverables**:
- Updated `src/.github/copilot-instructions.md` (source template)
- Updated `.github/copilot-instructions.md` (working copy)
- Updated `docs/design/the-senate/architecture/overview.md` with new diagrams
- New `docs/design/the-senate/llm-interface/skill-authoring.md` guide
- Delete `src/.github/agents/bash-standards.agent.md` (source)
- Delete `src/.github/agents/testing-standards.agent.md` (source)
- Delete `src/.github/agents/documentation-standards.agent.md` (source)
- Delete `.github/agents/bash-standards.agent.md` (working)
- Delete `.github/agents/testing-standards.agent.md` (working)
- Delete `.github/agents/documentation-standards.agent.md` (working)
- Update `install.sh` if needed for skills directory deployment

**Dependencies**: Phase 5 complete (all personas functional before cleanup)

---

## Risk Mitigation

| Risk | Mitigation |
|------|------------|
| Skills don't load properly | Test each skill individually before proceeding |
| Overseer debates cause infinite loops | User arbitration breaks deadlocks |
| Bypass mechanism abused | User must explicitly approve each bypass |
| Old agents conflict with new skills | Delete old agents only in final phase |

---

## Rollback Plan

If critical issues arise at any phase:
1. Skills and agents can coexist (no destructive changes until Phase 6)
2. Revert persona handoff changes (restore direct handoffs)
3. Re-enable standards agents (undelete from git)
4. Disable `chat.useAgentSkills` setting

---
