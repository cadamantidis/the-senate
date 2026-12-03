# Product Requirements Document (PRD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## The Senate Phase 1: Custom Agents Migration

**Version**: 1.0  
**Status**: Draft - Awaiting Approval  
**Owner**: System Analyst  
**Date**: December 11, 2025

---

## 1. Overview

Migrate The Senate instruction system from context-aware `.instructions.md` files to VS Code 1.107's custom agents system to reduce context bloat and improve response speed.

**Key Benefits**:

- Agents load context only when invoked (vs. all instructions loading)
- Explicit persona invocation via `@agent-name`
- Seamless handoff between agents with "Continue in..." workflow
- Standards verification as workflow step vs. passive context

---

## 2. Requirements

### 2.1 Agent Creation

**FR-001**: Create 8 custom agents in `.github/agents/`:

**Persona Agents**:

- `socrates.agent.md` - Task design interviewer
- `analyst.agent.md` - PRD creator
- `architect.agent.md` - TSD/IPD designer
- `coder.agent.md` - Implementation executor
- `archivist.agent.md` - Documentation preserver

**Standards Agents**:

- `bash-standards.agent.md` - Shell script style verification
- `testing-standards.agent.md` - Test requirement verification
- `documentation-standards.agent.md` - Documentation style verification

**FR-002**: All agents must include:

- Explicit MCP access configuration
- Instruction to "Research via MCPs before assuming or deciding"
- Appropriate tool permissions (read/write/terminal as needed)
- Handoff capability with automatic "Continue in..." suggestion

**FR-003**: Standards agents must:

- Report violations with line numbers and explanations
- Offer to fix violations (interactive mode)
- Support auto-fix flag for batch processing

### 2.2 Configuration

**FR-004**: Create `.vscode/settings.json` with:

```json
{
  "github.copilot.chat.customAgents.showOrganizationAndEnterpriseAgents": true,
  "github.copilot.chat.cli.customAgents.enabled": true,
  "chat.customAgentInSubagent.enabled": true,
  "chat.viewTitle.enabled": true,
  "chat.viewRestorePreviousSession": true,
  "chat.viewWelcome.enabled": false,
  "chat.tools.eligibleForAutoApproval": [
    "readFile",
    "listFiles",
    "grepSearch",
    "semanticSearch"
  ]
}
```

**FR-005**: Add keyboard shortcuts in `.vscode/keybindings.json` for each persona agent

### 2.3 Migration Strategy

**FR-006**: Create feature branch `feature/custom-agents`

**FR-007**: Delete existing instruction files:

- Delete `src/instructions`
- Delete `src/prompts`

**FR-008**: Update `.github/copilot-instructions.md` to reference new agent system

### 2.4 Documentation

**FR-009**: Update README.md with:

- How to invoke agents (`@socrates`, `@analyst`, etc.)
- Brief description of each agent's purpose
- Example workflow showing handoffs
- Settings explanation (what each does and why)

---

## 3. Acceptance Criteria

**AC-001**: User can invoke any agent with `@agent-name` in chat  
**AC-002**: Only invoked agent's context loads (verified by faster response times)  
**AC-003**: Agent completes work and shows "Continue in @next-agent" button  
**AC-004**: Standards agents can report violations and offer fixes  
**AC-005**: All agents check MCPs before making decisions (verifiable in chat logs)  
**AC-006**: Keyboard shortcuts activate each persona agent  
**AC-007**: Settings are documented and applied in workspace  
**AC-008**: README accurately describes new system  

---

## 4. Dependencies & Assumptions

**Dependencies**:

- VS Code 1.107 or later
- GitHub Copilot Chat extension with agent support
- MCP servers configured (microsoft-docs, context7, etc.)

**Assumptions**:

- User is sole user (can test freely on feature branch)
- Current `.instructions.md` system works (safe to compare)
- Agent syntax follows VS Code's custom agent specification

---

## 5. Out of Scope (Phase 1)

- Background agents / parallel workflows
- Organization-wide distribution
- MCP server integration for Senate-specific tools
- Performance metrics/benchmarking
- Cloud agent integration

---

## 6. Success Metrics

- **Response Speed**: Noticeable improvement in Copilot response time
- **Context Efficiency**: Reduced token usage per interaction
- **Workflow Smoothness**: Seamless persona transitions
- **User Satisfaction**: Positive experience during testing period

---

## Approval

**Status**: Draft - Awaiting User Review

Please review, edit as needed, and mark as approved when ready to proceed to Architect phase.
