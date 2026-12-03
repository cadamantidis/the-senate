# Codex guarded-role migration assessment

The migration goal was to retain the role boundaries of the Claude deployment while using Codex for supervised design and implementation. The required properties were mediated role capabilities, canonical project paths, protected policy and credentials, runtime-attested identity, peer Architect/Foreman roles, Foreman ownership of review and no child delegation outside the admitted role contract.

## Alternatives considered

- Prompt-only persona composition preserves a design stance and ordinary review advice. It carries no enforced role boundary.
- Native sandboxing provides an execution boundary. Role-aware review ownership and protected path distinctions still require an independent capability broker and evidence of the effective policy.
- A broker provides a narrow task and tool surface, separate role identities and independently attributable task evidence. This route was selected for guarded roles.

## Acceptance conditions

Before input delivery, verify exact runtime compatibility, effective thread policy, guarded workspace identity, expected tool inventory and routing ownership. Exercise positive mediated operations and negative protected-path cases. Require an actual accepted input receipt and a matching completion observation. Use an independently scoped acceptance fixture and preserve source, installed package and live integration results separately. Ordinary dispatch continues to refuse guarded-role requests on its own route.

Primary protocol reference: [OpenAI App Server documentation](https://learn.chatgpt.com/docs/app-server).
