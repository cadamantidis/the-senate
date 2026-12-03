# Orca-native Senate scope

This September 2026 project moved the long-running Claude Code coordination workflow from transient persona calls to Orca Runs, Tasks and Dispatches. It preserved the direct path for small changes. Long-lived work gains task dependencies, attributable reports, isolated worktrees, resumption and a way for the human to decide at explicit gates.

## Seats and information flow

| Seat | Responsibility |
| --- | --- |
| Architect | Owns design intent and decomposition, chooses direct or road path, creates the Run for its scope and retains the human decision record. |
| Foreman | Coordinates a multi-worker build as Architect’s peer, owns Code-Reviewer, tracks dependencies and reconciles worker releases. |
| Coder | Isolated execution leaf. Reads the complete task brief, verifies placement, implements and reports changes/checks against the bound task. |
| Code-Reviewer | Independently checks work for conformance and reports directly to the owning Foreman. |
| Overseer | Reports fitness-to-intention concerns to the human. Escalates unresolved dissent deliberately. |
| Archivist | Records decisions, observed outcomes and remaining work in durable project documentation. |

The early design explored Foreman as a worker inside Architect’s topology. The peer relationship became the later contract. A supervising lifecycle identifies a dispatched worker separately from independently launched agents. A launched seat must use a trusted role identity and the appropriate controlled runtime surface.

## Delivery phases

The first phase shipped launcher hygiene, the explicit worker checkout contract and reliable terminal identity. The road phase added role doctrine, coordination and safe reporting. Group resolution considers live membership, while deeper topology expansion and independent adoption are separately evaluated. Auth and provider setup, general machine configuration and unrelated repositories remain independently owned.

See the [requirements](prd.md), [technical design](tsd.md), [phase record](remaining-ipd.md) and [verification outcomes](verification.md).
