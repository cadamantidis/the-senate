# PRD: Persona Tool Capability Analysis

**Status**: 🔍 Investigation  
**Created**: 2025-12-17  
**Origin**: Living Architecture Pattern Phase 5 - discovered executor capability mismatch

---

## Problem Statement

During Living Architecture Pattern implementation (Phase 5), we discovered a workflow design gap:

**Issue**: Architect designed deliverables requiring `@documentation-standards` agent invocation, but handed execution to Coder who cannot invoke other agents.

**Root Cause**: No systematic analysis of which tools each persona has access to and whether workflow handoffs create execution gaps.

**Impact**: IPD phases may specify deliverables that executing persona cannot complete, requiring mid-phase redesign.

---

## Investigation Goals

### Primary Question

**Do persona tool capabilities align with their workflow responsibilities, or are there "Tetris piece" gaps where needed capabilities are missing?**

### Specific Questions

1. **Tool Inventory**: What tools does each persona currently have access to?
2. **Capability Gaps**: Are there workflow tasks assigned to personas without the tools to execute them?
3. **Handoff Validity**: When Architect hands phase to Coder, can Coder actually execute all deliverables?
4. **Agent Invocation**: Should any personas be able to invoke other agents, or is the current isolation correct?
5. **User Boundaries**: Which tasks should legitimately require user action vs persona execution?

---

## Scope

### In Scope

- Inventory of tools available to each persona (Socrates, Analyst, Architect, Coder, Archivist)
- Analysis of standard workflow patterns (PRD → TSD → IPD → Implementation → Archive)
- Identification of capability gaps in current tool assignments
- Recommendations for tool additions or workflow adjustments

### Out of Scope

- Implementation of tool changes (separate feature)
- Redesign of persona responsibilities
- Multi-agent orchestration frameworks
- External tool integrations beyond current MCP servers

---

## Investigation Methodology

### Phase 1: Tool Inventory (Analyst Task)

For each persona, document:

- Available tools (file operations, search, MCP servers, terminal access)
- Tool permissions (read-only vs write, scope limitations)
- Notable tool absences

**Deliverable**: Tool capability matrix

### Phase 2: Workflow Analysis (Analyst Task)

For standard workflows, identify:

- What tools each step requires
- Where handoffs occur
- What capabilities handoff assumes

**Deliverable**: Workflow dependency map

### Phase 3: Gap Analysis (Architect Task)

Compare workflow requirements against tool inventory:

- Tasks requiring unavailable tools
- Workarounds currently employed
- Systematic patterns of mismatch

**Deliverable**: Gap analysis report with severity ratings

### Phase 4: Recommendations (Architect Task)

Propose solutions:

- **Option A**: Add tools to personas
- **Option B**: Adjust workflow responsibilities
- **Option C**: Document user intervention points
- **Option D**: Accept gaps as design constraints

**Deliverable**: Recommendation matrix with trade-offs

---

## Success Criteria

- Clear understanding of tool capabilities per persona
- Identified capability gaps documented with severity
- Recommendations provided for addressing critical gaps
- Architect has guidelines for designing executable IPD phases

---

## Known Examples

### Example 1: Living Architecture Pattern Phase 5

- **Designed by**: Architect
- **Executor**: Coder
- **Gap**: Phase required `@documentation-standards` invocation, but Coder cannot invoke agents
- **Resolution**: Rewrote phase to use grep-based verification instead
- **Lesson**: Architect should verify deliverables match executor's tools

### Example 2: [To be discovered during investigation]

---

## Expected Outcomes

### Immediate Value

- Architects can design IPD phases matching executor capabilities
- Reduced mid-phase redesigns due to tool mismatches
- Clear documentation of "user action required" vs "persona executable"

### Long-Term Value

- Systematic tool assignment strategy
- Workflow design patterns that respect capability boundaries
- Foundation for potential tool enhancements

---

## Next Steps

1. **Assign Investigation**: Analyst to conduct tool inventory and workflow analysis
2. **Timeline**: Complete investigation within 1-2 sessions
3. **Output Format**: Create TSD documenting findings and recommendations
4. **Decision Point**: After TSD, decide whether to proceed with tool changes or workflow adjustments

---

## References

- Living Architecture Pattern IPD: [../living-architecture-pattern/ipd.md](../living-architecture-pattern/ipd.md)
- Phase 5 Archive: [../living-architecture-pattern/phase5-archive.md](../living-architecture-pattern/phase5-archive.md)
- Agent Instructions: `.github/agents/*.agent.md`

---

## Notes

**Design Principle Consideration**: Agent isolation (no agent-to-agent invocation) is likely intentional to prevent infinite loops and maintain user control. This investigation should validate whether that principle is correct or needs refinement.

**Pragmatic Approach**: Not all gaps need fixing. Some tasks legitimately require user action. Goal is clarity, not automation of everything.
