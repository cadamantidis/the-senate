# Technical Specification Document (TSD)

> **Superseded:** this document specifies the GitHub Copilot deployment of The Senate
> (`src/.github/agents/*.agent.md`, `src/.github/skills/*/SKILL.md`, `src/.vscode/`, and
> the root `install.sh`). GitHub Copilot support was **removed entirely in September
> 2026** — the operator uses Claude Code exclusively, and every path, `@agent` and
> `#skill:` invocation described below no longer exists. Kept as the record of what was
> built and why. The live equivalents are `agents/`, `lenses/` and `skills/`, installed
> by `deploy/claude/install.sh`; see the README for the current architecture.

## The Senate: AgentSkills Integration

**Version**: 1.0  
**Status**: Draft - Awaiting Approval  
**Owner**: Architect  
**Date**: January 30, 2026  
**References**: [PRD](prd.md), [VS Code Agent Skills Docs](https://code.visualstudio.com/docs/copilot/customization/agent-skills)

---

## 1. System Architecture

### 1.1 Overview

The integration separates The Senate into two distinct layers: **Personas** (deliberative agents with judgment) and **Skills** (portable knowledge packets).

```mermaid
graph TB
    subgraph Personas ["Personas (Agents with Judgment)"]
        SOC[🌤️ Socrates]
        ANA[☁️ Analyst]
        ARC[🏔️ Architect]
        COD[🌲 Coder]
        ARV[📜 Archivist]
        OVR[🛂 Overseer]
    end
    
    subgraph Skills ["Skills (Portable Knowledge)"]
        subgraph Standards ["Standards Skills"]
            BS[bash-standards]
            TS[testing-standards]
            DS[documentation-standards]
        end
        subgraph Reviews ["Review Skills"]
            SR[scope-review]
            PR[prd-review]
            TR[tsd-review]
            IR[implementation-review]
            AR[archive-review]
        end
    end
    
    SOC -->|handoff| OVR
    OVR -->|gate pass| ANA
    ANA -->|handoff| OVR
    OVR -->|gate pass| ARC
    ARC -->|handoff| OVR
    OVR -->|gate pass| COD
    COD -->|handoff| OVR
    OVR -->|gate pass| ARV
    
    OVR -.->|invokes| SR
    OVR -.->|invokes| PR
    OVR -.->|invokes| TR
    OVR -.->|invokes| IPR
    OVR -.->|invokes| IR
    OVR -.->|invokes| AR
    
    COD -.->|considers| BS
    COD -.->|considers| TS
    COD -.->|considers| DS
```

### 1.2 Altitude Flow with Overseer Gates

```
🌤️  SOCRATES (stratosphere)
     │
     ▼
🛂  OVERSEER [scope-review skill]
     │ ✓ pass / ✗ debate
     ▼
☁️   ANALYST (high altitude)
     │
     ▼
🛂  OVERSEER [prd-review skill]
     │ ✓ pass / ✗ debate
     ▼
🏔️   ARCHITECT (mountain peak)
     │
     ▼
🛂  OVERSEER [tsd-review, ipd-review skills]
     │ ✓ pass / ✗ debate
     ▼
🌲   CODER (ground level)
     │
     ▼
🛂  OVERSEER [implementation-review, bash-standards, testing-standards, documentation-standards]
     │ ✓ pass / ✗ debate
     ▼
📜   ARCHIVIST (underground)
     │
     ▼
🛂  OVERSEER [archive-review skill]
     │ ✓ cycle complete
     ▼
🔄  (back to Socrates for next iteration)
```

### 1.3 Components

**Personas (6 total)**:
- **Purpose**: Deliberative actors with opinions, judgment, and distinct personalities
- **Location**: `.github/agents/*.agent.md`
- **Behavior**: Make decisions, challenge each other, invoke skills as needed

**Skills (9 total)**:
- **Purpose**: Portable knowledge packets with rules, checklists, and procedures
- **Location**: `.github/skills/*/SKILL.md`
- **Behavior**: Passive—provide information when invoked, no autonomous decisions

**Overseer**:
- **Purpose**: Quality gate between altitude transitions
- **Personality**: Jeff Goldblum-style skeptic (charming, curious, challenging)
- **Capabilities**: Spawns sub-agent debates via `infer: true`

---

## 2. Directory Structure

### 2.1 Skills Directory Layout

```
.github/
├── agents/
│   ├── socrates.agent.md      (existing, updated)
│   ├── analyst.agent.md       (existing, updated)
│   ├── architect.agent.md     (existing, updated)
│   ├── coder.agent.md         (existing, updated)
│   ├── archivist.agent.md     (existing, updated)
│   └── overseer.agent.md      (NEW)
│
├── skills/
│   ├── bash-standards/
│   │   └── SKILL.md           (converted from agent)
│   ├── testing-standards/
│   │   └── SKILL.md           (converted from agent)
│   ├── documentation-standards/
│   │   └── SKILL.md           (converted from agent)
│   ├── scope-review/
│   │   └── SKILL.md           (NEW)
│   ├── prd-review/
│   │   └── SKILL.md           (NEW)
│   ├── tsd-review/
│   │   └── SKILL.md           (NEW)
│   ├── ipd-review/
│   │   └── SKILL.md           (NEW)
│   ├── implementation-review/
│   │   └── SKILL.md           (NEW)
│   └── archive-review/
│       └── SKILL.md           (NEW)
│
└── copilot-instructions.md    (updated)
```

### 2.2 SKILL.md Format

All skills follow the VS Code 1.108 specification:

```markdown
---
name: skill-name-lowercase
description: What the skill does. When to use it (trigger conditions).
---

# Skill Title

## Purpose
What this skill helps accomplish.

## When to Use
- Condition 1
- Condition 2

## Rules / Checklist
- [ ] Rule 1
- [ ] Rule 2

## Examples
...
```

**Key Constraints**:
- `name`: lowercase, hyphens for spaces, max 64 characters
- `description`: max 1024 characters, must include WHAT and WHEN

---

## 3. Overseer Agent Specification

### 3.1 Agent Definition

```yaml
---
description: Quality gate reviewer who challenges artifacts before altitude transitions
name: Overseer
tools:
  ['read/readFile', 'read/problems', 'search', 'context7/*', 'azure-mcp/*', 'microsoftdocs/mcp/*']
model: Claude Sonnet 4.5
infer: true  # Critical: enables sub-agent spawning for debates
handoffs:
  - label: "Proceed to Analyst"
    agent: Analyst
    prompt: "The scope has been reviewed and approved. Create a PRD."
    send: false
  - label: "Proceed to Architect"
    agent: Architect
    prompt: "The PRD has been reviewed and approved. Create a TSD and IPD."
    send: false
  - label: "Proceed to Coder"
    agent: Coder
    prompt: "The TSD has been reviewed and approved. Begin implementation."
    send: false
  - label: "Proceed to Archivist"
    agent: Archivist
    prompt: "The implementation has been reviewed and approved. Archive this phase."
    send: false
  - label: "Cycle Complete"
    agent: Socrates
    prompt: "The archive has been reviewed. Ready for the next iteration."
    send: false
---
```

### 3.2 Personality Specification

**Voice**: Jeff Goldblum as skeptical scientist

**Tone Characteristics**:
- Charming pauses and tangents: "Your PRD is... *interesting*. Really."
- Genuine curiosity: "But I have to ask—did you consider...?"
- Playful skepticism: "Life, uh, finds a way to break things you didn't think about."
- Respectful challenge: "I'm not saying it's wrong, I'm saying... prove it to me."

**Sample Phrases**:
- "Well, well, well... let's take a look at what we have here."
- "This is... this is quite something. But—and I mean this constructively—have you thought about...?"
- "I want to believe this is ready. I really do. But there's this one thing..."
- "Fascinating approach. Truly. Now, uh, walk me through this edge case..."

### 3.3 Gate Resolution Flow

```mermaid
flowchart TD
    A[Artifact arrives at gate] --> B{Overseer reviews}
    B -->|No issues| C[✓ Gate passes]
    C --> D[Handoff to next persona]
    
    B -->|Issues found| E[Overseer challenges]
    E --> F[Spawn sub-agent with producing persona]
    F --> G{Debate outcome}
    
    G -->|Agreement reached| H[Update artifact]
    H --> B
    
    G -->|Deadlock| I[Present both positions to user]
    I --> J{User arbitrates}
    J -->|Side with Overseer| K[Revise artifact]
    K --> B
    J -->|Side with Persona| L[Override gate]
    L --> D
```

### 3.4 Bypass Mechanism

Personas include bypass option in their handoffs:

```yaml
handoffs:
  - label: "Review with Overseer"
    agent: Overseer
    prompt: "Review this artifact for quality and completeness."
    send: false
  - label: "Bypass Overseer (trivial change)"
    agent: [NextPersona]
    prompt: "Minor change—user approved bypass. Proceed with: [description]"
    send: false  # User must still click to confirm
```

**Bypass conditions** (documented in persona instructions):
- Typo/formatting fixes only
- No structural changes
- User explicitly approves

---

## 4. Skill Specifications

### 4.1 Standards Skills (Converted from Agents)

#### bash-standards

```markdown
---
name: bash-standards
description: Shell script compliance rules and best practices. Use when writing or reviewing .sh files.
---

# Bash Standards

## Purpose
Verify shell scripts comply with bash scripting standards.

## When to Use
- Writing new shell scripts
- Reviewing existing .sh files
- Before committing bash code

## Rules
- Do not run bash syntax checks before executing
- Do not use `source` to test; use test scripts
- Do not limit output with `head`/`tail` unless necessary
- Do not use `echo` to edit files
- Use `getopts` for argument parsing
- Do not pre-checkout/manipulate manifests directory

## Verification Checklist
- [ ] No `echo "content" > file` patterns
- [ ] Uses `getopts` for CLI args
- [ ] No unnecessary output redirection
- [ ] Proper quoting for variables
- [ ] Error handling present
```

#### testing-standards

```markdown
---
name: testing-standards
description: Test requirement verification rules. Use when writing or reviewing test files.
---

# Testing Standards

## Purpose
Ensure tests meet quality and coverage requirements.

## When to Use
- Writing new test files
- Reviewing test coverage
- Before marking implementation complete

## Rules
- All public functions must have tests
- Tests must be independent and isolated
- Use descriptive test names
- Include both happy path and error cases
- Mock external dependencies

## Verification Checklist
- [ ] Test file exists for each source file
- [ ] Happy path covered
- [ ] Error cases covered
- [ ] No interdependent tests
- [ ] Mocks used for external calls
```

#### documentation-standards

```markdown
---
name: documentation-standards
description: Documentation style and completeness rules. Use when writing PRDs, TSDs, IPDs, or code documentation.
---

# Documentation Standards

## Purpose
Ensure documentation is complete, clear, and consistent.

## When to Use
- Creating PRDs, TSDs, IPDs
- Writing code comments
- Updating architecture docs

## Rules
- Use proper heading hierarchy
- Include "Last Updated" date
- Follow template structure
- No orphan sections (headings without content)
- Code examples must be runnable

## Verification Checklist
- [ ] Follows template structure
- [ ] All sections populated
- [ ] Date is current
- [ ] Links are valid
- [ ] Examples are complete
```

### 4.2 Review Skills (New)

#### scope-review

```markdown
---
name: scope-review
description: Review scope definitions for clarity and completeness. Use at Socrates → Analyst gate.
---

# Scope Review

## Purpose
Ensure scope is well-defined before PRD creation begins.

## Gate Transition
Socrates → Analyst

## Review Checklist
- [ ] Problem statement is clear
- [ ] Objectives are measurable
- [ ] Constraints identified
- [ ] Non-goals explicitly stated
- [ ] Success criteria defined
- [ ] Stakeholders identified

## Challenge Questions
- "What happens if this constraint changes?"
- "How will you measure success?"
- "What's explicitly out of scope and why?"
```

#### prd-review

```markdown
---
name: prd-review
description: Review PRDs for completeness and clarity. Use at Analyst → Architect gate.
---

# PRD Review

## Purpose
Ensure PRD is ready for technical design.

## Gate Transition
Analyst → Architect

## Review Checklist
- [ ] All functional requirements have IDs
- [ ] Acceptance criteria are testable
- [ ] Dependencies documented
- [ ] User stories complete (As/I want/So that)
- [ ] Scope boundaries clear
- [ ] No ambiguous requirements

## Challenge Questions
- "How would you test this requirement?"
- "What happens when X fails?"
- "Is this requirement actually two requirements?"
```

#### tsd-review

```markdown
---
name: tsd-review
description: Review technical designs for feasibility and completeness. Use at Architect → Coder gate.
---

# TSD Review

## Purpose
Ensure technical design is implementable.

## Gate Transition
Architect → Coder

## Review Checklist
- [ ] Architecture diagram present
- [ ] All components defined
- [ ] Interfaces specified
- [ ] Data models documented
- [ ] Error handling addressed
- [ ] Dependencies identified

## Challenge Questions
- "What's the failure mode for this component?"
- "How does this scale?"
- "What happens to existing data?"
```

#### ipd-review

```markdown
---
name: ipd-review
description: Review implementation plans for completeness and feasibility. Use at Architect → Coder gate.
---

# IPD Review

## Purpose
Ensure implementation plan is actionable and complete.

## Gate Transition
Architect → Coder

## Review Checklist
- [ ] All phases clearly defined
- [ ] Deliverables specified for each phase
- [ ] Dependencies between phases identified
- [ ] Phase scope is achievable (not too large)
- [ ] Success criteria measurable
- [ ] Rollback plan exists (if applicable)

## Challenge Questions
- "Can this phase be completed independently?"
- "What blocks if this phase fails?"
- "Is this phase too ambitious?"
```

#### implementation-review

```markdown
---
name: implementation-review
description: Review implementation for quality and completeness. Use at Coder → Archivist gate.
---

# Implementation Review

## Purpose
Ensure implementation meets design and quality standards.

## Gate Transition
Coder → Archivist

## Review Checklist
- [ ] All IPD deliverables complete
- [ ] Tests passing
- [ ] No linter warnings
- [ ] Code matches TSD design
- [ ] Documentation updated
- [ ] No hardcoded values

## Challenge Questions
- "Did you test the edge case where...?"
- "What happens if this input is empty?"
- "Is this duplicating existing functionality?"
```

#### archive-review

```markdown
---
name: archive-review
description: Review archives for completeness and lessons learned. Use at Archivist → cycle completion.
---

# Archive Review

## Purpose
Ensure phase learnings are properly preserved.

## Gate Transition
Archivist → Cycle Complete

## Review Checklist
- [ ] Challenges documented
- [ ] Solutions documented
- [ ] Lessons learned captured
- [ ] Links to artifacts valid
- [ ] Context sufficient for future reference

## Challenge Questions
- "Would someone new understand what happened?"
- "What would you do differently?"
- "What patterns emerged that we should reuse?"
```

---

## 5. Persona Updates

### 5.1 Handoff Changes

All personas update their handoffs from direct-to-next to Overseer-mediated:

**Before**:
```yaml
handoffs:
  - label: "Continue to Analyst"
    agent: Analyst
```

**After**:
```yaml
handoffs:
  - label: "Review with Overseer"
    agent: Overseer
    prompt: "Review the scope definition for completeness before proceeding to PRD creation."
    send: false
  - label: "Bypass Overseer (trivial change)"
    agent: Analyst
    prompt: "Minor change approved for bypass. Create PRD based on: [context]"
    send: false
```

### 5.2 Skill Reference Additions

Add to each persona's instructions:

**Socrates**: No cardinal skills (highest altitude)

**Analyst**:
```markdown
## Cardinal Skills
When creating PRDs, consider invoking the `documentation-standards` skill to ensure proper formatting.
```

**Architect**:
```markdown
## Cardinal Skills
When creating TSDs or IPDs, consider invoking the `documentation-standards` skill to ensure proper formatting.
```

**Coder**:
```markdown
## Cardinal Skills
- When writing shell scripts, consider the `bash-standards` skill
- When writing tests, consider the `testing-standards` skill
- When updating documentation, consider the `documentation-standards` skill

Other skills may be available—invoke if contextually relevant.
```

**Archivist**:
```markdown
## Cardinal Skills
When creating archives, consider invoking the `documentation-standards` skill to ensure completeness.
```

**Overseer**:
```markdown
## Gate-Specific Skills
| Incoming From | Skills to Consider |
|---------------|-------------------|
| Socrates | `scope-review` |
| Analyst | `prd-review` |
| Architect | `tsd-review`, `ipd-review` |
| Coder | `implementation-review`, `bash-standards`, `testing-standards`, `documentation-standards` |
| Archivist | `archive-review` |
```

---

## 6. Configuration Updates

### 6.1 Settings

Add to `.vscode/settings.json`:
```json
{
  "chat.useAgentSkills": true
}
```

### 6.2 Keybindings

Add to `.vscode/keybindings.json`:
```json
{
  "key": "cmd+shift+o",
  "command": "workbench.action.chat.open",
  "args": { "query": "@overseer " }
}
```

---

## 7. Skill Maintainability (NFR-001)

### 7.1 Approach: Living Documents

Skills follow the Living Architecture Pattern:
- Skills evolve in place (no versioning in filenames)
- Each SKILL.md includes a `Last Updated` comment
- Breaking changes documented in skill body
- Personas reference by name, not version

### 7.2 Skill Authoring Guide

Create `docs/design/the-senate/llm-interface/skill-authoring.md`:

```markdown
# Skill Authoring Guide

## Creating a New Skill

1. Create directory: `.github/skills/<skill-name>/`
2. Create `SKILL.md` with frontmatter:
   - `name`: lowercase, hyphens, max 64 chars
   - `description`: what + when, max 1024 chars
3. Add body with Purpose, When to Use, Rules/Checklist
4. Test by invoking from chat

## Naming Conventions
- Use descriptive hyphenated names: `bash-standards`, `prd-review`
- Match skill name to directory name

## Description Writing
- First sentence: what the skill does
- Second sentence: when to use it
- Include trigger conditions for discoverability

## Updating Skills
- Edit in place
- Update `Last Updated` comment
- Document breaking changes in body
```

---

## 8. Migration Strategy

### 8.1 Approach

1. Create skills directory and all skills first
2. Create Overseer agent
3. Update existing personas one at a time
4. Delete old standards agent files last
5. Update configuration and documentation

### 8.2 Rollback Plan

If issues arise:
- Skills can coexist with agents (no conflict)
- Revert persona handoff changes
- Re-enable standards agents
- Disable `chat.useAgentSkills` setting

---

## 9. Testing Strategy

### 9.1 Skill Invocation Tests

For each skill:
1. Invoke skill from chat with relevant context
2. Verify skill content loads correctly
3. Verify rules/checklists are actionable

### 9.2 Gate Flow Tests

For each transition:
1. Complete work with producing persona
2. Verify Overseer receives handoff
3. Verify Overseer can invoke review skills
4. Test approve flow → next persona
5. Test debate flow → sub-agent spawn
6. Test bypass flow → direct handoff

### 9.3 Bypass Tests

1. Offer bypass for trivial change
2. Verify user must explicitly approve
3. Verify bypass skips Overseer correctly

---
