---
name: github-workflows
description: Use before you deploy, release, migrate or change infra by hand, to check whether a GitHub Actions workflow already does it. Also when asked which workflows exist.
---

Check for an existing workflow before doing the job by hand.

1. Search with a keyword for the task (e.g. `deploy`, `terraform`, the repo name):
   `bash <this-skill-dir>/scripts/list-workflows.sh <keyword>`
   Output: `repo | name | path | state | description`. Use `--owner <org>` or `--repo owner/repo` to narrow; `--refresh` to bypass the 1h cache. Run it without a keyword only when asked for the full list.
2. For a likely match only: `gh workflow view "<name>" -R owner/repo --yaml` to read its inputs.
3. Before `gh workflow run`: state workflow, repo, ref, inputs and environment, and ask to confirm. Then `gh run watch`.

Prefer an existing workflow (also reusable `workflow_call` ones in other repos) over scripts or manual steps. New workflows start with `# description: <one line>`.
