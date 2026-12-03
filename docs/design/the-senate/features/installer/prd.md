# Product Requirements Document (PRD)

> **Superseded:** this document specifies the root `install.sh`, the installer for the
> GitHub Copilot deployment. GitHub Copilot support was **removed entirely in September
> 2026** and that script has been deleted along with its `src/.github/` and `src/.vscode/`
> payload — the operator uses Claude Code exclusively. Kept as the record of the
> installer's transactional design (validation → backup → conflict detection → install →
> rollback), which remains the reference for `deploy/claude/install.sh`, the only
> installer that still ships.

## Install.sh Modernization: Agent-Based Architecture Support

**Version**: 1.0  
**Status**: Draft - Awaiting Approval  
**Owner**: System Analyst  
**Date**: December 11, 2025

---

## 1. Overview

Modernize The Senate's installation script (install.sh) to support the new agent-based architecture. The current installer references obsolete `instructions/` and `prompts/` directories that no longer exist, having been replaced by:

- `.github/agents/` (8 custom agent files)
- `.github/copilot-instructions.md` (system overview)
- `.vscode/settings.json` (Copilot chat configurations)
- `.vscode/keybindings.json` (keyboard shortcuts for agent activation)

**Key Benefits**:

- Align installer with current project structure
- Intelligent JSON merging prevents configuration conflicts
- Transactional semantics ensure all-or-nothing installations
- Clear feedback and rollback capabilities

---

## 2. Requirements

### 2.1 Command-Line Interface

**FR-001**: Support `-r PATH` flag for target repository path

- Default: current directory (`.`) if flag omitted
- Accept any directory path (no git validation required)

**FR-002**: Support `-h` flag for help/usage information

**FR-003**: Maintain existing command-line interface style and output formatting

### 2.2 Installation Behavior

**FR-004**: Copy `.github/` directory wholesale

- Source: `src/.github/` (includes `agents/` directory and `copilot-instructions.md`)
- Target: `${TARGET}/.github/`
- Create target `.github/` directory if it doesn't exist
- Backup existing `copilot-instructions.md` with timestamp: `copilot-instructions-backup-YYYYMMDD-HHMMSS.md`

**FR-005**: Intelligently merge `.vscode/*.json` files

- Source files: `src/.vscode/settings.json` and `src/.vscode/keybindings.json`
- Target: `${TARGET}/.vscode/`
- Create target `.vscode/` directory if it doesn't exist
- Parse both source and target JSON files
- Detect key conflicts at top level
- Merge strategy detailed in FR-007 and FR-008

**FR-006**: Backup existing files before modification

- Backup target `.vscode/*.json` files with timestamp: `<filename>-backup-YYYYMMDD-HHMMSS.json`
- Store backups in same directory as originals

### 2.3 JSON Merge Logic

**FR-007**: Successful merge when NO conflicts detected

- Merge source settings into target JSON
- Wrap added settings with VS Code comment markers:

  ```jsonc
  {
    "stuff.already.in.target": "values",
  // ========== The Senate Settings (Start) ==========
  // <source settings here, properly formatted>
  // ========== The Senate Settings (End) ==========
     "stuff.already.in.target2": "values",
  }
  ```

- Preserve existing target settings outside markers
- Maintain valid JSON with comments (JSONC format)
- Apply to both `settings.json` and `keybindings.json`

**FR-008**: Conflict detection and failure

- Compare top-level keys between source and target JSON
- For `settings.json`: Check for duplicate setting keys
- For `keybindings.json`: Check for duplicate keyboard shortcuts (same `key` value)
- If ANY conflicts detected:
  - Report ALL conflicting keys/shortcuts with clear descriptions
  - DO NOT write any files
  - Trigger rollback (FR-010)

### 2.4 Transactional Semantics

**FR-009**: Pre-installation validation

- Verify `src/.github/agents/` directory exists and contains 8 `.agent.md` files
- Verify `src/.vscode/settings.json` exists and is valid JSON
- Verify `src/.vscode/keybindings.json` exists and is valid JSON
- Fail fast if source files are invalid or missing

**FR-010**: Rollback on failure

- If JSON merge detects conflicts:
  - Restore all backed-up files to original locations
  - Remove any newly created directories that were empty before installation
  - Remove any partially copied `.github/` files
  - Report rollback completion
- Ensure target directory is in exact pre-installation state

**FR-011**: All-or-nothing installation

- Either ALL files install successfully, OR
- NO changes persist (complete rollback)
- No partial installations allowed

### 2.5 User Feedback

**FR-012**: Installation progress reporting

- Display banner with script name and purpose
- Show target repository path
- Report each major step:
  - "Backing up existing files..."
  - "Installing .github/ directory..."
  - "Merging .vscode/settings.json..."
  - "Merging .vscode/keybindings.json..."
- Show success message with installed structure

**FR-013**: Conflict error reporting

- Clear error header: "JSON Merge Conflicts Detected"
- List specific conflicts:
  - For `settings.json`: Show conflicting setting keys
  - For `keybindings.json`: Show conflicting keyboard shortcuts with their commands
- Provide resolution guidance:
  - "Please resolve conflicts manually or remove conflicting settings"
  - Show backup file locations
- Confirm rollback completion

**FR-014**: Success summary

- Display installed directory structure as tree
- List all installed agent files
- Show next steps:
  - How to activate agents (keyboard shortcuts)
  - Reference to `copilot-instructions.md` for documentation

### 2.6 Removal Support

**FR-015**: Enable easy uninstallation

- Comment markers (FR-007) allow manual identification of Senate settings
- Backup files provide restore points
- Document removal process in success message

---

## 3. User Stories

### US-001: First-Time Installation

**As a** new Senate user  
**I want to** install The Senate into my repository without conflicts  
**So that** I can start using custom agents immediately

**Acceptance Criteria**:

- Run `./install.sh -r /path/to/my-repo`
- All agents, settings, and keybindings install successfully
- Success message shows complete structure
- VS Code immediately recognizes agents when opened

### US-002: Installation with Existing Settings

**As a** developer with existing VS Code settings  
**I want to** install The Senate without losing my current configuration  
**So that** both systems coexist peacefully

**Acceptance Criteria**:

- Run `./install.sh` with existing `.vscode/settings.json`
- If no conflicts: Senate settings merge with clear markers
- If conflicts: Installation fails with specific conflict details
- Original settings remain unchanged after conflict

### US-003: Installation Rollback

**As a** user encountering conflicts  
**I want** the installation to roll back automatically  
**So that** my repository remains in a clean state

**Acceptance Criteria**:

- Conflict detected during merge
- All changes automatically rolled back
- Backed-up files restored
- Error message explains conflicts clearly
- Repository state matches pre-installation exactly

### US-004: Multiple Repository Installation

**As a** developer working on multiple projects  
**I want to** install The Senate into several repositories  
**So that** all my projects have access to agents

**Acceptance Criteria**:

- Run `./install.sh -r /path/to/repo1`
- Run `./install.sh -r /path/to/repo2`
- Each installation independent and successful
- No cross-contamination between installations

### US-005: Removal of Senate Settings

**As a** user testing The Senate  
**I want to** easily remove Senate settings later  
**So that** I can cleanly uninstall if it doesn't meet my needs

**Acceptance Criteria**:

- Comment markers clearly identify Senate settings
- Backup files available for restore
- Manual removal process documented
- (Note: Automated uninstall is out of scope)

---

## 4. Technical Specifications

### 4.1 File Operations

**Source Structure**:

```
src/
├── .github/
│   ├── agents/
│   │   ├── analyst.agent.md
│   │   ├── architect.agent.md
│   │   ├── archivist.agent.md
│   │   ├── bash-standards.agent.md
│   │   ├── coder.agent.md
│   │   ├── documentation-standards.agent.md
│   │   ├── socrates.agent.md
│   │   └── testing-standards.agent.md
│   └── copilot-instructions.md
└── .vscode/
    ├── settings.json
    └── keybindings.json
```

**Target Structure After Installation**:

```
${TARGET}/
├── .github/
│   ├── agents/           (8 agent files)
│   └── copilot-instructions.md
└── .vscode/
    ├── settings.json     (merged with Senate settings marked)
    └── keybindings.json  (merged with Senate shortcuts marked)
```

### 4.2 JSON Merge Algorithm

**Input**: Source JSON object, Target JSON object  
**Output**: Merged JSON object OR conflict report

**Algorithm**:

```
1. Parse source and target JSON files
2. Extract all top-level keys from both
3. Identify conflicts:
   - For settings.json: keys present in both
   - For keybindings.json: entries with same "key" property value
4. If conflicts exist:
   - Generate conflict report
   - Return error status
5. If no conflicts:
   - Create merged object = target + source
   - Format source entries with comment markers
   - Return merged JSON
```

**Comment Marker Format**:

```jsonc
{
  "existing.setting": "value",
  
  // ========== The Senate Settings (Start) ==========
  "github.copilot.chat.customAgents.showOrganizationAndEnterpriseAgents": true,
  "chat.viewTitle.enabled": true
  // ========== The Senate Settings (End) ==========
}
```

### 4.3 Conflict Detection Examples

**Settings Conflict**:

```
Source: { "chat.viewTitle.enabled": true }
Target: { "chat.viewTitle.enabled": false }
→ CONFLICT: "chat.viewTitle.enabled"
```

**Keybinding Conflict**:

```
Source: { "key": "cmd+shift+s", "command": "workbench.action.chat.openChatWithAgent" }
Target: { "key": "cmd+shift+s", "command": "workbench.action.files.save" }
→ CONFLICT: Keyboard shortcut "cmd+shift+s"
```

### 4.4 Bash Script Requirements

**Compatibility**: macOS (bash 3.2+)  
**Dependencies**: Standard Unix utilities (jq for JSON parsing)  
**Error Handling**: `set -euo pipefail` for strict error checking  
**Exit Codes**:

- 0: Success
- 1: Validation failure (missing source files)
- 2: Target directory not found
- 3: JSON parsing error
- 4: Merge conflict detected
- 5: Rollback failure (critical)

---

## 5. Edge Cases

### EC-001: Target .vscode/ doesn't exist

**Behavior**: Create directory, install files directly (no merge needed)

### EC-002: Target `settings.json` is empty or {}

**Behavior**: Treat as no conflicts, install Senate settings

### EC-003: Source JSON is malformed

**Behavior**: Fail pre-installation validation (FR-009), report error

### EC-004: Target JSON is malformed

**Behavior**: Backup file, attempt parse, fail gracefully with error message

### EC-005: Insufficient permissions to write

**Behavior**: Standard bash error, no special handling (user must have write access)

### EC-006: Multiple conflicts across both JSON files

**Behavior**: Report ALL conflicts from both files in single error message

### EC-007: Partial rollback failure

**Behavior**: Report as critical error (exit code 5), list which files failed to restore

### EC-008: Target is current directory (default)

**Behavior**: Install normally, `TARGET="."` resolves to current working directory

### EC-009: Re-installation over existing Senate installation

**Behavior**:

- Backup existing `copilot-instructions.md`
- Overwrite `.github/agents/` with latest versions
- Detect Senate settings in `.vscode/` files (by markers)
- Report conflicts if Senate settings have changed between versions

---

## 6. Acceptance Criteria

**AC-001**: Command-line interface works as specified

- `-r PATH` installs to specified directory
- Default (no flags) installs to current directory
- `-h` displays usage information

**AC-002**: `.github/` directory installs completely

- All 8 agent files present in target
- `copilot-instructions.md` present and readable
- Existing `copilot-instructions.md` backed up with timestamp

**AC-003**: JSON merge succeeds without conflicts

- Senate settings added to target `settings.json` with markers
- Senate keybindings added to target `keybindings.json` with markers
- Existing target settings/keybindings preserved
- Resulting files are valid JSONC

**AC-004**: Conflict detection works correctly

- Setting key conflicts detected in `settings.json`
- Keyboard shortcut conflicts detected in `keybindings.json`
- ALL conflicts reported in error message
- No files modified when conflicts exist

**AC-005**: Rollback is complete and accurate

- All backed-up files restored to original locations
- Partially copied files removed
- Empty directories created during installation removed
- Target directory state matches pre-installation exactly

**AC-006**: User feedback is clear and helpful

- Progress messages during installation
- Success message shows installed structure
- Error messages specify exact conflicts with resolution guidance
- Rollback confirmation displayed

**AC-007**: Backup files are created properly

- Timestamp format: `YYYYMMDD-HHMMSS`
- Backups created before any modifications
- Backup file paths reported to user

**AC-008**: Installation is truly atomic

- Test: Introduce conflict midway through installation
- Result: No changes persist, complete rollback occurs

**AC-009**: Comment markers enable manual removal

- Senate settings clearly delimited in merged files
- User can manually delete marked sections
- Documented in success message

---

## 7. Dependencies & Assumptions

**Dependencies**:

- Bash 3.2+ (macOS default)
- `jq` command-line JSON processor
- Standard Unix utilities: `cp`, `mkdir`, `mv`, `rm`, `date`
- Source files must be present in `src/.github/` and `src/.vscode/`

**Assumptions**:

- User has write permissions to target directory
- Target directory exists (validation occurs, but user creates if needed)
- VS Code accepts JSONC format in `.vscode/` directory (standard behavior)
- Comment syntax `// ...` is valid in VS Code settings and keybindings (confirmed)
- User understands basic command-line operations
- Git validation is NOT required (target can be any directory)

**Constraints**:

- Bash script only (no Python, Node.js, or other runtime dependencies)
- macOS-specific (bash 3.2 compatibility, no Linux-specific features)
- Single repository installation only
- Top-level key conflict detection only (no deep merging)

---

## 8. Out of Scope

**Explicitly NOT included in this PRD**:

- Multi-repository workspace support (roadmap item, requires workspace-level installation strategy)
- Automated uninstall script (future enhancement)
- Deep JSON merging (nested object conflict resolution)
- Windows/Linux support (future platform expansion)
- Git repository validation or hooks
- Interactive conflict resolution during installation
- Configuration migration from old instruction-based system
- Web-based or GUI installer
- Remote installation (must run locally)
- Version management or update mechanism

---

## 9. Success Metrics

**Installation Success Rate**:

- Target: 100% success for conflict-free installations
- Measurement: Test with 10 diverse target configurations

**Rollback Accuracy**:

- Target: 100% state restoration on conflicts
- Measurement: Binary comparison of pre/post-rollback directory states

**User Satisfaction**:

- Target: Users understand what was installed and why
- Measurement: Success message clarity, post-installation surveys

**Error Message Clarity**:

- Target: Users can resolve conflicts independently
- Measurement: Error messages specify exact conflicts and resolution steps

**Agent Activation**:

- Target: All agents immediately usable after installation
- Measurement: Open VS Code, invoke `@socrates`, confirm response

---

## 10. Testing Strategy

### 10.1 Test Scenarios

**TS-001**: Clean installation (no existing .vscode/)  
**TS-002**: Installation with existing settings (no conflicts)  
**TS-003**: Installation with setting key conflicts  
**TS-004**: Installation with keybinding shortcut conflicts  
**TS-005**: Installation with conflicts in both files  
**TS-006**: Re-installation over existing Senate installation  
**TS-007**: Installation to non-git directory  
**TS-008**: Installation to current directory (default)  
**TS-009**: Installation with malformed source JSON  
**TS-010**: Installation with malformed target JSON  
**TS-011**: Rollback verification (state comparison)  
**TS-012**: Backup file creation and naming  

### 10.2 Validation

- Manual testing on macOS 14+ (Sonoma)
- VS Code 1.107+ verification
- Agent invocation testing post-installation
- Bash syntax validation with ShellCheck
- JSON merge logic unit testing

---

## 11. Documentation Requirements

**DR-001**: Update `README.md` with:

- New installation command examples
- Explanation of JSON merge behavior
- Conflict resolution guidance
- Backup file location information

**DR-002**: Inline script comments for:

- JSON merge algorithm
- Conflict detection logic
- Rollback procedure
- Backup file naming convention

**DR-003**: Success message includes:

- Installed structure tree
- Agent activation instructions
- Reference to `copilot-instructions.md`
- Backup file locations

---

## 12. Security Considerations

**SC-001**: File permissions preservation

- Maintain original file permissions during backup/restore
- Don't elevate privileges unnecessarily

**SC-002**: Path traversal prevention

- Validate `TARGET` path doesn't contain `..` or symlink attacks
- Use absolute paths internally after validation

**SC-003**: Backup file protection

- Backups created with same permissions as originals
- Timestamp prevents backup overwrites

**SC-004**: JSON parsing safety

- Use `jq` for parsing (prevents shell injection)
- Validate JSON structure before processing

---

## 13. Future Enhancements (Roadmap)

**FE-001**: Automated uninstall script
**FE-002**: Multi-repository workspace support
**FE-003**: Interactive conflict resolution wizard
**FE-004**: Deep JSON merging with nested object support
**FE-005**: Cross-platform support (Linux, Windows)
**FE-006**: Update mechanism (version detection and migration)
**FE-007**: Installation dry-run mode (`--dry-run` flag)
**FE-008**: Verbose mode for debugging (`--verbose` flag)
**FE-009**: Force mode to overwrite conflicts (`--force` flag)

---

## Status

**Current Phase**: Requirements Definition  
**Next Phase**: Architectural Design  
**Blocked By**: Approval of this PRD
