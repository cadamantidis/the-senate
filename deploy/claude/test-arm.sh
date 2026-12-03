#!/usr/bin/env bash
# The mutation needles below are literal source text of senate-arm.sh, so
# their single-quoted $ never expands, deliberately.
# shellcheck disable=SC2016,SC2329,SC2012  # SC2329: repair steps are passed by name; SC2012: ls -le is the ACL probe
set -euo pipefail

# deploy/claude/test-arm.sh
#
# The battery for deploy/claude/senate-arm.sh (D30 1h.6, TSD 2.40.1 C17;
# redesigned after pre-merge review B, findings F1-F3, F6, F9).
#
# WHAT IT PROVES. The publisher installs exactly the blobs of a commit in the
# history of main AS FETCHED FRESH from the source URL -- never the working
# tree, and never anything the caller's own repository holds -- with the
# modes C17 names, no ACL, and a MANIFEST that round-trips; it compares the
# INSTALLED state (bytes, owner, mode, ACL) with the fetch, so a tampered
# install is repaired; it shows a first publish in full; it confirms only on
# a literal `yes` read from the terminal (the --tty seam here), never from
# stdin; and it REFUSES, having published nothing, on every precondition.
#
# The suite checks source identity, prefix isolation, repair, environment
# isolation, preview and terminal confirmation.
#
# NOTHING REAL IS TOUCHED.
#   - Only --prefix is exercised, always into a throwaway tree under $TMPDIR,
#     and always with --url file://<a bare repository in that tree>: no case
#     touches the network, gh, or a credential helper.
#     /usr/local/libexec/senate is fingerprinted before and after (S1).
#   - EVERY REFUSAL TARGET IS HARMLESS EVEN IF ITS REFUSAL IS BROKEN: no case
#     points outside this battery's own tree, except R9-R11, which name the
#     real published directory; the outside-prefix refusal still covers them
#     under any single mutation, and the battery refuses to run where
#     /usr/local or /usr/local/libexec is writable by the caller.
#   - sudo is NEVER invoked. The publish-mode refusals run against a
#     "simulated root" copy whose euid probe is the constant 0 and whose
#     /usr/bin/sudo is a stub that only logs; every such case refuses before
#     sudo would be reached, and R22 asserts the stub never ran.
#   - Every confirmation is either --yes or --tty <file>, so no case can
#     wait on the real terminal.
#
# HARNESS FAIL-OPEN (the Phase 1d lesson): every helper ends in an explicit
# `return 0`, and the summary counts the assertions actually made.

REPO_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
ARM_SRC="$REPO_DIR/deploy/claude/senate-arm.sh"
PUBLISHED="/usr/local/libexec/senate"
GITHUB_URL="https://github.com/cadamantidis/the-senate.git"

setup_fail() { echo "SETUP FAILURE: $*" >&2; exit 1; }

[ -x "$ARM_SRC" ] || setup_fail "$ARM_SRC is missing or not executable."
/bin/bash -n "$ARM_SRC" || setup_fail "$ARM_SRC does not parse under /bin/bash (bash 3.2)."
[ -x /usr/bin/jq ] || setup_fail "/usr/bin/jq is required by senate-arm.sh."
[ -x /usr/bin/python3 ] || setup_fail "/usr/bin/python3 is required to forge a loose object (F1)."
[ "$(/usr/bin/id -u)" != 0 ] || setup_fail "run this battery as yourself, never as root."
case "${TMPDIR:-}" in /*) ;; *) setup_fail "TMPDIR must be set to an absolute path." ;; esac
for d in /usr/local /usr/local/libexec "$PUBLISHED"; do
  if [ -e "$d" ] && [ -w "$d" ]; then
    setup_fail "$d is writable by $(/usr/bin/id -un). The published core would not be root-protected here, and R9-R11 could not be run safely."
  fi
done

# No git in this battery may consult system/global config or a credential
# helper, and none may prompt.
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_TERMINAL_PROMPT=0
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
g() {
  git -c credential.helper= -c user.name="senate test" -c user.email=senate-test@example.invalid \
    -c commit.gpgsign=false -c init.defaultBranch=main -c core.hooksPath=/dev/null \
    -c protocol.allow=never -c protocol.file.allow=always "$@"
}

WORKDIR="$(mktemp -d "${TMPDIR%/}/senate-test-arm.XXXXXX")"
WORKDIR="$(cd -P "$WORKDIR" && pwd -P)"
# shellcheck disable=SC2329  # invoked by the EXIT trap
cleanup() { chmod -R -N "$WORKDIR" 2>/dev/null || true; chmod -R u+w "$WORKDIR" 2>/dev/null || true; rm -rf "$WORKDIR"; }
trap cleanup EXIT

pub_fingerprint() {
  if [ -e "$PUBLISHED" ] || [ -L "$PUBLISHED" ]; then
    ls -laR "$PUBLISHED" 2>&1
    /usr/bin/shasum -a 256 "$PUBLISHED"/* 2>&1 || true
  else
    echo "absent"
  fi
  return 0
}
PUB_BEFORE="$(pub_fingerprint)"
# shellcheck disable=SC2012  # a count of names is all that is wanted
arm_tmp_count() { ls -d "${TMPDIR%/}"/senate-arm.* 2>/dev/null | wc -l | tr -d ' '; return 0; }
ARM_TMP_BEFORE="$(arm_tmp_count)"

# --- reporting ----------------------------------------------------------------
assertions=0
failures=0
report() {
  # $1 id, $2 OK|FAIL, $3 description, [$4 detail]
  assertions=$(( assertions + 1 ))
  printf '%-5s %-5s %s\n' "$1" "$2" "$3"
  if [ "$2" != OK ]; then
    failures=$(( failures + 1 ))
    if [ -n "${4:-}" ]; then printf '        %s\n' "$4" >&2; fi
  fi
  return 0
}
pass_if() {
  # $1 id, $2 description, $3 0 for pass, [$4 detail on failure]
  if [ "$3" = 0 ]; then report "$1" OK "$2"; else report "$1" FAIL "$2" "${4:-}"; fi
  return 0
}

# --- fixtures -------------------------------------------------------------------
NAMES="guard-architect-agent.sh guard-architect-bash.sh guard-architect-write.sh guard-foreman-agent.sh guard-foreman-bash.sh guard-foreman-write.sh senate-launch.sh seat-settings.json open-seat-settings.json senate-arm.sh"
src_of() {
  case "$1" in
    guard-*) echo "deploy/claude/guards/$1" ;;
    *) echo "deploy/claude/$1" ;;
  esac
  return 0
}
url_of() { echo "file://$1.origin.git"; return 0; }

# make_fixture <dir>: the CALLER'S checkout at <dir> (the current guards,
# launcher, seat settings and publisher, committed on main) and the SOURCE
# the publisher fetches, a bare repository at <dir>.origin.git standing in
# for GitHub, with main pushed to it and refs/remotes/origin/main set.
make_fixture() {
  local dir="$1"
  mkdir -p "$dir/deploy/claude/guards"
  cp "$REPO_DIR"/deploy/claude/guards/guard-*.sh "$dir/deploy/claude/guards/"
  cp "$REPO_DIR/deploy/claude/senate-launch.sh" "$REPO_DIR/deploy/claude/seat-settings.json" \
    "$REPO_DIR/deploy/claude/open-seat-settings.json" "$dir/deploy/claude/"
  cp "$ARM_SRC" "$dir/deploy/claude/senate-arm.sh"
  chmod 755 "$dir/deploy/claude/senate-arm.sh"
  echo "/.scratch/" > "$dir/.gitignore"
  g -C "$dir" init -q
  g -C "$dir" add -A
  g -C "$dir" commit -q -m "fixture base"
  g init -q --bare "$dir.origin.git"
  g -C "$dir" remote add origin "$dir.origin.git"
  g -C "$dir" push -q origin main
  g -C "$dir" fetch -q origin
  return 0
}

# commit_change <dir> <message> <cmd...>: runs cmd in the fixture, commits.
commit_change() {
  local dir="$1" msg="$2"; shift 2
  ( cd "$dir" && "$@" )
  g -C "$dir" add -A
  g -C "$dir" commit -q -m "$msg"
  g -C "$dir" rev-parse HEAD
  return 0
}

# mutate_first <src> <dst> <needle> <replacement>: the first line containing
# needle (a literal) is replaced by replacement. Setup failure if absent.
mutate_first() {
  local src="$1" dst="$2" needle="$3" repl="$4"
  awk -v n="$needle" -v r="$repl" '
    !done && index($0, n) > 0 { print r; done = 1; next }
    { print }
    END { if (!done) exit 3 }
  ' "$src" > "$dst" || setup_fail "mutation needle not found in $src: $needle"
  chmod 755 "$dst"
  return 0
}

# run_arm <fixture> <stdin-file> args... -> ARM_RC, ARM_OUT. Runs the
# fixture's own checked-out publisher and appends --url <fixture source>
# unless ARM_NO_URL is set.
run_arm() {
  local fx="$1" in="$2"; shift 2
  if [ -n "${ARM_NO_URL:-}" ]; then
    run_arm_script "$fx/deploy/claude/senate-arm.sh" "$in" "$@"
  else
    run_arm_script "$fx/deploy/claude/senate-arm.sh" "$in" "$@" --url "$(url_of "$fx")"
  fi
  return 0
}
run_arm_script() {
  # run_arm_script <script> <stdin-file> args...
  local script="$1" in="$2"; shift 2
  set +e
  # ARM_SPY_PATH is prepended to PATH for the publisher alone, never for
  # this harness's own commands.
  ( cd "$WORKDIR/cwd" && PATH="${ARM_SPY_PATH:+$ARM_SPY_PATH:}$PATH" exec "$script" "$@" ) < "$in" > "$WORKDIR/arm.out" 2>&1
  ARM_RC=$?
  set -e
  ARM_OUT="$(cat "$WORKDIR/arm.out")"
  return 0
}

# Every grep over ARM_OUT reads a here-string, never a pipe: under pipefail a
# `printf | grep -q` fails when grep exits early on a large output (a first
# publish prints every file in full) and printf takes SIGPIPE.
# expect_refused <id> <description> <ERE> [<path that must not exist>]
expect_refused() {
  local id="$1" desc="$2" re="$3" mustnt="${4:-}" why=""
  [ "$ARM_RC" = 1 ] || why="exit $ARM_RC, expected 1"
  if [ -z "$why" ] && ! grep -q "REFUSED" <<< "$ARM_OUT"; then why="no REFUSED line"; fi
  if [ -z "$why" ] && ! grep -Eq -- "$re" <<< "$ARM_OUT"; then why="message does not match /$re/"; fi
  if [ -z "$why" ] && [ -n "$mustnt" ] && { [ -e "$mustnt" ] || [ -L "$mustnt" ]; }; then why="$mustnt was created"; fi
  if [ -z "$why" ]; then report "$id" OK "$desc"; else report "$id" FAIL "$desc" "$why | $(printf '%s' "$ARM_OUT" | tail -n 3 | tr '\n' ' ')"; fi
  return 0
}

has_acl() { [ "$(ls -lde "$1" 2>/dev/null | wc -l | tr -d ' ')" != 1 ]; }

# installed_is <prefix> <fixture> <sha>: INSTALLED_WHY empty when every file
# equals the SOURCE's blob at <sha> with the C17 mode and no ACL, the
# directory is 0755 with no ACL, and MANIFEST round-trips (the commit, and
# one sha256 per file that equals both the installed file and the blob),
# with nothing else in the prefix.
installed_is() {
  local p="$1" fx="$2" sha="$3" n mode want blob
  INSTALLED_WHY=""
  [ -d "$p" ] || { INSTALLED_WHY="$p is not a directory"; return 0; }
  [ "$(/usr/bin/stat -f %Lp "$p")" = 755 ] || INSTALLED_WHY="dir mode $(/usr/bin/stat -f %Lp "$p")"
  if has_acl "$p"; then INSTALLED_WHY="$INSTALLED_WHY; dir has an ACL"; fi
  for n in $NAMES; do
    blob="$WORKDIR/blob.$n"
    g --git-dir="$fx.origin.git" cat-file blob "$sha:$(src_of "$n")" > "$blob"
    if [ -L "$p/$n" ] || ! cmp -s "$blob" "$p/$n"; then INSTALLED_WHY="$INSTALLED_WHY; $n differs from $sha"; fi
    case "$n" in *.json) want=444 ;; *) want=555 ;; esac
    mode="$(/usr/bin/stat -f %Lp "$p/$n" 2>/dev/null || echo none)"
    [ "$mode" = "$want" ] || INSTALLED_WHY="$INSTALLED_WHY; $n mode $mode"
    if has_acl "$p/$n"; then INSTALLED_WHY="$INSTALLED_WHY; $n has an ACL"; fi
    if ! grep -qx "sha256 $(/usr/bin/shasum -a 256 "$blob" | awk '{print $1}') $n" "$p/MANIFEST" 2>/dev/null; then
      INSTALLED_WHY="$INSTALLED_WHY; MANIFEST lacks the blob sha of $n"
    fi
    if ! grep -qx "sha256 $(/usr/bin/shasum -a 256 "$p/$n" 2>/dev/null | awk '{print $1}') $n" "$p/MANIFEST" 2>/dev/null; then
      INSTALLED_WHY="$INSTALLED_WHY; MANIFEST lacks the installed sha of $n"
    fi
  done
  [ "$(/usr/bin/stat -f %Lp "$p/MANIFEST" 2>/dev/null || echo none)" = 444 ] || INSTALLED_WHY="$INSTALLED_WHY; MANIFEST mode"
  grep -qx "commit $sha" "$p/MANIFEST" 2>/dev/null || INSTALLED_WHY="$INSTALLED_WHY; MANIFEST commit is not $sha"
  [ "$(grep -c '^sha256 ' "$p/MANIFEST" 2>/dev/null || true)" = 10 ] || INSTALLED_WHY="$INSTALLED_WHY; MANIFEST sha256 count"
  # shellcheck disable=SC2012
  [ "$(ls -A "$p" | wc -l | tr -d ' ')" = 11 ] || INSTALLED_WHY="$INSTALLED_WHY; prefix holds $(ls -A "$p" | tr '\n' ' ')"
  INSTALLED_WHY="${INSTALLED_WHY#; }"
  return 0
}
tree_fingerprint() {
  # inode, mtime, mode and digest of every entry: "nothing was touched"
  local f
  for f in "$1"/* "$1"/.[!.]*; do
    [ -e "$f" ] || continue
    printf '%s %s\n' "$(/usr/bin/stat -f '%i %m %Lp' "$f")" "$(/usr/bin/shasum -a 256 "$f" | awk '{print $1}')"
  done
  return 0
}
# shown_in_full <output-file> <name> <blob-file>: 0 when the output carries
# the file between its begin/end markers, byte for byte.
shown_in_full() {
  awk -v b="----- begin $2 -----" -v e="----- end $2 -----" '
    $0 == e { on = 0 } on { print } $0 == b { on = 1 }' "$1" > "$WORKDIR/shown.$2"
  # the markers are printed on their own lines, so a file that ends in a
  # newline round-trips exactly
  cmp -s "$WORKDIR/shown.$2" "$3"
}

# forge_loose <repo-dir> <blob-id> <content-file>: overwrite the LOOSE object
# behind <blob-id> with a zlib stream of different content under the same
# name. git cat-file does not re-hash loose objects (review F1).
forge_loose() {
  local o="$1/.git/objects/${2:0:2}/${2:2}"
  [ -f "$o" ] || setup_fail "object $2 is not loose in $1; F1 cannot be staged."
  chmod u+w "$o"
  /usr/bin/python3 -c 'import sys,zlib; b=open(sys.argv[2],"rb").read(); open(sys.argv[1],"wb").write(zlib.compress(b"blob %d\0"%len(b)+b))' "$o" "$3"
  return 0
}

NOIN=/dev/null
mkdir -p "$WORKDIR/narrow-tmp" "$WORKDIR/cwd"
NARROW="$WORKDIR/narrow-tmp"
printf 'no\n' > "$WORKDIR/in.no"
printf 'y\n' > "$WORKDIR/in.y"
printf 'yes\n' > "$WORKDIR/in.yes"
printf '#!/bin/sh\nexit 91\n' > "$WORKDIR/drifted-guard"

echo "senate-arm.sh battery -- fixtures under $WORKDIR; only --prefix with file:// sources; sudo never invoked."
echo

# ================================================================================
# Structural: the genuine publisher's constants and its first statements.
# ================================================================================
pd_lines="$(grep -c '^PUBLISHED_DIR=' "$ARM_SRC" || true)"
pd_value="$(sed -n 's/^PUBLISHED_DIR="\(.*\)"$/\1/p' "$ARM_SRC")"
pass_if X1 "the publisher's one PUBLISHED_DIR is /usr/local/libexec/senate" \
  "$([ "$pd_lines" = 1 ] && [ "$pd_value" = "$PUBLISHED" ] && echo 0 || echo 1)" "lines=$pd_lines value=$pd_value"

want_set="$( (cd "$REPO_DIR/deploy/claude/guards" && ls guard-*.sh; echo senate-launch.sh; echo seat-settings.json; echo open-seat-settings.json; echo senate-arm.sh) | sort)"
have_set="$(awk -F'|' '/^FILES="/ { sub(/^FILES="/, ""); on = 1 } on { print $1 } on && /"$/ { exit }' "$ARM_SRC" | sort)"
pass_if X2 "the publisher's FILES list is exactly the guards, the launcher, both seat settings files and senate-arm.sh itself" \
  "$([ "$want_set" = "$have_set" ] && echo 0 || echo 1)" "want=$(echo "$want_set" | tr '\n' ' ') have=$(echo "$have_set" | tr '\n' ' ')"

# X3: shebang /bin/bash, and the first statements (comments aside) fix PATH
# and unset TMPDIR, BASH_ENV, ENV, CDPATH and every GIT_* variable.
first_stmts="$(grep -v '^#' "$ARM_SRC" | grep -v '^$' | head -n 6)"
pass_if X3 "shebang #!/bin/bash; the first statements set PATH=/usr/bin:/bin:/usr/sbin:/sbin and unset TMPDIR BASH_ENV ENV CDPATH and GIT_*" \
  "$([ "$(head -n 1 "$ARM_SRC")" = "#!/bin/bash" ] \
     && [ "$(printf '%s\n' "$first_stmts" | sed -n 1p)" = "PATH=/usr/bin:/bin:/usr/sbin:/sbin" ] \
     && printf '%s\n' "$first_stmts" | grep -qx 'unset TMPDIR BASH_ENV ENV CDPATH' \
     && printf '%s\n' "$first_stmts" | grep -q 'GIT_\*) unset' && echo 0 || echo 1)" "$first_stmts"
# X4: git runs in exactly one place, by absolute path.
bare_git="$(grep -nE '(^|[[:space:];|&(])git ' "$ARM_SRC" | grep -v '^[0-9]*: *#' || true)"
pass_if X4 "git is invoked only as /usr/bin/git, in one place (sgit)" \
  "$([ "$(grep -c 'exec /usr/bin/git ' "$ARM_SRC")" = 1 ] && [ -z "$bare_git" ] && echo 0 || echo 1)" "$bare_git"
pass_if X5 "the publish-mode source is the constant $GITHUB_URL" \
  "$([ "$(grep -c "^SOURCE_URL_PUBLISH=\"$GITHUB_URL\"\$" "$ARM_SRC")" = 1 ] && echo 0 || echo 1)"
arm_help="$(bash "$ARM_SRC" --help)"
pass_if X6 "the help documents the bootstrap (gh api raw content piped to sudo /bin/bash -s)" \
  "$(printf '%s\n' "$arm_help" | grep -qF "gh api -H 'Accept: application/vnd.github.raw+json'" \
     && printf '%s\n' "$arm_help" | grep -qF '| sudo /bin/bash -s -- --commit <sha>' && echo 0 || echo 1)"

# ================================================================================
# The genuine fixture. C1 base; OFF a commit on a side branch only (also on
# the source, as a branch, never on its main); C2 on main.
# ================================================================================
FX="$WORKDIR/fx"
make_fixture "$FX"
C1="$(g -C "$FX" rev-parse HEAD)"
g -C "$FX" checkout -q -b side
OFF="$(commit_change "$FX" "off main" sh -c 'echo "# off-main" >> deploy/claude/guards/guard-architect-bash.sh')"
g -C "$FX" push -q origin side
g -C "$FX" checkout -q main
C2="$(commit_change "$FX" "c2" sh -c 'echo "# c2" >> deploy/claude/guards/guard-foreman-write.sh')"
g -C "$FX" push -q origin main
g -C "$FX" fetch -q origin

# ---- P: publish, round-trip, idempotence ---------------------------------------
P1="$WORKDIR/pub1"
run_arm "$FX" "$NOIN" --commit "$C1" --prefix "$P1" --yes
cp "$WORKDIR/arm.out" "$WORKDIR/p1.out"
pass_if P1 "--prefix --yes publishes a commit in the source's main (exit 0)" "$([ "$ARM_RC" = 0 ] && echo 0 || echo 1)" "exit $ARM_RC: $ARM_OUT"
installed_is "$P1" "$FX" "$C1"
pass_if P2 "every file equals the source's C1 blob, scripts 0555, settings and MANIFEST 0444, dir 0755, no ACL, MANIFEST round-trips" \
  "$([ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" "$INSTALLED_WHY"
pass_if P3 "the skipped ownership step and the skipped gh/network step are both labelled" \
  "$(grep -q 'ownership steps skipped' <<< "$ARM_OUT" && grep -q 'gh and the network skipped' <<< "$ARM_OUT" && echo 0 || echo 1)"
fp_before="$(tree_fingerprint "$P1")"
run_arm "$FX" "$NOIN" --commit "$C1" --prefix "$P1" --yes
fp_after="$(tree_fingerprint "$P1")"
pass_if P4 "re-publishing the installed, intact commit is a no-op: exit 0, 'Nothing to do', no file touched" \
  "$([ "$ARM_RC" = 0 ] && grep -q '^senate-arm.sh: .*Nothing to do\.$' <<< "$ARM_OUT" && [ "$fp_before" = "$fp_after" ] && echo 0 || echo 1)" "exit $ARM_RC"
P5="$WORKDIR/pub5"
run_arm "$FX" "$NOIN" --commit "${C2:0:7}" --prefix "$P5" --yes
installed_is "$P5" "$FX" "$C2"
pass_if P5 "a 7-digit abbreviation publishes, and MANIFEST records the full commit" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY"
P6="$FX/.scratch/pub6"
TMPDIR="$NARROW" run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P6" --yes
installed_is "$P6" "$FX" "$C2"
pass_if P6 "a prefix under the checkout's .scratch/ is accepted even when it is not under \$TMPDIR" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY"
# P7 (F9, FLIP): the first publish showed every file in full.
p7_why=""
for n in $NAMES; do
  g --git-dir="$FX.origin.git" cat-file blob "$C1:$(src_of "$n")" > "$WORKDIR/p7.$n"
  grep -qx "  NEW:       $n (.*) -- full content follows" "$WORKDIR/p1.out" || p7_why="$p7_why $n:no-NEW-line"
  shown_in_full "$WORKDIR/p1.out" "$n" "$WORKDIR/p7.$n" || p7_why="$p7_why $n:content-not-shown-in-full"
done
pass_if P7 "a first publish prints FIRST PUBLISH and the full content of every new file (F9)" \
  "$([ -z "$p7_why" ] && grep -q 'FIRST PUBLISH' "$WORKDIR/p1.out" && echo 0 || echo 1)" "$p7_why"
# P8: the bootstrap form -- the script on stdin to /bin/bash -s -- in the test
# mode. Stdin is the script, so the answer must (and does) come from --tty.
P8="$WORKDIR/pub8"
set +e
( cd "$WORKDIR/cwd" && /bin/bash -s -- --commit "$C2" --prefix "$P8" --url "$(url_of "$FX")" --tty "$WORKDIR/in.yes" ) \
  < "$ARM_SRC" > "$WORKDIR/arm.out" 2>&1
ARM_RC=$?
set -e
installed_is "$P8" "$FX" "$C2"
pass_if P8 "the bootstrap form (script on stdin to /bin/bash -s) publishes, confirmed from --tty, the script stream unconsumed" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY; $(tail -n 3 "$WORKDIR/arm.out" | tr '\n' ' ')"

# ---- U: diff and confirmation, upgrading pub1 from C1 to C2 ----------------------
fp_c1="$(tree_fingerprint "$P1")"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --tty "$WORKDIR/in.no"
expect_refused U1 "the terminal answering 'no' refuses" "not confirmed"
pass_if U2 "  ...and the refused upgrade changed nothing" "$([ "$(tree_fingerprint "$P1")" = "$fp_c1" ] && echo 0 || echo 1)"
pass_if U3 "the upgrade prints CHANGED + the unified diff for the one changed file, 'unchanged' for the rest, and the MANIFEST diff" \
  "$(grep -q '^  CHANGED:   guard-foreman-write.sh$' <<< "$ARM_OUT" \
     && grep -qx '+# c2' <<< "$ARM_OUT" \
     && grep -q '^  unchanged: guard-architect-bash.sh$' <<< "$ARM_OUT" \
     && grep -qx -- "-commit $C1" <<< "$ARM_OUT" \
     && grep -qx "+commit $C2" <<< "$ARM_OUT" && echo 0 || echo 1)"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --tty /dev/null
expect_refused U4 "no answer at all (EOF on the terminal) refuses" "not confirmed"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --tty "$WORKDIR/in.y"
expect_refused U5 "answering 'y' refuses: only the literal 'yes' confirms" "not confirmed"
pass_if U6 "  ...and neither EOF nor 'y' changed anything" "$([ "$(tree_fingerprint "$P1")" = "$fp_c1" ] && echo 0 || echo 1)"
run_arm "$FX" "$WORKDIR/in.yes" --commit "$C2" --prefix "$P1" --tty "$WORKDIR/in.no"
expect_refused U8 "FLIP: 'yes' on STDIN with the terminal saying 'no' refuses -- the answer is never read from stdin" "not confirmed"
pass_if U9 "  ...and changed nothing" "$([ "$(tree_fingerprint "$P1")" = "$fp_c1" ] && echo 0 || echo 1)"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --tty "$WORKDIR/in.yes"
installed_is "$P1" "$FX" "$C2"
pass_if U7 "the terminal answering 'yes' replaces the install with C2, round-trip intact" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY"

# ---- T: a tampered install is repaired, never "Nothing to do" (F6, FLIP) ---------
repair_case() {
  # repair_case <id> <description> <ERE the output must show> <cmd...>: damage
  # P1 (an intact C2 install) with cmd, re-publish C2, expect exit 0, the
  # message, and an intact install.
  local id="$1" desc="$2" re="$3"; shift 3
  "$@"
  run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --yes
  installed_is "$P1" "$FX" "$C2"
  pass_if "$id" "$desc" \
    "$([ "$ARM_RC" = 0 ] && grep -Eq -- "$re" <<< "$ARM_OUT" && ! grep -q '^senate-arm.sh: .*Nothing to do\.$' <<< "$ARM_OUT" && [ -z "$INSTALLED_WHY" ] && echo 0 || echo 1)" \
    "exit $ARM_RC; $INSTALLED_WHY; $(grep -E 'CHANGED|REPAIR|REPLACE|Nothing' <<< "$ARM_OUT" | tr '\n' ' ')"
  return 0
}
t_content() { chmod u+w "$P1/guard-architect-bash.sh"; cp "$WORKDIR/drifted-guard" "$P1/guard-architect-bash.sh"; chmod 0777 "$P1/guard-architect-bash.sh"; return 0; }
repair_case T1 "an installed guard with different bytes at mode 0777 (MANIFEST untouched) is re-installed" \
  '^  CHANGED:   guard-architect-bash.sh \(also: mode-777\)$' t_content
t_mode() { chmod 0755 "$P1/guard-foreman-bash.sh"; return 0; }
repair_case T2 "an installed guard at mode 0755 with the right bytes is repaired" \
  '^  REPAIR:    guard-foreman-bash.sh \(same bytes; mode-755\)$' t_mode
t_acl() { chmod +a "everyone allow write" "$P1/seat-settings.json"; has_acl "$P1/seat-settings.json" || setup_fail "chmod +a did not set an ACL"; return 0; }
repair_case T3 "an ACL on an installed file is removed (chmod -N)" \
  '^  REPAIR:    seat-settings.json \(same bytes; acl\)$' t_acl
t_manifest() { chmod 0644 "$P1/MANIFEST"; return 0; }
repair_case T4 "a MANIFEST at mode 0644 is repaired" '^  REPAIR:    MANIFEST \(same bytes; mode-644\)$' t_manifest
t_dir() { chmod 0775 "$P1"; chmod +a "everyone allow add_file" "$P1"; return 0; }
repair_case T5 "a group-writable, ACL'd published directory is repaired" "^  REPAIR:    $P1 itself \\(mode-775 acl\\)\$" t_dir
t_link() { cp "$P1/senate-launch.sh" "$WORKDIR/launch-copy"; rm -f "$P1/senate-launch.sh"; ln -s "$WORKDIR/launch-copy" "$P1/senate-launch.sh"; return 0; }
repair_case T6 "an installed file replaced by a symlink to identical bytes is replaced by a real file" \
  '^  REPLACE:   senate-launch.sh \(installed entry is not a regular file\)' t_link
fp_before="$(tree_fingerprint "$P1")"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$P1" --yes
pass_if T7 "  ...after the repairs the install is intact again: 'Nothing to do', nothing touched" \
  "$([ "$ARM_RC" = 0 ] && grep -q '^senate-arm.sh: .*Nothing to do\.$' <<< "$ARM_OUT" && [ "$(tree_fingerprint "$P1")" = "$fp_before" ] && echo 0 || echo 1)" "exit $ARM_RC"

# ---- D: a dirty working tree is never a source -----------------------------------
dirty_tree() {
  echo "# DIRTY working tree" >> "$FX/deploy/claude/guards/guard-architect-bash.sh"
  printf '{"dirty": true}\n' > "$FX/deploy/claude/seat-settings.json"
  g -C "$FX" add deploy/claude/seat-settings.json   # staged, too
  return 0
}
clean_tree() { g -C "$FX" reset -q --hard HEAD; return 0; }
dirty_tree
D1="$WORKDIR/pubd"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$D1" --yes
installed_is "$D1" "$FX" "$C2"
pass_if D1 "with an unstaged guard edit and a staged settings edit, the install is still exactly C2's blobs" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] \
     && ! cmp -s "$D1/guard-architect-bash.sh" "$FX/deploy/claude/guards/guard-architect-bash.sh" \
     && ! cmp -s "$D1/seat-settings.json" "$FX/deploy/claude/seat-settings.json" && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY"
clean_tree

# Historical adversarial source-integrity fixtures are held privately.
# ================================================================================
# A5: no binary on the caller's PATH is ever run (F3).
# ================================================================================
SPY="$WORKDIR/spy"
SPY_LOG="$WORKDIR/spy.log"
mkdir -p "$SPY"
for t in git awk sed head tail cat cmp diff mktemp mkdir rm mv chmod chown install stat shasum jq id env ls less tr base64 sh bash dirname basename grep wc; do
  printf '#!/bin/sh\necho "spy %s: $*" >> "%s"\nexit 97\n' "$t" "$SPY_LOG" > "$SPY/$t"
  chmod 755 "$SPY/$t"
done
A5P="$WORKDIR/puba5"
ARM_SPY_PATH="$SPY" run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$A5P" --yes
installed_is "$A5P" "$FX" "$C2"
pass_if A5 "with spy binaries first on PATH a full publish succeeds and no spy ever runs" \
  "$([ "$ARM_RC" = 0 ] && [ -z "$INSTALLED_WHY" ] && [ ! -e "$SPY_LOG" ] && echo 0 || echo 1)" "exit $ARM_RC; $INSTALLED_WHY; $(cat "$SPY_LOG" 2>/dev/null | head -n 3 | tr '\n' ' ')"

# ================================================================================
# R: every precondition refuses, and writes nothing.
# ================================================================================
nv() { echo "$WORKDIR/never-$1"; return 0; }
run_arm "$FX" "$NOIN" --prefix "$(nv R1)" --yes
expect_refused R1 "no --commit" "--commit <sha> is required" "$(nv R1)"
run_arm "$FX" "$NOIN" --commit main --prefix "$(nv R2)" --yes
expect_refused R2 "a ref name instead of a commit id" "lowercase hex" "$(nv R2)"
run_arm "$FX" "$NOIN" --commit "$OFF" --prefix "$(nv R3)" --yes
expect_refused R3 "a commit that is not an ancestor of the source's main (it is on a source branch)" "not an ancestor of main" "$(nv R3)"
run_arm "$FX" "$NOIN" --commit 0123456789abcdef0123456789abcdef01234567 --prefix "$(nv R4)" --yes
expect_refused R4 "a commit that does not exist" "not an ancestor of main" "$(nv R4)"
g init -q --bare "$WORKDIR/empty.origin.git"
run_arm_script "$FX/deploy/claude/senate-arm.sh" "$NOIN" --commit "$C2" --prefix "$(nv R5)" --yes --url "file://$WORKDIR/empty.origin.git"
expect_refused R5 "a source without main" "fetching main from .* failed" "$(nv R5)"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$(nv R6)" --force
expect_refused R6 "an unknown argument" "unknown argument" "$(nv R6)"
ARM_NO_URL=1 run_arm "$FX" "$NOIN" --commit "$C2" --prefix
expect_refused R7 "--prefix without a value" "--prefix needs a value"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix pub-relative --yes
expect_refused R8 "a relative prefix" "must be an absolute path" "$WORKDIR/cwd/pub-relative"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$PUBLISHED" --yes
expect_refused R9 "the published directory itself" "resolves to the published directory"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$PUBLISHED/sub" --yes
expect_refused R10 "a directory below the published one" "resolves to the published directory"
ln -s /usr/local "$WORKDIR/lnk-usr-local"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/lnk-usr-local/libexec/senate" --yes
expect_refused R11 "the published directory reached through a symlink under \$TMPDIR" "resolves to the published directory"
ln -s "$PUBLISHED" "$WORKDIR/lnk-published"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/lnk-published" --yes
expect_refused R12 "a symlink under \$TMPDIR naming the published directory (dangling or not)" \
  "resolves to the published directory|does not resolve"
R13P="$WORKDIR/outside/pub"
TMPDIR="$NARROW" run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$R13P" --yes
expect_refused R13 "a prefix outside \$TMPDIR and .scratch/" "is not strictly under" "$R13P"
TMPDIR="$NARROW" run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$NARROW" --yes
expect_refused R14 "\$TMPDIR itself (strictly under, not equal)" "is not strictly under" "$NARROW/MANIFEST"
TMPDIR="$NARROW" run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$NARROW-evil/pub" --yes
expect_refused R15 "a sibling of \$TMPDIR sharing its prefix string" "is not strictly under" "$NARROW-evil"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/nonexistent/../../escape" --yes
expect_refused R16 "a prefix whose unresolvable tail carries .." "does not resolve" "$WORKDIR/nonexistent"
: > "$WORKDIR/afile"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/afile/pub" --yes
expect_refused R17 "a prefix through a regular file" "does not resolve"
ARM_NO_URL=1 run_arm "$FX" "$NOIN" --commit "$C2" --yes
expect_refused R18 "publish mode (no --prefix) as a non-root user" "must run as root"
ARM_NO_URL=1 run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$(nv R32)" --yes
expect_refused R32 "FLIP: --prefix without --url (the test mode never touches the network)" "needs --url file://" "$(nv R32)"
run_arm_script "$FX/deploy/claude/senate-arm.sh" "$NOIN" --commit "$C2" --prefix "$(nv R33)" --yes --url "$GITHUB_URL"
expect_refused R33 "FLIP: --prefix with an https --url" "--url must be file://" "$(nv R33)"
run_arm_script "$FX/deploy/claude/senate-arm.sh" "$NOIN" --commit "$C2" --prefix "$(nv R41)" --yes --url "file://relative/path"
expect_refused R41 "--url file:// without an absolute path" "--url must be file://" "$(nv R41)"

# R38: the staging parent must be a real 0700 directory the caller owns.
mkdir -p "$WORKDIR/stg" && mkdir -m 0755 "$WORKDIR/stg/.senate-staging"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/stg/pub" --yes
expect_refused R38 "a staging parent (.senate-staging) that is not mode 0700" "is not owned by .* with mode 0700" "$WORKDIR/stg/pub"
mkdir -p "$WORKDIR/stg2" "$WORKDIR/stg2-target" && ln -s "$WORKDIR/stg2-target" "$WORKDIR/stg2/.senate-staging"
run_arm "$FX" "$NOIN" --commit "$C2" --prefix "$WORKDIR/stg2/pub" --yes
expect_refused R39 "a staging parent that is a symlink" "is not a real directory" "$WORKDIR/stg2/pub"

# Simulated root: the euid probe is the constant 0 and /usr/bin/sudo is a
# stub that only logs. Each case refuses before sudo; R22 proves it.
SUDO_LOG="$WORKDIR/stub-sudo.log"
cat > "$WORKDIR/stub-sudo" <<STUB_EOF
#!/bin/sh
echo "stub sudo called: \$*" >> "$SUDO_LOG"
exit 97
STUB_EOF
chmod 755 "$WORKDIR/stub-sudo"
SIMROOT="$WORKDIR/simroot-arm.sh"
mutate_first "$ARM_SRC" "$WORKDIR/simroot.tmp" 'CURRENT_EUID="$(/usr/bin/id -u)"' '  CURRENT_EUID=0'
sed "s#/usr/bin/sudo#$WORKDIR/stub-sudo#g" "$WORKDIR/simroot.tmp" > "$SIMROOT"
chmod 755 "$SIMROOT"
grep -q '/usr/bin/sudo' "$SIMROOT" && setup_fail "the simulated-root copy still names the real sudo."
run_arm_script "$SIMROOT" "$NOIN" --commit "$C2" --prefix "$(nv R19)" --yes --url "$(url_of "$FX")"
expect_refused R19 "--prefix as root (simulated)" "must not run as root" "$(nv R19)"
( unset SUDO_USER; run_arm_script "$SIMROOT" "$NOIN" --commit "$C2" --yes; printf '%s\n%s' "$ARM_RC" "$ARM_OUT" > "$WORKDIR/r20" )
ARM_RC="$(head -n 1 "$WORKDIR/r20")"; ARM_OUT="$(tail -n +2 "$WORKDIR/r20")"
expect_refused R20 "root (simulated) without SUDO_USER" "SUDO_USER is not set"
SUDO_USER=root run_arm_script "$SIMROOT" "$NOIN" --commit "$C2" --yes
expect_refused R21 "root (simulated) with SUDO_USER=root" "SUDO_USER is root"
ME="$(/usr/bin/id -un)"
SUDO_USER="$ME" run_arm_script "$SIMROOT" "$NOIN" --commit "$C2" --yes --url "$(url_of "$FX")"
expect_refused R34 "root (simulated): --url outside the test mode" "--url is test-mode only"
SUDO_USER="$ME" run_arm_script "$SIMROOT" "$NOIN" --commit "$C2" --yes --tty "$WORKDIR/in.yes"
expect_refused R35 "root (simulated): --tty outside the test mode" "--tty is test-mode only"

simroot_at() {
  # simroot_at <script> <published-dir>
  mutate_first "$SIMROOT" "$1" "PUBLISHED_DIR=\"$PUBLISHED\"" "PUBLISHED_DIR=\"$2\""
  return 0
}
mkdir -p "$WORKDIR/fake-own/libexec"
simroot_at "$WORKDIR/simroot-own.sh" "$WORKDIR/fake-own/libexec/senate"
SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-own.sh" "$NOIN" --commit "$C2" --yes
expect_refused R28 "root (simulated): a published-directory ancestor not owned by root" \
  "fake-own exists and is not owned by root" "$WORKDIR/fake-own/libexec/senate"
ln -s "$WORKDIR/fake-own" "$WORKDIR/lnk-own"
simroot_at "$WORKDIR/simroot-lnk.sh" "$WORKDIR/lnk-own/libexec/senate"
SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-lnk.sh" "$NOIN" --commit "$C2" --yes
expect_refused R29 "root (simulated): a published-directory ancestor that is a symlink" \
  "lnk-own is a symbolic link" "$WORKDIR/fake-own/libexec/senate"
R30D="/private/tmp/senate-test-arm-absent-$$"
[ ! -e "$R30D" ] || setup_fail "$R30D exists; R30 needs it absent."
simroot_at "$WORKDIR/simroot-ww.sh" "$R30D/senate"
SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-ww.sh" "$NOIN" --commit "$C2" --yes
expect_refused R30 "root (simulated): a root-owned ancestor writable by others (/private/tmp, 1777)" \
  "/private/tmp is writable by group or others" "$R30D"
mkdir -p "$WORKDIR/fake-acl/libexec"
chmod +a "everyone allow add_file" "$WORKDIR/fake-acl"
simroot_at "$WORKDIR/simroot-acl.sh" "$WORKDIR/fake-acl/libexec/senate"
SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-acl.sh" "$NOIN" --commit "$C2" --yes
expect_refused R37 "root (simulated): a published-directory ancestor carrying an ACL" \
  "fake-acl carries an ACL" "$WORKDIR/fake-acl/libexec/senate"
# R31: every directory check passes (a relocated published dir under
# /var/empty, root-owned 0555 and ACL-free, whose other components do not
# exist), so the location check is what refuses: this copy is not the
# published one and not stdin.
R31D="/var/empty/senate-test-arm-absent-$$/senate"
[ ! -e "${R31D%/senate}" ] || setup_fail "${R31D%/senate} exists; R31 needs it absent."
simroot_at "$WORKDIR/simroot-loc.sh" "$R31D"
SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-loc.sh" "$NOIN" --commit "$C2" --yes
expect_refused R31 "FLIP: root (simulated) running a copy that is neither stdin nor the published path" \
  "Root never runs a checkout's copy" "${R31D%/senate}"
ARM_SPY_PATH="$SPY" SUDO_USER="$ME" run_arm_script "$WORKDIR/simroot-own.sh" "$NOIN" --commit "$C2" --yes
pass_if A5b "root (simulated) with spies first on PATH refuses (R28) and no spy runs" \
  "$([ "$ARM_RC" = 1 ] && [ ! -e "$SPY_LOG" ] && echo 0 || echo 1)" "$(cat "$SPY_LOG" 2>/dev/null | head -n 3 | tr '\n' ' ')"
pass_if R22 "no simulated-root case reached sudo (the stub never ran)" "$([ ! -e "$SUDO_LOG" ] && echo 0 || echo 1)" "$(cat "$SUDO_LOG" 2>/dev/null || true)"

bad_commit_case() {
  # bad_commit_case <id> <description> <ERE> <cmd...>: a commit on a branch
  # off C2 is made the SOURCE's main, published, then the source's main is
  # restored.
  local id="$1" desc="$2" re="$3" sha; shift 3
  g -C "$FX" checkout -q -b "bad-$id" "$C2"
  sha="$(commit_change "$FX" "bad $id" "$@")"
  g -C "$FX" checkout -q main
  g -C "$FX" push -q origin "bad-$id"
  g --git-dir="$FX.origin.git" update-ref refs/heads/main "$sha"
  run_arm "$FX" "$NOIN" --commit "$sha" --prefix "$(nv "$id")" --yes
  expect_refused "$id" "$desc" "$re" "$(nv "$id")"
  g --git-dir="$FX.origin.git" update-ref refs/heads/main "$C2"
  return 0
}
bad_commit_case R24 "a published file missing at the commit" "deploy/claude/seat-settings.json does not exist at" \
  rm deploy/claude/seat-settings.json
bad_commit_case R25 "seat-settings.json at the commit is not JSON" "is not a JSON object" \
  sh -c 'echo "not json {" > deploy/claude/seat-settings.json'
bad_commit_case R43 "open-seat-settings.json missing at the commit" "deploy/claude/open-seat-settings.json does not exist at" \
  rm deploy/claude/open-seat-settings.json
bad_commit_case R44 "open-seat-settings.json at the commit is not JSON" "open-seat-settings.json at .* is not a JSON object" \
  sh -c 'echo "not json {" > deploy/claude/open-seat-settings.json'
bad_commit_case R26 "a guard at the commit that is not valid sh" "is not valid POSIX sh" \
  sh -c 'echo "if then fi (" >> deploy/claude/guards/guard-foreman-agent.sh'
bad_commit_case R27 "a guard at the commit without the #!/bin/sh shebang" "does not start with #!/bin/sh" \
  sh -c 'printf "#!/bin/bash\necho\n" > deploy/claude/guards/guard-architect-agent.sh'
bad_commit_case R40 "senate-arm.sh at the commit without the #!/bin/bash shebang" "senate-arm.sh at .* does not start with #!/bin/bash" \
  sh -c 'printf "#!/usr/bin/env bash\necho\n" > deploy/claude/senate-arm.sh'
bad_commit_case R42 "a published path that is a symlink in the commit's tree" "is not a regular file \\(tree entry: 120000" \
  sh -c 'rm deploy/claude/seat-settings.json && ln -s ../../.gitignore deploy/claude/seat-settings.json'

# The public suite exercises the shipped publisher implementation.
# ================================================================================
# S: nothing real was touched, and nothing was left behind.
# ================================================================================
pass_if S1 "$PUBLISHED is exactly as it was before the battery" "$([ "$(pub_fingerprint)" = "$PUB_BEFORE" ] && echo 0 || echo 1)"
pass_if S2 "no publisher work directory was left in \$TMPDIR" "$([ "$(arm_tmp_count)" = "$ARM_TMP_BEFORE" ] && echo 0 || echo 1)"
left="$(find "$WORKDIR" -path '*/.senate-staging/arm.*' 2>/dev/null | head -n 3)"
pass_if S4 "no staging directory was left under any .senate-staging parent" "$([ -z "$left" ] && echo 0 || echo 1)" "$left"
pass_if S3 "nothing was published directly into \$TMPDIR or the battery's cwd" \
  "$([ ! -e "${TMPDIR%/}/MANIFEST" ] && [ ! -e "${TMPDIR%/}/seat-settings.json" ] && [ -z "$(ls -A "$WORKDIR/cwd")" ] && echo 0 || echo 1)"

echo
if [ "$failures" -eq 0 ]; then
  echo "ALL $assertions ARM ASSERTIONS PASSED: published from a fresh fetch of the source only,"
  echo "round-tripped, repaired when tampered, shown in full when new, confirmed only by 'yes' from"
  echo "the terminal; the caller's repo, working tree and PATH had no effect; every precondition"
  echo "refused without publishing any files."
  exit 0
else
  echo "ARM BATTERY FAILED: $failures of $assertions assertions. See FAIL rows above." >&2
  exit 1
fi
