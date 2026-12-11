---
name: github-workflows
description: Use before any deploy, pipeline, CI/CD, infra, cloud, secrets, config, GitOps or SecOps task, before writing a new workflow or script for such work, or when asked which GitHub Actions workflows exist. Lists every workflow available to the active gh user so existing ones get reused instead of rebuilt.
---

# GitHub workflows discovery

GitOps first: if a workflow already does the job, use it. Always query live; never rely on memory of which workflows exist.

## Find workflows

1. Check the active account and host: `gh auth status`
2. List workflows across every repo the user can access (own, collaborator and org repos; archived skipped):
   `bash <this-skill-dir>/scripts/list-workflows.sh [keyword]`
   - Output: `owner/repo | name | path | state | description`, one line per workflow.
   - Narrow it down: `--owner <org>`, `--repo owner/repo`, or a keyword (`deploy`, `terraform`, `azure`, ...).
   - Results are cached for 1 hour; `--refresh` rebuilds.
3. Inside a cloned repo, `gh workflow list --json name,path,state` is enough.
4. Only for a workflow that looks relevant, read what it does and its inputs:
   `gh workflow view "<name>" -R owner/repo --yaml`
5. Recent runs, if useful: `gh run list -R owner/repo --workflow "<name>" --limit 5`

## Rules

- Prefer an existing workflow, including one in another repo or a reusable workflow (`on: workflow_call`), over new scripts or manual steps. Say which one you found and why it fits.
- Before `gh workflow run`, state the workflow, repo, ref, inputs and target environment, and ask for confirmation. Always ask for production-like environments.
- After triggering, follow it with `gh run watch` and report the result.
- Keep output lean: show matching lines, not full YAML, unless asked.
- When creating a new workflow, start the file with `# description: <one line>` so this skill can show it.
