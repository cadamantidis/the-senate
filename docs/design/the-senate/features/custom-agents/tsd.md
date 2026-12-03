# Technical Specification Document (TSD)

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
**Owner**: Architect  
**Date**: December 11, 2025  
**References**: [PRD](prd.md)

---

## 1. System Overview

### 1.1 Current Architecture

The Senate currently uses VS Code's instruction system:

- `.instructions.md` files in `src/instructions/` folder
- Auto-loaded based on file patterns (e.g., `**/*.sh` loads bash standards)
- All instructions load into context regardless of active persona
- `.prompt.md` files manually activated to switch personas

**Problems**:

- High context usage (all instructions + standards loaded simultaneously)
- Slow Copilot responses due to context bloat
- Manual prompt file selection to activate personas

### 1.2 Target Architecture

Migrate to VS Code 1.107+ custom agents:

- `.agent.md` files in `.github/agents/` folder
- On-demand loading via `@agent-name` invocation
- Isolated context per agent (only that agent's instructions)
- Native handoff support via `handoffs` metadata

**Benefits**:

- Reduced context per interaction (only active agent loaded)
- Faster Copilot responses
- One-click handoffs between agents (`Continue in @agent`)
- Better tool isolation per agent role

---

## 2. Component Design

### 2.1 Agent File Structure

Each agent follows VS Code's `.agent.md` specification:

```markdown
---
description: "Brief agent purpose"
name: "Agent Display Name"
tools: ["tool1", "tool2", "mcp-server/*"]
model: "Claude Sonnet 4"
infer: true
handoffs:
  - label: "Next Step Button"
    agent: next-agent
    prompt: "Context for next agent"
    send: false
---

# Agent Instructions

Detailed instructions in Markdown format...
```

#### 2.1.1 YAML Frontmatter Fields

| Field         | Purpose                         | Senate Usage                        |
| ------------- | ------------------------------- | ----------------------------------- |
| `description` | Shown in chat input placeholder | Brief persona role                  |
| `name`        | Agent display name              | Persona title                       |
| `tools`       | Available tool list             | Read/write/terminal/MCPs per role   |
| `model`       | AI model preference             | Claude Sonnet 4 default             |
| `infer`       | Enable as subagent              | `true` (allow automatic delegation) |
| `handoffs`    | Next-step suggestions           | Persona workflow transitions        |

#### 2.1.2 Tool Assignment by Role

**Persona Agents** (Interview, Design, Code):

- `readFile`, `listFiles` (context gathering)
- `writeFile`, `replaceString` (document/code creation)
- `search`, `semanticSearch` (codebase exploration)
- `github/*`, `microsoft-docs/*`, `context7/*` (MCP research)
- `runTerminal` (Coder only)

**Standards Agents** (Verification):

- `readFile`, `grepSearch` (file analysis)
- `replaceString` (fix violations)
- No terminal access (safety)

### 2.2 Agent Definitions

#### 2.2.1 Socrates Agent (`socrates.agent.md`)

**Purpose**: Interview user to define task scope  
**Tools**: `readFile`, `listFiles`, `search`, `microsoft-docs/*`, `context7/*`  
**Handoff**: `@analyst` (after scope approved)  
**Instructions**: Convert existing `01-persona-socrates.instructions.md`

#### 2.2.2 Analyst Agent (`analyst.agent.md`)

**Purpose**: Create PRDs from Socrates interviews  
**Tools**: `readFile`, `writeFile`, `listFiles`, `search`, `microsoft-docs/*`  
**Handoff**: `@architect` (after PRD approved)  
**Instructions**: Convert existing `02-persona-analyst.instructions.md`

#### 2.2.3 Architect Agent (`architect.agent.md`)

**Purpose**: Design TSDs and IPDs  
**Tools**: `readFile`, `writeFile`, `listFiles`, `search`, `semanticSearch`, `microsoft-docs/*`  
**Handoff**: `@coder` (after design approved)  
**Instructions**: Convert existing `03-persona-architect.instructions.md`

#### 2.2.4 Coder Agent (`coder.agent.md`)

**Purpose**: Implement code per IPD phases  
**Tools**: Full suite including `runTerminal`  
**Handoffs**:

- `@bash-standards` (for shell scripts)
- `@testing-standards` (for tests)
  **Instructions**: Convert existing `04-persona-coder.instructions.md`

#### 2.2.5 Archivist Agent (`archivist.agent.md`)

**Purpose**: Preserve phase learnings  
**Tools**: `readFile`, `writeFile`, `listFiles`, `search`  
**Handoff**: Back to `@socrates` for next iteration  
**Instructions**: Convert existing `05-persona-archivist.instructions.md`

#### 2.2.6 Bash Standards Agent (`bash-standards.agent.md`)

**Purpose**: Verify shell script compliance  
**Tools**: `readFile`, `grepSearch`, `replaceString`  
**Mode**: Report violations + offer fixes (interactive)  
**Instructions**: Convert existing `bash-standards.instructions.md`

#### 2.2.7 Testing Standards Agent (`testing-standards.agent.md`)

**Purpose**: Verify test requirements  
**Tools**: `readFile`, `grepSearch`, `replaceString`  
**Mode**: Report violations + offer fixes (interactive)  
**Instructions**: Convert existing `testing-standards.instructions.md`

#### 2.2.8 Documentation Standards Agent (`documentation-standards.agent.md`)

**Purpose**: Verify documentation style  
**Tools**: `readFile`, `grepSearch`, `replaceString`  
**Mode**: Report violations + offer fixes (interactive)  
**Instructions**: Convert existing `documentation-standards.instructions.md`

### 2.3 MCP Integration

**Requirement**: All agents must check MCPs before making assumptions

**Implementation**:

```markdown
## Research First Principle

Before answering questions or making architectural decisions:

1. Check #tool:microsoft-docs for Microsoft/Azure documentation
2. Check #tool:context7 for library-specific APIs
3. Check #tool:github for repository context
4. Only after research, provide recommendations

Never assume APIs, syntax, or best practices without verification.
```

Add this block to every agent's instructions section.

### 2.4 Handoff Workflow

**Standard Flow**:

```
@socrates → @analyst → @architect → @coder → @bash-standards → @testing-standards → @archivist
```

**Implementation via Frontmatter**:

```yaml
handoffs:
  - label: "Continue to PRD Creation"
    agent: analyst
    prompt: "Create PRD based on the approved scope above."
    send: false # User must approve
```

User sees button after agent completes → Click → Switch to next agent with context

---

## 3. VS Code Configuration

### 3.1 Workspace Settings (`.vscode/settings.json`)

```json
{
  // Enable custom agents features
  "github.copilot.chat.customAgents.showOrganizationAndEnterpriseAgents": true,
  "github.copilot.chat.cli.customAgents.enabled": true,
  "chat.customAgentInSubagent.enabled": true,

  // Chat UI optimizations
  "chat.viewTitle.enabled": true,
  "chat.viewRestorePreviousSession": true,
  "chat.viewWelcome.enabled": false,

  // Auto-approve safe tools (reduce interruptions)
  "chat.tools.eligibleForAutoApproval": [
    "readFile",
    "listFiles",
    "grepSearch",
    "semanticSearch",
    "microsoft-docs/*",
    "context7/*",
    "github/*"
  ],

  // Collapsible tool outputs (reduce visual noise)
  "chat.agent.thinking.collapsedTools": true,
  "chat.agent.thinkingStyle": "compact"
}
```

### 3.2 Keyboard Shortcuts (`.vscode/keybindings.json`)

```json
[
  {
    "key": "cmd+shift+s",
    "command": "workbench.action.chat.openChatWithAgent",
    "args": { "agent": "socrates" },
    "when": "editorTextFocus"
  },
  {
    "key": "cmd+shift+a",
    "command": "workbench.action.chat.openChatWithAgent",
    "args": { "agent": "analyst" },
    "when": "editorTextFocus"
  },
  {
    "key": "cmd+shift+r",
    "command": "workbench.action.chat.openChatWithAgent",
    "args": { "agent": "architect" },
    "when": "editorTextFocus"
  },
  {
    "key": "cmd+shift+c",
    "command": "workbench.action.chat.openChatWithAgent",
    "args": { "agent": "coder" },
    "when": "editorTextFocus"
  },
  {
    "key": "cmd+shift+d",
    "command": "workbench.action.chat.openChatWithAgent",
    "args": { "agent": "archivist" },
    "when": "editorTextFocus"
  }
]
```

**Mnemonics**:

- `Cmd+Shift+S`: **S**ocrates (task start)
- `Cmd+Shift+A`: **A**nalyst (PRD)
- `Cmd+Shift+R`: A**r**chitect (design)
- `Cmd+Shift+C`: **C**oder (implementation)
- `Cmd+Shift+D`: **D**ocumentation (Archivist)

---

## 4. Migration Strategy

### 4.1 File Operations

**Delete** (no archive):

```
src/instructions/
src/prompts/
```

**Create**:

```
.github/agents/
  socrates.agent.md
  analyst.agent.md
  architect.agent.md
  coder.agent.md
  archivist.agent.md
  bash-standards.agent.md
  testing-standards.agent.md
  documentation-standards.agent.md
.vscode/settings.json
.vscode/keybindings.json
```

**Update**:

```
.github/copilot-instructions.md (reference new agent system)
README.md (new usage instructions)
```

### 4.2 Branch Strategy

1. Create `feature/custom-agents` branch
2. Implement all changes on branch
3. Test with real workflows
4. If successful → merge to `main`
5. If issues → iterate on branch

### 4.3 Backward Compatibility

None required - clean break migration since user is sole user.

---

## 5. Testing Strategy

### 5.1 Functional Tests

| Test                              | Expected Behavior                    |
| --------------------------------- | ------------------------------------ |
| Invoke `@socrates`                | Agent loads, interviews user         |
| Complete Socrates interview       | Handoff button to `@analyst` appears |
| Click handoff                     | Switch to Analyst with context       |
| `@bash-standards` on shell script | Reports violations, offers fixes     |
| Keyboard shortcuts                | Each persona activates correctly     |

### 5.2 Performance Tests

| Metric                  | Baseline                   | Target                 |
| ----------------------- | -------------------------- | ---------------------- |
| Copilot response time   | Current (high context)     | Noticeably faster      |
| Token usage per request | Current (all instructions) | Reduced (single agent) |

Measure subjectively during real usage.

---

## 6. Dependencies

### 6.1 Required

- VS Code 1.107+
- GitHub Copilot Chat extension (latest)
- MCP servers configured:
  - `microsoft-docs` (docs.microsoft.com)
  - `context7` (library docs)
  - `github` (repo context)

### 6.2 Optional

- GitHub organization membership (for org-level agent sharing)

---

## 7. Risks & Mitigations

| Risk                            | Impact | Mitigation                                              |
| ------------------------------- | ------ | ------------------------------------------------------- |
| Agent format changes            | High   | Follow VS Code docs, monitor updates                    |
| MCP servers unavailable         | Medium | Agents degrade gracefully, continue without MCPs        |
| Handoffs don't work as expected | Medium | Test thoroughly, document manual invocation as fallback |
| User forgets keyboard shortcuts | Low    | Document in README, use descriptive names               |

---

## 8. Future Enhancements (Out of Scope Phase 1)

- Background agents for parallel workflows
- Organization-level agent sharing
- Custom MCP server for Senate-specific tools
- Performance metrics dashboard
- Cloud agent integration

---

**Does this technical design meet your expectations?**
