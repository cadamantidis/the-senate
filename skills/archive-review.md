# Archive Review

## Purpose

Ensure archives capture lessons learned and preserve knowledge. This skill provides criteria for the Overseer to evaluate the Archivist's archive output.

## Gate Transition

**From**: Archivist (underground)  
**To**: Cycle complete (back to Socrates for next iteration)

## Review Checklist

- [ ] **Phase archive created** - `ipd.md` → `ipd-archive.md`
- [ ] **Decisions documented** - Why choices were made
- [ ] **Lessons learned captured** - What worked, what didn't
- [ ] **Architecture docs updated** - If system changed
- [ ] **LLM interface docs updated** - If APIs/CLIs changed
- [ ] **LLM guidelines updated** - If patterns/constraints changed
- [ ] **Last Updated headers refreshed** - Current dates

## Challenge Questions

Use these to probe the archive:

- "What would future-you need to know about this?"
- "What decision was hardest and why?"
- "What would you do differently?"
- "Is this findable by someone who doesn't know it exists?"
- "What context would be lost if this archive disappeared?"

## Red Flags

- ❌ No lessons learned section
- ❌ Decisions without rationale
- ❌ Stale "Last Updated" dates
- ❌ Architecture docs out of sync with code
- ❌ Missing references to related features
- ❌ Active IPD not renamed to archive

## Pass Criteria

✅ An archive passes review when:
1. Future developers could understand what happened
2. All living docs reflect current state
3. Lessons learned are actionable, not generic
4. The development journey is preserved for posterity
