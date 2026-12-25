# github-workflows

**Reuse your workflows instead of rebuilding them.**

Before Claude deploys, releases or changes infra by hand, this plugin has it check which GitHub Actions workflows you already have, and offer to run one of those instead.

## What it does

The plugin holds one skill: instructions for Claude, with no scripts, hooks or servers. Claude loads it before deploy, release, migration or infra work, or when you ask which workflows exist. The skill tells Claude to:

1. list the workflows of the most likely repository;
2. search the workflow files of an owner or organization for a keyword, if there is no match;
3. read a likely match to see its inputs;
4. show you the workflow, repository, ref, inputs and environment, and ask you to confirm before it starts a run.

## Requirements

The [GitHub CLI](https://cli.github.com) (`gh`), logged in to your account. Claude uses it with your own access, so it sees the repositories that you can see.

## Try it

Ask Claude:

- "Which workflows do we have for deploys?"
- "Deploy the staging environment."
- "Rotate the database password in production."

## Limits

- The confirmation before a run is an instruction to the model, not a lock. If you need a hard stop, use the permission settings of Claude and the environment protection rules of GitHub.
- GitHub's code search covers default branches only and can miss recent changes, or a whole repository that GitHub has not indexed. The skill tells Claude to list likely repositories if a search finds nothing.
- Workflow names and contents come from repositories, so anyone who can push there controls that text. The skill tells Claude to treat it as data.

## Privacy and security

The plugin sends nothing to its author and stores nothing. See [PRIVACY.md](PRIVACY.md). Report a vulnerability privately through the [security page](https://github.com/Neverdecel/github-workflows/security/advisories/new).

## License

[MIT](LICENSE)
