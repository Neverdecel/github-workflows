# Security

Report vulnerabilities privately: **Security > Report a vulnerability** on
[Neverdecel/github-workflows](https://github.com/Neverdecel/github-workflows/security/advisories/new).
Do not open a public issue with exploit details or credentials.

## Scope

github-workflows is a skill (instructions for an agent), a script that reads
from GitHub through your own `gh` login, and an install script. The edition in
`plugin/` has only the instructions, with `gh` commands. It is **not** a
sandbox. The confirmation before a workflow run is an instruction to the model,
not a lock.

In scope:

- `list-workflows.sh` or `install.sh` running code from a scanned repository,
  changing something on GitHub, or deleting or exposing your files.
- Text from a scanned repository that gets past the cleaning: control
  characters, extra columns or rows, or a changed file name that looks real.
- The local cache being readable by other users of the machine.
- Instructions in the skill that lead an agent to leak data or run unintended
  code.
- Secrets in this repository.

Out of scope:

- A model that skips the confirmation, or follows text in a workflow name or
  description although the skill says to treat it as data. The skill can only
  ask. Use your agent's permission settings and GitHub's environment protection
  rules when you need a hard stop.
- What a workflow does after it starts. That is up to its repository.
- Vulnerabilities in `gh`, GitHub or your agent. Report those to their makers.
