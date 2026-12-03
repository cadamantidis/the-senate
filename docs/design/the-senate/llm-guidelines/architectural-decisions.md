# Architectural Decisions

<!-- Template Version: 1.0 -->
<!-- Last Updated: 2026-09-09 -->

> **Superseded in part:** the decisions below were made for the GitHub Copilot
> deployment, which was **removed entirely in September 2026** — Claude Code is the only
> supported target. The *reasoning* still holds and is why the Claude Code port is shaped
> the way it is, but the mechanisms named (VS Code AgentSkills, `#skill:` invocation,
> `infer: true`, dual-location sync) are Copilot-specific and no longer apply. Kept as the
> record of the decisions.

## Skills vs Agents Separation

**Decision**: Use VS Code 1.108 AgentSkills to separate personas (agents with judgment) from skills (passive knowledge)

**Rationale**: 
- Standards agents didn't fit "deliberative senate" metaphor - they were rule-checkers, not opinionated voices
- Skills are portable across VS Code, Copilot CLI, and coding agent
- Skills load on-demand, reducing context bloat
- Skills are deliberately invoked via `#skill:` syntax, never auto-activate ("table saws" principle)

**Impact**: 
- 9 skills created (3 standards + 6 review checklists)
- Standards agents deprecated and removed
- Personas invoke skills via `#skill:` prefix
- Skills exist in dual locations (`.github/skills/` + `src/.github/skills/`)

## Overseer Quality Gate

**Decision**: Introduce Overseer agent as quality gate between persona transitions

**Rationale**:
- No quality review existed between altitude transitions
- Needed skeptical challenger to validate artifacts before descent
- Jeff Goldblum personality makes reviews engaging rather than bureaucratic

**Impact**:
- All personas route through Overseer (with bypass option for trusted workflows)
- Overseer uses review skills to validate transitions
- `infer: true` enables sub-agent debates when conflicts arise

## Dual Location (.github/ + src/.github/) — **retired September 2026**

**Decision**: Agent and skill files exist in both `.github/` and `src/.github/`

**Rationale**: The Senate is both a working system (dogfooded) and an installable package (distributed)

**Impact**: Must maintain sync between both locations - working copy and source templates

**Retired**: `src/` was deleted with the Copilot deployment. There is no longer a source
template tree to mirror — `agents/`, `lenses/` and `skills/` are the single source of
truth, and `deploy/claude/install.sh` symlinks them into `~/.claude/` rather than copying,
so the dogfooded copy and the installed copy are the same files. **Do not reintroduce a
mirror.**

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
