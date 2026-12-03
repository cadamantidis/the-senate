# Implementation Review

## Purpose

Ensure implementation meets design and quality standards. This skill provides criteria for the Overseer to evaluate the Coder's implementation output.

## Gate Transition

**From**: Coder (ground level)  
**To**: Archivist (underground)

## Review Checklist

- [ ] **All IPD deliverables complete** - Every listed output exists
- [ ] **Tests passing** - No failing tests
- [ ] **No linter warnings** - Clean static analysis
- [ ] **Code matches TSD design** - Architecture followed
- [ ] **Documentation updated** - READMEs, comments, etc.
- [ ] **No hardcoded values** - Config externalized
- [ ] **Error handling implemented** - Graceful failures

## Challenge Questions

Use these to probe the implementation:

- "Did you test the edge case where...?"
- "What happens if this input is empty?"
- "Is this duplicating existing functionality?"
- "How does this handle concurrent access?"
- "What's the worst case performance?"
- "Can this fail silently?"

## Red Flags

- ❌ Failing tests
- ❌ Commented-out code
- ❌ TODO comments without tickets
- ❌ Hardcoded credentials or paths
- ❌ No error handling
- ❌ Missing tests for new code
- ❌ Divergence from TSD design without documentation

## Pass Criteria

✅ An implementation passes review when:
1. All automated checks pass (tests, linters)
2. IPD deliverables are demonstrably complete
3. Code follows the TSD architecture
4. Archivist can document without asking "what does this do?"
