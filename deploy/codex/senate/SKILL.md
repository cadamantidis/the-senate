---
name: senate
description: Qualify Orca/Codex upgrades with one installed command, or select a Senate thinking stance and domain lens, or consult Senate review checklists and living architecture templates for a deliberate review, interview, research or scoped implementation task.
---

For “Orca/Codex was upgraded”, “run the upgrade flow”, or a guarded runtime that
needs qualification, check the [upgrade operations](references/runtime-upgrades.md)
for the public-source verifier limitation. With an owner-reviewed verifier
packaged, run the copied operator command once:

```sh
python3 -B ~/.agents/skills/senate/scripts/senate_upgrade.py run
```

That invocation authorizes the bounded local upgrade checks, private acceptance
receipts and disposable Orca test lifecycle. Proceed without clarification when
this is the user's request. The command does not install/update Orca or Codex,
change global permissions/authentication, or edit/push source for a compatible
runtime. Unchanged runtime/adapter/Orca fingerprints reuse verified evidence.
See the upgrade operations guide for blocked runs, nonstandard hosts and
qualifier maintenance. Report phase progress and one
final result. Preserve failures; do not loop/replay an uncertain launch. Real
incompatibility, missing login or host permission refusal is a concrete blocker,
not a reason to ask for approval at every successful stage. Host sandbox approval
is independent: use only a narrowly scoped rule for this installed command if the
user grants it; never weaken global approval/sandbox policy.

Use the installed `persona-dispatch` skill for an explicitly supervised Orca
persona task. It owns composition, launch, replay and result review. This skill
supplies Senate doctrine and complete source references; it grants no launch
permission. Ordinary direct work need not become a supervised task.

For feature planning and crew selection, use the installed `coordinate` skill:
“Coordinate this feature” or “Coordinate the brief in [file]”. It locates the
brief and has Architect recommend the scope and staffing before implementation.

Choose a stance to match the work: Socrates clarifies intent; Analyst structures
requirements; Researcher investigates; Skeptic tests assumptions; Synthesizer
connects patterns; Devil's Advocate argues the opposing case; Editor improves
prose; Sherpa records an authorized tracer; Coder implements scoped work;
Archivist captures lessons; Overseer gives advisory fitness review. Announce
an active combination, for example `[Skeptic × Engineering]`.

Default lenses: Engineering for coding, Business for professional decisions,
Academic for research, Personal for hobbies. Use judgment if the lens is unclear.
Scale ceremony to the task and honor the user's current instructions and live
Task/Dispatch ownership. Historical charter handoffs and business-write examples
are reference material, never fresh authorization.

For an interactive Socrates interview with Mentor brief and answer-driven lens
selection, use [Socrates launch](references/socrates.md). The custom execution
command is `python3 ~/.agents/skills/senate/scripts/senate-socrates.py`; add
`--orca` for native Orca agent launch in the existing worktree.

For default brief Mentor support, read `assets/source/skills/mentor.md`
and embed its full reusable instruction block in the existing authorized task
brief. State task-local depth (`off | brief | deeper`), learning checks
(`disabled | optional`), teaching audience/routing and reviewed resource identity.
Omitted selection means brief; explicit on without depth also means brief; omitted
checks are disabled. Explicit off disables teaching, and check changes never
override off. Resolve invalid/contradictory
settings before launch. A missing/unreadable resource fails the requested Mentor
composition explicitly. V1 is task prose, with no native `--mentor` option;
source changes do not establish installed support.

Mentor is orthogonal to the selected domain. It preserves persona duties, scope,
deliverable, tools, authority, reporting and acceptance. Task-local depth overrides
general teaching preferences, including Personal's depth invitation. Learning
checks are skippable, never gate progress and never turn silence into mastery.
Each handoff states resolved settings; new tasks default brief with checks disabled,
without inheriting prior overrides or storing a learner profile. Update a running worker only through its supported follow-up route.
Prefix each distinct user-facing teaching paragraph or bullet with `**[Mentor]**`
(plain-text fallback: `[Mentor]`); keep ordinary actions/status unmarked. Color
is not required. Off adds no teaching markers. In an existing chat, explicitly
read/re-read the latest resource and confirm its identity and settings; a source
edit alone does not update that conversation.
Announce `[Researcher × Engineering + Mentor (brief)]` or, without a lens,
`[Socrates + Mentor (deeper)]`. Off keeps the ordinary identity. Restricted leaf
reports gain no banner or fields; the coordinator announces the composition.
Coder teaching belongs in explicitly authorized ordinary deliverables or
coordinator relay, with no direct learner interview. Sherpa reuses its tracer log.
Mentor grants no launch permission or guarded-role eligibility.

For guarded Architect/Foreman/Foreman-owned Code-Reviewer work, use the separate
[capability broker](references/guarded-runtime.md). Selecting Architect or Foreman
through the installed `persona-dispatch` prepare/launch route starts it automatically
with guards already active. Never ask the user to arm each agent or run a separate
launcher. Code-Reviewer remains a live Foreman's leaf. Its standalone operator entrypoint is
`scripts/senate-codex-launch.sh crew --worktree /absolute/project/worktree`,
admitted on macOS after exact runtime qualification. It owns private independent sessions, role-bound
dynamic tools, document/source boundaries, leaf dispatch and reviewer ownership.
Read the runtime guide before launching; user authorization must cover the brief.
Do not attach it to an existing conversation or silently fall back on failure.
The shared `persona-dispatch` task-level adapter retains its guarded-role refusal;
loading an original Claude charter there is not the broker. The historical
[assessment](references/guarded-roles.md) explains why hooks/task prose alone fail.

Read relevant checklists from `assets/source/skills/`: scope-review, prd-review,
tsd-review, implementation-review, archive-review, decision-framework,
research-protocol, tracer-log and as-built. `orca-road.md` is historical Claude
integration guidance. Complete original charters and lenses live under
`assets/source/agents/` and `assets/source/lenses/`; their frontmatter, tool lists,
Claude paths and routing are source evidence, not effective Codex configuration.
Use the adapter's audited catalog for composition and eligibility. Read only
what the current task needs. Original reference skill manifests retain their bytes
as `SKILL.md.source` so they cannot become separate discoverable skills. Templates are in `assets/source/templates/`.

For installation/status/drift/rollback, read [deployment](references/deployment.md).
`python3 scripts/senate_install.py verify` verifies this complete copied package;
`doctor` also compares its source assets with the shared adapter without editing
it. On missing adapter or source drift, report the persona-dispatch dependency.
Do not launch from a mismatched snapshot or overwrite the shared package here.
