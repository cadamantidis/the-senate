# Architect Dispatch Doctrine — Scope

**Author**: Socrates × Engineering
**Date**: 2026-09-01
**Status**: Scope agreed. Ready for Analyst.
**Next persona**: Analyst (produces `prd.md` beside this file)

---

## 1. Background

A downstream project exercise demonstrated that a dispatcher could delegate implementation successfully, while the Architect role had evolved into a working lead that directly implemented the first pattern. The role design needed an executable handoff.

Investigation found the question was mis-framed. **Architect's charter already forbids
building:**

- `agents/architect.md:22` — "You don't build; you design."
- `src/.github/agents/architect.agent.md` — "You don't write code; you design it."
- `agents/architect.md:98` — handoff step: "Identify the appropriate next persona (Coder
  for Engineering, or domain equivalent)."

But the Claude Code port made that charter impossible to obey:

1. **There is no Coder.** `agents/` ships eleven personas; none implements. The VS Code
   side still has `src/.github/agents/coder.agent.md`; the Claude port dropped it.
2. **Architect has no way to dispatch.** Its frontmatter reads `tools: Read, Write, Edit,
   Bash`. No `Agent` tool. It has never been able to delegate anything.
3. **Three skills still address a persona that does not exist** — `agents/architect.md:15`,
   `skills/tsd-review.md:10`, `skills/implementation-review.md:9`.
4. **`skills/senate/SKILL.md` omits implementation entirely.** The documented chain is
   Socrates → Analyst → Architect → Archivist. Building is not a station; it is a gap
   between two of them.

**Diagnosis: this is not a discipline failure. It is an unexecutable charter.** Architect
was handed a rule that said "don't build," had its handoff target deleted, and was given
`Write` and `Edit` as its only means of producing an artifact. It grew hands because it was
issued hands and no phone.

The observed working lead designed and implemented the first pattern, then delegated the remaining cases.

---

## 2. Objective

Make the design/build seam explicit, addressable, and **mechanically enforced**, so that
Architect keeps ownership of intent while the expensive context work — reading the codebase,
producing the code — is done by cheaper, narrower workers.

The split is not *design vs. build*. Architect still owns the build. The split is
**intent vs. context**.

---

## 3. Core doctrine

> **Architect holds current state, not code meaning.**

Architect's context is a *map*: what exists, what depends on what, where the seams are. A
diff is *territory*. The moment Architect holds line-level meaning, its map degrades in
favour of detail it will never need again — and it pays opus rates to re-acquire the map
later. The observed symptom in the downstream exercise was exactly this: repeated re-lookup of things it had
already read.

The operational form of the doctrine:

> **Code meaning never travels more than one hop.**

Every upward edge in the chain is a summary. No edge skips a layer.

---

## 4. What Architect is for

**What is lost if Architect never touches code again?** Less than expected, because the
falsification work has already happened upstream. Sherpa's tracer bullet proves the path
end-to-end *by hand* before Architect draws anything (`agents/sherpa.md:53-54`,
`skills/tracer-log.md:12` — the log's End state section *is* the acceptance fixture).
Architect is therefore not asking "does this work?" — that is retired at the trail stage.
It asks "does my structure fit what Sherpa proved?" That failure mode surfaces as a worker
reporting friction against a specified contract, and as Code-Reviewer's conformance
findings. Both are map-shaped. Neither requires Architect to read a diff.

**What is lost if Architect keeps the old habit?** Its context budget, spent on territory
at the most expensive tier in the fleet; a map that goes stale mid-build; and the
re-lookup loop already observed in the downstream exercise. Secondarily, the fifteen-dialect drift problem
(§6) never acquires an owner, because Architect is too deep in one case to see all of them.

**Therefore:** Architect retains *ownership* of the build and loses *authorship* of it.

---

## 5. The seats

| Seat | Mandate | Holds in context | May receive from | Authors |
|---|---|---|---|---|
| **Sherpa** | Walk the first real case by hand; capture the trail | The live systems' actual behaviour | Human | Tracer log |
| **Architect** | Design the spine; own intent and sequence | The map — contracts, seams, dependencies | Its one correspondent: the deepest seat that exists (Coder → Overseer → Foreman as the chain grows) | TSD, IPD, briefs |
| **Foreman** | Widen spine to road: coverage, conformance, crew | The pattern and its coverage | Coder, Code-Reviewer, Overseer | As-built, phase plans |
| **Coder** | Produce the code artifact from a brief | Files, deeply and disposably | Its dispatcher | Source, tests |
| **Code-Reviewer** | Conformance: does the code match the spec? | Line-level meaning, disposably | Coder (the only seat licensed to interrogate it) | Findings |
| **Overseer** | Fitness: does the outcome serve Architect's intention? | Outcomes and artifacts — never diffs | Artifacts and outcomes; Code-Reviewer's findings only as Foreman relays them | Gate verdict, as-built |

Notes on the seats that are new or changed:

- **Foreman** is defined by *altitude plus crew*: Architect owns shape (contracts, the one
  case that defines the pattern); Foreman owns coverage (every remaining case conforms to
  that shape). Its distinctive competence is running several workers at once and keeping
  their output consistent with each other. Foreman sizes each worker to the task, which
  makes the `dispatch` sizing rubric its cardinal skill.
- **Coder is deliberately thin** — a tools-plus-discipline wrapper, not a thinking stance.
  A worker with taste argues with the spine.
- **Coder's model is not pinned in frontmatter.** The `Agent` tool lets the caller override
  a subagent's declared model at dispatch time, so one Coder serves both economics:
  Architect dispatches it at sonnet tier to build the spine (a wrong spine invalidates the
  design — buying correctness); Foreman dispatches it at the cheapest tier that holds,
  many times, to build the road (buying throughput). Sizing judgment lives at the call
  site, where it belongs, not frozen in a file.
- **Code-Reviewer vs. Overseer** is *conformance vs. fitness*. Code-Reviewer asks whether
  the code matches the spec, and whether fifteen agents built one dialect or fifteen.
  Overseer asks whether the outcome serves the intention — work can pass conformance
  perfectly and still be the wrong building. Only fitness is worth escalating to Architect.
- **Overseer never interacts with Coder.** That is Code-Reviewer's job. Overseer is spawned
  at transitions in every domain; if it starts holding diffs, the context problem simply
  moves one seat over. Nor does Overseer receive Code-Reviewer's findings directly — those
  reach it, if at all, only as Foreman relays them.
- **Code-Reviewer is part of the crew.** It is one of the things Foreman runs, not a seat
  the chain can reach for independently. Architect cannot dispatch it, because dispatching a
  seat means receiving its return value, and Architect must not receive information from a
  seat that has read code. So the small path carries no conformance pass and needs none:
  with one worker there is no drift between workers to find, and Coder's own upward report
  is already map-shaped.
- **Overseer surfaces anything that can still be fixed at the time it looks.** Its verdict
  is not only pass or fail — it names what is still cheap to correct while the build is
  open, so the correction happens now instead of becoming a later problem rediscovered from
  cold. This holds on every path, and it is the whole answer to who catches the fixable on
  a small build: there is no Code-Reviewer there, and Architect deliberately has not read
  the code. Overseer holds no `Write` or `Edit`, so a fixable finding travels to its one
  upward correspondent — Foreman if Foreman exists, otherwise Architect — and that seat
  dispatches the fix to Coder. Fixable-now and fitness-doubt route differently: the first
  is acted on before standing down, the second escalates.

---

## 6. Information flow

```
small:   Architect ──▶ Coder ──▶ Overseer ──▶ Architect

large:   Architect ──▶ Foreman ──▶ Coder(s) ──▶ Code-Reviewer ──▶ Overseer ──▶ Foreman ──▶ Architect
```

**Invariant:**

> **Architect has exactly one upward correspondent at any time.** Overseer by default;
> Foreman the moment Foreman exists.
>
> The invariant governs **cardinality, not identity**: the one correspondent is whichever
> seat sits directly below Architect in the chain that actually exists. Before Foreman and
> Overseer are built, that seat is Coder. A second clause bounds what may travel the
> channel: **map-shaped content only** — reports about what was built or what exists,
> never code meaning. Cardinality prevents triangulation; payload prevents context
> poisoning. Both clauses are required; neither substitutes for the other.

Consequences:

- Architect never receives information from a seat that is not its one correspondent.
  Skipping a layer would be cheaper in tokens and more expensive in the thing being
  protected.
- **Clarifying questions travel upward one hop, like reports.** Coder may ask its
  dispatcher a clarifying question — Architect when no Foreman exists, Foreman the moment
  one does. The channel is bidirectional but never skips a layer, and the payload clause
  still binds: a question about intent or a contract is map-shaped and permitted; pasting
  code up the chain is not.
- Architect cannot be triangulated. There is no state where Overseer says one thing,
  Foreman another, and Architect must arbitrate reports about code it deliberately has not
  read.
- When Foreman is instantiated, Overseer's channel reroutes from Architect to Foreman.
  Foreman then does double duty: crew boss downward, the site's single voice upward.

**The as-built.** The upward report is a durable artifact — the construction sense of the
word: what actually got built, with every deviation from the design marked, and what each
deviation implies for the map. It is how Architect updates its map without reading
territory. It is the mirror image of Sherpa's tracer log, same discipline, opposite
direction, and it earns its own format skill the way `tracer-log.md` serves Sherpa. The
precedent is already doctrine — `agents/sherpa.md:55`: *"Point them to the log, don't
retell it."* A live channel (orchestration message) is permitted when a question genuinely
blocks; the written artifact is the default.

---

## 7. Enforcement decisions

Prose was insufficient once implementation delegation was unavailable. The first phase reinstated the implementation leaf, scoped Architect's own writes to design artifacts, removed the general shell grant and preserved read-only reconnaissance. Guard intent and role installation needed to travel together. The design used a role-scoped write policy. Later native releases reviewed the wider launcher and runtime boundaries independently.

Platform references from the historical review include [Claude Code subagents](https://code.claude.com/docs/en/sub-agents) and [Claude Code hooks](https://code.claude.com/docs/en/hooks). These records describe the original decision, with enforcement dependent on the actual version and effective policy.

### 7.1 Shell scope and topology

The first phase removed general shell execution from Architect and kept explicit implementation and exploration paths. An exploratory report concerns the current system. Coder and Reviewer evidence follows the separate implementation route. Architect and Foreman become peers under the human's coordination, preserving the approval handoff and avoiding reliance on deeper delegation.

## 8. Phase 1 — Make the existing charter executable (ship now)

Pure repair. Architect's charter has always said "you don't build"; this phase issues the
phone it was never given and restores the worker it was told to hand off to. No new stances.

1. **`agents/architect.md`** — set `tools: Agent(coder, Explore), Read, Write, Edit`.
   Two changes to note: `Agent(coder, Explore)` is added (dispatch, scoped), and **`Bash`
   is removed** (§7.1). Add a frontmatter `hooks:` block with a `PreToolUse` hook matching
   `Edit|Write|NotebookEdit` that permits markdown paths and denies everything else, with a
   reason string instructing dispatch to Coder. Sharpen the "you don't build" prose into an
   explicit dispatch instruction, and state that reconnaissance is delegated to `Explore`
   rather than performed. Retain `Write`/`Edit` — TSDs and IPDs are Architect's primary
   output. `model: opus`, `effort: high` unchanged.
2. **New `agents/coder.md`** — thin, no `model:` pinned (caller chooses tier), no `Agent`
   tool (leaf node), TDD discipline, and a **required return field reporting where the
   design fought it**. That friction report is the highest-value falsification signal in
   the loop and costs almost nothing.
3. **Hook delivery** — decide inline command vs. a script shipped to a stable path.
   `deploy/claude/install.sh` currently only symlinks `agents/*.md`, `lenses/*.md`,
   `skills/*.md` and `skills/senate/SKILL.md` into `~/.claude/`. A script-based hook needs
   a new install step and a stable absolute target (e.g. `~/.claude/hooks/`); a
   repo-relative path would break for any other installer. See open question OQ2.
4. **Repair the dangling references** — `agents/architect.md:15`,
   `skills/tsd-review.md:10`, `skills/implementation-review.md:9`.
5. **`skills/senate/SKILL.md`** — the documented chain (Socrates → Analyst → Architect →
   Archivist) must stop omitting implementation, and must state the dispatch rule.

**Phase 1 acceptance criteria**

- Architect attempting to write a source file is denied, with a reason naming Coder and the
  dispatch path.
- Architect has no shell: `Bash` is absent from its `tools:`, so shell-mediated writes
  (`cat >`, `sed -i`, heredocs) are impossible rather than merely discouraged.
- Architect can obtain codebase reconnaissance by dispatching `Explore`, without holding the
  search itself.
- Architect can still create and edit its own markdown artifacts without friction.
- Architect can spawn Coder, and only Coder.
- Coder can be dispatched at different model tiers by the caller.
- No Senate skill or agent references a persona that does not exist.
- `deploy/claude/install.sh` installs cleanly onto an existing installation (its
  `prune_dangling` pass must not remove anything it should keep).

---

## 9. Phase 2 — The build chain (captured, not authorised)

Separate spec, separate review. Recorded here so the shape is not lost.

- `agents/foreman.md` — coverage plus crew plus sizing; same keyboard restriction as
  Architect; `dispatch` as cardinal skill.
- `agents/code-reviewer.md` — thin; mandate is conformance-to-spine (drift across many
  cheap workers), delegating generic bug-hunting to existing tooling rather than
  reinventing it.
- `agents/overseer.md` — revise toward fitness-to-intention; state explicitly that it does
  not interact with Coder.
- New skill: the as-built report format, modelled on `skills/tracer-log.md`.
- The information-flow invariant (§6) written into each affected charter.
- **Decide whether Foreman needs a second sizing dial.** Foreman's mandate ("gets the most
  out of the least") assumes it can size both model and effort per dispatch. Only `model` is
  caller-controllable: the `Agent` tool has a per-invocation `model` parameter but **no
  `effort` parameter**, and an agent with no `effort:` in frontmatter inherits the session's
  level rather than the dispatcher’s choice in the original review.
  If one dial proves insufficient, the documented route is fixed-effort variants selected by
  `subagent_type` (`coder`/`coder-high`), which partly reverses §5's argument for collapsing
  the two workers into one. Do not decide this before Foreman exists and can demonstrate the
  need.

**Why staged:** phase 1 is self-contained and immediately useful to the downstream exercise. Phase 2
adds three seats and a new document type — a genuine doctrine expansion that deserves its
own chance to be wrong. Shipped together, a bad week on the downstream exercise would not reveal which half
caused it.

---

## 10. Constraints and assumptions

- **C1.** Senate agents install to `~/.claude/agents/` as symlinks, so they are user-level.
  This matters: frontmatter hooks on *project-level* agents require workspace trust first;
  user-level agents do not. This is also why prototyping in a downstream project scope was
  rejected — the cheap-feeling path carries a trust gate the real path does not.
- **C2.** Enforcement must be mechanical. Prose-only has been empirically falsified in this
  very file.
- **C3.** Architect must retain markdown authorship. Any enforcement that blocks all writes
  is wrong.
- **C4.** The change ships to all lenses. The hook is invisible under Business, Academic and
  Personal lenses, where Architect only ever writes markdown anyway; gating it by lens
  would add a conditional in exchange for nothing.
- **C5.** Architect holds no shell (§7.1). Any requirement that assumes Architect can run
  `grep`, `find`, or `git` directly is invalid; those become `Explore` dispatches.
- **A1.** Coder is a leaf and needs no `Agent` tool.
- **A2.** Coder needs `Bash` to run tests.
- **A3.** Architect and Foreman are dispatched as peers from the human's session, not nested
  (see §7 topology note).
- **A4.** Built-in agent types can be named in the `Agent(...)` frontmatter specifier
  alongside custom ones — i.e. `Agent(coder, Explore)` is valid. The documented example
  (`Agent(worker, researcher)`) shows multiple types, but this specific combination of a
  custom and a built-in type needs confirming at implementation time. **Fallback if
  invalid:** ship a thin Senate `scout` agent (read-only: `Read`, `Grep`, `Glob`, `Bash`)
  and grant `Agent(coder, scout)` instead. Architect still gets no shell of its own.

---

## 11. Non-goals

- Changing the VS Code side (`src/.github/agents/`). Out of scope for both phases.
- Changing Sherpa, Analyst, Socrates, Archivist, or any lens.
- Changes to downstream repositories.
- Replacing existing code-review tooling with a Senate reimplementation.
- Adding a second Coder variant for cheap fan-out. The caller-side model override makes one
  Coder sufficient.

---

## 12. Open questions for Analyst

- **OQ1 — the Bash back door. Resolved 2026-09-01: close it.** Architect loses
  `Bash` outright; reconnaissance is delegated to a read-only search agent. Rationale,
  doctrinal justification, the §6 carve-out, and the residual hook coverage are in §7.1.
  Matcher inspection of shell commands was considered and rejected as an arms race. Kept
  here as a record; not an open question.
- **OQ2 — hook delivery.** Inline command in frontmatter, or a shipped script plus a new
  `deploy/claude/install.sh` step and a stable `~/.claude/hooks/` target?
- **OQ3 — writable path allowlist.** Exactly which paths may Architect write? `docs/**/*.md`
  only, or any `*.md`, or `.scratch/**` too? Deny-by-extension or allow-by-path?
- **OQ4 — as-built location.** Where do as-built reports live so Architect can find them
  without being told? (Phase 2, but the path convention should be decided alongside the
  tracer-log convention it mirrors.)
- **OQ5 — does Foreman inherit the identical hook**, or does its crew role need a different
  allowlist? (Phase 2.)

---

## 13. Style notes for the next persona

- The Senate's own doctrine applies: reference existing patterns, do not invent new
  paradigms without justification. Several things here already exist in the repo
  (Sherpa's handoff, the tracer-log format, the road metaphor at `agents/sherpa.md:54`) —
  extend them rather than parallel them.
- Never state Claude Code mechanics from memory. Every syntax claim in §7 was verified
  against the docs and cited; hold that standard.
- Keep Coder and Code-Reviewer thin on purpose. Thinness is a design decision, not an
  omission.
- **Ceremony scales with the change; the seats are not a turnstile.** The chain reads as a
  sequence but must not be built as a mandatory one. Every seat is available, none is
  compulsory: a small change may go Architect → Coder and stop. Do not add gates the work
  does not need — no artifact requires its own review cycle, its own approval step, or its
  own pull request to be legitimate. The one hard gate is the human authorising
  implementation. Everything else is a tool the dispatcher may reach for.
  *Source*: human decision, 2026-09-01 — "prd is fine in the branch.. i don't like it being
  so rigid."
- Preserve the two named formulations verbatim where charters are written — they are the
  doctrine: *"Architect holds current state, not code meaning"* and *"Architect has exactly
  one upward correspondent at any time."*

---

## 14. Phase 1 Analyst handoff

Produce numbered requirements and observable acceptance for the existing design-build role separation. Preserve a role-bound implementation leaf, read-only exploration and bounded design writes. Defer the later Foreman, Reviewer and roadmap design. The resulting [Phase 1 requirements](prd.md) retain the rationale and original acceptance structure.
