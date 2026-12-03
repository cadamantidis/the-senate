#!/bin/sh
# Explicit target selection preserves the original Claude installer contract.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
case "${1-}" in
  codex) shift; exec "$ROOT/deploy/codex/install.sh" "$@" ;;
  claude)
    shift
    [ "$#" -eq 0 ] || { echo 'Claude installer takes no arguments.' >&2; exit 64; }
    exec "$ROOT/deploy/claude/install.sh"
    ;;
  *) echo 'Usage: ./install.sh codex <plan|apply|verify|doctor|rollback> [options] | claude' >&2; exit 64 ;;
esac
