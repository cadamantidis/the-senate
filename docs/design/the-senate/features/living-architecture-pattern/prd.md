# Product Requirements Document (PRD)

## Living Architecture Pattern: Context-Optimized Documentation Structure

**Version**: 1.1 (Refactored)
**Status**: Proposed
**Owner**: Documentation Architect
**Date**: December 15, 2025

---

## 1. Overview

Establish a documentation pattern that separates human-readable conceptual architecture from LLM-consumable reference materials, reducing context bloat while maintaining comprehensive system knowledge.

**Problem Statement**:

- Monolithic IPD archives create token bloat in AI assistant context
- Documentation structure doesn't match feature organization
- AI personas repeatedly re-discover system knowledge, wasting context
- Mixed human/machine audience leads to redundancy and verbosity

**Key Benefits**:

- Dramatic reduction in context token usage for AI assistants
- Pre-loaded system knowledge eliminates repeated discovery
- Clear separation between conceptual (human) and operational (LLM) docs
- Feature-centric organization enables targeted context loading
- Historical journey preserved separately from living architecture
- **Emergent Design**: Supports iterative growth without Big Design Up Front (BDUF)

---

## 2. Requirements

### 2.1 Directory Structure

**FR-001**: Establish three-tier documentation hierarchy for each system:

```text
docs/design/<system>/
├── architecture/           # Human-readable conceptual docs
├── llm-interface/         # API references and CLI documentation (Machine Readable)
├── llm-guidelines/        # Constraints, procedures, and integration patterns (Machine Readable)
└── features/<feature>/    # Historical journey (PRD/TSD/IPD archives)
```

**FR-002**: Each tier must serve distinct audience and purpose:

- `architecture/` - Human engineers, conceptual understanding
- `llm-interface/` - LLM consumption, API contracts and CLI reference
- `llm-guidelines/` - LLM consumption, design rules, non-negotiables, and integration patterns
- `features/` - Human archive, development journey and historical context

### 2.2 Context Map

**FR-003**: Create `.github/context-map.md` in the repository root.

- **Purpose**: Acts as a registry for agents to discover documentation locations without hardcoded paths in their instructions.
- **Content**: Maps system names to their documentation roots (e.g., "The Senate" -> `docs/design/the-senate/`).
- **Usage**: All agents must be instructed to read this file to locate system context.

### 2.3 LLM-Interface Documentation

**FR-004**: Create `llm-interface/cli-reference.md` containing:

- Complete command-line interface documentation
- All flags with scope, restrictions, and examples
- **Metadata**: Must include `Last Updated: YYYY-MM-DD` header.

**FR-005**: Create `llm-interface/function-api.md` containing:

- Public function signatures and contracts
- Internal function APIs (if exposed to callers)
- **Metadata**: Must include `Last Updated: YYYY-MM-DD` header.

**FR-006**: Purpose - Eliminate repeated tool calls to discover CLI arguments or function signatures.

### 2.4 LLM-Guidelines Documentation (Merged)

**FR-007**: Create `llm-guidelines/architectural-decisions.md` containing:

- Key design decisions with rationale
- Trade-offs made and alternatives rejected
- System invariants

**FR-008**: Create `llm-guidelines/guardrails.md` containing:

- Non-negotiable coding patterns
- Validation rules
- Error handling requirements

**FR-009**: Create `llm-guidelines/integration-patterns.md` containing:

- Step-by-step integration guide
- Common patterns with code examples
- Impact analysis procedures

**FR-010**: Purpose - Single source of truth for "How to build in this system" for LLMs.

### 2.5 Architecture Documentation (Human)

**FR-011**: Create `architecture/overview.md` containing:

- System purpose and vision
- Roadmap (future direction without temporal markers)
- High-level component diagrams
- Integration with other systems
- Current state (updated as features land)

**FR-012**: Purpose - Human onboarding and conceptual understanding.

### 2.6 Feature Archives

**FR-013**: Migrate existing feature documentation to `features/<feature>/`:

- `prd.md` - Product requirements
- `tsd.md` - Technical specification
- `ipd-archive.md` - Implementation phases (archived after completion)

**FR-014**: Features capture development journey, not living system state.

### 2.7 Persona Integration

**FR-015**: **Anti-BDUF Principle**:

- All personas must favor emergent design.
- Do not create empty files just to satisfy the pattern. Create them only when content exists.

**FR-016**: Update **Analyst** and **Architect** personas:

- **Discovery**: Read `.github/context-map.md` to find system docs.
- **Verification**: "Trust the Terrain" - If `llm-interface` docs seem stale (old date), verify against code using `grep` or `read_file`.
- **Usage**: Use `llm-guidelines` to validate feasibility and compliance.

**FR-017**: Update **Coder** persona:

- **Focus**: Primary context is the IPD and the Code.
- **Reference**: Use `llm-interface` only if stuck or for quick lookup.
- **Verification**: Validate that implementation matches the design.

**FR-018**: Update **Archivist** persona:

- **Maintenance**: Update `llm-*` docs after feature completion.
- **Timestamp**: Update the `Last Updated` header in modified docs.

### 2.8 Living Architecture Principle

**FR-019**: **Trust the Terrain**:

- The Code is the ultimate source of truth.
- Documentation is a map. If the map disagrees with the terrain, the terrain wins.
- Agents must be skeptical of docs older than a certain threshold (e.g., 1 month).

**FR-020**: Documentation must be **living** - updated as system evolves:

- No phase markers or temporal sediment in `architecture/` docs.
- As features land, `architecture/` reflects new reality.

---

## 3. Acceptance Criteria

**AC-001**: Three-tier directory structure established (Architecture, Interface, Guidelines).
**AC-002**: `.github/context-map.md` created and populated.
**AC-003**: LLM-interface docs contain API/CLI references with "Last Updated" headers.
**AC-004**: LLM-guidelines docs contain decisions, guardrails, and patterns.
**AC-005**: Architecture docs provide human-readable overview.
**AC-006**: Features migrated to `features/<feature>/` subdirectories.
**AC-007**: Personas updated to use Context Map and verify stale docs.
**AC-008**: Archivist workflow includes updating timestamps.
**AC-009**: Documentation demonstrates "living" principle - no phase markers.

---

## 4. Dependencies & Assumptions

**Dependencies**:

- Existing persona system (Socrates, Analyst, Architect, Coder, Archivist)
- Feature documentation in current structure (PRD/TSD/IPD format)

**Assumptions**:

- AI assistants have token limits requiring optimization.
- Pre-loaded knowledge is more efficient than repeated discovery.
- Human and LLM audiences have different documentation needs.

---

## 5. Out of Scope

- Migration of documentation for systems without active development.
- Automated doc generation from code (future phase).

---

## 6. Success Metrics

- **Context Efficiency**: 50%+ reduction in tokens used for system knowledge queries.
- **Discovery Speed**: Eliminate repeated CLI/API discovery calls.
- **Consistency**: All designs validated against documented constraints.
- **Maintainability**: LLM docs updated within same PR as feature completion.

---
