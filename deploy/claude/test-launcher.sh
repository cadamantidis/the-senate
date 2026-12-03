#!/bin/bash
# Offline checks that help and invalid selections never call a runtime.
set -euo pipefail

root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
launcher="$root/deploy/claude/senate-launch.sh"
mkdir -p "$root/.scratch"
fixture=$(mktemp -d "$root/.scratch/claude-launcher.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
mkdir "$fixture/bin" "$fixture/home" "$fixture/state"

export SENATE_TEST_RUNTIME_SENTINEL="$fixture/unexpected-runtime"
for name in claude orca sudo; do
    cat > "$fixture/bin/$name" <<'STUB'
#!/bin/sh
printf 'called\n' >> "$SENATE_TEST_RUNTIME_SENTINEL"
exit 91
STUB
    chmod +x "$fixture/bin/$name"
done

invoke() {
    env HOME="$fixture/home" XDG_STATE_HOME="$fixture/state" \
        PATH="$fixture/bin:$PATH" /bin/bash "$launcher" "$@"
}

assert_refused() {
    if invoke "$@" >"$fixture/stdout" 2>"$fixture/stderr"; then
        printf 'Unexpected launch for arguments: %s\n' "$*" >&2
        exit 1
    fi
    [ -s "$fixture/stderr" ]
    [ ! -e "$SENATE_TEST_RUNTIME_SENTINEL" ]
}

invoke --help >"$fixture/help"
grep -q -- '--worktree' "$fixture/help"
grep -q -- '--permission-mode' "$fixture/help"
[ ! -e "$SENATE_TEST_RUNTIME_SENTINEL" ]
assert_refused unknown --worktree current
assert_refused architect --unknown-option
assert_refused architect --worktree current --effort unknown
printf '%s\n' 'Launcher help and three fail-before-runtime checks passed.'
