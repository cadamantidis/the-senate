# Mentor teaching support — design

Status: source V1 delivered; brief Mentor default and owned local package/global
instruction activation completed on 2026-10-14, as recorded in acceptance.
Last updated: 2026-10-14. Target: Senate source checkout.

## Purpose and retained requirements

Provide reusable, explicitly selected teaching support while a Senate persona completes its existing task through its existing domain lens. The user asked for an Analyst review and then an Architect and build team. After reading the Architect's delivered design and plan, the coordinator assigned the bounded Senate V1 to one Coder in this existing worktree. That scope decision authorizes source implementation, not formal user design approval, final acceptance, installation, deployment, merge, external messages or business writes. The coordinator owns review, runtime-trial decisions and Git commit/push. See [acceptance.md](acceptance.md) for precise Architect transport/task classification and implementation evidence.

The motivating case is a beginner learning hands-on electronics and foosball hardware. Desired qualities are patience, curiosity, first-principles explanation, measurement before assumptions and connecting observations to broader ideas. These are general teaching behaviors, not an imitation of a named person. Biographical claims and anecdotes are unnecessary to the implementation. Hardware expertise must be supplied independently; Mentor does not establish electrical competence. This feature supplies no electrical instructions.

Stakeholders: the learner, user-facing coordinator, persona workers, Senate resource/package owner and the separately scoped shared adapter adapter owner. The first useful version is a reusable passive resource plus activation doctrine and explicit task-brief examples. It needs no new persona, fifth domain lens, curriculum engine, automatic learner memory, runtime permissions or guarded-role expansion.

| ID | Requirement | Observable acceptance |
| --- | --- | --- |
| M1 | Default brief; off/brief/deeper | Omitted selection or explicit on without depth selects brief; explicit off stops teaching additions. |
| M2 | Preserve persona and domain | Socrates clarifies scope, Researcher cites and challenges, Coder implements only assigned work; the selected domain remains unchanged. |
| M3 | Preserve authority | Reporting destination, approved deliverables, permission boundaries, lifecycle report format and success checks are identical with Mentor on/off. |
| M4 | Teach through the task | A meaningful step connects a concept, optional prediction, observation or result, and transfer; next action or completed progress remains visible. Full loops are not required every turn. |
| M5 | Control depth and questions | Brief offers one concept and a short causal explanation; deeper offers worked reasoning or a second case. Ask at most one learning question at a time, without pausing independent authorized work. |
| M6 | Learning checks optional | Declining, skipping or not answering a learning check leaves task progress and acceptance unchanged; silence is not mastery. |
| M7 | Evidence distinctions | User reports, actual observations/tool results, documented specifications, inference/assumptions and unknowns remain distinguishable. Never claim an unobserved bench measurement. |
| M8 | Respectful tone | Practical adult-to-adult language, terms defined when first needed, unexpected results treated as evidence; no impersonation, invented biography or compulsory praise. |
| M9 | Scoped preference carry-forward | Each handoff explicitly states depth/check settings; a new task resets to brief/disabled, without inheriting prior overrides. No learner profile is stored. |
| M10 | Honest capability claims | Documentation distinguishes brief-based support from a future native option, and package integrity from learning/live launch acceptance. |
| M11 | Visible teaching lines | Each distinct added teaching paragraph/bullet starts with `**[Mentor]**` or plain `[Mentor]`; ordinary actions/status stay unmarked, off has no markers, and restricted reports retain their format. No color capability is assumed. |

Task completion is evidence of task success only. With the learner's agreement, useful learning signals are explaining a causal relationship, predicting a changed case, choosing a discriminating measurement or primary source, and transferring an idea to a second case. No automatic scoring, persistence or learning-success gate is introduced.

## Current behavior and evidence

Before V1, `README.md` and `skills/senate/SKILL.md` defined personas as reasoning roles, four domain lenses and passive reference documents, composing persona + lens + task and announcing `[Persona × Lens]`. Personal already valued learning/depth; Engineering was software oriented. V1 adds the canonical passive `skills/mentor.md`, source/Codex doctrine and explicit brief examples. No native Mentor option is implemented or installed support established by this source build.

`docs/deploy.md` establishes Senate ownership of source doctrine/resources and its copied Codex package; the shared adapter owns persona-dispatch composition/catalog/global integration. Its audited source snapshot is separate: installing Senate does not refresh it. Doctor detects alignment/drift and never licenses editing shared hashes to force a match. `docs/design/codex-guarded-roles/runtime.md` describes separate role-bound brokers; ordinary dispatch retains guarded-role refusals, and source changes are distinct from installed acceptance. Guarded-runtime installation has its own verification record and is independent of the Mentor resource.

The retained Analyst review described an installed adapter with one optional domain-lens slot and four catalog lenses. That is historical advisory evidence, not a fresh inspection or native Mentor acceptance in this task. No external repository is inspected. This document retains essential requirements; builds need not depend on the scratch review or personal background.

## Proposed composition and boundaries

```mermaid
flowchart TD
    U[User: authorized task and optional Mentor override] --> C[Coordinator: resolve task-local settings]
    R[Senate passive Mentor resource] --> C
    P[Existing persona charter] --> B[Authorized task brief]
    L[Existing domain lens] --> B
    C --> B
    B --> W[Existing permitted worker route]
    W --> D[Persona deliverable through existing reporting route]
    D --> C
    C --> T[User-facing task progress and optional teaching]
    A[Future composition adapter] -. separate scoped integration .-> B
```

Mentor changes explanation and practice, not tools, authority or domain selection. Logical composition is persona + optional domain + optional Mentor + task. Authority is independent of prompt ordering: host policy/role guards and actual user authorization govern; persona duties and routing remain intact; domain evaluation criteria apply; Mentor adds optional teaching within those limits. A task-local depth choice overrides general teaching preferences, including Personal's deep-dive invitation; it cannot override a role contract. A conflicting teaching request is omitted with a concise explanation through the existing route.

Visible identity when enabled: `[Researcher × Engineering + Mentor (brief)]`, or `[Socrates + Mentor (deeper)]` without a domain. Off uses the existing identity. A leaf whose output contract forbids an added banner does not append one to its lifecycle report; the coordinator announces the composition in the user-facing launch/status instead.

User-requested follow-up, 2026-10-12: prefix each distinct teaching paragraph or
bullet with `**[Mentor]**`, falling back to literal `[Mentor]` in plain text.
Separate ordinary task actions/status from added teaching; a composition banner
alone does not identify those lines. Color is renderer-dependent and is not
required. Restricted leaf reports remain unchanged; the coordinator labels
authorized teaching it relays. Existing chats explicitly read/re-read the latest
resource and confirm identity/settings; editing the source does not itself
update a conversation. The README retains the activation prompt.

### V1 interface: explicit prose, not a new launch API

Coordinator reads `skills/mentor.md` from the reviewed source or `assets/source/skills/mentor.md` in the copied package, and includes its instruction block in the existing authorized task brief. A path alone is insufficient when a worker cannot read it. No `--mentor` option or new adapter field is claimed for V1.

A brief carries these explicit task-local values as prose:

- Mentor depth: `off | brief | deeper`; omitted or explicit on without a depth means brief; explicit off disables teaching.
- Learning checks: `disabled | optional`; omitted means disabled. Optional permits invitations, never mandatory answers.
- Teaching audience/routing: user-facing coordinator, or an explicitly authorized explanation inside a worker's normal deliverable.
- Resource identity: reviewed resource path/revision, with embedded text matching that resource; this is traceability, not a model-enforced integrity guarantee.

The complete reusable block lives in `skills/mentor.md`. [Acceptance](acceptance.md) retains a complete synthetic composed brief with the actual embedded block, resolved settings and an unchanged harmless task. A header or placeholder alone is not a composed launch; no runtime trial was launched by this build.

Latest explicit user depth/check change applies immediately in the active user-facing session. A running worker is updated only through its existing supported follow-up route; otherwise revise the next brief and do not claim mid-turn synchronization. Handoffs do not silently inherit preferences. Invalid/contradictory depth is resolved before launch by the coordinator, using brief for omitted selection while preserving explicit off. Missing/unreadable resource fails the requested Mentor composition explicitly, without claiming Mentor enabled or silently substituting another lens.

### Teaching loop and role routing

1. Connect the immediate goal to one relevant concept and explain why the next step follows.
2. Invite a prediction only if checks are optional and it helps; offer a skip and keep authorized task progress moving.
3. Compare with actual tool results, documented evidence or a clearly attributed user observation. If unavailable, label the outcome unknown or the example hypothetical.
4. Offer a small transfer case when useful, not on every turn. Adjust depth promptly.

| Role | Example teaching addition | Boundary |
| --- | --- | --- |
| Socrates | Explain why understanding a mechanism and building an artifact need different success criteria; optionally invite the learner to classify another goal. | Remains an interview; no implementation. |
| Researcher | Explain why a product label is weaker evidence than a relevant primary specification; show how a second claim would be checked. | Keeps adversarial inquiry and citations; does not invent verification. |
| Coder | In an authorized explanation within its normal deliverable, explain why input validation rejects malformed data and how another case differs. | No direct learner interview, exercise files, extra writes or altered dispatcher/lifecycle report; coordinator can relay teaching. |
| Sherpa | Tie an existing tracer step to a concept and compare the result with the expected outcome. | Reuses the tracer loop and log; no second curriculum or quiz gate. |

Mentor may be applied as task prose only along an already authorized route. It does not make guarded roles eligible in ordinary dispatch or change broker capability sets. Reviewers still report exclusively to their owner. Hardware examples in resources remain conceptual/source-evaluation examples; future actionable electrical work requires its own domain expertise, verified setup, safety constraints and authorization.

## Components, dependencies and failure modes

| Component / owner | Depends on | Downstream / breakage and response |
| --- | --- | --- |
| Passive `skills/mentor.md` / Senate | Requirements M1–M11 and role contracts | Doctrine and briefs consume it; contradictory instruction risks role drift. Review routed examples, omit conflicting teaching, keep authority unchanged. |
| Source and Codex doctrine / Senate | Existing resource-reading/composition conventions | Readers need correct installed/source paths; stale package fails to supply the resource. Report missing support and use a reviewed brief only when its full resource text is available. |
| Copied package / Senate | Installer enumeration, receipts and source snapshot | New flat resource is included without an installer change. The isolated fixture verifies exact bytes and compatibility with no shared Mentor entry. Doctor compares existing audited entries, so adding the passive reference does not itself require a refresh; named drift still belongs to the shared owner. Do not weaken integrity rules. |
| Brief composition / coordinator | Default brief or explicit override, accessible reviewed resource, authorized route | Omitted settings default brief/disabled; leaf cannot question learner directly. Coordinator relays allowed explanations without expanding leaf scope. |
| Optional native composition / the shared adapter | Separately reviewed API, catalog/provenance/replay and snapshot refresh | Partial adapter/package rollout must reject Mentor selection explicitly; old launches remain unchanged. No automatic guarded fallback. |

No new learner database or persistent data model is introduced. Existing artifacts and archived launches are unchanged. V1 scales by reusing a small bounded block; deeper explanations are task-local, not accumulated transcripts. Package update/rollback uses existing receipts/backups. No new monitoring service: review example transcripts and existing task/check evidence, with optional learner feedback. Do not record feedback or biography unless separately authorized.

## Future built-in composition: separately scoped owner contract

This is a proposed semantic API; exact implementation symbols and CLI spelling must be chosen by the adapter owner after inspecting its own repository.

Prepare input: optional `mentor: {depth: "off"|"brief"|"deeper", checks: "disabled"|"optional"}` orthogonal to the existing single domain lens. Missing input normalizes to brief/disabled. User-facing on shorthand normalizes to brief. Reject invalid enums/unknown fields rather than guessing. Preserve explicit off.

For enabled composition, resolve the audited Senate Mentor resource from the adapter-owned snapshot; retain its relative source identity and content digest in the prepared launch plan. Compose the resolved resource with the charter/domain/task through the existing authorized path. Record normalized settings, resource digest and effective composed-input identity in catalog/plan/provenance/replay as appropriate; do not store learner progress. Replay reproduces the original resolved block/settings or refuses a missing/mismatched snapshot; it must not silently use the latest block. Absent Mentor input uses default brief/disabled while preserving persona duties and eligible roles.

Acceptance for that owner: omitted launches use brief/disabled; explicit off suppresses teaching; brief/deeper coexist with every existing domain choice; invalid values, missing resources and snapshot mismatch fail clearly; catalog regeneration preserves source auditing and role eligibility; replay reproduces exact normalized teaching input; leaf reporting, toolsets, broker refusal and lifecycle attribution are unchanged. Mocked adapter tests plus an authorized bounded launch prove composition separately from learning quality. Any guarded integration must travel through the existing broker-supported route, with no runtime/policy edits in this feature. A new global preference or standalone CLI switch is optional future work, not a dependency of V1.

## Rollout and review disposition

First ship source resource/doctrine and package coverage; then trial explicit briefs with Socrates/Researcher and coordinator-mediated Coder explanations. Installed-package availability requires a separately authorized reviewed plan/apply/verify/doctor operation; source completion does not imply installed support. Native adapter work is deferred and independently released. Roll back through existing package backup procedures; remove Mentor blocks from future briefs. Existing persona/lens users remain unchanged.

Scope and TSD self-review: problem, stakeholders, measurable acceptance, constraints/non-goals, diagram, components, interfaces, task-local model, dependencies, failure recovery and permission/privacy considerations are covered. The companion implementation plan supplies exact file ownership and verification gates. This is an Architect self-review, not coordinator approval or independent implementation acceptance.

Material decisions: coordinator reviewed the delivered V1 scope and selected one Coder for the bounded implementation. Independent advisory review and coordinator source review are now complete, with no blocking findings; the optional hypothetical causal example was incorporated. The coordinator accepts source V1 for commit/push subject to final checks, as retained in [review.md](review.md). This is not formal human design approval or guarded task-contract success. Runtime behavior, learner outcomes and installation remain pending; runtime-trial decisions and Git delivery remain coordinator-owned. Native composition, global preference UX and hardware specialization are deferred; those require separately scoped owners and do not enlarge V1.

## 2026-10-14 default and wrap-up decision

the operator reported liking Mentor and requested wrap-up and default enablement. This
latest decision supersedes V1's opt-in/off-by-default policy, not its role or
evidence boundaries. New tasks use brief teaching and disabled learning checks;
explicit task-local off/deeper/check choices override the defaults. The **[Mentor]**
marker remains required on added teaching paragraphs/bullets. Teaching stays
useful and brief rather than forcing an explanation every turn.

Senate owns the canonical resource, doctrine and copied package. The scoped
the adapter owner carries the minimal global personal-workflow instruction
that reads that installed resource for ordinary user-facing chats. Global
instruction activation must follow verified installed resource availability;
source doctrine alone does not make all ordinary chats load a skill. Neither
owner changes native persona-dispatch APIs or guarded role contracts. Current
user authorization covers this bounded local default activation and commit/push;
there is no merge, runtime/core upgrade, firmware action or worktree deletion.

Existing conversations explicitly refresh from the installed resource; no hot
reload is inferred. User feedback is attributed acceptance feedback, not a
controlled runtime comparison or demonstrated learning outcome. Release checks,
owned package verification/doctor, backups and exact remaining limits are
retained in acceptance. The installation cutover may use this clean committed
worktree with a complete copied plan and backup; it does not require moving the
user's existing worktree or changing the primary checkout.
