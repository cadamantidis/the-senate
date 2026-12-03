# System Architecture Overview

<!-- Template Version: 1.0 -->
<!-- This file provides human-readable conceptual documentation about the system -->
<!-- Last Updated: 2026-09-23 -->
<!-- DO NOT update template version when editing content - version tracks template structure only -->

> This overview captures the September 2026 Claude Code transition. The original Copilot deployment was retired. For the later Codex package and separate guarded runtime, see [installation and deployment](../../../deploy.md).

## Purpose

Persona-based Claude Code agents providing structured development workflows through
multi-agent dispatch. The Senate transforms development from monolithic AI assistance
into a system of specialized personas — some conversational, some one-shot workers —
coordinated through the `dispatch` skill's cost/blast-radius rubric. Skills provide
passive reference knowledge and orchestration doctrine; lenses provide domain framing.

## Roadmap Vision

- Living Architecture Pattern adoption across all systems
- Enhanced MCP server integrations for better research capabilities
- Agent workflow optimization and handoff improvements

## System Architecture

Two kinds of persona, dispatched two different ways:

- **Conversational personas** run in their own Orca terminal via `senate-launch.sh`,
  because they need to ask something or think alongside the human: Socrates, Skeptic,
  Devil's Advocate, Sherpa, Synthesizer, Researcher, Editor.
- **Dispatched workers** run as one-shot Claude Code subagents via the `Agent` tool,
  taking a brief and returning a report: Analyst, Architect, Foreman, Coder,
  Code-Reviewer, Overseer, Archivist.

Confirmed dispatch edges, from each agent's own `tools:` grant:

```mermaid
graph LR
    Architect -->|Agent tool| Coder
    Architect -->|Agent tool| Explore
    Foreman -->|Agent tool| Coder
    Foreman -->|Agent tool| CodeReviewer[Code-Reviewer]
    Foreman -->|Agent tool| Explore
```

Neither Coder nor Code-Reviewer nor Overseer holds an `Agent` tool grant — each is a
leaf: Coder never dispatches further, Code-Reviewer reports to Foreman only, and
Overseer is spawned by whichever session is driving the build to gate a transition,
not by another persona dispatching it structurally. Analyst and Archivist are likewise
leaves, dispatched directly by whatever session needs a PRD or a phase archive.

## Current State

The Senate currently provides:

- **14 agents** under `agents/` — Socrates, Analyst, Architect, Foreman, Coder,
  Code-Reviewer, Overseer, Archivist, Skeptic, Devil's Advocate, Sherpa, Synthesizer,
  Researcher, Editor
- **4 lenses** under `lenses/` — engineering, business, academic, personal — swappable
  domain framing over the same personas
- **Skills** under `skills/` — the `/senate` doctrine skill (`skills/senate/SKILL.md`)
  plus reference skills: archive-review, as-built, decision-framework,
  implementation-review, orca-road, prd-review, research-protocol, scope-review,
  tracer-log, tsd-review
- Claude Code is the only deployment target, installed via `deploy/claude/install.sh`
  (symlinks agents/lenses/skills into `~/.claude/`)
- senate-guard PreToolUse hooks enforce the coordinator/leaf write firewall on
  Architect and Foreman — a context-economy control, not a spoof-hardened security
  boundary; see `llm-guidelines/architectural-decisions.md`
- Living Architecture Pattern support via context discovery
- Optional connectors follow explicit role grants. Checklists are passive references. Setup-specific tool grants and observed costs are summarized in [Orca-native verification](../features/orca-native-senate/verification.md).

## Key Concepts

- **Conversational personas vs. dispatched workers**: personas that need to ask
  something or think alongside the human run in their own Orca terminal; personas that
  take a brief and return a report run as one-shot subagents.
- **Coordinator/leaf split**: Architect and Foreman hold the map — design, dispatch,
  review reports — and are firewalled from direct Edit/Write outside
  `docs/design/*.md` and `.scratch/*.md`; Coder holds the territory (files, tests,
  line-level code) and never dispatches further.
- **Foreman**: exists only once a build fans out past one Coder — dispatches a crew of
  Coders plus Code-Reviewer for cross-crew conformance, and is Architect's peer, never
  its subordinate.
- **Overseer**: quality gate checking fitness to intention, distinct from
  Code-Reviewer's conformance-to-spec check. Jeff Goldblum energy.
- **Skills** provide reusable doctrine and checklist references. Read the supporting reference relevant to the task. Guarded roles require review and verified admission for any additional execution surface.
- **Lenses**: domain framing (engineering/business/academic/personal) layered onto the
  same persona, e.g. Analyst produces a PRD under the engineering lens or a brief under
  the business lens.

## Relationships

- Integrates with Claude Code agent dispatch and Orca terminal/worktree coordination. Optional connectors can be configured within the locally reviewed role capabilities.
- Produces: PRDs, TSDs, IPDs, code implementations, phase archives
- Enables: Living Architecture Pattern adoption across projects
- Formerly integrated with: the VS Code Custom Agents API and AgentSkills (GitHub
  Copilot deployment, removed September 2026)

---

**Living Architecture Principle**: This document reflects current reality. No phase markers. Update when features complete.

**Trust the Terrain**: Code is source of truth. If docs disagree with code, code wins. Verify with grep/readFile.
