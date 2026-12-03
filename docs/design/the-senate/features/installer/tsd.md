# Technical Specification Document (TSD)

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
**Owner**: Architect  
**Date**: December 11, 2025  
**References**: PRD: [prd.md](prd.md)

---

## 1. Architecture Overview

### 1.1 System Design Philosophy

The modernized `install.sh` follows a **transactional, state-tracked architecture** with these core principles:

1. **Fail Fast**: Validate all prerequisites before touching any files
2. **State Tracking**: Record every change for reliable rollback
3. **Atomic Operations**: All-or-nothing installation semantics
4. **Clear Reporting**: User understands what's happening at each step

### 1.2 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     install.sh Entry Point                   │
│  • Parse arguments (-r, -h)                                  │
│  • Initialize global state tracking                          │
│  • Display banner                                            │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Phase 1: Pre-Installation Validation            │
│  • Check jq installation                                     │
│  • Verify source directory structure                         │
│  • Validate source JSON files                                │
│  • Verify target directory exists                            │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Phase 2: Backup & State Tracking                │
│  • Track initial directory existence                         │
│  • Backup existing .github/copilot-instructions.md           │
│  • Backup existing .vscode/*.json files                      │
│  • Record backup locations in state                          │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Phase 3: Conflict Detection                     │
│  • Parse source & target settings.json                       │
│  • Detect top-level key conflicts                            │
│  • Parse source & target keybindings.json                    │
│  • Detect keyboard shortcut conflicts (key match only)       │
│  • If conflicts: Report & trigger rollback                   │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Phase 4: Installation                           │
│  • Copy .github/ directory wholesale                         │
│  • Merge settings.json with comment markers                  │
│  • Merge keybindings.json with comment markers               │
│  • Validate resulting JSON files                             │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Phase 5: Success Reporting                      │
│  • Display installation summary                              │
│  • Show installed structure tree                             │
│  • Provide next steps                                        │
│  • Clear state tracking                                      │
└─────────────────────────────────────────────────────────────┘

                        │ (on any error)
                        ▼
┌─────────────────────────────────────────────────────────────┐
│              Error Handler: Rollback                         │
│  • Restore all backed-up files                               │
│  • Remove partial .github/ installation                      │
│  • Remove directories created during installation            │
│  • Report rollback completion                                │
│  • Exit with appropriate error code                          │
└─────────────────────────────────────────────────────────────┘
```

### 1.3 State Tracking Design

The script maintains a global state structure to enable complete rollback:

```bash
# Global state arrays (declare -a for indexed arrays)
declare -a CREATED_DIRS=()      # Directories created during installation
declare -a BACKUP_FILES=()      # Format: "backup_path:original_path"
declare -a INSTALLED_FILES=()   # Files created during installation

# Tracking functions
track_created_dir() {
    # Add directory to CREATED_DIRS if it didn't exist before
    [[ -d "$1" ]] || CREATED_DIRS+=("$1")
}

track_backup() {
    # Record backup file and original location
    BACKUP_FILES+=("$1:$2")
}

track_installed_file() {
    # Record newly installed file for rollback
    INSTALLED_FILES+=("$1")
}
```

---

## 2. Module Breakdown

### 2.1 Argument Parsing Module

**Function**: `parse_arguments()`

**Purpose**: Parse command-line flags and set global variables

**Implementation**:

```bash
# Global variables
TARGET="."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="${SCRIPT_DIR}/src"

parse_arguments() {
    while getopts "r:h" opt; do
        case "${opt}" in
            r)
                TARGET="${OPTARG}"
                ;;
            h)
                show_usage
                exit 0
                ;;
            *)
                show_usage
                exit 1
                ;;
        esac
    done
}

show_usage() {
    cat <<EOF
╔════════════════════════════════════════╗
║  The Senate - Agent Installer          ║
╚════════════════════════════════════════╝

Usage: $0 [-r PATH] [-h]

Options:
  -r PATH    Install to repository at PATH
             (defaults to current directory)
  -h         Show this help message

Examples:
  $0                       # Install to current directory
  $0 -r /path/to/repo      # Install to specific repository

EOF
}
```

**Exit Codes**: 0 (success), 1 (invalid arguments)

---

### 2.2 Validation Module

**Function**: `validate_prerequisites()`

**Purpose**: Check all requirements before touching any files

**Validation Checklist**:

1. ✓ `jq` command available
2. ✓ Source directory exists (`src/.github/`, `src/.vscode/`)
3. ✓ Source JSON files valid
4. ✓ Target directory exists
5. ✓ 8 agent files present in source

**Implementation**:

```bash
validate_prerequisites() {
    log_step "Validating prerequisites..."
    
    # Check jq installation
    if ! command -v jq &> /dev/null; then
        error_exit 1 "jq is required but not installed" \
            "Install with: brew install jq"
    fi
    
    # Verify source directory structure
    if [[ ! -d "${SOURCE_DIR}/.github/agents" ]]; then
        error_exit 1 "Source directory missing: ${SOURCE_DIR}/.github/agents"
    fi
    
    if [[ ! -d "${SOURCE_DIR}/.vscode" ]]; then
        error_exit 1 "Source directory missing: ${SOURCE_DIR}/.vscode"
    fi
    
    # Verify 8 agent files exist
    local agent_count
    agent_count=$(find "${SOURCE_DIR}/.github/agents" -name "*.agent.md" | wc -l)
    if [[ ${agent_count} -ne 8 ]]; then
        error_exit 1 "Expected 8 agent files, found ${agent_count}"
    fi
    
    # Validate source JSON files
    validate_json_file "${SOURCE_DIR}/.vscode/settings.json" "Source settings.json"
    validate_json_file "${SOURCE_DIR}/.vscode/keybindings.json" "Source keybindings.json"
    
    # Verify target directory exists
    if [[ ! -d "${TARGET}" ]]; then
        error_exit 2 "Target directory does not exist: ${TARGET}"
    fi
    
    log_success "Prerequisites validated"
}

validate_json_file() {
    local file="$1"
    local description="$2"
    
    if [[ ! -f "${file}" ]]; then
        error_exit 1 "${description} not found: ${file}"
    fi
    
    if ! jq empty "${file}" 2>/dev/null; then
        error_exit 3 "${description} is malformed JSON"
    fi
}
```

**Exit Codes**: 
- 1: Missing prerequisites (jq, source files)
- 2: Target directory doesn't exist
- 3: JSON parsing error

---

### 2.3 Backup Module

**Function**: `backup_existing_files()`

**Purpose**: Create timestamped backups of files that will be modified

**Backup Strategy**:

- Timestamp format: `YYYYMMDD-HHMMSS`
- Backup naming: `<filename>-backup-YYYYMMDD-HHMMSS.<ext>`
- Store in same directory as original
- Track in `BACKUP_FILES` array for rollback

**Implementation**:

```bash
backup_existing_files() {
    log_step "Backing up existing files..."
    
    local timestamp
    timestamp=$(date +%Y%m%d-%H%M%S)
    
    # Backup .github/copilot-instructions.md if exists
    local github_instructions="${TARGET}/.github/copilot-instructions.md"
    if [[ -f "${github_instructions}" ]]; then
        local backup_path="${TARGET}/.github/copilot-instructions-backup-${timestamp}.md"
        cp "${github_instructions}" "${backup_path}"
        track_backup "${backup_path}" "${github_instructions}"
        log_info "Backed up: copilot-instructions.md"
    fi
    
    # Backup .vscode/settings.json if exists
    local settings="${TARGET}/.vscode/settings.json"
    if [[ -f "${settings}" ]]; then
        local backup_path="${TARGET}/.vscode/settings-backup-${timestamp}.json"
        cp "${settings}" "${backup_path}"
        track_backup "${backup_path}" "${settings}"
        log_info "Backed up: settings.json"
    fi
    
    # Backup .vscode/keybindings.json if exists
    local keybindings="${TARGET}/.vscode/keybindings.json"
    if [[ -f "${keybindings}" ]]; then
        local backup_path="${TARGET}/.vscode/keybindings-backup-${timestamp}.json"
        cp "${keybindings}" "${backup_path}"
        track_backup "${backup_path}" "${keybindings}"
        log_info "Backed up: keybindings.json"
    fi
    
    log_success "Backups created"
}

track_backup() {
    local backup_path="$1"
    local original_path="$2"
    BACKUP_FILES+=("${backup_path}:${original_path}")
}
```

---

### 2.4 JSON Merge Module

This is the most complex module, handling conflict detection and JSONC generation.

#### 2.4.1 Conflict Detection

**Function**: `detect_conflicts()`

**Purpose**: Check for top-level key conflicts in settings and keyboard shortcut conflicts in keybindings

**Algorithm**:

```
For settings.json:
    1. Extract all top-level keys from source
    2. Extract all top-level keys from target
    3. Find intersection of keys
    4. If intersection non-empty: CONFLICT

For keybindings.json:
    1. Extract all "key" values from source array
    2. Extract all "key" values from target array
    3. Find intersection of key values (case-insensitive)
    4. If intersection non-empty: CONFLICT
```

**Implementation**:

```bash
detect_conflicts() {
    log_step "Detecting JSON conflicts..."
    
    local conflicts_found=false
    local conflict_report=""
    
    # Check settings.json conflicts
    local settings_conflicts
    settings_conflicts=$(detect_settings_conflicts)
    if [[ -n "${settings_conflicts}" ]]; then
        conflicts_found=true
        conflict_report+="Settings Conflicts:\n${settings_conflicts}\n\n"
    fi
    
    # Check keybindings.json conflicts
    local keybinding_conflicts
    keybinding_conflicts=$(detect_keybinding_conflicts)
    if [[ -n "${keybinding_conflicts}" ]]; then
        conflicts_found=true
        conflict_report+="Keybinding Conflicts:\n${keybinding_conflicts}\n"
    fi
    
    if [[ "${conflicts_found}" == true ]]; then
        report_conflicts "${conflict_report}"
        return 4  # Conflict exit code
    fi
    
    log_success "No conflicts detected"
    return 0
}

detect_settings_conflicts() {
    local source_settings="${SOURCE_DIR}/.vscode/settings.json"
    local target_settings="${TARGET}/.vscode/settings.json"
    
    # If target doesn't exist, no conflicts
    [[ ! -f "${target_settings}" ]] && return 0
    
    # Extract top-level keys from both files
    local source_keys
    source_keys=$(jq -r 'keys[]' "${source_settings}" 2>/dev/null | sort)
    
    local target_keys
    target_keys=$(jq -r 'keys[]' "${target_settings}" 2>/dev/null | sort)
    
    # Find intersection (conflicts)
    local conflicts
    conflicts=$(comm -12 <(echo "${source_keys}") <(echo "${target_keys}"))
    
    if [[ -n "${conflicts}" ]]; then
        echo "${conflicts}" | while read -r key; do
            echo "  • ${key}"
        done
    fi
}

detect_keybinding_conflicts() {
    local source_keybindings="${SOURCE_DIR}/.vscode/keybindings.json"
    local target_keybindings="${TARGET}/.vscode/keybindings.json"
    
    # If target doesn't exist, no conflicts
    [[ ! -f "${target_keybindings}" ]] && return 0
    
    # Extract "key" values from both files
    local source_keys
    source_keys=$(jq -r '.[].key' "${source_keybindings}" 2>/dev/null | sort)
    
    local target_keys
    target_keys=$(jq -r '.[].key' "${target_keybindings}" 2>/dev/null | sort)
    
    # Find intersection (conflicts)
    local conflicts
    conflicts=$(comm -12 <(echo "${source_keys}") <(echo "${target_keys}"))
    
    if [[ -n "${conflicts}" ]]; then
        echo "${conflicts}" | while read -r key; do
            # Get command for context
            local source_cmd
            source_cmd=$(jq -r ".[] | select(.key == \"${key}\") | .command" \
                "${source_keybindings}")
            
            local target_cmd
            target_cmd=$(jq -r ".[] | select(.key == \"${key}\") | .command" \
                "${target_keybindings}")
            
            echo "  • ${key} (Senate: ${source_cmd}, Existing: ${target_cmd})"
        done
    fi
}
```

#### 2.4.2 JSON Merging with Comment Markers

**Function**: `merge_json_with_markers()`

**Purpose**: Merge Senate settings into target JSON with clear comment markers

**Marker Format**:

```jsonc
{
  "existing.setting": "value",
  
  // ========== The Senate Settings (Start) ==========
  "senate.setting1": "value1",
  "senate.setting2": "value2"
  // ========== The Senate Settings (End) ==========
}
```

**Implementation Strategy**:

Since `jq` cannot preserve comments or insert them, we'll use a hybrid approach:

1. Use `jq` to extract and validate JSON
2. Use bash string manipulation to insert markers
3. Append Senate settings at end of existing JSON (before closing brace)

**Implementation**:

```bash
merge_settings_json() {
    local source_settings="${SOURCE_DIR}/.vscode/settings.json"
    local target_settings="${TARGET}/.vscode/settings.json"
    local output_file="${target_settings}"
    
    log_step "Merging settings.json..."
    
    # Create .vscode directory if doesn't exist
    if [[ ! -d "${TARGET}/.vscode" ]]; then
        mkdir -p "${TARGET}/.vscode"
        track_created_dir "${TARGET}/.vscode"
    fi
    
    # If target doesn't exist, create with just Senate settings
    if [[ ! -f "${target_settings}" ]]; then
        merge_json_new_file "${source_settings}" "${output_file}" "settings"
        return $?
    fi
    
    # Extract Senate settings (without outer braces)
    local senate_content
    senate_content=$(jq -r 'to_entries | map("  \"\(.key)\": \(.value | tojson)") | join(",\n")' \
        "${source_settings}")
    
    # Read target file, remove closing brace, append Senate settings
    local target_content
    target_content=$(cat "${target_settings}")
    
    # Remove trailing whitespace and closing brace
    target_content="${target_content%\}}"
    target_content="${target_content%"${target_content##*[![:space:]]}"}"
    
    # Add comma if target has content
    if [[ "${target_content}" =~ [^[:space:]] ]]; then
        target_content="${target_content},"
    fi
    
    # Construct merged content
    cat > "${output_file}" <<EOF
${target_content}
  
  // ========== The Senate Settings (Start) ==========
${senate_content}
  // ========== The Senate Settings (End) ==========
}
EOF
    
    # Validate resulting JSON (with comment support)
    if ! validate_jsonc "${output_file}"; then
        error_exit 3 "Failed to create valid merged settings.json"
    fi
    
    track_installed_file "${output_file}"
    log_success "settings.json merged"
}

merge_keybindings_json() {
    local source_keybindings="${SOURCE_DIR}/.vscode/keybindings.json"
    local target_keybindings="${TARGET}/.vscode/keybindings.json"
    local output_file="${target_keybindings}"
    
    log_step "Merging keybindings.json..."
    
    # Create .vscode directory if doesn't exist
    if [[ ! -d "${TARGET}/.vscode" ]]; then
        mkdir -p "${TARGET}/.vscode"
        track_created_dir "${TARGET}/.vscode"
    fi
    
    # If target doesn't exist, create with just Senate keybindings
    if [[ ! -f "${target_keybindings}" ]]; then
        merge_json_new_file "${source_keybindings}" "${output_file}" "keybindings"
        return $?
    fi
    
    # Extract Senate keybindings (array elements)
    local senate_content
    senate_content=$(jq -r '.[] | @json' "${source_keybindings}" | \
        sed 's/^/  /' | \
        paste -sd ',' -)
    
    # Read target file, remove closing bracket
    local target_content
    target_content=$(cat "${target_keybindings}")
    
    # Remove trailing whitespace and closing bracket
    target_content="${target_content%]}"
    target_content="${target_content%"${target_content##*[![:space:]]}"}"
    
    # Add comma if target has content
    if [[ "${target_content}" =~ [\{] ]]; then
        target_content="${target_content},"
    fi
    
    # Construct merged content
    cat > "${output_file}" <<EOF
${target_content}
  
  // ========== The Senate Settings (Start) ==========
${senate_content}
  // ========== The Senate Settings (End) ==========
]
EOF
    
    # Validate resulting JSON
    if ! validate_jsonc "${output_file}"; then
        error_exit 3 "Failed to create valid merged keybindings.json"
    fi
    
    track_installed_file "${output_file}"
    log_success "keybindings.json merged"
}

merge_json_new_file() {
    local source="$1"
    local target="$2"
    local type="$3"  # "settings" or "keybindings"
    
    # Simply copy source with markers
    cat > "${target}" <<EOF
// ========== The Senate Settings (Start) ==========
$(cat "${source}" | sed '1d;$d')  # Remove outer braces/brackets
// ========== The Senate Settings (End) ==========
EOF
    
    # Wrap in appropriate container
    if [[ "${type}" == "settings" ]]; then
        # Wrap in object
        echo "{" > "${target}.tmp"
        cat "${target}" >> "${target}.tmp"
        echo "}" >> "${target}.tmp"
        mv "${target}.tmp" "${target}"
    else
        # Wrap in array
        echo "[" > "${target}.tmp"
        cat "${target}" >> "${target}.tmp"
        echo "]" >> "${target}.tmp"
        mv "${target}.tmp" "${target}"
    fi
    
    validate_jsonc "${target}"
}

validate_jsonc() {
    # VS Code supports comments in JSON, but jq doesn't
    # Strip comments for validation
    local file="$1"
    local stripped
    stripped=$(sed 's|//.*$||g' "${file}")
    
    echo "${stripped}" | jq empty 2>/dev/null
}
```

---

### 2.5 Installation Module

**Function**: `install_github_directory()`

**Purpose**: Copy `.github/` directory wholesale

**Implementation**:

```bash
install_github_directory() {
    log_step "Installing .github/ directory..."
    
    local target_github="${TARGET}/.github"
    
    # Create .github directory if doesn't exist
    if [[ ! -d "${target_github}" ]]; then
        mkdir -p "${target_github}"
        track_created_dir "${target_github}"
    fi
    
    # Copy agents directory
    log_info "Copying agents/ directory (8 files)..."
    cp -r "${SOURCE_DIR}/.github/agents" "${target_github}/"
    track_installed_file "${target_github}/agents"
    
    # Copy copilot-instructions.md
    log_info "Copying copilot-instructions.md..."
    cp "${SOURCE_DIR}/.github/copilot-instructions.md" "${target_github}/"
    track_installed_file "${target_github}/copilot-instructions.md"
    
    # Verify 8 agent files copied
    local installed_count
    installed_count=$(find "${target_github}/agents" -name "*.agent.md" | wc -l)
    if [[ ${installed_count} -ne 8 ]]; then
        error_exit 1 "Installation incomplete: expected 8 agents, found ${installed_count}"
    fi
    
    log_success ".github/ directory installed"
}
```

---

### 2.6 Rollback Module

**Function**: `rollback_installation()`

**Purpose**: Restore pre-installation state on any failure

**Rollback Algorithm**:

```
1. Restore all backed-up files to original locations
2. Remove all installed files (tracked in INSTALLED_FILES)
3. Remove directories created during installation (if now empty)
4. Report rollback status (success/failure)
```

**Implementation**:

```bash
rollback_installation() {
    log_error "Rolling back installation..."
    
    local rollback_failed=false
    
    # Restore backed-up files
    for backup_entry in "${BACKUP_FILES[@]}"; do
        local backup_path="${backup_entry%%:*}"
        local original_path="${backup_entry##*:}"
        
        if [[ -f "${backup_path}" ]]; then
            if mv "${backup_path}" "${original_path}"; then
                log_info "Restored: ${original_path}"
            else
                log_error "Failed to restore: ${original_path}"
                rollback_failed=true
            fi
        fi
    done
    
    # Remove installed files
    for file in "${INSTALLED_FILES[@]}"; do
        if [[ -e "${file}" ]]; then
            if rm -rf "${file}"; then
                log_info "Removed: ${file}"
            else
                log_error "Failed to remove: ${file}"
                rollback_failed=true
            fi
        fi
    done
    
    # Remove created directories (if empty)
    for dir in "${CREATED_DIRS[@]}"; do
        if [[ -d "${dir}" && -z "$(ls -A "${dir}")" ]]; then
            if rmdir "${dir}"; then
                log_info "Removed directory: ${dir}"
            else
                log_error "Failed to remove directory: ${dir}"
                rollback_failed=true
            fi
        fi
    done
    
    if [[ "${rollback_failed}" == true ]]; then
        log_error "Rollback completed with errors"
        return 5  # Critical error
    else
        log_success "Rollback completed successfully"
        return 0
    fi
}
```

**Critical Error Handling**:

If rollback fails, report as critical error (exit code 5) and list problematic files.

---

### 2.7 Reporting Module

**Functions**: User-facing output formatting

#### 2.7.1 Logging Functions

```bash
# Color definitions
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'  # No Color

log_step() {
    echo -e "${BLUE}▶ $1${NC}"
}

log_info() {
    echo -e "  $1"
}

log_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

log_error() {
    echo -e "${RED}✗ $1${NC}" >&2
}

error_exit() {
    local exit_code=$1
    local message=$2
    local help_text="${3:-}"
    
    log_error "${message}"
    [[ -n "${help_text}" ]] && echo -e "  ${help_text}"
    
    # Trigger rollback if state tracking started
    if [[ ${#BACKUP_FILES[@]} -gt 0 || ${#INSTALLED_FILES[@]} -gt 0 ]]; then
        rollback_installation
        local rollback_status=$?
        [[ ${rollback_status} -ne 0 ]] && exit_code=${rollback_status}
    fi
    
    exit "${exit_code}"
}
```

#### 2.7.2 Banner Display

```bash
show_banner() {
    cat <<'EOF'
╔════════════════════════════════════════╗
║  The Senate - Agent Installer          ║
║  Custom Agent Architecture             ║
╚════════════════════════════════════════╝

EOF
}
```

#### 2.7.3 Conflict Reporting

```bash
report_conflicts() {
    local conflict_details="$1"
    
    cat <<EOF

${RED}╔════════════════════════════════════════╗
║  JSON Merge Conflicts Detected         ║
╚════════════════════════════════════════╝${NC}

The following conflicts were found:

${conflict_details}

${YELLOW}Resolution:${NC}
  1. Manually resolve conflicts in existing configuration files
  2. Remove conflicting settings/keybindings if not needed
  3. Re-run installation after resolving conflicts

${YELLOW}Backup files created:${NC}
EOF

    for backup_entry in "${BACKUP_FILES[@]}"; do
        local backup_path="${backup_entry%%:*}"
        echo "  • ${backup_path}"
    done
    
    echo ""
}
```

#### 2.7.4 Success Summary

```bash
show_success_summary() {
    cat <<EOF

${GREEN}╔════════════════════════════════════════╗
║  Installation Complete!                ║
╚════════════════════════════════════════╝${NC}

The following structure has been installed:

  ${TARGET}/.github/
  ├── agents/
  │   ├── socrates.agent.md
  │   ├── analyst.agent.md
  │   ├── architect.agent.md
  │   ├── coder.agent.md
  │   ├── archivist.agent.md
  │   ├── bash-standards.agent.md
  │   ├── documentation-standards.agent.md
  │   └── testing-standards.agent.md
  └── copilot-instructions.md

  ${TARGET}/.vscode/
  ├── settings.json (merged)
  └── keybindings.json (merged)

${BLUE}Next Steps:${NC}
  1. Open VS Code in ${TARGET}
  2. Invoke agents using @ mentions:
     • @socrates (Cmd+Shift+S) - Task design
     • @analyst (Cmd+Shift+A) - Requirements
     • @architect (Cmd+Shift+R) - Design
     • @coder (Cmd+Shift+C) - Implementation
     • @archivist (Cmd+Shift+D) - Documentation
  3. See ${TARGET}/.github/copilot-instructions.md for full documentation

${YELLOW}Backup files created:${NC}
EOF

    for backup_entry in "${BACKUP_FILES[@]}"; do
        local backup_path="${backup_entry%%:*}"
        echo "  • ${backup_path}"
    done
    
    echo ""
}
```

---

## 3. Error Handling Strategy

### 3.1 Exit Codes

| Code | Meaning | Recovery |
|------|---------|----------|
| 0 | Success | N/A |
| 1 | Validation failure | Check prerequisites, ensure source files exist |
| 2 | Target directory not found | Verify path, create directory |
| 3 | JSON parsing error | Fix malformed JSON in source or target |
| 4 | Merge conflict detected | Resolve conflicts manually, re-run |
| 5 | Rollback failure (critical) | Manual intervention required |

### 3.2 Error Scenarios

#### Scenario 1: jq not installed

```
Error: jq is required but not installed
  Install with: brew install jq

Exit Code: 1
```

#### Scenario 2: Setting key conflict

```
JSON Merge Conflicts Detected

Settings Conflicts:
  • chat.viewTitle.enabled

Resolution:
  1. Manually resolve conflicts in existing configuration files
  2. Remove conflicting settings/keybindings if not needed
  3. Re-run installation after resolving conflicts

Exit Code: 4
Rollback: Triggered
```

#### Scenario 3: Keybinding shortcut conflict

```
JSON Merge Conflicts Detected

Keybinding Conflicts:
  • cmd+shift+s (Senate: workbench.action.chat.openChatWithAgent, Existing: workbench.action.files.save)

Resolution:
  1. Manually resolve conflicts in existing configuration files
  2. Remove conflicting settings/keybindings if not needed
  3. Re-run installation after resolving conflicts

Exit Code: 4
Rollback: Triggered
```

#### Scenario 4: Malformed target JSON

```
Error: Failed to parse target settings.json
  File contains invalid JSON syntax
  
Exit Code: 3
```

#### Scenario 5: Rollback failure

```
Rolling back installation...
  Restored: .vscode/settings.json
  Failed to remove: .github/agents (permission denied)

Error: Rollback completed with errors

Exit Code: 5
```

---

## 4. File Operations Details

### 4.1 Directory Creation

**Rules**:
- Create directories only when needed
- Track creation for rollback
- Use `mkdir -p` for parent directory creation

**Implementation**:

```bash
create_directory_if_needed() {
    local dir="$1"
    
    if [[ ! -d "${dir}" ]]; then
        mkdir -p "${dir}"
        track_created_dir "${dir}"
        log_info "Created directory: ${dir}"
    fi
}
```

### 4.2 File Copying

**Strategy**:
- Use `cp -r` for recursive directory copy
- Preserve file permissions
- Track copied files for rollback

**Implementation**:

```bash
copy_with_tracking() {
    local source="$1"
    local target="$2"
    
    cp -r "${source}" "${target}"
    track_installed_file "${target}"
}
```

### 4.3 Backup File Naming

**Format**: `<filename>-backup-YYYYMMDD-HHMMSS.<ext>`

**Examples**:
- `settings.json` → `settings-backup-20251211-143022.json`
- `copilot-instructions.md` → `copilot-instructions-backup-20251211-143022.md`

**Implementation**:

```bash
generate_backup_path() {
    local original="$1"
    local timestamp
    timestamp=$(date +%Y%m%d-%H%M%S)
    
    local dir
    dir=$(dirname "${original}")
    
    local filename
    filename=$(basename "${original}")
    
    local name="${filename%.*}"
    local ext="${filename##*.}"
    
    echo "${dir}/${name}-backup-${timestamp}.${ext}"
}
```

---

## 5. Testing Approach

### 5.1 Test Environment Setup

```bash
# Create test environment
mkdir -p /tmp/senate-test/target
mkdir -p /tmp/senate-test/target/.vscode
mkdir -p /tmp/senate-test/target/.github

# Create test target files
cat > /tmp/senate-test/target/.vscode/settings.json <<'EOF'
{
  "editor.fontSize": 14,
  "workbench.colorTheme": "Dark+"
}
EOF

cat > /tmp/senate-test/target/.vscode/keybindings.json <<'EOF'
[
  {
    "key": "cmd+k",
    "command": "workbench.action.terminal.toggleTerminal"
  }
]
EOF
```

### 5.2 Test Cases

#### TC-001: Clean Installation (No Conflicts)

**Setup**: Fresh directory, no existing `.vscode/` files

**Steps**:
```bash
./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- `.github/agents/` contains 8 files
- `copilot-instructions.md` created
- `settings.json` created with Senate settings
- `keybindings.json` created with Senate shortcuts
- Exit code: 0

**Validation**:
```bash
[[ $(find /tmp/senate-test/target/.github/agents -name "*.agent.md" | wc -l) -eq 8 ]]
[[ -f /tmp/senate-test/target/.vscode/settings.json ]]
jq empty /tmp/senate-test/target/.vscode/settings.json
```

#### TC-002: Merge Without Conflicts

**Setup**: Existing `.vscode/` files with non-conflicting settings

**Steps**:
```bash
# Create target with safe settings
cat > /tmp/senate-test/target/.vscode/settings.json <<'EOF'
{
  "editor.fontSize": 14
}
EOF

./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- Original `editor.fontSize` setting preserved
- Senate settings added with markers
- Backup file created: `settings-backup-YYYYMMDD-HHMMSS.json`
- Exit code: 0

**Validation**:
```bash
# Check original setting preserved
jq -e '.["editor.fontSize"] == 14' /tmp/senate-test/target/.vscode/settings.json

# Check Senate settings present
jq -e '.["github.copilot.chat.customAgents.showOrganizationAndEnterpriseAgents"]' \
    /tmp/senate-test/target/.vscode/settings.json

# Check backup exists
ls /tmp/senate-test/target/.vscode/settings-backup-*.json
```

#### TC-003: Setting Key Conflict Detection

**Setup**: Existing settings with conflicting key

**Steps**:
```bash
# Create conflict: chat.viewTitle.enabled
cat > /tmp/senate-test/target/.vscode/settings.json <<'EOF'
{
  "chat.viewTitle.enabled": false
}
EOF

./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- Error message lists `chat.viewTitle.enabled` conflict
- No files modified
- Backup restored
- Exit code: 4

**Validation**:
```bash
# Original file unchanged
jq -e '.["chat.viewTitle.enabled"] == false' \
    /tmp/senate-test/target/.vscode/settings.json

# No Senate settings added
! jq -e '.["github.copilot.chat.customAgents.showOrganizationAndEnterpriseAgents"]' \
    /tmp/senate-test/target/.vscode/settings.json
```

#### TC-004: Keybinding Conflict Detection

**Setup**: Existing keybinding with conflicting shortcut

**Steps**:
```bash
# Create conflict: cmd+shift+s
cat > /tmp/senate-test/target/.vscode/keybindings.json <<'EOF'
[
  {
    "key": "cmd+shift+s",
    "command": "workbench.action.files.save"
  }
]
EOF

./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- Error message lists `cmd+shift+s` conflict
- Shows both commands (Senate and existing)
- No files modified
- Exit code: 4

**Validation**:
```bash
# Original keybinding unchanged
jq -e '.[0].command == "workbench.action.files.save"' \
    /tmp/senate-test/target/.vscode/keybindings.json

# No Senate keybindings added
[[ $(jq 'length' /tmp/senate-test/target/.vscode/keybindings.json) -eq 1 ]]
```

#### TC-005: Complete Rollback Verification

**Setup**: Introduce conflict midway

**Steps**:
```bash
# Create state
mkdir -p /tmp/senate-test/target-rollback/.vscode
echo '{"test": "value"}' > /tmp/senate-test/target-rollback/.vscode/settings.json

# Record checksums before
md5sum /tmp/senate-test/target-rollback/.vscode/settings.json > /tmp/before.md5

# Install with conflict
cat > /tmp/senate-test/target/.vscode/settings.json <<'EOF'
{
  "chat.viewTitle.enabled": false
}
EOF
./install.sh -r /tmp/senate-test/target-rollback

# Verify checksum matches
md5sum /tmp/senate-test/target-rollback/.vscode/settings.json > /tmp/after.md5
diff /tmp/before.md5 /tmp/after.md5
```

**Expected Result**:
- Checksums match (exact restoration)
- No leftover Senate files
- Exit code: 4

#### TC-006: jq Dependency Check

**Setup**: Temporarily hide jq

**Steps**:
```bash
export PATH="/tmp/empty:${PATH}"
./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- Error: "jq is required but not installed"
- Helpful message: "Install with: brew install jq"
- No files modified
- Exit code: 1

#### TC-007: Malformed Source JSON

**Setup**: Corrupt source JSON file

**Steps**:
```bash
# Temporarily corrupt source
cp src/.vscode/settings.json src/.vscode/settings.json.backup
echo "{invalid json" > src/.vscode/settings.json

./install.sh -r /tmp/senate-test/target

# Restore
mv src/.vscode/settings.json.backup src/.vscode/settings.json
```

**Expected Result**:
- Error: "Source `settings.json` is malformed JSON"
- No files modified
- Exit code: 3

#### TC-008: Malformed Target JSON

**Setup**: Corrupt target JSON file

**Steps**:
```bash
echo "{invalid json" > /tmp/senate-test/target/.vscode/settings.json
./install.sh -r /tmp/senate-test/target
```

**Expected Result**:
- Error message about malformed target JSON
- Backup created before error
- No merge attempted
- Exit code: 3

### 5.3 Validation Commands

**Verify 8 Agent Files**:
```bash
count=$(find "${TARGET}/.github/agents" -name "*.agent.md" | wc -l)
[[ ${count} -eq 8 ]] || echo "Error: Expected 8 agents, found ${count}"
```

**Verify JSON Validity**:
```bash
jq empty "${TARGET}/.vscode/settings.json" || echo "Invalid settings.json"
jq empty "${TARGET}/.vscode/keybindings.json" || echo "Invalid keybindings.json"
```

**Verify Comment Markers Present**:
```bash
grep -q "The Senate Settings (Start)" "${TARGET}/.vscode/settings.json"
grep -q "The Senate Settings (End)" "${TARGET}/.vscode/settings.json"
```

**Verify Backup Files Created**:
```bash
ls -1 "${TARGET}/.vscode/"*-backup-*.json
ls -1 "${TARGET}/.github/"*-backup-*.md
```

**Verify Complete Rollback**:
```bash
# Compare directory states
diff -r /tmp/pre-install-state /tmp/post-rollback-state
```

---

## 6. Implementation Plan (IPD)

This section will be expanded into a detailed Implementation Plan Document (IPD) in `remaining-ipd.md`.

### High-Level Phase Overview

**Phase 1: Core Infrastructure**
- Argument parsing
- Global state tracking
- Logging module
- Error handling framework

**Phase 2: Validation & Prerequisites**
- jq dependency check
- Source directory validation
- JSON file validation
- Target directory verification

**Phase 3: Backup System**
- Backup file creation
- Timestamp generation
- State tracking integration

**Phase 4: Conflict Detection**
- Settings key extraction and comparison
- Keybinding key extraction and comparison
- Conflict reporting

**Phase 5: JSON Merging**
- Comment marker insertion
- JSONC generation
- Merge validation

**Phase 6: Installation & Rollback**
- .github/ directory copy
- .vscode/ file merging
- Rollback implementation
- Success reporting

**Phase 7: Testing & Validation**
- Execute all test cases
- Fix bugs and edge cases
- Documentation updates

Each phase will be detailed in the IPD with specific:
- Files to modify/create
- Function signatures
- Pseudocode
- Dependencies on previous phases
- Testing checkpoints

---

## 7. Dependencies & Constraints

### 7.1 External Dependencies

**Required**:
- Bash 3.2+ (macOS default)
- jq 1.5+ (JSON processor)
- Standard Unix utilities: `cp`, `mkdir`, `mv`, `rm`, `date`, `find`, `wc`, `grep`, `sed`, `comm`

**Installation**:
```bash
brew install jq
```

### 7.2 Source File Requirements

**Must exist**:
- `src/.github/agents/*.agent.md` (exactly 8 files)
- `src/.github/copilot-instructions.md`
- `src/.vscode/settings.json` (valid JSON)
- `src/.vscode/keybindings.json` (valid JSON)

### 7.3 Target Requirements

- Target directory must exist
- User must have write permissions
- Sufficient disk space for backups

### 7.4 VS Code Requirements

- VS Code 1.107+ (custom agent support)
- GitHub Copilot extension installed

---

## 8. Security Considerations

### 8.1 Path Validation

**Risk**: Path traversal attacks

**Mitigation**:
```bash
validate_target_path() {
    # Resolve to absolute path
    local abs_path
    abs_path=$(cd "${TARGET}" 2>/dev/null && pwd)
    
    if [[ -z "${abs_path}" ]]; then
        error_exit 2 "Invalid target path: ${TARGET}"
    fi
    
    # Check for suspicious patterns
    if [[ "${abs_path}" =~ \.\. ]]; then
        error_exit 1 "Path traversal detected: ${TARGET}"
    fi
    
    TARGET="${abs_path}"
}
```

### 8.2 File Permission Preservation

**Strategy**: Maintain original file permissions during backup/restore

**Implementation**:
```bash
# cp preserves permissions by default on macOS
cp -p "${source}" "${target}"  # -p preserves mode, ownership, timestamps
```

### 8.3 Backup File Protection

**Strategy**: Create backups with same permissions as originals

**Implementation**: `cp -p` automatically preserves permissions

### 8.4 JSON Injection Prevention

**Risk**: Malicious JSON content in source files

**Mitigation**: Use `jq` for all JSON parsing (prevents shell injection)

```bash
# Safe: jq handles escaping
value=$(jq -r '.key' file.json)

# Unsafe: Direct shell interpolation
# value=$(grep '"key"' file.json | cut -d: -f2)
```

---

## 9. Performance Considerations

### 9.1 Expected Performance

- Validation: < 1 second
- Backup creation: < 1 second
- Conflict detection: < 1 second (jq parsing)
- Installation: < 2 seconds (file copy operations)
- **Total runtime**: < 5 seconds for typical installation

### 9.2 Optimization Strategies

**Minimize jq Invocations**:
```bash
# Bad: Multiple jq calls
for key in $(jq -r 'keys[]' file.json); do
    value=$(jq -r ".\"${key}\"" file.json)
    # ...
done

# Good: Single jq call
jq -r 'to_entries[] | "\(.key)=\(.value)"' file.json
```

**Parallel Operations**: Not applicable (sequential dependency in transactional model)

---

## 10. Future Enhancements

### 10.1 Dry-Run Mode

**Feature**: `--dry-run` flag to preview changes without modifying files

**Implementation**:
```bash
if [[ "${DRY_RUN}" == true ]]; then
    log_info "[DRY RUN] Would copy: ${source} → ${target}"
    return 0
fi
```

### 10.2 Verbose Mode

**Feature**: `--verbose` flag for detailed debugging output

**Implementation**:
```bash
if [[ "${VERBOSE}" == true ]]; then
    set -x  # Enable bash trace
fi
```

### 10.3 Force Mode

**Feature**: `--force` flag to overwrite conflicts

**Implementation**:
```bash
if [[ "${FORCE}" == true ]]; then
    log_warning "Forcing installation (conflicts will be overwritten)"
    # Skip conflict detection
fi
```

### 10.4 Automated Uninstall

**Feature**: `./uninstall.sh` script to remove Senate files

**Implementation Strategy**:
- Parse comment markers to identify Senate settings
- Remove marked sections from JSON files
- Remove `.github/agents/` directory
- Remove `copilot-instructions.md` if Senate-owned

---

## 11. Approval & Next Steps

### 11.1 TSD Review Checklist

- [x] Architecture aligns with PRD requirements
- [x] All 5 design decisions incorporated
- [x] Module breakdown is implementable
- [x] JSON merge algorithm is sound
- [x] Rollback strategy is complete
- [x] Error handling covers all scenarios
- [x] Testing approach is comprehensive
- [x] Security considerations addressed

### 11.2 Questions for User

1. **JSON Merge Position**: Confirmed to append Senate settings at end of existing JSON?
2. **Directory Removal**: Confirmed to only remove directories created during installation?
3. **Conflict Detection**: Confirmed to ignore `when` context in keybindings?
4. **Error Messages**: Are the proposed error formats clear and actionable?

### 11.3 Next Phase

Upon approval, create Implementation Plan Document (IPD) in:
- `docs/design/the-senate/ipds/install-sh-modernization-ipd.md`

Then handoff to **Coder** for implementation.

---

## Summary

This TSD provides a complete technical design for modernizing `install.sh` with:

✓ **Modular architecture** with 7 distinct modules  
✓ **State tracking system** for reliable rollback  
✓ **Intelligent JSON merging** with conflict detection  
✓ **Comprehensive error handling** with 5 exit codes  
✓ **Transactional semantics** (all-or-nothing)  
✓ **Complete test coverage** with 8 test scenarios  
✓ **Security-hardened** path validation and JSON parsing  
✓ **Production-ready** design ready for implementation

**Total Estimated Lines of Code**: ~600 lines of Bash

**Implementation Complexity**: Medium (JSON manipulation, state tracking)

**Testing Effort**: High (8 test scenarios, rollback verification)

---

*End of Technical Specification Document*
