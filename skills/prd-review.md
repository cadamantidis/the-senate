# PRD Review

## Purpose

Ensure PRD is ready for technical design. This skill provides criteria for the Overseer to evaluate the Analyst's PRD output.

## Gate Transition

**From**: Analyst (high altitude)  
**To**: Architect (mountain peak)

## Review Checklist

- [ ] **All functional requirements have IDs** - FR-001, FR-002, etc.
- [ ] **Acceptance criteria are testable** - Can be verified objectively
- [ ] **Dependencies documented** - What must exist first?
- [ ] **User stories complete** - As a [role], I want [goal], so that [benefit]
- [ ] **Scope boundaries clear** - In scope / out of scope sections
- [ ] **No ambiguous requirements** - Single interpretation only
- [ ] **Non-functional requirements included** - Performance, security, etc.

## Challenge Questions

Use these to probe the PRD:

- "How would you test this requirement?"
- "What happens when X fails?"
- "Is this requirement actually two requirements?"
- "What's missing from this user story?"
- "Could two people interpret this differently?"
- "What's the priority of this requirement?"

## Red Flags

- ❌ Requirements without IDs
- ❌ Untestable acceptance criteria ("user-friendly", "fast")
- ❌ Missing error handling requirements
- ❌ Ambiguous language ("should", "might", "could")
- ❌ Requirements that combine multiple concerns
- ❌ No success metrics

## Pass Criteria

✅ A PRD passes review when:
1. All checklist items are addressed
2. An Architect could create a TSD without clarification
3. Each requirement is independently testable
4. No ambiguity in requirements language
