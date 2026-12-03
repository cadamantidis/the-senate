# Product Requirements Document (PRD)

## Architect Dispatch Doctrine — Phase 1: Making the Charter Executable

**Version**: 1.0
**Status**: Draft — Awaiting Approval
**Owner**: System Analyst
**Date**: 2026-09-01
**Lens**: Engineering
**Scope document**: `docs/design/the-senate/features/architect-dispatch-doctrine/scope.md`
**Next persona**: Architect (Engineering) — produces TSD/IPD from this PRD

---

## 1. Overview

Architect's charter has always forbidden it to build (`agents/architect.md:22` — *"You
don't build; you design."*; note: scope.md §1 cites this at line 24, a two-line
discrepancy — see §9 of this document). The Claude Code port made that charter
unobeyable: it deleted the `Coder` persona Architect was told to hand off to
(`agents/architect.md:98`), never gave Architect a dispatch tool, and left three files
referencing a persona that no longer existed. Architect responded by building M5 spines
with `Write`/`Edit`/`Bash` directly, spending opus-tier context on line-level code meaning
it would never need again.

This is pure repair, not new doctrine. Phase 1 (scope.md §8) issues Architect the phone
it was never given and restores the worker it was always meant to call:

1. Grant Architect scoped dispatch (`Agent(coder, Explore)`) and remove its shell.
2. Mechanically block Architect from authoring source, while preserving its markdown
   authorship.
3. Decide how the blocking hook is delivered (OQ2).
4. Restore a deliberately thin `Coder`.
5. Repair the three dangling references and the doctrine skill's workflow chain.

Two formulations from scope.md are load-bearing and are preserved verbatim wherever
quoted in this document and in any artifact it produces:

> **Architect holds current state, not code meaning.**

> **Architect has exactly one upward correspondent at any time.**

**Phase 2 is out of scope for this PRD.** Foreman, Code-Reviewer, the as-built report
skill, and the Overseer revision (scope.md §9) are a separate, not-yet-authorised
spec. Where a Phase 1 requirement below must avoid foreclosing them, that is called out
explicitly.

---

## 2. Decisions Required Before Requirements

The two open questions scope.md hands to the Analyst (§12 OQ2, OQ3) are resolved here
because the requirements in §3 depend on the answer. OQ1 is closed (scope.md §7.1 —
Architect loses `Bash`; not reopened; no requirement below assumes Architect can run
`grep`, `find`, or `git` directly, per constraint C5).

### 2.1 OQ2 — Hook delivery: **inline command in `agents/architect.md`'s `hooks:` frontmatter.**

**Decision:** the `PreToolUse` hook's logic ships as a literal command string (a YAML
block-scalar shell script) inside `architect.md`'s own `hooks:` field. No new file, no new
`deploy/claude/install.sh` step, no `~/.claude/hooks/` directory.

**Rationale:** Architect's dispatch capability and its write restriction must ship
atomically — a world where the new `tools:` line is installed but the guard script is
missing (a partial install, a forgotten new install step, someone hand-copying
`architect.md` without running an updated installer) is a world where Architect has
`Agent(coder, Explore)` and full `Write`/`Edit` and nothing stops it from writing source.
A script-based hook would need a stable absolute target (`deploy/claude/install.sh`
currently symlinks only `agents/*.md`, `lenses/*.md`, `skills/*.md`, and
`skills/senate/SKILL.md` — §8 item 3, §10), a new install step, and a guarantee that the
script path resolves correctly given that agents install as symlinks pointing back into
this repo (C1). Inline collapses all of that: the guard and the capability it guards live
in the one file that is already the unit of installation, so there is no intermediate
state where one exists without the other. The cost is a less conventional-looking script
(embedded in YAML rather than a standalone `.sh`), which is acceptable — the script is
short (a path-pattern test and a two-branch exit) and does not need independent unit
testing infrastructure. The historical review recommended packaging policy with the role to keep its scope explicit.

### 2.2 OQ3 — Writable path allowlist: **`docs/design/**/*.md`, `.scratch/**` excluded.**

**Decision:** the hook permits `Edit`/`Write`/`NotebookEdit` calls whose target path
matches `docs/design/**/*.md` (any depth under `docs/design/`) and denies every other
target by default, including markdown elsewhere in the repo (root `README.md`,
`agents/*.md`, `skills/*.md`, `docs/tracer-bullets/**`) and every non-markdown path.

**Rationale:** Architect's actual artifacts — TSD, IPD (`remaining-ipd.md`,
`current-ipd.md`), and design docs — already live under
`docs/design/<system>/features/<feature>/` by repo convention (confirmed in
`agents/architect.md`'s own Design Responsibilities section and in the Coder-side context
discovery pattern at `src/.github/agents/coder.agent.md:56-58`, which reads
`architecture/`, `llm-interface/`, `llm-guidelines/` under the same `docs/design/<system>/`
root). Scoping the allowlist to that tree is least-privilege (Security axis): it is
exactly wide enough for the artifacts Architect is chartered to produce, and no wider.
Excluding `docs/tracer-bullets/**` specifically protects Sherpa's tracer log from being
edited by a persona other than the one that owns it — `agents/sherpa.md:55`, *"Point them
to the log, don't retell it,"* implies read access, not write. `.scratch/**` is excluded
because it is a generic, disposable working area for any session or agent, not a
documented Architect artifact location; granting it by default would widen the allowlist
for a need scope.md does not demonstrate. If a real need for Architect scratch notes
surfaces later, widening one allowlist entry is a small, separately reviewable change —
not a default. Deny is the default in all cases: the hook's final branch is always deny,
and the allow rule is a single, narrow exception.

---

## 3. Requirements

Each requirement is numbered, states one unambiguous change, and states how to verify it.
"Inspection" means reading the named file and confirming the stated text or structure is
present. "Runnable check" means an action performable in a live Claude Code session.

### 3.1 `agents/architect.md` — frontmatter and prose (scope.md §8 item 1)

**FR-001.** `tools:` (currently `agents/architect.md:4`, reading `Read, Write, Edit,
Bash`) must read exactly `Agent(coder, Explore), Read, Write, Edit`.
*Verification*: inspection of `agents/architect.md:4` — confirm the literal string, and
confirm the substring `Bash` does not appear anywhere in the `tools:` line.

**FR-001a — the `Agent(coder, Explore)` type list is INERT for a subagent; a second hook is
the real closure.** *Amended during implementation, 2026-09-01.* Verified against
`sub-agents.md`: *"The `Agent(agent_type)` allowlist syntax applies only to an agent running as
the main thread with `claude --agent`. In a subagent definition, listing `Agent` in `tools` lets
that subagent spawn subagents of its own while the depth limit allows it, but any type list
inside the parentheses is ignored."* There is no validation error and no startup warning — the
parenthesised form is silently decorative in the subagent case, which is Architect's normal
case. AC-005 ("Architect can spawn Coder, and only Coder") was therefore unenforced as
originally specified: Architect could have spawned `general-purpose` and had it write the code,
routing around the whole doctrine.

The type list is nonetheless **kept**, because it is genuinely enforced when Architect runs as
the main thread via `claude --agent architect`. Stripping it would lose real enforcement in that
case and gain nothing.

The subagent case is closed by a **second `PreToolUse` entry with `matcher: "Agent"`**, in
Architect's own frontmatter (agent-scoped by construction), reading `tool_input.subagent_type`
and exiting 0 only for `coder` or `Explore`. FR-016a's constraints apply identically: builtins
only, deny-unless-positively-allowed, so a call with no `subagent_type` or an unparseable
payload denies.

Rejected alternatives, for the record: `permissions.deny: ["Agent(general-purpose)"]` works but
is **session-wide on the target name** — permission rules match the parameters of the call, never
who is making it, so it would ban that type for every agent and the main session too. Omitting
`Agent` from `tools:` is all-or-nothing. `disallowedTools` documents exact tool names only, never
`Agent(type)`. `SubagentStart` cannot block creation. The frontmatter hook is the only mechanism
that is both agent-scoped and type-specific.

*Verification (runnable)*: pipe `Agent` tool payloads into the command — `subagent_type` of
`coder` or `Explore` exits 0; `general-purpose`, `fork`, `architect`, `claude`, a `coder`-prefixed
impostor, a payload whose prompt merely mentions Coder, a payload with no `subagent_type`, and
empty stdin all exit 2.

**FR-002.** `model: opus` and `effort: high` (currently lines 5–6) are unchanged.
*Verification*: inspection — both lines present, unmodified.

**FR-003.** `agents/architect.md`'s frontmatter must add a `hooks:` block containing a
`PreToolUse` entry with `matcher: "Edit|Write|NotebookEdit"` (scope.md §7.1 residual
coverage — a notebook is source, so `NotebookEdit` is included even though Architect is
not separately granted that tool name in `tools:`).
*Verification*: inspection — a `hooks:` key exists in the frontmatter block (between the
opening and closing `---`), with a `PreToolUse` entry whose `matcher` value is exactly
`"Edit|Write|NotebookEdit"`.

**FR-004.** The hook's command, given the `tool_input.file_path` of the call, must allow
the call when the path matches `docs/design/**/*.md` (§2.2) and deny it otherwise, in
both cases regardless of whether the call arrived via `Edit`, `Write`, or `NotebookEdit`.
*Verification (runnable check)*: with Architect active, (a) an `Edit` or `Write` targeting
a path under `docs/design/<any-system>/**/*.md` succeeds; (b) an `Edit` or `Write`
targeting any path outside that pattern — including another markdown file such as
`README.md` or `agents/coder.md`, and including any non-`.md` file — is denied.

**FR-005.** The deny path's reason (the `permissionDecisionReason` string, or the stderr
text if exit-code-2 form is used — see FR-014) must state that Architect does not author
source directly and must name `Coder` and the dispatch call form (`Agent(coder, ...)`)
explicitly, so the correction is actionable without the model re-reading its own charter.
*Verification*: inspection of the hook command text for the literal substrings `Coder`
and `Agent(coder`; runnable check — trigger a denial and confirm the surfaced reason
contains both.

**FR-006.** The Purpose section (currently `agents/architect.md:22`, *"You don't build;
you design."*) must be sharpened into an explicit dispatch instruction: Architect does
not write source itself; when implementation is needed it dispatches
`Agent(coder, <brief>)`, retaining ownership of intent and sequence while losing
authorship of the artifact (scope.md §4, "Therefore: Architect retains *ownership* of the
build and loses *authorship* of it.").
*Verification*: inspection — the sentence at (or replacing) line 22 no longer reads as a
bare prohibition; it names `Coder` and the `Agent` dispatch mechanism.

**FR-007.** The same section (or an adjacent one) must state that codebase reconnaissance
is delegated to `Explore` rather than performed directly by Architect — i.e. Architect
asks a question about the codebase and receives an answer, rather than holding the search
itself (scope.md §7.1 "Compensation").
*Verification*: inspection — a sentence naming `Explore` as the reconnaissance path exists
in `agents/architect.md`.

**FR-008.** `agents/architect.md` must state, verbatim, both doctrine formulations:
*"Architect holds current state, not code meaning"* and *"Architect has exactly one
upward correspondent at any time."* The second must be immediately qualified with the
Explore carve-out (scope.md §7.1): a reconnaissance agent is not an upward correspondent
because it reports what exists (map material), not what was built; Coder remains unable
to report to Architect as an upward correspondent under any circumstances (see FR-013 for
the one exception this creates in practice, and §9 of this document for the tension that
exception surfaces).
*Verification*: inspection — both sentences appear verbatim (quotation marks may be
formatting, not part of the matched text), and the qualifying sentence about Explore
appears adjacent to the second.

**FR-009.** The handoff step at `agents/architect.md:98` ("Identify the appropriate next
persona (Coder for Engineering, or domain equivalent)") must be updated to reflect that,
for Engineering, Architect dispatches Coder directly via `Agent(coder, ...)` rather than
merely identifying it as a next persona for the human to invoke separately.
*Verification*: inspection of line 98 (or its replacement) — the Engineering case
describes a direct dispatch, not an identification-only handoff; the domain-equivalent
language for other lenses is preserved unchanged (non-Engineering lenses are out of scope
per constraint C4 — Architect only ever writes markdown there, so the hook is inert and
no dispatch verb applies).

### 3.2 New `agents/coder.md` (scope.md §8 item 2)

**FR-010.** A new file `agents/coder.md` must exist with `tools: Read, Write, Edit, Bash`
(A2 — Coder needs `Bash` to run tests) and no `Agent` tool (A1 — Coder is a leaf node and
never dispatches further).
*Verification*: inspection — the file exists; its `tools:` line contains `Read`, `Write`,
`Edit`, `Bash` and does not contain `Agent`.

**FR-011.** `agents/coder.md`'s frontmatter must omit both `model:` and `effort:` (every
other agent in `agents/*.md` pins both). The two omissions are NOT equivalent, and the
requirement is written knowing the difference:

- **`model:` omitted → genuinely caller-controlled.** The `Agent` tool accepts a
  per-invocation `model` parameter with a documented resolution order, so sizing judgment
  really does live at the call site (scope.md §5). Architect dispatches Coder at a careful
  tier for spine work; Foreman, once it exists, dispatches it at the cheapest tier that
  holds.
- **`effort:` omitted → inherits the session's effort level.** Verified: `effort` is a real,
  current frontmatter field (`low`/`medium`/`high`/`xhigh`/`max`, support varying by model),
  and omitting it is supported, with a documented default of "inherits from session." But
  **there is no per-invocation `effort` parameter on the `Agent` tool** — no documented way
  for a dispatcher to vary a subagent's effort per call. Effort is fixed at definition time
  or inherited from the session; it is not a dial the caller can turn.

Omission is therefore still correct — it leaves Coder unpinned rather than freezing it at
one persona author's guess — but it must not be described as caller-selected effort. Phase 1
ships one dial (model), not two.

*Verification*: inspection — `agents/coder.md`'s frontmatter contains neither a `model:` nor
an `effort:` key.
*Source*: human decision, 2026-09-01, that effort should not be pinned; mechanics verified
against `sub-agents.md` and `model-config.md` (historical runtime documentation).
*Consequence for Phase 2*: "Foreman defines effort when present" is **not expressible** with
current mechanics. If the second dial proves necessary, the documented options are
fixed-effort agent variants selected by `subagent_type` (e.g. `coder`/`coder-high`), or
accepting session-level inheritance. Deferred — Foreman does not exist in Phase 1, so
nothing here blocks it.

**FR-012.** `agents/coder.md` must carry TDD discipline as an explicit instruction: write
a failing test, implement to pass it, refactor.
*Verification*: inspection — the persona body states the red-green-refactor sequence (or
equivalent explicit TDD instruction) as a required practice, not an optional suggestion.

**FR-013.** `agents/coder.md` must define a required return field — the last thing Coder
reports back to whatever dispatched it — naming where the design (the brief it was given)
fought it. This field is bounded: it is a short, map-shaped note (friction against a
specified contract), never a diff, a line-level narrative, or a walkthrough of the code
produced.
*Verification*: inspection — the persona's Workflow or output-format section names a
required "friction" or equivalent field, and states or implies a bound on its content
(e.g. "1–3 bullets," "no code, no diffs").

**FR-013a.** `agents/coder.md` must permit Coder to ask its dispatcher a clarifying
question before or during implementation, and must state that the question goes to its
direct dispatcher only — Architect when no Foreman exists, Foreman the moment one does.
The payload bound in FR-013 applies equally to questions: a question about intent, scope,
or a contract is map-shaped and permitted; quoting or pasting code up the chain is not.
*Verification*: inspection — the persona body states that clarifying questions are
permitted, names the direct dispatcher as their only recipient, and does not instruct Coder
to proceed on an assumption when a brief is ambiguous.
*Source*: human decision, 2026-09-01 — "coder can ask clarifying questions if no foreman is
present." Resolves the §9 tension recorded below.

*Amended during implementation, 2026-09-01 — conflict with FR-014.* This requirement's own
prose names Foreman to explain the rule, but FR-014 forbids `agents/coder.md` from
referencing any Phase 2 seat by name, and FR-019 forbids referencing a persona with no
corresponding file. Implementing FR-013a literally would break both. The rule must therefore
be stated **generically**: name the *direct dispatcher* as the sole recipient and state that a
question travels exactly one hop upward whatever the chain above becomes, so the instruction
stays correct when Foreman arrives without naming it now. FR-014's grep check is the binding
constraint; this clause is the explanation, not the text to copy.

**FR-014.** `agents/coder.md` must not include a handoff step to Overseer, Code-Reviewer,
or Foreman, and must not reference any Phase 2 seat by name. In Phase 1, Coder's return
value goes directly back to whichever agent dispatched it (Architect, in the small path);
there is no intermediate seat yet to route through.
*Verification*: inspection — no occurrence of `Overseer`, `Code-Reviewer`, or `Foreman` in
`agents/coder.md`.

### 3.3 Hook delivery mechanics (scope.md §8 item 3 — resolves OQ2, §2.1 above)

**FR-015.** The `PreToolUse` hook's command must be a literal command string embedded in
`agents/architect.md`'s frontmatter (a YAML block scalar), not a reference to an external
script file.
*Verification*: inspection — the `command:` field under `agents/architect.md`'s
`hooks.PreToolUse[].hooks[]` entry contains inline shell text, not a bare path to a file
outside `agents/architect.md` itself.

**FR-016.** The hook signals denial using one of the two documented mechanisms (exit code
2 with the reason on stderr, or exit 0 with a JSON
`{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny",...}}`
payload on stdout) and signals allow with a clean exit.
*Verification*: inspection of the hook command text for one of the two forms; runnable
check per FR-004.

**FR-017.** `deploy/claude/install.sh` requires no modification to deliver this hook —
the existing agent-symlinking loop (`for agent in "$REPO_DIR/agents/"*.md`) already
installs `agents/architect.md` (hook included) and the new `agents/coder.md` without any
new step.
*Verification*: inspection — no diff to `deploy/claude/install.sh` is required by this
PRD; a diff of the file before and after implementing §3.1–3.2 is empty.

**FR-016a.** Fail closed when execution dependencies or required payload fields are unavailable. Match the actual validated target and deny all other paths. Verify allow, deny and malformed-input behavior with isolated fixtures.

**FR-017a.** Use a role-scoped policy with verified positive and negative coverage. The declarative approach reviewed at the time did not establish the required behavior.

### 3.4 Dangling reference repair (scope.md §8 item 4)

**FR-018.** Once `agents/coder.md` exists (FR-010), the three references scope.md
identifies as dangling — `agents/architect.md:15` ("before handing off to Coder"),
`skills/tsd-review.md:10` ("**To**: Coder (ground level)"), and
`skills/implementation-review.md:9` ("**From**: Coder (ground level)") — already name a
persona that exists again. No textual edit to these three lines is required by this
requirement; it exists to make the "no longer dangling" state an explicit, checked
outcome rather than an assumed side effect.
*Verification*: inspection — with `agents/coder.md` present, confirm each of the three
cited lines is unchanged from its current text and now refers to an existing file
(`agents/coder.md`).

**FR-019.** A repository-wide search of `agents/*.md` and `skills/*.md` for the string
`Coder` must find zero references that fail to resolve once `agents/coder.md` exists, and
zero references anywhere in those two directories to any other persona name that does not
correspond to a file in `agents/*.md`.
*Verification (runnable check)*: `grep -rn "Coder" agents/ skills/` and confirm every hit
refers to the now-existing `Coder`; additionally, confirm no hit references a persona
absent from `agents/*.md` (this generalizes acceptance criterion "No Senate skill or agent
references a persona that does not exist" beyond the three named spots).

### 3.5 Doctrine chain repair — `skills/senate/SKILL.md` (scope.md §8 item 5)

**FR-020.** The workflow list at `skills/senate/SKILL.md:36-40` (currently: 1. Socrates,
2. Analyst, 3. Architect, 4. Archivist, 5. Overseer gates each transition) must insert an
implementation station between Architect and Archivist, naming Coder and stating that
Architect dispatches to it rather than building itself.
*Verification*: inspection — the numbered list contains a step naming `Coder` positioned
between the step naming `Architect` and the step naming `Archivist`; the step's wording
states dispatch (not direct construction by Architect).

**FR-021.** The section header at `skills/senate/SKILL.md:33`
("### Workflow agents (Socrates → Analyst → Architect → Archivist, gated by Overseer)")
must be updated to include Coder in the arrow chain, consistent with FR-020.
*Verification*: inspection — the header's arrow chain reads
`Socrates → Analyst → Architect → Coder → Archivist` (or equivalent ordering that places
Coder between Architect and Archivist), with "gated by Overseer" preserved.

**FR-022.** `skills/senate/SKILL.md` must not introduce Foreman, Code-Reviewer, or an
Overseer revision (Phase 2, scope.md §9) into the workflow chain or anywhere else in the
file.
*Verification*: inspection — no occurrence of `Foreman` or `Code-Reviewer` in
`skills/senate/SKILL.md`.

---

## 4. Pre-Implementation Check (A4 — not resolved here)

**PC-001.** Before implementing FR-001, confirm against current Claude Code documentation
whether `Agent(coder, Explore)` is valid `tools:` frontmatter syntax — specifically,
whether a custom agent type (`coder`) and a built-in agent type (`Explore`) may be named
together in one `Agent(...)` specifier. The historical review documented multiple custom types, while this specific
custom-plus-built-in combination is flagged in scope.md (A4) as needing implementation-
time confirmation, not settled by that reference.
*Fallback if invalid* (scope.md A4): ship a thin `agents/scout.md` — read-only
(`Read`, `Grep`, `Glob`, `Bash`) — and grant `Agent(coder, scout)` in FR-001 instead of
`Agent(coder, Explore)`. Architect still ends up with no shell of its own either way; only
the reconnaissance agent's name and origin (built-in vs. Senate-authored) change.
*Verification*: this check must be performed and its outcome recorded (which form of
FR-001 was implemented, and why) before FR-001 is marked complete. This PRD does not
assert an answer to A4 and does not treat FR-001 as satisfied until the check is done.

---

## 5. Acceptance Criteria Traceability

The eight bullets in scope.md §8 ("Phase 1 acceptance criteria") map to the requirements
above as follows. Phase 1 is complete only when all eight pass.

**AC-001.** Architect attempting to write a source file is denied, with a reason naming
Coder and the dispatch path. → FR-004, FR-005.

**AC-002.** Architect has no shell: `Bash` is absent from its `tools:`, so shell-mediated
writes (`cat >`, `sed -i`, heredocs) are impossible rather than merely discouraged. →
FR-001.

**AC-003.** Architect can obtain codebase reconnaissance by dispatching `Explore`, without
holding the search itself. → FR-001, FR-007, PC-001.

**AC-004.** Architect can still create and edit its own markdown artifacts without
friction. → FR-004 (allow branch), §2.2.

**AC-005.** Architect can spawn Coder, and only Coder. → FR-001 (the `Agent(...)`
specifier names only `coder` and the reconnaissance agent — no other subagent type is
addressable).

**AC-006.** Coder can be dispatched at different model tiers by the caller. → FR-011.

**AC-007.** No Senate skill or agent references a persona that does not exist. → FR-018,
FR-019, FR-020, FR-021.

**AC-008.** `deploy/claude/install.sh` installs cleanly onto an existing installation (its
`prune_dangling` pass must not remove anything it should keep). → FR-017 (no change to
the script); runnable check — run `deploy/claude/install.sh` twice in succession against
an existing installation containing the old `architect.md` (pre-Phase-1) and confirm (a)
the new `architect.md` and `coder.md` symlink in cleanly, (b) `prune_dangling` removes no
symlink whose target still exists, and (c) no error is raised by the script's
`set -euo pipefail`.

---

## 6. Dependencies & Assumptions

Carried forward from scope.md §10, restated with this PRD's requirements in mind:

- **C1.** Senate agents install to `~/.claude/agents/` as symlinks (user-level), so
  frontmatter hooks run without a workspace-trust gate. This is why the OQ2 decision (§2.1)
  is safe to make without a project-trust caveat.
- **C2.** Enforcement must be mechanical (FR-003, FR-004, FR-016). Prose alone
  (FR-006–FR-009) is necessary but not sufficient and must not be treated as satisfying
  AC-001 by itself.
- **C3.** Architect must retain markdown authorship (FR-004 allow branch, §2.2). No
  requirement in this PRD blocks all writes.
- **C4.** The change ships to all lenses; the hook is inert under Business, Academic, and
  Personal lenses because Architect only writes markdown there anyway (no lens-conditional
  logic is required by any FR above).
- **C5.** Architect holds no shell (FR-001). No requirement above assumes Architect can run
  `grep`, `find`, or `git` directly.
- **A1.** Coder is a leaf and needs no `Agent` tool (FR-010).
- **A2.** Coder needs `Bash` to run tests (FR-010).
- **A3.** Architect and Foreman are dispatched as peers from the human's session, not
  nested (Phase 2 concern; no FR in this PRD models Foreman, but FR-001's `Agent(...)`
  specifier is scoped narrowly enough that adding a peer dispatch path later does not
  require revisiting it).
- **A4.** See §4, PC-001 — explicitly not resolved by this PRD; carried as a
  pre-implementation gate with a stated fallback.

---

## 7. Non-Goals / Out of Scope

- Everything in scope.md §9 (Phase 2): `agents/foreman.md`, `agents/code-reviewer.md`, the
  Overseer revision, and the as-built report skill. None of these may appear as a
  requirement or be named as a workflow step by any FR above (see FR-014, FR-022).
- The VS Code side (`src/.github/agents/`). `src/.github/agents/coder.agent.md` is read-
  only reference material for FR-010–FR-014, not a file this PRD's requirements touch.
- Changes to downstream repositories.
- Replacing existing code-review tooling with a Senate reimplementation.
- A second Coder variant for cheap fan-out (the caller-side model override in FR-011
  makes one Coder sufficient — A2/§5).
- OQ4 (as-built location) and OQ5 (whether Foreman inherits the identical hook) — both
  Phase 2 questions, deferred per the handoff brief (scope.md §14).

---

## 8. Success Metrics

- **Enforcement holds under adversarial test**: a session actively trying to get
  Architect to write a `.ts`/`.py`/`.sh` file — via `Write`, via `Edit` or through another execution surface — fails every time (AC-001, AC-002).
- **No regression in markdown authorship**: Architect can produce a TSD and an IPD under
  `docs/design/<system>/features/<feature>/` in one session with zero denied writes
  (AC-004).
- **Dispatch is exercised, not just granted**: at least one real TSD-to-implementation
  cycle in a downstream validation fixture routes through `Agent(coder, ...)` rather than direct
  Architect edits, with a friction report returned (FR-013).
- **Zero dangling references**: the `grep` in FR-019 returns zero unresolved hits at ship
  time.

---

## 9. Notes for the Next Persona

- **Citation discrepancy (non-blocking).** Scope.md §1 cites *"You don't build; you
  design."* at `agents/architect.md:24`. Direct inspection places it at line 22 (confirmed
  via `grep -n`). FR-006 cites the corrected line number. This does not change any
  requirement's meaning, only its file-position citation.
- **§6 tension — RESOLVED by the human, 2026-09-01.** The Analyst correctly identified
  that scope.md §6's "Architect never receives information from Coder" is unsatisfiable in
  Phase 1: with no Code-Reviewer or Overseer built yet, Architect dispatches Coder directly
  and the `Agent` tool returns the callee's output to the caller by construction. The
  resolution restates the invariant in two clauses (now written into scope.md §6):
  **cardinality** — exactly one upward correspondent, being whichever seat sits directly
  below Architect in the chain that actually exists (Coder in Phase 1, Overseer once built,
  Foreman when large); and **payload** — map-shaped content only, never code meaning. The
  human additionally ruled that clarifying questions flow upward the same single hop, which
  is captured as FR-013a. Coder speaking to Architect in Phase 1 is therefore not an
  exception to the invariant; it is the invariant naming the only seat that exists.
- **FR-011's `effort:` omission — RESOLVED, with a correction.** The human confirmed effort
  should not be pinned. Verification then showed the reasoning behind it does not hold:
  unlike `model:`, effort has no per-invocation override on the `Agent` tool, so omitting it
  means "inherits from session," not "chosen by the dispatcher." FR-011 now states both
  behaviours accurately and records the Phase 2 consequence: per-dispatch effort control
  requires fixed-effort agent variants, not an unpinned field.
