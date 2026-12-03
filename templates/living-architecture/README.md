# Living Architecture Pattern Templates

Quick-start templates for adopting the Living Architecture Pattern in your projects.

## What's Included

This template structure provides a complete 3-tier documentation framework:

```text
templates/living-architecture/
├── architecture/
│   └── overview.md.template                    # Human conceptual documentation
├── llm-interface/
│   ├── cli-reference.md.template               # AI-consumable CLI reference
│   └── function-api.md.template                # AI-consumable API contracts
├── llm-guidelines/
│   ├── architectural-decisions.md.template     # Design decisions AI must respect
│   ├── guardrails.md.template                  # Non-negotiable patterns
│   └── integration-patterns.md.template        # Step-by-step integration guides
└── features/
    └── example-feature/
        ├── prd.md.template                     # Product requirements
        ├── tsd.md.template                     # Technical specification
        └── ipd-archive.md.template             # Implementation archive
```

## How to Use

### Quick Start

1. **Copy templates to your project**:

   ```bash
   cp -r templates/living-architecture/ <your-project>/docs/design/<system-name>/
   ```

2. **Rename template files** (remove `.template` extension):

   ```bash
   cd <your-project>/docs/design/<system-name>/
   find . -name "*.template" -exec bash -c 'mv "$0" "${0%.template}"' {} \;
   ```

3. **Create context map** (`.github/context-map.md`):

   ```markdown
   # Context Map
   
   - **<System Name>**: `docs/design/<system-name>/`
     - Architecture: `architecture/`
     - LLM Interface: `llm-interface/`
     - LLM Guidelines: `llm-guidelines/`
     - Feature Archives: `features/`
   ```

4. **Populate templates** with your system's details:
   - Replace `<!-- comments -->` with actual content
   - Update `YYYY-MM-DD` placeholders with current date
   - Fill in examples with your system specifics

5. **Verify the structure** against the checklist below.

### Anti-BDUF Approach

**Don't create all files upfront!** Create only what you need:

- **Starting a new system**: Create `architecture/overview.md` first
- **Have a CLI**: Create `llm-interface/cli-reference.md`
- **Have APIs**: Create `llm-interface/function-api.md`
- **Have design constraints**: Create `llm-guidelines/guardrails.md`
- **Have integration patterns**: Create `llm-guidelines/integration-patterns.md`

Let the structure emerge organically as your system grows.

## Template Contents

### architecture/overview.md.template

Human-readable system overview with:

- Purpose and problem statement
- Roadmap vision (future direction)
- System architecture diagrams
- Current state (updated as features land)
- Key domain concepts
- System relationships

### llm-interface/cli-reference.md.template

Machine-readable CLI documentation with:

- Command syntax
- All operations and flags
- Examples
- Error messages
- Update trigger guidance

### llm-interface/function-api.md.template

Machine-readable API contracts with:

- Function signatures
- Input/output specifications
- Call flows
- Validation requirements
- Update trigger guidance

### llm-guidelines/architectural-decisions.md.template

Design decisions AI assistants must respect:

- Decision context and rationale
- Alternatives considered
- Implications for future work
- Update trigger guidance

### llm-guidelines/guardrails.md.template

Non-negotiable patterns and rules:

- Validation rules
- Error handling patterns
- File structure conventions
- Testing requirements
- Code examples

### llm-guidelines/integration-patterns.md.template

Step-by-step integration guides:

- Integration points
- Common patterns (read-only, state-modifying, workflows)
- Testing requirements
- Impact analysis framework
- Examples from past features

### features/example-feature/*.template

Standard feature documentation:

- **prd.md**: Product requirements
- **tsd.md**: Technical specification  
- **ipd-archive.md**: Implementation phases archive

## Metadata Headers

All `llm-interface/` and `llm-guidelines/` files must include:

```markdown
<!-- Template Version: 1.0 -->
<!-- Last Updated: YYYY-MM-DD -->
```

**Template Version**: Tracks template structure version. **Never update this** when editing content - it's frozen when you create the file from a template. This prevents AI assistants from trying to "upgrade" your files to new template formats as templates evolve.

**Last Updated**: Update this header whenever you modify the file's content. AI assistants use this to detect stale documentation (Trust the Terrain principle).

### Template Version Evolution

When templates evolve (e.g., v1.0 → v1.1):

- Your existing files stay at their original template version
- AI agents won't try to reformat them to match new template structure
- You can manually upgrade files to new template versions if beneficial
- New files created from templates use the current template version

**Example**: If you created `cli-reference.md` from template v1.0, it keeps `<!-- Template Version: 1.0 -->` even when template v1.1 is released. AI agents will respect the v1.0 structure.

## Living Architecture Principle

- **architecture/** - Living document, updates as features complete
- **llm-interface/** - Living document, updates when APIs/CLIs change
- **llm-guidelines/** - Living document, updates when patterns/constraints change
- **features/** - Archival, created once and never updated

**No phase markers** in living docs! Use "Current State" and "Roadmap Vision" sections instead.

## Verification

After populating the templates, check the following:

- Proper 3-tier structure
- Context map registration
- File naming conventions
- Metadata headers presence
- Living architecture compliance (no phase markers)
- Anti-BDUF compliance (no empty files)

## Examples

See The Senate's own documentation structure:

- [docs/design/the-senate/](../../docs/design/the-senate/)

## Learn More

- [PRD: Living Architecture Pattern](../../docs/design/the-senate/features/living-architecture-pattern/prd.md)
- [TSD: Living Architecture Pattern](../../docs/design/the-senate/features/living-architecture-pattern/tsd.md)
- [IPD: Living Architecture Pattern](../../docs/design/the-senate/features/living-architecture-pattern/ipd.md)

---

**Remember**: These are templates, not prescriptions. Adapt to your system's needs. Create files only when you have content. Let structure emerge naturally.
