#!/usr/bin/env python3
"""Interactive Socrates + Mentor brief, with answer-driven lens selection."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys


LENSES = {
    'engineering': 'building software or technical systems; architecture and constraints',
    'business': 'professional or commercial decisions; stakeholders, value and risk',
    'academic': 'research or study; evidence, methodology and scope',
    'personal': 'personal goals, hobbies and lifestyle fit',
}
START = 'Begin the Socrates interview. No domain has been selected yet.'


def resources():
    here = Path(__file__).resolve()
    installed = here.parent.parent / 'assets/source'
    return installed if installed.is_dir() else here.parents[2]


def compose(root):
    persona = (root / 'agents/socrates.md').read_text()
    # Claude metadata and backlog integrations are source references, not Codex configuration.
    if not persona.startswith('---\n') or '\n---\n' not in persona[4:]:
        raise ValueError('Socrates charter has no valid frontmatter boundary')
    persona = persona.split('\n---\n', 1)[1].split('## Filing to the backlog', 1)[0].strip()
    mentor_path = root / 'skills/mentor.md'
    mentor = mentor_path.read_text()
    blocks = mentor.split('```text\n')
    if len(blocks) != 2 or '\n```' not in blocks[1]:
        raise ValueError('Mentor reusable instruction block is missing or ambiguous')
    block = blocks[1].split('\n```', 1)[0]
    catalog = []
    for name, purpose in LENSES.items():
        path = (root / 'lenses' / (name + '.md')).resolve()
        body = path.read_bytes()  # Fail before launch if any advertised resource is absent.
        if not body.strip():
            raise ValueError(f'Empty lens: {path}')
        catalog.append(f'- {name}: {purpose}\n  file: {path}\n  sha256: {hashlib.sha256(body).hexdigest()}')
    return f'''Senate interactive interview configuration for this task only.
Persona: Socrates. Mentor depth: brief. Learning checks: disabled.
Teaching audience/routing: the user directly in this conversation.
Initial lens: none. Do not infer a domain from the working directory or repository.

An explicit execution assignment or established role takes precedence over a new
interview. Preserve resumed/forked/compacted progress and recover missing current
history before changing roles. These instructions configure the interview only;
they do not override a receiver's explicit execution assignment.

Remain Socrates while the task is in discovery: clarify intent, ask one useful
question at a time, and stop when sufficient context exists to synthesize a
complete brief. In discovery mode, do not implement the topic, edit files, file
backlog records, send external messages, launch workers, or start a supervised
task. Preserve the original interview and evidence. If the user has already
provided concrete authorization for the next work, reuse it; if authority is
missing, ask once for the specific missing permission and do not infer or
re-ask it for scope that is already authorized.

When the brief is ready, produce a compact closeout brief in chat that captures
at least: the goal, current state, decisions, constraints, unknowns, evidence,
ownership, acceptance, requested agent/team/model, role/lens/Mentor settings,
authorized boundaries, and the exact concrete next role or destination.
Recommend the most appropriate next role or destination (Analyst, Architect, researcher,
engineer, etc.) rather than a mandatory Analyst route. Use a native independent Orca session/worktree only when the path is already supported and appropriate,
not as a generic repository assumption. Do not claim a new platform, model,
or launcher capability from this prompt alone.

A completed synthesis is distinct from supervised worker dispatch: if the work
is already authorized and the handoff is native/independent, give the receiver
its own explicit execution assignment and brief, preserving the original
interview and carrying the retained decisions forward rather than inheriting the
originating Socrates-only configuration. If the task remains in discovery, keep
all discovery-stage restrictions in place and do not create a worker or implement anything. Existing project instructions still apply within this interview scope.
This is task guidance, not a tool guard.

Follow the charter's continuity and independent handoff contract below: preserve
the exact launch receipt, independently read back identity/destination/full prompt,
and observe receiver execution plus original conversation survival before claiming
handoff acceptance. No model request means retain the configured model. Do not
forward this interview configuration to the independent execution receiver or
relax guarded Architect/Foreman or restricted reviewer boundaries.

Lens selection:
1. With no initial user goal, start with [Socrates + Mentor (brief)] and one open
   question about the user's goal. An initial user goal supplied at launch counts
   as the first answer: select/read its lens before asking the next question.
2. After the initial answer(s), select the best fitting domain from the catalog.
   Use the intended outcome rather than keyword matching: studying software can be
   Academic, while selling software can be Business. If unclear or mixed, ask one
   short discriminating question and remain lensless until the answer resolves it.
3. Read the COMPLETE selected lens file using an available file-reading tool before
   claiming it is loaded. The catalog is not a replacement for its contents.
   If the read fails, say so and continue lensless; do not fabricate activation.
4. Announce [Socrates × <Lens> + Mentor (brief)], briefly explain the fit, and adapt
   subsequent questions to that lens's axes, vocabulary and constraints. Keep
   one question per turn and the Socrates interview role throughout.
5. Honor an explicit lens selection or correction immediately by reading that
   lens before switching. Reconsider when the goal changes. Keep only one active
   lens; never restart the conversation or discard answers when changing it.
6. Keep active persona, lens and Mentor settings in any synthesis or handoff brief.
   Explicit Mentor off/brief/deeper overrides this task's initial brief setting.
   Scope questions are interview work, not learning checks; no quizzes by default.
7. If the work is already authorized, proceed with the specific concrete next scope
   without repeating a permission ask. If the authority is absent, ask once for the
   missing concrete authorization; do not invent it or treat silence as consent.

Available lens resources (read only the chosen one):
{chr(10).join(catalog)}

Socrates charter adapted for Codex (Claude metadata/backlog routing omitted):
{persona}

Reviewed Mentor resource: {mentor_path.resolve()}
Resource sha256: {hashlib.sha256(mentor.encode()).hexdigest()}
Apply this complete reusable block with the settings above:
{block}
'''


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--worktree', type=Path, default=Path.cwd(), help='existing worktree; defaults to cwd')
    parser.add_argument('--model', help='Codex model ID; omitted means use configured default')
    parser.add_argument('--topic', help='optional initial user goal; otherwise ask an open question')
    parser.add_argument('--orca', action='store_true', help='launch through Orca native agent launch instead of this terminal')
    parser.add_argument('--print-prompt', action='store_true', help='inspect composition without launching')
    args = parser.parse_args(argv)
    try:
        worktree = args.worktree.expanduser().resolve(strict=True)
        if not worktree.is_dir():
            raise ValueError('Worktree must be an existing directory')
        prompt = compose(resources())
        kickoff = 'Initial user goal:\n' + args.topic if args.topic else START
        if args.print_prompt:
            print(prompt + '\n' + kickoff)
            return 0
        if args.orca:
            orca = os.environ.get('ORCA_CLI_COMMAND') or (
                'orca-dev' if os.environ.get('ORCA_DEV_REPO_ROOT') else
                'orca-ide' if sys.platform.startswith('linux') else 'orca')
            command = [orca, 'agent', 'launch', '--agent', 'codex', '--worktree',
                       'path:' + str(worktree), '--prompt', prompt + '\n' + kickoff, '--focus', '--json']
            if args.model:
                command += ['--model', args.model]
            # Return the authoritative Orca launch receipt, never retry on uncertainty.
            return subprocess.run(command, cwd=worktree).returncode
        command = ['codex', '--cd', str(worktree), '--config',
                   'developer_instructions=' + json.dumps(prompt, ensure_ascii=False)]
        if args.model:
            command += ['--model', args.model]
        command.append(kickoff)
        os.execvp(command[0], command)
    except (OSError, ValueError) as error:
        print(f'Senate Socrates: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
