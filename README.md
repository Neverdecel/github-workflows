# github-workflows

[![CI](https://github.com/Neverdecel/github-workflows/actions/workflows/ci.yml/badge.svg)](https://github.com/Neverdecel/github-workflows/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Agent Skills](https://img.shields.io/badge/Agent_Skills-SKILL.md-black)](https://agentskills.io)

**Reuse your workflows instead of rebuilding them.**

An agent skill for GitOps people: before your coding agent deploys, releases or changes infra by hand, it checks which GitHub Actions workflows you already have and offers to run one of those instead.

Works with [OpenCode](https://opencode.ai), Claude Code, Codex and any agent that reads the open [Agent Skills](https://agentskills.io) format.

## The problem

You build good workflows: deploys, infra changes, secret rotation, config syncs. Then a new agent session starts, doesn't know they exist, and rebuilds the same thing as a one-off script.

The usual fix is listing workflows in `AGENTS.md`. That bloats the file every session loads and goes stale the moment someone adds a workflow.

## What it looks like

Output of [the helper script](#the-helper-script) for the workflow of this repository:

```
$ list-workflows.sh --repo Neverdecel/github-workflows
Neverdecel/github-workflows | CI | ci.yml | active | Lints the shell scripts, runs the script tests and validates the skill on every push and pull request
```

The skill tells the agent to look for a likely match in lines like this, and to ask you before it runs a workflow.

## How it works

- **Nothing in AGENTS.md.** The skill's description tells the agent when to load it: before deploy, release, migration or infra work done by hand.
- **Live discovery.** A script asks GitHub through `gh` which workflows exist, so there is no list to maintain. Results are cached for an hour; `--refresh` skips the cache.
- **Lean output.** One line per workflow: `owner/repo | name | file | state | description`, capped at 40 lines.
- **Asks first.** The skill tells the agent to ask for your confirmation before it triggers a workflow. See [Limits](#limits).
- **Honest about gaps.** If a rate limit or another error stops part of the scan, the script says the result is partial and doesn't cache it. One exception: a 404 counts as "no workflows". GitHub also answers 404 for a private repo you can't access, so check the name and your access if a repo seems empty.

## Install

Requirements: bash and [`gh`](https://cli.github.com), authenticated with `gh auth login`.

With the [`skills` CLI](https://github.com/vercel-labs/skills), which knows each agent's skill paths:

```bash
npx skills add Neverdecel/github-workflows
```

**As a Claude Code plugin** (2.1.275 or later), in a Claude Code session:

```text
/plugin install github-workflows --marketplace Neverdecel/github-workflows
```

This installs the version with the helper script. The [`plugin`](plugin) folder holds an edition for the Claude plugin directory, which accepts scripts only from Verified organizations: there the skill uses `gh` commands only, without the cache, the scan of all your repos and the description column.

Or by hand:

```bash
git clone https://github.com/Neverdecel/github-workflows.git
cd github-workflows
./install.sh            # OpenCode: ~/.config/opencode/skills
./install.sh claude     # Claude Code: ~/.claude/skills
./install.sh agents     # cross-agent: ~/.agents/skills
./install.sh all        # all three
```

Use one method and one edition, not several: Claude Code can otherwise load the skill twice.

After `npx skills add` or an install by hand, restart your agent. For a single project, copy `skills/github-workflows` into the repo's `.opencode/skills/`, `.claude/skills/` or `.agents/skills/` instead.

## The helper script

The skill ships `scripts/list-workflows.sh`, which you can also run yourself from the installed skill folder:

```bash
SCRIPT=~/.config/opencode/skills/github-workflows/scripts/list-workflows.sh   # or your agent's skill dir

$SCRIPT                      # workflows in repos you own or collaborate on
$SCRIPT deploy               # filter by keyword
$SCRIPT --owner my-org       # every non-archived repo of one org
$SCRIPT --repo me/infra      # one repo
$SCRIPT --all                # also every org you belong to (slow on big orgs)
$SCRIPT --dynamic            # include GitHub-managed workflows (CodeQL, Dependabot, Copilot)
$SCRIPT --no-desc            # fewer API calls: skip description lines
$SCRIPT --refresh            # ignore the 1-hour cache
```

| Variable | Default | Purpose |
| --- | --- | --- |
| `MAX_LINES` | `40` | Lines printed before the "narrow your search" hint |
| `PARALLEL` | `4` | Repos scanned at once; lower it if you hit secondary rate limits |
| `GH_HOST` | `github.com` | GitHub Enterprise Server host, as for `gh` itself |

Results are cached for an hour in `~/.cache/github-workflows` (readable only by you, since it lists private repo names). Each scope and option set has its own cache file.

**Cost on large orgs.** Reading descriptions takes one API call per workflow. On an org with hundreds of repos, use `--owner` with a keyword, or `--no-desc`, rather than `--all`.

## Descriptions (optional, recommended)

GitHub workflows have no description field. Add one line at the very top of a workflow file and the skill will show it:

```yaml
# description: Deploys infra to staging/prod via Terraform; manual dispatch with env input
name: Deploy infra
on:
  workflow_dispatch:
```

Workflows without this line still show up, with `-` as the description.

## Security

Workflow names and descriptions come from repository contents, so anyone who can push to a scanned repo controls that text. The script strips control characters, removes the column separator and caps descriptions at 120 characters, and the skill tells the agent to treat them as data. It also tells the agent to ask you before it triggers a workflow. Treating text as data and asking first are instructions to the model; the cleaning is done by the script. If you scan org repos you don't trust, prefer `--owner` or `--repo` for specific ones.

Report a vulnerability privately: see [SECURITY.md](SECURITY.md). What the script reads and stores is in [PRIVACY.md](PRIVACY.md).

## Limits

- **The confirmation is not a lock.** It is an instruction to the model. If you need a hard stop, use your agent's permission settings.
- **Loading is up to the agent.** The script has automated tests, but we have not yet recorded a test of how reliably an agent loads the skill before a deploy. If yours doesn't, [open an issue](https://github.com/Neverdecel/github-workflows/issues).
- **Small setups may not need it.** For one repo with a few workflows, a line in `AGENTS.md` may be enough. The skill is meant for workflows spread over many repos.

## Development

```bash
bash tests/run.sh      # script tests with a fake gh and temporary homes: no network, no token
shellcheck install.sh tests/*.sh skills/github-workflows/scripts/*.sh
```

CI also checks that `plugin/` holds only file types that the Claude plugin directory accepts, and validates both skills against the Agent Skills spec with [`skills-ref`](https://github.com/agentskills/agentskills/tree/main/skills-ref). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

Maintained by [@Neverdecel](https://github.com/Neverdecel) with help from AI agents.

## License

[MIT](LICENSE)
