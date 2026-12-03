# Implementation Plan Document (IPD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## The Senate Phase 1: Custom Agents Migration

**Version**: 1.1  
**Status**: Pending (install.sh prerequisite completed)  
**Owner**: Architect  
**Date**: December 11, 2025  
**References**:

- [PRD](prd.md)
- [TSD](tsd.md)

---

## Prerequisite Work Completed

**Before starting Phase 1**, an emergent need was identified and addressed:

### Install.sh Modernization (Completed December 11, 2025)

**Rationale**: The existing `install.sh` referenced obsolete `instructions/` and `prompts/` directories. Since Phase 1 introduces the new `.github/agents/` and `.vscode/` structure, the installer needed modernization first to support the agent-based architecture.

**Deliverables**:

- ✅ Modernized `install.sh` with intelligent JSON merging
- ✅ Support for `.github/agents/` installation
- ✅ Support for `.vscode/` config merging with conflict detection
- ✅ Transactional all-or-nothing semantics with rollback

**Documentation**:

- [PRD](../installer/prd.md)
- [TSD](../installer/tsd.md)
- [IPD](../installer/ipd.md)

**Impact on Phase 1**: The installer is now ready to handle the new directory structure, eliminating a potential blocker and ensuring smooth deployment of custom agents.

---

## Overview

This document outlines the phased implementation plan for migrating The Senate from context-aware instructions to VS Code 1.107 custom agents.

**Branch**: `feature/custom-agents`  
**Estimated Phases**: 6  
**Success Criteria**: Faster Copilot responses, seamless agent handoffs, reduced context usage

---

## Phase 1: Project Setup

**Description**: Create branch and workspace configuration files

**Deliverables**:

- Feature branch `feature/custom-agents`
- `.vscode/settings.json` with custom agent settings
- `.vscode/keybindings.json` with persona shortcuts
- `.github/agents/` directory structure

**Dependencies**: ✅ Install.sh modernization complete

**Note**: The installer is now ready to deploy this structure to other repositories once Phase 1 completes.

---

## Phase 2: Persona Agents

**Description**: Convert 5 persona instruction files to `.agent.md` format

**Deliverables**:

- `.github/agents/socrates.agent.md`
- `.github/agents/analyst.agent.md`
- `.github/agents/architect.agent.md`
- `.github/agents/coder.agent.md`
- `.github/agents/archivist.agent.md`

**Dependencies**: Phase 1 complete

**Details**:

- Convert existing instructions to agent format
- Add YAML frontmatter with tools, handoffs, MCP config
- Add "Research First" principle to all agents
- Configure handoff workflow between personas

---

## Phase 3: Standards Agents

**Description**: Convert 3 standards instruction files to verification agents

**Deliverables**:

- `.github/agents/bash-standards.agent.md`
- `.github/agents/testing-standards.agent.md`
- `.github/agents/documentation-standards.agent.md`

**Dependencies**: Phase 2 complete

**Details**:

- Convert standards to report-and-fix mode
- Configure limited tool access (read + grep + replace only)
- Add interactive fix workflow
- Add auto-fix capability for batch mode

---

## Phase 4: Cleanup Old System

**Description**: Remove old instruction and prompt files

**Deliverables**:

- Delete `src/instructions/` directory
- Delete `src/prompts/` directory

**Dependencies**: Phase 3 complete (agents working)

**Details**:

- Verify all agents functional before deletion
- No archiving needed (clean break)

---

## Phase 5: Documentation Updates

**Description**: Update project documentation for new agent system

**Deliverables**:

- Updated `README.md` with agent invocation patterns
- Updated `.github/copilot-instructions.md`
- Basic troubleshooting guide

**Dependencies**: Phase 4 complete

**Details**:

- Document `@agent-name` invocation
- Explain handoff workflow with examples
- Document keyboard shortcuts
- Explain settings and their purpose

---

## Phase 6: Testing & Validation

**Description**: Real-world testing of agent workflows

**Deliverables**:

- Completed test scenarios for each agent
- Performance comparison (subjective)
- Decision to merge or iterate

**Dependencies**: Phase 5 complete

**Details**:
Test scenarios:

1. Full workflow (Socrates → Analyst → Architect → Coder → Standards → Archivist)
2. Individual agent invocations
3. Handoff transitions
4. Keyboard shortcuts
5. MCP research in agents
6. Standards violation detection and fixes

Success criteria:

- Noticeably faster Copilot responses
- Smooth handoffs between agents
- Agents check MCPs before answering
- Standards agents detect and fix issues

If successful → Merge to `main`  
If issues → Document and iterate on branch

---

## Notes

- Each phase should be completed fully before moving to next
- Coder will work through one phase at a time per Architect's handoff
- Real usage testing throughout (dogfooding the system)
- No rollback plan needed (branch-based experimentation)
- Install.sh modernization completed as prerequisite (December 11, 2025)

---

## Project Timeline

```
✅ Prerequisite: install.sh modernization (Completed: Dec 11, 2025)
⏸️  Phase 1: Project Setup (Status: Pending user approval)
⏸️  Phase 2: Persona Agents
⏸️  Phase 3: Standards Agents
⏸️  Phase 4: Cleanup Old System
⏸️  Phase 5: Documentation Updates
⏸️  Phase 6: Testing & Validation
```

---

**Status**: Ready for Phase 1 when user approves
