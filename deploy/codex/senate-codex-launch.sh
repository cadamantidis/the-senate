#!/bin/sh
# Operator entrypoint. Guarded sessions run only inside the private capability broker.
set -eu
usage() {
  printf '%s\n' \
    'Usage: senate-codex-launch.sh status | --help' \
    '       senate-codex-launch.sh architect|foreman|crew --worktree PATH [--prompt-file FILE] [--speaker ROLE] [--checks FILE] [--audit-file FILE] [--model MODEL]' \
    'Goal mode: --goal-record PATH --goal-id ID --goal-policy-sha256 HEX --attempt-id ID [--parent-attempt-id ID]; operator-provisioned state only.' \
    'Guarded Codex roles use private app-server sessions; Code-Reviewer is Foreman-owned only.' \
    'Runtime admission: exact installation qualification on macOS; use senate_upgrade.py run after upgrades. No arbitrary terminal, resume or argv passthrough.'
}
case "${1-}" in
  status)
    [ "$#" -eq 1 ] || { usage >&2; exit 64; }
    printf '%s\n' '{"adapter":"senate-codex-broker","status":"available","guarded_roles_enabled":true,"roles":{"architect":true,"foreman":true,"code-reviewer":"foreman-owned-only"},"codex_version":null,"runtime_qualification_protocol":1,"platform":"macos","transport":"private-stdio","automatic_launch_protocol":1,"outcome_goal_protocol":1,"frozen_review_protocol":1,"advisory_launcher_available":false}'
    ;;
  --help|-h)
    [ "$#" -eq 1 ] || { usage >&2; exit 64; }
    usage
    ;;
  code-reviewer)
    printf '%s\n' 'Code-Reviewer must be dispatched by its live Foreman inside the guarded broker.' >&2
    exit 78
    ;;
  architect|foreman|crew)
    base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
    exec python3 "$base/guarded_runtime.py" "$@"
    ;;
  *) usage >&2; exit 64 ;;
esac
