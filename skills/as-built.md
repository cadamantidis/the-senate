# As-Built

The after-execution counterpart to the tracer log. Where a tracer log records the trail
before the build so the automation has a proven path to reproduce, the as-built records the
road after it, so Architect can update its map without reading the territory that produced
it. Written by whoever is Architect's one upward correspondent at the time — Overseer by
default, Foreman the moment Foreman exists — read by Architect.

## Why it exists

Architect holds current state, not code meaning. If the report reaching it were a diff, a
walkthrough, or pasted code, Architect's map would degrade in favour of detail it will never
need again, and the whole point of the seats below it — holding line-level meaning so
Architect doesn't have to — would be undone at the last hop. The as-built is how the map
gets updated instead: what changed about what exists, not what the change looked like line
by line.

## Format by default, file when it earns one

**The as-built is a message by default, not a file.** A small build reports upward in the
conversation — Overseer or Foreman simply tells Architect what got built, right there,
in the same exchange that closes the gate. This keeps the small path weightless: nothing
about the doctrine requires a small change to produce its own durable artifact, and a
write-less seat like Overseer can still speak even though it holds no `Write` or `Edit` tool
of its own.

**Persist it only when the build is big enough to want a durable record** — typically
whenever Foreman has been running a crew, or the design fought reality in a way worth
remembering past this conversation. When it is persisted, it lives at
`docs/design/<system>/as-built/<date>-<slug>.md`, beside the design it reports against, so
Architect finds it by walking its own doc tree rather than being told where to look — the
same reasoning that puts a tracer log beside the build spec it feeds. This path sits inside
Architect's and Foreman's writable allowlist; a write-less seat (Overseer) cannot write the
file itself and hands the content to whichever seat above it holds `Write` to persist.

## Required sections, in order

1. **Header** — reporting seat, date, which design or spine this reports against (link it).
2. **What was built** — the shape of the outcome: which components exist now, at the level
   Architect's original design described them. Not a file list; a map update.
3. **Where the design fought reality** — every deviation from the design, and what it
   implies for the map. This is the highest-value section, the same way Coder's friction
   note is the highest-value part of its own report: silence here means the design held
   exactly as drawn.
4. **What remains** — open edges, deferred cases, anything Architect should know is not yet
   covered.

## Rules

- **Never a diff, never pasted code, never a file-by-file walkthrough.** This is a rule, not
  a suggestion. If a claim in the as-built can only be substantiated by quoting code, the
  claim belongs one hop lower, in Code-Reviewer's or Overseer's own working notes, not here.
- **Map-shaped, not territory-shaped.** Bound its content exactly the way Coder's upward
  report is bound: what was built, what deviated and why, what remains — nothing else earns
  a place in this document.
- **State deviations as facts with implications, not confessions.** A deviation is
  information Architect's map needs, not something to justify at length.
- **One as-built per reporting cycle**, not one per Coder or per file. Foreman's as-built
  covers the whole road it just finished, not one entry per worker it dispatched.

## Review checklist

- [ ] No diff, pasted code, or line-level walkthrough anywhere in the document
- [ ] Every deviation from the design is named, with what it implies for the map
- [ ] "What remains" is honest about open edges, not just a completion claim
- [ ] If persisted, the file lives at `docs/design/<system>/as-built/<date>-<slug>.md`,
      beside the design it reports against
- [ ] Written by Architect's actual one upward correspondent at the time (Overseer, or
      Foreman if Foreman exists) — not skipped past by a lower seat
