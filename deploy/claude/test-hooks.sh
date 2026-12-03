#!/bin/sh
# Offline policy checks for the shipped hook programs.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")" && pwd)

assert_verdict() {
    expected=$1
    name=$2
    request=$3
    actual=0
    output=$(printf '%s\n' "$request" | "$ROOT/guards/guard-$name.sh" 2>&1) || actual=$?
    if [ "$actual" -ne "$expected" ]; then
        printf '%s\n' "$name returned $actual, expecting $expected" "$output" >&2
        exit 1
    fi
}

for role in architect foreman; do
    for hook in agent bash write; do
        path="$ROOT/guards/guard-$role-$hook.sh"
        [ -x "$path" ]
        /bin/sh -n "$path"
        assert_verdict 2 "$role-$hook" '{}'
    done
    assert_verdict 0 "$role-agent" '{"tool_input":{"subagent_type":"coder"}}'
    assert_verdict 2 "$role-agent" '{"tool_input":{"subagent_type":"unknown"}}'
    assert_verdict 0 "$role-write" '{"tool_input":{"file_path":"docs/design/fixture.md"}}'
    assert_verdict 2 "$role-write" '{"tool_input":{"file_path":"source.py"}}'
    assert_verdict 0 "$role-bash" '{"tool_input":{"command":"orca status --json"}}'
    assert_verdict 2 "$role-bash" '{"tool_input":{"command":"echo fixture"}}'
done

assert_verdict 2 architect-agent '{"tool_input":{"subagent_type":"code-reviewer"}}'
assert_verdict 0 foreman-agent '{"tool_input":{"subagent_type":"code-reviewer"}}'
printf '%s\n' '20 public hook policy checks passed.'
