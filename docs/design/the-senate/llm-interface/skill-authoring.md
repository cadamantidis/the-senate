# Skill Authoring Guide

<!-- Last Updated: 2026-09-23 -->

> **Superseded:** this guide documents the VS Code AgentSkills format used by the GitHub
> Copilot deployment (`.github/skills/<name>/SKILL.md`, `#skill:` invocation), which was
> **removed entirely in September 2026** — Claude Code is the only supported target. Its
> content principles (WHAT + WHEN descriptions, standards vs review patterns, "table
> saws" that never auto-activate) still govern Senate skills; the file layout does not.
> Claude Code skills are flat `.md` files under `skills/`, plus the doctrine skill at
> `skills/senate/SKILL.md`, symlinked into `~/.claude/` by `deploy/claude/install.sh`.
> Kept as the record of the Copilot-era authoring conventions.

## Purpose

This guide documents how to create and maintain AgentSkills for The Senate. Skills provide passive knowledge that agents deliberately invoke - think of them as "table saws" that never auto-activate but provide powerful capabilities when intentionally used.

## Skill Philosophy

### Skills Are NOT
- Automatic gates that block progress
- Active agents that make judgments
- Replacements for persona expertise

### Skills ARE
- Passive reference knowledge
- Deliberately invoked resources
- Context-efficient (loaded only when called)
- Reusable across multiple agents

## Directory Structure

```
.github/skills/
├── bash-standards/
│   └── SKILL.md
├── testing-standards/
│   └── SKILL.md
├── documentation-standards/
│   └── SKILL.md
├── scope-review/
│   └── SKILL.md
├── prd-review/
│   └── SKILL.md
├── tsd-review/
│   └── SKILL.md
├── ipd-review/
│   └── SKILL.md
├── implementation-review/
│   └── SKILL.md
└── archive-review/
    └── SKILL.md
```

## SKILL.md Format

### YAML Frontmatter (Required)

```yaml
---
name: skill-name-here
description: Concise description of WHAT it does and WHEN to use it
---
```

**Constraints:**
- `name`: Lowercase, max 64 characters, alphanumeric + hyphens
- `description`: Max 1024 characters, include WHAT + WHEN

### Content Body

The markdown body contains the actual knowledge:
- Standards content for reference skills
- Checklists for review skills
- Examples and best practices

## Skill Types

### Standards Skills

Provide reference knowledge for coding/documentation practices.

**Pattern:**
```markdown
---
name: example-standards
description: Description of when to invoke this for [topic] best practices
---

# [Topic] Standards

## Core Requirements
- Requirement 1
- Requirement 2

## Best Practices
- Practice 1
- Practice 2

## Examples
[Code examples showing good patterns]
```

### Review Skills

Provide quality checklists for Overseer to use at transition gates.

**Pattern:**
```markdown
---
name: example-review
description: Checklist for validating [artifact] quality at [transition] gate
---

# [Artifact] Review Checklist

## Must-Have Items
- [ ] Item 1
- [ ] Item 2

## Quality Questions
- Question to ask about the artifact?
- Another probing question?

## Challenge Prompts
[Devil's advocate questions to probe assumptions]
```

## Invocation

### From Agents

Agents invoke skills using the `#skill:` prefix:

```markdown
## Cardinal Skills

**Deliberately invoke these skills when relevant**:

- **`#skill:bash-standards`** - Shell scripting best practices
- **`#skill:testing-standards`** - Test coverage requirements
```

### From Chat

Users can invoke skills directly:
```
#skill:bash-standards What are the requirements for error handling?
```

## Creating a New Skill

1. **Create Directory**
   ```bash
   mkdir -p .github/skills/my-new-skill
   ```

2. **Create SKILL.md**
   ```bash
   touch .github/skills/my-new-skill/SKILL.md
   ```

3. **Add Frontmatter**
   - Use lowercase hyphenated name
   - Write clear WHAT + WHEN description

4. **Add Content Body**
   - Follow the appropriate pattern (standards vs review)
   - Include practical examples

5. **Reference from Agents**
   - Add to Cardinal Skills section of relevant agents

## Maintenance

### When to Update Skills
- Standards change in the project
- Review criteria need refinement
- New common patterns emerge

### What NOT to Put in Skills
- Agent-specific logic or personality
- Workflow orchestration
- Judgment calls (those belong to personas)

## Skill and dispatch policy

Guarded seats use explicit role capabilities and read supporting checklists as passive references. Historical runtime checks found that dispatch admission could not be inferred from one tool hook. New capability grants require a review of all execution entry points and fresh acceptance of the effective policy.

## A checklist meant to be invoked needs its own `<dir>/SKILL.md`

The Claude Code `Skill` tool only discovers `<dir>/SKILL.md`. A flat file such as
`skills/scope-review.md`, symlinked by `deploy/claude/install.sh` into
`~/.claude/skills/senate/scope-review.md`, is a supporting file of the one `senate`
skill directory — it is readable, but it never appears in the `Skill` tool's listing and
cannot be invoked through it. D28 (TSD §2.38) found nine such files across four
charters, each written as "invoke the X skill"; the working route was always `Read` on
the file, which every charter already holds. If a new checklist needs to be invoked
through `Skill` rather than merely read, it must be authored as its own
`skills/<name>/SKILL.md` and installed into its own discoverable directory, not added as
another flat file beside `senate/SKILL.md`.

## Dual-Location Requirement — **retired September 2026**

Skills used to exist in two locations: a working copy in `.github/skills/` and a source
template in `src/.github/skills/` that the root `install.sh` distributed. Both are gone
with the Copilot deployment. `skills/` is now the single source of truth and
`deploy/claude/install.sh` symlinks it into `~/.claude/`, so there is nothing to mirror.
**Do not reintroduce a mirror.**
