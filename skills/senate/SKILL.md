---
name: senate
description: Spawn a Senate thinking partner (Socrates, Skeptic, Researcher, Overseer, Synthesizer, Devil's Advocate, Editor, Analyst, Architect, Foreman, Coder, Code-Reviewer, Archivist, Sherpa) optionally combined with a domain lens (engineering, business, academic, personal). Use when a plan, decision, artifact, or research question deserves a deliberate thinking stance rather than direct execution.
---

The Senate provides persona agents (who think), domain lenses (through what filter), and passive skills (reference knowledge). Any agent can be combined with any lens at runtime.

### Composition

When spawning a Senate agent with a lens:
1. Read the agent persona from `~/.claude/agents/<name>.md`
2. Read the domain context from `~/.claude/lenses/<domain>.md`
3. Inject both as preamble: [agent persona] + [lens context] + ## This task: [task]
4. Announce the combination: `[AgentName × LensName]`

If the right lens is unclear, ask before spawning.

### Optional Mentor teaching support

By default, read `~/.claude/skills/senate/mentor.md` (canonical
source: `skills/mentor.md`) and embed its reusable instruction block in the
existing authorized task brief. State task-local depth (`off | brief | deeper`),
learning checks (`disabled | optional`), teaching audience/routing and reviewed
resource identity. Omitted selection means brief; explicit on without depth is
also brief; omitted checks are disabled. Explicit off disables teaching, and
check changes never override off. Resolve
invalid/contradictory settings before launch; missing/unreadable resource fails
the requested composition explicitly. V1 uses prose, with no native `--mentor`
option or installed-support guarantee from a source edit.

Compose persona + optional domain + optional Mentor + task. Mentor changes
explanation, never the domain, persona duties, scope, tools, permissions,
deliverable, reporting or acceptance. Task-local depth overrides general teaching
preferences, including Personal's deep-dive invitation. Checks are optional,
skippable and never gate progress; silence is not mastery. Each handoff carries
resolved settings explicitly; new tasks default brief with checks disabled,
without inheriting prior task overrides or creating learner memory.
Update running workers only through their existing supported follow-up route.
Prefix each distinct user-facing teaching paragraph or bullet with `**[Mentor]**`
(plain-text fallback: `[Mentor]`); keep ordinary actions/status unmarked. Color
is not required. Off adds no teaching markers. In an existing chat, explicitly
read/re-read the latest resource and confirm its identity and settings; a source
edit alone does not update that conversation.

Announce enabled composition as `[Researcher × Engineering + Mentor (brief)]`
or `[Socrates + Mentor (deeper)]`; off keeps the existing identity. A restricted
leaf report gains no banner or fields: the coordinator announces it instead.
Coder teaching belongs only in explicitly authorized ordinary deliverables or
coordinator relay, with no direct learner interview. Sherpa reuses its tracer
loop/log. Existing launch and guarded-role restrictions continue to govern.

### When to spawn thinking agents

- **Socrates**: scope or intent is unclear; before any significant work in any domain
- **Researcher**: any research, comparison, or evaluation task
- **Skeptic**: any plan, proposal, or decision that deserves scrutiny
- **Overseer**: invoke explicitly after completing any major artifact or before transitioning phases — "Overseer, review this"
- **Synthesizer**: thought experiments, cross-domain questions, "how does X relate to Y?"
- **Devil's Advocate**: high-stakes decisions, strategy calls, "should I do X?"
- **Editor**: any prose output before it reaches an audience
- **Sherpa**: the tracer bullet — the user wants one real case through a new workflow/integration *now*, by hand, and the path captured so the build reproduces it; runs the legs with the user and keeps `docs/tracer-bullets/<date>-<case>.md`

### When NOT to spawn

Skip Senate agents for quick, low-stakes tasks where the overhead exceeds the value — a one-liner question, a lookup, a small edit. Use judgment. The agents are for work that benefits from a deliberate thinking stance, not for adding ceremony to simple requests.

### Workflow agents (Socrates → Analyst → Architect → Coder → Archivist, gated by Overseer; Foreman and Code-Reviewer join once a build fans out into a crew)

For any substantial project across any domain:
1. Socrates clarifies scope
2. Analyst structures requirements
3. Architect designs the system/approach — proves it by building the one case that defines the pattern
4. Architect dispatches Coder to implement it (Engineering) — Architect designs, Coder builds; Architect does not implement directly
5. Archivist captures lessons after completion
6. Overseer reviews at each transition (invoke explicitly: "Overseer, review this")

**Foreman and Code-Reviewer are Engineering-only, and only appear once a build is large enough to need a crew** — many remaining cases of one proven pattern, best covered by cheap workers kept consistent with each other. Foreman is dispatched as a peer alongside Architect, never nested beneath it (Architect does not spawn Foreman — the peer structure preserves enough runtime depth for the crew to carry out its own work and checks). Once Foreman exists it becomes Architect's one upward correspondent, dispatches many `Agent(coder, <brief>)` calls at whatever tier each case needs, and dispatches Code-Reviewer to check the crew's combined output for drift — one dialect, not many. Code-Reviewer is part of the crew — Foreman runs it, and it reports to Foreman alone, never to Architect or Overseer. It has no role outside a crew: the small path carries no conformance pass and needs none. On every path, **Overseer is the seat that surfaces anything still fixable at the time it looks**, naming what is cheap to correct while the build is open rather than banking it for later; on a small build with no crew, Overseer is the only seat that catches the fixable at all. Overseer's gate still runs at the implementation transition either way; its verdict goes to Foreman instead of Architect for as long as Foreman is running the build, and either seat reports upward using the `as-built` format.

These seats are available, not compulsory — ceremony scales with the size of the change. A small change may legitimately go Architect → Coder and stop; no artifact needs its own review cycle, approval step, or pull request to be legitimate. Foreman, Code-Reviewer, and Overseer are all optional in exactly this sense: most builds never fan out into a crew and never need Foreman or Code-Reviewer at all. The one hard gate is the human authorizing implementation — everything else above is a tool the dispatcher may reach for, not a turnstile every change must pass through.

### Lens defaults

- Engineering / coding work → Engineering lens
- Business / client / professional tasks → Business lens
- Research / academic / reading → Academic lens
- Personal projects / hobbies / learning → Personal lens
- Unclear → ask

### Reference documents

These sit beside this file in `~/.claude/skills/senate/` as supporting files. They are read on demand when an agent needs one — never loaded automatically with this skill:
- `scope-review.md` — validate scope completeness
- `prd-review.md` — validate requirements quality (Engineering)
- `tsd-review.md` — validate system design (Engineering)
- `implementation-review.md` — validate implementation against design
- `archive-review.md` — validate lesson capture completeness
- `tracer-log.md` — format and rules for a tracer-bullet log (Sherpa)
- `as-built.md` — format and rules for the as-built report Architect receives from Overseer or Foreman
- `decision-framework.md` — structure any decision
- `research-protocol.md` — research with citations
- `mentor.md` — teaching settings and reusable task-brief block
- `orca-road.md` — crew roles, supervised lifecycle and peer messaging rationale

### Visibility rule

Every Senate agent spawn announces itself with the combination used: `[Skeptic × Engineering]`
Never silently apply a lens — the combination shapes the output and the user should know which perspective is active.
