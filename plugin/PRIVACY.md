# Privacy

The github-workflows plugin is a set of instructions for Claude. It contains no
program and no analytics, and it sends nothing to the author.

## What Claude reads with it

Through your own `gh` login, Claude reads from GitHub:

- the names of repositories, private ones included, of the owner it searches;
- the name, file name and state of their GitHub Actions workflows;
- the workflow files that look like a match;
- the status of a run that you let it start.

The skill never asks for your GitHub token; `gh` handles the login.

## Where requests go

Only to GitHub, or to the GitHub Enterprise host that `gh` uses. A code search
sends the keyword and the owner name to GitHub. After you confirm a run, its
inputs go to GitHub too. `gh` is a separate program with its own settings,
telemetry and terms.

## What it stores

Nothing. The plugin keeps no cache and writes no files.

## Claude and other services

What `gh` prints becomes part of your conversation with Claude, so Anthropic's
terms and your Claude settings apply to it.

## Contact

Questions: [open an issue](https://github.com/Neverdecel/github-workflows/issues).
