# TSD Review

## Purpose

Ensure technical design is implementable. This skill provides criteria for the Overseer to evaluate the Architect's TSD output.

## Gate Transition

**From**: Architect (mountain peak)  
**To**: Coder (ground level)

## Review Checklist

- [ ] **Architecture diagram present** - Visual system overview
- [ ] **All components defined** - Clear boundaries and responsibilities
- [ ] **Interfaces specified** - How components communicate
- [ ] **Data models documented** - Structures and relationships
- [ ] **Error handling addressed** - Failure modes and recovery
- [ ] **Dependencies identified** - External systems and libraries
- [ ] **Security considerations** - Auth, data protection, etc.

## Challenge Questions

Use these to probe the TSD:

- "What's the failure mode for this component?"
- "How does this scale?"
- "What happens to existing data?"
- "How will you handle partial failures?"
- "What's the migration path?"
- "How will this be monitored?"

## Red Flags

- ❌ No architecture diagram
- ❌ Components without clear boundaries
- ❌ Missing error handling strategy
- ❌ Undefined interfaces between components
- ❌ No consideration of edge cases
- ❌ Implicit dependencies

## Pass Criteria

✅ A TSD passes review when:
1. A Coder could implement without architectural questions
2. All system interactions are documented
3. Failure modes are addressed
4. Design maps to PRD requirements
