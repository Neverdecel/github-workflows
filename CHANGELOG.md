# Changelog

## Unreleased

### Fixed
- Large results no longer end the script early with exit code 141. A long list now always gets its "... more" line, and a scan with many failed repos still prints the results it has and the partial note.
- A workflow with a long non-ASCII name or description no longer disappears from the list. Many versions of `cut` could cut a character in two, and `grep` then dropped the row. A keyword search also finds such a row when the cache was written in another locale.
- A `MAX_LINES` that is not a whole number of 1 or more now gives a clear error and exit code 2 before the scan starts. Before, `0` and `-5` hid workflows and could give a wrong count of the hidden ones, and `abc` ended the script with an error from `head`.
- `install.sh` no longer deletes the clone it runs from. With the clone in the target skills folder, for example `~/.claude/skills/github-workflows`, it deleted the whole clone, including local changes, and installed nothing. It now stops with an error before it changes any target.

## 0.2.0 — 2026-12-23

### Fixed
- A keyword with no match now lists the workflows that exist instead of a bare "no matching workflows", so a deploy workflow called "Promote to prd" isn't missed.
- A rate-limited or denied scan no longer passes as a complete list: failed repos are reported, the result is marked partial and nothing is cached. Repos with Actions turned off (HTTP 404) still count as empty, not failed.
- If the repository list itself can't be fetched, the script exits with an error instead of printing "no matching workflows".
- `--owner` or `--repo` with no value now gives a clear error instead of `unbound variable`.
- `--no-desc` and normal runs no longer share one cache file.

### Changed
- Default scope is repos you own or collaborate on. `--all` adds every org you belong to; `--owner ORG` covers one org.
- GitHub-managed workflows (CodeQL, Dependabot, Copilot) are hidden unless you pass `--dynamic`.
- Parallel scans drop from 8 to 4 (`PARALLEL` to change), to stay clear of secondary rate limits.
- Workflow names and descriptions are cleaned (control characters stripped, `|` replaced, length capped), and the skill treats them as data.
- The skill reads and runs workflows by file name, since names aren't unique. The output's path column is now called `file`.
- The cache is written readable only by you.
- SKILL.md has `license`, `compatibility` and `metadata` frontmatter.

### Added
- Script tests against a fake `gh` (`tests/run.sh`), plus Agent Skills spec validation in CI.
- `npx skills add` install, a security section and a development section in the README.

## 0.1.0 (untagged)

- Initial version: the `github-workflows` skill, `list-workflows.sh` and `install.sh`.
