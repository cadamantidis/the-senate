# Product Requirements Document (PRD)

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
**Owner**: System Analyst  
**Date**: January 30, 2026  
**References**: [VS Code 1.108 Release Notes](https://code.visualstudio.com/updates/v1_108), [Agent Skills Documentation](https://code.visualstudio.com/docs/copilot/customization/agent-skills)

---

## 1. Overview

### Problem Statement

The Senate currently conflates two distinct concerns in its agent architecture:

1. **Personas**: Opinionated actors with judgment who deliberate at different "altitudes" (Socrates → Analyst → Architect → Coder → Archivist)
2. **Standards Agents**: Compliance checkers that verify rules (bash-standards, testing-standards, documentation-standards)

Standards agents don't fit the "constructively adversarial senate" metaphor—they're rule-checkers, not deliberative voices. Additionally, there's no quality gate between persona transitions, allowing artifacts to descend to the next altitude without review.

### Solution

Restructure The Senate to cleanly separate **personas** (agents with opinions and judgment) from **skills** (portable knowledge tools), leveraging VS Code 1.108's new AgentSkills feature. Introduce an **Overseer** persona as a skeptical quality gate between altitude transitions.

### Key Benefits

- **Cleaner Architecture**: Personas deliberate; skills provide knowledge
- **Quality Gates**: Overseer challenges artifacts before altitude descent
- **Portability**: Skills work across VS Code, Copilot CLI, and Copilot coding agent
- **Intentional Tooling**: Skills are deliberately invoked, never auto-activated
- **Extensibility**: Easy to add new skills without creating new personas

---

## 2. Requirements

### 2.1 Skill Creation

**FR-001**: Convert existing standards agents to skills in `.github/skills/`:

| Current Agent | New Skill | Purpose |
| --------------- | ----------- | --------- |
| `bash-standards.agent.md` | `bash-standards/SKILL.md` | Shell script compliance rules |
| `testing-standards.agent.md` | `testing-standards/SKILL.md` | Test requirement verification rules |
| `documentation-standards.agent.md` | `documentation-standards/SKILL.md` | Documentation style rules |

**FR-002**: Create review skills for Overseer gate checks:

| Skill | Purpose | Used At Gate (reviews output of...) |
| --------------- | --------- | -------------- |
| `scope-review/SKILL.md` | Scope definition review | Socrates → Analyst (Socrates's scope) |
| `prd-review/SKILL.md` | PRD completeness and clarity review | Analyst → Architect (Analyst's PRD) |
| `tsd-review/SKILL.md` | Technical design review | Architect → Coder (Architect's TSD) |
| `ipd-review/SKILL.md` | Implementation plan review | Architect → Coder (Architect's IPD) |
| `implementation-review/SKILL.md` | Code quality and completeness review | Coder → Archivist (Coder's implementation) |
| `archive-review/SKILL.md` | Archive completeness review | Archivist → Socrates (Archivist's archive) |

**FR-003**: All skills must follow VS Code 1.108 `SKILL.md` format:

```markdown
---
name: skill-name
description: What the skill does AND when to use it
---

# Skill Instructions

Detailed rules, checklists, and examples...
```

**FR-004**: Skills must be **passive knowledge**—they contain rules and procedures but make no autonomous decisions. Judgment remains with personas.

**NFR-001**: Skills must be **maintainable over time**—the mechanism for versioning/evolution is deferred to TSD.

### 2.2 Overseer Persona Creation

**FR-005**: Create `overseer.agent.md` with:

- **Role**: Quality gate between altitude transitions
- **Personality**: Socratic challenger + devil's advocate, Jeff Goldblum style
- **Voice**: Charming skeptic who makes you *want* to prove your work is solid
- **Behavior**: Reviews artifacts, invokes relevant review skills, challenges weaknesses

**FR-006**: Overseer must be assigned different review skills per transition:

| Transition | Skills Overseer Should Consider |
| ------------ | -------------------------------- |
| Socrates → Analyst | `scope-review` |
| Analyst → Architect | `prd-review` |
| Architect → Coder | `tsd-review`, `ipd-review` |
| Coder → Archivist | `implementation-review`, `bash-standards`, `testing-standards`, `documentation-standards` |
| Archivist → (cycle complete) | `archive-review` |

**FR-007**: Overseer must be **instructed** to invoke relevant skills, but retains judgment about:

- Whether to invoke a skill
- How strictly to apply skill recommendations
- When to grant exceptions with justification

### 2.3 Persona Updates

**FR-008**: Update existing 5 personas to:

- Reference skills they should consider (not must use)
- Route handoffs through Overseer instead of directly to next persona
- Maintain their distinct personalities and judgment

**FR-009**: Update handoff flow:

```markdown
Current:  Persona A → Persona B
New:      Persona A → Overseer (with gate skills) → Persona B
```

**FR-010**: Personas must be **instructed** to invoke relevant skills during their work:

| Persona | Skills to Consider |
| --------------- | ------------------- |
| Socrates | (none—highest altitude, pure inquiry) |
| Analyst | `documentation-standards` (for PRD formatting) |
| Architect | `documentation-standards` (for TSD/IPD formatting) |
| Coder | `bash-standards`, `testing-standards`, `documentation-standards` |
| Archivist | `documentation-standards` |

### 2.4 Gate Failure & Resolution Flow

**FR-011**: When Overseer identifies issues with an artifact, it must follow this resolution flow:

1. **Collaborative Debate**: Overseer spawns a sub-agent conversation with the producing persona to discuss the issue
2. **Resolution Attempt**: Overseer and persona deliberate—Overseer challenges, persona defends or revises
3. **Agreement**: If they reach agreement, artifact is updated and gate proceeds
4. **Arbitration**: If deadlocked, user is presented with both positions and arbitrates the decision

**FR-012**: Overseer must use `infer: true` to enable sub-agent spawning for collaborative resolution

**FR-013**: The resolution conversation should be visible to the user (not hidden), maintaining transparency

### 2.5 Gate Bypass Mechanism

**FR-014**: Personas may offer a "fast-path" bypass option for trivial changes:

- At handoff, persona can indicate: "This is a minor change—bypass Overseer?"
- User explicitly approves or declines the bypass
- Bypass is **never automatic**—user must consent

**FR-015**: Bypass should be reserved for:

- Typo fixes and minor formatting changes
- Documentation clarifications with no structural impact
- Small bug fixes with obvious correctness

**FR-016**: Bypass should NOT be used for:

- New features or capabilities
- Architectural changes
- Changes affecting multiple files or systems
- Anything the persona is uncertain about

### 2.6 Skill Invocation Philosophy

**FR-017**: Skills must be **intentionally invoked**, never auto-activated:

- Personas choose to reach for skills based on context
- Overseer chooses which review skills to apply at each gate
- No file-pattern-based auto-activation

**FR-018**: Persona instructions should include "cardinal rules" for when to consider skills:

- "When writing shell scripts, consider the `bash-standards` skill"
- "When reviewing PRDs, consider the `prd-review` skill"
- These are strong suggestions, not hard requirements—judgment remains with the persona

### 2.7 Skill Discoverability (Hybrid Approach)

**FR-019**: Cardinal skills must be **explicitly listed** in persona instructions:

| Persona | Cardinal Skills (must list) |
| --------- | ----------------------------- |
| Socrates | (none) |
| Analyst | `documentation-standards` |
| Architect | `documentation-standards` |
| Coder | `bash-standards`, `testing-standards`, `documentation-standards` |
| Archivist | `documentation-standards` |
| Overseer | Gate-specific review skills per transition (see FR-006) |

**FR-020**: Optional/situational skills rely on **VS Code's native discovery**:

- VS Code reads `name` and `description` from each SKILL.md frontmatter
- Personas instructed: "Other skills may be available—invoke if contextually relevant"
- Copilot matches skills to context based on descriptions

**FR-021**: Skill descriptions must be written for discoverability:

- Include **what** the skill does
- Include **when** to use it (trigger conditions)
- Example: "Shell script compliance rules. Use when writing or reviewing `.sh` files."

### 2.8 Configuration & Settings

**FR-022**: Enable AgentSkills in `.vscode/settings.json`:

```json
{
  "chat.useAgentSkills": true
}
```

**FR-023**: Add keyboard shortcut for Overseer persona in `.vscode/keybindings.json`

### 2.9 Documentation

**FR-024**: Update `.github/copilot-instructions.md` to reflect:

- New 6-persona structure (5 existing + Overseer)
- Skill-based standards verification
- Overseer gate workflow

**FR-025**: Update `docs/design/the-senate/architecture/overview.md` with:

- New architecture diagram showing personas vs. skills
- Altitude metaphor visualization
- Overseer gate flow

**FR-026**: Create skill authoring guide for adding new skills

---

## 3. User Stories

### Story 1: Developer wants quality gates between workflow phases

**As a**: Developer using The Senate  
**I want**: An Overseer to review my work before it proceeds to the next phase  
**So that**: Weak artifacts are caught early, not propagated down the altitude chain

**Acceptance Criteria**:

- [ ] Overseer appears in handoff flow between all persona transitions
- [ ] Overseer invokes relevant review skills for each transition
- [ ] Overseer provides Jeff Goldblum-style skeptical feedback
- [ ] Overseer can approve passage or request revisions

### Story 2: Developer wants portable compliance rules

**As a**: Developer  
**I want**: Standards (bash, testing, docs) as portable skills  
**So that**: They work across VS Code agents, Copilot CLI, and coding agent

**Acceptance Criteria**:

- [ ] Standards exist as `SKILL.md` files in `.github/skills/`
- [ ] Any persona can invoke standards skills when relevant
- [ ] Skills contain only rules/knowledge, no autonomous behavior

### Story 3: Coder wants to verify shell script compliance

**As a**: Coder persona  
**I want**: To invoke `bash-standards` skill when writing shell scripts  
**So that**: My scripts follow project conventions before Overseer review

**Acceptance Criteria**:

- [ ] Coder instructions mention considering `bash-standards` for `.sh` files
- [ ] Coder can choose to invoke or skip the skill
- [ ] Skill provides violation list with explanations
- [ ] Coder retains judgment on whether to fix violations

### Story 4: Developer wants to add new skills over time

**As a**: Developer  
**I want**: A clear process for adding new skills to The Senate  
**So that**: I can extend capabilities without creating new personas

**Acceptance Criteria**:

- [ ] Skill authoring guide exists
- [ ] Guide covers SKILL.md format, naming conventions, skill directory structure
- [ ] Guide explains how to reference skills from persona instructions

---

## 4. Scope

### In Scope

- Convert 3 standards agents → 3 skills
- Create 6 new review skills for Overseer gates
- Create 1 new Overseer persona
- Update 5 existing personas with skill references and Overseer handoffs
- Update configuration for AgentSkills
- Update documentation (copilot-instructions, architecture overview)
- Create skill authoring guide

### Out of Scope

- Backward compatibility with `.claude/skills/` directory
- Auto-activation of skills based on file patterns
- Background agents / parallel workflows
- MCP server integration for Senate-specific tools
- Performance benchmarking
- Removing or replacing existing personas (only adding Overseer)

---

## 5. Constraints

- **VS Code Version**: Requires VS Code 1.108 or later
- **Experimental Feature**: AgentSkills requires `chat.useAgentSkills` setting (preview)
- **Skill Format**: Must follow VS Code's SKILL.md specification
- **Philosophy**: Skills are passive knowledge; personas retain all judgment
- **No Auto-Activation**: "Table saw" principle—tools don't spin up on their own

---

## 6. Dependencies

- VS Code 1.108+ with AgentSkills support
- GitHub Copilot Chat extension
- Existing MCP server configurations (context7, azure-mcp, microsoftdocs)
- Existing 5 persona agents functional

---

## 7. Success Metrics

| Metric | Target |
| ----------- | -------- |
| Skill portability | Skills work in VS Code AND Copilot CLI |
| Gate effectiveness | Overseer catches artifact weaknesses before descent |
| Persona clarity | Clear separation between deliberation (personas) and knowledge (skills) |
| Extensibility | New skill can be added in < 30 minutes following guide |
| User satisfaction | Workflow feels like "constructively adversarial senate" |

---

## 8. Open Questions

1. ~~**Skill Discoverability**: How should personas "know" which skills exist? Should there be a skill registry?~~ **RESOLVED**: Hybrid approach—cardinal skills explicitly listed in persona instructions; optional skills discovered via VS Code's native frontmatter reading.
2. ~~**Overseer Bypass**: Should there be a fast-path to skip Overseer for trivial changes?~~ **RESOLVED**: Personas can offer bypass for trivial changes; user must explicitly approve.
3. ~~**Skill Versioning**: How to handle skill updates without breaking persona instructions?~~ **DEFERRED TO TSD**: PRD requires maintainability (NFR-001); mechanism left to Architect.
4. ~~**Gate Failure Flow**: When Overseer rejects an artifact, does it go back to the previous persona or allow inline fixes?~~ **RESOLVED**: Overseer spawns sub-agent debate with producing persona; user arbitrates if deadlocked.

---

## 9. Appendix: Altitude Metaphor

```markdown
🌤️  SOCRATES      (stratosphere)     "What are we even trying to do?"
     ↓ 🛂 Overseer gate
☁️   ANALYST      (high altitude)    "What does the product need?"
     ↓ 🛂 Overseer gate  
🏔️   ARCHITECT    (mountain peak)    "How does it fit the system?"
     ↓ 🛂 Overseer gate
🌲   CODER        (ground level)     "Let's build it"
     ↓ 🛂 Overseer gate
📜   ARCHIVIST    (underground)      "Preserve what we learned"
     ↓ 🛂 Overseer gate (cycle complete)
```

---
