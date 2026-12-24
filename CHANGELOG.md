# Changelog

## Unreleased

### Fixed
- Large results no longer end the script early with exit code 141. A long list now always gets its "... more" line, and a scan with many failed repos still prints the results it has and the partial note.
- A workflow with a long non-ASCII name or description no longer disappears from the list. Many versions of `cut` could cut a character in two, and `grep` then dropped the row. A keyword search also finds such a row when the cache was written in another locale.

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
