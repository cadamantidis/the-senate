#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BACKUP_DIR="$HOME/.claude/backups/install_$(date +%Y%m%d_%H%M%S)"

link_file() {
  local src="$1"
  local dest="$2"

  if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ "$(readlink -f "$dest")" == "$(readlink -f "$src")" ]]; then
      echo "  already linked: $dest"
      return
    fi
    mkdir -p "$BACKUP_DIR"
    mv "$dest" "$BACKUP_DIR/"
    echo "  backed up: $dest -> $BACKUP_DIR/$(basename "$dest")"
  fi

  ln -s "$src" "$dest"
  echo "  linked: $dest -> $src"
}

# Remove symlinks that point into this repo but whose target no longer exists.
# Pruning considers only links under REPO_DIR.
prune_dangling() {
  local dir="$1"
  local link target
  [[ -d "$dir" ]] || return 0
  for link in "$dir"/*; do
    [[ -L "$link" ]] || continue
    target="$(readlink "$link")"
    [[ "$target" == "$REPO_DIR/"* ]] || continue
    [[ -e "$link" ]] && continue
    rm "$link"
    echo "  pruned dangling: $link -> $target"
  done
}

echo "Installing Senate configuration into ~/.claude/..."

# 0. Prune dangling links left by files this repo no longer ships
prune_dangling "$HOME/.claude/agents"
prune_dangling "$HOME/.claude/lenses"
prune_dangling "$HOME/.claude/skills/senate"
# Also sweeps ~/.claude/skills itself, which clears the senate-doctrine link an
# earlier revision of this script created. Links owned by other repos are skipped.
prune_dangling "$HOME/.claude/skills"

# 1. Agents: symlink each .md file to ~/.claude/agents/
mkdir -p "$HOME/.claude/agents"
for agent in "$REPO_DIR/agents/"*.md; do
  # An unmatched glob expands to the literal pattern string, not nothing, so
  # guard against a genuinely empty agents/ directory here.
  [[ -e "$agent" ]] || continue
  link_file "$agent" "$HOME/.claude/agents/$(basename "$agent")"
done

# 2. Lenses: create ~/.claude/lenses/ and symlink each .md
mkdir -p "$HOME/.claude/lenses"
for lens in "$REPO_DIR/lenses/"*.md; do
  [[ -e "$lens" ]] || continue
  link_file "$lens" "$HOME/.claude/lenses/$(basename "$lens")"
done

# 3. Skills: create ~/.claude/skills/senate/ and symlink each .md
mkdir -p "$HOME/.claude/skills/senate"
for skill in "$REPO_DIR/skills/"*.md; do
  [[ -e "$skill" ]] || continue
  link_file "$skill" "$HOME/.claude/skills/senate/$(basename "$skill")"
done

# 4. Doctrine skill: symlink SKILL.md into ~/.claude/skills/senate/ so the
#    directory Claude Code discovers is named `senate` (invoked as /senate),
#    with the step 3 reference .md files sitting beside it as supporting files
#    the skill points to. Step 3 already created the directory.
link_file "$REPO_DIR/skills/senate/SKILL.md" "$HOME/.claude/skills/senate/SKILL.md"

# Link <dest> to the literal absolute path <src>, which may not exist yet.
# link_file compares `readlink -f` of both ends, which cannot be trusted for
# a target that is not there yet, so this compares the link's own literal
# target instead. Same conventions as link_file: an existing link to the
# same place is left alone ("already linked"), anything else is moved into
# $BACKUP_DIR before the new link is made. Never removes anything.
link_absolute() {
  local src="$1"
  local dest="$2"

  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    echo "  already linked: $dest -> $src"
    return
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    mkdir -p "$BACKUP_DIR"
    mv "$dest" "$BACKUP_DIR/"
    echo "  backed up: $dest -> $BACKUP_DIR/$(basename "$dest")"
  fi

  ln -s "$src" "$dest"
  echo "  linked: $dest -> $src"
}

# 5. Launcher: ~/.claude/bin/senate-launch.sh becomes a convenience symlink,
#    for the human, to the PUBLISHED launcher (D30, TSD 2.40.1 C1'). The
#    published copy lives root-owned under /usr/local/libexec/senate/, is
#    written only by `sudo deploy/claude/senate-arm.sh`, and is the path both
#    guarded seats' Bash allow-lists and the seat sandbox's excludedCommands
#    name. This link NEVER points into a worktree: a worktree copy is
#    writable by sandboxed subagents, and the path is exempted from the
#    sandbox. Until the core is published the link dangles, which is safe --
#    nothing launches through it -- and this script says so.
PUBLISHED_LAUNCHER="/usr/local/libexec/senate/senate-launch.sh"
mkdir -p "$HOME/.claude/bin"
link_absolute "$PUBLISHED_LAUNCHER" "$HOME/.claude/bin/senate-launch.sh"
if [[ ! -x "$PUBLISHED_LAUNCHER" ]]; then
  echo "  note: $PUBLISHED_LAUNCHER is not published yet. Publish reviewed main with:"
  echo "        sudo deploy/claude/senate-arm.sh --commit <sha on origin/main>"
fi

echo "Done."
