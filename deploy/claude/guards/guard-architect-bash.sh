#!/bin/sh
# senate-guard: orca-allowlist v1
# The seat's PreToolUse guard for the Bash matcher (D30, TSD 2.40.1 C2s).
# Source of truth for the copy senate-arm.sh installs root-owned under
# /usr/local/libexec/senate/; the charter carries a one-line pointer to it.
# Exercised directly by deploy/claude/test-hooks.sh.
export LC_ALL=C
# Read the payload a line at a time but keep only the FIRST line.
# Keep input bounded so the hook can return a definitive verdict promptly.
# whose safety rests on a property of its caller is not a
# boundary. The loop still drains stdin to EOF instead of
# breaking out at line 2 -- draining is now cheap, and it keeps
# the writer from meeting a closed pipe mid-payload.
INPUT=""
LINE_COUNT=0
while IFS= read -r line || [ -n "$line" ]; do
  LINE_COUNT=$((LINE_COUNT + 1))
  if [ "$LINE_COUNT" -eq 1 ]; then
    INPUT="$line"
  fi
done
# F7a: TERSE, CONSTANT-SIZE DENIALS. The three scan denials below
# (this one, the metacharacter scan and the byte-range scan) used
# to restate their own rule inline, at 300-700 bytes each. Every
# denial is a tool_result that lands in the denied session's
# context window and stays there, so a seat that trips a scan
# twice while iterating paid for the rule text twice -- and the
# rule text is the one thing the seat can always go and read
# instead. They now emit a fixed-width tag naming WHICH rule fired
# plus a pointer to the durable write-up, and never the rule's own
# prose or this hook's source. The exit-code contract is
# untouched: 2 is still deny, 0 is still allow, and no scan's
# coverage changed with the message.
if [ "$LINE_COUNT" -gt 1 ]; then
  echo "Senate guard: denied [rule: payload-line-count]. Read docs/design/the-senate/features/orca-native-senate/tsd.md section 4.2 for this rule and how to retry." >&2
  exit 2
fi
# ==== Stage 3, HOISTED above the caller discriminator (D23) ================
# The duplicate-"command"-key count now runs for BOTH callers, before the
# seat/subagent branch, because it is not an allow-list concern: a payload
# carrying two "command": keys is one whose real value this guard cannot
# agree on with the tool's own JSON parser, and a guard that adjudicates a
# different string from the one that runs is a fail-open for either caller.
# Builtins only, so no parser has been consulted yet -- the property section
# 4.2 asks for. Moving it above the metacharacter scan changes which denial
# message a doubly-bad payload gets, never any exit code.

COMMAND_KEY_COUNT=0
REMAINDER="$INPUT"
while :; do
  case "$REMAINDER" in
    *'"command":'*)
      COMMAND_KEY_COUNT=$((COMMAND_KEY_COUNT + 1))
      REMAINDER="${REMAINDER#*\"command\":}"
      ;;
    *)
      break
      ;;
  esac
done
if [ "$COMMAND_KEY_COUNT" -gt 1 ]; then
  echo "Senate guard: denied. The tool_input payload contains more than one \"command\" key -- a duplicate key is never legitimate, and this guard does not trust which occurrence a downstream JSON parser would resolve to as the real value. Retry with exactly one command key in the payload." >&2
  exit 2
fi
# ==== Stage 4, HOISTED above the caller discriminator (D23) ================
# Parser DISCOVERY (not parsing) is builtins-only -- a list of [ -x ] tests
# -- and both callers need it, so it is shared. No parser has been RUN at
# this point, which is what section 4.2 requires of everything above it.
#
# Use the root-owned parser paths only.
JSON_PARSER=""
for candidate in /usr/bin/jq /usr/bin/python3; do
  if [ -x "$candidate" ]; then
    JSON_PARSER="$candidate"
    break
  fi
done
if [ -z "$JSON_PARSER" ]; then
  echo "Senate guard: denied. No JSON parser was found at any of its known absolute paths (/usr/bin/jq, /usr/bin/python3) -- fail-closed rather than trusting an approximate extraction." >&2
  exit 2
fi
# Select the policy for the hook caller using the quoted caller field.
case "$INPUT" in
  *'"agent_id"'*) SENATE_CALLER="subagent" ;;
  *)              SENATE_CALLER="seat" ;;
esac

# Subagent shell calls are contained by the operating-system sandbox.
# This hook also denies access to orchestration, the launcher and elevation.
if [ "$SENATE_CALLER" = "subagent" ]; then
  # Resolve tool_input.command with the real parser, on stdin, never argv.
  # Absent, null, or not-a-string denies: a Bash call always carries a
  # command string, so anything else is a shape this guard cannot read and
  # it fails closed rather than scanning an approximation.
  case "$JSON_PARSER" in
    */jq)
      SUB_COMMAND="$(printf '%s' "$INPUT" | "$JSON_PARSER" -e -r 'if (.tool_input|type) == "object" and (.tool_input.command|type) == "string" then .tool_input.command else empty end' 2>/dev/null)"
      SUB_STATUS=$?
      ;;
    */python3)
      SUB_COMMAND="$(printf '%s' "$INPUT" | "$JSON_PARSER" -c '
import json, sys
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
ti = data.get("tool_input") if isinstance(data, dict) else None
cmd = ti.get("command") if isinstance(ti, dict) else None
if not isinstance(cmd, str):
    sys.exit(1)
sys.stdout.write(cmd)
' 2>/dev/null)"
      SUB_STATUS=$?
      ;;
    *)
      SUB_COMMAND=""
      SUB_STATUS=1
      ;;
  esac
  # K8: the parser's status is captured on its own line and tested here. It
  # never becomes this hook's exit status, and no parser call is the last
  # statement of this branch.
  if [ "$SUB_STATUS" -ne 0 ]; then
    echo "Senate guard (subagent deny-list): denied. tool_input.command could not be resolved to a JSON string by the parser at $JSON_PARSER -- it is absent, null, or not a string, or the payload is not valid JSON." >&2
    exit 2
  fi
  if [ -z "$SUB_COMMAND" ]; then
    echo "Senate guard (subagent deny-list): denied. tool_input.command is empty." >&2
    exit 2
  fi
  SUB_DENY=""
  SUB_RULE=""
  # 1. `orca` as a word, over the RESOLVED command. The spec is the ERE
  #      (^|[^A-Za-z0-9_./-])orca([ \t]|$)
  #    written below with [[:blank:]] for [ \t]: inside a POSIX bracket
  #    expression \t is a backslash and a letter t, not a tab, so the literal
  #    spelling would match `orcat` and miss `orca<TAB>`. Under LC_ALL=C
  #    [[:blank:]] is exactly space and tab. grep is line-oriented, so every
  #    line of a multi-line command is a separate subject: ^ and $ match at
  #    each newline, which makes a newline a boundary on BOTH sides of the
  #    word -- `x<NL>orca status` and `orca<NL>...` deny. The path segment
  #    /orca/ in a worktree path does not match (the preceding / is in the
  #    excluded class), nor does ./orca: a path-invoked orca is not exempted
  #    by the sandbox (E9) and so is left to it. /usr/bin/grep by absolute
  #    path, root-owned, like the parsers. Its status is captured and tested
  #    (K8): 0 is a match, 1 is no match, anything else fails closed.
  #    CASE-INSENSITIVE (-i; D30 review B): the default macOS volume is
  #    case-insensitive, so ORCA, Orca and oRcA all find the orca binary on
  #    PATH, and none of them is the literal word the sandbox exemption
  #    names. Under LC_ALL=C, -i folds ASCII letters only. The excluded
  #    class already holds both cases, so /ORCA/ and /Orca/ path segments
  #    still pass.
  printf '%s\n' "$SUB_COMMAND" | /usr/bin/grep -Eiq '(^|[^A-Za-z0-9_./-])orca([[:blank:]]|$)'
  ORCA_WORD_STATUS=$?
  case "$ORCA_WORD_STATUS" in
    0)
      SUB_RULE="subagent-orca-word"
      SUB_DENY="A literal orca command would run outside the sandbox with the Orca credential (E8, E10); a subagent reports by returning, never through orca."
      ;;
    1) ;;
    *)
      SUB_RULE="subagent-orca-word"
      SUB_DENY="The orca-word scan could not run (grep exited $ORCA_WORD_STATUS), so this fails closed."
      ;;
  esac
  if [ -z "$SUB_DENY" ]; then
    case "$SUB_COMMAND" in
      # 2. The Senate launcher at its installed path (old rule 7). It execs
      #    claude with a charter of its own choosing, so it creates a
      #    security context by exactly D18's test. It is allow-listed for
      #    the two coordinator seats on purpose; an implementer launching a
      #    seat would invert the road's direction and evade the depth cap.
      #    ACCEPTED FALSE DENIALS: a commit message naming "senate-launch.sh"
      #    in prose (routine for an implementer working on this feature).
      #    Recovery: write the message to a file with the Write tool and run
      #    `git commit -F <file>` -- that command string carries none of the
      #    literals this guard scans.
      *"senate-launch.sh"*)
        SUB_RULE="subagent-launcher"
        SUB_DENY="The Senate launcher execs a new claude session with a charter it selects; dispatching a seat is not an implementer's move."
        ;;
      # 3. sudo (old rule 10), the literal answer to D18's question.
      sudo|"sudo "*|*" sudo"|*" sudo "*)
        SUB_RULE="subagent-sudo"
        SUB_DENY="sudo creates a security context by definition."
        ;;
    esac
  fi
  if [ -n "$SUB_DENY" ]; then
    echo "Senate guard (subagent, D30): denied [rule: $SUB_RULE]. $SUB_DENY Read docs/design/the-senate/features/orca-native-senate/tsd.md section 2.40. Ask your dispatcher to take this step, or report it upward as friction." >&2
    exit 2
  fi
  exit 0
fi

# F7b MOVED THE METACHARACTER SCAN OUT OF HERE. It used to run at
# this point, against the whole raw payload; it now runs against
# the PARSER-RESOLVED command, below the extraction. See the block
# marked "F7b" after the empty-command check.
#
# THE BYTE-RANGE SCAN STAYS HERE, ON THE WHOLE RAW PAYLOAD, AND
# STAYS AHEAD OF EVERY PARSER. That is not an inconsistency with
# F7b; it is the one stage whose position is the control. jq and
# python3 disagree about malformed UTF-8 -- jq is lenient where
# python3 is strict -- so a payload carrying such bytes is one this
# guard and the tool's own parser may read differently, and which
# of the two discovered parsers happens to be installed would
# otherwise decide the verdict. Refusing the bytes before any
# parser runs makes the two agree by making the question moot.
# Moving this below the extraction would reintroduce exactly that
# divergence, which is why F7b narrowed the scan next to it and not
# this one.
case "$INPUT" in
  *[!\ -~]*)
    echo "Senate guard: denied [rule: payload-byte-range]. Read docs/design/the-senate/features/orca-native-senate/tsd.md section 4.2 for this rule and how to retry." >&2
    exit 2
    ;;
esac
case "$JSON_PARSER" in
  */jq)
    COMMAND_TYPE="$(printf '%s' "$INPUT" | "$JSON_PARSER" -r '.tool_input.command? | type' 2>/dev/null)"
    COMMAND_TYPE_STATUS=$?
    ;;
  */python3)
    COMMAND_TYPE="$(printf '%s' "$INPUT" | "$JSON_PARSER" -c '
import json, sys
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
ti = data.get("tool_input") if isinstance(data, dict) else None
cmd = ti.get("command") if isinstance(ti, dict) else None
if isinstance(cmd, bool):
    print("boolean")
elif isinstance(cmd, str):
    print("string")
elif cmd is None:
    print("null")
elif isinstance(cmd, (int, float)):
    print("number")
elif isinstance(cmd, list):
    print("array")
elif isinstance(cmd, dict):
    print("object")
else:
    print("unknown")
' 2>/dev/null)"
    COMMAND_TYPE_STATUS=$?
    ;;
  *)
    COMMAND_TYPE=""
    COMMAND_TYPE_STATUS=1
    ;;
esac
if [ "$COMMAND_TYPE_STATUS" -ne 0 ]; then
  echo "Senate guard: denied. The tool_input payload could not be parsed as JSON by the JSON parser found at $JSON_PARSER." >&2
  exit 2
fi
if [ "$COMMAND_TYPE" != "string" ]; then
  echo "Senate guard: denied. tool_input.command is absent, null, or not a string (resolved by a real JSON parser)." >&2
  exit 2
fi
case "$JSON_PARSER" in
  */jq)
    VALUE="$(printf '%s' "$INPUT" | "$JSON_PARSER" -r '.tool_input.command' 2>/dev/null)"
    VALUE_STATUS=$?
    ;;
  */python3)
    VALUE="$(printf '%s' "$INPUT" | "$JSON_PARSER" -c '
import json, sys
try:
    data = json.load(sys.stdin)
    sys.stdout.write(data["tool_input"]["command"])
except Exception:
    sys.exit(1)
' 2>/dev/null)"
    VALUE_STATUS=$?
    ;;
  *)
    VALUE=""
    VALUE_STATUS=1
    ;;
esac
if [ "$VALUE_STATUS" -ne 0 ]; then
  echo "Senate guard: denied. tool_input.command could not be re-read as a string by the JSON parser after being typed as one." >&2
  exit 2
fi
if [ -z "$VALUE" ]; then
  echo "Senate guard: denied. tool_input.command is empty." >&2
  exit 2
fi
# Inspect the resolved command separately from its surrounding payload.
case "$VALUE" in
  *'$'*|*'`'*|*'>'*|*'<'*|*'|'*|*';'*|*'&'*|*'\n'*|*'\r'*|*'\u'*|*'\x'*)
    echo "Senate guard: denied [rule: command-metacharacter]. Read docs/design/the-senate/features/orca-native-senate/tsd.md section 4.2 for this rule and how to retry." >&2
    exit 2
    ;;
esac
# Check the decoded command for printable ASCII before matching it.
case "$VALUE" in
  *[!\ -~]*)
    echo "Senate guard: denied [rule: command-byte-range]. Read docs/design/the-senate/features/orca-native-senate/tsd.md section 4.2 for this rule and how to retry." >&2
    exit 2
    ;;
esac
case "$VALUE" in
  " "*|"	"*)
    echo "Senate guard: denied. Leading whitespace before the command is not permitted." >&2
    exit 2
    ;;
esac
# Orchestration binding stays inside the launcher, which validates the
# previously created terminal and its charter.
# D30 (1h.5): the PUBLISHED, root-owned launcher, and the same path the
# seat sandbox exempts ("/usr/local/libexec/senate/senate-launch.sh *" in
# seat-settings.json). Not $HOME/.claude/bin/senate-launch.sh any more:
# that is now a symlink for the human, and any user-owned process could
# re-point it at a writable copy of the launcher.
LAUNCHER="/usr/local/libexec/senate/senate-launch.sh"
case "$VALUE" in
  "orca status"*|"orca skills get "*| \
  "orca orchestration run-create "*|"orca orchestration run-use "*|"orca orchestration run-current"*|"orca orchestration run-list"*|"orca orchestration run-show "*| \
  "orca orchestration task-create "*|"orca orchestration task-list"*| \
  "orca orchestration send "*|"orca orchestration check"*|"orca orchestration reply "*|"orca orchestration inbox"*|"orca orchestration ask "*| \
  "orca orchestration worker-show "*|"orca orchestration worker-read "*|"orca orchestration worker-release "*|"orca orchestration worker-retain "*| \
  "orca orchestration worker-list"*|"orca orchestration worker-stop "*|"orca orchestration dispatch-show "*|"orca orchestration request-show "*| \
  "orca orchestration gate-create "*|"orca orchestration gate-resolve "*|"orca orchestration gate-list"*| \
  "orca worktree list"*|"orca worktree show "*|"orca worktree current"*|"orca worktree ps"*|"orca worktree set "*| \
  "orca terminal list"*|"orca terminal read "*|"orca terminal wait "*| \
  "$LAUNCHER "*)
    exit 0
    ;;
esac
echo "Senate guard: denied. Allowed shapes: orca status; orca skills get; orca orchestration run-create/run-use/run-current/run-list/run-show/task-create/task-list/send/check/reply/inbox/ask/worker-show/worker-read/worker-release/worker-retain/worker-list/worker-stop/dispatch-show/request-show/gate-create/gate-resolve/gate-list; orca worktree list/show/current/ps/set; orca terminal list/read/wait; or the Senate launcher at its installed path. Use one of those, exactly as it appears at the start of the command." >&2
exit 2
