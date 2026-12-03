#!/bin/bash
# The environment root runs with is fixed FIRST, before anything else is
# evaluated: a fixed PATH (so no user-writable directory -- ~/.nvm/...,
# /opt/homebrew/bin -- can supply a binary root runs), no TMPDIR, no GIT_*
# variable, no BASH_ENV/ENV/CDPATH, and no function a caller exported.
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
SENATE_ARM_CALLER_TMPDIR="${TMPDIR:-}" # read by the --prefix test mode only
unset TMPDIR BASH_ENV ENV CDPATH
for senate_arm_v in $(compgen -e); do
  case "$senate_arm_v" in GIT_*) unset "$senate_arm_v" ;; esac
done
for senate_arm_v in $(compgen -A function); do unset -f "$senate_arm_v"; done
unset senate_arm_v
IFS=$' \t\n'
LC_ALL=C
export LC_ALL
umask 022
set -euo pipefail
# How this script is being read: 0 elements means from stdin (the bootstrap,
# `... | sudo /bin/bash -s -- ...`), otherwise the path it was started as.
SENATE_ARM_SOURCE_COUNT=${#BASH_SOURCE[@]}
SENATE_ARM_SELF="${BASH_SOURCE[0]:-}"

# senate-arm.sh -- publishes the Senate core, root-owned, from reviewed main
# on GitHub (D30, TSD 2.40.1 C17).
#
#   sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha> [--yes]
#   deploy/claude/senate-arm.sh --commit <sha> --prefix <dir> --url file://<repo>
#                               [--tty <file>] [--yes]            (test mode)
#
# BOOTSTRAP (the first publish, and only then). The human runs this from
# their own, unsandboxed terminal, piping the script straight from GitHub so
# no working-tree byte is involved:
#
#   gh api -H 'Accept: application/vnd.github.raw+json' \
#     'repos/cadamantidis/the-senate/contents/deploy/claude/senate-arm.sh?ref=<sha>' \
#     | sudo /bin/bash -s -- --commit <sha>
#
# (GitHub's REST docs, "Get repository content": "application/vnd.github.raw+json:
# Returns the raw file contents for files and symlinks.") The run publishes
# this script too, so every later publish is
#
#   sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha>
#
# which is the root-owned copy from the previous reviewed commit. A change to
# senate-arm.sh itself therefore takes effect from the run AFTER the one that
# publishes it. In publish mode the script refuses to run from anywhere else
# (a checkout, a copy): root never runs bytes from a working tree.
#
# WHAT IT PUBLISHES, into /usr/local/libexec/senate/ (root:wheel 0755):
#   guard-{architect,foreman}-{bash,write,agent}.sh  root:wheel 0555
#   senate-launch.sh                                 root:wheel 0555
#   seat-settings.json                               root:wheel 0444
#   open-seat-settings.json                          root:wheel 0444
#   senate-arm.sh (this script)                      root:wheel 0555
#   MANIFEST (the commit, and a sha256 per file)     root:wheel 0444
# with every ACL removed (chmod -N). Root ownership is the boundary against
# every user-owned process: a guard script edit takes effect in a running
# session immediately (V6). `schg` is NOT used: it adds nothing against root.
#
# Publication fetches reviewed upstream main into a fresh, isolated repository.
# It verifies the requested commit against that branch and reads only regular
# file blobs from the fetched tree. Staging is removed when publication exits.
#
# WHY THE STAGING PARENT IS /usr/local/libexec/.senate-staging: it sits under
# the same two ancestors the published directory does (/usr/local and
# /usr/local/libexec), which are checked to be real, root-owned, not group-
# or other-writable and ACL-free before anything is created; it is itself
# checked to be a real root-owned 0700 directory with no ACL. So no user
# process can enter, rename or replace the staging tree. It is a sibling,
# not /usr/local/libexec/senate/.staging, so the published directory holds
# only what the MANIFEST names, and does not have to exist before the human
# confirms. (TMPDIR is never used: it is user-controlled.)
#
# AUTHENTICATION. The token comes from
# `gh auth token`, run AS SUDO_USER (never as root): gh's absolute path is
# discovered by SUDO_USER's own login shell (sudo -i, `command -v gh`), for
# this one call only, and gh is then run by that absolute path. The token
# reaches root's git only through the GIT_CONFIG_COUNT / GIT_CONFIG_KEY_0 /
# GIT_CONFIG_VALUE_0 environment (git-config(1)) as an http.extraHeader --
# never in any argv, where `ps` would show it. Redirects are refused, so the
# header is sent to github.com only. If gh fails, this refuses.
#
# BEFORE REPLACING ANYTHING it compares what is INSTALLED -- each file's
# bytes, owner, mode and ACL, the directory's owner, mode and ACL, and the
# MANIFEST -- against the fetched content, and says what differs: CHANGED
# (with a unified diff), NEW (with the FULL content, paged on a terminal:
# a first publish shows everything it installs), REPAIR (same bytes, wrong
# owner/mode/ACL). A tampered install is therefore repaired, never "Nothing
# to do"; only a fully intact install equal to the fetch is left alone.
# It then asks for the literal answer `yes`, read from /dev/tty and NEVER
# from stdin (the bootstrap feeds this script itself on stdin; every child
# process here reads /dev/null). --yes skips the question. Anything else --
# no answer, EOF, "y", no terminal -- changes nothing.
#
# ENVIRONMENT. PATH is fixed and every tool is called by absolute path, git
# always as /usr/bin/git. What bash itself reads at startup (BASH_ENV,
# SHELLOPTS, PS4, exported functions) is removed by sudo's env_reset before
# this script exists; the lines above clear the rest.
#
# --prefix <dir>: THE TEST MODE, the only mode deploy/claude/test-arm.sh
# uses. It REFUSES to run as root. It installs into <dir>, which must resolve
# strictly under the caller's $TMPDIR or this checkout's .scratch/ and never
# to (or under) /usr/local/libexec/senate; skips the euid/SUDO_USER
# requirement and every ownership step (each skip is printed; the expected
# owner is the caller); never invokes sudo or gh; and REQUIRES --url
# file://<absolute path to a local repository>, so it never touches the
# network (git is also limited to the file protocol). --tty <file> stands in
# for /dev/tty as the confirmation source, test mode only.
#
# Exit 0: published, or already intact and current. Exit 1: refused, nothing
# published (except where a message says a partial install happened, which
# only an I/O failure mid-replace can cause; re-run it).

PUBLISHED_DIR="/usr/local/libexec/senate"
SOURCE_URL_PUBLISH="https://github.com/cadamantidis/the-senate.git"

# installed-name|source-path|mode, in MANIFEST order.
FILES="guard-architect-agent.sh|deploy/claude/guards/guard-architect-agent.sh|0555
guard-architect-bash.sh|deploy/claude/guards/guard-architect-bash.sh|0555
guard-architect-write.sh|deploy/claude/guards/guard-architect-write.sh|0555
guard-foreman-agent.sh|deploy/claude/guards/guard-foreman-agent.sh|0555
guard-foreman-bash.sh|deploy/claude/guards/guard-foreman-bash.sh|0555
guard-foreman-write.sh|deploy/claude/guards/guard-foreman-write.sh|0555
senate-launch.sh|deploy/claude/senate-launch.sh|0555
seat-settings.json|deploy/claude/seat-settings.json|0444
open-seat-settings.json|deploy/claude/open-seat-settings.json|0444
senate-arm.sh|deploy/claude/senate-arm.sh|0555"

MODE=""
STAGE=""
SGIT_AUTH_HEADER=""
PAGE=0

refuse() {
  echo "senate-arm.sh: REFUSED: $*" >&2
  echo "senate-arm.sh: nothing was published." >&2
  exit 1
}

say() { echo "senate-arm.sh: $*" >&2; }

usage() {
  /bin/cat <<'USAGE_EOF'
Usage:
  sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha> [--yes]
  deploy/claude/senate-arm.sh --commit <sha> --prefix <dir> --url file://<repo> [--tty <file>] [--yes]

Publishes the six guard scripts, senate-launch.sh, seat-settings.json,
open-seat-settings.json and senate-arm.sh itself from <sha> -- which must
be in the history of main as fetched fresh from
https://github.com/cadamantidis/the-senate.git -- into
/usr/local/libexec/senate/, root:wheel (scripts 0555, settings 0444), ACLs
removed, with a MANIFEST of the commit and a sha256 per file. Shows what
differs from the installed copy (full content for anything new) and asks for
`yes` on /dev/tty first; --yes skips the question.

The first publish (bootstrap), from your own unsandboxed terminal:
  gh api -H 'Accept: application/vnd.github.raw+json' \
    'repos/cadamantidis/the-senate/contents/deploy/claude/senate-arm.sh?ref=<sha>' \
    | sudo /bin/bash -s -- --commit <sha>
Every later publish runs the published copy:
  sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha>

--prefix <dir> is the unprivileged test mode: it refuses root, installs into
<dir> (strictly under $TMPDIR or this checkout's .scratch/), skips every
ownership step, needs --url file://<local repo>, never uses the network, sudo
or gh. --tty <file> replaces /dev/tty as the answer source (test mode only).
USAGE_EOF
}

# --- path helpers (builtins, cd -P) --------------------------------------------
# canon_path <abs-path>: CANON = the physical path of the nearest existing
# ancestor, with the non-existing tail re-appended. Returns 1 when the tail
# carries a .. or . component, a component is not a directory, or nothing
# resolves.
canon_path() {
  local dir="$1" tail="" base
  case "$dir" in /*) ;; *) return 1 ;; esac
  while [[ ! -d "$dir" ]]; do
    # A component that exists but is not a directory -- a file, or a
    # DANGLING symlink -- is refused: a dangling link would otherwise leave
    # its target unresolved and could point anywhere, including the
    # published directory.
    if [[ -e "$dir" || -L "$dir" ]]; then return 1; fi
    base="${dir##*/}"
    if [[ -z "$tail" ]]; then tail="$base"; else tail="$base/$tail"; fi
    dir="${dir%/*}"
    [[ -n "$dir" ]] || dir="/"
  done
  case "/$tail/" in */../*|*/./*) return 1 ;; esac
  dir="$(cd -P -- "$dir" 2>/dev/null && pwd -P)" || return 1
  if [[ -z "$tail" ]]; then CANON="$dir"
  elif [[ "$dir" == "/" ]]; then CANON="/$tail"
  else CANON="$dir/$tail"
  fi
  return 0
}
strictly_under() {
  # $1 path, $2 root. A proper prefix with a / boundary; an empty root admits
  # nothing.
  [[ -n "$2" ]] || return 1
  case "$1" in "$2"/*) return 0 ;; esac
  return 1
}
has_acl() {
  # has_acl <path>: 0 when the path carries an ACL, or when that cannot be
  # determined (ls failed) -- callers treat both as "not clean".
  local out
  out="$(/bin/ls -lde -- "$1" 2>/dev/null)" || return 0
  [[ "$out" == *$'\n'* ]]
}
safe_dir() {
  # safe_dir <path> <label>: refuse unless <path> is absent, or a real
  # directory with no ACL, owned by WANT_UID, not group- or other-writable.
  local p="$1" m
  if [[ -L "$p" ]]; then
    refuse "$p is a symbolic link. The published core is written only into real, root-owned directories."
  fi
  [[ -e "$p" ]] || return 0
  [[ -d "$p" ]] || refuse "$p exists and is not a directory."
  if has_acl "$p"; then
    refuse "$p carries an ACL (/bin/ls -le shows it). An ACL can grant write access the mode does not show; remove it (chmod -N) before publishing."
  fi
  if [[ "$(/usr/bin/stat -f %u "$p")" != "$WANT_UID" ]]; then
    refuse "$p exists and is not owned by $WANT_OWNER_LABEL. Fix its ownership before publishing."
  fi
  m="$(/usr/bin/stat -f %Lp "$p")"
  [[ "$m" =~ ^[0-7]{3,4}$ ]] || refuse "could not read the mode of $p."
  if (( 8#$m & 8#022 )); then
    refuse "$p is writable by group or others (mode $m). The published core is written only below directories only root can write."
  fi
  return 0
}
file_drift() {
  # file_drift <path> <octal-mode-without-leading-0>: DRIFT = "" when the
  # path is a regular file with that mode, the expected owner and no ACL;
  # otherwise the reasons, space-separated.
  local p="$1" want="$2" uid gid m
  DRIFT=""
  if [[ -L "$p" || ! -f "$p" ]]; then DRIFT="not-a-regular-file"; return 0; fi
  read -r uid gid m <<< "$(/usr/bin/stat -f '%u %g %Lp' "$p" 2>/dev/null || echo "- - -")"
  [[ "$m" == "$want" ]] || DRIFT="$DRIFT mode-$m"
  [[ "$uid" == "$WANT_UID" ]] || DRIFT="$DRIFT owner-$uid"
  if [[ -n "$WANT_GID" && "$gid" != "$WANT_GID" ]]; then DRIFT="$DRIFT group-$gid"; fi
  if has_acl "$p"; then DRIFT="$DRIFT acl"; fi
  DRIFT="${DRIFT# }"
  return 0
}
sha256_of() { /usr/bin/shasum -a 256 "$1" | /usr/bin/awk '{print $1}'; }

# --- git, in the fresh staging repository only ---------------------------------
# A subshell with an environment built from nothing: every inherited
# variable except PATH is unset, then only what git needs is exported. The
# auth header (publish mode) is exported, never passed as an argument.
sgit() (
  local v
  for v in $(compgen -e); do
    case "$v" in PATH|LC_ALL) ;; *) unset "$v" 2>/dev/null || true ;; esac
  done
  export HOME="$STAGE" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    GIT_GRAFT_FILE=/dev/null GIT_NO_REPLACE_OBJECTS=1 GIT_TERMINAL_PROMPT=0 \
    GIT_ASKPASS=/usr/bin/false SSH_ASKPASS=/usr/bin/false
  # SGIT_AUTH_HEADER is a plain (unexported) shell variable, so the loop
  # above leaves it alone; it is exported to git only here, by name.
  if [[ -n "$SGIT_AUTH_HEADER" ]]; then
    export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.extraHeader GIT_CONFIG_VALUE_0="$SGIT_AUTH_HEADER"
  fi
  exec /usr/bin/git -c core.commitGraph=false -c transfer.fsckObjects=true \
    -c credential.helper= -c core.hooksPath=/dev/null -c core.fsmonitor=false \
    -c http.followRedirects=false -c protocol.allow=never -c "protocol.$GIT_PROTOCOL.allow=always" \
    "$@" < /dev/null
)

fetch_main() {
  # A fresh bare repository in the staging directory, holding exactly the
  # history of main at SOURCE_URL.
  sgit init --quiet --bare "$SRC_GIT" >/dev/null 2>&1 || return 1
  local rc=0
  SGIT_AUTH_HEADER="$AUTH_HEADER"
  sgit --git-dir="$SRC_GIT" fetch --quiet --no-tags \
    "$SOURCE_URL" "+refs/heads/main:refs/heads/main" 2> "$STAGE/fetch.err" || rc=1
  SGIT_AUTH_HEADER=""
  return "$rc"
}

get_token() {
  # As SUDO_USER, never root: gh's absolute path from SUDO_USER's login
  # shell, then `gh auth token` by that path. stdin is /dev/null for both.
  local gh token
  gh="$(/usr/bin/sudo -u "$SUDO_USER" -i command -v gh < /dev/null 2>/dev/null | /usr/bin/tail -n 1)" || gh=""
  [[ "$gh" =~ ^/[A-Za-z0-9._/+-]+$ && -x "$gh" ]] \
    || refuse "could not find gh for $SUDO_USER (\`command -v gh\` in $SUDO_USER's login shell gave '${gh}'). The repository is private; install gh and run \`gh auth login\` as $SUDO_USER."
  token="$(/usr/bin/sudo -u "$SUDO_USER" -H -- "$gh" auth token < /dev/null 2>/dev/null)" || token=""
  [[ "$token" =~ ^[A-Za-z0-9_]{20,255}$ ]] \
    || refuse "\`$gh auth token\` as $SUDO_USER did not return a token. The repository is private: run \`gh auth login\` as $SUDO_USER, check \`gh auth status\`, and re-run."
  # GitHub takes a token as the HTTP password for git over HTTPS; this is
  # that Basic credential. printf is a builtin, so the token is never argv.
  AUTH_HEADER="Authorization: Basic $(printf 'x-access-token:%s' "$token" | /usr/bin/base64 | /usr/bin/tr -d '\n')"
  return 0
}

show_content() {
  # show_content <label> <file>: the full content, paged when a human is at
  # a terminal and will be asked; otherwise printed between markers.
  if [[ "$PAGE" -eq 1 ]]; then
    /usr/bin/env -i TERM="${TERM:-dumb}" HOME="$STAGE" LESSSECURE=1 \
      /usr/bin/less -- "$2" < /dev/tty > /dev/tty 2>&1 || true
  else
    echo "----- begin $1 -----"
    /bin/cat -- "$2"
    echo "----- end $1 -----"
  fi
  return 0
}

# shellcheck disable=SC2329  # invoked by the EXIT trap in main
cleanup() {
  if [[ -n "$STAGE" && -d "$STAGE" ]]; then /bin/rm -rf -- "$STAGE"; fi
  return 0
}

main() {
  # No child process may read this script's stdin: in the bootstrap it is
  # the script itself.
  exec < /dev/null

  local COMMIT="" PREFIX="" PREFIX_SET=0 ASSUME_YES=0 URL_ARG="" URL_SET=0 TTY_ARG="" TTY_SET=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --commit)
        [[ $# -ge 2 ]] || refuse "--commit needs a value."
        COMMIT="$2"; shift 2 ;;
      --prefix)
        [[ $# -ge 2 ]] || refuse "--prefix needs a value."
        PREFIX="$2"; PREFIX_SET=1; shift 2 ;;
      --url)
        [[ $# -ge 2 ]] || refuse "--url needs a value."
        URL_ARG="$2"; URL_SET=1; shift 2 ;;
      --tty)
        [[ $# -ge 2 ]] || refuse "--tty needs a value."
        TTY_ARG="$2"; TTY_SET=1; shift 2 ;;
      --yes) ASSUME_YES=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) refuse "unknown argument '$1'. See --help." ;;
    esac
  done

  [[ -n "$COMMIT" ]] || refuse "--commit <sha> is required: the reviewed commit on main to publish."
  [[ "$COMMIT" =~ ^[0-9a-f]{7,40}$ ]] \
    || refuse "--commit must be 7 to 40 lowercase hex digits (a commit id, not a ref name), got '$COMMIT'."

  # --- mode and privilege ------------------------------------------------------
  local CURRENT_EUID
  CURRENT_EUID="$(/usr/bin/id -u)"
  if [[ "$PREFIX_SET" -eq 1 ]]; then
    MODE="prefix"
    [[ "$CURRENT_EUID" != 0 ]] \
      || refuse "--prefix is the unprivileged test mode and must not run as root. Publish for real without --prefix."
    [[ "$URL_SET" -eq 1 ]] \
      || refuse "--prefix needs --url file://<local repository>: the test mode never touches the network."
    [[ "$URL_ARG" =~ ^file:///[A-Za-z0-9._/+-]+$ ]] \
      || refuse "--url must be file:// followed by an absolute path (plain characters only), got '$URL_ARG'. The test mode never touches the network."
    SOURCE_URL="$URL_ARG"
    GIT_PROTOCOL="file"
    WANT_UID="$CURRENT_EUID"
    WANT_GID=""
    WANT_OWNER_LABEL="the caller (uid $CURRENT_EUID; --prefix test mode)"
  else
    MODE="publish"
    [[ "$URL_SET" -eq 0 ]] || refuse "--url is test-mode only (with --prefix). Publishing always fetches $SOURCE_URL_PUBLISH."
    [[ "$TTY_SET" -eq 0 ]] || refuse "--tty is test-mode only (with --prefix). Publishing reads its answer from /dev/tty."
    [[ "$CURRENT_EUID" == 0 ]] \
      || refuse "must run as root (effective uid 0): sudo $PUBLISHED_DIR/senate-arm.sh --commit <sha>. For a test install use --prefix <dir>."
    [[ -n "${SUDO_USER:-}" ]] \
      || refuse "SUDO_USER is not set. Run this through sudo from your own account, so gh runs as you and never as root."
    [[ "$SUDO_USER" != "root" ]] \
      || refuse "SUDO_USER is root. Run sudo from your own account, so gh runs as you and never as root."
    [[ "$SUDO_USER" =~ ^[A-Za-z0-9._-]+$ ]] || refuse "SUDO_USER '$SUDO_USER' is not a plain account name."
    SOURCE_URL="$SOURCE_URL_PUBLISH"
    GIT_PROTOCOL="https"
    WANT_UID=0
    WANT_GID=0
    WANT_OWNER_LABEL="root"
  fi
  AUTH_HEADER=""

  # --- the destination -------------------------------------------------------------
  local DEST PREFIX_CANON PUB_CANON pub ROOT_TMP ROOT_SCRATCH REPO_DIR=""
  if [[ "$MODE" == "prefix" ]]; then
    case "$PREFIX" in
      /*) ;;
      *) refuse "--prefix must be an absolute path, got '$PREFIX'." ;;
    esac
    canon_path "$PREFIX" || refuse "--prefix '$PREFIX' does not resolve (a .. or . component, or no existing ancestor)."
    PREFIX_CANON="$CANON"
    PUB_CANON="$PUBLISHED_DIR"
    if canon_path "$PUBLISHED_DIR"; then PUB_CANON="$CANON"; fi
    for pub in "$PUBLISHED_DIR" "$PUB_CANON"; do
      if [[ "$PREFIX_CANON" == "$pub" ]] || strictly_under "$PREFIX_CANON" "$pub"; then
        refuse "--prefix '$PREFIX' resolves to the published directory $PUBLISHED_DIR. The test mode never writes there; publish with sudo and no --prefix."
      fi
    done
    ROOT_TMP=""
    case "$SENATE_ARM_CALLER_TMPDIR" in
      /*) if canon_path "${SENATE_ARM_CALLER_TMPDIR%/}"; then ROOT_TMP="$CANON"; fi ;;
    esac
    ROOT_SCRATCH=""
    if [[ "$SENATE_ARM_SOURCE_COUNT" -gt 0 && "$SENATE_ARM_SELF" == */* ]]; then
      REPO_DIR="$(cd -P -- "${SENATE_ARM_SELF%/*}/../.." 2>/dev/null && pwd -P)" || REPO_DIR=""
      if [[ -n "$REPO_DIR" ]] && canon_path "$REPO_DIR/.scratch"; then ROOT_SCRATCH="$CANON"; fi
    fi
    if ! strictly_under "$PREFIX_CANON" "$ROOT_TMP" && ! strictly_under "$PREFIX_CANON" "$ROOT_SCRATCH"; then
      refuse "--prefix '$PREFIX' (resolved: $PREFIX_CANON) is not strictly under \$TMPDIR (${ROOT_TMP:-unset}) or ${REPO_DIR:-<this checkout>}/.scratch. The test mode writes nowhere else."
    fi
    DEST="$PREFIX_CANON"
    [[ -n "$TTY_ARG" || "$TTY_SET" -eq 0 ]] || refuse "--tty needs a non-empty path."
  else
    DEST="$PUBLISHED_DIR"
  fi
  local DEST_PARENT="${DEST%/*}"
  local DEST_GRANDPARENT="${DEST_PARENT%/*}"
  local STAGING_PARENT="$DEST_PARENT/.senate-staging"

  # Root must never write through a link, into a directory someone else
  # owns, below a directory others can write, or below one with an ACL: any
  # of these would let a user-owned process receive, swap or rename away the
  # "root-owned" core (a writable parent lets its owner rename the published
  # directory and put its own in its place). Checked for the published
  # directory and its two ancestors (/usr/local/libexec, /usr/local) --
  # derived from PUBLISHED_DIR so the battery can relocate all three -- and
  # for the staging parent.
  if [[ "$MODE" == "publish" ]]; then
    [[ -n "$DEST_GRANDPARENT" && -d "$DEST_GRANDPARENT" ]] || refuse "$DEST_GRANDPARENT does not exist."
    for pub in "$DEST_GRANDPARENT" "$DEST_PARENT" "$DEST" "$STAGING_PARENT"; do
      safe_dir "$pub"
    done
    # Root never runs bytes from a working tree: only the bootstrap (this
    # script on stdin, straight from GitHub) or the published copy.
    if [[ "$SENATE_ARM_SOURCE_COUNT" -ne 0 && "$SENATE_ARM_SELF" != "$PUBLISHED_DIR/senate-arm.sh" ]]; then
      refuse "this is $SENATE_ARM_SELF, not the published $PUBLISHED_DIR/senate-arm.sh. Root never runs a checkout's copy. Run: sudo $PUBLISHED_DIR/senate-arm.sh --commit <sha>; or, for the first publish, the bootstrap in --help."
    fi
  fi

  # --- the staging directory -------------------------------------------------------
  if [[ "$MODE" == "publish" ]]; then
    if [[ ! -e "$DEST_PARENT" ]]; then
      /usr/bin/install -d -m 0755 -o root -g wheel "$DEST_PARENT" || refuse "could not create $DEST_PARENT."
      /bin/chmod -N "$DEST_PARENT" 2>/dev/null || true
    fi
  else
    /bin/mkdir -p -- "$DEST_PARENT" || refuse "could not create $DEST_PARENT."
  fi
  if [[ ! -e "$STAGING_PARENT" && ! -L "$STAGING_PARENT" ]]; then
    /bin/mkdir -m 0700 -- "$STAGING_PARENT" || refuse "could not create $STAGING_PARENT."
  fi
  [[ ! -L "$STAGING_PARENT" && -d "$STAGING_PARENT" ]] || refuse "$STAGING_PARENT is not a real directory."
  [[ "$(/usr/bin/stat -f '%u %Lp' "$STAGING_PARENT")" == "$WANT_UID 700" ]] \
    || refuse "$STAGING_PARENT is not owned by $WANT_OWNER_LABEL with mode 0700."
  if has_acl "$STAGING_PARENT"; then refuse "$STAGING_PARENT carries an ACL."; fi
  STAGE="$(/usr/bin/mktemp -d "$STAGING_PARENT/arm.XXXXXX")" || refuse "mktemp -d under $STAGING_PARENT failed."
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  /bin/chmod 0700 "$STAGE"
  /bin/mkdir "$STAGE/new"
  local SRC_GIT="$STAGE/src.git"

  # --- fetch main, fresh -------------------------------------------------------------
  if [[ "$MODE" == "publish" ]]; then
    get_token
  else
    say "(gh and the network skipped: --prefix test mode; fetching $SOURCE_URL)"
  fi
  say "fetching main from $SOURCE_URL into a fresh repository ..."
  fetch_main || refuse "fetching main from $SOURCE_URL failed: $(/usr/bin/head -n 3 "$STAGE/fetch.err" 2>/dev/null | /usr/bin/tr '\n' ' ')"

  local MAIN_SHA FULL_SHA
  MAIN_SHA="$(sgit --git-dir="$SRC_GIT" rev-parse --verify --quiet 'refs/heads/main^{commit}' 2>/dev/null)" \
    || refuse "main was not fetched from $SOURCE_URL."
  FULL_SHA="$(sgit --git-dir="$SRC_GIT" rev-parse --verify --quiet "$COMMIT^{commit}" 2>/dev/null)" \
    || refuse "commit '$COMMIT' is not an ancestor of main at $SOURCE_URL (main is $MAIN_SHA): it is not in main's fetched history. Only reviewed, merged main is published."
  [[ "$FULL_SHA" =~ ^[0-9a-f]{40}$ ]] || refuse "commit '$COMMIT' did not resolve to a full commit id."
  if ! sgit --git-dir="$SRC_GIT" merge-base --is-ancestor "$FULL_SHA" "$MAIN_SHA"; then
    refuse "commit $FULL_SHA is not an ancestor of main at $SOURCE_URL ($MAIN_SHA). Only reviewed, merged main is published."
  fi

  # --- extract, from the fresh repository only ---------------------------------------
  local name src mode entry
  while IFS='|' read -r name src mode; do
    entry="$(sgit --git-dir="$SRC_GIT" ls-tree "$FULL_SHA" -- "$src" 2>/dev/null)" || entry=""
    case "$entry" in
      "100644 blob "*|"100755 blob "*) ;;
      "") refuse "$src does not exist at $FULL_SHA." ;;
      *) refuse "$src at $FULL_SHA is not a regular file (tree entry: ${entry%%$'\t'*})." ;;
    esac
    sgit --git-dir="$SRC_GIT" cat-file blob "$FULL_SHA:$src" > "$STAGE/new/$name" 2>/dev/null || refuse "$src could not be read at $FULL_SHA."
  done <<< "$FILES"

  # Sanity of what is about to become root-owned: each script parses under
  # the interpreter its shebang names, and each settings file is a JSON object.
  local g base
  for g in "$STAGE"/new/guard-*.sh; do
    base="${g##*/}"
    [[ "$(/usr/bin/head -n 1 "$g")" == "#!/bin/sh" ]] || refuse "$base at $FULL_SHA does not start with #!/bin/sh."
    /bin/sh -n "$g" 2>/dev/null || refuse "$base at $FULL_SHA is not valid POSIX sh."
  done
  /bin/bash -n "$STAGE/new/senate-launch.sh" 2>/dev/null || refuse "senate-launch.sh at $FULL_SHA does not parse under /bin/bash."
  [[ "$(/usr/bin/head -n 1 "$STAGE/new/senate-arm.sh")" == "#!/bin/bash" ]] || refuse "senate-arm.sh at $FULL_SHA does not start with #!/bin/bash."
  /bin/bash -n "$STAGE/new/senate-arm.sh" 2>/dev/null || refuse "senate-arm.sh at $FULL_SHA does not parse under /bin/bash."
  for g in seat-settings.json open-seat-settings.json; do
    /usr/bin/jq -e 'type == "object"' "$STAGE/new/$g" >/dev/null 2>&1 \
      || refuse "$g at $FULL_SHA is not a JSON object /usr/bin/jq can parse."
  done

  {
    echo "# senate-arm MANIFEST v2 -- written by senate-arm.sh; do not edit."
    echo "commit $FULL_SHA"
    while IFS='|' read -r name src mode; do
      echo "sha256 $(sha256_of "$STAGE/new/$name") $name"
    done <<< "$FILES"
  } > "$STAGE/new/MANIFEST"

  # --- compare the INSTALLED state with the fetch ----------------------------------------
  local work=0 first=1 dir_why="" m_why=""
  if [[ -e "$DEST/MANIFEST" || -L "$DEST/MANIFEST" ]]; then first=0; fi
  if [[ -L "$DEST" ]]; then
    refuse "$DEST is a symbolic link."
  elif [[ -e "$DEST" ]]; then
    [[ -d "$DEST" ]] || refuse "$DEST exists and is not a directory."
    local du dm
    read -r du dm <<< "$(/usr/bin/stat -f '%u %Lp' "$DEST")"
    [[ "$dm" == 755 ]] || dir_why="$dir_why mode-$dm"
    [[ "$du" == "$WANT_UID" ]] || dir_why="$dir_why owner-$du"
    if has_acl "$DEST"; then dir_why="$dir_why acl"; fi
    dir_why="${dir_why# }"
  else
    dir_why="absent"
  fi
  [[ -z "$dir_why" ]] || work=1

  PAGE=0
  if [[ "$ASSUME_YES" -ne 1 && "$MODE" == "publish" && -t 1 ]] && { : < /dev/tty; } 2>/dev/null; then PAGE=1; fi

  echo "senate-arm.sh: publishing commit $FULL_SHA (main at $SOURCE_URL is $MAIN_SHA) into $DEST"
  [[ "$first" -eq 0 ]] || echo "  FIRST PUBLISH into $DEST: every file below is shown in full."
  [[ -z "$dir_why" || "$dir_why" == absent ]] || echo "  REPAIR:    $DEST itself ($dir_why)"
  while IFS='|' read -r name src mode; do
    if [[ ! -e "$DEST/$name" && ! -L "$DEST/$name" ]]; then
      work=1
      echo "  NEW:       $name ($src at $FULL_SHA, mode $mode) -- full content follows"
      show_content "$name" "$STAGE/new/$name"
      continue
    fi
    file_drift "$DEST/$name" "${mode#0}"
    if [[ "$DRIFT" == not-a-regular-file ]]; then
      work=1
      echo "  REPLACE:   $name (installed entry is not a regular file) -- full content follows"
      show_content "$name" "$STAGE/new/$name"
    elif ! /usr/bin/cmp -s "$DEST/$name" "$STAGE/new/$name"; then
      work=1
      echo "  CHANGED:   $name${DRIFT:+ (also: $DRIFT)}"
      /usr/bin/diff -u --label "installed/$name" --label "$FULL_SHA:$src" "$DEST/$name" "$STAGE/new/$name" || true
    elif [[ -n "$DRIFT" ]]; then
      work=1
      echo "  REPAIR:    $name (same bytes; $DRIFT)"
    else
      echo "  unchanged: $name"
    fi
  done <<< "$FILES"
  if [[ -e "$DEST/MANIFEST" || -L "$DEST/MANIFEST" ]]; then
    file_drift "$DEST/MANIFEST" 444
    m_why="$DRIFT"
    if [[ "$m_why" == not-a-regular-file ]] || ! /usr/bin/cmp -s "$DEST/MANIFEST" "$STAGE/new/MANIFEST"; then
      work=1
      echo "  MANIFEST:"
      if [[ "$m_why" == not-a-regular-file ]]; then
        /usr/bin/sed 's/^/    /' "$STAGE/new/MANIFEST"
      else
        /usr/bin/diff -u --label installed/MANIFEST --label new/MANIFEST "$DEST/MANIFEST" "$STAGE/new/MANIFEST" || true
      fi
    elif [[ -n "$m_why" ]]; then
      work=1
      echo "  REPAIR:    MANIFEST (same bytes; $m_why)"
    fi
  else
    work=1
    echo "  MANIFEST (new):"
    /usr/bin/sed 's/^/    /' "$STAGE/new/MANIFEST"
  fi
  if [[ "$work" -eq 0 ]]; then
    say "$DEST already holds exactly commit $FULL_SHA, intact (bytes, owner, mode, no ACL). Nothing to do."
    exit 0
  fi

  if [[ "$ASSUME_YES" -ne 1 ]]; then
    local tty_src="/dev/tty" answer=""
    [[ "$MODE" != "prefix" || "$TTY_SET" -eq 0 ]] || tty_src="$TTY_ARG"
    printf 'senate-arm.sh: replace the published core at %s with commit %s? Type yes to proceed: ' "$DEST" "$FULL_SHA" >&2
    { IFS= read -r answer < "$tty_src"; } 2>/dev/null || true
    [[ "$answer" == "yes" ]] || refuse "not confirmed (answer read from $tty_src was '${answer}'). Pass --yes for non-interactive use."
  fi

  # --- install ---------------------------------------------------------------------
  local OWNER_ARGS=()
  if [[ "$MODE" == "publish" ]]; then
    OWNER_ARGS=(-o root -g wheel)
  else
    say "(ownership steps skipped: --prefix test mode; files stay owned by $(/usr/bin/id -un))"
  fi
  # ${a[@]+...}: /bin/bash is 3.2, where set -u rejects "${a[@]}" of an
  # empty array.
  /usr/bin/install -d -m 0755 ${OWNER_ARGS[@]+"${OWNER_ARGS[@]}"} "$DEST"
  if [[ "$MODE" == "publish" ]]; then
    # Explicitly, in case install -d leaves an existing directory's owner or
    # mode alone.
    /usr/sbin/chown root:wheel "$DEST"
  fi
  /bin/chmod 0755 "$DEST"
  /bin/chmod -N "$DEST" 2>/dev/null || true
  while IFS='|' read -r name src mode; do
    /bin/rm -f -- "$DEST/.$name.incoming"
    /usr/bin/install -m "$mode" ${OWNER_ARGS[@]+"${OWNER_ARGS[@]}"} "$STAGE/new/$name" "$DEST/.$name.incoming" \
      || { say "PARTIAL: installing $name failed; re-run."; exit 1; }
    /bin/chmod -N "$DEST/.$name.incoming" 2>/dev/null || true
    /bin/mv -f "$DEST/.$name.incoming" "$DEST/$name" \
      || { say "PARTIAL: replacing $name failed; re-run."; exit 1; }
  done <<< "$FILES"
  # The manifest last: it describes a complete install or none.
  /bin/rm -f -- "$DEST/.MANIFEST.incoming"
  if ! /usr/bin/install -m 0444 ${OWNER_ARGS[@]+"${OWNER_ARGS[@]}"} "$STAGE/new/MANIFEST" "$DEST/.MANIFEST.incoming" \
    || ! /bin/chmod -N "$DEST/.MANIFEST.incoming" 2>/dev/null \
    || ! /bin/mv -f "$DEST/.MANIFEST.incoming" "$DEST/MANIFEST"; then
    say "PARTIAL: writing MANIFEST failed; re-run."
    exit 1
  fi

  # --- verify what is installed ----------------------------------------------------
  local bad=""
  while IFS='|' read -r name src mode; do
    file_drift "$DEST/$name" "${mode#0}"
    [[ -z "$DRIFT" ]] || bad="$bad $name($DRIFT)"
    /usr/bin/cmp -s "$DEST/$name" "$STAGE/new/$name" || bad="$bad $name(bytes)"
  done <<< "$FILES"
  file_drift "$DEST/MANIFEST" 444
  [[ -z "$DRIFT" ]] || bad="$bad MANIFEST($DRIFT)"
  /usr/bin/cmp -s "$DEST/MANIFEST" "$STAGE/new/MANIFEST" || bad="$bad MANIFEST(bytes)"
  if has_acl "$DEST"; then bad="$bad $DEST(acl)"; fi
  if [[ -n "$bad" ]]; then
    say "PARTIAL: after install, these do not verify:$bad. Investigate, then re-run."
    exit 1
  fi

  echo "senate-arm.sh: published commit $FULL_SHA into $DEST (verified: bytes, owner, mode, no ACL)."
  if [[ "$MODE" == "publish" ]]; then
    echo "Next: senate-doctor.sh (F5 should report the published MANIFEST equal to origin/main)."
    echo "Later publishes: sudo $PUBLISHED_DIR/senate-arm.sh --commit <sha>"
  fi
  exit 0
}

# One line, so bash has read and parsed all of it before main runs: in the
# bootstrap the script arrives on stdin, and main redirects stdin away.
# shellcheck disable=SC2317  # main always exits; the exit is a backstop
{ main "$@"; exit $?; }
