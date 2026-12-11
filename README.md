# github-workflows-skill

An agent skill for GitOps people: it makes your coding agent aware of **every GitHub Actions workflow you have access to**, so it reuses what already exists instead of writing new scripts or doing things by hand.

Works with [OpenCode](https://opencode.ai), Claude Code and any agent that supports the open [Agent Skills](https://agentskills.io) format.

## The problem

You build good workflows: deploys, infra changes, secret rotation, config syncs. Then a new agent session starts, doesn't know they exist, and rebuilds the same thing as a one-off script.

The usual fix is listing workflows in `AGENTS.md`. That bloats the file every session loads and goes stale the moment someone adds a workflow.

## The approach

- **Nothing in AGENTS.md.** The skill's description tells the agent when to load it: before deploy, pipeline, infra, cloud, config, GitOps or SecOps work.
- **Live discovery.** The skill queries GitHub through `gh` for every repo the active user can reach (own, collaborator and org repos), so the list is never stale.
- **Lean output.** One line per workflow: `owner/repo | name | path | state | description`.
- **Safe by default.** The agent asks for confirmation before triggering any workflow.

## Built to be cheap on tokens

- **Short trigger.** Only the name and one-line description sit in context every session (a few dozen tokens). It triggers on the moment of manual action, not on every infra topic.
- **Lean body.** The instructions are a handful of lines; the work happens in a script, not in the prompt.
- **Compact output.** The script searches by keyword, strips the `.github/workflows/` prefix and caps output at 40 lines (`MAX_LINES` to change), with a hint to narrow the search.
- **Details on demand.** Full YAML is read only for a workflow that looks like a match.

## Install

Requirements: [`gh`](https://cli.github.com), authenticated with `gh auth login`.

```bash
git clone https://github.com/Neverdecel/github-workflows-skill.git
cd github-workflows-skill
./install.sh            # OpenCode: ~/.config/opencode/skills
./install.sh claude     # Claude Code: ~/.claude/skills
./install.sh all        # OpenCode, Claude Code and ~/.agents/skills
```

Restart your agent afterwards.

For a single project, copy `skills/github-workflows` into the repo's `.opencode/skills/` (or `.claude/skills/`) instead.

## The helper script

The skill ships a small script you can also run yourself:

```bash
list-workflows.sh                     # all workflows you can access
list-workflows.sh deploy              # filter by keyword
list-workflows.sh --owner my-org      # one org only
list-workflows.sh --repo me/infra     # one repo
list-workflows.sh --refresh           # ignore the 1-hour cache
list-workflows.sh --no-desc           # faster: skip reading description lines
```

Repos are scanned in parallel and results are cached for an hour in `~/.cache/github-workflows-skill`. On a large org the first run can take a while; filter by `--owner` to speed it up.

GitHub Enterprise Server: set `GH_HOST` to your host, as you would for `gh` itself.

## Descriptions (optional, recommended)

GitHub workflows have no description field. Add one line at the very top of a workflow file and the skill will show it:

```yaml
# description: Deploys infra to staging/prod via Terraform; manual dispatch with env input
name: Deploy infra
on:
  workflow_dispatch:
```

Workflows without this line still show up, with `-` as the description.

## License

MIT
