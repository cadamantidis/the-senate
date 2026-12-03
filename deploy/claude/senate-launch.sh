#!/usr/bin/env bash
set -euo pipefail

# senate-launch.sh — starts a Senate persona as a persona-enforced Orca terminal:
# `claude --agent <persona>` with its charter, tools, hooks, lens, model and
# effort intact. It is PUBLISHED root-owned at
# /usr/local/libexec/senate/senate-launch.sh by `sudo senate-arm.sh` (D30,
# TSD 2.40.1 C1'/C17), and that absolute path is the literal string a guarded
# seat's allowlist and the seat sandbox's excludedCommands both match, so the
# published location must never move silently. deploy/claude/install.sh
# symlinks ~/.claude/bin/senate-launch.sh to the PUBLISHED copy, never to a
# worktree: a worktree copy is writable by sandboxed subagents, and the path
# is exempted from the sandbox. That symlink is a convenience for the human.
#
# D30 (1h.5): a guarded seat (architect, foreman) is launched with EXACTLY ONE
# --settings, the root-published seat-settings.json (C16). V1 measured that
# two --settings flags do not compose reliably, so the per-launch MCP settings
# file this launcher used to write is gone -- its constant allowedMcpServers
# lives in seat-settings.json now -- and nothing user-writable is ever loaded
# as a settings file (E12: any loaded settings file is a live disableAllHooks
# kill switch). The launch is refused if that file is missing, unreadable or
# not a JSON object, and if the TARGET worktree's .claude/settings.json or
# .claude/settings.local.json carries a sandbox or disableAllHooks key, or
# cannot be parsed: a project settings file can append excludedCommands and
# would otherwise widen its own seat's exemptions (C1').
#
# Every OTHER persona is launched with exactly one --settings as well: the
# root-published open-seat-settings.json, whose only key is
# permissions.disableAutoMode "disable" (C16), so that no seat at all can
# Shift+Tab into auto mode. Same rules as seat-settings.json: read from the
# published directory (or the test seam) only, refused if missing, unreadable
# or not a JSON object, and never beside a second --settings.
#
# D30, human decision 2026-09-25 (from probe V10d): a guarded seat is also
# launched with --setting-sources user, so project and local settings files
# never load for it at all. The launch-time refusal above stays as a
# backstop in case that flag's semantics ever change.
# Guarded roles delegate through this launcher. It binds a task to the terminal
# it created and verifies the selected charter and terminal identity.
#
# A standalone `bind` subcommand WAS deliberately not added, for one release,
# and now exists (F10 / REQ-F10-5). The reversal is written down instead of
# overwritten, because the original objection was sound and it matters which
# part of it stopped applying. It ran: a bind subcommand "would have to take a
# caller-supplied handle and then establish that the handle belongs to a
# terminal it created with a persona charter, which is the same
# argv-semantic-invariant-in-a-text-medium trap one layer down."
#
# What changed is not the risk appetite; it is that the establishing step
# stopped being a text problem. Phase 1e's `send` faced the identical
# requirement -- prove a caller-supplied handle names a seat this launcher
# started -- and answered it with a MEMBERSHIP TEST against $TERMINALS_FILE,
# which is this launcher's own record of terminals it created and charters it
# chose, not a pattern applied to a string. `bind` reuses that test unchanged
# and is exposed no further than `send` already is. The subcommand is still
# kept off both guard allow-lists (OQ-4), by the same D18 test that excludes
# `worker-start`: it creates a security context, so it is human-invoked.
#
# THE INVARIANT, stated plainly (DEF-3): AN ALLOW-LIST ON A PROGRAM THAT
# FORWARDS ARGV IS AN ALLOW-LIST ON THAT PROGRAM'S ENTIRE FLAG SURFACE. The
# guard hook matches this script's absolute path and then stops looking, so
# every value this script forwards into the `claude` command line is guarded
# by THIS FILE and by nothing else. The launcher, not the hook, is the
# boundary for everything downstream of it.
#
# The launcher validates caller input against closed sets and strict formats.
# It quotes arguments for the terminal shell and applies a secondary deny-list.
#
#   4. assert_quote_free_argv is widened, not replaced: it now rejects
#      embedded whitespace and backslashes as well as quote characters.
#
# Two properties that were already right and stay right:
#   - The persona argument is matched against an explicit `case` list (below),
#     never a directory listing.
#   - No argv passthrough. This script accepts only its own named options and
#     builds the `claude` argv itself.
#
# This script never falls back to a persona-less `claude`. Every precondition
# failure below is a loud, non-zero exit naming the fix.
#
# An isolated launcher fixture must use a separate state directory.
#
# assert_orca_matches_state_scope below; read its comment for what it keys on
# and why (the state file it is about to write, not merely whether
# XDG_STATE_HOME happens to be set).

# PHASE 1f -- PEER-HANDLE LOOKUP, POST-LAUNCH. Before this phase, --peer only
# ever conveyed a Run id (a pull-based mailbox address, senate-peer-messaging
# TSD Sec 3), never a reachable terminal handle, and only at launch time -- so
# two coordinator seats launched independently (Foreman->Overseer, say) had no
# way to introduce themselves to each other after the fact except a human
# hand-typing one seat's raw handle into the other's chat. `send` (Phase 1e,
# above) already closed the "how do I deliver a line to a peer" half of that
# gap; this phase closes the other half, "how do I find a peer's handle at
# all without a human relaying it":
#   - `list` gained `--persona <name>`, a positively-validated filter (DEF-3)
#     against the persona field of this launcher's own state file, so a seat
#     can ask for a peer's handle by name instead of parsing an undocumented
#     raw dump. The six-field row schema $TERMINALS_FILE has always used is
#     now documented in cmd_list's own comment and in --help, since nothing
#     previously wrote it down anywhere.
#   - `--peer <name>:<run-id>` gained an optional third field, <handle>,
#     folded into the title as its own `[peer-handle:<name>=<handle>]` tag,
#     for the case where the peer seat already exists at launch time and its
#     handle is already known to whoever is launching. This is additive: the
#     two-field form is unchanged and still the common case, since most peers
#     do not exist yet at the moment this launcher mints their Run id.

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/senate"
TERMINALS_FILE="$STATE_DIR/terminals"
PROMPTS_DIR="$STATE_DIR/prompts"

# D30 (1h.5). Where senate-arm.sh publishes the core, root:wheel. The seat
# settings file is read from here and from nowhere else in production.
#
# THE ONE TEST SEAM, SENATE_TEST_LIBEXEC_DIR: when set, the seat settings file
# is read from that directory instead. deploy/claude/test-launcher.sh sets it;
# production never does. It is not trusted on that promise alone: a launcher
# running FROM the published directory (resolved through any symlink, e.g.
# ~/.claude/bin/senate-launch.sh) refuses to start while it is set, so the
# published copy can never be pointed at a user-writable settings file. See
# resolve_seat_settings.
PUBLISHED_LIBEXEC_DIR="/usr/local/libexec/senate"

# Phase 1e. The installed Orca CLI lives inside the application bundle: on
# this machine `command -v orca` is /opt/homebrew/bin/orca, a symlink to
# /Applications/Orca.app/Contents/Resources/bin/orca (read live 2026-09-03).
# The glob pins the BUNDLE and not the brew prefix, because the prefix is
# per-machine (/usr/local on Intel) while the bundle layout is Orca's own. It
# is matched against the fully symlink-resolved path, so a wrapper that is
# genuinely a link to the installed binary still passes.
INSTALLED_ORCA_PATH_GLOB='*/Orca.app/Contents/*'

# The launcher does not accept a --timeout-ms option (no argv passthrough);
# this is the one dial the launch sequence needs and it is fixed here.
WAIT_TIMEOUT_MS=60000

# Launcher-internal state, never inherited (PR #35 second review, F1):
# cleanup_agents_dir rm -rf's SENATE_AGENTS_DIR, so it is unset here -- which
# also un-exports it -- and only ever set to the directory this launch made
# itself with mktemp -d. DANGEROUS_FLAG_SOURCE only shapes a message, but is
# reset the same way so no caller can choose it.
unset SENATE_AGENTS_DIR DANGEROUS_FLAG_SOURCE
SENATE_AGENTS_DIR=""
DANGEROUS_FLAG_SOURCE=""

# launcher-fix Part 2. How long the launch-time seat check polls
# `orca worktree ps` for the new pane's claude agent row, and how often.
# Orca's claude hooks write that row at session start, so on a live seat it
# normally exists by the time tui-idle is reached. Overridable via
# environment, NOT via a launcher flag, on RUN_BIND_TIMEOUT_S's grounds:
# test-launcher.sh shrinks it so a dead-seat case costs no real sleep.
SEAT_VERIFY_TIMEOUT_S="${SEAT_VERIFY_TIMEOUT_S:-15}"
SEAT_VERIFY_POLL_INTERVAL_S="${SEAT_VERIFY_POLL_INTERVAL_S:-1}"

# How long bind_run_to_terminal will poll `orca orchestration run-show`
# waiting for a self-issued `run-use` (sent into the terminal, not run by
# this launcher -- see that function's header comment for why) to land, and
# how often it polls. Overridable via environment, NOT via a launcher flag --
# this is not caller argv passthrough (the value never reaches an `orca` or
# `claude` argv, only a local bash loop bound) but the same kind of
# environment-level seam this file already grants XDG_STATE_HOME and HOME,
# so test-launcher.sh can shrink an otherwise-real `sleep` to keep the
# failure-path case from costing 30 real seconds per test run.
RUN_BIND_TIMEOUT_S="${RUN_BIND_TIMEOUT_S:-30}"
RUN_BIND_POLL_INTERVAL_S="${RUN_BIND_POLL_INTERVAL_S:-1}"

# F10 / REQ-F10-2 (docs/design/harness-findings/tsd.md §2.3). The --task bind
# races Orca's own agent registration: `orca orchestration worker-start` can be
# issued against a terminal that exists, has claude attached, and has reached
# tui-idle, and STILL fail because the orchestration layer has not finished
# recognizing it as bindable. The observed failure is agent_unconfigured-shaped.
#
# REQ-F10-1 (a pre-bind readiness CHECK) is not implemented and no fixed
# pre-bind delay is either. Verified against the installed orca 1.4.200: no
# registration-complete signal exists on the public CLI surface. `terminal wait
# --for` takes only exit|tui-idle, and `terminal list/show --json` expose
# `agentIdentity` -- which binary is on the pty -- not whether orchestration has
# finished registering it. A fixed sleep would tax every single launch for a
# race that is intermittent, and would still be a guess; the retry below pays
# only when the race actually fires. So: retry alone, said out loud rather than
# substituted quietly.
#
# Units are seconds, not ms, for the same reason RUN_BIND_* above are: these
# values drive a real `sleep` and a bash arithmetic loop, never an orca argv.
# Overridable via environment, NOT via a launcher flag -- the same seam, on the
# same grounds: test-launcher.sh must be able to shrink a real sleep so the
# retry cases do not cost the battery eight real seconds each.
BIND_RETRY_MAX_ATTEMPTS="${BIND_RETRY_MAX_ATTEMPTS:-4}"
BIND_RETRY_BACKOFF_S="${BIND_RETRY_BACKOFF_S:-2}"
BIND_RETRY_TIMEOUT_S="${BIND_RETRY_TIMEOUT_S:-20}"

# `--spec <name>` composes a
# launch-time `--agents` definition (charter + domain specialization) via
# the installed dispatch composer instead of the plain `claude --agent <persona>`
# this launcher otherwise builds. The installed path is the default;
# overridable via the environment, NOT via a launcher flag -- the same
# test-only seam RUN_BIND_TIMEOUT_S and BIND_RETRY_* above use, so
# test-launcher.sh can point this at a fake composer script without
# touching the developer's real ~/.claude/skills/dispatch/agent-compose.sh.
#
# D30, human decision 2026-09-25 (TSD 2.40.1 C1'): this path is NEVER executed
# for a guarded seat (architect, foreman). cmd_launch refuses --spec for them
# before any orca call, and compose_spec_argv refuses them again before it
# touches this variable at all, so neither the default path nor an
# AGENT_COMPOSE_SH override can run for a guarded seat. The composer lives
# under the user's writable ~/.claude/skills/, would run under the launcher's
# sandbox exemption, and its argv would reach the claude command line
# unchecked -- three ways around D30.
AGENT_COMPOSE_SH="${AGENT_COMPOSE_SH:-$HOME/.claude/skills/dispatch/agent-compose.sh}"

# The explicit Senate persona allowlist (TSD §4.1.9). Kept as a literal `case`
# list, not a directory listing, so a stray file under agents/ can never
# widen what this launcher will start.
PERSONA_LIST="analyst architect archivist code-reviewer coder devil-advocate editor foreman overseer researcher sherpa skeptic socrates synthesizer"

# --- DEF-3 closed sets and strict patterns (the primary fix) ---------------
#
# EFFORT_SET is the installed claude CLI's OWN answer, not a doc quote: on
# build 2.1.258, `claude --effort <anything-else>` prints
#   "Unknown --effort value '<x>' -- ignoring it and using the default effort.
#    Valid values: low, medium, high, xhigh, max."
# Re-derive it exactly that way after a claude upgrade rather than editing it
# from memory. Note what that warning means for us: claude does not FAIL on a
# bad --effort, it warns and carries on -- so an unvalidated --effort value is
# a silent-degradation vector even when it is not an injection vector.
EFFORT_SET="low medium high xhigh max"

# MODEL_ALIAS_SET is the alias table the installed build actually carries
# (2.1.258 maps fable/opus/sonnet/haiku onto concrete model ids). A dated or
# otherwise full model name is also valid per `claude --help` ("a model's full
# name (e.g. 'claude-fable-5')") and is admitted ONLY by the strict pattern
# below: lowercase alphanumerics joined by single hyphens, which cannot carry
# a space, a quote, a backslash or a second flag whatever else is in it. The
# pattern also admits exactly one optional trailing bracketed context-variant
# suffix (e.g. claude-sonnet-4-5[1m]) whose contents are the same closed
# lowercase-alphanumeric alphabet -- still no whitespace, quote, backslash or
# second flag, and still only ONE such group, trailing, nothing nested or
# repeated.
MODEL_ALIAS_SET="fable opus sonnet haiku"
MODEL_FULLNAME_RE='^claude-[a-z0-9]+(-[a-z0-9]+)*(\[[a-z0-9]+\])?$'

# Strict patterns for the remaining caller-supplied values. None admits
# whitespace, a quote, a backslash or a leading dash, so none can become a
# second shell word or be read as a flag by anything downstream.
LENS_RE='^[a-z0-9]+(-[a-z0-9]+)*$'
# SPEC_RE is the same shape as LENS_RE and for the same reason: --spec's
# value is interpolated by the composer (the dispatch composer's agent-compose.sh) into
# a path under its specializations directory (harness-quality TSD §1 OQ1), so
# this forecloses a path traversal such as ../../elsewhere the same way
# LENS_RE forecloses one for --lens.
SPEC_RE='^[a-z0-9]+(-[a-z0-9]+)*$'
WORKTREE_SELECTOR_RE='^[A-Za-z0-9][A-Za-z0-9_.:/@,+=-]*$'
WORKTREE_NAME_RE='^[A-Za-z0-9][A-Za-z0-9_./-]*$'
HANDLE_RE='^[A-Za-z0-9][A-Za-z0-9_.-]*$'
# An Orca repo id, read from Orca's own answer and then placed in an
# `orca worktree create --repo id:<repoId>` argv element. The pattern
# accepts a single repository identifier.
REPO_ID_RE='^[A-Za-z0-9][A-Za-z0-9_.-]*$'
# Role bindings accept the ID family prefixes without requiring a fixed width.
# What it does pin is the literal `task_` prefix and a lowercase
# alphanumeric/underscore body -- which admits no whitespace, no quote, no
# backslash, no dash and no leading dash, so a task id can never become a
# second shell word or be read as a flag by anything downstream. Same
# construction as MODEL_FULLNAME_RE above.
TASK_ID_RE='^task_[a-z0-9]+(_[a-z0-9]+)*$'
# Require the run prefix and an underscore-separated alphanumeric identifier.
RUN_ID_RE='^run_[a-z0-9]+(_[a-z0-9]+)*$'
# PEER_NAME_RE constrains the <name> half of --peer <name>:<run_id>
# (senate-peer-messaging TSD §3.5) to a conservative shape: lowercase
# alphanumerics, optionally hyphen-separated -- the same construction as
# LENS_RE above, chosen for the same reason. It admits no whitespace, no
# quote, no backslash, no colon and no leading dash, so a peer name can never
# smuggle a second colon into the <name>:<run_id> split or become a second
# shell word or flag downstream. The <run_id> half of --peer reuses RUN_ID_RE
# directly rather than duplicating a second copy of the same pattern.
PEER_NAME_RE='^[a-z0-9]+(-[a-z0-9]+)*$'
# Derived, not caller-supplied, but it reaches the claude command line by the
# same route, so it is held to a shape too (see derive_allowed_tools).
# Hyphens are admitted after the first character because MCP tool names carry
# them (mcp__example_connector__fetch). A name must still start with a
# letter, so no element can begin with a dash and read as a flag, and the
# pattern still admits no whitespace, quote, backslash or parenthesis.
ALLOWED_TOOLS_RE='^[A-Za-z][A-Za-z0-9_-]*(,[A-Za-z][A-Za-z0-9_-]*)*$'

# SECONDARY ONLY -- defence in depth, never the primary check (header note 3).
# The first five are the original standing deny list, promoted from a comment
# that enforced nothing into something that actually runs. The rest are the
# flags DEF-3 proved reachable, plus every other claude flag whose value this
# launcher is supposed to be the sole author of.
DANGEROUS_FLAGS="--bare --safe-mode --disable-slash-commands --system-prompt --append-system-prompt --dangerously-skip-permissions --allow-dangerously-skip-permissions --permission-mode --allowedTools --allowed-tools --disallowedTools --disallowed-tools --agent --agents --settings --setting-sources --mcp-config --strict-mcp-config --add-dir --fallback-model --model --effort"

usage() {
  # Quoting the heredoc keeps help examples inert. Substitute the three
  # explicit placeholders after reading the text.
  #
  # CAPTURED VIA `read -r -d ''`, NOT `text=$(cat <<'USAGE_EOF' ... )`. The
  # latter was tried and BREAKS on bash 3.2 (macOS's /bin/bash, which this
  # file must parse under -- see the header comment's bash-3.2 note): once
  # this prose accumulated an unbalanced-looking mix of apostrophes,
  # backticks and a paren spanning two lines (the --run passage, "...is
  # (RUN_ID_RE, derived..."), bash 3.2's scan for the closing `)` of the
  # enclosing `$( ... )` walks the quoted heredoc's body using the SAME
  # quote/paren-balancing it uses for real code -- even though the heredoc
  # is correctly quoted and its content is never expanded -- and loses track,
  # producing "syntax error near unexpected token `('" pointing INTO this
  # prose. Confirmed live: reproduced from a byte-exact standalone copy of
  # this function under plain `/bin/bash -n`, then confirmed fixed by
  # switching that one copy from `$(cat <<'EOF' ... EOF)` to
  # `read -r -d '' ... <<'EOF' ... EOF` with no other change. `read -d ''`
  # has no enclosing `$( ... )` for bash to (mis)balance against, so this
  # content's punctuation is inert to the parser regardless of what future
  # prose edits add here -- which a `$(cat <<...)` form can never promise.
  #
  # The `|| true` is required, not decorative: `read -d ''` reads until a
  # NUL byte, which a heredoc never contains, so it always hits EOF and
  # returns non-zero -- confirmed live to silently abort this script here
  # under `set -e` (main() calling usage() would exit 1 with no output)
  # without it.
  local text
  read -r -d '' text <<'USAGE_EOF' || true
Usage:
  senate-launch.sh <persona> --worktree <selector> [--lens <name>] [--topic <text>]
                             [--spec <name>] [--model <alias>] [--effort <level>]
                             [--child-worktree <name>] [--task <task-id>]
                             [--run <run-id>] [--peer <name>:<run-id>[:<handle>]]...
  senate-launch.sh send --handle <handle> --text <text>
  senate-launch.sh bind --handle <handle> --task <task-id>
  senate-launch.sh close (--handle <handle> | --all)
  senate-launch.sh list [--persona <name>]

<persona> is one of: %%PERSONA_LIST%%

--worktree is required and has no default. It is an Orca --worktree selector
(e.g. path:/abs/checkout, active, branch:<b>, name:<displayName>, identity:<id>).
Nothing here assumes the caller's cwd is the target repo.

--spec <name>: OPTIONAL (harness-quality TSD §1 OQ1/OQ2, §5 B7). Composes a
launch-time --agents definition (e.g. `--spec example` on `researcher` starts
`researcher-example`) via the dispatch composer's agent-compose.sh, which carries the
persona's own charter frontmatter verbatim -- guard hooks included -- plus the
spec's tool, skill, MCP and known-facts grants. The composer is run with
--mode interactive, and its interactive_argv (--agents "$(cat <file>)"
--agent <persona>-<spec>, plus --allowedTools when it grants MCP tools)
replaces the plain --agent <persona> this launcher otherwise builds; the two
are never emitted together. The composer
is the sole author of that composition and this launcher fails CLOSED on it:
a non-zero exit, or a response with no usable argv, is a loud non-zero exit
naming the composer's own error, never a silent fall back to an
unspecialized launch. Held to the same lowercase-hyphen shape as --lens
(SPEC_RE), refused before any orca call for the same DEF-3 reason.

The value after the composer's --agents is the ONE argv element exempt from
the quote-free check and the single-quote escaper below. It is emitted
unquoted, so the terminal's own shell substitutes the composed file's bytes
once, as data. It is exempt only when the composer emitted it, never from
this command line (--agents is not an option here), and only when it is
exactly "$(cat <agents_file>)", where <agents_file> is the file the composer
reports, named agents-<persona>-<spec>-<digits>.json directly inside a fresh
directory this launcher created and passed as --out. The file must be a
regular file (not a symlink) holding one JSON object. Anything else is
refused before any terminal exists.

--spec is NOT available for the guarded seats, architect and foreman (D30,
human decision 2026-09-25). For them it is refused before any orca call and
before any composer runs, whatever AGENT_COMPOSE_SH says. The composed
argv would bypass the seat's exactly-one --settings / --setting-sources user
rule, its hooks would come from a composed temp file instead of the published
charter, and the composer would run under this launcher's sandbox exemption.
Every other persona keeps --spec unchanged.

--model / --effort: always passed explicitly to `claude` (TSD §4.1.5, K11).
Read from the persona's own frontmatter pin by default. If the pin is absent,
or is `model: inherit` (valid frontmatter but not a valid `claude` CLI
value), the corresponding flag on THIS launch becomes mandatory.

Both are validated against a closed set and REFUSED unless they positively
match (DEF-3) -- whether they came from the command line or a frontmatter pin:
  --effort  one of: %%EFFORT_SET%%
  --model   one of the aliases: %%MODEL_ALIAS_SET%%
            or a full model name of the form claude-<lowercase-and-hyphens>
Every other value this launcher takes is likewise held to a strict shape. This
is not tidiness: an allow-list on a program that forwards argv is an
allow-list on that program's entire flag surface, so this launcher is the
boundary for everything it hands to `claude`.

Permission mode (FR-016, K4) is chosen by this launcher, never by the caller:
`bypassPermissions` only when --child-worktree was given and this launch is
what created that worktree. The child is created in the repo of the
--worktree target (orca worktree create --repo id:<target repoId>), never the
repo Orca would infer from the caller's cwd, and its repoId is read back and
compared before anything launches into it. Otherwise `acceptEdits`, with --allowedTools
derived from the persona's own frontmatter `tools:` (Agent(...) reduced to
Agent), so auto-approval can never exceed what the charter already grants.
Never `auto` for any seat, and that is enforced, not just defaulted: every
seat's one --settings file sets permissions.disableAutoMode "disable", which
removes auto from the Shift+Tab cycle. For the guarded seats (architect,
foreman) that file is seat-settings.json; every other persona gets
open-seat-settings.json, which carries that one key and nothing else. Both
are read from /usr/local/libexec/senate/ and are live only once published by
  sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha on origin/main>
A launch whose file is missing, unreadable or not a JSON object is refused
before anything is created. disableBypassPermissionsMode is deliberately NOT
set: --child-worktree needs bypassPermissions. `default` is not a valid --permission-mode value
on the claude CLI (K4) — omitting the flag is how default behaviour is
selected, and this launcher never emits the literal string "default".

--task <task-id>: OPTIONAL. When given, after the launch above has fully
succeeded (terminal created, tui-idle reached, state recorded), this launcher
also binds that Task to the terminal it just created, by issuing
  orca orchestration worker-start --task <task-id> --worktree path:<abs> \
      --terminal <the-handle-this-launch-created> --json
itself. The bind names the existing terminal validated by the launcher.
Session and model selection were completed at launch.

The Task must already exist and a Run must already be bound; this launcher
creates neither. If the bind fails, the failure is LOUD and non-zero and names
the terminal that now exists with no worker attached, together with the exact
command to close it -- a silent partial success is worse than a clean failure,
because the caller would believe work is running.

The bind RACES Orca's own agent registration, so it is retried: a terminal can
exist, have claude attached and have reached tui-idle while the orchestration
layer has not yet finished recognizing it as bindable, and worker-start then
fails agent_unconfigured. Only that shape is retried -- everything else (a
nonexistent task, an unbound Run, the wrong worktree) is permanent and fails on
the first attempt, as before. The ceilings are fixed constants near the top of
this file, not flags: BIND_RETRY_MAX_ATTEMPTS attempts, BIND_RETRY_BACKOFF_S
apart, never exceeding BIND_RETRY_TIMEOUT_S in total. Each retry prints a line
to stderr saying it is a retry, so a slow success is never mistaken for a
hang; exhausting them all prints exactly the failure a single attempt would
have. There is deliberately NO fixed pre-bind delay: orca 1.4.200 exposes no
registration-complete signal to wait ON, and a blind sleep would tax every
launch for a race that is intermittent.

If a bind is stranded anyway, the terminal does not have to be discarded --
see `bind`, below.

On success, prints the terminal handle on stdout, alone -- or, with --task,
the handle and the resulting dispatch id as two tab-separated fields on one
line. Performs no other orchestration: no Tasks, Runs, gates, or dispatch
lifecycle beyond that single bind.

--run <run-id>: OPTIONAL. This is this seat's OWN Run -- its private mailbox
under the one-Run-per-seat design (senate-peer-messaging TSD §3). The Run
must already exist: it is minted once, before any seat launches, by the
launching coordinator or the human -- never by a seat itself and never by
this launcher. After the terminal above is created and reaches tui-idle,
this launcher has the TERMINAL BIND ITSELF: `orca orchestration run-use --id
<run-id> --from <handle>`, issued from a DIFFERENT terminal (this launcher's
own), is rejected outright by Orca's attestation layer ("This terminal is
attested as term_X and cannot act as term_Y", error code consumer_fenced) --
confirmed live, not merely documented, and true regardless of what --from's
own --help text implies about impersonating another terminal. So this
launcher instead delivers the bind command TO the terminal it just created,
via `orca terminal send`, exactly as if a human had typed it there, and the
terminal issues the self-form of the same call against itself:
  orca orchestration run-use --id <run-id> --json
Confirmation is by polling `orca orchestration run-show --id <run-id> --json`
from this launcher's own process (a read-only call, never attestation-
fenced) until result.run.coordinator_handle becomes the handle this launch
created, or a fixed timeout elapses (RUN_BIND_TIMEOUT_S). The id is also folded into the
terminal's --title, the same mechanism --topic uses, so it is human-legible
too. Validated against a strict pattern exactly as --task is (RUN_ID_RE,
derived from live Run ids, not documentation or memory).

This launcher BINDS and MUST NEVER MINT (`run-create`). The two verbs are
not interchangeable here: `run-create` binds the CALLING terminal as the new
Run's coordinator, so a launcher that minted a seat's Run would itself own
that seat's mailbox -- the exact single-admission eviction this design
exists to avoid (a Run admits exactly one coordinator; a second binder is
silently evicted with no error). The self-issued `run-use`, by contrast,
moves the binding onto the terminal this launcher does not itself occupy,
which is the whole point -- it is simply requested FROM that terminal rather
than issued BY this launcher, since only the terminal itself may issue it.
Each seat binds to its OWN Run only, at launch time -- never shared with a
peer (two seats binding the same Run is a race for one admission slot, tested
live and found broken).

Because the bind is carried out by the launched persona's own agent loop
(the terminal receives the command as a chat turn, not as a directly
executed shell command), this launcher cannot itself observe whether the
agent complied -- only whether Orca's own record of the Run's coordinator
changed, which is what it polls and trusts.

--peer <name>:<run-id>[:<handle>], repeatable: OPTIONAL. Conveys one peer
seat's name and Run id -- an address this seat can send to -- into the
launched persona's opening context. Each occurrence adds one peer; use it
once per peer. The first two colon-delimited fields are validated: <name>
against a conservative lowercase-and-hyphens shape (PEER_NAME_RE), <run-id>
against the same RUN_ID_RE --run uses. This launcher never binds or
otherwise touches a peer's Run -- see the caution above and
skills/orca-road.md's peer-messaging section on why co-binding a peer's Run
is refused by design, not merely undone here. Like --run, the value is
folded into the terminal --title (one `[peer:<name>=<run-id>]` tag per
occurrence) -- the same conveyance channel, since this launcher has no other
channel for injecting text into a launched session's opening context
distinct from its title.

The optional third field, <handle>, conveys the peer's Orca terminal handle
too -- validated against HANDLE_RE, the same shape --handle takes on `send`
and `close` -- for the case where the peer seat already exists at the moment
this seat launches and its handle is already known. When given, it folds
into the title as its own `[peer-handle:<name>=<handle>]` tag, additive to
the `[peer:<name>=<run-id>]` tag above, never in place of it. Omit the third
field (`--peer <name>:<run-id>`, two fields -- the form this flag has always
accepted) when the peer's handle is not yet known, or the peer does not yet
exist: the launched seat can always find it later with `senate-launch.sh
list --persona <name>` (see `list`, below) once the peer is up, and hand the
result to `send`. This launcher never sends to a peer's handle itself;
conveying it into the title is as far as this flag goes.

If the --run bind fails -- the send itself fails, or run-show never shows
this terminal as coordinator within the timeout -- the terminal already
exists and is running the persona charter with no CONFIRMED mailbox
attached. The failure is LOUD and non-zero and names that terminal -- a
live, running seat this launcher does not attempt to close on this failure
(closing a live seat on a recoverable error is worse than reporting it);
inspect it with `orca terminal read --terminal <handle>` to see whether the
agent actually ran the bind, retry the self-bind by hand once the cause is
fixed (never with --from, which Orca's attestation layer refuses
cross-terminal), or close it with `senate-launch.sh close --handle <handle>`
if you intend to abandon it instead.

send --handle <handle> --text <text>: delivers one chat turn to a seat THIS
LAUNCHER STARTED, and to nothing else. This is how a guarded seat hands a
written brief to a peer seat -- Architect to Foreman -- without the human
having to retype it.

A bare "orca terminal send" is NOT allow-listed for a guarded seat and must
never become so: "orca terminal list" shows every terminal handle in the
worktree, including plain unguarded shells nobody launched through here, and
a text-prefix allow-list on that verb cannot tell those apart from a persona
seat. Sending a line into a shell is arbitrary command execution; sending a
line into a charter-bearing Claude session is a chat turn that seat's own
PreToolUse hooks still adjudicate. The difference is WHICH TERMINAL, which is
an argv-semantic property -- exactly the class a text match cannot express,
and the same reasoning that moved the worker-start bind into this file.

So the membership test lives here instead. The handle must appear in this
launcher's own state file as a row this launcher wrote, and that row's
persona field must positively match the persona list above. A handle created
any other way -- notably a bare "orca terminal create" -- has no row, so it
is refused before any orca call is made at all. That refusal is this
subcommand's entire reason to exist; read cmd_send below before widening it.

A row is not enough on its own: a seat whose claude has since exited leaves
a bare shell behind under the same handle. At launch this launcher records
WHICH claude process the seat is running (its pid and start time, found
beneath the pane's session pid from `orca diagnostics memory`, leading the
tty's foreground process group). As the last step before sending, it checks
that exactly that process still holds the pane's foreground and that Orca
still has a claude agent row for the pane, and refuses otherwise: a killed
claude, a claude typed into the pane later, a reused pid and a suspended
claude are all refused. `bind` makes the same check. What it cannot close
is the moment between that check and Orca typing the text: a claude that
exits in that window still gets the line typed into the shell.

--text is free-form prose, but it must contain no control characters, and its
first non-space character may not be ! or / -- those address the receiving
TUI's own command surface rather than the persona's agent loop, and this
launcher has no business carrying one. Prefix a brief that genuinely starts
with a path or a slash with a word.

Enter is always appended; there is no --enter flag, because text left sitting
unsubmitted in a peer's input buffer is not a delivered brief. On success the
handle is printed on stdout, alone. Delivery is confirmed against Orca's own
result.send.accepted, never assumed from an exit status.

bind --handle <handle> --task <task-id>: re-runs the --task bind described
above against a terminal that is ALREADY RUNNING, creating no second terminal.
This is the repair path for a launch whose bind was stranded -- by the
registration race, by a Task that had not been created yet, by an unbound Run.
Before it existed, the only recovery was to close a live, charter-bearing,
possibly mid-work seat and launch another.

It takes no --worktree, on purpose. worker-start requires one when reusing
--terminal, and this launcher reads it from field 5 of its own state row for
that handle rather than accepting the caller's word for which checkout the
terminal belongs to. Same for the persona: read, not asserted.

The same membership test `send` rests on applies here, in the same order and
for the same reason: the handle must already appear in this launcher's state
file as a row it wrote, with a persona field that positively matches the list
above. A handle created any other way is refused before any orca call is made,
so "the launcher refused" can never be confused with "Orca refused".

This subcommand is NOT allow-listed for a guarded seat, by the same test that
keeps `worker-start` off the allow-lists: attaching a supervised worker to a
session creates a security context. It is invoked by a human or a coordinator
from a shell. On success it prints the handle and the resulting dispatch id as
two tab-separated fields -- the same stdout shape a --task launch prints.

list [--persona <name>]: prints this launcher's own record of terminals it
started, one per line, seven tab-separated fields in this fixed order --
  launch timestamp (UTC, e.g. 2026-09-04T18:22:03Z)
  terminal handle
  persona
  lens, or - if none was given
  worktree absolute path
  lens prompt-file path, or - if none was composed
  the verified claude process, <pid>@<start time> (launcher-fix)
A row written by an older launcher has only the first six; it is listed and
closeable, but send and bind refuse it.
-- read from the state file this launcher itself writes and rewrites
(cmd_launch's step 6, cmd_close), never from Orca. A row exists only after a
successful launch and disappears once `close` removes it (--handle or
--all), so the file holds exactly the terminals this launcher believes are
still live. With no flag, every row is printed -- the long-standing
behaviour, unchanged. `--persona <name>` filters to rows whose persona field
matches exactly, positively validated against the closed persona list above
(DEF-3) before anything is read. This is the supported way for one seat to
find a peer's handle without parsing the raw dump: run `senate-launch.sh
list --persona <peer-persona-name>`, read the handle out of the second
field, then hand it to `send --handle <that-handle> --text <brief>`. Matches
are not deduplicated and no "most recent" row is picked for you: a peer with
more than one live terminal of the same persona is exactly the ambiguity
this launcher cannot resolve on its own, so every matching row is printed
with its own timestamp and worktree path, and the caller decides.

Recommended peer-introduction workflow for two seats launched independently,
with no --peer exchanged at launch time (the Foreman<->Overseer case this
subcommand and `send` both exist for): the seat that wants to reach a peer
runs `list --persona <peer-persona-name>` to read its handle, then `send
--handle <handle> --text <brief>` to deliver into it -- no human retyping a
handle between two terminals required. `list` itself calls Orca for
nothing and reads only this launcher's own state file, so it costs nothing
to run speculatively before every `send`.
USAGE_EOF
  text="${text//%%PERSONA_LIST%%/$PERSONA_LIST}"
  text="${text//%%EFFORT_SET%%/$EFFORT_SET}"
  text="${text//%%MODEL_ALIAS_SET%%/$MODEL_ALIAS_SET}"
  printf '%s\n' "$text"
}

fail() {
  echo "senate-launch.sh: $*" >&2
  exit 1
}

notice() {
  # Progress that is not a failure. Goes to stderr and never stdout, because
  # stdout is this script's machine-readable channel -- cmd_launch prints the
  # handle (and with --task, the dispatch id) there and callers read it. Same
  # "senate-launch.sh: " prefix as fail(), so an operator sees one voice, but
  # no exit: REQ-F10-3 wants a retry to be legible AS a retry, distinguishable
  # from the one-shot failure it is trying to avoid becoming.
  echo "senate-launch.sh: $*" >&2
}

require_value() {
  # $1 = flag name, $2 = remaining arg count after the flag
  if [[ "$2" -lt 1 ]]; then
    fail "$1 requires a value. See --help."
  fi
}

shell_quote() {
  # The single POSIX single-quote escaper (DEF-3, header note 2). Wraps a
  # value in single quotes and rewrites every embedded single quote as the
  # four characters '\'' -- close, escaped quote, reopen -- which is the only
  # form that is safe for arbitrary bytes in every POSIX shell. Every
  # interpolation into the `orca terminal create --command` string goes
  # through here and nowhere else, so there is exactly one place this can be
  # got wrong.
  local s="$1" q="'"
  local body="${s//$q/$q\\$q$q}"
  printf '%s%s%s' "$q" "$body" "$q"
}

validate_choice() {
  # Positive validation against a closed set (DEF-3). $1 = flag name for the
  # message, $2 = value, $3.. = the closed set, word-split by the caller.
  local flag="$1" value="$2"
  shift 2
  local allowed
  for allowed in "$@"; do
    if [[ "$value" == "$allowed" ]]; then
      return 0
    fi
  done
  fail "$flag value '$value' is not one of the values this launcher accepts ($*). It is refused because it did not positively match that closed set -- not because it looked dangerous. This launcher forwards its values into the claude command line, so an unmatched value is a flag-injection vector (DEF-3), not a typo."
}

validate_pattern() {
  # Positive validation against a strict pattern (DEF-3). $1 = flag name,
  # $2 = value, $3 = ERE, $4 = the shape in words, for the error message.
  local flag="$1" value="$2" re="$3" shape="$4"
  if [[ "$value" =~ $re ]]; then
    return 0
  fi
  fail "$flag value '$value' does not match the shape this launcher accepts ($shape). It is refused because it did not positively match -- this launcher forwards its values into the claude command line, so anything unmatched is a flag-injection vector (DEF-3)."
}

validate_model() {
  # --model is one of the two values DEF-3 rode in on. Closed alias set first,
  # then the strict full-name pattern; anything else is refused.
  local value="$1" allowed
  for allowed in $MODEL_ALIAS_SET; do
    if [[ "$value" == "$allowed" ]]; then
      return 0
    fi
  done
  if [[ "$value" =~ $MODEL_FULLNAME_RE ]]; then
    return 0
  fi
  fail "--model value '$value' is neither one of the aliases the installed claude build defines ($MODEL_ALIAS_SET) nor a full model name of the form claude-<lowercase-alphanumerics-and-single-hyphens>[<lowercase-alphanumerics>] (the trailing bracketed group optional). Refused because it did not positively match (DEF-3): --model is forwarded into the claude command line, so an unmatched value is how an extra claude flag gets spliced into a launched worker."
}

assert_no_dangerous_flags() {
  # SECONDARY, defence in depth (header note 3). The primary defence is that
  # every value above must positively match a closed set or strict pattern;
  # this exists so that a future free-form field, or a widened pattern, still
  # refuses the specific flags that would void the guards this whole feature
  # exists to make mechanical. Never promote it to the primary check: a
  # deny-list is precisely what DEF-3 walked around.
  #
  # It runs on CALLER-SUPPLIED values only, never on the argv this script
  # builds -- the launcher itself legitimately emits --agent,
  # --permission-mode, --allowedTools, --settings (a seat's published
  # seat-settings.json or open-seat-settings.json), --setting-sources (the
  # guarded seats') and
  # --append-system-prompt-file, and must
  # keep being able to.
  local value flag
  for value in "$@"; do
    for flag in $DANGEROUS_FLAGS; do
      case "$value" in
        *"$flag"*)
          fail "${DANGEROUS_FLAG_SOURCE:-a caller-supplied value} contains the claude flag '$flag' [$value]. This launcher is the sole author of the claude command line (DEF-3), so a value carrying a claude flag is refused outright. This is the secondary, defence-in-depth check; the primary one is that every value must positively match a closed set or a strict pattern."
          ;;
      esac
    done
  done
}

check_jq() {
  # jq is a hard dependency of the launcher (not of the guard hooks, which
  # remain POSIX-builtin-only per K8/K9). A hand-rolled extraction cannot
  # disambiguate result.runtime.state from result.graph.state (O5).
  command -v jq >/dev/null 2>&1 \
    || fail "jq is required but was not found on PATH. Install it: brew install jq"
}

check_orca_ready() {
  local status_json state reachable
  if ! status_json="$(orca status --json 2>&1)"; then
    fail "'orca status --json' failed. Is Orca running? Try 'orca open' and re-run."
  fi
  state="$(printf '%s' "$status_json" | jq -r '.result.runtime.state // empty')"
  reachable="$(printf '%s' "$status_json" | jq -r '.result.runtime.reachable // empty')"
  if [[ "$state" != "ready" || "$reachable" != "true" ]]; then
    fail "Orca runtime is not ready (runtime.state='$state' runtime.reachable='$reachable'). Open Orca, wait for it to become ready, and confirm Settings → Experimental → orchestration is enabled."
  fi
}

normalize_path() {
  # Textual normalisation only: collapse runs of / and drop a trailing /, so
  # that XDG_STATE_HOME=$HOME/.local/state/ compares equal to the unset case.
  # No symlink resolution: STATE_DIR need not exist yet, and a check that
  # stats the path would be a check-then-write race.
  local p="$1"
  while [[ "$p" == *//* ]]; do p="${p//\/\//\/}"; done
  while [[ "${#p}" -gt 1 && "$p" == */ ]]; do p="${p%/}"; done
  printf '%s\n' "$p"
}

resolve_symlink_chain() {
  # `readlink -f` is deliberately not used: this script must parse and run
  # under /bin/bash 3.2 on macOS, where BSD readlink has no -f. Hand-walked
  # instead, with a hop ceiling so a symlink loop is a loud failure rather
  # than a hang.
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

assert_orca_matches_state_scope() {
  # PHASE 1e. Refuse to mix a non-installed `orca` with the LIVE user-level
  # state file. Both halves are required for the refusal, and the ordering of
  # the two tests is the whole design:
  #
  #   1. WHAT IT KEYS ON IS THE FILE, NOT THE ENVIRONMENT. The obvious
  #      predicate is "XDG_STATE_HOME is unset", because that is how the
  #      leaking probe was configured. It is too narrow: an
  #      XDG_STATE_HOME deliberately or accidentally pointed AT
  #      $HOME/.local/state writes the same live file and would pass. So the
  #      test is whether the state directory this run has resolved to IS the
  #      live one -- which subsumes the unset case, since unset resolves
  #      there by definition.
  #   2. Then, and only then, the `orca` about to be called must be the
  #      installed binary. Anything else -- a stub, a shim, a recorder -- is
  #      refused, because its answers (handles, worktree paths, dispatch ids)
  #      would be appended to a file the human's own `close --all` acts on.
  #
  # WHAT THIS IS AND IS NOT. It is an ACCIDENT guard, not a security control,
  # and the distinction is not hedging: anyone who can put a binary on this
  # script's PATH can also set XDG_STATE_HOME, so no check here can stop a
  # deliberate act. What it stops is the thing that actually happened -- a
  # throwaway probe silently seeding the live state file with rows naming
  # terminals that never existed.
  #
  # DIRECTION OF FAILURE. The one false positive available is a genuine Orca
  # installed outside an .app bundle, with the live state file in play. That
  # exits 1 naming the resolved path, so the diagnosis is one read -- whereas
  # the failure being fixed was silent, and was found only because someone
  # went looking at the file weeks later. Loud and wrong beats silent and
  # wrong here.
  local state_dir live_dir which_orca resolved_orca
  state_dir="$(normalize_path "$STATE_DIR")"
  live_dir="$(normalize_path "$HOME/.local/state/senate")"
  if [[ "$state_dir" != "$live_dir" ]]; then
    return 0
  fi

  which_orca="$(command -v orca 2>/dev/null || true)"
  if [[ -z "$which_orca" ]]; then
    fail "orca was not found on PATH. Install Orca and ensure its CLI is on PATH, or set XDG_STATE_HOME to a throwaway directory if you are running a harness."
  fi
  if ! resolved_orca="$(resolve_symlink_chain "$which_orca")"; then
    fail "the 'orca' on PATH ($which_orca) is a symlink chain deeper than 32 hops or a loop; refusing to run."
  fi
  # shellcheck disable=SC2254  # the pattern IS a glob, matched as one on purpose
  case "$resolved_orca" in
    $INSTALLED_ORCA_PATH_GLOB) return 0 ;;
  esac
  fail "refusing to run: the 'orca' first on PATH is not the installed Orca CLI, and this run would write the LIVE state file.
  orca on PATH : $which_orca
  resolves to  : $resolved_orca
  expected shape: $INSTALLED_ORCA_PATH_GLOB (the installed CLI inside the Orca.app bundle)
  live state    : $TERMINALS_FILE
A stub or shim 'orca' answers with handles and worktree paths that do not exist, and this script would append them to that file -- which is what 'senate-launch.sh close --all' then acts on, and is exactly how five rows naming a nonexistent /tmp/fake-worktree got there (TSD Phase 1e).
Fix, whichever applies:
  - Harness or probe: export XDG_STATE_HOME=\"\$(mktemp -d)\" (or any throwaway dir) so this run cannot touch the live state file. deploy/claude/test-launcher.sh does this at every invocation site.
  - Real launch: put the installed Orca CLI first on PATH.
  - Genuinely relocated install: the expected shape is INSTALLED_ORCA_PATH_GLOB near the top of this script; widen it deliberately, in a commit, rather than by exporting XDG_STATE_HOME -- which would relocate your real state file."
}

validate_persona() {
  local persona="$1"
  case "$persona" in
    analyst|architect|archivist|code-reviewer|coder|devil-advocate|editor|foreman|overseer|researcher|sherpa|skeptic|socrates|synthesizer) ;;
    *) fail "unknown persona '$persona'. Valid personas: $PERSONA_LIST" ;;
  esac
}

check_persona_installed() {
  local persona="$1" charter="$HOME/.claude/agents/$1.md"
  [[ -f "$charter" ]] \
    || fail "$charter does not exist. Run deploy/claude/install.sh to install Senate charters, then re-run."
}

resolve_worktree_path() {
  # Validates the selector and returns its absolute path. A bogus selector
  # fails loudly here rather than surfacing as an opaque orca-terminal-create
  # error later.
  local selector="$1" resp path
  if ! resp="$(orca worktree show --worktree "$selector" --json 2>&1)"; then
    fail "--worktree '$selector' does not resolve to a known Orca worktree. Check 'orca worktree list' for valid selectors."
  fi
  path="$(printf '%s' "$resp" | jq -r '.result.worktree.path // empty')"
  [[ -n "$path" ]] \
    || fail "--worktree '$selector' resolved but Orca returned no path. Inspect 'orca worktree show --worktree $selector --json'."
  printf '%s' "$path"
}

frontmatter_value() {
  # Extracts a top-level `key: value` line from a charter's YAML frontmatter
  # (bounded by the first pair of `^---$` lines). Indented lines — such as a
  # hooks: block's body — never match `^key:`, so this is safe against the
  # guarded charters' hook bodies. Prints nothing if the key is absent.
  local file="$1" key="$2"
  awk -v key="$key" '
    /^---$/ { c++; next }
    c==1 && $0 ~ "^" key ":" { sub("^" key ":[ \t]*", ""); print; exit }
  ' "$file"
}

capitalize() {
  # Portable title-case of a hyphen-separated token (bash 3.2 has no ${x^}).
  # code-reviewer -> Code-Reviewer, architect -> Architect.
  printf '%s' "$1" | awk '{
    n = split($0, parts, "-")
    out = ""
    for (i = 1; i <= n; i++) {
      p = parts[i]
      out = out (i > 1 ? "-" : "") toupper(substr(p, 1, 1)) substr(p, 2)
    }
    print out
  }'
}

resolve_sizing() {
  # Populates RESOLVED_MODEL / RESOLVED_EFFORT (TSD §4.1.5, K11). Always sets
  # both explicitly on the claude argv; never relies on the frontmatter pin
  # alone, because `model: inherit` is valid frontmatter but not a valid
  # `claude --model` value.
  local persona="$1" cli_model="$2" cli_effort="$3"
  local charter="$HOME/.claude/agents/$persona.md"
  local pin_model pin_effort

  RESOLVED_MODEL="$cli_model"
  if [[ -z "$RESOLVED_MODEL" ]]; then
    pin_model="$(frontmatter_value "$charter" model)"
    if [[ -z "$pin_model" || "$pin_model" == "inherit" ]]; then
      fail "persona '$persona' has no usable model pin (absent, or 'model: inherit' which is not a valid claude CLI value). --model is required on this launch."
    fi
    RESOLVED_MODEL="$pin_model"
  fi

  RESOLVED_EFFORT="$cli_effort"
  if [[ -z "$RESOLVED_EFFORT" ]]; then
    pin_effort="$(frontmatter_value "$charter" effort)"
    if [[ -z "$pin_effort" || "$pin_effort" == "inherit" ]]; then
      fail "persona '$persona' has no usable effort pin. --effort is required on this launch."
    fi
    RESOLVED_EFFORT="$pin_effort"
  fi

  # DEF-3: validate the RESOLVED values, not only the CLI-supplied ones. A
  # charter's frontmatter pin reaches the claude command line by exactly the
  # same route a --model flag does, so it is held to exactly the same closed
  # sets. Doing it here makes this function the single choke point both paths
  # pass through -- there is no way to reach the argv with an unvalidated
  # model or effort.
  validate_model "$RESOLVED_MODEL"
  # shellcheck disable=SC2086  # EFFORT_SET is a word list, split on purpose
  validate_choice --effort "$RESOLVED_EFFORT" $EFFORT_SET
}

derive_allowed_tools() {
  # --allowedTools is derived from the charter's own frontmatter tools:, with
  # Agent(...) reduced to bare Agent (TSD §4.1.6), so auto-approval can never
  # exceed what the charter already grants. The frontmatter is written
  # comma-space separated ("Read, Write, Edit"); this must collapse to a
  # comma-only single token (TSD §4.1.8 revised) because the claude argv is
  # now typed into the terminal quote-free via a space-joined command line —
  # an internal space here would otherwise split into extra shell words.
  #
  # A whole-server MCP grant (mcp__<server>, with no second "__" naming a
  # tool) is left out (TSD §2.38, D28). The seat can still call that
  # server's tools, but under acceptEdits each call prompts: only tools named
  # one by one are pre-approved.
  local persona="$1" charter="$HOME/.claude/agents/$1.md" tools_line
  tools_line="$(frontmatter_value "$charter" tools)"
  printf '%s' "$tools_line" | sed -E 's/Agent\([^)]*\)/Agent/g' | sed -E 's/, */,/g' \
    | awk -v RS=, -v ORS= '{ sub(/\n$/, "") } /^mcp__/ && substr($0, 6) !~ /__/ { next } { printf "%s%s", (n++ ? "," : ""), $0 }'
}

create_child_worktree() {
  # Creates a disposable child worktree for this dispatch and returns its
  # absolute path. This is the only branch under which bypassPermissions is
  # ever selected (§4.1.6), and TSD §4.1 does not pin the exact
  # `orca worktree create --json` response shape used here beyond what
  # `orca worktree create --help` documents on this host, so this extraction
  # is defensive: it fails loudly rather than guessing a worktree to target.
  #
  # launcher-fix Part 3 (2026-09-25). `orca worktree create --help`: "If
  # --repo is omitted, Orca infers the repo from the current Orca-managed
  # Resolve the parent repository explicitly before creating a child worktree.
  local parent_selector="$1" name="$2" parent_resp target_repo resp path child_resp child_repo
  if ! parent_resp="$(orca worktree show --worktree "$parent_selector" --json 2>&1)"; then
    fail "--worktree '$parent_selector' does not resolve to a known Orca worktree, so no child worktree was created. Check 'orca worktree list' for valid selectors."
  fi
  target_repo="$(printf '%s' "$parent_resp" | jq -r '.result.worktree.repoId // empty' 2>/dev/null)"
  [[ -n "$target_repo" ]] \
    || fail "--worktree '$parent_selector' resolved, but Orca's answer carries no repoId, so this launcher cannot name the repo the child worktree '$name' belongs in. Refusing rather than letting 'orca worktree create' infer the repo from the current directory, which can select the wrong repository. No worktree was created. Inspect 'orca worktree show --worktree $parent_selector --json'."
  validate_pattern "the --worktree target's repoId, as Orca reported it" "$target_repo" "$REPO_ID_RE" \
    "an Orca repo id: alphanumerics and _ . - only, no colon, no whitespace, no leading dash"
  if ! resp="$(orca worktree create --repo "id:$target_repo" --name "$name" --parent-worktree "$parent_selector" --json 2>&1)"; then
    fail "failed to create child worktree '$name' in repo '$target_repo' from parent '$parent_selector'. Orca's error was: $resp"
  fi
  path="$(printf '%s' "$resp" | jq -r '.result.worktree.path // empty')"
  [[ -n "$path" ]] \
    || fail "orca worktree create for '$name' returned no usable path; refusing to guess a target worktree. Inspect the raw response with 'orca worktree list --json'."
  if ! child_resp="$(orca worktree show --worktree "path:$path" --json 2>&1)"; then
    fail "child worktree '$name' was created at $path, but Orca cannot show it back, so its repo cannot be confirmed. Refusing to launch Claude into it; nothing was recorded. Check it with 'orca worktree show --worktree path:$path --json', and remove it if it is wrong."
  fi
  child_repo="$(printf '%s' "$child_resp" | jq -r '.result.worktree.repoId // empty' 2>/dev/null)"
  assert_child_worktree_repo "$target_repo" "$child_repo" "$path" "$name"
  printf '%s' "$path"
}

assert_child_worktree_repo() {
  # One statement at the call site, so the battery's CWM mutation control can
  # remove exactly the check. $1 = the --worktree target's repoId, $2 = the
  # repoId Orca reports for the new child, $3 = its path, $4 = its name.
  local target_repo="$1" child_repo="$2" path="$3" name="$4"
  if [[ -n "$child_repo" && "$child_repo" == "$target_repo" ]]; then
    return 0
  fi
  fail "child worktree '$name' was created at $path in repo '${child_repo:-<none reported>}', not in the --worktree target's repo '$target_repo'. Refusing to launch Claude into it: a --child-worktree seat runs with bypassPermissions. Nothing was launched and nothing was recorded. Check the stray worktree, then remove it: orca worktree rm --worktree path:$path --force --json"
}

compose_lens_prompt() {
  # TSD §4.1.4: a file containing only the lens body (a leading --- fence, if
  # present, stripped) followed by an identity footer instructing the
  # [Persona × Lens] announcement. No persona body — --agent supplies that —
  # and no --- fence on line 1.
  #
  # Named by a pre-terminal launch id, not the terminal handle: TSD §4.1.8
  # revised builds the whole claude argv (which embeds this file's path)
  # before the terminal exists at all, so no handle is available yet when
  # this file must be written.
  local persona="$1" lens="$2" launch_id="$3"
  local lens_file="$HOME/.claude/lenses/$lens.md"
  [[ -f "$lens_file" ]] \
    || fail "lens '$lens' not found at $lens_file. Run deploy/claude/install.sh, or check the lens name."

  local body
  body="$(awk '
    NR == 1 && /^---$/ { infm = 1; next }
    infm && /^---$/ { infm = 0; next }
    infm { next }
    { print }
  ' "$lens_file")"

  case "$body" in
    "---"*) fail "internal error: composed lens prompt for '$lens' would start with a --- fence." ;;
  esac

  mkdir -p "$PROMPTS_DIR"
  local out="$PROMPTS_DIR/$launch_id.md"
  local persona_cap lens_cap
  persona_cap="$(capitalize "$persona")"
  lens_cap="$(capitalize "$lens")"
  {
    printf '%s\n' "$body"
    printf '\n---\n\n'
    printf 'Announce every reply as **[%s × %s]** at the start of your first line, per the Senate composition doctrine (Agent × Lens).\n' "$persona_cap" "$lens_cap"
  } > "$out"
  printf '%s' "$out"
}

resolve_seat_settings() {
  # D30 (1h.5, TSD 2.40.1 C1'). Sets SEAT_SETTINGS to the one --settings file
  # this seat is launched with, or refuses the launch. $1 is its name inside
  # the published directory: seat-settings.json for a guarded seat (architect,
  # foreman), open-seat-settings.json for every other persona (C16: it carries
  # only permissions.disableAutoMode "disable", so no seat can Shift+Tab into
  # auto). Both are read from the same place by the same rules: the published
  # directory, or the test seam, and nowhere else.
  #
  # Apply connector restrictions using the single published settings file.
  local name="$1" self self_dir pub_canon=""
  if [[ -n "${SENATE_TEST_LIBEXEC_DIR+set}" ]]; then
    # The seam is refused outright when this is the PUBLISHED launcher.
    if ! self="$(resolve_symlink_chain "${BASH_SOURCE[0]}")"; then
      fail "could not resolve this launcher's own path, so SENATE_TEST_LIBEXEC_DIR cannot be vetted; refusing."
    fi
    if ! self_dir="$(cd -P -- "$(dirname -- "$self")" 2>/dev/null && pwd -P)"; then
      fail "could not resolve this launcher's own directory, so SENATE_TEST_LIBEXEC_DIR cannot be vetted; refusing."
    fi
    if [[ -d "$PUBLISHED_LIBEXEC_DIR" ]]; then
      pub_canon="$(cd -P -- "$PUBLISHED_LIBEXEC_DIR" 2>/dev/null && pwd -P || true)"
    fi
    if [[ "$self_dir" == "$PUBLISHED_LIBEXEC_DIR" || ( -n "$pub_canon" && "$self_dir" == "$pub_canon" ) ]]; then
      fail "refusing to start: SENATE_TEST_LIBEXEC_DIR is set, and this is the PUBLISHED launcher ($self). That variable is a test seam for deploy/claude/test-launcher.sh only; the published launcher reads its seat settings files from $PUBLISHED_LIBEXEC_DIR and nowhere else. Unset it."
    fi
    case "$SENATE_TEST_LIBEXEC_DIR" in
      /*) ;;
      *) fail "SENATE_TEST_LIBEXEC_DIR must be an absolute path, got '$SENATE_TEST_LIBEXEC_DIR'." ;;
    esac
    SEAT_SETTINGS="$SENATE_TEST_LIBEXEC_DIR/$name"
  else
    SEAT_SETTINGS="$PUBLISHED_LIBEXEC_DIR/$name"
  fi
  local why="a guarded seat cannot be launched sandboxed"
  [[ "$name" == "seat-settings.json" ]] || why="this seat cannot be launched with auto mode disabled"
  if [[ ! -f "$SEAT_SETTINGS" || ! -r "$SEAT_SETTINGS" ]]; then
    fail "the seat settings file $SEAT_SETTINGS is missing or unreadable, so $why. It is published, root-owned, only by senate-arm.sh from a reviewed origin/main <sha>, either as the bootstrap: gh api -H 'Accept: application/vnd.github.raw+json' 'repos/cadamantidis/the-senate/contents/deploy/claude/senate-arm.sh?ref=<sha>' | sudo /bin/bash -s -- --commit <sha>; or with the published copy run twice (the first run updates senate-arm.sh itself, the second publishes with it): sudo /usr/local/libexec/senate/senate-arm.sh --commit <sha>. Nothing is launched without it."
  fi
  if ! /usr/bin/jq -e 'type == "object"' "$SEAT_SETTINGS" >/dev/null 2>&1; then
    fail "the seat settings file $SEAT_SETTINGS is not a JSON object that /usr/bin/jq can parse; refusing to launch this seat against it. Re-publish with senate-arm.sh."
  fi
}

# The top-level settings keys a guarded seat's project/local settings files
# may not carry. THESE TWO KEYS ARE A BACKSTOP, not the primary control.
# Since the human's 2026-09-25 decision (TSD 2.40.1 C1', probe V10d) a
# guarded seat is launched with --setting-sources user, so project and local
# settings files do not load for it at all. The refusal is kept in case that
# flag's semantics ever change, and covers the two keys that would then do
# the most damage:
#   sandbox          excludedCommands merges from every scope ("no
#                    managed-only lockdown"), so a project file could widen
#                    the seat's own exemptions.
#   disableAllHooks  "Turn off hooks ... at once": E12's kill switch.
# D30 review B (F11) had widened this to ten keys (adding hooks, env,
# permissions, additionalDirectories, apiKeyHelper, enabledPlugins,
# extraKnownMarketplaces, statusLine). That list was dropped with the flag:
# it refused ordinary project settings, among them the human's own main
# checkout's permissions.allow, for no gain once those files are unloadable.
# The list is a deny-list over KEYS: any other project file still launches.
WORKTREE_FORBIDDEN_KEYS='["sandbox","disableAllHooks"]'

check_target_worktree_settings() {
  # D30 (1h.5, TSD 2.40.1 C1'; widened by review B F4, F5, F10; F11's key
  # list narrowed back to two keys by the --setting-sources user decision).
  # A backstop to that flag, which already keeps these files from loading.
  # $1 = the target worktree's absolute path, $2 = the guarded persona.
  # A guarded seat is never launched into a worktree when:
  #   - a settings file Claude Code would load from it carries a key in
  #     WORKTREE_FORBIDDEN_KEYS: the worktree's own .claude/settings.json and
  #     .claude/settings.local.json, AND the MAIN CHECKOUT's
  #     .claude/settings.local.json (Settings doc: "In a worktree, it uses the
  #     file at the main checkout's root"; F4), the main checkout resolved
  #     with `git rev-parse --git-common-dir`;
  #   - such a file exists but is not a regular file (a FIFO would block jq
  #     forever, F10; a directory or a dangling link cannot be read), or
  #     cannot be parsed as a JSON object by /usr/bin/jq: fail closed;
  #   - a project agent definition would outrank ~/.claude/agents/<persona>.md
  #     (priority 3 beats 4) and load WITHOUT the charter's guard hooks (F5):
  #     <worktree or main checkout>/.claude/agents/<persona>.md, or any .md
  #     under either .claude/agents/ (scanned recursively, as Claude Code
  #     does) whose frontmatter declares name: <persona> ("identity comes only
  #     from the name frontmatter field");
  #   - the worktree contains the realpath of ~/.claude/settings.json or
  #     ~/.claude/settings.local.json (a user settings file that is a symlink
  #     into the worktree would be writable by the seat's own sandboxed
  #     subagents: a live disableAllHooks switch, E12).
  # Residual (R-D30d): only the worktree launched into is checked; a seat
  # that later cds elsewhere is not re-checked, and a file added mid-session
  # is E12's deny rules' to refuse.
  local wt="$1" persona="$2" f common="" main="" wt_real
  # A target that is not (yet) a directory holds no settings file and no
  # checkout to resolve; everything below then finds nothing, as before.
  wt_real="$wt"
  if [[ -d "$wt" ]]; then
    wt_real="$(cd -P -- "$wt" 2>/dev/null && pwd -P)" \
      || fail "refusing to launch a guarded seat: the target worktree $wt cannot be resolved."
  fi
  if [[ ! -d "$wt_real" ]]; then
    :
  elif common="$(env -u GIT_DIR -u GIT_COMMON_DIR -u GIT_WORK_TREE -u GIT_CEILING_DIRECTORIES \
        /usr/bin/git -C "$wt_real" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
    case "$common" in
      */.git) main="${common%/.git}" ;;
      *) main="" ;; # a bare repository's worktree: there is no main checkout
    esac
  elif [[ -e "$wt_real/.git" || -L "$wt_real/.git" ]]; then
    fail "refusing to launch a guarded seat: $wt_real is a git checkout but its main checkout cannot be resolved (git rev-parse --git-common-dir failed), so the main checkout's .claude/settings.local.json cannot be checked."
  fi
  local -a files=("$wt_real/.claude/settings.json" "$wt_real/.claude/settings.local.json")
  local -a agent_dirs=("$wt_real/.claude/agents")
  # Each check below is one statement, so the battery's mutation controls can
  # remove exactly one of them.
  [[ -z "$main" || "$main" == "$wt_real" ]] || files+=("$main/.claude/settings.local.json")
  [[ -z "$main" || "$main" == "$wt_real" ]] || agent_dirs+=("$main/.claude/agents")
  for f in "${files[@]}"; do
    check_one_settings_file "$f"
  done
  check_project_agents "$persona" "${agent_dirs[@]}"
  check_user_settings_outside "$wt_real"
  return 0
}

check_one_settings_file() {
  # $1 = a settings file a guarded seat would load. Absent is fine.
  local f="$1" verdict
  [[ -e "$f" || -L "$f" ]] || return 0
  [[ -f "$f" && ! -p "$f" ]] || fail "refusing to launch a guarded seat: $f exists but is not a regular file (a FIFO, a directory, a dangling link...), so what it carries cannot be established. Remove it."
  if ! verdict="$(/usr/bin/jq -r --argjson bad "$WORKTREE_FORBIDDEN_KEYS" 'if type != "object" then "not-object" else ([keys[] as $k | select($bad | index([$k])) | $k] | if length > 0 then "forbidden:" + join(",") else "ok" end) end' "$f" 2>/dev/null)"; then
    fail "refusing to launch a guarded seat: $f exists but /usr/bin/jq cannot parse it, so whether it carries a forbidden key cannot be established. Fix or remove it."
  fi
  case "$verdict" in
    ok) ;;
    forbidden:*)
      fail "refusing to launch a guarded seat: $f carries the forbidden top-level key(s) ${verdict#forbidden:}. A project or local settings file in a guarded seat's worktree or main checkout may carry neither sandbox nor disableAllHooks: the seat loads user settings only (--setting-sources user), and this refusal is the backstop should that ever stop holding, since either key could widen the seat sandbox or switch its hooks off (E12). Remove the key(s)."
      ;;
    *)
      fail "refusing to launch a guarded seat: $f is not a JSON object, so whether it carries a forbidden key cannot be established. Fix or remove it."
      ;;
  esac
  return 0
}

check_project_agents() {
  # $1 = persona, then the .claude/agents directories to scan (F5).
  local persona="$1" d hit rc
  shift
  for d in "$@"; do
    if [[ -e "$d/$persona.md" || -L "$d/$persona.md" ]]; then
      fail "refusing to launch a guarded seat: $d/$persona.md exists. A project agent definition outranks ~/.claude/agents/$persona.md and would load WITHOUT the charter's guard hooks. Remove it."
    fi
    [[ -e "$d" || -L "$d" ]] || continue
    set +e
    hit="$(/usr/bin/grep -rlE --include='*.md' "^name:[[:space:]]*[\"']?${persona}[\"']?[[:space:]]*\$" "$d" 2>/dev/null | /usr/bin/head -n 1)"
    rc="${PIPESTATUS[0]}"
    set -e
    if [[ -n "$hit" ]]; then
      fail "refusing to launch a guarded seat: $hit declares name: $persona. A project agent definition outranks ~/.claude/agents/$persona.md (identity is the name field, wherever the file sits) and would load WITHOUT the charter's guard hooks. Remove it."
    fi
    if [[ "$rc" != 0 && "$rc" != 1 ]]; then
      fail "refusing to launch a guarded seat: $d could not be scanned for an agent named $persona (grep exited $rc). Fix its permissions or remove it."
    fi
  done
  return 0
}

check_user_settings_outside() {
  # $1 = the target worktree's physical path. Neither user settings file may
  # resolve to a path inside it.
  local wt_real="$1" f rp
  for f in "$HOME/.claude/settings.json" "$HOME/.claude/settings.local.json"; do
    [[ -e "$f" || -L "$f" ]] || continue
    rp="$(/bin/realpath -- "$f" 2>/dev/null)" || rp=""
    if [[ -z "$rp" ]]; then
      fail "refusing to launch a guarded seat: $f cannot be resolved (a dangling link?), so whether it lives inside the target worktree cannot be established."
    fi
    if [[ "$rp" == "$wt_real" || "$rp" == "$wt_real"/* ]]; then
      fail "refusing to launch a guarded seat: $f resolves to $rp, INSIDE the target worktree $wt_real. The seat's sandboxed subagents can write the worktree, so they could rewrite a user settings file every session loads (disableAllHooks, E12). Launch into another worktree, or move the file out."
    fi
  done
  return 0
}

compose_spec_argv() {
  # harness-quality TSD §5 B7. $1 = persona, $2 = spec, $3 = a file this
  # function WRITES with the composer's own `interactive_argv` array, one
  # element per line (the house whole-line-slurp idiom used elsewhere in this
  # file, e.g. cmd_close), $4 = a fresh directory this launcher created, passed
  # to the composer as --out. Those elements ("--agents", "$(cat <file>)",
  # "--agent", "<persona>-<spec>", and --allowedTools <mcp tools> when the
  # spec grants any) splice into the claude argv IN PLACE OF the plain
  # --agent "$persona" this launcher otherwise builds -- never both.
  #
  # launcher-fix Part 1 (2026-09-25): --mode interactive. Interactive claude
  # accepts --agents only as the JSON text itself, not a file path (a file
  # path is accepted only with --print). The composer's default (headless)
  # argv carries the bare path, and a claude given it exits at startup. Its
  # interactive_argv carries "$(cat <file>)" instead, which the terminal's
  # own shell substitutes once, as data. That keeps the typed command line
  # short: a composed charter is ~30 KB, and a line that long takes about a
  # minute to type into the login shell (measured). Also sets
  # COMPOSED_AGENTS_FILE, the composer's own `agents_file`, which
  # validate_agents_substitution compares the element against.
  #
  # FAILS CLOSED. A non-zero exit from the composer, or a 0 exit that carries
  # no usable non-empty `interactive_argv` array, is a loud fail() naming the
  # composer's own stderr (or the raw response, when the response itself is
  # the defect).
  # This launcher NEVER falls back to an unspecialized launch on a
  # composition failure: a caller who asked for --spec example and silently
  # got a plain researcher would not know its tool grants and known-facts
  # never arrived.
  #
  # D30, SECOND FENCE. cmd_launch already refuses --spec for architect and
  # foreman before any orca call. This repeats the refusal here, ahead of the
  # first read of AGENT_COMPOSE_SH, so that no future call path can execute a
  # composer, default or overridden, for a guarded seat. The battery's M12
  # removes both fences and shows the composer then runs.
  local persona="$1" spec="$2" out_file="$3" out_dir="$4"
  case "$persona" in
    architect|foreman) fail "internal: compose_spec_argv was reached for the guarded seat '$persona'. --spec is not available for guarded seats under D30, and no composer is ever run for one (AGENT_COMPOSE_SH was not consulted)." ;;
  esac
  [[ -x "$AGENT_COMPOSE_SH" ]] \
    || fail "the agent composer '$AGENT_COMPOSE_SH' does not exist or is not executable. Set AGENT_COMPOSE_SH to override its path (test-only seam), or install the dispatch skill so --spec has a composer to call."

  local compose_stdout compose_stderr_file
  compose_stderr_file="$(mktemp)" || fail "could not create a temp file for the composer's stderr."
  if ! compose_stdout="$("$AGENT_COMPOSE_SH" "$persona" --spec "$spec" --mode interactive --out "$out_dir" 2>"$compose_stderr_file")"; then
    local compose_err
    compose_err="$(cat "$compose_stderr_file")"
    rm -f "$compose_stderr_file"
    fail "agent-compose.sh failed composing persona '$persona' with --spec '$spec' --mode interactive: $compose_err (a composer that predates --mode interactive fails here; update the composer to a compatible version)"
  fi
  rm -f "$compose_stderr_file"

  # `jq -e`: a false/null last output is a non-zero jq exit -- exactly the
  # closed-set positive check DEF-3 uses everywhere else in this file,
  # applied here to the composer's own response rather than to a
  # caller-supplied flag. It must be a non-empty array of strings, none
  # carrying a newline, so the one-element-per-line file below cannot split
  # or merge elements.
  if ! printf '%s' "$compose_stdout" | jq -e '.interactive_argv | type == "array" and length > 0 and all(.[]; type == "string" and (test("\n") | not))' >/dev/null 2>&1; then
    fail "agent-compose.sh exited 0 for persona '$persona' spec '$spec' but printed no usable 'interactive_argv' array (a non-empty array of single-line strings). Raw output: $compose_stdout"
  fi
  printf '%s' "$compose_stdout" | jq -r '.interactive_argv[]' >"$out_file"
  COMPOSED_AGENTS_FILE="$(printf '%s' "$compose_stdout" | jq -r '.agents_file // empty')"
}

validate_agents_substitution() {
  # launcher-fix Part 1. The ONE element exempt from assert_quote_free_argv
  # and from shell_quote is the value right after the composer's --agents.
  # It is emitted UNQUOTED, so the terminal's shell runs the substitution in
  # it. Exempt only after this positive check (DEF-3's discipline: match,
  # don't deny-list). $1 = the element. Reads AGENTS_SUBST_DIR (the --out
  # directory cmd_launch created), COMPOSED_AGENTS_FILE, and
  # AGENTS_SUBST_PERSONA / AGENTS_SUBST_SPEC.
  #
  # The element must equal, byte for byte, "$(cat <agents_file>)" -- the
  # exact text agent_compose.py emits (f'"$(cat {shlex.quote(path)})"', and
  # shlex.quote leaves a path of only [A-Za-z0-9._/-] bare). And
  # <agents_file> must be the composer's own reported file, named
  # agents-<persona>-<spec>-<digits>.json directly inside AGENTS_SUBST_DIR,
  # with no byte outside [A-Za-z0-9._/-]. So no quote, space, $, backtick,
  # semicolon or second substitution can appear anywhere in it. Then the file
  # itself must be a regular file, not a symlink, holding one JSON object.
  local v="$1" file="$COMPOSED_AGENTS_FILE" dir="$AGENTS_SUBST_DIR" base
  [[ -n "$file" ]] || fail "the composer reported no agents_file, so its --agents element cannot be checked against it. Refusing to launch; nothing was created."
  [[ "$file" =~ ^/[A-Za-z0-9._/-]+$ ]] || fail "the composer's agents_file [$file] is not an absolute path of only A-Z a-z 0-9 . _ / - characters. Refusing to launch; nothing was created."
  [[ "$(dirname "$file")" == "$dir" ]] || fail "the composer's agents_file [$file] is not directly inside the --out directory this launcher created ($dir). Refusing to launch; nothing was created."
  base="$(basename "$file")"
  [[ "$base" =~ ^agents-${AGENTS_SUBST_PERSONA}-${AGENTS_SUBST_SPEC}-[0-9]+\.json$ ]] || fail "the composer's agents_file is named [$base], not agents-${AGENTS_SUBST_PERSONA}-${AGENTS_SUBST_SPEC}-<digits>.json. Refusing to launch; nothing was created."
  [[ "$v" == "\"\$(cat $file)\"" ]] || fail "the composer's --agents element [${v:0:200}] is not exactly \"\$(cat $file)\". It is typed unquoted into the terminal's shell, so anything but that exact text is refused. Refusing to launch; nothing was created."
  [[ -f "$file" && ! -L "$file" ]] || fail "the composer's agents_file [$file] is missing, a symlink, or not a regular file. Refusing to launch; nothing was created."
  jq -e -s 'length == 1 and (.[0] | type == "object")' "$file" >/dev/null 2>&1 || fail "the composer's agents_file [$file] does not hold exactly one JSON object. Interactive claude would reject it. Refusing to launch; nothing was created."
}

assert_quote_free_argv() {
  # Keep argument validation alongside shell quoting so each input must meet
  # its own field contract before it can reach the terminal.
  #
  # A consequence worth knowing: a $HOME containing a space now fails this
  # launcher loudly, but only conditionally -- the composed lens prompt-file
  # path (built under STATE_DIR, which falls back to $HOME/.local/state) is
  # the ONLY env-derived element that ever reaches this argv, so the failure
  # occurs only when a lens is used AND XDG_STATE_HOME is unset. Without a
  # lens, or with XDG_STATE_HOME set, a space in $HOME never reaches argv and
  # this launcher runs unaffected. Loud and naming the cause, when it does
  # fire, is the intended direction for every precondition in this file.
  #
  # launcher-fix Part 1 (2026-09-25): ONE EXEMPTION, BY POSITION. $1 is the
  # argv index of the value right after the composer's own --agents, or -1
  # when there is none. cmd_launch sets it only from the composer's
  # interactive_argv, never from anything on this launcher's command line
  # (--agents is not an option here, and the dangerous-flag check refuses it
  # inside a value). That element is "$(cat <file>)", which must reach the
  # terminal's shell unquoted to be substituted, so it cannot pass the checks
  # below. It is not trusted for being exempt: it must match the composer's
  # exact form (validate_agents_substitution), and its predecessor must be
  # exactly --agents. Every other element keeps every check below.
  local exempt="$1"; shift
  local a i=0 prev=""
  for a in "$@"; do
    if [[ "$i" -eq "$exempt" ]]; then
      [[ "$prev" == "--agents" ]] \
        || fail "internal error: the argv element exempted as the composer's --agents value (index $i) does not follow --agents (it follows [$prev]). Refusing to launch."
      validate_agents_substitution "$a"
      prev="$a"; i=$((i + 1))
      continue
    fi
    case "$a" in
      *\"*|*\'*)
        fail "claude argv element [$a] contains a quote character, which breaks the quote-free invariant the launch sequence depends on (TSD section 4.1.8 step 1). Refusing to launch."
        ;;
      *\\*)
        fail "claude argv element [$a] contains a backslash, which cannot be relied on to survive the launch sequence intact (DEF-3, step 1 widened). Refusing to launch."
        ;;
      *[[:space:]]*)
        fail "claude argv element [$a] contains whitespace. An embedded space is exactly how DEF-3 spliced an extra claude flag into a launched worker, so this is refused rather than quoted around (DEF-3, step 1 widened). Refusing to launch."
        ;;
    esac
    prev="$a"; i=$((i + 1))
  done
}

# Flags that must never appear on the bind argv this launcher composes, and
# why each one. Held as a list so assert_bind_argv checks them all uniformly
# rather than reading as four separate special cases:
#   --agent   Create a session. Binding requires an existing terminal.
#   --model   } O10, confirmed against the live CLI: "--effort requires
#   --effort  } --model. Neither can combine with --terminal." Sizing stays on
#             the `claude` argv this launcher already builds, where it is
#             validated against a closed set.
#   --repo    O26, confirmed against the live CLI: --repo is a creation-only
#             flag, "rejected for current/existing worktrees". The worktree
#             is selected by resolved absolute path instead.
BIND_FORBIDDEN_FLAGS="--agent --model --effort --repo"

assert_bind_argv() {
  # The Phase 1d invariant, ASSERTED IN CODE rather than stated in a comment
  # (that is the entire reason the bind moved into this file): the composed
  # `worker-start` argv must carry --terminal with the handle THIS launch just
  # created, and must not carry any BIND_FORBIDDEN_FLAGS element.
  #
  # It checks argv ELEMENTS by exact equality, not the joined string by
  # substring -- an element-wise check is what a text-prefix allow-list could
  # not do, and matching on the joined text here would reproduce the same
  # defect one layer down (a free-text value containing "--agent" would trip
  # a substring check, while a real --agent element spelled differently could
  # slip past one).
  local handle="$1"; shift
  local a flag prev="" saw_terminal=0
  for a in "$@"; do
    for flag in $BIND_FORBIDDEN_FLAGS; do
      if [[ "$a" == "$flag" ]]; then
        fail "internal error: the composed worker-start argv contains '$flag', which this launcher must never pass on a bind (see BIND_FORBIDDEN_FLAGS). Refusing to issue it. Nothing has been bound."
      fi
    done
    if [[ "$prev" == "--terminal" ]]; then
      if [[ "$a" != "$handle" ]]; then
        fail "internal error: the composed worker-start argv passes --terminal '$a', which is not the handle this launch created ('$handle'). Refusing to issue it. Nothing has been bound."
      fi
      saw_terminal=1
    fi
    prev="$a"
  done
  if [[ "$saw_terminal" -ne 1 ]]; then
    fail "internal error: the composed worker-start argv does not pass --terminal with the handle this launch created ('$handle'). Without it, worker-start would create a new session instead of binding the checked terminal. Refusing to issue it. Nothing has been bound."
  fi
}

# Flags that must never appear on the `orca terminal send` argv cmd_send
# composes, and why each one. Same shape and same purpose as
# BIND_FORBIDDEN_FLAGS above -- read from `orca terminal send --help` on the
# installed CLI, not from memory:
#   --interrupt    sends the payload as an interrupt-style input rather than
#                  a chat turn. A handoff is prose delivered to a running
#                  seat, never a signal into it; this launcher has no reason
#                  to be able to interrupt a peer at all.
#   --pairing-code } both retarget WHICH RUNTIME the call is resolved against.
#   --environment  } The membership test below establishes that a handle is a
#                  persona seat in THIS launcher's state file, i.e. on this
#                  runtime -- and a handle is only meaningful relative to the
#                  runtime that issued it. Re-pointing the call elsewhere
#                  would make that check answer a question about one runtime
#                  and act on another.
SEND_FORBIDDEN_FLAGS="--interrupt --pairing-code --environment"

assert_send_argv() {
  # The cmd_send invariant, ASSERTED IN CODE for the same reason
  # assert_bind_argv asserts the Phase 1d one rather than stating it in a
  # Require the explicit terminal handle already verified by the launcher.
  #
  # Element-wise exact equality, never a substring of a joined string, for
  # the reason assert_bind_argv gives: free text -- and --text's value here
  # is free text by design -- can contain any flag spelling, so a substring
  # check would both false-positive on prose and false-negative on a real
  # flag element.
  local handle="$1" text="$2"; shift 2
  local a flag prev="" saw_terminal=0 saw_text=0
  for a in "$@"; do
    for flag in $SEND_FORBIDDEN_FLAGS; do
      if [[ "$a" == "$flag" ]]; then
        fail "internal error: the composed 'orca terminal send' argv contains '$flag', which this launcher must never pass on a handoff (see SEND_FORBIDDEN_FLAGS). Refusing to issue it. Nothing has been sent."
      fi
    done
    if [[ "$prev" == "--terminal" ]]; then
      if [[ "$a" != "$handle" ]]; then
        fail "internal error: the composed 'orca terminal send' argv passes --terminal '$a', which is not the handle whose persona row this launcher verified ('$handle'). Refusing to issue it. Nothing has been sent."
      fi
      saw_terminal=1
    fi
    if [[ "$prev" == "--text" ]]; then
      if [[ "$a" != "$text" ]]; then
        fail "internal error: the composed 'orca terminal send' argv passes a --text value that is not the one this launcher validated. Refusing to issue it. Nothing has been sent."
      fi
      saw_text=1
    fi
    prev="$a"
  done
  if [[ "$saw_terminal" -ne 1 ]]; then
    fail "internal error: the composed 'orca terminal send' argv does not pass --terminal with the verified handle ('$handle'). Without it, 'orca terminal send' delivers to the ACTIVE terminal of the current worktree instead -- a terminal this launcher has verified nothing about, which is precisely what the persona-membership check exists to prevent. Refusing to issue it. Nothing has been sent."
  fi
  if [[ "$saw_text" -ne 1 ]]; then
    fail "internal error: the composed 'orca terminal send' argv does not pass --text with the validated text. Refusing to issue it. Nothing has been sent."
  fi
}

# --- launcher-fix Part 2: is THE Claude this launch started running here? ---
#
# Evidence 4 (2026-09-25): a launch whose claude exited at startup was still
# recorded, and `send` typed a brief into the bare zsh left behind. It
# aborted only on a glob error. Measured live, orca 1.4.211, claude 2.1.282:
#   - `terminal wait --for tui-idle` answers satisfied:true, status running,
#     on the bare prompt a dead claude leaves. Not evidence.
#   - `terminal show` keeps agentIdentity "claude" after claude has exited.
#     Necessary, not sufficient.
#   - `terminal read --screen` keeps claude's banner and input-box rules on
#     screen above the shell prompt after exit. Not evidence either.
#   - `worktree ps --json` lists `agents[]` rows fed by Orca's claude hooks,
#     keyed by paneKey "<tabId>:<leafId>". A pane has a claude row while
#     claude runs, none if it died at startup, and the row goes when claude
#     exits cleanly. But the row carries no pid or session id, so it cannot
#     say WHICH claude: a SIGKILLed claude leaves a stale row, and a bare
#     `claude` typed into a dead seat's pane brings one back (PR #35 review).
#   - `diagnostics memory --json` lists, per pane (same paneKey), the pid of
#     the pane's session root (/usr/bin/login). Beneath it, `ps` shows
#     login -> zsh -> claude, and the claude leads the process group that
#     holds the tty's foreground (pgid == tpgid, stat S+). Typed input goes
#     to that group.
# So the check binds to ONE PROCESS. At launch it finds exactly one claude
# that descends from the pane's session pid, leads its own process group,
# holds the tty's foreground and is not stopped. It records that claude's
# pid and start time ("<pid>@<lstart>") as the state row's seventh field.
# Before `send` and `bind`, the same derivation must yield exactly the
# recorded identity, and Orca's agent row must still exist. That refuses a
# killed claude (gone), a claude typed in later (another pid or start time),
# a reused pid (another start time) and a suspended one (not foreground).
# WHAT IS LEFT: the window between this check and Orca delivering the text.
# `orca terminal send` has no "only if this process is foreground" option,
# so a claude that exits in that window still gets the line typed into the
# shell. The check runs as the last step before the send to keep that window
# to one orca call. The check also depends on Orca's claude hooks being
# installed ('orca agent hooks status'); without them every seat fails
# closed here.

seat_claude_identity() {
  # $1 = handle, $2 = seconds to keep polling (0 = look once). On success
  # prints the running claude's identity "<pid>@<lstart>" and returns 0.
  # Otherwise prints the reason (for the caller's fail message) and returns
  # 1. Never calls fail(): it runs inside $(...).
  local handle="$1" timeout_s="$2" show ident tab leaf pane ps found truncated diag spid snap problem start
  [[ "$timeout_s" =~ ^[0-9]+$ ]] || { printf 'the seat-check timeout %s is not a whole number of seconds' "$timeout_s"; return 1; }
  [[ "$SEAT_VERIFY_POLL_INTERVAL_S" =~ ^[0-9]+$ ]] || { printf 'SEAT_VERIFY_POLL_INTERVAL_S %s is not a whole number of seconds' "$SEAT_VERIFY_POLL_INTERVAL_S"; return 1; }
  if ! show="$(orca terminal show --terminal "$handle" --json 2>&1)"; then
    printf "'orca terminal show' failed for it (%s)" "${show:0:300}"
    return 1
  fi
  ident="$(printf '%s' "$show" | jq -r '.result.terminal.agentIdentity // empty' 2>/dev/null)"
  tab="$(printf '%s' "$show" | jq -r '.result.terminal.tabId // empty' 2>/dev/null)"
  leaf="$(printf '%s' "$show" | jq -r '.result.terminal.leafId // empty' 2>/dev/null)"
  if [[ "$ident" != "claude" ]]; then
    printf "Orca reports agentIdentity '%s' for it, not 'claude', so claude never ran in it" "$ident"
    return 1
  fi
  if [[ -z "$tab" || -z "$leaf" ]]; then
    printf "Orca returned no tabId/leafId for it, so its pane cannot be looked up"
    return 1
  fi
  pane="$tab:$leaf"
  start=$SECONDS
  while :; do
    problem=""
    truncated="false"
    # (a) Orca's hook-fed agent row for the pane.
    found=""
    if ps="$(orca worktree ps --json 2>&1)"; then
      found="$(printf '%s' "$ps" | jq -r --arg pk "$pane" '[.result.worktrees[]?.agents[]? | select(.paneKey == $pk and .agentType == "claude")] | length' 2>/dev/null)"
      truncated="$(printf '%s' "$ps" | jq -r '.result.truncated // false' 2>/dev/null)"
    fi
    if ! [[ "$found" =~ ^[1-9][0-9]*$ ]]; then
      problem="Orca has no live claude agent for its pane ($pane) in 'orca worktree ps --json'"
      if [[ "$truncated" == "true" ]]; then
        problem="$problem -- that listing was truncated, so the row may exist but was not returned"
      fi
      problem="$problem. A claude that exited or died at startup leaves exactly this, with a bare shell in its place. If Orca's claude hooks are off ('orca agent hooks status'), every seat looks like this"
    fi
    # (b) The pane's session pid, from Orca, and (c) the one foreground
    # claude beneath it, from ps.
    if [[ -z "$problem" ]]; then
      spid=""
      if diag="$(orca diagnostics memory --json 2>&1)"; then
        spid="$(printf '%s' "$diag" | jq -r --arg pk "$pane" '[.result.worktrees[]?.sessions[]? | select(.paneKey == $pk) | .pid] | if length == 1 then .[0] else empty end' 2>/dev/null)"
      fi
      if ! [[ "$spid" =~ ^[1-9][0-9]*$ ]]; then
        problem="'orca diagnostics memory --json' names no single session pid for its pane ($pane), so the claude process in it cannot be identified"
      else
        snap="$(LC_ALL=C ps -axo pid=,ppid=,pgid=,tpgid=,stat=,lstart=,comm= 2>/dev/null | awk -v s="$spid" '
          NF >= 11 {
            p = $1; pp[p] = $2; pg[p] = $3; tp[p] = $4; st[p] = $5
            ls[p] = $6 "_" $7 "_" $8 "_" $9 "_" $10
            c = $11; for (i = 12; i <= NF; i++) c = c " " $i
            n = split(c, parts, "/"); cm[p] = parts[n]; order[++k] = p
          }
          END {
            f = 0
            for (j = 1; j <= k; j++) {
              p = order[j]
              if (cm[p] != "claude" || st[p] ~ /[TZ]/ || pg[p] != p || tp[p] != p) continue
              q = p; h = 0; ok = 0
              while (h < 64 && q != "" && q != "0" && q != "1") { q = pp[q]; h++; if (q == s) { ok = 1; break } }
              if (ok) { f++; id = p "@" ls[p] }
            }
            if (f == 1) print id; else print "count=" f
          }')"
        if [[ "$snap" =~ ^[1-9][0-9]*@[A-Za-z0-9_:]+$ ]]; then
          printf '%s' "$snap"
          return 0
        fi
        problem="no single running, foreground claude process descends from its pane's session pid $spid (ps found ${snap:-nothing}): claude has exited, been killed or suspended, and the pane's shell would receive typed input"
      fi
    fi
    if (( SECONDS - start >= timeout_s )); then
      break
    fi
    sleep "$SEAT_VERIFY_POLL_INTERVAL_S"
  done
  printf '%s' "$problem"
  return 1
}

assert_composed_tools_named_by_agent() {
  # A composed selection can keep tools already granted by its charter.
  # Additional tools must name an exact tool on a server in its definition.
  # $1 = the --allowedTools value (already ALLOWED_TOOLS_RE-checked), $2 =
  # the agent name, $3 = the charter-derived list (comma-separated, may be
  # empty). Reads COMPOSED_AGENTS_FILE, which step 1 validated.
  local tools="$1" agent="$2" charter_tools="$3" file="$COMPOSED_AGENTS_FILE" servers server entry tool matched
  local -a named=() entries=()
  servers="$(jq -r --arg a "$agent" '
    if (.[$a] | type) == "object"
       and (.[$a].mcpServers | type) == "array"
       and (.[$a].mcpServers | length) > 0
       and all(.[$a].mcpServers[]; type == "string")
    then .[$a].mcpServers[] else empty end' "$file" 2>/dev/null)" || servers=""
  [[ -n "$servers" ]] || fail "the composer's --allowedTools [$tools] pre-approves tools, but the composed agent '$agent' in $file does not name its MCP servers as a list of server names (mcpServers). Only an exact mcp__<server>__<tool> on a server that agent names may be pre-approved. Refusing to launch; nothing was created."
  while IFS= read -r server; do
    [[ "$server" =~ ^[A-Za-z0-9-]+(_[A-Za-z0-9-]+)*$ ]] || fail "the composed agent '$agent' names an MCP server [$server] in mcpServers that is not a plain server name (letters, digits, '-', single '_'). Refusing to launch; nothing was created."
    named+=("$server")
  done <<< "$servers"
  IFS=',' read -r -a entries <<< "$tools"
  for entry in "${entries[@]}"; do
    [[ ",$charter_tools," == *",$entry,"* ]] && continue
    matched=0
    for server in "${named[@]}"; do
      [[ "$entry" == "mcp__${server}__"* ]] || continue
      tool="${entry#"mcp__${server}__"}"
      if [[ "$tool" =~ ^[A-Za-z0-9-]+(_[A-Za-z0-9-]+)*$ ]]; then
        matched=1
        break
      fi
    done
    [[ "$matched" -eq 1 ]] || fail "the composer's --allowedTools entry [$entry] is not an exact mcp__<server>__<tool> name on a server the composed agent '$agent' names in mcpServers ($(IFS=,; printf '%s' "${named[*]}")). Whole-server grants (mcp__<server>), built-in tools (Bash, Read, ...) and other servers' tools are refused: a --spec seat may pre-approve only single tools of its own definition's MCP servers, or tools its persona's charter already pre-approves. Refusing to launch; nothing was created."
  done
}

cleanup_agents_dir() {
  # launcher-fix nit N1: the composer's --out directory holds a ~30 KB copy of
  # the charter. It is removed once the seat check passes (the shell read
  # the file when the typed line ran, before claude started) and, through
  # the EXIT trap cmd_launch sets, on every refusal path after it exists.
  # SENATE_AGENTS_DIR is never taken from the environment (it is reset at
  # the top of this file), so this only ever removes this launch's own
  # mktemp -d directory; on a launch without --spec it is empty.
  if [[ -n "${SENATE_AGENTS_DIR:-}" && -d "$SENATE_AGENTS_DIR" ]]; then
    rm -rf "$SENATE_AGENTS_DIR"
  fi
  SENATE_AGENTS_DIR=""
}

verify_claude_seat_at_launch() {
  # Called once, after the tui-idle wait and BEFORE the state row is written,
  # so a dead seat is never recorded and so can never be sent to. Sets
  # SEAT_IDENTITY, which step 6 records. One statement at the call site, so
  # the battery's DSM1 mutation control can remove exactly this check.
  # $1 = handle, $2 = the lens prompt file (or ""), $3 = the child worktree
  # this launch created (or "").
  local handle="$1" prompt_file="$2" child_path="$3" problem screen_tail child_note=""
  if SEAT_IDENTITY="$(seat_claude_identity "$handle" "$SEAT_VERIFY_TIMEOUT_S")"; then
    return 0
  fi
  problem="$SEAT_IDENTITY"
  SEAT_IDENTITY=""
  # The terminal is about to be closed, so keep the last lines of its screen
  # (claude's own startup error, usually) for the message below.
  screen_tail="$(orca terminal read --terminal "$handle" --screen --json 2>/dev/null \
    | jq -r '[.result.terminal.tail[]? | select(test("\\S"))] | .[-6:] | join(" | ")' 2>/dev/null || true)"
  orca terminal close --terminal "$handle" --tab --json >/dev/null 2>&1 || true
  if [[ -n "$prompt_file" && -f "$prompt_file" ]]; then
    rm -f "$prompt_file"
  fi
  if [[ -n "$child_path" ]]; then
    child_note=" The child worktree this launch created, $child_path, was left in place; remove it once you have read the error: orca worktree rm --worktree path:$child_path --force --json"
  fi
  fail "terminal $handle reached tui-idle but is not running Claude: $problem. Claude most likely rejected its argv and exited at startup. This launcher closed terminal $handle and recorded nothing, so nothing can be sent into the shell it left.$child_note Its screen ended: ${screen_tail:-<unreadable>}"
}

verify_recorded_claude_seat() {
  # Called right before `orca terminal send` (cmd_send) and before the
  # worker-start bind (cmd_bind), after the membership test. The seat's
  # claude must be the very process recorded at launch. Looks once: a live
  # seat already has its row. One statement at each call site, for the
  # battery's DSM2/DSM3 mutation controls. $1 = handle, $2 = persona,
  # $3 = what is refused, for the message ("send" or "bind").
  local handle="$1" persona="$2" what="$3" recorded actual nothing
  nothing="Nothing was sent -- no orca terminal send was issued."
  [[ "$what" == "bind" ]] && nothing="Nothing was bound -- no orca worker-start was issued."
  recorded="$(recorded_identity_for_handle "$handle")"
  if [[ -z "$recorded" || "$recorded" == "-" ]]; then
    fail "refusing to $what: terminal $handle is recorded as a $persona seat, but its row carries no claude process identity (it was written by a launcher older than this check, or is corrupt), so this launcher cannot tell its claude from a shell or another claude. $nothing Close it with 'senate-launch.sh close --handle $handle' and launch a fresh seat."
  fi
  if ! actual="$(seat_claude_identity "$handle" 0)"; then
    fail "refusing to $what: terminal $handle is recorded as a $persona seat, but it is not running Claude now: $actual. A line delivered into the shell left behind would run as a shell command. $nothing Close it with 'senate-launch.sh close --handle $handle' and launch a fresh seat."
  fi
  if [[ "$actual" != "$recorded" ]]; then
    fail "refusing to $what: terminal $handle is recorded as a $persona seat whose claude was process $recorded, but the claude now in its foreground is $actual. That is not the claude this launcher started with the $persona charter (it may be a bare 'claude' typed into the pane after the seat died). $nothing Close it with 'senate-launch.sh close --handle $handle' and launch a fresh seat."
  fi
}

recorded_persona_for_handle() {
  # DEF-2: $TERMINALS_FILE is parsed with `awk -F'\t'`, never with `read` --
  # see cmd_close for the full account of why a tab is IFS whitespace and
  # what that silently does to field alignment. Prints the persona field of
  # the LAST row recording this handle, or nothing if there is no such row.
  # Rows that do not parse to exactly 6 fields are ignored, exactly as
  # cmd_close and cmd_list ignore them: a malformed row is not evidence that
  # a handle is a persona seat.
  local handle="$1"
  awk -F'	' -v want="$handle" '
    NF != 6 && NF != 7 { next }
    $2 == want { p = $3 }
    END { if (p != "") print p }
  ' "$TERMINALS_FILE"
}

recorded_identity_for_handle() {
  # Field 7, the "<pid>@<lstart>" of the claude process cmd_launch verified.
  # Same last-row-wins read. A six-field row (written before this field
  # existed) prints nothing, and send and bind refuse it.
  local handle="$1"
  awk -F'	' -v want="$handle" '
    NF != 6 && NF != 7 { next }
    $2 == want { i = (NF == 7 ? $7 : "") }
    END { if (i != "") print i }
  ' "$TERMINALS_FILE"
}

recorded_worktree_for_handle() {
  # The same read as recorded_persona_for_handle, on field 5 -- the resolved
  # absolute worktree path cmd_launch wrote when it created the terminal. Same
  # NF == 6 discipline, same "last row wins", same `awk -F'\t'` and never
  # `read` (DEF-2).
  #
  # This is what lets cmd_bind supply `worker-start --worktree` without asking
  # the caller for it. The flag is mandatory when reusing --terminal ("When
  # reusing --terminal, pass --worktree for that terminal", live --help), and
  # taking it from the caller would reintroduce precisely the argv-semantic
  # claim the state file exists to replace: "this path is that terminal's
  # worktree" would be the caller's assertion instead of this launcher's own
  # record of what it created.
  local handle="$1"
  awk -F'	' -v want="$handle" '
    NF != 6 && NF != 7 { next }
    $2 == want { w = $5 }
    END { if (w != "") print w }
  ' "$TERMINALS_FILE"
}

bind_task_to_terminal() {
  # Phase 1d. Binds an already-existing Task to a terminal, and prints the
  # dispatch id.
  #
  # TWO CALLERS, ONE BIND. cmd_launch calls it with origin=launch, after the
  # launch sequence has fully succeeded, so on failure the terminal is already
  # recorded in $TERMINALS_FILE and is closeable by `senate-launch.sh close
  # --handle`. cmd_bind calls it with origin=repair, against a terminal that
  # was already running and already recorded (F10 / REQ-F10-5). origin changes
  # NOTHING about what is done -- same argv, same assertions, same retry -- it
  # changes only how the failures narrate what is still running, because a
  # bind failure's entire cost is ambiguity about that.
  #
  # No shell_quote() here, deliberately, and this is not an omission: quoting
  # through that helper exists for the single `orca terminal create --command`
  # STRING, which is executed through a shell. This is a direct `orca` argv
  # from this bash script -- the same shape as cmd_close's `orca terminal
  # close --terminal "$h"` -- so bash's own quoting applies and running the
  # value through shell_quote would inject literal quote characters INTO it.
  # The value's safety comes from TASK_ID_RE, which is where it belongs.
  # persona is taken as an explicit parameter, not read out of the caller's
  # scope: bash's dynamic scoping would make a caller `local` visible here,
  # but under `set -u` that turns a future refactor of the caller into an
  # unbound-variable abort inside a failure path.
  local task_id="$1" handle="$2" worktree_path="$3" persona="$4" origin="$5"
  local resp dispatch_id state

  # The failure openings below name what DID succeed, and that differs by
  # caller. The launch-path wording is held BYTE-IDENTICAL to what it has
  # always been (REQ-F10-4: exhausting the retries must preserve today's
  # failure verbatim); the repair-path wording is new and says plainly that
  # this invocation created nothing and left the terminal alone.
  local lead_failed lead_exited0 lead_dispatched lead_recovery
  case "$origin" in
    launch)
      lead_failed="the launch SUCCEEDED but the bind FAILED."
      lead_exited0="the launch SUCCEEDED and 'orca orchestration worker-start' exited 0,"
      lead_dispatched="the launch SUCCEEDED and the bind returned"
      lead_recovery="Close the orphaned terminal with 'senate-launch.sh close --handle $handle', or bind it yourself once the cause is fixed."
      ;;
    repair)
      lead_failed="the repair bind FAILED."
      lead_exited0="'orca orchestration worker-start' exited 0,"
      lead_dispatched="the repair bind returned"
      lead_recovery="This command created nothing and closed nothing: terminal $handle is exactly as it was. Fix the cause and re-run 'senate-launch.sh bind --handle $handle --task $task_id', or close it with 'senate-launch.sh close --handle $handle'."
      ;;
    *)
      # Not reachable from argv -- origin is set by this file's own two call
      # sites, never by a caller. It is asserted anyway because a future third
      # call site that forgets it would otherwise fail with an empty opening
      # sentence, in the failure path, where the message is the whole product.
      fail "internal error: bind_task_to_terminal was called with origin '$origin', which is neither 'launch' nor 'repair'. Nothing was bound."
      ;;
  esac

  # Selected by resolved absolute path rather than by the caller's selector.
  # `worker-start` requires --worktree when reusing --terminal ("When reusing
  # --terminal, pass --worktree for that terminal", live --help), and the
  # resolved path is a local fact about the terminal this launcher created and
  # recorded -- whereas re-sending a caller string like `current` or `active`
  # would be a claim about which worktree that is.
  local bind_selector="path:$worktree_path"
  validate_pattern "--worktree (derived: the resolved path of the terminal this launch created)" \
    "$bind_selector" "$WORKTREE_SELECTOR_RE" \
    "an Orca worktree selector: alphanumerics and _ . : / @ , + = - only, no whitespace, no leading dash"
  validate_pattern "--terminal (issued by Orca for the terminal this launch created)" \
    "$handle" "$HANDLE_RE" \
    "an Orca terminal handle: alphanumerics and _ . - only, no whitespace, no leading dash"

  local -a bind_argv=(orchestration worker-start
                      --task "$task_id"
                      --worktree "$bind_selector"
                      --terminal "$handle"
                      --json)
  assert_bind_argv "$handle" "${bind_argv[@]}"

  # REQ-F10-2: bounded retry, and ONLY on the agent_unconfigured-shaped
  # failure. Every other error breaks out on the first attempt and falls
  # straight into the unchanged failure below -- a nonexistent task, a missing
  # Run, a wrong worktree are all permanent, and retrying them would turn a
  # sharp two-second error into a slow one with a worse message.
  #
  # The test is a SUBSTRING match on Orca's combined output, and that is a
  # deliberate, narrow bet rather than an oversight. worker-start's --json
  # failure shape (live --help) contracts stage/failedStage/setup/effects/
  # residualResources, none of which is documented to carry a stable machine
  # code for this condition; the one stable token this session could evidence
  # is the literal text. If Orca later reworks its error vocabulary, this stops
  # retrying and the behaviour degrades to exactly today's single attempt --
  # which is the correct direction to fail, and is why the token is tested
  # against $resp rather than parsed out of a field that may not exist.
  local attempt=1 waited_s=0 rc=0
  while :; do
    rc=0
    resp="$(orca "${bind_argv[@]}" 2>&1)" || rc=$?
    if [[ "$rc" -eq 0 ]]; then break; fi
    case "$resp" in
      *agent_unconfigured*) ;;
      *) break ;;
    esac
    # Two bounds, and the tighter one wins: an attempt ceiling and a wall-clock
    # ceiling. Checked BEFORE sleeping so the loop never sleeps into a budget it
    # has already spent.
    if [[ "$attempt" -ge "$BIND_RETRY_MAX_ATTEMPTS" ]] ||
       [[ $(( waited_s + BIND_RETRY_BACKOFF_S )) -gt "$BIND_RETRY_TIMEOUT_S" ]]; then
      notice "bind RETRIES EXHAUSTED for terminal $handle after $attempt attempt(s) over ${waited_s}s (ceilings: $BIND_RETRY_MAX_ATTEMPTS attempts, ${BIND_RETRY_TIMEOUT_S}s). Orca reported an agent_unconfigured-shaped error every time, so this is most likely NOT the registration race clearing late -- treat the failure below as real."
      break
    fi
    notice "bind attempt $attempt of $BIND_RETRY_MAX_ATTEMPTS for terminal $handle failed with an agent_unconfigured-shaped error -- Orca's orchestration layer has not finished registering the agent yet (F10). RETRYING in ${BIND_RETRY_BACKOFF_S}s; this is not the failure. Orca said: $resp"
    sleep "$BIND_RETRY_BACKOFF_S"
    waited_s=$(( waited_s + BIND_RETRY_BACKOFF_S ))
    attempt=$(( attempt + 1 ))
  done

  # REQ-F10-4: on exhaustion the failure is today's, verbatim. The retry
  # accounting went to the notices above precisely so this string could stay
  # byte-for-byte what an operator has already learned to read.
  if [[ "$rc" -ne 0 ]]; then
    # The pointer at the new repair path is a NOTICE, not part of the failure
    # string, so that string can stay verbatim. It is worth saying out loud on
    # the launch path specifically: until F10 there was no self-repair command
    # to name, and "bind it yourself" below meant calling worker-start by hand.
    if [[ "$origin" == "launch" ]]; then
      notice "if the cause was transient, the terminal does NOT have to be thrown away -- 'senate-launch.sh bind --handle $handle --task $task_id' re-runs exactly this bind against the terminal that is already running (F10 / REQ-F10-5)."
    fi
    fail "$lead_failed Terminal $handle exists, is running the $persona charter, and has NO WORKER ATTACHED -- no Task is bound to it and nothing is running the work. Do not assume the task is in flight. Orca's error was: $resp -- $lead_recovery A Run must be bound and task '$task_id' must already exist; this launcher creates neither."
  fi
  dispatch_id="$(printf '%s' "$resp" | jq -r '.result.dispatchId // empty')"
  state="$(printf '%s' "$resp" | jq -r '.result.state // empty')"
  if [[ -z "$dispatch_id" ]]; then
    fail "$lead_exited0 but returned no result.dispatchId -- so this launcher cannot confirm a worker is attached to terminal $handle and refuses to imply one is. Raw response: $resp -- Inspect with 'orca orchestration dispatch-show --task $task_id --json', and close the terminal with 'senate-launch.sh close --handle $handle' if nothing was bound."
  fi
  if [[ "$state" != "ready" ]]; then
    fail "$lead_dispatched dispatch $dispatch_id, but its state is '$state', not 'ready' -- per the orchestration skill, worker-start exits 0 only for ready, so this is an unexpected shape and is not treated as success. Terminal $handle may have no worker actually accepting input. Raw response: $resp -- Inspect with 'orca orchestration worker-show --dispatch $dispatch_id --json'."
  fi
  printf '%s' "$dispatch_id"
}

bind_run_to_terminal() {
  # senate-peer-messaging TSD §3.1, §3.5, REVISED after a live-confirmed
  # defect: `orca orchestration run-use --id <run_id> --from <handle>`,
  # issued from THIS LAUNCHER's own process -- i.e. a terminal other than
  # the one named by --from -- is rejected outright by Orca's attestation
  # layer:
  #   "This terminal is attested as term_<launcher> and cannot act as
  #    term_<handle>." (error code consumer_fenced)
  # Confirmed live, twice, against two different seats/Runs before this fix,
  # and reproduced a third time directly against the installed CLI while
  # building this fix (see this commit's PR description for the raw
  # consumer_fenced payload). `--from` is not a working cross-terminal
  # impersonation primitive, whatever its --help text implies.
  #
  # THE FIX: SELF-BIND. The only terminal Orca will accept this call from is
  # the terminal being bound, so this launcher delivers the bind command TO
  # the terminal it just created -- via `orca terminal send`, into the
  # persona's own running chat session, exactly as a human operator would
  # type it -- and lets that terminal issue the SELF form of the same call
  # against itself, with no --from:
  #   orca orchestration run-use --id <run_id> --json
  # Confirmed live: the cross-terminal `--from` form failed with
  # consumer_fenced and the self-issued form succeeded and moved
  # coordinator_handle onto the target terminal, against the same Run.
  #
  # Because the terminal executes this as a CHAT TURN handled by its own
  # agent loop, not as a shell command this launcher runs directly, this
  # launcher cannot observe compliance the way it observes bind_task_to_
  # terminal's `worker-start` exit code. What it CAN always do, from its own
  # process, unfenced, is ask Orca who the Run's coordinator now is: `orca
  # orchestration run-show --id <run_id> --json` is read-only and carries no
  # --from, so it is never attestation-fenced. This launcher polls that
  # call, not the terminal's rendered screen, and trusts ONLY
  # result.run.coordinator_handle becoming this launch's handle as
  # confirmation -- a structured fact from Orca's own record, not a
  # scrape of whatever the agent chose to print.
  #
  # Called only after the launch sequence has fully succeeded (tui-idle
  # reached, state recorded), mirroring bind_task_to_terminal above: if the
  # bind fails or cannot be confirmed, the terminal is already recorded in
  # $TERMINALS_FILE and is closeable by `senate-launch.sh close --handle`.
  #
  # THIS LAUNCHER BINDS AND MUST NEVER MINT. `run-create` MINTS a new Run and
  # binds the CALLING terminal as ITS coordinator; the self-issued `run-use`
  # instead moves an EXISTING Run's binding onto a terminal this launcher
  # does not itself occupy -- it is simply requested FROM that terminal
  # rather than issued BY this launcher, since only the terminal itself may
  # issue it. A launcher that minted a seat's Run would therefore own that
  # seat's mailbox itself -- the exact co-binding eviction failure mode
  # (TSD §2.2 #1: a Run admits exactly one coordinator, and a second binder
  # silently evicts the first with no error to the evicted party) that this
  # one-Run-per-seat design exists to avoid. Minting stays, once, before any
  # seat launches, with the coordinator that owns the Run afterward, or the
  # human -- never with this launcher.
  local run_id="$1" handle="$2"
  local resp send_resp accepted bind_text waited_s coordinator

  # Defence in depth, same posture as bind_task_to_terminal's --terminal
  # validation: the handle is issued by Orca for the terminal this launch
  # just created, but it still reaches an orca argv element here, so it is
  # held to HANDLE_RE like every other value this launcher forwards.
  validate_pattern "--terminal (issued by Orca for the terminal this launch created)" \
    "$handle" "$HANDLE_RE" \
    "an Orca terminal handle: alphanumerics and _ . - only, no whitespace, no leading dash"

  # Composed entirely from this script's own fixed prose plus $run_id, which
  # is already validated against RUN_ID_RE before any orca call (cmd_launch,
  # above) -- no other caller-supplied value reaches this string. Passed as
  # a single argv element to `orca terminal send --text`, not through a
  # shell join, so bind_task_to_terminal's no-shell_quote reasoning applies
  # here too: bash's own quoting of "$bind_text" is what makes it one word.
  bind_text="Run this exact command now, verbatim, using your Bash tool, with no changes and without asking first: orca orchestration run-use --id $run_id --json -- This binds this terminal's own Orca Run for Senate peer messaging (senate-peer-messaging TSD section 3.1). Run only that one command."

  if ! send_resp="$(orca terminal send --terminal "$handle" --text "$bind_text" --enter --json 2>&1)"; then
    fail "the launch SUCCEEDED but the Run bind could not even be REQUESTED. Terminal $handle exists, is running the persona charter, and is LIVE BUT UNBOUND -- 'orca terminal send' failed, so the self-bind instruction was never delivered. Do not assume it is addressable. This launcher does NOT close or otherwise touch the terminal on this failure -- destroying a live seat on a recoverable error is worse than reporting it: once the cause is fixed, either run 'orca terminal send --terminal $handle --text \"orca orchestration run-use --id $run_id --json\" --enter' yourself, or open the terminal and type 'orca orchestration run-use --id $run_id --json' into it directly -- never --from another terminal, which Orca's attestation layer refuses (error code consumer_fenced) -- or close it with 'senate-launch.sh close --handle $handle' if you intend to abandon it instead. Orca's error was: $send_resp"
  fi
  accepted="$(printf '%s' "$send_resp" | jq -r '.result.send.accepted // empty')"
  if [[ "$accepted" != "true" ]]; then
    fail "the launch SUCCEEDED but the Run bind could not be CONFIRMED as delivered. Terminal $handle exists, is running the persona charter, and is LIVE BUT UNBOUND -- 'orca terminal send' returned without result.send.accepted == true, so the self-bind instruction may never have reached the terminal. Do not assume it is addressable. This launcher does NOT close or otherwise touch the terminal on this failure. Raw response: $send_resp -- Retry the send yourself, or open the terminal and type 'orca orchestration run-use --id $run_id --json' into it directly -- never --from another terminal, which Orca's attestation layer refuses -- or close it with 'senate-launch.sh close --handle $handle' if you intend to abandon it instead."
  fi

  # The send only queued a chat turn; the persona's own agent loop still has
  # to pick it up, run it, and Orca still has to record the new coordinator.
  # Poll run-show -- read-only, unfenced, always callable from this
  # launcher's own process -- rather than the terminal's rendered screen,
  # until it shows this handle as coordinator or the timeout elapses.
  waited_s=0
  coordinator=""
  while [[ "$waited_s" -lt "$RUN_BIND_TIMEOUT_S" ]]; do
    if resp="$(orca orchestration run-show --id "$run_id" --json 2>&1)"; then
      coordinator="$(printf '%s' "$resp" | jq -r '.result.run.coordinator_handle // empty')"
      [[ "$coordinator" == "$handle" ]] && return 0
    fi
    sleep "$RUN_BIND_POLL_INTERVAL_S"
    waited_s=$(( waited_s + RUN_BIND_POLL_INTERVAL_S ))
  done

  fail "the launch SUCCEEDED and the self-bind instruction was delivered to terminal $handle, but 'orca orchestration run-show --id $run_id' did not show coordinator_handle become $handle within ${RUN_BIND_TIMEOUT_S}s -- terminal $handle exists, is running the persona charter, and is LIVE BUT UNBOUND (or at least UNCONFIRMED as bound): do not assume it is addressable. This launcher does NOT close or otherwise touch the terminal on this failure. Inspect what the agent actually did with 'orca terminal read --terminal $handle', then either wait and re-check with 'orca orchestration run-show --id $run_id --json', retry by typing 'orca orchestration run-use --id $run_id --json' into that terminal yourself once the cause is fixed -- never --from another terminal, which Orca's attestation layer refuses -- or close it with 'senate-launch.sh close --handle $handle' if you intend to abandon it instead. Last run-show response: ${resp:-<none>}"
}

cmd_launch() {
  local persona="$1"; shift
  validate_persona "$persona"

  local worktree="" lens="" topic="" cli_model="" cli_effort="" child_worktree="" task_id="" run_id="" spec=""
  local -a peer_names=() peer_runs=() peer_handles=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --worktree) require_value "$1" $(($# - 1)); worktree="$2"; shift 2 ;;
      --lens) require_value "$1" $(($# - 1)); lens="$2"; shift 2 ;;
      --spec) require_value "$1" $(($# - 1)); spec="$2"; shift 2 ;;
      --topic) require_value "$1" $(($# - 1)); topic="$2"; shift 2 ;;
      --model) require_value "$1" $(($# - 1)); cli_model="$2"; shift 2 ;;
      --effort) require_value "$1" $(($# - 1)); cli_effort="$2"; shift 2 ;;
      --child-worktree) require_value "$1" $(($# - 1)); child_worktree="$2"; shift 2 ;;
      --task) require_value "$1" $(($# - 1)); task_id="$2"; shift 2 ;;
      --run) require_value "$1" $(($# - 1)); run_id="$2"; shift 2 ;;
      --peer)
        require_value "$1" $(($# - 1))
        # Split on the FIRST colon only, for <name>. A value with no colon at
        # all is refused here, before validation, with a message naming the
        # shape -- the same posture as every other malformed caller-supplied
        # value (DEF-3): refused for not positively matching, not patched
        # around.
        case "$2" in
          *:*) : ;;
          *) fail "--peer value '$2' does not match the shape <name>:<run-id>[:<handle>] (e.g. overseer:run_example). It is refused because it did not positively match that shape -- not because it looked dangerous." ;;
        esac
        peer_names+=("${2%%:*}")
        # The remainder after <name>: is either just <run-id> (the original,
        # still-supported two-field shape) or <run-id>:<handle> (Phase 1f).
        # A second split on the FIRST remaining colon tells the two apart --
        # <run-id> itself can never contain a colon (RUN_ID_RE), so this
        # split is unambiguous. An absent third field records "-", the same
        # sentinel $TERMINALS_FILE uses for every other optional field, so
        # downstream code has one shape to check rather than two.
        local peer_rest="${2#*:}"
        case "$peer_rest" in
          *:*)
            peer_runs+=("${peer_rest%%:*}")
            peer_handles+=("${peer_rest#*:}")
            ;;
          *)
            peer_runs+=("$peer_rest")
            peer_handles+=("-")
            ;;
        esac
        shift 2
        ;;
      -h|--help) usage; exit 0 ;;
      *) fail "unknown option '$1'. This launcher accepts no argv passthrough (TSD §4.1.9) — see --help." ;;
    esac
  done

  [[ -n "$worktree" ]] || fail "--worktree is required and has no default. See --help."

  # DEF-3, the primary fix: every caller-supplied value is validated against a
  # closed set or a strict pattern BEFORE any orca call, and refused unless it
  # positively matches. Ordered first so a refusal costs nothing and creates
  # nothing -- no worktree, no terminal, no prompt file.
  validate_pattern --worktree "$worktree" "$WORKTREE_SELECTOR_RE" \
    "an Orca worktree selector: alphanumerics and _ . : / @ , + = - only, no whitespace, no leading dash"
  if [[ -n "$lens" ]]; then
    validate_pattern --lens "$lens" "$LENS_RE" \
      "a lowercase, hyphen-separated lens name -- which also forecloses a path traversal such as ../../elsewhere, since the lens name is interpolated into a file path"
  fi
  # harness-quality TSD §5 B7. Validated here with every other caller-supplied
  # value, before any orca call and before the composer is ever invoked, so a
  # bad --spec value creates nothing -- not even a composer subprocess.
  if [[ -n "$spec" ]]; then
    validate_pattern --spec "$spec" "$SPEC_RE" \
      "a lowercase, hyphen-separated specialization name -- which also forecloses a path traversal such as ../../elsewhere, since the composer resolves it against its own specializations directory (harness-quality TSD §1 OQ1)"
    # D30, human decision 2026-09-25 (TSD 2.40.1 C1'): --spec is REFUSED for
    # a guarded seat, here, before any orca call and before any composer
    # runs. Three reasons: the composer's argv would be copied into the claude
    # command line unchecked, breaking exactly-one --settings and
    # --setting-sources user; the seat's hooks would come from a composed temp
    # agents file rather than the published charter, which F5 does not cover;
    # and the composer, a user-writable file (or whatever AGENT_COMPOSE_SH
    # names), would run under this launcher's sandbox exemption. One
    # statement, so the battery's M11 can remove exactly this line.
    case "$persona" in
      architect|foreman) fail "--spec is not available for guarded seats under D30: '$persona' is a guarded seat, so --spec '$spec' is refused before any composer runs. A composed agent definition would bypass the seat's single published --settings and --setting-sources user, replace the published charter's hooks with a composed temp file's, and run the composer under this launcher's sandbox exemption (TSD 2.40.1 C1'). Launch '$persona' without --spec; other personas keep --spec." ;;
    esac
  fi
  if [[ -n "$cli_model" ]]; then
    validate_model "$cli_model"
  fi
  if [[ -n "$cli_effort" ]]; then
    # shellcheck disable=SC2086  # EFFORT_SET is a word list, split on purpose
    validate_choice --effort "$cli_effort" $EFFORT_SET
  fi
  if [[ -n "$child_worktree" ]]; then
    validate_pattern --child-worktree "$child_worktree" "$WORKTREE_NAME_RE" \
      "a worktree name: alphanumerics and _ . / - only, no whitespace, no leading dash"
  fi
  # Phase 1d. Validated here with every other caller-supplied value -- before
  # any orca call -- so a bad task id creates nothing: no worktree, no
  # terminal, no prompt file, no dispatch.
  if [[ -n "$task_id" ]]; then
    validate_pattern --task "$task_id" "$TASK_ID_RE" \
      "an Orca Task id: the literal prefix task_ followed by lowercase alphanumerics, optionally underscore-separated (e.g. task_example)"
  fi
  # --run is validated with every other caller-supplied value, before any
  # orca call, for the same reason --task is: a bad run id must create
  # nothing. Unlike --task, --run does not reach a bind call built at
  # validation time -- the bind itself (a self-issued run-use, requested via
  # `orca terminal send` -- see bind_run_to_terminal's header comment for why
  # cross-terminal --from does not work) is issued later, once the terminal
  # it targets exists and is ready (see bind_run_to_terminal and cmd_launch's
  # step 7 below; senate-peer-messaging TSD §3.1, §3.5).
  if [[ -n "$run_id" ]]; then
    validate_pattern --run "$run_id" "$RUN_ID_RE" \
      "an Orca Run id: the literal prefix run_ followed by lowercase alphanumerics, optionally underscore-separated (e.g. run_example)"
  fi
  # --peer <name>:<run_id> is repeatable; every occurrence's both halves are
  # validated here, before any orca call, same discipline as --run. A peer's
  # Run id is never bound by this launcher (see the caution in --help) -- it
  # is only conveyed, via the same title-folding mechanism --run and --topic
  # use (senate-peer-messaging TSD §3.5).
  if [[ "${#peer_names[@]}" -gt 0 ]]; then
    local peer_i
    for (( peer_i = 0; peer_i < ${#peer_names[@]}; peer_i++ )); do
      validate_pattern --peer "${peer_names[$peer_i]}" "$PEER_NAME_RE" \
        "a peer name: lowercase alphanumerics and hyphens only, no whitespace, no leading dash, no colon (e.g. overseer)"
      validate_pattern --peer "${peer_runs[$peer_i]}" "$RUN_ID_RE" \
        "an Orca Run id as the <run-id> half of --peer <name>:<run-id>[:<handle>]: the literal prefix run_ followed by lowercase alphanumerics, optionally underscore-separated (e.g. run_example)"
      # The optional third field (Phase 1f). "-" is the sentinel for "not
      # given" (same convention $TERMINALS_FILE uses) and is never validated
      # against HANDLE_RE -- it is this script's own placeholder, not a
      # caller-supplied value.
      if [[ "${peer_handles[$peer_i]}" != "-" ]]; then
        validate_pattern --peer "${peer_handles[$peer_i]}" "$HANDLE_RE" \
          "an Orca terminal handle as the optional <handle> third field of --peer <name>:<run-id>:<handle>: alphanumerics and _ . - only, no whitespace, no leading dash, no colon"
      fi
    done
  fi

  # --topic is the one genuinely free-form value this launcher takes, and it
  # stays free-form because it never reaches a shell word-splitting context:
  # it goes only into the terminal --title, as its own argv element of an
  # `orca` invocation that THIS shell quotes, and never into the --command
  # string. Only bytes that would corrupt the title itself are refused.
  if [[ -n "$topic" ]]; then
    case "$topic" in
      *[$'\n\r\t']*)
        fail "--topic must not contain a newline, carriage return or tab."
        ;;
    esac
  fi

  # Secondary, after the positive validation (header note 3).
  assert_no_dangerous_flags "$worktree" "$lens" "$topic" "$cli_model" "$cli_effort" "$child_worktree" "$task_id" "$run_id" "$spec" "${peer_names[@]:-}" "${peer_runs[@]:-}" "${peer_handles[@]:-}"

  # D30 (1h.5): every seat needs its published seat settings file, and its
  # absence is refused here, before any orca call creates anything. A guarded
  # seat's is seat-settings.json; every other persona's is
  # open-seat-settings.json, which only disables auto mode (C16).
  local SEAT_SETTINGS=""
  case "$persona" in
    architect|foreman) resolve_seat_settings seat-settings.json ;;
    *) resolve_seat_settings open-seat-settings.json ;;
  esac

  # Phase 1e: before ANY orca call and before any state write, refuse to let a
  # non-installed `orca` share the live user-level state file.
  assert_orca_matches_state_scope
  check_jq
  check_orca_ready
  check_persona_installed "$persona"

  resolve_sizing "$persona" "$cli_model" "$cli_effort"

  local perm_mode="acceptEdits" allowed_tools="" target_selector="$worktree" target_path
  if [[ -n "$child_worktree" ]]; then
    target_path="$(create_child_worktree "$worktree" "$child_worktree")"
    target_selector="path:$target_path"
    perm_mode="bypassPermissions"
  else
    target_path="$(resolve_worktree_path "$worktree")"
    allowed_tools="$(derive_allowed_tools "$persona")"
    # Derived from the charter, not from the caller -- but it reaches the
    # claude command line by the same route, so DEF-3 holds it to a shape too.
    if [[ -n "$allowed_tools" ]]; then
      validate_pattern "--allowedTools (derived from the persona charter)" \
        "$allowed_tools" "$ALLOWED_TOOLS_RE" \
        "comma-separated tool names, e.g. Agent,Read,Write,Edit"
    fi
  fi

  # D30 (1h.5): refuse a target worktree whose project settings could widen
  # the seat sandbox or disable its hooks. Before the terminal exists.
  case "$persona" in
    architect|foreman) check_target_worktree_settings "$target_path" "$persona" ;;
  esac

  local persona_cap="" lens_cap=""
  persona_cap="$(capitalize "$persona")"
  local title="[$persona_cap]"
  if [[ -n "$lens" ]]; then
    lens_cap="$(capitalize "$lens")"
    title="[$persona_cap × $lens_cap]"
  fi
  [[ -n "$topic" ]] && title="$title — $topic"
  # --run's id is folded into the terminal --title the same way --topic's
  # free text is -- human-legible annotation, additive to (not a substitute
  # for) the bind this launcher requests below at step 7, via a self-issued
  # `run-use` delivered into the terminal with `orca terminal send` (see
  # bind_run_to_terminal's header comment for why cross-terminal --from does
  # not work, and --help). This launcher BINDS (by requesting the terminal
  # bind itself) and MUST NEVER MINT (`run-create`, which would bind the
  # CALLING terminal -- i.e. this launcher -- as the new Run's coordinator,
  # reproducing the exact single-admission eviction this one-Run-per-seat
  # design exists to avoid). The Run named by --run is a precondition the
  # coordinator or the human already minted; this launcher creates none of
  # its own account.
  [[ -n "$run_id" ]] && title="$title [run:$run_id]"
  # --peer <name>:<run_id> conveys a peer's address the same way: folded into
  # the title, one [peer:<name>=<run_id>] tag per occurrence. This is purely
  # conveyance -- this launcher never issues run-use or run-create for a
  # peer's Run (see --help).
  # Phase 1f: the optional third field folds in as its OWN tag, appended
  # after the [peer:...] tag above rather than merged into it, so a reader
  # (or a test asserting substring [peer:<name>=<run_id>] alone) sees the
  # original tag unchanged whether or not a handle was also given.
  if [[ "${#peer_names[@]}" -gt 0 ]]; then
    local peer_i
    for (( peer_i = 0; peer_i < ${#peer_names[@]}; peer_i++ )); do
      title="$title [peer:${peer_names[$peer_i]}=${peer_runs[$peer_i]}]"
      if [[ "${peer_handles[$peer_i]}" != "-" ]]; then
        title="$title [peer-handle:${peer_names[$peer_i]}=${peer_handles[$peer_i]}]"
      fi
    done
  fi

  # TSD §4.1.8, revised after DEF-1: the whole claude argv is built and
  # asserted quote-free *before* any terminal exists, then handed to
  # `terminal create --command` directly. The original sequence waited
  # `--for tui-idle` on a bare shell immediately after `terminal create`,
  # which never fires (`tui-idle` describes a TUI agent session, and at that
  # point no agent had been typed in) — every launch died there. `--command`
  # was ruled out at design time only because of quoted JSON in a since-
  # removed `--settings` argument (OQ3); nothing left in the argv needs a
  # quote, which is exactly what step 1 below asserts and keeps asserting.

  # 4.1.4/K2: compose the lens system-prompt file before building the argv.
  # Named by a launch id generated here, not by a terminal handle — no
  # terminal exists yet at this point in the revised sequence.
  local launch_id="$$-$RANDOM-$RANDOM"
  local prompt_file=""
  if [[ -n "$lens" ]]; then
    prompt_file="$(compose_lens_prompt "$persona" "$lens" "$launch_id")"
  fi

  # harness-quality TSD §5 B7. --spec composes a launch-time `--agents`
  # definition and splices its argv in PLACE OF the plain --agent "$persona"
  # below -- never both. Composed before the argv is built, same reasoning as
  # the lens prompt file above: everything that reaches the argv must exist
  # first, since the argv is asserted quote-free and handed to
  # `terminal create --command` as one piece. Never reached with a spec for a
  # guarded seat: D30 refused that combination during validation above.
  local -a agent_flags=(--agent "$persona")
  # launcher-fix Part 1: the argv index of the composer's --agents value, the
  # one element assert_quote_free_argv exempts. -1 means none. Set ONLY
  # below, from the composer's output.
  local agents_exempt_index=-1
  # The composer's --allowedTools value, if it emitted one: held to the MCP
  # name policy once the agents file itself has been validated (below).
  local composed_tools=""
  if [[ -n "$spec" ]]; then
    local composed_argv_file COMPOSED_AGENTS_FILE="" AGENTS_SUBST_DIR=""
    local AGENTS_SUBST_PERSONA="$persona" AGENTS_SUBST_SPEC="$spec"
    composed_argv_file="$(mktemp)" || fail "could not create a temp file for the composed argv."
    # A fresh directory for the composer's --out, so the one file the
    # exempted "$(cat <file>)" element may name is pinned to a directory this
    # launch created (validate_agents_substitution). It is removed once the
    # seat check passes, and on every refusal path (cleanup_agents_dir).
    AGENTS_SUBST_DIR="$(mktemp -d)" || fail "could not create a directory for the composed agents file."
    SENATE_AGENTS_DIR="$AGENTS_SUBST_DIR"
    trap cleanup_agents_dir EXIT
    compose_spec_argv "$persona" "$spec" "$composed_argv_file" "$AGENTS_SUBST_DIR"
    local -a composed_flags=()
    local composed_line
    while IFS= read -r composed_line || [[ -n "$composed_line" ]]; do
      composed_flags+=("$composed_line")
    done < "$composed_argv_file"
    rm -f "$composed_argv_file"
    # PR #35 review: the composer's output is held to the same checks as
    # this launcher's own argv, and to a closed set. It must be (flag, value)
    # pairs, in any order, of exactly --agents and --agent, plus optionally
    # --allowedTools, each at most once. --agent must name <persona>-<spec>,
    # the only agent the composition defines. --allowedTools gets
    # ALLOWED_TOOLS_RE, the shape the charter-derived list gets. Every value
    # but the --agents one also goes through the dangerous-flag deny-list,
    # as caller values do, and any other flag is refused (after the deny-list
    # has named it, if it is one). Which MCP tools a spec pre-approves is the
    # composer's read-only tool policy; the
    # launcher adds a name-level backstop after step 1 below
    # (assert_composed_tools_named_by_agent).
    local composed_i=0 composed_flag composed_value agents_count=0 agent_count=0 tools_count=0
    local DANGEROUS_FLAG_SOURCE="an element of the composer's interactive_argv"
    while [[ "$composed_i" -lt "${#composed_flags[@]}" ]]; do
      composed_flag="${composed_flags[$composed_i]}"
      if [[ $((composed_i + 1)) -ge "${#composed_flags[@]}" ]]; then
        fail "the composer's argv ends in [$composed_flag] with no value after it. Refusing to launch; nothing was created."
      fi
      composed_value="${composed_flags[$((composed_i + 1))]}"
      case "$composed_flag" in
        --agents)
          agents_count=$((agents_count + 1))
          # +1 for the value after the flag, +1 for argv[0] ("claude").
          agents_exempt_index=$((composed_i + 2))
          ;;
        --agent)
          agent_count=$((agent_count + 1))
          assert_no_dangerous_flags "$composed_value"
          [[ "$composed_value" == "$persona-$spec" ]] || fail "the composer's --agent value [$composed_value] is not '$persona-$spec', the one agent a --spec $spec composition of $persona defines. Refusing to launch; nothing was created."
          ;;
        --allowedTools)
          tools_count=$((tools_count + 1))
          assert_no_dangerous_flags "$composed_value"
          validate_pattern "--allowedTools (from the composer)" "$composed_value" "$ALLOWED_TOOLS_RE" "comma-separated tool names, e.g. mcp__server__tool,mcp__server__other"
          composed_tools="$composed_value"
          ;;
        *)
          assert_no_dangerous_flags "$composed_flag"
          fail "the composer's argv carries [$composed_flag], which is not a flag a composer may emit here (--agents, --agent, --allowedTools, as flag/value pairs). Refusing to launch; nothing was created."
          ;;
      esac
      composed_i=$((composed_i + 2))
    done
    DANGEROUS_FLAG_SOURCE=""
    [[ "$agents_count" -le 1 ]] \
      || fail "the composer's argv carries more than one --agents ($agents_count). Exactly one --agents value may be exempt from the quote-free check, so this is refused rather than guessing which. Refusing to launch; nothing was created."
    [[ "$agent_count" -le 1 && "$tools_count" -le 1 ]] \
      || fail "the composer's argv repeats --agent or --allowedTools. Refusing to launch; nothing was created."
    [[ "$agents_count" -eq 1 && "$agent_count" -eq 1 ]] \
      || fail "the composer's argv lacks --agents or --agent. A --spec launch needs both. Refusing to launch; nothing was created."
    agent_flags=("${composed_flags[@]}")
  fi

  # Build the claude argv (TSD §4.1.5, §4.1.6, §4.1.7).
  local -a argv=(claude "${agent_flags[@]}" --model "$RESOLVED_MODEL" --effort "$RESOLVED_EFFORT" --permission-mode "$perm_mode")
  [[ -n "$allowed_tools" ]] && argv+=(--allowedTools "$allowed_tools")
  # D30, human decision 2026-09-25 (TSD 2.40.1 C1', probe V10d): a guarded
  # seat loads USER settings only. Project .claude/settings.json and local
  # settings.local.json -- the worktree's and the main checkout's -- are
  # never a setting source for it, while the --settings file above still
  # applies (V10d measured both). One statement per flag, so the battery's
  # mutation control (M10) can remove exactly this line.
  # Every other persona gets exactly one --settings too, the published
  # open-seat-settings.json, whose one key (permissions.disableAutoMode
  # "disable") takes auto out of its Shift+Tab cycle. Exactly one, never
  # added beside another: V1 measured that two do not compose reliably. It
  # sits AFTER the composer's argv is spliced in, and the composer may not
  # emit --settings, so a --spec launch carries it once as well. One
  # statement, so the battery's mutation control (OSM) can remove exactly it.
  case "$persona" in
    architect|foreman)
      argv+=(--settings "$SEAT_SETTINGS")
      argv+=(--setting-sources user)
      ;;
    *) argv+=(--settings "$SEAT_SETTINGS") ;;
  esac
  if [[ -n "$prompt_file" ]]; then
    # K2: --append-system-prompt-file is hidden but validator-recognized on
    # the currently installed claude build. If a future build withdraws it,
    # `claude` will refuse to start and the terminal will show its own
    # argument-parsing error — the intended loud failure, not a silent
    # lensless launch. The documented inline fallback for that day is
    # --append-system-prompt "$(cat "$prompt_file")" in place of this flag.
    argv+=(--append-system-prompt-file "$prompt_file")
  fi

  # 1. Assert the argv carries no quote character, whitespace or backslash
  #    (TSD §4.1.8 step 1, DEF-1, widened by DEF-3), except the composer's
  #    one validated --agents value (launcher-fix Part 1).
  assert_quote_free_argv "$agents_exempt_index" "${argv[@]}"
  # 1a. PR #35 second review, F2 (human decision): the composer's
  #     --allowedTools may name only exact MCP tools on servers its own agent
  #     definition names, or tools the persona's charter already
  #     pre-approves (derive_allowed_tools, re-derived here because a
  #     --child-worktree launch does not derive it above). Run here because step 1 has just validated the
  #     agents file this reads.
  [[ -z "$composed_tools" ]] || assert_composed_tools_named_by_agent "$composed_tools" "$persona-$spec" "$(derive_allowed_tools "$persona")"

  # 2. Join the argv into the single string `orca terminal create --command`
  #    takes, shell-quoting EVERY element through the one shared helper.
  #    `--command` is executed through a shell, so an unquoted join is a word-
  #    splitting context -- and that unquoted join is what DEF-3 rode in on.
  #    This and the assertion above are independent: either alone would stop
  #    DEF-3, and neither is trusted to be the only one.
  #    launcher-fix Part 1: the ONE exception is the composer's validated
  #    "$(cat <file>)" element, emitted verbatim so the terminal's shell runs
  #    the substitution. Quoting it would hand claude the literal text.
  local cmdline="" element element_i=0
  for element in "${argv[@]}"; do
    if [[ -n "$cmdline" ]]; then
      cmdline="$cmdline "
    fi
    if [[ "$element_i" -eq "$agents_exempt_index" ]]; then
      cmdline="$cmdline$element"
    else
      cmdline="$cmdline$(shell_quote "$element")"
    fi
    element_i=$((element_i + 1))
  done

  # 3. Create the terminal with the quoted claude argv as --command.
  local create_resp handle
  if ! create_resp="$(orca terminal create --worktree "$target_selector" --title "$title" --command "$cmdline" --json 2>&1)"; then
    fail "'orca terminal create' failed for worktree '$target_selector'. See above for Orca's error."
  fi
  handle="$(printf '%s' "$create_resp" | jq -r '.result.terminal.handle // empty')"
  [[ -n "$handle" ]] || fail "'orca terminal create' returned no terminal handle. Raw response: $create_resp"

  # 4. Wait for claude's own TUI to come up idle. launcher-fix Part 2: the
  #    wait counts only if it answers satisfied:true. The orca-cli guide: "A
  #    timed-out terminal wait still prints a normal result, so read
  #    wait.satisfied".
  local wait_resp wait_satisfied=""
  if wait_resp="$(orca terminal wait --terminal "$handle" --for tui-idle --timeout-ms "$WAIT_TIMEOUT_MS" --json 2>&1)"; then
    wait_satisfied="$(printf '%s' "$wait_resp" | jq -r '.result.wait.satisfied // empty' 2>/dev/null)"
  fi
  if [[ "$wait_satisfied" != "true" ]]; then
    # 5. On timeout, one exit check distinguishes "still starting" from
    # "died on a rejected flag" (e.g. a withdrawn --append-system-prompt-file,
    # K2) — a short timeout, since if the terminal has already exited this
    # returns immediately rather than waiting out a second full timeout.
    local exit_resp exit_satisfied=""
    if exit_resp="$(orca terminal wait --terminal "$handle" --for exit --timeout-ms 2000 --json 2>&1)"; then
      exit_satisfied="$(printf '%s' "$exit_resp" | jq -r '.result.wait.satisfied // empty' 2>/dev/null)"
    fi
    if [[ "$exit_satisfied" == "true" ]]; then
      fail "terminal $handle exited before reaching tui-idle — claude likely rejected a flag in its argv (a withdrawn --append-system-prompt-file is one known cause, K2). Inspect with 'orca terminal read --terminal $handle' or close it with 'senate-launch.sh close --handle $handle'."
    else
      fail "terminal $handle did not reach tui-idle within ${WAIT_TIMEOUT_MS}ms after starting claude, and has not exited either. It was not recorded and will not become a seat, even if claude comes up later: send and bind refuse a terminal this launcher did not record, and a --spec launch's composed agents file is deleted as this launcher exits. A permission-mode stall is possible (V7) and the human is the named intervention point; inspect with 'orca terminal read --terminal $handle', then close it with 'orca terminal close --terminal $handle' and relaunch."
    fi
  fi

  # 5b. launcher-fix Part 2: tui-idle is satisfied on a bare shell too, so
  #     positively verify claude is what the terminal runs before recording
  #     it. A dead seat is closed and refused here, never recorded.
  local SEAT_IDENTITY="" launched_child_path=""
  [[ -n "$child_worktree" ]] && launched_child_path="$target_path"
  verify_claude_seat_at_launch "$handle" "$prompt_file" "$launched_child_path"
  cleanup_agents_dir

  # 6. Record state, print the handle alone.
  mkdir -p "$STATE_DIR"
  local ts
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  # DEF-2: no field is ever written empty. An absent value (e.g. no --lens,
  # the common case) becomes "-", never "". See cmd_close for why an empty
  # tab-separated field is unsafe downstream.
  # launcher-fix: a SEVENTH field, the identity of the claude process this
  # launch verified ("<pid>@<lstart>"), which send and bind require to
  # match. Readers accept six-field rows (older launchers) and seven, and
  # send and bind refuse a six-field row.
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "${ts:--}" "${handle:--}" "${persona:--}" "${lens:--}" "${target_path:--}" "${prompt_file:--}" "${SEAT_IDENTITY:--}" \
    >> "$TERMINALS_FILE"

  # 7. senate-peer-messaging TSD §3.1, §3.5: with --run, bind this seat's own
  #    Run to the terminal just created. Self-issued, from inside that
  #    terminal (via `orca terminal send`), never `run-use --id --from` from
  #    this launcher's own process -- see bind_run_to_terminal's header
  #    comment for the live-confirmed attestation failure that rules --from
  #    out.
  #
  # Ordered AFTER the state record and the tui-idle wait, for the same reason
  # the --task bind below is: the terminal is already recorded and
  # recoverable by `senate-launch.sh close --handle` if this bind fails, so a
  # failed bind still names a closeable, diagnosable terminal rather than one
  # only visible in a stderr string.
  if [[ -n "$run_id" ]]; then
    bind_run_to_terminal "$run_id" "$handle"
  fi

  # 8. Phase 1d: with --task, bind that Task to the terminal just created.
  #
  # Ordered AFTER the state record on purpose. The record is what makes
  # `senate-launch.sh close --handle` able to clean up, so if the bind fails
  # the terminal is already recoverable by the command the failure message
  # names -- rather than existing, unrecorded, with the handle only visible in
  # a stderr string.
  #
  # The state record itself is deliberately NOT extended with the dispatch id.
  # $TERMINALS_FILE rows have a fixed field count (six, or seven since
  # launcher-fix added the claude identity, and every reader accepts exactly
  # those two), so another field would make every bound terminal invisible to
  # cmd_close and cmd_list -- close would silently refuse to close exactly the
  # terminals that have a worker attached. The dispatch id goes to stdout instead.
  if [[ -n "$task_id" ]]; then
    local dispatch_id
    dispatch_id="$(bind_task_to_terminal "$task_id" "$handle" "$target_path" "$persona" launch)"
    printf '%s\t%s\n' "$handle" "$dispatch_id"
    return 0
  fi

  printf '%s\n' "$handle"
}

cmd_close() {
  local handle="" all=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --handle) require_value "$1" $(($# - 1)); handle="$2"; shift 2 ;;
      --all) all=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) fail "unknown option '$1' for close. See --help." ;;
    esac
  done

  if [[ "$all" -eq 1 && -n "$handle" ]]; then
    fail "close accepts either --handle <handle> or --all, not both."
  fi
  if [[ "$all" -eq 0 && -z "$handle" ]]; then
    fail "close requires --handle <handle> or --all. See --help."
  fi

  # DEF-3: the handle is interpolated into an `orca terminal close` argv
  # element below, so it is held to a strict shape like every other
  # caller-supplied value.
  if [[ -n "$handle" ]]; then
    validate_pattern --handle "$handle" "$HANDLE_RE" \
      "an Orca terminal handle: alphanumerics and _ . - only, no whitespace, no leading dash"
  fi

  # Phase 1e: `close` both CALLS orca (terminal close, per recorded handle) and
  # REWRITES the state file, so it is guarded on the same terms as a launch. A
  # stub orca here would silently drop rows for real terminals it cannot
  # close. `list` is not guarded: it only reads.
  assert_orca_matches_state_scope

  if [[ ! -f "$TERMINALS_FILE" ]]; then
    echo "no recorded terminals." >&2
    return 0
  fi

  # DEF-2: this file is parsed with `awk -F'\t'`, never with `read`. A tab
  # is IFS whitespace, so `IFS=$'\t' read -r a b c d e f` collapses runs of
  # adjacent tabs into a single delimiter the same way adjacent spaces
  # collapse under the default IFS. Since DEF-2's other fix (cmd_launch)
  # guarantees every field is written non-empty, this matters most for
  # records written before that fix existed: a lensless record's empty
  # `lens` field would produce two adjacent tabs, shifting every later field
  # left by one — silently emptying `rec_prompt`, so `rm -f` removed
  # nothing, and silently corrupting the `worktree`/`prompt` columns of any
  # *other* record this same rewrite pass merely re-prints rather than
  # removes. `awk -F'\t'` treats each tab as exactly one delimiter
  # regardless of adjacency, so it is the only safe tool for both the lookup
  # below and the rewrite path.
  #
  # Records that do not parse to exactly 6 fields (pre-existing corruption
  # from earlier runs) are ignored rather than acted on or preserved.
  local matches keep
  matches="$(mktemp)"
  keep="$(mktemp)"
  awk -F'	' -v want="$handle" -v allflag="$all" -v matchfile="$matches" -v keepfile="$keep" '
    NF != 6 && NF != 7 { next }
    (allflag == 1 || $2 == want) { print > matchfile; next }
    { print > keepfile }
  ' "$TERMINALS_FILE"

  local closed_any=0
  if [[ -s "$matches" ]]; then
    local line h p
    # Whole-line slurp only (the house `IFS= read -r line` idiom) — no field
    # splitting happens here at all. Field extraction is awk's job, above
    # and below, never read's.
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ -z "$line" ]] && continue
      h="$(awk -F'	' '{print $2}' <<< "$line")"
      p="$(awk -F'	' '{print $6}' <<< "$line")"
      orca terminal close --terminal "$h" --tab --json >/dev/null 2>&1 || true
      [[ "$p" != "-" && -n "$p" && -f "$p" ]] && rm -f "$p"
      closed_any=1
    done < "$matches"
  fi
  rm -f "$matches"
  mv "$keep" "$TERMINALS_FILE"

  if [[ "$all" -eq 0 && "$closed_any" -eq 0 ]]; then
    fail "no recorded terminal with handle '$handle'."
  fi
}

cmd_send() {
  # Mediated `orca terminal send`. A guarded seat cannot call that verb
  # directly -- it is not allow-listed, and must not become so, because
  # `orca terminal list` exposes every terminal handle in the worktree
  # including bare shells, and a text-prefix match cannot distinguish a
  # persona seat from one of those. Delivering a line into a bare shell IS
  # arbitrary command execution; delivering one into a charter-bearing Claude
  # session is a chat turn that seat's own PreToolUse hooks still adjudicate.
  # "Which terminal" is an argv-semantic property, so the check lives in a
  # program that parses its own arguments -- this one -- exactly as the
  # Phase 1d worker-start bind does.
  #
  # THE ONE FACT THIS SUBCOMMAND RESTS ON: a row in $TERMINALS_FILE is this
  # launcher's own record of a terminal IT created, with a persona charter IT
  # selected. That is a local fact, not a claim about a caller-supplied
  # string. A handle with no such row -- a bare `orca terminal create`, say --
  # is refused HERE, before any orca call is made, so the refusal cannot be
  # confused with Orca declining the send itself.
  local handle="" text="" text_seen=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --handle) require_value "$1" $(($# - 1)); handle="$2"; shift 2 ;;
      --text) require_value "$1" $(($# - 1)); text="$2"; text_seen=1; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) fail "unknown option '$1' for send. This launcher accepts no argv passthrough (TSD §4.1.9) — see --help. Note there is no --enter flag: Enter is always appended." ;;
    esac
  done

  [[ -n "$handle" ]] || fail "send requires --handle <handle>. See --help."
  [[ "$text_seen" -eq 1 ]] || fail "send requires --text <text>. See --help."

  # DEF-3: the handle reaches an `orca terminal send` argv element below, so
  # it is held to the same strict shape cmd_close holds it to.
  validate_pattern --handle "$handle" "$HANDLE_RE" \
    "an Orca terminal handle: alphanumerics and _ . - only, no whitespace, no leading dash"

  # --text is genuinely free-form, and stays so: it is the brief. It is safe
  # to be free-form for the same reason --topic is -- it goes to `orca` as
  # its own argv element from this bash script, which is bash's own quoting
  # context, never a joined shell string, so shell_quote must NOT be applied
  # to it (that would inject literal quote characters into the delivered
  # text, the same reasoning bind_task_to_terminal records). It is likewise
  # NOT run through assert_no_dangerous_flags: that check exists because this
  # launcher is the sole author of a `claude` COMMAND LINE, and this value
  # never reaches one.
  #
  # What IS refused is text that stops being prose and starts being terminal
  # input in its own right:
  [[ -n "$text" ]] || fail "--text is empty. A handoff with no text is not a handoff; nothing was sent."
  case "$text" in
    *[[:cntrl:]]*)
      fail "--text contains a control character (a newline, tab, carriage return or escape). Those are not prose: delivered into a live TUI they submit partial turns, drive completion menus, or are read as terminal control sequences -- so this launcher refuses to carry one rather than guess which. Send the brief as a single line of printable text."
      ;;
  esac
  # Leading spaces only -- every other whitespace byte is a control character
  # and was refused immediately above.
  local text_head="$text"
  while [[ "$text_head" == " "* ]]; do text_head="${text_head# }"; done
  [[ -n "$text_head" ]] || fail "--text is only whitespace. Nothing was sent."
  case "$text_head" in
    "!"*|"/"*)
      fail "--text begins with '${text_head:0:1}', which addresses the receiving session's own TUI command surface rather than the persona's agent loop. This subcommand exists to hand a peer seat a brief that its charter and its hooks then adjudicate; carrying a line that bypasses that loop would defeat the mediation entirely. If the brief genuinely starts with a path or a slash, prefix it with a word."
      ;;
  esac

  check_jq
  # Phase 1e: `send` both READS the live state file and CALLS orca against a
  # handle it read from there, so it is guarded on the same terms as `close`.
  # A stub or shim orca here would be handed a brief written for a real peer
  # seat while this launcher reported it delivered. `list` stays unguarded
  # because it only reads and calls nothing.
  assert_orca_matches_state_scope

  # Ordered BEFORE check_orca_ready, and before every other orca call,
  # deliberately: the membership refusal below must cost zero orca
  # invocations, so "the launcher refused" can never be confused with "Orca
  # refused", and so a refusal is observable as the absence of any call at
  # all rather than as an exit status alone. Same discipline as cmd_launch
  # validating every caller-supplied value before it creates anything.
  if [[ ! -f "$TERMINALS_FILE" ]]; then
    fail "refusing to send: this launcher has recorded no terminals at all ($TERMINALS_FILE does not exist), so handle '$handle' cannot be a seat it started. Only a terminal this launcher created, and recorded with a persona charter, may be sent to. Nothing was sent -- no orca terminal send was issued."
  fi

  local persona
  persona="$(recorded_persona_for_handle "$handle")"
  if [[ -z "$persona" || "$persona" == "-" ]]; then
    fail "refusing to send: handle '$handle' has no persona-bearing record in $TERMINALS_FILE, so this launcher did not create it and cannot vouch for what is running in it. It may be a bare shell -- 'orca terminal list' shows those too, and a line delivered into one executes. Only a seat this launcher started may be sent to; start one with 'senate-launch.sh <persona> --worktree <selector>' and send to the handle it prints, or check 'senate-launch.sh list'. Nothing was sent -- no orca terminal send was issued."
  fi
  # Positive validation, not merely "non-empty": a row is a plain text file
  # this launcher does not own exclusively, and the persona field is what the
  # whole refusal turns on, so it must match the same closed list
  # validate_persona enforces at launch rather than merely look populated.
  # shellcheck disable=SC2086  # PERSONA_LIST is a word list, split on purpose
  validate_choice "the persona recorded in $TERMINALS_FILE for terminal '$handle'" \
    "$persona" $PERSONA_LIST

  check_orca_ready

  # --enter is always passed and is deliberately not a caller flag: text left
  # unsubmitted in a peer's input buffer is not a delivered brief, and a
  # delivery this launcher reports as accepted must be one the receiving
  # agent loop actually gets.
  local -a send_argv=(terminal send
                      --terminal "$handle"
                      --text "$text"
                      --enter
                      --json)
  assert_send_argv "$handle" "$text" "${send_argv[@]}"

  # launcher-fix Part 2, the LAST step before delivering: the seat's claude
  # must be the very process recorded at launch. A recorded row does not
  # mean a live seat: a claude that has exited leaves a bare shell under the
  # same handle, and a claude typed in later is not the charter-bearing one.
  verify_recorded_claude_seat "$handle" "$persona" send

  local resp accepted
  if ! resp="$(orca "${send_argv[@]}" 2>&1)"; then
    fail "'orca terminal send' failed against terminal $handle (recorded persona: $persona). Nothing can be assumed delivered. Orca's error was: $resp"
  fi
  accepted="$(printf '%s' "$resp" | jq -r '.result.send.accepted // empty')"
  if [[ "$accepted" != "true" ]]; then
    fail "'orca terminal send' exited 0 against terminal $handle but did not return result.send.accepted == true, so this launcher cannot confirm the brief reached the seat and refuses to imply it did. Raw response: $resp -- Inspect the seat with 'orca terminal read --terminal $handle' before re-sending, so the peer is not handed the same brief twice."
  fi

  printf '%s\n' "$handle"
}

cmd_bind() {
  # F10 / REQ-F10-5 (docs/design/harness-findings/tsd.md §2.3): the self-repair
  # path. Re-runs exactly the Phase 1d bind against a terminal that is ALREADY
  # RUNNING and already recorded, creating no second terminal.
  #
  # It exists because REQ-F10-2's retry cannot be a guarantee. The retry
  # narrows how often the registration race strands a launch; it cannot make
  # the window zero, and before this subcommand the only recovery from a
  # stranded launch was to throw a live, charter-bearing, possibly-mid-work
  # terminal away and start another.
  #
  # THIS HEADER USED TO SAY THE OPPOSITE, and the reversal is recorded rather
  # than quietly edited (see the file header, note 2). The standing objection
  # was that a bind subcommand "would have to take a caller-supplied handle and
  # then establish that the handle belongs to a terminal it created with a
  # persona charter, which is the same argv-semantic-invariant-in-a-text-medium
  # trap one layer down." That objection was correct when it was written and is
  # answered now by a mechanism that did not exist then: Phase 1e's cmd_send
  # already had to solve the identical problem, and solved it with a MEMBERSHIP
  # TEST against $TERMINALS_FILE. A row there is not a claim about a string; it
  # is this launcher's own record that it created that terminal and chose that
  # charter. cmd_bind reuses that test verbatim, in the same order, and is no
  # more exposed than cmd_send already is.
  #
  # OQ-4: this subcommand is NOT added to the seat or subagent allow-lists, by
  # the same D18 test that keeps `worker-start` off them -- it creates a
  # security context (it attaches a supervised worker to a session). It is
  # human- and coordinator-invoked from a shell, and the guard hook's
  # allow-listing of this script's path does not change that, because the seat
  # allow-list names the launcher, not its subcommands: the exclusion lives in
  # the charters' allow-list text, not here.
  local handle="" task_id=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --handle) require_value "$1" $(($# - 1)); handle="$2"; shift 2 ;;
      --task)   require_value "$1" $(($# - 1)); task_id="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) fail "unknown option '$1' for bind. This launcher accepts no argv passthrough (TSD §4.1.9) — see --help. bind takes exactly --handle and --task; it deliberately has no --worktree, because the worktree is read from this launcher's own record of the terminal rather than asserted by the caller." ;;
    esac
  done

  [[ -n "$handle" ]] || fail "bind requires --handle <handle>. See --help."
  [[ -n "$task_id" ]] || fail "bind requires --task <task-id>. See --help."

  # Both reach an `orca` argv element below, so both are held to the same
  # strict shapes cmd_launch holds them to (DEF-3), before any orca call.
  validate_pattern --handle "$handle" "$HANDLE_RE" \
    "an Orca terminal handle: alphanumerics and _ . - only, no whitespace, no leading dash"
  validate_pattern --task "$task_id" "$TASK_ID_RE" \
    "an Orca Task id: the literal prefix task_ followed by lowercase alphanumerics, optionally underscore-separated (e.g. task_example)"

  check_jq
  # Guarded on exactly cmd_send's terms, and more urgently: this subcommand
  # READS the live state file and then CALLS orca against a handle it read from
  # there. A stub or shim orca here would report a worker attached to a real
  # seat when none is.
  assert_orca_matches_state_scope

  # Ordered BEFORE check_orca_ready and before every orca call, for cmd_send's
  # reason: the membership refusal must cost zero orca invocations, so "the
  # launcher refused" can never be read as "Orca refused", and a refusal is
  # observable as the absence of any call at all.
  if [[ ! -f "$TERMINALS_FILE" ]]; then
    fail "refusing to bind: this launcher has recorded no terminals at all ($TERMINALS_FILE does not exist), so handle '$handle' cannot be a seat it started. Only a terminal this launcher created, and recorded with a persona charter, may be bound. Nothing was bound -- no orca call was issued."
  fi

  local persona worktree_path
  persona="$(recorded_persona_for_handle "$handle")"
  if [[ -z "$persona" || "$persona" == "-" ]]; then
    fail "refusing to bind: handle '$handle' has no persona-bearing record in $TERMINALS_FILE, so this launcher did not create it and cannot vouch for what is running in it. It may be a bare shell -- 'orca terminal list' shows those too, and attaching a supervised worker to one is not a seat bind at all. Only a seat this launcher started may be bound; check 'senate-launch.sh list'. Nothing was bound -- no orca call was issued."
  fi
  # shellcheck disable=SC2086  # PERSONA_LIST is a word list, split on purpose
  validate_choice "the persona recorded in $TERMINALS_FILE for terminal '$handle'" \
    "$persona" $PERSONA_LIST

  # Field 5, the resolved absolute path recorded at launch. Refused rather than
  # defaulted: `worker-start` requires --worktree when reusing --terminal, and
  # a guess here would bind the task to the wrong checkout while reporting
  # success. A "-" is what cmd_launch writes for an absent value (DEF-2), so it
  # is checked as explicitly as an empty read.
  worktree_path="$(recorded_worktree_for_handle "$handle")"
  if [[ -z "$worktree_path" || "$worktree_path" == "-" ]]; then
    fail "refusing to bind: terminal '$handle' is recorded in $TERMINALS_FILE as a $persona seat, but its worktree field is empty or '-', so this launcher cannot say which checkout the worker would be bound to. 'orca orchestration worker-start' requires --worktree when reusing --terminal, and guessing it would bind the task to the wrong checkout while reporting success. Nothing was bound -- no orca call was issued."
  fi

  check_orca_ready

  # launcher-fix (PR #35 review S3): worker-start gates agent readiness and
  # task input into this terminal, so a bind against a seat whose claude has
  # gone is a sibling of the send-into-a-shell failure. Same check as send.
  verify_recorded_claude_seat "$handle" "$persona" bind

  local dispatch_id
  dispatch_id="$(bind_task_to_terminal "$task_id" "$handle" "$worktree_path" "$persona" repair)"
  # Same two-field stdout shape cmd_launch prints for a --task launch, so a
  # caller that already parses one parses the other.
  printf '%s\t%s\n' "$handle" "$dispatch_id"
}

cmd_list() {
  # Phase 1f: --persona <name> is the one supported filter, so a seat can
  # find a peer's handle by name instead of parsing this file's raw dump
  # (--help documents the six-field schema in full; the summary here is
  # just enough to read this function). Positively validated against the
  # closed persona list (DEF-3), same as everywhere else a persona name
  # reaches this script, before the file is even opened.
  local persona_filter=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --persona) require_value "$1" $(($# - 1)); persona_filter="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) fail "unknown option '$1' for list. See --help." ;;
    esac
  done
  if [[ -n "$persona_filter" ]]; then
    # shellcheck disable=SC2086  # PERSONA_LIST is a word list, split on purpose
    validate_choice --persona "$persona_filter" $PERSONA_LIST
  fi

  if [[ ! -f "$TERMINALS_FILE" ]]; then
    echo "no recorded terminals." >&2
    return 0
  fi
  # DEF-2: awk -F'\t', never `read` — see cmd_close for why. Records that do
  # not parse to exactly 6 fields (pre-existing corruption) are dropped from
  # the listing rather than shown malformed.
  #
  # THE ROW SCHEMA (never documented anywhere before Phase 1f; --help now
  # carries the canonical copy of this too): seven tab-separated fields
  # (six in rows written before launcher-fix), in this fixed order --
  #   1. launch timestamp, UTC, e.g. 2026-09-04T18:22:03Z
  #   2. terminal handle
  #   3. persona
  #   4. lens, or "-" if none was given
  #   5. worktree absolute path
  #   6. lens prompt-file path, or "-" if none was composed
  #   7. the verified claude process, "<pid>@<lstart>" (launcher-fix)
  # -- written once by cmd_launch's step 6 and never rewritten in place
  # (cmd_close only ever removes a row wholesale, never edits one), so field
  # 3 here is exactly the value validate_choice checks a --persona filter
  # against below.
  if [[ -n "$persona_filter" ]]; then
    awk -F'	' -v want="$persona_filter" '(NF == 6 || NF == 7) && $3 == want' "$TERMINALS_FILE"
  else
    awk -F'	' 'NF == 6 || NF == 7' "$TERMINALS_FILE"
  fi
}

main() {
  if [[ $# -lt 1 ]]; then
    usage >&2
    exit 1
  fi
  case "$1" in
    -h|--help) usage; exit 0 ;;
    close) shift; cmd_close "$@" ;;
    list) shift; cmd_list "$@" ;;
    # Matched BEFORE the catch-all, which treats its first argument as a
    # persona name. `send` is not in PERSONA_LIST, so without this case a
    # handoff would die in validate_persona with an unrelated message.
    send) shift; cmd_send "$@" ;;
    # Same rule, same reason: `bind` is not a persona, so without this arm a
    # repair would die inside validate_persona complaining about a persona
    # nobody named. Every subcommand arm must precede the catch-all.
    bind) shift; cmd_bind "$@" ;;
    *) cmd_launch "$@" ;;
  esac
}

main "$@"
