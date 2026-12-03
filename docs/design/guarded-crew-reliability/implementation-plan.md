# Guarded crew reliability implementation plan

1. Recover the observed failure and write deterministic tests for a completed turn with absent Coder evidence, failed checks, and a missing successful Reviewer diff.
2. Add operator task envelopes and the separate evidence evaluator at the broker’s existing dispatch boundary. Preserve sandbox and policy scope.
3. Extend acceptance to record partial or failed receipts before teardown. Verify failure retention, owner attribution and configuration preservation.
4. Ask a Foreman-owned Code-Reviewer to inspect the bounded source diff, contract and check evidence. Run fresh source and installed fixtures independently of package installation.
5. Verify the separate adapter consumes schema-2 results truthfully before claiming native acceptance.

See the [detailed specification](tsd.md) for required order, data fields, status semantics and acceptance predicates. [Implementation results](implementation-status.md) distinguish the observed failure and separately admitted successful acceptance.
