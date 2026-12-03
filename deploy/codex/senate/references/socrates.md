# Socrates interactive launch

From an existing Orca worktree, launch Codex with Socrates, Mentor brief, learning
checks disabled, and no initial lens:

```sh
python3 ~/.agents/skills/senate/scripts/senate-socrates.py
```

Use that command as Orca's custom execution command, or run it in the worktree's
terminal. It uses the current directory and configured Codex model. No repository
instructions, global config, authentication or permissions are rewritten. This is
an ordinary interactive persona session; the guarded crew launcher is separate.

To open the native Orca Codex surface (chat or terminal according to your settings):

```sh
python3 ~/.agents/skills/senate/scripts/senate-socrates.py --orca --worktree /absolute/project/worktree
```

The script supports `--model MODEL`, `--topic 'initial goal'`, and `--print-prompt`
for inspection without launch. It also runs from a Senate checkout at
`deploy/codex/senate-socrates.py` before package installation. The installed command
becomes available with the next authorized Senate package deployment; source
changes alone do not update an existing installed package.

Socrates asks one question at a time. Based on the initial answers, it selects
Engineering, Business, Academic or Personal, reads the complete chosen resource,
announces the selection and continues the same interview. Ambiguous/mixed goals
get one clarifying question. You can name or change the lens explicitly; a change
preserves earlier answers. Mentor teaching uses **[Mentor]** and stays brief unless
you change it. Discovery stops when the next useful action has enough context.
The synthesis retains decisions, evidence, ownership and acceptance, and recommends
the next role and destination for the domain. Existing concrete authorization is
reused; only missing authority needs a targeted question. Discovery itself does
not permit implementation, backlog filing or worker launch.

An already-authorized independent handoff uses supported native Orca facilities
and a self-contained explicit execution brief, preserving the original interview.
The receiver uses its own role configuration and retained decisions without
restarting discovery for settled requirements. Git worktrees are appropriate for
repository changes, not mandatory for every domain. Retain the launch receipt,
independently read back the exact destination, effective identity and complete
prompt, and observe receiver execution plus original conversation survival before
claiming acceptance. Guarded roles and supervised reporting restrictions remain
separate and unchanged.

The direct custom command supplies task instructions through Codex's documented
`developer_instructions` configuration override and an initial prompt. `--orca`
supplies the same composition through Orca's documented agent launch prompt,
preserving native surface selection. Both inherit runtime tools and permissions:
persona behavior is instruction-based, not an enforced read-only boundary.
Lens activation is model behavior and must be distinguished from static packaging
checks; inspect the resource read and subsequent response when validating it live.

Primary references: [Codex CLI](https://learn.chatgpt.com/docs/cli/reference),
[configuration](https://developers.openai.com/codex/config-reference), and the
installed version's `orca skills get orca-cli` / `orca agent launch --help`.
