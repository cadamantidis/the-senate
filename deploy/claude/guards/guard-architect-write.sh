#!/bin/sh
# senate-guard: write-policy v1
# The seat's PreToolUse guard for the Edit|Write|NotebookEdit matcher (D30,
# TSD 2.40.1 C2s). Source of truth for the copy senate-arm.sh installs
# root-owned under /usr/local/libexec/senate/; the charter carries a
# one-line pointer to it. Exercised directly by deploy/claude/test-hooks.sh.
INPUT=""
while IFS= read -r line || [ -n "$line" ]; do
  INPUT="$INPUT$line"
done
# Different write policies apply to seats and dispatched implementers.
# The caller marker is matched in its quoted form. Avoid keeping active
# charters in a tree that an implementer can modify.
case "$INPUT" in
  *'"agent_id"'*) SENATE_CALLER="subagent" ;;
  *)              SENATE_CALLER="seat" ;;
esac

# Require an absolute target under a resolved project or temporary root.
# Deny sensitive directory components and existing multiply linked files.
# Project anchoring comes from the hook runtime environment.
#   - Walk up from the path to its nearest EXISTING directory and resolve
#     that with `cd -P` / `pwd -P`, which follows every symlink in it. The
#     non-existing remainder (the tail) is re-appended as written.
#   - The tail may not contain a .. component: it cannot be resolved
#     physically, and resolving it lexically is the classic escape.
#   - The first tail component may not be a symlink. A symlink is not a
#     directory when it dangles or points at a file, so the walk stops above
#     it and cd -P never sees it -- yet the Write tool follows it. That is an
#     escape the ancestor walk alone would allow.
#   - The roots (CLAUDE_PROJECT_DIR, TMPDIR) are canonicalised the same way,
#     so a symlinked worktree or /tmp -> /private/tmp still compares like
#     with like.
#   - "Under" is a proper prefix with a / boundary: /a/bc is not under /a/b.
#     A root that canonicalises to / therefore admits nothing.
#   - Component names are compared case-insensitively: the default macOS
#     filesystem is case-insensitive, so .CLAUDE/settings.local.json IS
#     .claude/settings.local.json to the process that loads it.
#   - The target must be printable ASCII. That keeps the component and
#     prefix checks byte-exact under LC_ALL=C, refuses a control byte the
#     shell would silently strip, and makes jq (lenient) and python3 (made
#     lenient below) agree on invalid UTF-8. ACCEPTED FALSE DENIAL: a
#     non-ASCII file name, the same trade the seat Bash guard makes.
# Missing, non-string or relative path; CLAUDE_PROJECT_DIR unset, empty,
# relative or not an existing directory; an unreadable link count; or any
# parser failure: DENY. Fail closed.
if [ "$SENATE_CALLER" = "subagent" ]; then
  LC_ALL=C
  export LC_ALL
  unset CDPATH
  NL='
'
  sub_deny() {
    echo "Senate guard (subagent Edit|Write allow-list, D30): denied [rule: $1]. A subagent may write only by absolute path under the project root or TMPDIR, never through a .claude or .git component or to a hard-linked file. Read docs/design/the-senate/features/orca-native-senate/tsd.md section 2.40." >&2
    exit 2
  }

  # Parser discovery: the two root-owned parsers only (TSD 2.40.1 C2s), the
  # same list as the Bash guard.
  JSON_PARSER=""
  for candidate in /usr/bin/jq /usr/bin/python3; do
    if [ -x "$candidate" ]; then
      JSON_PARSER="$candidate"
      break
    fi
  done
  if [ -z "$JSON_PARSER" ]; then
    sub_deny "no-json-parser"
  fi

  # Resolve the target path with the real parser, on stdin, never argv. The
  # payload cwd is NOT read (1h F1, above). The key is chosen by tool_name,
  # which the harness supplies:
  # NotebookEdit writes tool_input.notebook_path, everything else
  # tool_input.file_path -- so a decoy in the other key is never the one
  # adjudicated. jq runs with -s so a stream of several documents is one
  # array of length > 1 and refused, as python3 refuses it. Each value is
  # emitted with a trailing x that is stripped here, so a trailing newline
  # in the value survives command substitution and meets the byte check.
  case "$JSON_PARSER" in
    */jq)
      TARGET_RAW="$(printf '%s' "$INPUT" | "$JSON_PARSER" -s -e -j 'if length == 1 and (.[0]|type) == "object" and (.[0].tool_input|type) == "object" then .[0] | (if .tool_name == "NotebookEdit" then .tool_input.notebook_path else .tool_input.file_path end) | select(type == "string") | . + "x" else empty end' 2>/dev/null)"
      TARGET_STATUS=$?
      ;;
    */python3)
      # Decoded with errors="replace" to match jq, which substitutes U+FFFD
      # for invalid UTF-8 rather than refusing the document. A replaced byte
      # in the path is then non-ASCII and denied by both; one in a file's
      # content is irrelevant to both. Strict decoding here would make the
      # two parsers disagree on a Write whose content is not valid UTF-8.
      TARGET_RAW="$(printf '%s' "$INPUT" | "$JSON_PARSER" -c '
import json, sys
try:
    data = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace"))
except Exception:
    sys.exit(1)
if not isinstance(data, dict):
    sys.exit(1)
ti = data.get("tool_input")
if not isinstance(ti, dict):
    sys.exit(1)
key = "notebook_path" if data.get("tool_name") == "NotebookEdit" else "file_path"
p = ti.get(key)
if not isinstance(p, str):
    sys.exit(1)
sys.stdout.write(p + "x")
' 2>/dev/null)"
      TARGET_STATUS=$?
      ;;
    *)
      TARGET_RAW=""
      TARGET_STATUS=1
      ;;
  esac
  # K8: the parser status is captured on its own line and tested here. It
  # never becomes this hook's exit status.
  if [ "$TARGET_STATUS" -ne 0 ]; then
    sub_deny "path-unresolved"
  fi
  TARGET_RAW="${TARGET_RAW%x}"
  if [ -z "$TARGET_RAW" ]; then
    sub_deny "path-unresolved"
  fi
  case "$TARGET_RAW" in
    *[!\ -~]*) sub_deny "path-byte-range" ;;
  esac
  # A relative target is denied, not resolved (1h F1, above).
  case "$TARGET_RAW" in
    /*) ;;
    *) sub_deny "path-relative" ;;
  esac
  # The project root, from the hook's environment. Read with ${-} so an
  # unset variable is the empty string and falls into the same denial.
  ANCHOR_RAW="${CLAUDE_PROJECT_DIR-}"
  case "$ANCHOR_RAW" in
    /*) ;;
    *) sub_deny "project-dir-unresolved" ;;
  esac
  case "$ANCHOR_RAW" in
    *[!\ -~]*) sub_deny "project-dir-unresolved" ;;
  esac
  if [ ! -d "$ANCHOR_RAW" ]; then
    sub_deny "project-dir-unresolved"
  fi

  # canon_existing_dir <dir>: CANON_OUT = the physical path of an existing
  # directory. The trailing "." keeps a newline at the end of a directory
  # name from being stripped by command substitution.
  canon_existing_dir() {
    CANON_OUT="$(cd -P -- "$1" 2>/dev/null && pwd -P && echo .)" || return 1
    CANON_OUT="${CANON_OUT%.}"
    CANON_OUT="${CANON_OUT%"$NL"}"
    case "$CANON_OUT" in
      /*) return 0 ;;
    esac
    return 1
  }

  # resolve_path <absolute-path>: RESOLVED = canonical nearest existing
  # ancestor directory + the raw non-existing tail. Returns 1 if the
  # ancestor cannot be canonicalised, 2 if the tail has a .. component, 3 if
  # the first tail component is a symlink.
  resolve_path() {
    r_dir="$1"
    r_tail=""
    while [ ! -d "$r_dir" ]; do
      if [ -z "$r_tail" ]; then
        r_tail="${r_dir##*/}"
      else
        r_tail="${r_dir##*/}/$r_tail"
      fi
      r_dir="${r_dir%/*}"
      [ -n "$r_dir" ] || r_dir="/"
    done
    canon_existing_dir "$r_dir" || return 1
    case "/$r_tail/" in
      */../*) return 2 ;;
    esac
    if [ -n "$r_tail" ] && [ -L "$CANON_OUT/${r_tail%%/*}" ]; then
      return 3
    fi
    if [ -z "$r_tail" ]; then
      RESOLVED="$CANON_OUT"
    elif [ "$CANON_OUT" = "/" ]; then
      RESOLVED="/$r_tail"
    else
      RESOLVED="$CANON_OUT/$r_tail"
    fi
    return 0
  }

  # under_root <path> <root>: a proper prefix with a / boundary. An empty
  # root (unresolvable) admits nothing.
  under_root() {
    [ -n "$2" ] || return 1
    case "$1" in
      "$2"/*) return 0 ;;
    esac
    return 1
  }

  # The roots. The project root is mandatory and must be an existing
  # directory (checked above): if it cannot be canonicalised, deny. TMPDIR
  # is optional: if it cannot be resolved it simply admits nothing.
  if canon_existing_dir "$ANCHOR_RAW"; then
    ROOT_PROJECT="$CANON_OUT"
  else
    sub_deny "project-dir-unresolved"
  fi
  ROOT_TMP=""
  TMP_RAW="${TMPDIR:-/tmp}"
  case "$TMP_RAW" in
    /*)
      if resolve_path "$TMP_RAW"; then
        ROOT_TMP="$RESOLVED"
      fi
      ;;
  esac

  # The target, absolute (a relative one was denied above).
  resolve_path "$TARGET_RAW"
  RESOLVE_STATUS=$?
  case "$RESOLVE_STATUS" in
    0) ;;
    2) sub_deny "path-traversal" ;;
    3) sub_deny "path-symlink-leaf" ;;
    *) sub_deny "path-unresolved" ;;
  esac
  case "/$RESOLVED/" in
    */[.][Cc][Ll][Aa][Uu][Dd][Ee]/*|*/[.][Gg][Ii][Tt]/*)
      sub_deny "path-protected-component"
      ;;
  esac
  if under_root "$RESOLVED" "$ROOT_PROJECT" || under_root "$RESOLVED" "$ROOT_TMP"; then
    # 1h F2: an existing target must have exactly one hard link. The link
    # count is read by absolute path and must be all digits; a stat that
    # fails or answers anything else denies. $RESOLVED is not a symlink
    # (resolve_path refused a symlink leaf), so stat's lstat default reads
    # the target itself.
    if [ -e "$RESOLVED" ] || [ -L "$RESOLVED" ]; then
      NLINK="$(/usr/bin/stat -f %l "$RESOLVED" 2>/dev/null)"
      NLINK_STATUS=$?
      if [ "$NLINK_STATUS" -ne 0 ]; then
        sub_deny "path-link-count-unreadable"
      fi
      case "$NLINK" in
        ''|*[!0-9]*) sub_deny "path-link-count-unreadable" ;;
      esac
      if [ "$NLINK" -gt 1 ]; then
        sub_deny "path-hard-linked"
      fi
    fi
    exit 0
  fi
  sub_deny "path-outside-roots"
fi

case "$INPUT" in
  *'"file_path":"'*) REST="${INPUT#*\"file_path\":\"}" ;;
  *'"file_path": "'*) REST="${INPUT#*\"file_path\": \"}" ;;
  *) REST="" ;;
esac
if [ -n "$REST" ]; then
  VALUE="${REST%%\"*}"
  case "$VALUE" in
    *..*) ;;
    docs/design/*.md|*/docs/design/*.md) exit 0 ;;
    .scratch/*.md|*/.scratch/*.md) exit 0 ;;
  esac
fi
echo "Architect does not author source directly. Write a docs/design/*.md or .scratch/*.md brief, or hand it to Foreman as a peer session." >&2
exit 2
