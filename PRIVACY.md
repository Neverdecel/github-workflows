# Privacy

github-workflows runs on your own computer. The skill and its scripts send
nothing to the author and contain no analytics. This page is about the version
with the scripts; the edition in `plugin/` has [its own page](plugin/PRIVACY.md).

## What it reads

`list-workflows.sh` uses your own `gh` login to read from GitHub:

- the names of the repositories in the scope you choose, private ones included;
- the name, file path and state of their GitHub Actions workflows;
- the workflow files, to find a `# description:` line in the first 5 lines.
  With `--no-desc` it does not read the files.

The script never asks for or prints your GitHub token; `gh` handles the login.

## Where requests go

Only to GitHub, or to the GitHub Enterprise host that `gh` uses, for example
through `GH_HOST`, and always through `gh`. The skill also tells the agent to read a matching workflow
with `gh`, and to start one after you confirm. The inputs of that run then go to
GitHub. `gh` is a separate program with its own settings, telemetry and terms.

## What it stores

The list (repository, workflow name, file, state, description) is kept in
`~/.cache/github-workflows`, or in `$XDG_CACHE_HOME/github-workflows` if that is
set. The files are created so that only your user account can read them.

A list older than 1 hour is not used: the next search with the same scope and
options replaces it. Nothing deletes it before that. An incomplete list is not
stored. To delete everything:

```bash
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/github-workflows"
```

## Your agent and other services

Your agent sees what the script prints, and so does the provider of its model.
Their own terms apply to that text, and so do the terms of the marketplace or
directory you install from.

## Contact

Questions: [open an issue](https://github.com/Neverdecel/github-workflows/issues).
Security problems: report them privately, see [SECURITY.md](SECURITY.md).
