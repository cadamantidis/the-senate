# The Senate

The Senate provides AI agent charters, domain lenses, review checklists and
documentation templates for Claude Code and Codex. Use a persona when the work
benefits from a particular kind of judgment, such as clarifying a goal,
challenging a design, reviewing an implementation or capturing what a team
learned. The Senate started from the idea that agents can challenge one
another's work while pursuing the same outcome. You can also read and apply the
charters directly.

## Choose a persona and lens

The persona defines the job and reporting route. The lens supplies the criteria
for that job. Use [Engineering](lenses/engineering.md) for correctness and
maintainability, [Business](lenses/business.md) for commercial decisions and
risk, [Academic](lenses/academic.md) for evidence and method, and
[Personal](lenses/personal.md) for self-directed projects and learning. State
the active combination, such as `[Skeptic × Engineering]`, so the reader knows
which perspective is shaping the result.

| Persona | Job |
| --- | --- |
| [Socrates](agents/socrates.md) | Clarify an uncertain goal one question at a time and capture an actionable handoff. |
| [Analyst](agents/analyst.md) | Turn an agreed scope into numbered requirements with evidence for acceptance. |
| [Architect](agents/architect.md) | Design components, interfaces and dependencies. Hand off the implementation with the intent and sequence intact. |
| [Coder](agents/coder.md) | Build and verify the assigned artifact in the named checkout. Report friction through the direct dispatcher. |
| [Foreman](agents/foreman.md) | Staff and coordinate a crew applying a proven pattern across many cases. |
| [Code-Reviewer](agents/code-reviewer.md) | Check conformance across a crew's output and report to its owning Foreman. |
| [Overseer](agents/overseer.md) | Judge whether an outcome fits the original intent. Surface what can still be corrected while work is open. |
| [Archivist](agents/archivist.md) | Capture lessons and bring living documentation up to date once work settles. |
| [Researcher](agents/researcher.md) | Find primary evidence and try to disprove the working assumption. |
| [Skeptic](agents/skeptic.md) | Expose consequential assumptions and failure modes in a plan or design. |
| [Synthesizer](agents/synthesizer.md) | Connect patterns across domains and explain where the analogy holds. |
| [Devil's Advocate](agents/devil-advocate.md) | Develop the strongest coherent case against a proposed decision. |
| [Editor](agents/editor.md) | Review structure, clarity and concision. Trace data-heavy claims to the evidence and supported implications. |
| [Sherpa](agents/sherpa.md) | Run one authorized end-to-end case and capture a tracer log the build can reproduce. |

Persona files include Claude Code model and effort defaults where appropriate.
Roles that own harder-to-reverse judgments warrant more capacity and review
than tightly scoped, inexpensive work. Codex uses the independently selected
model and tool configuration supplied by its adapter or task.

### When the work needs a crew

Start with the smallest workflow that fits the task. Socrates can clarify the
outcome, Analyst can structure requirements, and Architect can design a path
for Coder to implement. Overseer can review fitness to intent and Archivist can
capture what changed.

Bring in Foreman when a proven implementation pattern needs to be repeated
across enough cases to justify a crew. Architect and Foreman are peer seats.
Foreman owns Coder dispatches and the Code-Reviewer who checks whether the
work conforms to the common pattern. Architect stays accountable for design
intent and receives an [as-built report](skills/as-built.md) through Foreman.
Overseer makes a separate fitness judgment from outcomes and artifacts.
This routing keeps low-level implementation detail in the crew while preserving
the evidence and decisions the design owner needs. See [The Orca Road](skills/orca-road.md).

## Install the doctrine

Choose the matching path in the [deployment guide](docs/deploy.md) for exact
prerequisites, commands, verification and rollback.

- **Claude Code.** Run `./install.sh claude` from a retained checkout. Its
  installed [Senate skill](skills/senate/SKILL.md) supplies composition and
  review guidance. The remaining checklists are references read when needed.
- **Codex.** The installer prepares a plan for a copied Senate package. Review
  the plan and use the guide to apply and verify it. Supervised dispatch depends
  on a separately configured runtime integration. Guarded work uses the
  [capability broker](docs/design/codex-guarded-roles/runtime.md) and its
  installation-specific qualification. A fresh qualification requires the owner-maintained
  native verifier and an authorized live run. This distribution includes offline
  checks and the receipt-validation code. See the [Codex package guide](deploy/codex/README.md).

A local install, a live supervised launch and authorization for the work are
distinct. Verify the runtime and role boundaries for the installation used to
run a guarded task. See the [architecture overview](docs/design/the-senate/architecture/overview.md)
and [design index](docs/README.md). The design docs describe the checks and
their limits. Raw transcripts, runtime receipts and sensitive case data belong
in access-controlled records.

## Mentor

[Mentor](skills/mentor.md) adds brief explanations to the work itself. Its
default is brief with learning checks disabled. Choose `off` or `deeper` for a
task as needed. Optional learning checks are skippable and do not affect task
acceptance. Teaching stays within the task's audience, authority and reporting
route.

To enable it in an existing conversation, ask the assistant to read the complete
reusable instruction block in `skills/mentor.md` and apply it to the current
task. Give the depth, check setting and audience, and ask it to confirm the
resource it loaded. A handoff carries those settings and the complete block to
the next authorized task. Added teaching paragraphs start with **[Mentor]**.
See the [Mentor design](docs/design/mentor/tsd.md) and
[acceptance record](docs/design/mentor/acceptance.md).

## Living Architecture Pattern

Use the [templates](templates/living-architecture/README.md) to keep shared
documentation current without making readers reconstruct it from past project
phases.

| Directory under `docs/design/<system>/` | What goes there |
| --- | --- |
| `architecture/` | Conceptual overview, system boundaries and relationships. |
| `llm-interface/` | API and CLI contracts and verified examples. |
| `llm-guidelines/` | Architectural decisions, guardrails and integration patterns. |
| `features/<feature>/` | Feature requirements, design and implementation history. |

Start with the files the system needs today. Keep source and documentation in
agreement as interfaces or constraints change. Archive the rationale and
evidence for completed work under its feature. See the
[requirements](docs/design/the-senate/features/living-architecture-pattern/prd.md),
[technical design](docs/design/the-senate/features/living-architecture-pattern/tsd.md)
and [implementation guidance](docs/design/the-senate/features/living-architecture-pattern/ipd.md).

**License**: MIT  
**Author**: Built with The Senate

See [third-party attribution](NOTICE.md). [The Senate repository](https://github.com/cadamantidis/the-senate).
