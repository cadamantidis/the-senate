#!/usr/bin/env bash
set -euo pipefail

# senate-doctor.sh -- the Senate freshness reporter (C18, TSD §4.11).
#
# Four bound-at-start properties (§2.22b), one instrument, over the LIVE
# guarded seats on this machine:
#
#   F1  charter freshness  -- the seat's process start time vs the mtime of
#                             the charter it names, resolved through the D6
#                             symlink. Stale when the charter is newer.
#   F2  permission posture -- whether the seat's argv carries an explicit
#                             --permission-mode, and what the machine default
#                             is AS READ FROM ~/.claude/settings.json.
#   F3  Orca version       -- `orca status --json` appVersion and the
#                             remote-update block, against TSD §3.1.
#   F4  settings.json      -- $HOME/.claude/settings.json's sha256 digest
#       baseline               against a baseline recorded EXPLICITLY, by a
#                             human, ahead of time, via --record-baseline. A
#                             write to that file can disable every hook on
#                             this machine at once; it is outside the git
#                             repo so version control does not see it, and
#                             it is not a charter so F1 does not stat it.
#                             F4 is the only thing that watches it -- see
#                             the F4 section below before touching any of
#                             this.
#   F5  guard in force     -- the published core under /usr/local/libexec/
#                             senate (D30, TSD 2.40.1 C18 F5): its MANIFEST,
#                             digests, owner and modes, against the blobs at
#                             this checkout's origin/main. See check_f5.
#                             And its charter half: each charter's three
#                             hook commands against C2''s fixed one-liner.
#                             See check_f5_charters.
#
# IT REPORTS. IT DOES NOT ENFORCE, BLOCK, FIX OR RESTART ANYTHING.
#
# CONTRACT (§4.11.3), all of it binding:
#   - READ-ONLY BY DEFAULT. The default (no-flag) invocation writes no file,
#     creates no temporary file, creates no Orca state, starts and stops
#     nothing. `orca status --json` is the only Orca call it makes and it is
#     read-only. The SOLE exception is `--record-baseline` (F4), an
#     explicit, separate, human-invoked action that writes only
#     $BASELINE_FILE -- never $SETTINGS_FILE, and never anything else under
#     $HOME/.claude. See the F4 section below.
#   - Exit 0 when every check is clean; exit 1 when any staleness is found.
#     EXIT 1 BLOCKS NOTHING -- it is a signal to a human, and that is
#     deliberate: this is §7.1's reporter-before-enforcer position applied to
#     ourselves. Exit 2 is reserved for "the instrument could not measure",
#     which is neither clean nor stale (see the ps note below).
#   - NEVER A HOOK, never on a hook path, and no exit code of it is ever read
#     by the guard. K8's fail-open lives in hooks; C18 stays out of that
#     family by construction.
#   - DELIBERATELY NOT a `senate-launch.sh` subcommand. A subcommand would
#     widen the launcher's argv surface, which is the exact hazard §2.22a
#     describes. The launcher is inside the security boundary; this is not.
#   - RUN BY THE HUMAN, never by a guarded seat, and it must NOT be
#     allow-listed. Two reasons, the second load-bearing: the guard denies
#     `ps`, so a guarded seat cannot witness its own argv (§5.4) and cannot
#     run this at all; and an instrument that reports on the boundary must
#     not live inside it -- a reporter a seat could invoke is one a
#     compromised seat could invoke, and its output is a map of which seats
#     are unguarded.
#
# WHY THE PROCESS TABLE AND NOT THE STATE FILE (§4.11.1).
# ~/.local/state/senate/terminals holds only LAUNCHER-started terminals. Under
# D20 the seats that matter most are precisely the ones the launcher did not
# start -- an Orca-launched seat is in scope and is invisible to that file. So
# enumeration is from `ps`, which is route-independent and also the most
# fragile input here.
#
# `ps` FAILS IN THE DANGEROUS DIRECTION, WHICH DICTATES THE DESIGN (§4.11.4).
# A ps format or locale change would make every seat look fresh, silently --
# the one failure mode that is indistinguishable from a clean machine. Three
# countermeasures, in order of importance:
#   1. A CANARY runs before any seat is examined: the ps -> start-time
#      pipeline is exercised against this script's OWN pid, whose elapsed
#      time is known to be small. If that does not parse, or is implausible,
#      this exits 2 without reporting on any seat. An unmeasurable machine is
#      never reported as a clean one.
#   2. LC_ALL=C is forced on every `ps` and `date` call, so neither side of a
#      time comparison can shift under the caller's locale.
#   3. Start time is derived from `etime` (an all-numeric [[DD-]HH:]MM:SS
#      elapsed span) rather than from `lstart` (which carries locale-dependent
#      month and weekday names on both the ps and the `date -j -f` side).
#      `etimes`, the single-integer form, DOES NOT EXIST in macOS ps --
#      verified 2026-09-03: "ps: etimes: keyword not found". Every etime is
#      parsed by an anchored pattern and an unparseable one is exit 2, never
#      "fresh".
#      Cost of etime: one-second resolution and one sampling of `date +%s`,
#      so a derived start time carries about +/-1s of error. It only matters
#      when a charter's mtime is within a second of a seat's start, and F1
#      already over-reports by design, so the error direction is harmless.
#
# F1 OVER-REPORTS AND THAT IS THE CORRECT TRADE (§4.11.2). Only a change to a
# charter's `hooks:` block requires a restart, but mtime cannot tell a matcher
# edit from a typo fix in the prose. The alternative -- hashing the hooks block
# at launch -- requires the launcher, and therefore cannot see non-launcher
# seats, which is the whole point. A reporter that says "stale" too often is
# an annoyance; one that says "fresh" wrongly is the thing we already have.
#
# F1 PRINTS THE PATH IT COMPARED, not merely a verdict. ~/.claude/agents/*.md
# are symlinks into a worktree today (D6) and will not be after the backup is
# restored, so a verdict without a path is unauditable. Note the trap this
# walks into and out of: BSD `stat` defaults to LSTAT, so `stat -f %m` on
# ~/.claude/agents/architect.md returns the mtime of the SYMLINK, not of the
# charter (probed 2026-09-03: 1780286400 vs 1767243600 on a constructed
# pair). Every mtime here is read with `stat -L`, and the resolved target is
# printed alongside the installed path so the two can be told apart by eye.
#
# WHAT IT DOES NOT DO (§4.11.5): it does not restart seats, does not edit
# charters, does not apply Orca updates, and does not make D21's restart
# discipline automatic. It makes that discipline VISIBLE; it does not make it
# false.
#
# F4 compares the current settings digest with a human-recorded baseline.
# Missing baseline or unavailable settings are reported separately from a match.
# Baselines are recorded explicitly and kept outside the settings directory.

# ---------------------------------------------------------------------------
# Recorded provenance. These are the values C18 measures against.
# ---------------------------------------------------------------------------

# TSD §3.1: re-probed on app 1.4.216, build SHA 84daac2d, on 2026-09-29
# (evidence/f3-reprobe/; first probed on 1.4.195 / f4cd65d7). Provenance, not a
# contract -- Orca publishes no version policy and its patch position moves
# roughly daily (D22), which is why a difference here is REPORTED rather than
# treated as an error. Re-baseline this ONLY after re-probing §3.1's rows on
# the new build -- never just to silence a STALE.
RECORDED_APP_VERSION="1.4.216"

# F3 AND THE "PENDING UPDATE" CONDITION -- READ BEFORE TRUSTING IT.
# §4.11.2 asks F3 to report a version difference OR a pending update, and IPD
# 1f exit criterion 4 asks for both. The scalar paths `orca status --json`
# actually carries were ENUMERATED, not sampled, on app 1.4.195 (2026-09-03),
# and re-enumerated on 1.4.216 (2026-09-29) with the same update-related set
# and values. Every update-related one, as of 1.4.216:
#   result.runtime.appVersion                      = "1.4.216"
#   result.runtime.remoteUpdateSupport.installMode = "interactive"
#   result.runtime.remoteUpdateSupport.automatic   = true
#   result.runtime.remoteUpdateSupport.reason      = "available"
# NONE OF THESE SAYS AN UPDATE IS PENDING. `remoteUpdateSupport` describes
# this machine's update CAPABILITY -- how a remote update would be installed,
# whether it is automatic, and why it is or is not offered. And TSD §3.1
# records that an update to 1.4.196 was already pending on this machine on
# 2026-09-03, while this same call answered appVersion 1.4.195 with reason
# "available" -- so the pending update was NOT observable through this call,
# which is the only Orca call C18 is permitted to make.
# F3 therefore reports what it can actually see: version drift, and any CHANGE
# in the update-support block from the values recorded below -- the closest
# proxy this call offers for "the O-series is about to become historical". Its
# output says so, rather than implying a pending-update check happened.
RECORDED_UPDATE_INSTALL_MODE="interactive"
RECORDED_UPDATE_AUTOMATIC="true"
RECORDED_UPDATE_REASON="available"

# The two guarded personas (D20). A seat is any process whose argv names one
# of these with --agent.
GUARDED_PERSONAS="architect foreman"

# §4.1.6 / V7: `auto` is the one mode this design forbids for a worker, and
# §2.21a measured it to be this machine's default. A seat whose EFFECTIVE mode
# (explicit flag if present, machine default otherwise) is in this list is
# reported stale.
FORBIDDEN_MODES="auto"

AGENTS_DIR="$HOME/.claude/agents"
SETTINGS_FILE="$HOME/.claude/settings.json"

# F4's recorded baseline. See the F4 comment block above for why this is
# neither under $HOME/.claude nor automatically written. The env override
# exists so the test battery can point this at a throwaway fixture path and
# never create, read, or touch the real one.
BASELINE_FILE="${SENATE_DOCTOR_BASELINE_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/senate/settings-baseline.sha256}"

# F5's inputs (D30, TSD 2.40.1 C18 F5). The published core, as senate-arm.sh
# installs it, and the checkout whose origin/main it is compared against.
#
# THE TEST SEAM, SENATE_DOCTOR_LIBEXEC_DIR, in the same style as
# SENATE_DOCTOR_BASELINE_FILE: when set, F5 reads the published core from that
# directory instead, so test-doctor.sh can build every state in a throwaway
# tree. Because a test tree cannot be root-owned without root, the seam ALSO
# moves the expected owner from root:wheel (uid 0, gid 0) to the caller's own
# uid and gid. Both facts are printed on the PROVENANCE line of every run, so
# a report produced under the seam can never be mistaken for one about the
# real /usr/local/libexec/senate.
PUBLISHED_LIBEXEC_DIR="/usr/local/libexec/senate"
LIBEXEC_DIR="${SENATE_DOCTOR_LIBEXEC_DIR:-$PUBLISHED_LIBEXEC_DIR}"
if [[ -n "${SENATE_DOCTOR_LIBEXEC_DIR:-}" ]]; then
  F5_EXPECT_UID="$(/usr/bin/id -u)"
  F5_EXPECT_GID="$(/usr/bin/id -g)"
  F5_OWNER_SOURCE="test-seam SENATE_DOCTOR_LIBEXEC_DIR (owner expected = the caller)"
else
  F5_EXPECT_UID=0
  F5_EXPECT_GID=0
  F5_OWNER_SOURCE="production (owner expected = root:wheel)"
fi

# The files senate-arm.sh publishes: installed-name|source-path|mode, in
# MANIFEST order. MUST equal senate-arm.sh's FILES list; test-doctor.sh
# asserts that structurally, so the two cannot drift apart silently.
F5_FILES="guard-architect-agent.sh|deploy/claude/guards/guard-architect-agent.sh|0555
guard-architect-bash.sh|deploy/claude/guards/guard-architect-bash.sh|0555
guard-architect-write.sh|deploy/claude/guards/guard-architect-write.sh|0555
guard-foreman-agent.sh|deploy/claude/guards/guard-foreman-agent.sh|0555
guard-foreman-bash.sh|deploy/claude/guards/guard-foreman-bash.sh|0555
guard-foreman-write.sh|deploy/claude/guards/guard-foreman-write.sh|0555
senate-launch.sh|deploy/claude/senate-launch.sh|0555
seat-settings.json|deploy/claude/seat-settings.json|0444
open-seat-settings.json|deploy/claude/open-seat-settings.json|0444
senate-arm.sh|deploy/claude/senate-arm.sh|0555"

# C2', the charter pointer (TSD 2.40.1): the ONE command each of a charter's
# three PreToolUse hooks may carry, S being
# $PUBLISHED_LIBEXEC_DIR/guard-<seat>-<matcher>.sh. Always the production
# path, never the test seam's: it is the text the charter must hold, and the
# charter names production. test-hooks.sh case 240 pins the same line.
F5_C2P_TEMPLATE="[ -s S ] && [ -x S ] || { echo 'Senate guard: not published; run sudo senate-arm.sh' >&2; exit 2; }; S || exit 2"

STALE_FOUND=0

usage() {
  cat <<EOF
Usage: senate-doctor.sh [-h|--help]
       senate-doctor.sh --record-baseline

Reports the freshness of every LIVE guarded Senate seat (a process whose argv
carries --agent architect or --agent foreman), enumerated from the process
table -- not from ~/.local/state/senate/terminals, which holds only
launcher-started terminals and is therefore blind to exactly the seats D20
cares about.

  F1  charter freshness  (process start time vs charter mtime, path printed)
  F2  permission posture (explicit --permission-mode vs the machine default
                          read from $SETTINGS_FILE)
  F3  Orca version       (orca status --json vs TSD §3.1's recorded values)
  F4  settings.json      ($SETTINGS_FILE's sha256 digest vs a baseline
      baseline            recorded explicitly, ahead of time, at
                          $BASELINE_FILE)
  F5  guard in force     (the published core under $LIBEXEC_DIR -- MANIFEST,
                          digests, owner, mode -- vs this checkout's local
                          origin/main: OK, UNPUBLISHED, BEHIND, DRIFTED or
                          UNKNOWN; and, as F5-CHARTER rows, each of this
                          checkout's agents/{architect,foreman}.md hook
                          commands vs C2''s fixed text: OK, DRIFTED or
                          UNKNOWN)

Read-only by default: the default invocation writes no file, creates no Orca
state, starts and stops nothing. --record-baseline is the sole, deliberate
exception (see below).

  --record-baseline   Record F4's baseline: sha256($SETTINGS_FILE) is written
                       to $BASELINE_FILE, replacing whatever was there. This
                       is the ONLY way that file is ever written -- never as
                       a side effect of a plain run, however different the
                       live settings.json now reads. Run this by hand, only
                       right after you have confirmed settings.json is what
                       it should be.

Exit 0  every check clean
Exit 1  staleness found -- a signal to a human; it blocks nothing
Exit 2  the instrument could not measure (broken ps/jq/orca), or
        --record-baseline could not record (e.g. settings.json absent). NOT
        a clean machine, and never reported as one.

Never run this as a hook, never allow-list it, and never invoke it from a
guarded seat (TSD §4.11).
EOF
}

instrument_fail() {
  echo "senate-doctor.sh: INSTRUMENT FAILURE: $*" >&2
  echo "senate-doctor.sh: exiting 2. An unmeasurable machine is not a clean one." >&2
  exit 2
}

# --- time and path primitives ---------------------------------------------

etime_to_seconds() {
  # macOS ps `etime`: [[DD-]HH:]MM:SS, all numeric, locale-independent.
  # Anchored alternatives only -- anything else returns non-zero and the
  # caller turns that into exit 2 rather than into a verdict.
  local e="$1" days=0 hours=0 mins=0 secs=0
  if [[ "$e" =~ ^([0-9]+)-([0-9]+):([0-9][0-9]):([0-9][0-9])$ ]]; then
    days="${BASH_REMATCH[1]}"; hours="${BASH_REMATCH[2]}"
    mins="${BASH_REMATCH[3]}"; secs="${BASH_REMATCH[4]}"
  elif [[ "$e" =~ ^([0-9]+):([0-9][0-9]):([0-9][0-9])$ ]]; then
    hours="${BASH_REMATCH[1]}"; mins="${BASH_REMATCH[2]}"; secs="${BASH_REMATCH[3]}"
  elif [[ "$e" =~ ^([0-9]+):([0-9][0-9])$ ]]; then
    mins="${BASH_REMATCH[1]}"; secs="${BASH_REMATCH[2]}"
  else
    return 1
  fi
  # 10# on every field: ps zero-pads, and 08 would otherwise be read as octal.
  printf '%s\n' "$(( 10#$days * 86400 + 10#$hours * 3600 + 10#$mins * 60 + 10#$secs ))"
}

iso_utc() {
  # $1 = epoch seconds. LC_ALL=C so the format cannot shift under a locale.
  LC_ALL=C date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ
}

resolve_symlink_chain() {
  # Hand-walked rather than `readlink -f`: BSD readlink on macOS has no -f in
  # every version this must run on, and a hop ceiling makes a symlink loop a
  # loud failure instead of a hang. Same helper shape as senate-launch.sh.
  local p="$1" hops=0 target dir
  while [[ -L "$p" ]]; do
    hops=$(( hops + 1 ))
    if [[ "$hops" -gt 32 ]]; then
      return 1
    fi
    target="$(readlink "$p")"
    case "$target" in
      /*) p="$target" ;;
      *)  dir="$(dirname "$p")"; p="$dir/$target" ;;
    esac
  done
  printf '%s\n' "$p"
}

mtime_of() {
  # `stat -L` = follow the symlink. BSD stat defaults to lstat, which on a D6
  # install returns the mtime of the symlink rather than of the charter -- the
  # exact way F1 could report every seat fresh forever.
  local path="$1" m
  m="$(LC_ALL=C stat -L -f %m "$path" 2>/dev/null || true)"
  if [[ ! "$m" =~ ^[0-9]+$ ]]; then
    return 1
  fi
  printf '%s\n' "$m"
}

# --- the ps canary (countermeasure 1) --------------------------------------

ps_canary() {
  local raw secs
  raw="$(LC_ALL=C ps -p $$ -o etime= 2>/dev/null | tr -d ' [:space:]' || true)"
  if [[ -z "$raw" ]]; then
    instrument_fail "\`ps -p $$ -o etime=\` produced nothing. The process-table format this depends on has moved (TSD §4.11.4, the row that fails in the dangerous direction)."
  fi
  if ! secs="$(etime_to_seconds "$raw")"; then
    instrument_fail "cannot parse this machine's ps etime format. Raw value for our own pid $$ was [$raw]; expected [[DD-]HH:]MM:SS. Refusing to report any seat, because the failure mode of a misparsed etime is 'every seat looks fresh' (TSD §4.11.4)."
  fi
  if [[ "$secs" -lt 0 || "$secs" -gt 86400 ]]; then
    instrument_fail "ps says this script has been running ${secs}s, which is not credible. The etime field is not what this expects."
  fi
  printf '%s\n' "$secs"
}

# --- F2's input: the machine default, read from disk -----------------------

read_machine_default_mode() {
  # Prints "<mode>\t<source>". §2.21a measured the mechanism on a pty: a
  # POPULATED `autoMode` block in ~/.claude/settings.json is what makes this
  # machine's default `auto` (no flag -> "auto mode on"). That is the rule
  # applied here, read from disk at run time -- IPD 1f criterion 3 is
  # explicit that the default must be read rather than assumed.
  #
  # `.permissions.defaultMode` is checked first and reported verbatim if
  # present. It is absent on this machine (`.permissions` is null, read
  # 2026-09-03), so the branch is untested against a real Claude Code
  # installation that sets it -- said plainly rather than implied.
  #
  # Neither key present is reported as `unconfigured`, NOT as auto: the
  # measured claim in §2.21a is "populated autoMode => auto", and inventing
  # its converse would be exactly the kind of prose-derived-from-memory this
  # feature keeps being bitten by. `unconfigured` means Claude Code's own
  # built-in default applies, which §2.21a did not measure.
  local mode source
  if [[ ! -f "$SETTINGS_FILE" ]]; then
    printf 'unknown\t%s (absent)\n' "$SETTINGS_FILE"
    return 0
  fi
  mode="$(jq -r 'if (.permissions.defaultMode? // empty) | type == "string" then .permissions.defaultMode else empty end' "$SETTINGS_FILE" 2>/dev/null || true)"
  if [[ -n "$mode" ]]; then
    printf '%s\t%s#.permissions.defaultMode\n' "$mode" "$SETTINGS_FILE"
    return 0
  fi
  if [[ "$(jq -r 'if (.autoMode? | type) == "object" and ((.autoMode | keys | length) > 0) then "yes" else "no" end' "$SETTINGS_FILE" 2>/dev/null || echo no)" == "yes" ]]; then
    printf 'auto\t%s#.autoMode (populated block; TSD §2.21a measured this to mean the default is auto)\n' "$SETTINGS_FILE"
    return 0
  fi
  printf 'unconfigured\t%s (no .permissions.defaultMode, no populated .autoMode)\n' "$SETTINGS_FILE"
}

mode_is_forbidden() {
  local mode="$1" f
  for f in $FORBIDDEN_MODES; do
    if [[ "$mode" == "$f" ]]; then
      return 0
    fi
  done
  return 1
}

# --- F4's inputs: a sha256 digest, and the recorded baseline on disk -------

sha256_of() {
  # Cryptographic digest only -- F4 must never print settings.json's content.
  # `shasum -a 256` first (macOS ships it by default); `sha256sum` as the
  # fallback (Linux / Homebrew coreutils). Same fallback shape as the md5
  # helper in test-doctor.sh.
  local path="$1" out
  if command -v shasum >/dev/null 2>&1; then
    out="$(LC_ALL=C shasum -a 256 "$path" 2>/dev/null | awk '{print $1}')"
  elif command -v sha256sum >/dev/null 2>&1; then
    out="$(LC_ALL=C sha256sum "$path" 2>/dev/null | awk '{print $1}')"
  else
    return 1
  fi
  if [[ ! "$out" =~ ^[0-9a-f]{64}$ ]]; then
    return 1
  fi
  printf '%s\n' "$out"
}

read_baseline_digest() {
  # Prints the recorded sha256 from $1, or returns 1 if the file is absent
  # or does not contain a line this can parse. Anchored pattern only, same
  # discipline as etime_to_seconds: an unparseable baseline is never treated
  # as a matching one.
  local path="$1" line
  [[ -f "$path" ]] || return 1
  line="$(grep -E '^sha256=[0-9a-f]{64}([[:space:]]|$)' "$path" 2>/dev/null | tail -n 1 || true)"
  [[ -n "$line" ]] || return 1
  if [[ "$line" =~ ^sha256=([0-9a-f]{64}) ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
    return 0
  fi
  return 1
}

write_baseline_digest() {
  # $1 = digest, $2 = destination path. The ONLY function in this script that
  # writes $BASELINE_FILE's content; called from exactly one place,
  # record_baseline, which is reached only by the explicit --record-baseline
  # action. mkdir -p targets $BASELINE_FILE's own directory, which by default
  # is under ${XDG_STATE_HOME:-$HOME/.local/state} -- never $HOME/.claude.
  local digest="$1" dest="$2" dir
  dir="$(dirname "$dest")"
  mkdir -p "$dir"
  {
    printf '# senate-doctor.sh F4 baseline for %s.\n' "$SETTINGS_FILE"
    printf '# Recorded explicitly by --record-baseline. Never written by a plain run.\n'
    printf '# See the F4 comment block near the top of senate-doctor.sh.\n'
    printf 'sha256=%s recorded_at=%s source=%s\n' "$digest" "$(iso_utc "$(LC_ALL=C date +%s)")" "$SETTINGS_FILE"
  } > "$dest"
}

record_baseline() {
  # The ONLY code path that writes $BASELINE_FILE, and it exists to make
  # re-baselining a separate, explicit, human-invoked act (§ the F4 comment
  # block's most important property). Never called from the default report.
  if [[ ! -f "$SETTINGS_FILE" ]]; then
    echo "senate-doctor.sh --record-baseline: $SETTINGS_FILE does not exist. Refusing to record a baseline of a file that is not there, and refusing to create it -- that file is live installed state this script does not own. Populate it first if that is what you intend, then re-run." >&2
    exit 2
  fi
  local digest old_digest old_display
  if ! digest="$(sha256_of "$SETTINGS_FILE")"; then
    instrument_fail "could not compute a sha256 digest of $SETTINGS_FILE (no shasum/sha256sum on PATH, or the file could not be read)."
  fi
  old_display="(none recorded yet)"
  if old_digest="$(read_baseline_digest "$BASELINE_FILE" 2>/dev/null)"; then
    old_display="sha256=$old_digest"
  elif [[ -f "$BASELINE_FILE" ]]; then
    old_display="(existing file at $BASELINE_FILE was unparseable)"
  fi
  write_baseline_digest "$digest" "$BASELINE_FILE"
  echo "senate-doctor.sh --record-baseline: REPLACING the F4 baseline at $BASELINE_FILE"
  echo "  old: $old_display"
  echo "  new: sha256=$digest (source=$SETTINGS_FILE)"
  echo "This was a deliberate, explicit act. A plain 'senate-doctor.sh' run never writes this file."
  exit 0
}

# --- enumeration -----------------------------------------------------------

enumerate_seats() {
  # One tab-separated record per live guarded seat: pid, etime, agent,
  # explicit permission mode (or "-"), argv.
  #
  # Matching is on exact argv ELEMENTS -- $i == "--agent" and the element
  # after it -- not on a substring of a joined command string. The same
  # reasoning as the launcher's bind assertion: a substring match on a
  # command string cannot tell an argv element from free text inside one, and
  # a --display-name or --comment carrying "--agent architect" would otherwise
  # be enumerated as a seat. The `--flag=value` spelling is handled
  # explicitly, because the CLI accepts it and a check that did not would
  # under-report.
  #
  # This script's own pid, its parent, and anything whose argv names this
  # script are excluded, so the reporter never reports on itself.
  LC_ALL=C ps -Ao pid=,etime=,args= 2>/dev/null | awk \
      -v mypid="$$" -v myppid="$PPID" -v personas="$GUARDED_PERSONAS" '
    BEGIN { n = split(personas, plist, " ") }
    function flagvalue(name,    i, eqpfx, v) {
      eqpfx = name "="
      for (i = 3; i <= NF; i++) {
        if ($i == name && i < NF) { return $(i + 1) }
        if (substr($i, 1, length(eqpfx)) == eqpfx) { return substr($i, length(eqpfx) + 1) }
      }
      return ""
    }
    {
      pid = $1
      etime = $2
      if (pid == mypid || pid == myppid) { next }
      args = ""
      for (i = 3; i <= NF; i++) { args = args (i > 3 ? " " : "") $i }
      if (index(args, "senate-doctor") > 0) { next }
      agent = flagvalue("--agent")
      if (agent == "") { next }
      guarded = 0
      for (k = 1; k <= n; k++) { if (agent == plist[k]) { guarded = 1 } }
      if (guarded == 0) { next }
      mode = flagvalue("--permission-mode")
      printf "%s\t%s\t%s\t%s\t%s\n", pid, etime, agent, (mode == "" ? "-" : mode), args
    }
  '
}

# --- the checks ------------------------------------------------------------

check_f1() {
  # $1 = pid, $2 = agent, $3 = seat start epoch
  local pid="$1" agent="$2" start_epoch="$3"
  local installed resolved mtime verdict delta
  installed="$AGENTS_DIR/$agent.md"

  if [[ ! -e "$installed" ]]; then
    STALE_FOUND=1
    printf 'F1 UNKNOWN pid=%s agent=%s start=%s charter=%s resolved=- mtime=- note=charter-not-installed\n' \
      "$pid" "$agent" "$(iso_utc "$start_epoch")" "$installed"
    return 0
  fi
  if ! resolved="$(resolve_symlink_chain "$installed")"; then
    STALE_FOUND=1
    printf 'F1 UNKNOWN pid=%s agent=%s start=%s charter=%s resolved=- mtime=- note=symlink-loop-or-too-deep\n' \
      "$pid" "$agent" "$(iso_utc "$start_epoch")" "$installed"
    return 0
  fi
  if ! mtime="$(mtime_of "$installed")"; then
    STALE_FOUND=1
    printf 'F1 UNKNOWN pid=%s agent=%s start=%s charter=%s resolved=%s mtime=- note=stat-L-unreadable\n' \
      "$pid" "$agent" "$(iso_utc "$start_epoch")" "$installed" "$resolved"
    return 0
  fi

  delta=$(( mtime - start_epoch ))
  if [[ "$mtime" -gt "$start_epoch" ]]; then
    verdict="STALE"
    STALE_FOUND=1
  else
    verdict="OK"
  fi
  printf 'F1 %s pid=%s agent=%s start=%s charter=%s resolved=%s mtime=%s charter_newer_by=%ss\n' \
    "$verdict" "$pid" "$agent" "$(iso_utc "$start_epoch")" "$installed" "$resolved" \
    "$(iso_utc "$mtime")" "$delta"
}

check_f2() {
  # $1 = pid, $2 = agent, $3 = explicit mode or "-", $4 = default, $5 = source
  local pid="$1" agent="$2" explicit="$3" default_mode="$4" source="$5"
  local flag effective verdict
  if [[ "$explicit" == "-" ]]; then
    flag="absent"
    effective="$default_mode"
  else
    flag="explicit"
    effective="$explicit"
  fi
  if [[ "$effective" == "unknown" ]] || mode_is_forbidden "$effective"; then
    verdict="STALE"
    STALE_FOUND=1
  else
    verdict="OK"
  fi
  printf 'F2 %s pid=%s agent=%s flag=%s mode=%s default=%s effective=%s forbidden=%s source=%s\n' \
    "$verdict" "$pid" "$agent" "$flag" "$explicit" "$default_mode" "$effective" \
    "$FORBIDDEN_MODES" "$source"
}

check_f3() {
  local status_json version reason install_mode automatic verdict notes
  if ! status_json="$(orca status --json 2>&1)"; then
    instrument_fail "'orca status --json' failed, so F3 cannot be evaluated. Is Orca running? Try 'orca open'. Output was: $(printf '%s' "$status_json" | head -c 300)"
  fi
  version="$(printf '%s' "$status_json" | jq -r '.result.runtime.appVersion // empty' 2>/dev/null || true)"
  if [[ -z "$version" ]]; then
    # §4.11.4: "F3 dies loudly if the path is absent, which is the acceptable
    # direction." result.runtime.appVersion is O5's documented path and the
    # one F3 is built on, so its absence is an instrument failure, not a
    # verdict.
    instrument_fail "result.runtime.appVersion is absent from 'orca status --json'. That JSON path (O5) has moved -- Orca offers no shape contract (D22) -- so F3 cannot report anything and will not guess."
  fi
  # The update block is treated less harshly than appVersion on purpose: it is
  # an additive, undocumented sub-object, so its disappearance is reported as
  # a condition rather than killing the run.
  install_mode="$(printf '%s' "$status_json" | jq -r '.result.runtime.remoteUpdateSupport.installMode // "-"' 2>/dev/null || echo -)"
  automatic="$(printf '%s' "$status_json" | jq -r '(.result.runtime.remoteUpdateSupport.automatic // "-") | tostring' 2>/dev/null || echo -)"
  reason="$(printf '%s' "$status_json" | jq -r '.result.runtime.remoteUpdateSupport.reason // "-"' 2>/dev/null || echo -)"

  verdict="OK"
  notes=""
  if [[ "$version" != "$RECORDED_APP_VERSION" ]]; then
    verdict="STALE"
    STALE_FOUND=1
    notes="${notes}version-drift;"
  fi
  if [[ "$reason" != "$RECORDED_UPDATE_REASON" \
     || "$install_mode" != "$RECORDED_UPDATE_INSTALL_MODE" \
     || "$automatic" != "$RECORDED_UPDATE_AUTOMATIC" ]]; then
    verdict="STALE"
    STALE_FOUND=1
    notes="${notes}update-support-block-changed;"
  fi
  [[ -n "$notes" ]] || notes="-"
  printf 'F3 %s version=%s recorded=%s update_install_mode=%s update_automatic=%s update_reason=%s recorded_update=%s/%s/%s notes=%s\n' \
    "$verdict" "$version" "$RECORDED_APP_VERSION" "$install_mode" "$automatic" "$reason" \
    "$RECORDED_UPDATE_INSTALL_MODE" "$RECORDED_UPDATE_AUTOMATIC" "$RECORDED_UPDATE_REASON" "$notes"
  echo "F3 note: 'orca status --json' exposes no pending-update field on app $RECORDED_APP_VERSION -- remoteUpdateSupport describes update CAPABILITY, not a queued update (see the F3 comment block in this script). A pending update is therefore inferred only from a CHANGE in these values, never observed directly."
}

check_f4() {
  # F4: $SETTINGS_FILE's sha256 digest against $BASELINE_FILE, recorded only
  # by --record-baseline. See the F4 comment block near the top of this file
  # for why: digest-only (never a content diff), why re-baselining is never
  # automatic, and why $BASELINE_FILE is not under $HOME/.claude.
  local settings_exists=0 baseline_digest cur_digest
  [[ -f "$SETTINGS_FILE" ]] && settings_exists=1

  if ! baseline_digest="$(read_baseline_digest "$BASELINE_FILE")"; then
    # No baseline (absent, or present but unparseable) means the question
    # "has this changed?" cannot be answered -- never reported as clean.
    if [[ -f "$BASELINE_FILE" ]]; then
      STALE_FOUND=1 # F4-NOBASELINE
      printf 'F4 UNKNOWN settings=%s baseline=%s note=baseline-file-present-but-unparseable-run---record-baseline-to-replace-it\n' \
        "$SETTINGS_FILE" "$BASELINE_FILE"
      return 0
    fi
    STALE_FOUND=1 # F4-NOBASELINE
    if [[ "$settings_exists" -eq 1 ]]; then
      printf 'F4 NOBASELINE settings=%s baseline=%s note=no-baseline-recorded-yet-run-senate-doctor.sh---record-baseline-once-by-hand\n' \
        "$SETTINGS_FILE" "$BASELINE_FILE"
    else
      printf 'F4 NOBASELINE settings=%s(absent) baseline=%s note=neither-the-settings-file-nor-a-baseline-exist\n' \
        "$SETTINGS_FILE" "$BASELINE_FILE"
    fi
    return 0
  fi

  if [[ "$settings_exists" -eq 0 ]]; then
    # A baseline exists but the watched file is now gone -- that is itself a
    # divergence from the recorded state, not silence.
    STALE_FOUND=1 # F4-ALTERED
    printf 'F4 ALTERED settings=%s(absent) baseline=%s baseline_sha256=%s note=settings.json-removed-since-baseline-was-recorded\n' \
      "$SETTINGS_FILE" "$BASELINE_FILE" "$baseline_digest"
    return 0
  fi

  if ! cur_digest="$(sha256_of "$SETTINGS_FILE")"; then
    instrument_fail "could not compute a sha256 digest of $SETTINGS_FILE to evaluate F4."
  fi

  if [[ "$cur_digest" == "$baseline_digest" ]]; then
    printf 'F4 OK settings=%s baseline=%s sha256=%s\n' \
      "$SETTINGS_FILE" "$BASELINE_FILE" "$cur_digest"
  else
    STALE_FOUND=1 # F4-ALTERED
    printf 'F4 ALTERED settings=%s baseline=%s baseline_sha256=%s current_sha256=%s note=settings.json-diverged-from-recorded-baseline\n' \
      "$SETTINGS_FILE" "$BASELINE_FILE" "$baseline_digest" "$cur_digest"
  fi
  return 0
}

# --- F5: the guard in force (D30, TSD 2.40.1 C18 F5) -----------------------
#
# The published core under $LIBEXEC_DIR -- the six guards, the launcher,
# seat-settings.json, open-seat-settings.json and senate-arm.sh itself,
# written root-owned by
# `sudo senate-arm.sh` with a
# MANIFEST of the commit and a sha256 per file -- against the blobs at this
# checkout's origin/main. One verdict, in this order, first match wins:
#
#   UNPUBLISHED  nothing is installed: no MANIFEST and none of the files.
#   DRIFTED      the install does not match its own MANIFEST, or is not
#                what senate-arm.sh writes: a file missing, a symlink or a
#                non-regular file, a sha256 that differs from the MANIFEST, a
#                wrong owner or mode (directory 0755; scripts 0555; settings
#                and MANIFEST 0444; all root:wheel), an ACL on the directory,
#                the MANIFEST or any file (D30 review B F8: `stat %Lp` cannot
#                see one, so `/bin/ls -lde` is asked), a parent or
#                grandparent of the directory (/usr/local/libexec,
#                /usr/local) that is a symlink, not owned by root, g/o
#                writable or ACL'd -- checked EVEN WHEN NOTHING IS PUBLISHED,
#                since C2''s fail-closed "not published" rests on nobody
#                but root being able to create the directory -- a MANIFEST that does not
#                parse or does not list exactly the published names, files
#                without a MANIFEST, or a MANIFEST commit that is NOT an
#                ancestor of origin/main (senate-arm.sh refuses to publish
#                one; if origin/main is merely stale locally, fetch and
#                re-run).
#   BEHIND       intact, and published from an ancestor of origin/main,
#                but at least one file differs from origin/main's blob. Ask
#                the human to run senate-arm.sh; nothing auto-updates.
#   OK           intact, and every file equals origin/main's blob.
#   UNKNOWN      origin/main (or the MANIFEST commit) cannot be read in this
#                checkout, so the question cannot be answered. Never clean.
#
# READ-ONLY like every other check. origin/main is the LOCAL ref: this never
# fetches (a fetch writes refs), and the row prints the sha it compared
# against so a stale local ref is visible. Every git call is read-only
# plumbing with replace objects and fsmonitor off.
#
# C18's other half, each charter hook's command against C2''s fixed text, is
# check_f5_charters below: one F5-CHARTER row per guarded persona.

f5_git() {
  GIT_NO_REPLACE_OBJECTS=1 git -C "$F5_REPO_DIR" -c core.fsmonitor=false "$@"
}

f5_repo_dir() {
  # The checkout this script lives in, resolved through any symlink to it.
  local self
  self="$(resolve_symlink_chain "${BASH_SOURCE[0]}")" || return 1
  (cd -P -- "$(dirname -- "$self")/../.." 2>/dev/null && pwd -P)
}

f5_has_acl() {
  # f5_has_acl <path>: exit 0 if the path carries an ACL, 1 if it does not, 2
  # if that cannot be established. `ls -le` prints each ACL entry on a line
  # of its own beneath the entry itself; -d keeps a directory to one entry.
  local out
  out="$(LC_ALL=C /bin/ls -lde -- "$1" 2>/dev/null)" || return 2
  [[ -n "$out" ]] || return 2
  (( $(/usr/bin/wc -l <<< "$out") > 1 ))
}

f5_acl_note() {
  # f5_acl_note <path> <label>: the DRIFTED note for an ACL on path, or "".
  local rc=0
  f5_has_acl "$1" || rc=$?
  case "$rc" in
    0) printf '%s' "$2:acl;" ;;
    1) ;;
    *) printf '%s' "$2:acl-unreadable;" ;;
  esac
}

f5_parent_notes() {
  # f5_parent_notes: the DRIFTED notes for the libexec directory's parent and
  # grandparent (production: /usr/local/libexec and /usr/local), the same two
  # senate-arm.sh refuses to publish under. An absent parent is fine (root
  # creates it); a present one must be a real directory, owned by the
  # expected uid, not group- or other-writable, and carry no ACL.
  local d="${LIBEXEC_DIR%/*}" level uid got
  for level in parent grandparent; do
    [[ -n "$d" ]] || break
    if [[ -e "$d" || -L "$d" ]]; then
      if [[ -L "$d" || ! -d "$d" ]]; then
        printf '%s' "$level($d):not-a-real-directory;"
      else
        read -r uid got <<< "$(LC_ALL=C /usr/bin/stat -f '%u %Lp' "$d" 2>/dev/null || echo "- -")"
        [[ "$uid" == "$F5_EXPECT_UID" ]] || printf '%s' "$level($d):owner-uid-$uid;"
        if [[ ! "$got" =~ ^[0-7]+$ ]]; then printf '%s' "$level($d):mode-unreadable;"
        elif (( 8#$got & 8#022 )); then printf '%s' "$level($d):group-or-other-writable-$got;"
        fi
        f5_acl_note "$d" "$level($d)"
      fi
    fi
    d="${d%/*}"
  done
}

check_f5() {
  local name src mode notes="" present=0 manifest="$LIBEXEC_DIR/MANIFEST"
  local m_commit m_count line got want_mode uid gid main_sha behind=""
  F5_REPO_DIR="$(f5_repo_dir)" || F5_REPO_DIR=""

  f5_row() {
    # $1 verdict, $2 note
    printf 'F5 %s libexec=%s manifest_commit=%s origin_main=%s repo=%s note=%s\n' \
      "$1" "$LIBEXEC_DIR" "${m_commit:--}" "${main_sha:--}" "${F5_REPO_DIR:--}" "$2"
  }
  m_commit=""
  main_sha=""

  # The parents first: they decide whether "not published" is fail-closed.
  notes="$(f5_parent_notes)"

  # UNPUBLISHED: nothing at all, under parents only root can write.
  if [[ -e "$manifest" || -L "$manifest" ]]; then present=1; fi
  while IFS='|' read -r name src mode; do
    if [[ -e "$LIBEXEC_DIR/$name" || -L "$LIBEXEC_DIR/$name" ]]; then present=1; fi
  done <<< "$F5_FILES"
  if [[ "$present" -eq 0 && -n "$notes" ]]; then
    STALE_FOUND=1 # F5-DRIFTED
    f5_row DRIFTED "nothing-installed-but-a-parent-is-not-root-only;${notes%;}"
    return 0
  fi
  if [[ "$present" -eq 0 ]]; then
    STALE_FOUND=1 # F5-UNPUBLISHED
    f5_row UNPUBLISHED "nothing-installed-a-seat-denies-everything-until-published-bootstrap-with: gh api -H 'Accept: application/vnd.github.raw+json' 'repos/cadamantidis/the-senate/contents/deploy/claude/senate-arm.sh?ref=<sha>' | sudo /bin/bash -s -- --commit <sha> (sha a commit on origin/main)"
    return 0
  fi

  # DRIFTED, part 1: the directory and the MANIFEST themselves.
  if [[ -L "$LIBEXEC_DIR" || ! -d "$LIBEXEC_DIR" ]]; then
    notes="${notes}libexec-not-a-real-directory;"
  else
    read -r uid gid got <<< "$(LC_ALL=C /usr/bin/stat -f '%u %g %Lp' "$LIBEXEC_DIR" 2>/dev/null || echo "- - -")"
    [[ "$uid" == "$F5_EXPECT_UID" && "$gid" == "$F5_EXPECT_GID" ]] || notes="${notes}libexec-owner-$uid:$gid;"
    [[ "$got" == "755" ]] || notes="${notes}libexec-mode-$got;"
    notes="${notes}$(f5_acl_note "$LIBEXEC_DIR" libexec)"
  fi
  if [[ -L "$manifest" || ! -f "$manifest" ]]; then
    notes="${notes}MANIFEST-missing-or-not-a-regular-file;"
  else
    read -r uid gid got <<< "$(LC_ALL=C /usr/bin/stat -f '%u %g %Lp' "$manifest" 2>/dev/null || echo "- - -")"
    [[ "$uid" == "$F5_EXPECT_UID" && "$gid" == "$F5_EXPECT_GID" ]] || notes="${notes}MANIFEST-owner-$uid:$gid;"
    [[ "$got" == "444" ]] || notes="${notes}MANIFEST-mode-$got;"
    notes="${notes}$(f5_acl_note "$manifest" MANIFEST)"
    # Anchored parsing only: exactly one commit line, and exactly one
    # sha256 line per published name and no other.
    m_count="$(grep -c '^commit ' "$manifest" 2>/dev/null || true)"
    line="$(grep '^commit ' "$manifest" 2>/dev/null | head -n 1 || true)"
    if [[ "$m_count" == 1 && "$line" =~ ^commit\ ([0-9a-f]{40})$ ]]; then
      m_commit="${BASH_REMATCH[1]}"
    else
      notes="${notes}MANIFEST-commit-line-unparseable;"
    fi
    if [[ "$(grep -c '^sha256 ' "$manifest" 2>/dev/null || true)" != "$(grep -c . <<< "$F5_FILES")" ]] \
       || grep -Ev '^(#.*|commit [0-9a-f]{40}|sha256 [0-9a-f]{64} [A-Za-z0-9._-]+)$' "$manifest" >/dev/null 2>&1; then
      notes="${notes}MANIFEST-malformed;"
    fi
  fi

  # DRIFTED, part 2: each file against the MANIFEST, its owner and its mode.
  while IFS='|' read -r name src mode; do
    local f="$LIBEXEC_DIR/$name" want have
    if [[ -L "$f" || ! -f "$f" ]]; then
      notes="${notes}$name:missing-or-not-a-regular-file;"
      continue
    fi
    read -r uid gid got <<< "$(LC_ALL=C /usr/bin/stat -f '%u %g %Lp' "$f" 2>/dev/null || echo "- - -")"
    want_mode="${mode#0}"
    [[ "$uid" == "$F5_EXPECT_UID" && "$gid" == "$F5_EXPECT_GID" ]] || notes="${notes}$name:owner-$uid:$gid;"
    [[ "$got" == "$want_mode" ]] || notes="${notes}$name:mode-$got;"
    notes="${notes}$(f5_acl_note "$f" "$name")"
    want=""
    if [[ -f "$manifest" && ! -L "$manifest" ]]; then
      want="$(awk -v n="$name" '$1 == "sha256" && $3 == n && NF == 3 { c++; v = $2 } END { if (c == 1) print v }' "$manifest" 2>/dev/null || true)"
    fi
    if ! have="$(sha256_of "$f")"; then
      notes="${notes}$name:unreadable;"
    elif [[ -z "$want" ]]; then
      notes="${notes}$name:not-in-MANIFEST;"
    elif [[ "$have" != "$want" ]]; then
      notes="${notes}$name:sha256-differs-from-MANIFEST;"
    fi
  done <<< "$F5_FILES"

  if [[ -n "$notes" ]]; then
    STALE_FOUND=1 # F5-DRIFTED
    f5_row DRIFTED "${notes%;}"
    return 0
  fi

  # Provenance: origin/main, and the MANIFEST commit's place in it.
  if [[ -z "$F5_REPO_DIR" ]] \
     || ! main_sha="$(f5_git rev-parse --verify --quiet 'refs/remotes/origin/main^{commit}' 2>/dev/null)" \
     || [[ ! "$main_sha" =~ ^[0-9a-f]{40}$ ]]; then
    main_sha=""
    STALE_FOUND=1 # F5-UNKNOWN
    f5_row UNKNOWN "origin/main-cannot-be-read-in-this-checkout-so-the-published-core-cannot-be-compared"
    return 0
  fi
  if ! f5_git cat-file -e "$m_commit^{commit}" 2>/dev/null; then
    STALE_FOUND=1 # F5-UNKNOWN
    f5_row UNKNOWN "the-MANIFEST-commit-is-not-in-this-checkout-fetch-and-re-run"
    return 0
  fi
  if ! f5_git merge-base --is-ancestor "$m_commit" "$main_sha" 2>/dev/null; then
    STALE_FOUND=1 # F5-DRIFTED
    f5_row DRIFTED "MANIFEST-commit-is-not-an-ancestor-of-origin/main-senate-arm.sh-never-publishes-one-if-origin/main-is-stale-fetch-and-re-run"
    return 0
  fi

  # BEHIND or OK: each installed file against origin/main's blob.
  while IFS='|' read -r name src mode; do
    local main_digest have
    if ! f5_git cat-file -e "$main_sha:$src" 2>/dev/null; then
      behind="${behind}$name(absent-on-main),"
      continue
    fi
    have="$(sha256_of "$LIBEXEC_DIR/$name")" || have=""
    main_digest="$(f5_git cat-file blob "$main_sha:$src" 2>/dev/null | LC_ALL=C /usr/bin/shasum -a 256 | awk '{print $1}' || true)"
    if [[ ! "$main_digest" =~ ^[0-9a-f]{64}$ || "$have" != "$main_digest" ]]; then
      behind="${behind}$name,"
    fi
  done <<< "$F5_FILES"
  if [[ -n "$behind" ]]; then
    STALE_FOUND=1 # F5-BEHIND
    f5_row BEHIND "differs-from-origin/main=${behind%,}-ask-the-human-to-run: sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha> (sha a commit on origin/main)"
    return 0
  fi
  f5_row OK "every-published-file-equals-origin/main"
  return 0
}

# --- F5, the charter half: each charter's hooks vs C2' (TSD 2.40.1) -------
#
# One F5-CHARTER row per guarded persona, over the file
# ~/.claude/agents/<seat>.md RESOLVES to (/bin/realpath): the charter the seat
# actually loads (D30 review B F16). It used to read the doctor's own
# checkout's agents/<seat>.md, which run from a worktree could read OK while
# the live charter had drifted. The test seam is $HOME, as for F1: the
# battery points it at a throwaway home whose links it controls. Verdicts:
#
#   OK       the frontmatter's hooks: holds exactly three PreToolUse entries,
#            Edit|Write|NotebookEdit, Agent and Bash in that order, each one
#            hook of type command whose command EQUALS C2' for its S, byte
#            for byte.
#   DRIFTED  a different command, an incorrect matcher or hook count, or a
#            hooks block that does not parse.
#            Remediation is the charter's, in git; the seat picks the fix up
#            only at its next launch.
#   UNKNOWN  ~/.claude/agents/<seat>.md is missing or does not resolve to a
#            regular file, or the YAML parser is missing. Never clean.
#
# PARSED AS YAML, because Claude Code reads the charter as YAML and the
# question is what it will see, not what a line looks like. Only the hooks:
# subtree is parsed: the description: lines carry an unquoted ": " that
# strict YAML rejects. The parser is /usr/bin/ruby's Psych -- root-owned, for
# the reason the guards dropped Homebrew jq (a user-owned parser is one a
# user-owned process can replace). Read-only.
# shellcheck disable=SC2016  # Ruby source, not shell
F5_CHARTER_RUBY='
require "yaml"
path, s_write, s_agent, s_bash = ARGV
want = { "Edit|Write|NotebookEdit" => ["write", s_write], "Agent" => ["agent", s_agent], "Bash" => ["bash", s_bash] }
lines = File.read(path, mode: "rb").force_encoding("UTF-8").split("\n", -1)
close = (1...lines.size).find { |i| lines[i] == "---" }
start = lines.index("hooks:")
if lines[0] != "---" || close.nil? || start.nil? || start > close
  puts "DRIFT no-hooks-key-in-frontmatter"; exit 0
end
stop = ((start + 1)...close).find { |i| lines[i] =~ /\A\S/ } || close
begin
  doc = YAML.safe_load(lines[start...stop].join("\n"))
rescue StandardError
  puts "DRIFT hooks-block-does-not-parse-as-YAML"; exit 0
end
pre = doc.is_a?(Hash) && doc.keys == ["hooks"] && doc["hooks"].is_a?(Hash) &&
      doc["hooks"].keys == ["PreToolUse"] ? doc["hooks"]["PreToolUse"] : nil
unless pre.is_a?(Array) && pre.map { |e| e.is_a?(Hash) ? e["matcher"] : nil } == want.keys
  puts "DRIFT PreToolUse-is-not-exactly-Edit|Write|NotebookEdit,Agent,Bash"; exit 0
end
pre.each do |e|
  m, cmd_want = want[e["matcher"]]
  h = e["hooks"]
  unless e.keys.sort == ["hooks", "matcher"] && h.is_a?(Array) && h.size == 1 && h[0].is_a?(Hash) &&
         h[0].keys.sort == ["command", "type"] && h[0]["type"] == "command" && h[0]["command"].is_a?(String)
    puts "DRIFT #{m}:not-exactly-one-command-hook"; next
  end
  puts(h[0]["command"].b == cmd_want.b ? "SAME #{m}" : "DRIFT #{m}:command-differs-from-C2prime")
end
'

f5_c2p_for() {
  # f5_c2p_for <S>: C2' for one script path -- the template, all three S
  # filled in.
  local s="$1" t="$F5_C2P_TEMPLATE"
  t="${t/\[ -s S \]/[ -s $s ]}"
  t="${t/\[ -x S \]/[ -x $s ]}"
  printf '%s' "${t/%S || exit 2/$s || exit 2}"
}

check_f5_charters() {
  local seat charter out line notes same
  for seat in $GUARDED_PERSONAS; do
    charter="$(/bin/realpath -- "$AGENTS_DIR/$seat.md" 2>/dev/null)" || charter=""
    if [[ -z "$charter" || ! -f "$charter" ]]; then
      STALE_FOUND=1 # F5-CHARTER-UNKNOWN
      printf 'F5-CHARTER UNKNOWN seat=%s charter=%s note=the-installed-charter-%s-does-not-resolve-to-a-file\n' "$seat" "${charter:--}" "$AGENTS_DIR/$seat.md"
      continue
    fi
    if [[ ! -x /usr/bin/ruby ]]; then
      STALE_FOUND=1 # F5-CHARTER-UNKNOWN
      printf 'F5-CHARTER UNKNOWN seat=%s charter=%s note=no-YAML-parser-/usr/bin/ruby-so-the-hooks-cannot-be-read\n' "$seat" "$charter"
      continue
    fi
    if ! out="$(/usr/bin/ruby -e "$F5_CHARTER_RUBY" "$charter" \
          "$(f5_c2p_for "$PUBLISHED_LIBEXEC_DIR/guard-$seat-write.sh")" \
          "$(f5_c2p_for "$PUBLISHED_LIBEXEC_DIR/guard-$seat-agent.sh")" \
          "$(f5_c2p_for "$PUBLISHED_LIBEXEC_DIR/guard-$seat-bash.sh")" 2>/dev/null)"; then
      STALE_FOUND=1 # F5-CHARTER-UNKNOWN
      printf 'F5-CHARTER UNKNOWN seat=%s charter=%s note=the-YAML-reader-failed\n' "$seat" "$charter"
      continue
    fi
    notes=""
    same=0
    while IFS= read -r line; do
      case "$line" in
        "SAME "*) same=$(( same + 1 )) ;;
        "DRIFT "*) notes="${notes}${line#DRIFT };" ;;
        *) notes="${notes}unexpected-reader-output;" ;;
      esac
    done <<< "$out"
    if [[ -z "$notes" && "$same" -ne 3 ]]; then
      notes="expected-3-hooks-saw-$same;"
    fi
    if [[ -n "$notes" ]]; then
      STALE_FOUND=1 # F5-CHARTER-DRIFTED
      printf 'F5-CHARTER DRIFTED seat=%s charter=%s published=%s note=%s\n' "$seat" "$charter" "$PUBLISHED_LIBEXEC_DIR" "${notes%;}"
    else
      printf 'F5-CHARTER OK seat=%s charter=%s published=%s note=all-3-hook-commands-equal-C2prime\n' "$seat" "$charter" "$PUBLISHED_LIBEXEC_DIR"
    fi
  done
  return 0
}

main() {
  if [[ $# -gt 0 ]]; then
    case "$1" in
      -h|--help) usage; exit 0 ;;
      --record-baseline)
        if [[ $# -gt 1 ]]; then
          echo "senate-doctor.sh: --record-baseline takes no further arguments; got '$2'." >&2
          exit 2
        fi
        # A dedicated, separate action -- not folded into the report path.
        # It writes $BASELINE_FILE and nothing else, and only because it was
        # invoked explicitly (see the F4 comment block near the top).
        record_baseline
        ;;
      *) echo "senate-doctor.sh: unknown option '$1'. This reporter takes no options other than --help and --record-baseline; see --help." >&2; exit 2 ;;
    esac
  fi

  command -v jq >/dev/null 2>&1 \
    || instrument_fail "jq is required but was not found on PATH. Install it: brew install jq"

  # Countermeasure 1, before anything is reported: prove the ps -> start-time
  # pipeline works on this machine, against our own pid.
  local canary_secs
  # Explicit `if !` rather than a bare assignment: ps_canary's instrument_fail
  # runs inside this command substitution's subshell, so its exit 2 would
  # otherwise reach the top level only through set -e. Made deliberate.
  if ! canary_secs="$(ps_canary)"; then
    exit 2
  fi

  local now
  now="$(LC_ALL=C date +%s)"

  echo "senate-doctor.sh -- Senate freshness report (C18, TSD §4.11). Read-only."
  echo "PROVENANCE now=$(iso_utc "$now") ps_canary_etime_secs=$canary_secs agents_dir=$AGENTS_DIR settings=$SETTINGS_FILE recorded_app_version=$RECORDED_APP_VERSION"
  echo "PROVENANCE f4_baseline=$BASELINE_FILE (recorded only by --record-baseline; never by this run)"
  echo "PROVENANCE f5_libexec=$LIBEXEC_DIR f5_owner=uid:$F5_EXPECT_UID/gid:$F5_EXPECT_GID source=$F5_OWNER_SOURCE f5_compared_against=local-refs/remotes/origin/main (never fetched by this run)"
  echo "PROVENANCE enumeration=\"LC_ALL=C ps -Ao pid=,etime=,args=\" match=\"argv element --agent {$GUARDED_PERSONAS}\" source=process-table (NOT ~/.local/state/senate/terminals -- see §4.11.1)"

  local default_mode default_source default_pair
  default_pair="$(read_machine_default_mode)"
  default_mode="${default_pair%%$'\t'*}"
  default_source="${default_pair#*$'\t'}"
  echo "PROVENANCE machine_default_permission_mode=$default_mode source=$default_source"
  echo

  local seats seat_count=0
  seats="$(enumerate_seats || true)"

  if [[ -n "$seats" ]]; then
    local line pid etime agent explicit start_epoch etime_secs
    while IFS= read -r line; do
      [[ -n "$line" ]] || continue
      pid="$(printf '%s' "$line" | awk -F'\t' '{print $1}')"
      etime="$(printf '%s' "$line" | awk -F'\t' '{print $2}')"
      agent="$(printf '%s' "$line" | awk -F'\t' '{print $3}')"
      explicit="$(printf '%s' "$line" | awk -F'\t' '{print $4}')"
      seat_count=$(( seat_count + 1 ))

      if ! etime_secs="$(etime_to_seconds "$etime")"; then
        instrument_fail "cannot parse the etime [$etime] reported for pid $pid. Refusing to report on it, because a misparsed elapsed time reads as a freshly started seat -- i.e. as 'fresh' (§4.11.4)."
      fi
      start_epoch=$(( now - etime_secs ))
      if [[ "$start_epoch" -gt "$now" ]]; then
        instrument_fail "derived a start time in the future for pid $pid (etime [$etime]). The etime field is not what this expects."
      fi

      printf 'SEAT pid=%s agent=%s etime=%s start=%s\n' "$pid" "$agent" "$etime" "$(iso_utc "$start_epoch")"
      check_f1 "$pid" "$agent" "$start_epoch"
      check_f2 "$pid" "$agent" "$explicit" "$default_mode" "$default_source"
    # A HERE-STRING, NOT A PIPE. `enumerate_seats | while read` would run the
    # loop body in a subshell, where every STALE_FOUND=1 is discarded -- the
    # reporter would print STALE rows and then exit 0. The here-string keeps
    # the body in this shell.
    done <<< "$seats"
  fi

  if [[ "$seat_count" -eq 0 ]]; then
    echo "SEATS 0 -- no live guarded seat (no process argv carries --agent architect or --agent foreman). F1 and F2 have nothing to report; that is not the same as clean."
  else
    echo "SEATS $seat_count"
  fi
  echo

  check_f3
  echo

  check_f4
  echo

  check_f5
  check_f5_charters
  echo

  if [[ "$STALE_FOUND" -eq 1 ]]; then
    echo "VERDICT STALE -- exit 1. This blocks nothing: it is a signal to a human (§4.11.3)."
    echo "A stale F1 reaches a running seat only at its next exec (D21, §4.11.5): restart the seat through ~/.claude/bin/senate-launch.sh. A stale F2 means relaunching with an explicit --permission-mode. A stale F3 means TSD §3.1's rows were probed against a different build than the one now running. An F4 NOBASELINE or ALTERED means: inspect $SETTINGS_FILE by hand, and once you are satisfied it is what it should be, run 'senate-doctor.sh --record-baseline' -- never done silently by this script. An F5 UNPUBLISHED means: the human bootstraps it -- gh api -H 'Accept: application/vnd.github.raw+json' 'repos/cadamantidis/the-senate/contents/deploy/claude/senate-arm.sh?ref=<sha on origin/main>' | sudo /bin/bash -s -- --commit <sha on origin/main>. An F5 BEHIND means: the human publishes reviewed main with 'sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha on origin/main>'. An F5 DRIFTED means the published core no longer matches what senate-arm.sh wrote: investigate before re-publishing. An F5 UNKNOWN means origin/main (or the published commit) is not readable in this checkout: fetch and re-run. An F5-CHARTER DRIFTED means a charter's hook command is no longer C2''s fixed one-liner: restore it in git, then relaunch the seat. An F5-CHARTER UNKNOWN means the charter or /usr/bin/ruby is missing, so the hooks could not be read."
    exit 1
  fi
  echo "VERDICT CLEAN -- exit 0."
  exit 0
}

main "$@"
