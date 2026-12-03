# Senate peer messaging

Architect and Foreman are coordinator peers. Each independently launched seat owns one Run and binds its terminal to that Run. A native Dispatch identifies supervised workers, while the peer’s Run identifies its durable inbox. A peer introduction carries the expected persona and verified Run. Ordinary messages use the peer’s confirmed address and preserve the separate Coder and Code-Reviewer routing contracts.

## Delivery and lifecycle

1. Verify the expected seat, registered runtime identity and active Run before introduction.
2. Resolve a single destination. Ambiguous, stale or unregistered peers stop the send.
3. Use a bounded text message and verify the delivery receipt. Unknown effects require reconciliation before retry.
4. The recipient drains its Run and acknowledges the exact consumed batch. Acknowledgement follows processing. Retain undelivered or unacknowledged records until reconciled.
5. Release seat-owned resources after delivery obligations settle. Preserve evidence of any retained Runs or tasks.

A seat can introduce a peer after launch. The introduction changes its address book, while task ownership and Reviewer reporting remain independently enforced. Leaf workers cannot present themselves as peer coordinators. Peer delivery is an ordinary message, with no implicit decision, approval or direct worker dispatch.

## Historical substrate observations

Direct Run addressing reached a distinct peer mailbox without reflecting to the sender’s inbox. A terminal-only address could be non-durable or map to a bound Run, so the design requires an explicit verified Run. Broadcast reached unrelated sessions in the historical live test. The resulting design permits a single verified recipient. Delivery batches were available again before acknowledgement. Cross-repository placement remained outside later same-repository requalification.

A successful send establishes delivery evidence for a recipient mailbox. It does not establish that the peer processed the message. See the [Orca-native scope](../the-senate/features/orca-native-senate/scope.md) and [verification outcomes](../the-senate/features/orca-native-senate/verification.md).
