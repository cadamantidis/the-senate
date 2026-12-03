# Tracer Log

A during-execution record of the first hand-run happy path through a new workflow or
integration. Written by Sherpa (or anyone walking a tracer bullet), read by Architect, the
implementer, and Archivist. It is the bridge between "we did it once by hand" and "the
build reproduces it every time".

## Why it exists

A tracer bullet proves the path is real; the log makes the proof reusable. Without it the
build team re-derives every API shape, id, and quirk — or worse, automates an imagined end
state. The log's *End state* section is the acceptance fixture for the automation.

## Location and lifecycle

- `docs/tracer-bullets/<YYYY-MM-DD>-<case>.md` in the repo that will own the automation.
- Save after every leg so the record can be recovered. Put raw evidence in a private
  record appropriate to its data and audience. Commit only fixtures and examples cleared
  for the repository's visibility.
- Never edited after the flag is planted except to append *Post-climb notes* (what the
  build changed, and why the fixture still holds — or was superseded).

## Required sections, in order

1. **Header** — guide, climbers, start date, one-line purpose, link to the build spec.
2. **Route** — table `| # | Leg | Status |`; legs are call- or command-sized; status is
   `pending | in progress | done | skipped (why) | blocked (on what)`.
3. **Known before we set out** — reconnaissance facts with source and date. Ids, quirks,
   which access was verified and which capabilities still rely on documentation.
4. **Legs** — one `##` per leg. Fixed rhythm: *what we're doing and why* → the exact
   command or call with sensitive values removed → the relevant response →
   **Learned:** one to three bullets. If the leg failed and was retried, keep the failure.
5. **Rules set on the trail** — numbered decisions, who made each and why.
6. **Gotchas seen on the trail** — imperative voice, addressed to the implementer:
   "Send `Pipeline` even though the UI hides it", "The token needs scope X".
7. **End state (acceptance fixture)** — the records as read back from the target systems,
   trimmed to the fields the build must reproduce. Say which fields are expected to differ
   (ids, timestamps, auto-numbers).

## Rules

- **Keep relationships.** Record IDs in the private log only when needed and authorized.
  Public fixtures use synthetic identifiers that preserve cross-record links.
- **Keep the response shape.** Retain relevant fields and types. Substitute synthetic
  values for sensitive or identifying data before publishing fixtures. Omit credentials.
- **Note the tool of record.** Say whether a leg used an MCP connector, raw API, SDK, or
  the UI, and why the first choice was not possible if it wasn't.
- **Edge cases are logged, not solved.** "Seen: credit line with blank unit price" is
  enough; solving it is the build's job.
- **Decisions get a reason.** Business inputs chosen on the trail (a margin, a stage, a
  name) are recorded with who chose and why.

## Review checklist

- [ ] Every leg in the Route table has a matching `##` section or an explicit skip reason
- [ ] Every write leg has a read-back
- [ ] End state lists which fields may legitimately differ on reproduction
- [ ] No secret values anywhere in the file
- [ ] Identifiers and values in shareable fixtures are synthetic or cleared for that audience
- [ ] Gotchas are actionable by someone who was not on the climb
- [ ] Linked from the build spec (and the spec's open questions point back here)
