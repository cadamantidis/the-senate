# Technical Specification Document (TSD)

## Living Architecture Pattern: Context-Optimized Documentation Structure

**Version**: 1.0  
**Status**: Implemented  
**Owner**: Documentation Architect  
**Date**: December 15, 2025  
**References**:

- [PRD](prd.md)

---

## 1. System Architecture

### 1.1 Documentation Hierarchy

Four-tier structure optimized for audience and purpose:

```text
docs/design/<system>/
├── architecture/
│   ├── overview.md          # System purpose, roadmap, component diagram
│   ├── fqan-system.md       # Domain-specific concepts (example)
│   └── *.md                 # Additional conceptual docs as needed
├── llm-interface/
│   ├── cli-reference.md     # Complete CLI documentation
│   └── function-api.md      # Public and internal API contracts
├── llm-constraints/
│   ├── architectural-decisions.md  # Key design decisions
│   └── guardrails.md              # Non-negotiable patterns
├── llm-procedures/
│   ├── adding-features.md   # Integration guide
│   └── impact-analysis.md   # Change assessment framework
└── features/
    └── <feature-name>/
        ├── prd.md           # Product requirements
        ├── tsd.md           # Technical specification
        └── ipd-archive.md   # Implementation phases (post-completion)
```

### 1.2 Audience Segmentation

| Directory | Primary Audience | Purpose | Update Frequency |
|-----------|------------------|---------|------------------|
| `architecture/` | Human engineers | Conceptual understanding, onboarding | Per feature (living) |
| `llm-interface/` | AI assistants | API/CLI reference, avoid discovery | Per feature (living) |
| `llm-constraints/` | AI assistants (Architect) | Design validation | Per architectural change |
| `llm-procedures/` | AI assistants (Coder/Analyst) | Implementation patterns | Per new pattern |
| `features/` | Human engineers (archive) | Historical journey | Once (archival) |

### 1.3 Context Loading Strategy

**Before** (Monolithic):

```text
Persona loads:
├── Full IPD history (10,000+ tokens)
├── All PRDs/TSDs (5,000+ tokens)
├── Mixed human/LLM content
└── Repeated discovery of CLI/API
```

**After** (Segmented):

```text
Socrates loads:
└── llm-interface/ + llm-constraints/ (2,000 tokens)

Analyst loads:
├── llm-interface/function-api.md
├── llm-constraints/architectural-decisions.md
└── llm-procedures/adding-features.md (3,000 tokens)

Architect loads:
├── llm-constraints/ (full)
└── architecture/overview.md (4,000 tokens)

Coder loads:
├── llm-interface/ (full)
├── llm-constraints/guardrails.md
└── llm-procedures/adding-features.md (5,000 tokens)
```

**Token Savings**: 50-70% reduction per persona interaction

---

## 2. Component Design

### 2.1 LLM-Interface Documents

#### 2.1.1 cli-reference.md

**Purpose**: Single source of truth for command-line interface

**Structure**:

```markdown
# CLI Reference

## Command Syntax
<tool-name> [OPERATION] [FLAGS]

## Operations
### --operation-name
Description, scope, restrictions

## Flags
### --flag-name
Type, default, scope, valid values

## Examples
<practical usage scenarios>

## Error Messages
<validation errors with solutions>
```

**Content Requirements**:

- Every flag documented with type, scope, restrictions
- Every operation with expected inputs/outputs
- Examples covering common use cases
- Error messages with root causes

**Update Trigger**: Any CLI change (new flag, operation, validation rule)

#### 2.1.2 function-api.md

**Purpose**: API contracts for public and internal functions

**Structure**:

```markdown
# Function API Reference

## Public APIs
### function_name
**Purpose**: <what it does>
**Signature**: <bash function signature>
**Inputs**: <parameters with types>
**Outputs**: <return values, stdout, side effects>
**Validation**: <assumptions about inputs>

## Internal APIs
<same structure for internal functions called by public APIs>

## Call Flow
<diagram or description of function orchestration>
```

**Content Requirements**:

- All public functions documented
- Internal functions documented if called by multiple callers
- Clear input validation requirements
- Side effects explicitly stated

**Update Trigger**: Any function signature change, new public function

### 2.2 LLM-Constraints Documents

#### 2.2.1 architectural-decisions.md

**Purpose**: Key design decisions that must be respected

**Structure**:

```markdown
# Architectural Decisions

## Decision 1: <Title>
**Context**: <problem space>
**Decision**: <what was chosen>
**Rationale**: <why this choice>
**Alternatives Considered**: <what was rejected and why>
**Implications**: <what this means for future work>

## Decision 2: ...
```

**Content Requirements**:

- Major design choices (e.g., "Environment-scoped components")
- Trade-offs made explicit
- Rejected alternatives documented
- Implications for future features

**Update Trigger**: Architectural change, major refactor

#### 2.2.2 guardrails.md

**Purpose**: Non-negotiable patterns and rules

**Structure**:

```markdown
# Guardrails

## Category 1: <e.g., Validation Rules>
- Rule 1: <specific requirement>
- Rule 2: <specific requirement>

## Category 2: <e.g., Error Handling>
- Pattern 1: <mandated pattern with example>

## Category 3: <e.g., File Structure>
- Convention 1: <required convention>
```

**Content Requirements**:

- Specific, actionable rules
- Code examples where applicable
- Rationale for each guardrail
- Scope of applicability

**Update Trigger**: New coding standard, security requirement, test mandate

### 2.3 LLM-Procedures Documents

#### 2.3.1 adding-features.md

**Purpose**: Step-by-step integration guide

**Structure**:

```markdown
# Adding Features

## Integration Points
<where to hook in new functionality>

## Common Patterns
### Pattern 1: <e.g., Read-Only Operations>
<step-by-step with code examples>

### Pattern 2: <e.g., Environment-Scoped Operations>
<step-by-step with code examples>

## Testing Requirements
<what tests are needed for new features>

## Examples
<real examples from past features>
```

**Content Requirements**:

- Clear integration points
- Reusable patterns with code
- Testing checklist
- Real-world examples

**Update Trigger**: New feature reveals new pattern, integration point changes

#### 2.3.2 impact-analysis.md

**Purpose**: Framework for assessing change impact

**Structure**:

```markdown
# Impact Analysis

## Assessment Matrix
| Change Type | Scope | Testing Required | Risk Level |
|-------------|-------|------------------|------------|
| <type>      | <scope> | <tests>        | <risk>     |

## Testing Checklist
- [ ] Test 1
- [ ] Test 2

## Rollback Procedures
<how to revert if things go wrong>

## Examples
<example changes with their impact analysis>
```

**Content Requirements**:

- Classification system for changes
- Testing requirements per change type
- Rollback procedures
- Decision tree for scope assessment

**Update Trigger**: New change type encountered, testing gap identified

### 2.4 Architecture Documents (Human)

#### 2.4.1 overview.md

**Purpose**: Comprehensive system understanding for humans

**Structure**:

```markdown
# System Architecture Overview

## Purpose
<what problem does this solve>

## Roadmap Vision
<future direction without phase markers>

## System Architecture
<high-level component diagram>
<integration with other systems>

## Current State
<what's implemented now>

## Key Concepts
<domain-specific terminology>

## Relationships
<how this system relates to others>
```

**Content Requirements**:

- Living document (updated as features land)
- No phase markers or temporal sediment
- Roadmap section for future vision
- Current state reflects reality
- Human-readable prose, not API reference

**Update Trigger**: Feature completion (via Archivist phase)

### 2.5 Feature Archives

#### Structure per Feature

```text
features/<feature-name>/
├── prd.md           # Product requirements (unchanged)
├── tsd.md           # Technical specification (unchanged)
└── ipd-archive.md   # Implementation phases (created during Archivist phase)
```

**Purpose**: Preserve development journey separate from living architecture

**Update Strategy**:

- Created once during development
- Archived (renamed to `ipd-archive.md`) after completion
- Never updated after archival
- Referenced for historical context only

---

## 3. Persona Integration

### 3.1 Persona Instruction Updates

Each persona's `.instructions.md` file receives new section:

```markdown
## System-Specific Knowledge

Before working on <system>, consult:
- `docs/design/<system>/llm-interface/` - API/CLI reference
- `docs/design/<system>/llm-constraints/` - Design rules
- `docs/design/<system>/llm-procedures/` - Integration patterns

<persona-specific guidance>
```

### 3.2 Persona-Specific Guidance

#### Socrates

```markdown
Before interviews, review:
- llm-interface/cli-reference.md - Avoid asking about existing flags
- llm-constraints/architectural-decisions.md - Understand design space
```

#### Analyst

```markdown
When assessing feasibility, check:
- llm-constraints/architectural-decisions.md - Design constraints
- llm-procedures/adding-features.md - Existing patterns
- llm-interface/function-api.md - Integration points
```

#### Architect

```markdown
Validate designs against:
- llm-constraints/guardrails.md - Non-negotiable patterns
- llm-constraints/architectural-decisions.md - Consistency check
- architecture/overview.md - System context
```

#### Coder

```markdown
Pre-load before implementation:
- llm-interface/cli-reference.md - Complete CLI reference
- llm-interface/function-api.md - API contracts
- llm-procedures/adding-features.md - Implementation patterns
- llm-constraints/guardrails.md - Coding standards
```

#### Archivist

```markdown
After feature completion:
1. Update llm-interface/ docs if APIs changed
2. Update llm-constraints/ docs if patterns changed
3. Update llm-procedures/ docs if new patterns emerged
4. Update architecture/overview.md to reflect new state
5. **Verification**: Hand to Coder to validate accuracy
6. Archive IPD to features/<feature>/ipd-archive.md
```

### 3.3 Constraint Removal

**Previous Problem**: `applyTo` constraints prevented persona activation in certain contexts

**Solution**: Remove all `applyTo` constraints from persona instructions

**Rationale**: Explicit handoffs via prompt work better than automatic activation rules

---

## 4. Implementation Guidelines

### 4.1 Migration Process

**For Existing System**:

1. Create four-tier directory structure
2. Identify existing documentation (PRDs, TSDs, IPDs)
3. Extract API/CLI reference → `llm-interface/`
4. Extract design decisions → `llm-constraints/`
5. Extract integration patterns → `llm-procedures/`
6. Write conceptual overview → `architecture/`
7. Move PRD/TSD/IPD → `features/<feature>/`
8. Update persona instructions with system knowledge references
9. Verify with test queries to each persona

**For New System**:

1. Create directory structure up front
2. Populate `architecture/overview.md` during design phase
3. Populate `llm-constraints/` during architecture phase
4. Populate `llm-interface/` during implementation
5. Populate `llm-procedures/` as patterns emerge
6. Create `features/<feature>/` per feature

### 4.2 Maintenance Workflow

**During Development**:

- PRD/TSD/IPD in `features/<feature>/` (normal workflow)
- No updates to `llm-*` or `architecture/` yet

**During Archivist Phase**:

1. Feature complete, code merged
2. Archivist reviews changes
3. Updates `llm-*` docs as needed:
   - New CLI flags → `cli-reference.md`
   - New functions → `function-api.md`
   - New patterns → `adding-features.md`
   - Design changes → `architectural-decisions.md`
4. Updates `architecture/overview.md` (living state)
5. **Coder validates** LLM doc accuracy
6. Renames `ipd.md` → `ipd-archive.md`
7. Commits all documentation updates

### 4.3 Living Architecture Principle

**Key Concept**: Architecture docs reflect current reality, not phases

**Anti-Pattern**:

```markdown
## Phase 1 (Completed)
- Component system implemented

## Phase 2 (Current)
- FQAN operations in progress

## Phase 3 (Future)
- Remote templates
```

**Correct Pattern**:

```markdown
## Roadmap Vision
- FQAN-based operations
- Remote template sources
- Kustomize-centric configuration

## Current State
Component-based configuration management:
- operational_state component with profiles
- Environment-scoped components
- Three git workflow strategies
```

**Update Strategy**:

- Roadmap stays stable (vision)
- Current state updates as features land
- Historical phases only in `features/*/ipd-archive.md`

---

## 5. File Naming Conventions

### 5.1 Feature Directories

**Format**: `<feature-name>/` (kebab-case)

**Examples**:

- `component-based-configuration/`
- `auto-merge-workflow/`
- `fqan-operations/`

**Rule**: Feature name should match the primary deliverable or capability

### 5.2 Documentation Files

**LLM Docs**: Descriptive, role-based names

- `cli-reference.md` (not `cli.md`)
- `function-api.md` (not `api.md`)
- `architectural-decisions.md` (not `decisions.md`)
- `guardrails.md` (not `rules.md`)
- `adding-features.md` (not `integration.md`)
- `impact-analysis.md` (not `changes.md`)

**Architecture Docs**: Conceptual names

- `overview.md` (required - entry point)
- `<concept>.md` (e.g., `fqan-system.md`, `workflow-patterns.md`)

**Feature Docs**: Standard across features

- `prd.md` (not `<feature>-prd.md`)
- `tsd.md` (not `<feature>-tsd.md`)
- `ipd-archive.md` (not `ipd.md` - signals completion)

---

## 6. Testing Strategy

### 6.1 Validation Checks

**Structure Validation**:

- All four tiers exist
- Required files present (`overview.md`, `cli-reference.md`, etc.)
- Feature directories follow naming convention

**Content Validation**:

- CLI reference matches actual implementation
- Function API matches code signatures
- Examples in procedures are executable
- Architecture overview is current (no stale references)

**Persona Integration**:

- Each persona's instructions reference correct paths
- System knowledge sections exist
- Verification workflow in Archivist instructions

### 6.2 Context Efficiency Testing

**Measurement**:

- Token count before (monolithic IPD)
- Token count after (segmented llm-*)
- Reduction percentage

**Targets**:

- Socrates: 50%+ reduction
- Analyst: 60%+ reduction
- Architect: 40%+ reduction (needs full context)
- Coder: 70%+ reduction (pre-loaded knowledge)

**Method**:

- Use identical query before and after migration
- Count tokens in context (use Claude token counter)
- Measure discovery calls (grep for file reads)

---

## 7. Security Considerations

**Content Sensitivity**:

- LLM docs may expose internal APIs
- Architectural decisions may reveal business logic
- Access control at repository level

**Recommendation**: Same security posture as code (private repositories stay private)

---

## 8. Performance Implications

**Token Budget**:

- Reduced context = more budget for problem-solving
- Faster response times from AI assistants
- Less repetitive discovery overhead

**Maintenance Cost**:

- Additional overhead during Archivist phase
- Offset by faster development in subsequent features
- Verification step adds quality gate

**Trade-off**: Upfront documentation cost for long-term efficiency gains

---

## 9. Dependencies

**Required**:

- Persona system (Socrates, Analyst, Architect, Coder, Archivist)
- Markdown-capable repository
- AI assistant with file reading capabilities

**Optional**:

- MCP servers for enhanced knowledge (microsoft-docs, etc.)
- Git workflow automation
- Documentation linting tools

---

## 10. Rollback Strategy

If pattern doesn't work:

1. Restore original monolithic structure
2. Revert persona instruction changes
3. Restore `applyTo` constraints (if removed)
4. Archive segmented docs as failed experiment

**Rollback Complexity**: Low (documentation-only change)

---
