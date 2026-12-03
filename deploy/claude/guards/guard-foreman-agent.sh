#!/bin/sh
# senate-guard: agent-policy v1
# The seat's PreToolUse guard for the Agent matcher (D30, TSD 2.40.1 C2s).
# Source of truth for the copy senate-arm.sh installs root-owned under
# /usr/local/libexec/senate/; the charter carries a one-line pointer to it.
# Exercised directly by deploy/claude/test-hooks.sh. Unchanged by D30.
INPUT=""
while IFS= read -r line || [ -n "$line" ]; do
  INPUT="$INPUT$line"
done
# ==== THE CALLER DISCRIMINATOR (D23, TSD 4.12) ===========================
# A dispatched subagent may NOT dispatch further: an implementer is a leaf.
# This turns a sentence in a charter into a hook. "Coder never dispatches
# further itself" was until now prose asking a model to decline a capability
# it actually held, and a gate that lives only in a charter is a preference.
#
# Spoof-safe in both directions, unlike the Edit|Write polarity: a seat that
# forged subagent-hood would only deny itself, and a subagent cannot remove
# the field. The quoted form is used anyway, for one reviewable idiom across
# all three matchers. agent_type must never be substituted -- it is present
# for an --agent main session, so it would deny every seat its own Agent.
case "$INPUT" in
  *'"agent_id"'*)
    echo "Senate guard (D23): denied. A dispatched agent is a LEAF and may not dispatch further agents -- that is what keeps the depth of the road a coordinator's decision rather than an implementer's. Report what you need upward to whichever agent dispatched you; it holds the authority to dispatch, and you do not." >&2
    exit 2
    ;;
esac

case "$INPUT" in
  *'"subagent_type":"'*) REST="${INPUT#*\"subagent_type\":\"}" ;;
  *'"subagent_type": "'*) REST="${INPUT#*\"subagent_type\": \"}" ;;
  *) REST="" ;;
esac
VALUE="${REST%%\"*}"
case "$VALUE" in
  coder|code-reviewer|Explore) exit 0 ;;
esac
echo "Foreman may dispatch only coder (implementation), code-reviewer (conformance) and Explore (reconnaissance). Any other agent type would hold code meaning on Foreman's behalf, which is the thing this charter exists to prevent." >&2
exit 2
