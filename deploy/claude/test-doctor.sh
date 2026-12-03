#!/usr/bin/env bash
# Mutation needles are literal source text of senate-doctor.sh, so their
# single-quoted $ never expands, deliberately.
# shellcheck disable=SC2016
set -euo pipefail

# deploy/claude/test-doctor.sh
#
# The battery for deploy/claude/senate-doctor.sh (C18, TSD §4.11).
#
# WHY THIS FILE IS THE DELIVERABLE THAT MATTERS (IPD 1f.2, §4.11.4).
#
#   A reporter that always says "fresh" is indistinguishable from a clean
#   machine, and one that always says "stale" is ignored within a day.
#
# C18's most fragile input is `ps`, and it fails in the DANGEROUS direction: a
# format or locale change makes every seat look fresh, silently. So this
# battery is built around one rule -- EVERY CHECK IS EXERCISED IN BOTH
# DIRECTIONS, and each direction is proven capable of failing:
#
#   F1  a known-STALE seat and a known-FRESH seat, and three mutation controls
#       (always-fresh, always-stale, and lstat-instead-of-stat-L) each of
#       which must flip the corresponding assertion.
#   F2  the SAME flagless seat reported STALE and then OK, changing nothing
#       but the machine default on disk -- which is also the proof that the
#       default is read rather than assumed (1f criterion 3).
#   F3  a version difference, a changed update-support block, and a clean
#       baseline, driven by a stub `orca`.
#   F4  a matching settings.json digest and a diverging one, a missing
#       baseline and a missing settings.json, the explicit --record-baseline
#       action itself, and proof that a DEFAULT run over a live divergence
#       never rewrites the baseline -- the property the brief calls the most
#       important one, so it gets its own mutant (silently re-baselines).
#   ps  a broken `ps` must produce exit 2, NOT a clean report -- both at the
#       canary and at a per-seat etime, so the dangerous direction is closed
#       at both points it could open.
#   F5  (D30 1h.7) the published core in every state -- OK, UNPUBLISHED (absent
#       and empty), BEHIND, DRIFTED (digest, mode, missing file, no MANIFEST,
#       off-main commit) and UNKNOWN (no origin/main) -- against cores the
#       REAL senate-arm.sh wrote with --prefix, plus three mutants (no
#       origin/main comparison, no MANIFEST digest check, UNPUBLISHED not
#       stale). Owner drift cannot be built without root; case 8t pins the
#       production expectation (uid 0, gid 0) structurally instead.
#   F5-CHARTER (1h.8) the charter half of F5: each charter's hook commands
#       against C2''s fixed one-liner -- OK on the real charters, DRIFTED on
#       a fixture denial, a block scalar, a cross-seat S and a renamed matcher,
#       UNKNOWN on a missing charter, plus one mutant (no byte comparison).
#
# D30 REVIEW B ITEM 4 -- BEHAVIOUR FLIPS, LOUD.
#   - F5-CHARTER now reads the charter ~/.claude/agents/<seat>.md RESOLVES to
#     (F16), not the doctor's own checkout's agents/<seat>.md. Scenario 9
#     therefore damages $CHARTERS (the fake home's link targets) instead of
#     the fixture checkout, re-touching each file to its old mtime so F1
#     stays clean. 9b's expected charter= path MOVED to $CHARTERS; 9k now
#     removes the link target (a dangling link) rather than the checkout's
#     copy. New 9p: the checkout's copy damaged, the installed one intact,
#     reads OK. New 9q: mutation control reading the checkout again.
#   - F5 now reports DRIFTED for an ACL on the libexec directory, the
#     MANIFEST or any published file, and for a parent or grandparent of the
#     libexec directory that is a symlink, not owned by the expected uid,
#     group- or other-writable, or ACL'd (F8). With nothing published under
#     such a parent the verdict is DRIFTED, NOT UNPUBLISHED (10g).
#   New scenario 10 (10a-10l): the F8 fixtures, the chgrp owner case, a
#   positive control on an intact relocated copy, and three mutants.
#
# 1h.8 CHANGE TO HOW EVERY EXISTING CASE RUNS -- LOUD, NO EXPECTATION MOVED.
#   The F5 fixture checkout now carries agents/architect.md and foreman.md
#   (copies of the real ones), because every default run now prints
#   F5-CHARTER rows over the doctor's own checkout and a fixture without
#   charters would make every exit-0 expectation (2e, 2f, 7d, 8b) read
#   UNKNOWN.
#
# 1h.7 CHANGES TO HOW EVERY EXISTING CASE RUNS -- LOUD, NO EXPECTATION MOVED.
#   - The doctor is now RUN FROM A BYTE-IDENTICAL COPY inside a fixture git
#     repository (case 8x asserts the bytes), and every mutant is written
#     beside it, because F5 reads the origin/main of the checkout the doctor
#     lives in. Previously it ran from deploy/claude/ directly.
#   - Every run_doctor call now passes SENATE_DOCTOR_LIBEXEC_DIR at an OK
#     published core by default, because F5 is part of every default run and
#     the real /usr/local/libexec/senate would otherwise make scenario 2's
#     exit-0 world (2e, 2f) and mutant 7d unreachable. Scenario 8 overrides
#     it per case.
#
# NOTHING REAL IS CREATED OR TOUCHED.
#   - The seats are real processes, because `ps` is the dependency under test
#     and a mocked process table would make the whole battery vacuous. They
#     are /bin/sh stand-ins whose only purpose is to carry an argv containing
#     `--agent architect` / `--agent foreman`. No claude, no terminal, no Orca
#     anything.
#   - HOME is redirected at a throwaway tree carrying COPIES of the charters
#     behind SYMLINKS that mirror the D6 install layout, so the developer's
#     real ~/.claude is neither read nor written.
#   - `orca` is a stub, first on PATH, that answers `status --json` and
#     REFUSES every other call loudly. Its call log is asserted: the reporter
#     must make no Orca call other than `status --json` (§4.11.3).
#   - A fixture terminal state file is fingerprinted before and after.
#
# HARNESS FAIL-OPEN, THE LESSON FROM PHASE 1d. A helper whose last command was
# a failing `&&` list truncated a battery under `set -e` AFTER printing a
# passing row. Every helper here therefore ends in an explicit `return 0`, and
# the summary at the bottom counts the assertions it actually made.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DOCTOR_SH="$REPO_DIR/deploy/claude/senate-doctor.sh"

if [ ! -x "$DOCTOR_SH" ]; then
  echo "SETUP FAILURE: $DOCTOR_SH is missing or not executable." >&2
  exit 1
fi
if ! /bin/bash -n "$DOCTOR_SH" 2>/dev/null; then
  echo "SETUP FAILURE: $DOCTOR_SH does not parse under /bin/bash (bash 3.2)." >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "SETUP FAILURE: jq is required by senate-doctor.sh and is not on PATH." >&2
  exit 1
fi

WORKDIR="$(mktemp -d "${TMPDIR%/}/senate-test-doctor.XXXXXX")"
SEAT_PIDS=""
# shellcheck disable=SC2329  # invoked by the EXIT trap
cleanup() {
  local p
  for p in $SEAT_PIDS; do
    kill -TERM "$p" 2>/dev/null || true
  done
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

FAKE_HOME="$WORKDIR/home"
STATE_DIR="$FAKE_HOME/.local/state"
STATE_FILE="$STATE_DIR/senate/terminals"
mkdir -p "$(dirname "$STATE_FILE")"
printf "%s\n" "Fixture terminal state" > "$STATE_FILE"
fingerprint_state() {
  if [ -e "$STATE_FILE" ]; then
    printf 'present %s %s\n' \
      "$(wc -c < "$STATE_FILE" | tr -d ' ')" \
      "$(md5 -q "$STATE_FILE" 2>/dev/null || md5sum "$STATE_FILE" | awk '{print $1}')"
  else
    printf 'absent\n'
  fi
  return 0
}
STATE_BEFORE="$(fingerprint_state)"

CHARTERS="$WORKDIR/charters"
STUB_BIN="$WORKDIR/bin"
PS_STUB_CANARY_OK="$WORKDIR/ps-bad-seat"
PS_STUB_BROKEN="$WORKDIR/ps-broken"
ORCA_CALLS="$WORKDIR/orca-calls.txt"
mkdir -p "$FAKE_HOME/.claude/agents" "$CHARTERS" "$STUB_BIN" \
         "$PS_STUB_CANARY_OK" "$PS_STUB_BROKEN"

# The D6 layout, reproduced: the installed charter is a SYMLINK into a
# worktree, and the file that gets edited is the target. The link's own mtime
# and the target's are deliberately set to DIFFERENT values in opposite
# directions below, so that a reporter reading the wrong one is caught in both
# directions rather than in one.
cp "$REPO_DIR/agents/architect.md" "$CHARTERS/architect.md"
cp "$REPO_DIR/agents/foreman.md" "$CHARTERS/foreman.md"
ln -s "$CHARTERS/architect.md" "$FAKE_HOME/.claude/agents/architect.md"
ln -s "$CHARTERS/foreman.md" "$FAKE_HOME/.claude/agents/foreman.md"

# ---- the stubs ------------------------------------------------------------

# A stand-in for a live guarded seat. It must NOT `exec`: exec would replace
# this argv with sleep's, and the argv is the entire point. The TERM trap
# kills the child so no `sleep` outlives the battery.
cat > "$STUB_BIN/fake-claude" <<'SEAT_EOF'
#!/bin/sh
trap 'kill $child 2>/dev/null; exit 0' TERM INT
sleep 900 & child=$!
wait $child
SEAT_EOF
chmod +x "$STUB_BIN/fake-claude"

# The stub `orca`. Answers `status --json` from the environment and refuses
# everything else with a loud non-zero exit -- so "the reporter is read-only"
# is enforced by the stub, not merely asserted afterwards.
cat > "$STUB_BIN/orca" <<'ORCA_EOF'
#!/bin/sh
printf '%s\n' "$*" >> "${STUB_ORCA_CALLS:-/dev/null}"
case "$1 $2" in
  "status --json")
    printf '{"result":{"runtime":{"state":"ready","reachable":true,"appVersion":"%s","remoteUpdateSupport":{"installMode":"%s","automatic":%s,"reason":"%s"}}}}\n' \
      "${STUB_APP_VERSION:-1.4.216}" \
      "${STUB_INSTALL_MODE:-interactive}" \
      "${STUB_AUTOMATIC:-true}" \
      "${STUB_UPDATE_REASON:-available}"
    ;;
  *)
    echo "stub orca: refusing an unexpected call: orca $*" >&2
    exit 9
    ;;
esac
exit 0
ORCA_EOF
chmod +x "$STUB_BIN/orca"

# A `ps` that is broken everywhere: the canary must catch it.
cat > "$PS_STUB_BROKEN/ps" <<'PSB_EOF'
#!/bin/sh
echo "PID ELAPSED ARGS -- this ps speaks a format senate-doctor.sh does not know"
exit 0
PSB_EOF
chmod +x "$PS_STUB_BROKEN/ps"

# A `ps` whose CANARY answer is valid but whose seat listing carries an
# unparseable etime -- the subtler half of the same hazard, and the one a
# canary alone would not catch.
cat > "$PS_STUB_CANARY_OK/ps" <<'PSC_EOF'
#!/bin/sh
case "$*" in
  *-p*) echo "  12345 00:05" ;;
  *)    echo "  99999 not-an-etime /bin/sh /tmp/fake-claude --agent architect --permission-mode acceptEdits" ;;
esac
exit 0
PSC_EOF
chmod +x "$PS_STUB_CANARY_OK/ps"

# ---- settings.json, the two disk states F2 is measured against ------------
# §2.21a measured that a POPULATED autoMode block is what makes this machine's
# default `auto`. These two files differ in exactly that, and nothing else.
write_settings_auto() {
  cat > "$FAKE_HOME/.claude/settings.json" <<'S_EOF'
{
  "outputStyle": "default",
  "autoMode": { "soft_deny": ["a populated block, per TSD 2.21a"] }
}
S_EOF
  return 0
}
write_settings_no_auto() {
  cat > "$FAKE_HOME/.claude/settings.json" <<'S_EOF'
{
  "outputStyle": "default"
}
S_EOF
  return 0
}

# ---- F5's world: a fixture checkout and published cores built from it -----
# F5 compares the published core against the origin/main of the checkout the
# doctor lives in. So the doctor under test is RUN FROM A COPY placed inside
# a throwaway fixture repository (byte-identical to $DOCTOR_SH, asserted as
# case 8x), and every mutant is written beside it -- F5 then reads the
# fixture's origin/main, never the real repository's. The fixture holds the
# real guards, launcher, seat settings and senate-arm.sh; origin/main is set
# with update-ref and nothing is fetched. The published cores are written by
# the REAL senate-arm.sh in --prefix mode (never sudo) into this battery's
# tree, so F5 is proven against exactly the MANIFEST the publisher writes.
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_TERMINAL_PROMPT=0
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
g() {
  git -c credential.helper= -c user.name="senate test" -c user.email=senate-test@example.invalid \
    -c commit.gpgsign=false -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@"
}
FX5="$WORKDIR/f5repo"
F5DC="$FX5/deploy/claude"
mkdir -p "$F5DC/guards"
cp "$REPO_DIR"/deploy/claude/guards/guard-*.sh "$F5DC/guards/"
cp "$REPO_DIR/deploy/claude/senate-launch.sh" "$REPO_DIR/deploy/claude/seat-settings.json" \
   "$REPO_DIR/deploy/claude/open-seat-settings.json" "$REPO_DIR/deploy/claude/senate-arm.sh" "$F5DC/"
# 1h.8: F5's charter half reads the checkout's own agents/<seat>.md, so the
# fixture carries the real charters (scenario 9 damages and restores them).
mkdir -p "$FX5/agents"
cp "$REPO_DIR/agents/architect.md" "$REPO_DIR/agents/foreman.md" "$FX5/agents/"
echo "/deploy/claude/doctor-*.sh" > "$FX5/.gitignore"
echo "/deploy/claude/senate-doctor.sh" >> "$FX5/.gitignore"
g -C "$FX5" init -q
g -C "$FX5" add -A
g -C "$FX5" commit -q -m "f5 base"
F5_C1="$(g -C "$FX5" rev-parse HEAD)"
g -C "$FX5" checkout -q -b side
echo "# off main" >> "$F5DC/guards/guard-architect-bash.sh"
g -C "$FX5" commit -q -am "off main"
F5_OFF="$(g -C "$FX5" rev-parse HEAD)"
g -C "$FX5" checkout -q main
echo "# c2" >> "$F5DC/guards/guard-foreman-write.sh"
g -C "$FX5" commit -q -am "c2"
F5_C2="$(g -C "$FX5" rev-parse HEAD)"
g -C "$FX5" update-ref refs/remotes/origin/main "$F5_C2"
cp "$DOCTOR_SH" "$F5DC/senate-doctor.sh"
DOCTOR_RUN="$F5DC/senate-doctor.sh"

f5_publish() {
  # f5_publish <prefix> <commit>: the real publisher, --prefix, --yes.
  # The publisher fetches main fresh from its --url (D30 review B, F1): the
  # fixture checkout itself serves as that source here.
  if ! "$F5DC/senate-arm.sh" --commit "$2" --prefix "$1" --yes --url "file://$FX5" >"$WORKDIR/arm.out" 2>&1; then
    echo "SETUP FAILURE: senate-arm.sh --prefix could not publish $2 into $1:" >&2
    cat "$WORKDIR/arm.out" >&2
    exit 1
  fi
  return 0
}
F5_OK="$WORKDIR/libexec-ok"
f5_publish "$F5_OK" "$F5_C2"
F5_BEHIND="$WORKDIR/libexec-behind"
f5_publish "$F5_BEHIND" "$F5_C1"
# The off-main install: senate-arm.sh refuses a commit off the source's main,
# so the fixture's main is pointed at it only for the publish and restored
# straight after (its working tree is not read by the publisher).
F5_OFFPUB="$WORKDIR/libexec-off"
g -C "$FX5" update-ref refs/heads/main "$F5_OFF"
f5_publish "$F5_OFFPUB" "$F5_OFF"
g -C "$FX5" update-ref refs/heads/main "$F5_C2"
# f5_drift_copy <name>: a copy of the OK install to damage, echoed.
f5_drift_copy() {
  local d="$WORKDIR/libexec-$1"
  cp -Rp "$F5_OK" "$d"
  chmod u+w "$d" "$d"/*
  printf '%s\n' "$d"
  return 0
}
f5_restore_modes() {
  # The drift copies were made writable to damage them; put back every mode
  # the damage did not target.
  local d="$1" n
  for n in "$d"/*; do
    case "$n" in *.json|*/MANIFEST) chmod 444 "$n" ;; *) chmod 555 "$n" ;; esac
  done
  chmod 755 "$d"
  return 0
}
F5_D_SHA="$(f5_drift_copy sha)"
echo "# tampered after publication" >> "$F5_D_SHA/guard-architect-bash.sh"
f5_restore_modes "$F5_D_SHA"
F5_D_MODE="$(f5_drift_copy mode)"
f5_restore_modes "$F5_D_MODE"
chmod 755 "$F5_D_MODE/guard-foreman-bash.sh"
F5_D_GONE="$(f5_drift_copy gone)"
rm -f "$F5_D_GONE/seat-settings.json"
f5_restore_modes "$F5_D_GONE"
F5_D_NOMAN="$(f5_drift_copy noman)"
rm -f "$F5_D_NOMAN/MANIFEST"
f5_restore_modes "$F5_D_NOMAN"
F5_NONE="$WORKDIR/libexec-never-published"

# ---- run / assert helpers -------------------------------------------------

d_code=0
d_out=""
d_err=""
overall_pass=1
assertions=0

run_doctor() {
  # $1 = doctor path, $2 = extra PATH prefix or "-", $3.. = VAR=VALUE for env.
  local doctor="$1" prefix="$2"
  shift 2
  local p="$STUB_BIN:$PATH"
  if [ "$prefix" != "-" ]; then p="$prefix:$p"; fi
  rm -f "$ORCA_CALLS"
  set +e
  # F5 defaults to the OK install, so every check other than F5 is measured
  # in a world where F5 is clean; a case passing its own
  # SENATE_DOCTOR_LIBEXEC_DIR later in "$@" overrides it (env: last wins).
  env HOME="$FAKE_HOME" XDG_STATE_HOME="$STATE_DIR" SENATE_DOCTOR_BASELINE_FILE= PATH="$p" STUB_ORCA_CALLS="$ORCA_CALLS" \
    SENATE_DOCTOR_LIBEXEC_DIR="$F5_OK" "$@" \
    "$doctor" >"$WORKDIR/doctor.out" 2>"$WORKDIR/doctor.err"
  d_code=$?
  set -e
  d_out="$(cat "$WORKDIR/doctor.out")"
  d_err="$(cat "$WORKDIR/doctor.err")"
  return 0
}

verdict_for() {
  # $1 = check id (F1/F2), $2 = pid. "MISSING" when the reporter printed no
  # such row at all -- which must never silently read as a pass.
  printf '%s\n' "$d_out" | awk -v c="$1" -v pid="pid=$2" '
    $1 == c && index($0, " " pid " ") > 0 { print $2; found = 1; exit }
    END { if (!found) print "MISSING" }
  '
  return 0
}

f3_verdict() {
  printf '%s\n' "$d_out" | awk '
    $1 == "F3" && ($2 == "OK" || $2 == "STALE" || $2 == "UNKNOWN") { print $2; found = 1; exit }
    END { if (!found) print "MISSING" }
  '
  return 0
}

f4_verdict() {
  printf '%s\n' "$d_out" | awk '
    $1 == "F4" && ($2 == "OK" || $2 == "ALTERED" || $2 == "NOBASELINE" || $2 == "UNKNOWN") { print $2; found = 1; exit }
    END { if (!found) print "MISSING" }
  '
  return 0
}

f4_row() {
  # F4 carries no pid, so this is row_for's shape without the pid key.
  printf '%s\n' "$d_out" | awk '$1 == "F4" { print; exit }'
  return 0
}

fingerprint_file() {
  # Same shape as fingerprint_state, generalised to any path -- used to
  # prove F4's baseline file is untouched by a default run (property 1).
  if [ -e "$1" ]; then
    printf 'present %s %s\n'       "$(wc -c < "$1" | tr -d ' ')"       "$(md5 -q "$1" 2>/dev/null || md5sum "$1" | awk '{print $1}')"
  else
    printf 'absent\n'
  fi
  return 0
}

d_record_code=0
d_record_out=""
d_record_err=""
run_record_baseline() {
  # $1 = doctor path, $2.. = VAR=VALUE for env. Separate from run_doctor
  # because --record-baseline is a positional argument to the doctor itself,
  # not an env var -- run_doctor has no way to pass one through.
  local doctor="$1"
  shift 1
  set +e
  env HOME="$FAKE_HOME" XDG_STATE_HOME="$STATE_DIR" SENATE_DOCTOR_BASELINE_FILE= PATH="$STUB_BIN:$PATH" STUB_ORCA_CALLS="$ORCA_CALLS" "$@" \
    "$doctor" --record-baseline >"$WORKDIR/record.out" 2>"$WORKDIR/record.err"
  d_record_code=$?
  set -e
  d_record_out="$(cat "$WORKDIR/record.out")"
  # shellcheck disable=SC2034  # kept for a failing case's inspection
  d_record_err="$(cat "$WORKDIR/record.err")"
  return 0
}

row_for() {
  # The whole row, for the containment assertions.
  printf '%s\n' "$d_out" | awk -v c="$1" -v pid="pid=$2" '
    $1 == c && index($0, " " pid " ") > 0 { print; exit }
  '
  return 0
}

report() {
  # $1 = id, $2 = expected, $3 = got, $4 = status, $5 = description
  printf '%-5s %-9s %-9s %-6s  %s\n' "$1" "$2" "$3" "$4" "$5"
  return 0
}

assert_eq() {
  # $1 = id, $2 = expected, $3 = got, $4 = description
  assertions=$(( assertions + 1 ))
  if [ "$2" = "$3" ]; then
    report "$1" "$2" "$3" "OK" "$4"
  else
    report "$1" "$2" "$3" "FAIL" "$4"
    overall_pass=0
    echo "     doctor exit    : $d_code" >&2
    echo "     doctor stderr  : $(printf '%s' "$d_err" | head -c 300 | tr '\n' ' ')" >&2
  fi
  return 0
}

assert_contains() {
  # $1 = id, $2 = haystack, $3 = needle, $4 = description
  assertions=$(( assertions + 1 ))
  case "$2" in
    *"$3"*) report "$1" "contains" "yes" "OK" "$4" ;;
    *)
      report "$1" "contains" "NO" "FAIL" "$4"
      overall_pass=0
      echo "     needle         : $3" >&2
      echo "     haystack       : $(printf '%s' "$2" | head -c 400 | tr '\n' ' ')" >&2
      ;;
  esac
  return 0
}

assert_absent() {
  # $1 = id, $2 = haystack, $3 = needle, $4 = description
  assertions=$(( assertions + 1 ))
  case "$2" in
    *"$3"*)
      report "$1" "absent" "NO" "FAIL" "$4"
      overall_pass=0
      echo "     found          : $3" >&2
      ;;
    *) report "$1" "absent" "yes" "OK" "$4" ;;
  esac
  return 0
}

# ---- the mutation machinery ----------------------------------------------
#
# WHY awk AND NOT sed. Earlier in this feature a mutation control passed
# against an UNMUTATED file: every allow-list entry ends in `"*`, `sed` read
# that `*` as a quantifier, the intended pattern matched nothing, and the
# battery reported success. So the edit here uses awk with STRING EQUALITY on
# the trimmed line -- no pattern language is involved at any point -- and a
# mutant is not trusted until three things hold: awk reports it replaced at
# least one line, the result differs from the original, and the result still
# parses under /bin/bash 3.2. A mutant that does not parse fails for the wrong
# reason and proves nothing.
mutant_err=""
make_mutant() {
  # $1 = output path, $2 = exact trimmed source line, $3 = replacement line.
  local out="$1" want="$2" repl="$3" rc=0
  mutant_err=""
  set +e
  awk -v want="$want" -v repl="$repl" '
    {
      line = $0
      gsub(/^[ \t]+/, "", line)
      gsub(/[ \t]+$/, "", line)
      if (line == want) { print repl; n++; next }
      print
    }
    END { if (n < 1) exit 3 }
  ' "$DOCTOR_SH" > "$out"
  rc=$?
  set -e
  chmod +x "$out"
  if [ "$rc" != 0 ]; then
    mutant_err="the target line was not found, so the mutation is vacuous: [$want]"
    return 1
  fi
  if cmp -s "$DOCTOR_SH" "$out"; then
    mutant_err="the mutant is byte-identical to the original"
    return 1
  fi
  if ! /bin/bash -n "$out" 2>/dev/null; then
    mutant_err="the mutant does not parse under /bin/bash 3.2"
    return 1
  fi
  return 0
}

F1_COMPARE_LINE='if [[ "$mtime" -gt "$start_epoch" ]]; then'
STAT_L_LINE='m="$(LC_ALL=C stat -L -f %m "$path" 2>/dev/null || true)"'

echo "senate-doctor.sh battery. Seats are real processes; ps is the real ps except"
echo "where a broken one is injected deliberately. orca is a stub that refuses"
echo "every call but 'status --json'. HOME -> $FAKE_HOME"
echo
printf '%-5s %-9s %-9s %-6s  %s\n' "id" "expected" "got" "status" "assertion"

# ---------------------------------------------------------------------------
# SCENARIO 1 -- F1 in both directions, F2 stale on the machine default.
# ---------------------------------------------------------------------------
#
# Charter mtimes are set BEFORE the seats start, so a seat's start time is
# unambiguously later than its charter: F1 fresh.
touch -t 202601010000 "$CHARTERS/architect.md" "$CHARTERS/foreman.md"
write_settings_auto

"$STUB_BIN/fake-claude" --agent architect --permission-mode acceptEdits &
PID_A=$!
SEAT_PIDS="$SEAT_PIDS $PID_A"
"$STUB_BIN/fake-claude" --agent foreman --permission-mode acceptEdits &
PID_B=$!
SEAT_PIDS="$SEAT_PIDS $PID_B"
"$STUB_BIN/fake-claude" --agent architect &
PID_C=$!
SEAT_PIDS="$SEAT_PIDS $PID_C"

# Two seconds, deliberately: a start time derived from ps `etime` carries
# about +/-1s of error (one-second resolution, one sampling of `date +%s`), so
# "the charter is newer than the process" must be separated by more than that
# to be a real signal rather than a rounding artefact.
sleep 2

for p in $PID_A $PID_B $PID_C; do
  if ! ps -p "$p" >/dev/null 2>&1; then
    echo "SETUP FAILURE: seat $p did not stay alive; the battery would assert on nothing." >&2
    exit 1
  fi
done

# The stale half: foreman's charter TARGET is edited after its seat started.
touch "$CHARTERS/foreman.md"
# The stat -L trap, armed in both directions (BSD stat defaults to lstat):
#   architect: target OLD, LINK new  -> an lstat reporter says STALE (wrong)
#   foreman:   target NEW, LINK old  -> an lstat reporter says fresh (wrong,
#                                       and in the dangerous direction)
touch -h "$FAKE_HOME/.claude/agents/architect.md"
touch -h -t 202601010000 "$FAKE_HOME/.claude/agents/foreman.md"

# The reporter must not write anything under HOME either. Snapshotted around
# this run specifically, since the battery itself edits the tree between
# scenarios.
home_snapshot() {
  # Hashed rather than returned verbatim: the two snapshots are compared as
  # single values, and a multi-line value in an assertion column makes the
  # report unreadable. `stat -f` (lstat) is right here -- a symlink's own
  # mtime changing would also be a write.
  find "$FAKE_HOME" | sort | while IFS= read -r f; do
    printf '%s %s %s\n' "$f" "$(stat -f '%m' "$f" 2>/dev/null || echo -)" \
      "$(stat -f '%z' "$f" 2>/dev/null || echo -)"
  done | (md5 -q 2>/dev/null || md5sum | awk '{print $1}')
  return 0
}
HOME_BEFORE="$(home_snapshot)"

run_doctor "$DOCTOR_RUN" "-"
HOME_AFTER="$(home_snapshot)"

S1_A="$(verdict_for F1 "$PID_A")"
S1_B="$(verdict_for F1 "$PID_B")"
S1_C="$(verdict_for F1 "$PID_C")"
S1_A_F2="$(verdict_for F2 "$PID_A")"
S1_C_F2="$(verdict_for F2 "$PID_C")"

assert_eq "1a" "OK"    "$S1_A"    "F1 FRESH: seat A started after its charter's mtime (and the newer SYMLINK mtime must not fool it)"
assert_eq "1b" "STALE" "$S1_B"    "F1 STALE: seat B's charter target was edited after B started (and the older SYMLINK mtime must not hide it)"
assert_eq "1c" "OK"    "$S1_C"    "F1 FRESH: a second seat on the same charter agrees with the first"
assert_eq "1d" "OK"    "$S1_A_F2" "F2 OK: seat A carries an explicit --permission-mode acceptEdits"
assert_eq "1e" "STALE" "$S1_C_F2" "F2 STALE: seat C has no --permission-mode, and the machine default read from disk is auto"
assert_eq "1f" "1"     "$d_code"  "exit 1 when staleness is found (a signal to a human; it blocks nothing)"
assert_contains "1g" "$(row_for F1 "$PID_A")" "resolved=$CHARTERS/architect.md" \
  "F1 prints the path it compared, resolved through the D6 symlink (1f criterion 1)"
assert_contains "1h" "$(row_for F1 "$PID_A")" "charter=$FAKE_HOME/.claude/agents/architect.md" \
  "F1 prints the installed path as well, so the two can be told apart by eye"
assert_contains "1i" "$(row_for F2 "$PID_C")" "default=auto" \
  "F2 names the machine default it applied"
assert_contains "1j" "$d_out" "source=$FAKE_HOME/.claude/settings.json" \
  "F2's default is attributed to the file it was read from, not assumed (1f criterion 3)"
assert_eq "1k" "$HOME_BEFORE" "$HOME_AFTER" \
  "the reporter wrote nothing under HOME: same files, same mtimes, same sizes"
assert_eq "1l" "status --json" "$(sort -u "$ORCA_CALLS" | tr -d '\n')" \
  "the only Orca call made was 'status --json' (the stub refuses anything else)"

# ---------------------------------------------------------------------------
# SCENARIO 2 -- everything clean, exit 0. The other direction of the whole
# instrument: a reporter that always finds something is ignored within a day.
# ---------------------------------------------------------------------------
#
# Only two things change: foreman's charter goes back to being older than its
# seat, and the machine default on disk stops being `auto`. Seat C is the SAME
# flagless process as in scenario 1 -- so 2c below is F2's other direction on
# an unchanged seat, which is only possible because the default is read from
# disk at run time.
touch -t 202601010000 "$CHARTERS/foreman.md"
touch -h -t 202601010000 "$FAKE_HOME/.claude/agents/architect.md"
write_settings_no_auto

# A third thing now has to be true for exit 0 to be reachable at all: F4 is
# part of every default run, so this "everything clean" world needs a
# recorded baseline that matches the settings.json fixture above -- recorded
# at the DEFAULT (unoverridden) $BASELINE_FILE path, i.e. under FAKE_HOME,
# via the explicit action itself. Not a shortcut around property 1: this is
# the human step the brief describes, done once, by the harness, so the rest
# of scenario 2 can test F1/F2/F3's clean direction without F4 noise.
run_record_baseline "$DOCTOR_RUN"
if [ "$d_record_code" != "0" ]; then
  echo "SETUP FAILURE: could not record scenario 2's F4 baseline." >&2
  exit 1
fi

run_doctor "$DOCTOR_RUN" "-"

S2_A="$(verdict_for F1 "$PID_A")"
S2_B="$(verdict_for F1 "$PID_B")"
S2_C_F2="$(verdict_for F2 "$PID_C")"
S2_F3="$(f3_verdict)"

# A genuinely stale seat that this battery did not start would make the
# machine-wide exit-0 assertion below fail. That is reported as a SETUP
# failure naming the pid rather than silently skipped: a skip that fires
# whenever the machine is dirty is how a both-directions battery quietly
# becomes a one-direction battery.
foreign_stale="$(printf '%s\n' "$d_out" | awk -v a="$PID_A" -v b="$PID_B" -v c="$PID_C" '
  ($1 == "F1" || $1 == "F2") && $2 != "OK" {
    pid = $3
    sub(/^pid=/, "", pid)
    if (pid != a && pid != b && pid != c) { print $0 }
  }
')"
if [ -n "$foreign_stale" ]; then
  echo "SETUP FAILURE: a guarded seat this battery did not start is genuinely stale, so the" >&2
  echo "exit-0 direction cannot be asserted machine-wide. This is a real finding about the" >&2
  echo "machine, not a battery defect -- restart or close the seat and re-run:" >&2
  printf '%s\n' "$foreign_stale" >&2
  exit 1
fi

assert_eq "2a" "OK" "$S2_A"    "F1 still fresh for seat A once nothing has been edited"
assert_eq "2b" "OK" "$S2_B"    "F1 FRESH for the seat that was STALE a moment ago -- the same seat, one charter mtime apart"
assert_eq "2c" "OK" "$S2_C_F2" "F2 OK for the SAME flagless seat once the machine default on disk is no longer auto"
assert_eq "2d" "OK" "$S2_F3"   "F3 clean when the stub reports the version and update block TSD 3.1 recorded"
assert_eq "2e" "0"  "$d_code"  "exit 0 when every check is clean"
assert_contains "2f" "$d_out" "VERDICT CLEAN" "the clean verdict is stated, not merely implied by an exit code"
assert_absent  "2g" "$d_out" " STALE " "no row reports staleness in the clean world"
assert_contains "2h" "$(row_for F2 "$PID_C")" "default=unconfigured" \
  "F2 reports an absent autoMode block as 'unconfigured' rather than guessing auto's converse"

# ---------------------------------------------------------------------------
# SCENARIO 3 -- F3, both of the conditions §4.11.2 asks for.
# ---------------------------------------------------------------------------
run_doctor "$DOCTOR_RUN" "-" STUB_APP_VERSION=1.4.217
assert_eq "3a" "STALE" "$(f3_verdict)" "F3 STALE on a version difference (live 1.4.217 vs TSD 3.1's 1.4.216)"
assert_contains "3b" "$d_out" "version-drift" "F3 names the condition it found"
assert_eq "3c" "1" "$d_code" "a version difference alone is enough to exit 1"

run_doctor "$DOCTOR_RUN" "-" STUB_UPDATE_REASON=update-pending
assert_eq "3d" "STALE" "$(f3_verdict)" "F3 STALE when the remote-update block changes from the recorded values"
assert_contains "3e" "$d_out" "update-support-block-changed" "F3 names that condition too"
assert_contains "3f" "$d_out" "exposes no pending-update field" \
  "F3 states plainly that this JSON carries no pending-update field, rather than implying it checked for one"

# ---------------------------------------------------------------------------
# SCENARIO 4 -- the dangerous direction: a broken `ps` must never read as a
# clean machine. §4.11.4's first row is the one that dictated the design.
# ---------------------------------------------------------------------------
run_doctor "$DOCTOR_RUN" "$PS_STUB_BROKEN"
assert_eq "4a" "2" "$d_code" "a ps whose format is not understood exits 2 at the canary, before any seat is reported"
assert_absent "4b" "$d_out" "VERDICT CLEAN" "a broken ps does not produce a clean report"
assert_contains "4c" "$d_err" "INSTRUMENT FAILURE" "the failure names itself as an instrument failure"

run_doctor "$DOCTOR_RUN" "$PS_STUB_CANARY_OK"
assert_eq "4d" "2" "$d_code" "a valid canary with an unparseable per-seat etime also exits 2, not 0"
assert_absent "4e" "$d_out" "VERDICT CLEAN" "an unparseable etime is never reported as a freshly started (fresh) seat"

# ---------------------------------------------------------------------------
# SCENARIO 5 -- THE MUTATION CONTROLS. Each mutant must flip a specific
# assertion above; a mutant that changes nothing observable means the
# assertion was never load-bearing.
# ---------------------------------------------------------------------------
#
# The world is restored to scenario 1's (foreman stale, architect fresh) so
# both directions are live at once and a single run can show a mutant losing
# one of them.
touch -t 202601010000 "$CHARTERS/architect.md"
touch "$CHARTERS/foreman.md"
write_settings_auto

M_FRESH="$F5DC/doctor-always-fresh.sh"
m_status="OK"
if ! make_mutant "$M_FRESH" "$F1_COMPARE_LINE" '  if false; then'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M_FRESH" "-"
  # The always-fresh mutant is the exact failure §4.11.4 warns about: a
  # reporter indistinguishable from a clean machine.
  if [ "$(verdict_for F1 "$PID_B")" = "STALE" ]; then
    m_status="VACUOUS(the always-fresh mutant still reported the stale seat)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "5a" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: an ALWAYS-FRESH F1 loses assertion 1b (so 1b can go red)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

M_STALE="$F5DC/doctor-always-stale.sh"
m_status="OK"
if ! make_mutant "$M_STALE" "$F1_COMPARE_LINE" '  if true; then'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M_STALE" "-"
  if [ "$(verdict_for F1 "$PID_A")" = "OK" ]; then
    m_status="VACUOUS(the always-stale mutant still reported the fresh seat as fresh)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "5b" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: an ALWAYS-STALE F1 loses assertion 1a (so 1a can go red)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

M_LSTAT="$F5DC/doctor-lstat.sh"
m_status="OK"
if ! make_mutant "$M_LSTAT" "$STAT_L_LINE" '  m="$(LC_ALL=C stat -f %m "$path" 2>/dev/null || true)"'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M_LSTAT" "-"
  # Dropping -L reads the SYMLINK's mtime instead of the charter's. Under the
  # link/target mtimes set above that inverts BOTH verdicts, which is why the
  # trap was armed in both directions rather than one.
  if [ "$(verdict_for F1 "$PID_B")" = "STALE" ] && [ "$(verdict_for F1 "$PID_A")" = "OK" ]; then
    m_status="VACUOUS(dropping stat -L changed neither verdict; the D6 symlink dimension is untested)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "5c" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: reading the SYMLINK's mtime instead of the charter's (stat without -L) flips a verdict"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# ---------------------------------------------------------------------------
# SCENARIO 6 -- F4, the settings.json baseline. Property 1 (re-baselining is
# never automatic) is the brief's most important requirement; property 2 (no
# baseline never reads clean) is the second. Both are exercised directly,
# against fixtures only -- $F4_BASELINE lives under $WORKDIR, never under
# $FAKE_HOME/.claude and never at the real machine's baseline path.
# ---------------------------------------------------------------------------
F4_BASELINE="$WORKDIR/f4-baseline.sha256"

# settings.json is reused from the F2 fixtures: write_settings_auto leaves it
# holding a populated autoMode block. Its exact content does not matter to
# F4 -- only that it is stable across 6a-6c so a real digest exists to record.
write_settings_auto

# 6a/6b/6c -- no baseline recorded yet must never read as clear (property 2),
# and the default run must not create one either (property 1).
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_BASELINE"
assert_eq "6a" "NOBASELINE" "$(f4_verdict)" \
  "F4 NOBASELINE, not OK, before any baseline has ever been recorded (property 2)"
assert_eq "6b" "1" "$d_code" \
  "an unrecorded F4 baseline is, alone, enough to exit 1 -- 'cannot answer' is never 'clean'"
assert_eq "6c" "absent" "$(fingerprint_file "$F4_BASELINE")" \
  "the default (no-flag) run creates no baseline file even though none exists yet (property 1)"

# 6d-6g -- the explicit --record-baseline action.
run_record_baseline "$DOCTOR_RUN" SENATE_DOCTOR_BASELINE_FILE="$F4_BASELINE"
assert_eq "6d" "0" "$d_record_code" "--record-baseline exits 0 when settings.json exists"
assert_contains "6e" "$d_record_out" "REPLACING the F4 baseline" \
  "--record-baseline states loudly that it is REPLACING a baseline, not silently writing one"
assert_contains "6f" "$d_record_out" "old: (none recorded yet)" \
  "--record-baseline names what it is replacing, even when that is 'nothing yet'"
assert_eq "6g" "present" "$(fingerprint_file "$F4_BASELINE" | awk '{print $1}')" \
  "--record-baseline actually wrote the baseline file"

# 6h -- a freshly recorded baseline reads OK against the unchanged file.
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_BASELINE"
assert_eq "6h" "OK" "$(f4_verdict)" \
  "F4 OK immediately after recording a baseline against unchanged settings.json"

# 6i-6k -- settings.json is edited (the hazard F4 exists for). A DEFAULT run
# must notice it AND must not launder it by rewriting the baseline.
F4_BASELINE_BEFORE_DIVERGENT_RUN="$(fingerprint_file "$F4_BASELINE")"
write_settings_no_auto
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_BASELINE"
F4_BASELINE_AFTER_DIVERGENT_RUN="$(fingerprint_file "$F4_BASELINE")"
assert_eq "6i" "ALTERED" "$(f4_verdict)" \
  "F4 ALTERED once settings.json diverges from the recorded baseline"
assert_eq "6j" "1" "$d_code" "an F4 divergence alone is enough to exit 1"
assert_eq "6k" "$F4_BASELINE_BEFORE_DIVERGENT_RUN" "$F4_BASELINE_AFTER_DIVERGENT_RUN" \
  "a default run over a live divergence did NOT rewrite the baseline (property 1's central guarantee)"

# 6l/6m -- settings.json removed entirely after a baseline was recorded: a
# divergence, not silence.
rm -f "$FAKE_HOME/.claude/settings.json"
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_BASELINE"
assert_eq "6l" "ALTERED" "$(f4_verdict)" \
  "F4 ALTERED when settings.json has been removed since the baseline was recorded"
assert_contains "6m" "$(f4_row)" "settings.json-removed-since-baseline-was-recorded" \
  "F4 names the removal explicitly rather than leaving it to be inferred"

# 6n/6o -- neither settings.json nor a baseline exist: still not clear.
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$WORKDIR/f4-baseline-never-recorded.sha256"
assert_eq "6n" "NOBASELINE" "$(f4_verdict)" \
  "F4 NOBASELINE (not OK) when neither settings.json nor a baseline exist"
assert_eq "6o" "1" "$d_code" "the fully virgin F4 state (no file, no baseline) exits 1, not 0"

# ---------------------------------------------------------------------------
# SCENARIO 7 -- F4's mutation controls (house rule, per the brief). Each
# mutant must lose a NAMED assertion above and must still parse.
# ---------------------------------------------------------------------------
F4_COMPARE_LINE='if [[ "$cur_digest" == "$baseline_digest" ]]; then'
F4_ALTERED_MARK_LINE='STALE_FOUND=1 # F4-ALTERED'
F4_NOBASELINE_MARK_LINE='STALE_FOUND=1 # F4-NOBASELINE'

F4_MUTANT_BASELINE="$WORKDIR/f4-mutant-baseline.sha256"
write_settings_auto
run_record_baseline "$DOCTOR_RUN" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
if [ "$d_record_code" != "0" ]; then
  echo "SETUP FAILURE: could not record the F4 mutant-control baseline." >&2
  exit 1
fi

# World A: settings.json diverges from $F4_MUTANT_BASELINE (real doctor: ALTERED).
write_settings_no_auto
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
if [ "$(f4_verdict)" != "ALTERED" ]; then
  echo "SETUP FAILURE: expected the real doctor to report F4 ALTERED in this fixture; got $(f4_verdict)." >&2
  exit 1
fi

# 7a -- mutant: F4 always reports OK.
M4_ALWAYS_OK="$F5DC/doctor-f4-always-ok.sh"
m_status="OK"
if ! make_mutant "$M4_ALWAYS_OK" "$F4_COMPARE_LINE" '  if true; then'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M4_ALWAYS_OK" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
  if [ "$(f4_verdict)" != "OK" ]; then
    m_status="VACUOUS(the always-OK mutant did not read OK on this divergent fixture)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "7a" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: an ALWAYS-OK F4 loses assertion 6i (a real divergence must read ALTERED)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# World B: settings.json matches $F4_MUTANT_BASELINE again (real doctor: OK).
write_settings_auto
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
if [ "$(f4_verdict)" != "OK" ]; then
  echo "SETUP FAILURE: expected the real doctor to report F4 OK once settings.json matches the recorded baseline again; got $(f4_verdict)." >&2
  exit 1
fi

# 7b -- mutant: F4 always reports ALTERED.
M4_ALWAYS_ALTERED="$F5DC/doctor-f4-always-altered.sh"
m_status="OK"
if ! make_mutant "$M4_ALWAYS_ALTERED" "$F4_COMPARE_LINE" '  if false; then'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M4_ALWAYS_ALTERED" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
  if [ "$(f4_verdict)" != "ALTERED" ]; then
    m_status="VACUOUS(the always-ALTERED mutant did not read ALTERED on this matching fixture)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "7b" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: an ALWAYS-ALTERED F4 loses assertion 6h (a real match must read OK)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# World A again: settings.json diverges, for the silent-re-baseline mutant.
write_settings_no_auto
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
if [ "$(f4_verdict)" != "ALTERED" ]; then
  echo "SETUP FAILURE: expected the real doctor to report F4 ALTERED before the re-baseline mutant control; got $(f4_verdict)." >&2
  exit 1
fi

# 7c -- mutant: F4 silently re-baselines on divergence -- the exact laundering
# property 1 forbids. Two things must both be true for this to count: the
# mutant's OWN default run rewrites the baseline (losing 6k's guarantee), and
# a SECOND run against the SAME still-diverged settings.json now reads OK --
# the divergence has been laundered away.
F4_REBASELINE_REPL="STALE_FOUND=1; printf 'sha256=%s\n' \"\$cur_digest\" > \"\$BASELINE_FILE\" # F4-ALTERED"
M4_REBASELINE="$F5DC/doctor-f4-silent-rebaseline.sh"
m_status="OK"
if ! make_mutant "$M4_REBASELINE" "$F4_ALTERED_MARK_LINE" "$F4_REBASELINE_REPL"; then
  m_status="SETUP($mutant_err)"
else
  F4_MUTANT_BASELINE_BEFORE="$(fingerprint_file "$F4_MUTANT_BASELINE")"
  run_doctor "$M4_REBASELINE" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
  F4_MUTANT_BASELINE_AFTER="$(fingerprint_file "$F4_MUTANT_BASELINE")"
  if [ "$F4_MUTANT_BASELINE_BEFORE" = "$F4_MUTANT_BASELINE_AFTER" ]; then
    m_status="VACUOUS(the silently-re-baselining mutant did not actually change $F4_MUTANT_BASELINE)"
  else
    run_doctor "$M4_REBASELINE" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_MUTANT_BASELINE"
    if [ "$(f4_verdict)" != "OK" ]; then
      m_status="VACUOUS(the baseline changed but the still-diverged settings.json was not laundered into a false OK)"
    fi
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "7c" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: F4 silently re-baselining on divergence loses assertion 6k, and launders the divergence into a false OK on the next run"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# 7d needs a world where F1/F2/F3 are ALL clean, so that exit 0 (once F4's
# STALE_FOUND is neutered) can only be coming from F4 -- otherwise foreman's
# charter, left STALE since scenario 5, would mask the mutant's effect on
# the exit code and make this assertion pass or fail for the wrong reason.
touch -t 202601010000 "$CHARTERS/architect.md" "$CHARTERS/foreman.md"
F4_7D_BASELINE="$WORKDIR/f4-baseline-still-never-recorded.sha256"
run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_7D_BASELINE"
if [ "$(f4_verdict)" != "NOBASELINE" ]    || [ "$(verdict_for F1 "$PID_A")" != "OK" ] || [ "$(verdict_for F1 "$PID_B")" != "OK" ]    || [ "$(verdict_for F2 "$PID_C")" != "OK" ]; then
  echo "SETUP FAILURE: expected F1/F2/F3 all clean with only F4 unresolved ahead of the 7d" >&2
  echo "mutant control; got F4=$(f4_verdict) F1_A=$(verdict_for F1 "$PID_A") F1_B=$(verdict_for F1 "$PID_B") F2_C=$(verdict_for F2 "$PID_C")." >&2
  exit 1
fi

# 7d -- mutant: a missing baseline reports clear (exit 0).
M4_MISSING_CLEAR="$F5DC/doctor-f4-missing-reads-clear.sh"
m_status="OK"
if ! make_mutant "$M4_MISSING_CLEAR" "$F4_NOBASELINE_MARK_LINE" ': # F4-NOBASELINE (mutant no-op)'; then
  m_status="SETUP($mutant_err)"
else
  run_doctor "$M4_MISSING_CLEAR" "-" SENATE_DOCTOR_BASELINE_FILE="$F4_7D_BASELINE"
  if [ "$d_code" = "1" ]; then
    m_status="VACUOUS(the mutant still exited 1 with no baseline recorded)"
  fi
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "7d" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: a missing F4 baseline reading exit 0 (clear) loses assertion 6b"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# ---------------------------------------------------------------------------
# SCENARIO 8 -- F5, the guard in force (D30, TSD 2.40.1 C18 F5). Every state
# against a published core that the real senate-arm.sh wrote (--prefix) from
# the fixture checkout, compared against that checkout's origin/main (C2).
# ---------------------------------------------------------------------------
f5_verdict() {
  printf '%s\n' "$d_out" | awk '
    $1 == "F5" && ($2 == "OK" || $2 == "UNPUBLISHED" || $2 == "BEHIND" || $2 == "DRIFTED" || $2 == "UNKNOWN") { print $2; found = 1; exit }
    END { if (!found) print "MISSING" }
  '
  return 0
}
f5_line() { printf '%s\n' "$d_out" | awk '$1 == "F5" { print; exit }'; return 0; }

# The world is made clean for F1-F4 first, so each F5 verdict alone decides
# the exit code: charters older than every seat, and a matching F4 baseline.
touch -t 202601010000 "$CHARTERS/architect.md" "$CHARTERS/foreman.md"
write_settings_no_auto
F5_F4_BASELINE="$WORKDIR/f5-f4-baseline.sha256"
run_record_baseline "$DOCTOR_RUN" SENATE_DOCTOR_BASELINE_FILE="$F5_F4_BASELINE"
[ "$d_record_code" = 0 ] || { echo "SETUP FAILURE: could not record scenario 8's F4 baseline." >&2; exit 1; }
f5_run() {
  # f5_run <libexec dir> [VAR=VALUE...]
  local dir="$1"; shift
  run_doctor "$DOCTOR_RUN" "-" SENATE_DOCTOR_BASELINE_FILE="$F5_F4_BASELINE" SENATE_DOCTOR_LIBEXEC_DIR="$dir" "$@"
  return 0
}

assert_eq "8x" "same" "$(cmp -s "$DOCTOR_SH" "$DOCTOR_RUN" && echo same || echo differs)" \
  "the doctor run inside the F5 fixture is byte-identical to deploy/claude/senate-doctor.sh"
f5_names() { awk -F'|' -v v="$2" '$0 ~ "^" v "=\"" { sub("^" v "=\"", ""); on = 1 } on { print $1 "|" $2 "|" $3 } on && /"$/ { exit }' "$1" | tr -d '"'; return 0; }
F5_ARM_LIST="$(f5_names "$REPO_DIR/deploy/claude/senate-arm.sh" FILES)"
F5_DOC_LIST="$(f5_names "$DOCTOR_SH" F5_FILES)"
assert_eq "8y" "10 same" "$(printf '%s\n' "$F5_DOC_LIST" | grep -c '|') $([ "$F5_ARM_LIST" = "$F5_DOC_LIST" ] && echo same || echo differs)" \
  "F5's file list (10 entries, name|source|mode) equals senate-arm.sh's FILES exactly"

f5_run "$F5_OK"
assert_eq "8a" "OK" "$(f5_verdict)" "F5 OK: published from origin/main's own commit, intact, root-equivalent owner, C17 modes"
assert_eq "8b" "0" "$d_code" "  ...and a clean F5 leaves the whole report clean (exit 0)"
assert_contains "8c" "$(f5_line)" "manifest_commit=$F5_C2 origin_main=$F5_C2" "F5 prints both the published commit and the origin/main it compared against"
assert_contains "8d" "$d_out" "f5_owner=uid:$(/usr/bin/id -u)/gid:$(/usr/bin/id -g) source=test-seam" \
  "under the seam, PROVENANCE says the owner expectation moved to the caller"

f5_run "$F5_NONE"
assert_eq "8e" "UNPUBLISHED" "$(f5_verdict)" "F5 UNPUBLISHED: nothing installed at the libexec root"
assert_eq "8f" "1" "$d_code" "  ...and UNPUBLISHED alone exits 1"
mkdir -p "$WORKDIR/libexec-empty"
f5_run "$WORKDIR/libexec-empty"
assert_eq "8g" "UNPUBLISHED" "$(f5_verdict)" "F5 UNPUBLISHED: the directory exists but holds nothing senate-arm.sh writes"

f5_run "$F5_BEHIND"
assert_eq "8h" "BEHIND" "$(f5_verdict)" "F5 BEHIND: published from C1, an ancestor of origin/main, whose foreman write guard differs"
assert_contains "8i" "$(f5_line)" "differs-from-origin/main=guard-foreman-write.sh-" "F5 BEHIND names exactly the file that differs"
assert_contains "8z" "$(f5_line)" "sudo /usr/local/libexec/senate/senate-arm.sh --commit" "F5 BEHIND names the real, published-form remediation command (C17)"
assert_eq "8j" "1" "$d_code" "  ...and BEHIND alone exits 1"

f5_run "$F5_D_SHA"
assert_eq "8k" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: an installed file's sha256 no longer equals its MANIFEST entry"
assert_contains "8l" "$(f5_line)" "guard-architect-bash.sh:sha256-differs-from-MANIFEST" "  ...naming the file and the reason"
f5_run "$F5_D_MODE"
assert_eq "8m" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: a guard's mode is 0755, not 0555"
assert_contains "8n" "$(f5_line)" "guard-foreman-bash.sh:mode-755" "  ...naming the file and the mode"
f5_run "$F5_D_GONE"
assert_eq "8o" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: a published file is missing"
f5_run "$F5_D_NOMAN"
assert_eq "8p" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED (not UNPUBLISHED): published files with no MANIFEST"
f5_run "$F5_OFFPUB"
assert_eq "8q" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: the MANIFEST commit is not an ancestor of origin/main"
g -C "$FX5" update-ref -d refs/remotes/origin/main
f5_run "$F5_OK"
g -C "$FX5" update-ref refs/remotes/origin/main "$F5_C2"
assert_eq "8r" "UNKNOWN" "$(f5_verdict)" "F5 UNKNOWN (never OK): origin/main cannot be read in the checkout"
assert_eq "8s" "1" "$d_code" "  ...and UNKNOWN alone exits 1"

# Owner drift cannot be built without root (the seam expects the caller, and
# no fixture can be owned by anyone else), so it is covered by the same
# comparison line as the mode drift above and by this structural pin: the
# production expectation is uid 0 / gid 0.
assert_eq "8t" "0 0" "$(sed -n -e 's/^  F5_EXPECT_UID=\([0-9]*\)$/\1/p' -e 's/^  F5_EXPECT_GID=\([0-9]*\)$/\1/p' "$DOCTOR_SH" | tr '\n' ' ' | sed 's/ $//')" \
  "structural: without the seam F5 expects root:wheel (uid 0, gid 0)"

# F5 mutation controls: each mutant must lose a named assertion above.
F5_BEHIND_LINE='if [[ ! "$main_digest" =~ ^[0-9a-f]{64}$ || "$have" != "$main_digest" ]]; then'
F5_SHA_LINE='elif [[ "$have" != "$want" ]]; then'
F5_UNPUB_LINE='STALE_FOUND=1 # F5-UNPUBLISHED'
f5_mutant_case() {
  # f5_mutant_case <id> <line> <replacement> <libexec> <verdict it must NOT be> <description>
  local id="$1" line="$2" repl="$3" dir="$4" real="$5" desc="$6" m="$F5DC/doctor-f5-$1.sh"
  m_status="OK"
  if ! make_mutant "$m" "$line" "$repl"; then
    m_status="SETUP($mutant_err)"
  else
    run_doctor "$m" "-" SENATE_DOCTOR_BASELINE_FILE="$F5_F4_BASELINE" SENATE_DOCTOR_LIBEXEC_DIR="$dir"
    case "$real" in
      exit1) [ "$d_code" != 1 ] || m_status="VACUOUS(the mutant still exited 1)" ;;
      *) [ "$(f5_verdict)" != "$real" ] || m_status="VACUOUS(the mutant still reported $real)" ;;
    esac
  fi
  assertions=$(( assertions + 1 ))
  if [ "$m_status" != "OK" ]; then overall_pass=0; fi
  report "$id" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
    "$([ "$m_status" = OK ] && echo OK || echo FAIL)" "$desc"
  if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi
  return 0
}
f5_mutant_case 8u "$F5_BEHIND_LINE" '    if false; then' "$F5_BEHIND" BEHIND \
  "mutation control: F5 never comparing against origin/main loses assertion 8h (BEHIND reads OK)"
f5_mutant_case 8v "$F5_SHA_LINE" '    elif false; then' "$F5_D_SHA" DRIFTED \
  "mutation control: F5 not checking digests against the MANIFEST loses assertion 8k (a tampered guard reads clean)"
f5_mutant_case 8w "$F5_UNPUB_LINE" ': # F5-UNPUBLISHED (mutant no-op)' "$F5_NONE" exit1 \
  "mutation control: an UNPUBLISHED core that does not count as stale loses assertion 8f (exit 0 with nothing published)"

# ---------------------------------------------------------------------------
# SCENARIO 9 -- F5's charter half (1h.8, TSD 2.40.1 C18 F5): each charter's
# three hook commands against C2''s fixed text, one F5-CHARTER row per seat,
# over the charter ~/.claude/agents/<seat>.md resolves to (D30 review B F16):
# here $CHARTERS/<seat>.md, the fake home's link targets. Every damage is made
# there and restored from a pristine copy straight after, each time re-touched
# to its old mtime so F1 stays clean; the published core stays the OK one, so
# the F5-CHARTER verdict alone decides the exit code.
# ---------------------------------------------------------------------------
f5c_verdict() {
  # f5c_verdict <seat>: the F5-CHARTER verdict for one seat, or MISSING.
  printf '%s\n' "$d_out" | awk -v s="seat=$1" '
    $1 == "F5-CHARTER" && $3 == s && ($2 == "OK" || $2 == "DRIFTED" || $2 == "UNKNOWN") { print $2; found = 1; exit }
    END { if (!found) print "MISSING" }
  '
  return 0
}
f5c_line() { printf '%s\n' "$d_out" | awk -v s="seat=$1" '$1 == "F5-CHARTER" && $3 == s { print; exit }'; return 0; }
F5C_PRISTINE="$WORKDIR/f5c-pristine"
mkdir -p "$F5C_PRISTINE"
cp "$CHARTERS/architect.md" "$CHARTERS/foreman.md" "$F5C_PRISTINE/"
f5c_restore() {
  cp "$F5C_PRISTINE/architect.md" "$F5C_PRISTINE/foreman.md" "$CHARTERS/"
  touch -t 202601010000 "$CHARTERS/architect.md" "$CHARTERS/foreman.md"
  cp "$F5C_PRISTINE/architect.md" "$F5C_PRISTINE/foreman.md" "$FX5/agents/"
  return 0
}
f5c_damage() {
  # f5c_damage <seat> <python3 expression over s, the charter text> [file]:
  # rewrite the installed charter (or the given file), keeping its old mtime;
  # SETUP FAILURE if the text did not change.
  local f="${3:-$CHARTERS/$1.md}"
  if ! /usr/bin/python3 -c '
import sys
p, expr = sys.argv[1], sys.argv[2]
s = open(p, encoding="utf-8").read()
t = eval(expr)
if t == s:
    sys.exit(3)
open(p, "w", encoding="utf-8").write(t)
' "$f" "$2"; then
    echo "SETUP FAILURE: scenario 9 damage to $f did not change it." >&2
    exit 1
  fi
  touch -t 202601010000 "$f"
  return 0
}
F5C_ARCH_BASH_LINE="$(grep -F 'command: "[ -s /usr/local/libexec/senate/guard-architect-bash.sh ]' "$F5C_PRISTINE/architect.md" || true)"
F5C_FORE_AGENT_LINE="$(grep -F 'command: "[ -s /usr/local/libexec/senate/guard-foreman-agent.sh ]' "$F5C_PRISTINE/foreman.md" || true)"
if [ -z "$F5C_ARCH_BASH_LINE" ] || [ -z "$F5C_FORE_AGENT_LINE" ]; then
  echo "SETUP FAILURE: scenario 9 could not find the C2' lines it damages in the real charters." >&2
  exit 1
fi
export F5C_ARCH_BASH_LINE F5C_FORE_AGENT_LINE

f5_run "$F5_OK"
assert_eq "9a" "OK OK" "$(f5c_verdict architect) $(f5c_verdict foreman)" "F5-CHARTER OK for both seats: every hook command in the real charters equals C2'"
assert_contains "9b" "$(f5c_line architect)" "charter=$(cd -P "$CHARTERS" && pwd -P)/architect.md" "  ...naming the charter ~/.claude/agents/architect.md RESOLVES to (its physical path), not the doctor's checkout"
assert_eq "9c" "0" "$d_code" "  ...and clean charters leave the whole report clean (exit 0)"

# Substitute a fixture denial command to exercise charter drift reporting.
f5c_damage architect 's.replace(__import__("os").environ["F5C_ARCH_BASH_LINE"], "          command: \"exit 2\"")'
f5_run "$F5_OK"
f5c_restore
assert_eq "9d" "DRIFTED OK" "$(f5c_verdict architect) $(f5c_verdict foreman)" "F5-CHARTER DRIFTED: architect's Bash hook command differs; foreman unaffected"
assert_contains "9e" "$(f5c_line architect)" "note=bash:command-differs-from-C2prime" "  ...naming the matcher that drifted"
assert_eq "9f" "1" "$d_code" "  ...and a DRIFTED charter alone exits 1"

# The same one-liner as a block scalar: the text matches, the bytes do not
# (a | scalar ends in a newline), and a | body is what C2' forbids.
f5c_damage foreman 's.replace((v := __import__("os").environ["F5C_FORE_AGENT_LINE"]), "          command: |\n            " + v.strip()[len("command: \""):-1])'
f5_run "$F5_OK"
f5c_restore
assert_eq "9g" "OK DRIFTED" "$(f5c_verdict architect) $(f5c_verdict foreman)" "F5-CHARTER DRIFTED: foreman's Agent hook as a 'command: |' block scalar holding the same one-liner"

# An S that names the other seat's script.
f5c_damage architect 's.replace("; /usr/local/libexec/senate/guard-architect-write.sh || exit 2", "; /usr/local/libexec/senate/guard-foreman-write.sh || exit 2")'
f5_run "$F5_OK"
f5c_restore
assert_contains "9h" "$(f5c_line architect)" "DRIFTED seat=architect" "F5-CHARTER DRIFTED: architect's Write hook execs foreman's guard"
assert_contains "9i" "$(f5c_line architect)" "note=write:command-differs-from-C2prime" "  ...naming the matcher that drifted"

# Substitute a denial for the Agent hook's guard invocation.
f5c_damage architect 's.replace("; /usr/local/libexec/senate/guard-architect-agent.sh || exit 2", "; exit 2")'
f5_run "$F5_OK"
f5c_restore
assert_contains "9o" "$(f5c_line architect)" "note=agent:command-differs-from-C2prime" "F5-CHARTER DRIFTED: architect's Agent hook command differs"

# A matcher dropped from the hooks: block.
f5c_damage foreman 's.replace("    - matcher: \"Agent\"\n", "    - matcher: \"Task\"\n")'
f5_run "$F5_OK"
f5c_restore
assert_eq "9j" "DRIFTED" "$(f5c_verdict foreman)" "F5-CHARTER DRIFTED: the PreToolUse matchers are not exactly Edit|Write|NotebookEdit, Agent, Bash"

# No charter at all: never clean. The installed link now dangles.
mv "$CHARTERS/foreman.md" "$WORKDIR/f5c-foreman-aside.md"
f5_run "$F5_OK"
mv "$WORKDIR/f5c-foreman-aside.md" "$CHARTERS/foreman.md"
assert_eq "9k" "OK UNKNOWN" "$(f5c_verdict architect) $(f5c_verdict foreman)" "F5-CHARTER UNKNOWN (never OK) when ~/.claude/agents/foreman.md does not resolve to a file"
assert_eq "9l" "1" "$d_code" "  ...and UNKNOWN alone exits 1"

# F16: the doctor's OWN checkout's charter damaged, the installed one intact.
# The seat loads the installed one, so this reads OK.
f5c_damage architect 's.replace(__import__("os").environ["F5C_ARCH_BASH_LINE"], "          command: \"exit 2\"")' "$FX5/agents/architect.md"
f5_run "$F5_OK"
f5c_restore
assert_eq "9p" "OK OK" "$(f5c_verdict architect) $(f5c_verdict foreman)" "F5-CHARTER reads what the seat loads: the doctor checkout's charter broken, the installed one intact, reads OK (F16)"

f5_run "$F5_OK"
assert_eq "9m" "OK OK" "$(f5c_verdict architect) $(f5c_verdict foreman)" "every scenario 9 damage was restored: both charters read OK again"

# Mutation control: the byte comparison replaced by an unconditional match.
F5C_COMPARE_LINE='puts(h[0]["command"].b == cmd_want.b ? "SAME #{m}" : "DRIFT #{m}:command-differs-from-C2prime")'
m_status="OK"
if ! make_mutant "$F5DC/doctor-f5c-9n.sh" "$F5C_COMPARE_LINE" '  puts "SAME #{m}"'; then
  m_status="SETUP($mutant_err)"
else
  f5c_damage architect 's.replace(__import__("os").environ["F5C_ARCH_BASH_LINE"], "          command: \"exit 2\"")'
  run_doctor "$F5DC/doctor-f5c-9n.sh" "-" SENATE_DOCTOR_BASELINE_FILE="$F5_F4_BASELINE" SENATE_DOCTOR_LIBEXEC_DIR="$F5_OK"
  f5c_restore
  [ "$(f5c_verdict architect)" != "DRIFTED" ] || m_status="VACUOUS(the mutant still reported DRIFTED)"
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "9n" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: F5-CHARTER never comparing the command bytes loses assertion 9d (a different command reads OK)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# Mutation control: the charter read from the doctor's checkout again (the
# pre-F16 behaviour), with the installed charter broken.
F5C_RESOLVE_LINE='charter="$(/bin/realpath -- "$AGENTS_DIR/$seat.md" 2>/dev/null)" || charter=""'
m_status="OK"
if ! make_mutant "$F5DC/doctor-f5c-9q.sh" "$F5C_RESOLVE_LINE" '    charter="$(f5_repo_dir)/agents/$seat.md"'; then
  m_status="SETUP($mutant_err)"
else
  f5c_damage architect 's.replace(__import__("os").environ["F5C_ARCH_BASH_LINE"], "          command: \"exit 2\"")'
  run_doctor "$F5DC/doctor-f5c-9q.sh" "-" SENATE_DOCTOR_BASELINE_FILE="$F5_F4_BASELINE" SENATE_DOCTOR_LIBEXEC_DIR="$F5_OK"
  f5c_restore
  [ "$(f5c_verdict architect)" != "DRIFTED" ] || m_status="VACUOUS(the mutant still reported DRIFTED)"
fi
assertions=$(( assertions + 1 ))
if [ "$m_status" != "OK" ]; then overall_pass=0; fi
report "9q" "flips" "$([ "$m_status" = OK ] && echo yes || echo NO)" \
  "$([ "$m_status" = OK ] && echo OK || echo FAIL)" \
  "mutation control: F5-CHARTER reading the doctor's checkout instead of the installed charter loses assertion 9d (F16)"
if [ "$m_status" != "OK" ]; then echo "     $m_status" >&2; fi

# ---------------------------------------------------------------------------
# SCENARIO 10 -- F5 sees ACLs and unsafe parents (D30 review B F8). Each
# fixture is a relocated copy of the OK install, modes preserved, at
# $WORKDIR/f8-<name>/p/libexec: its parent p and grandparent f8-<name> stand
# in for /usr/local/libexec and /usr/local. ACLs are the caller's own
# (`chmod +a` on files the caller owns), so no root is needed.
# ---------------------------------------------------------------------------
f8_tree() {
  # f8_tree <name>: a fresh relocated OK install; echoes its libexec dir.
  local d="$WORKDIR/f8-$1/p/libexec"
  mkdir -p "$WORKDIR/f8-$1/p"
  chmod 0755 "$WORKDIR/f8-$1" "$WORKDIR/f8-$1/p"
  cp -Rp "$F5_OK" "$d"
  printf '%s\n' "$d"
}
f8_acl() {
  # f8_acl <ACL entry> <path>: add it, and prove it is there (fail-open guard:
  # a filesystem without ACLs would make every case below vacuous).
  /bin/chmod +a "$1" "$2"
  if [ "$(LC_ALL=C /bin/ls -lde -- "$2" | wc -l | tr -d ' ')" -lt 2 ]; then
    echo "SETUP FAILURE: chmod +a '$1' left no ACL visible on $2." >&2
    exit 1
  fi
  return 0
}
F8_OK="$(f8_tree ok)"
f5_run "$F8_OK"
assert_eq "10h" "OK" "$(f5_verdict)" "positive control: an intact relocated copy of the OK install, parents 0755 and ACL-free, reads OK"

F8_FILE="$(f8_tree file)"
f8_acl "everyone allow write" "$F8_FILE/guard-architect-bash.sh"
f5_run "$F8_FILE"
assert_eq "10a" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: an 'everyone allow write' ACL on a published guard (mode still 0555)"
assert_contains "10a2" "$(f5_line)" "guard-architect-bash.sh:acl" "  ...naming the file"

F8_DIR="$(f8_tree dir)"
f8_acl "everyone allow add_file" "$F8_DIR"
f5_run "$F8_DIR"
assert_contains "10b" "$(f5_line)" "DRIFTED libexec=$F8_DIR" "F5 DRIFTED: an ACL on the libexec directory itself"
assert_contains "10b2" "$(f5_line)" "libexec:acl" "  ...naming it"

F8_MAN="$(f8_tree manifest)"
f8_acl "everyone allow write" "$F8_MAN/MANIFEST"
f5_run "$F8_MAN"
assert_contains "10c" "$(f5_line)" "MANIFEST:acl" "F5 DRIFTED: an ACL on the MANIFEST"

F8_PACL="$(f8_tree parentacl)"
f8_acl "everyone allow add_subdirectory" "${F8_PACL%/*}"
f5_run "$F8_PACL"
assert_eq "10d" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED: an ACL on the libexec directory's parent (the /usr/local/libexec stand-in)"
assert_contains "10d2" "$(f5_line)" "parent(${F8_PACL%/*}):acl" "  ...naming the parent"

F8_PW="$(f8_tree parentw)"
chmod 0775 "${F8_PW%/*}"
f5_run "$F8_PW"
assert_contains "10e" "$(f5_line)" "parent(${F8_PW%/*}):group-or-other-writable-775" "F5 DRIFTED: a group-writable parent (0775)"

F8_GW="$(f8_tree gpw)"
chmod 0757 "$WORKDIR/f8-gpw"
f5_run "$F8_GW"
assert_contains "10f" "$(f5_line)" "grandparent($WORKDIR/f8-gpw):group-or-other-writable-757" "F5 DRIFTED: an other-writable grandparent (the /usr/local stand-in, 0757)"

mkdir -p "$WORKDIR/f8-none/p"
chmod 0755 "$WORKDIR/f8-none"
chmod 0777 "$WORKDIR/f8-none/p"
f5_run "$WORKDIR/f8-none/p/libexec"
assert_eq "10g" "DRIFTED" "$(f5_verdict)" "F5 DRIFTED, NOT UNPUBLISHED: nothing installed, but under a 0777 parent anyone could create the directory"
assert_contains "10g2" "$(f5_line)" "nothing-installed-but-a-parent-is-not-root-only" "  ...saying so"

F8_OTHER_GID=""
for g8 in $(/usr/bin/id -G); do
  if [ "$g8" != "$(/usr/bin/id -g)" ]; then F8_OTHER_GID="$g8"; break; fi
done
if [ -z "$F8_OTHER_GID" ]; then
  echo "SETUP FAILURE: 10i needs a supplementary group to chgrp a file to; the caller has none." >&2
  exit 1
fi
F8_GRP="$(f8_tree group)"
chgrp "$F8_OTHER_GID" "$F8_GRP/guard-foreman-agent.sh"
f5_run "$F8_GRP"
assert_contains "10i" "$(f5_line)" "guard-foreman-agent.sh:owner-$(/usr/bin/id -u):$F8_OTHER_GID" "F5 DRIFTED: a published guard chgrp'd to another group the caller is in (review B suggestion 8)"

F8_ACL_LINE='(( $(/usr/bin/wc -l <<< "$out") > 1 ))'
f5_mutant_case 10j "$F8_ACL_LINE" '  return 1' "$F8_FILE" DRIFTED \
  "mutation control: F5 never seeing an ACL loses assertion 10a (an ACL'd guard reads OK)"
F8_WRITABLE_LINE="elif (( 8#\$got & 8#022 )); then printf '%s' \"\$level(\$d):group-or-other-writable-\$got;\""
f5_mutant_case 10k "$F8_WRITABLE_LINE" '        elif false; then :' "$F8_PW" DRIFTED \
  "mutation control: F5 not checking parent write bits loses assertion 10e (a 0775 parent reads OK)"
f5_mutant_case 10l 'notes="$(f5_parent_notes)"' '  notes=""' "$WORKDIR/f8-none/p/libexec" DRIFTED \
  "mutation control: F5 skipping the parents loses assertion 10g (nothing published under a 0777 parent reads UNPUBLISHED)"

# ---------------------------------------------------------------------------
# S -- compare the fixture terminal state across all of the runs.
# ---------------------------------------------------------------------------
STATE_AFTER="$(fingerprint_state)"
assert_eq "S" "$STATE_BEFORE" "$STATE_AFTER" \
  "every run left the terminal state fixture byte-identical"

echo
if [ "$overall_pass" -eq 1 ]; then
  echo "ALL $assertions DOCTOR ASSERTIONS PASSED. F1 was shown fresh AND stale on"
  echo "the same machine, F2 stale AND clean on the SAME flagless seat with only the"
  echo "on-disk default changed, F3 stale on both of its conditions and clean on"
  echo "neither, F4 OK AND ALTERED on the same settings.json fixture with only its"
  echo "content changed, NOBASELINE before any --record-baseline and never rewritten"
  echo "by a default run afterward, a broken ps exited 2 rather than reporting a"
  echo "clean machine, F5 reported OK, UNPUBLISHED, BEHIND, DRIFTED and UNKNOWN each"
  echo "on its own fixture, F5-CHARTER OK, DRIFTED and UNKNOWN on damaged copies of"
  echo "the real charters and on the charter the seat actually loads, DRIFTED on ACLs"
  echo "and unsafe parents, and all fifteen mutants (three for F1, four for F4, eight"
  echo "for F5) lost an assertion -- so no verdict above is vacuous."
  exit 0
else
  echo "DOCTOR BATTERY FAILED. See FAIL rows above." >&2
  exit 1
fi
