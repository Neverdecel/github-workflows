# Changelog

## 0.4.0 — 2026-12-25

### Added
- `plugin/`: an edition for the Claude plugin directory, which accepts scripts only from Verified organizations. Its skill does the search with `gh` commands and has no script, cache or description column. The version with the script and the ways to install it stay the same.
- CI checks that `plugin/` holds only file types that the directory accepts, and validates its skill.

## 0.3.0 — 2026-12-25

### Added
- The repository is now also a Claude Code plugin and its own plugin marketplace, so Claude Code can install the skill with one command. The other install methods stay the same.
- `SECURITY.md`: how to report a vulnerability privately, and what is in scope.
- `PRIVACY.md`: what the script reads, where requests go, what it stores and how to delete it. `plugin.json` links to it.
- An icon for the plugin listing: a command prompt with a small workflow.

### Fixed
- `install.sh` no longer replaces another git clone in the target skills folder, with its local changes. It stops with an error before it changes any target. An installed copy is still replaced without a question.
- A description that is not valid UTF-8 now shows its text, the same on each system. Before, the list could show "Binary file (standard input) matches", `-` or a cut text.
- A workflow file whose name is not safe to put in a command, such as `$(id).yml`, `a|b.yml`, `a?b.yml` or `-R.yml`, or longer than 500 characters, now shows as `[unsafe file name: ...]`, with `?` for the unsafe characters, and its description is not read. Before, such a name looked like any other or could add a column. Letters, digits, spaces, non-ASCII characters and `. _ - / + , @ =` stay as they are.
- Names and descriptions no longer contain Unicode control characters (U+0080 to U+009F) or characters that change the text direction (U+202A to U+202E, U+2066 to U+2069).
- A description of only `-n` or `-e` now shows. Before, it was empty.
- The cache has a new file name, so rows from an older version are not shown after an update. The old files stay in `~/.cache/github-workflows` and can be deleted.
- `SKILL.md` puts quotes around the file name in the `gh` commands.
- The README now says clearly that the script does the cleaning, and that only treating text as data and asking first are instructions to the model.
- A workflow with an empty name is now in the list, with `-` as its name.
- A keyword such as `github` or `workflows` no longer matches every row through the hidden `.github/workflows/` part of the path. A full path still works as a keyword.
- A workflow without a `name:` line, for which GitHub gives the path as the name, now shows the short file name in both columns.

## 0.2.1 — 2026-12-25

### Fixed
- Large results no longer end the script early with exit code 141. A long list now always gets its "... more" line, and a scan with many failed repos still prints the results it has and the partial note.
- A workflow with a long non-ASCII name or description no longer disappears from the list. Many versions of `cut` could cut a character in two, and `grep` then dropped the row. A keyword search also finds such a row when the cache was written in another locale.
- A `MAX_LINES` that is not a whole number of 1 or more now gives a clear error and exit code 2 before the scan starts. Before, `0` and `-5` hid workflows and could give a wrong count of the hidden ones, and `abc` ended the script with an error from `head`. The number must be plain digits, at most 18, with no leading zero.
- `install.sh` no longer deletes the clone it runs from. With the clone in the target skills folder, for example `~/.claude/skills/github-workflows`, it deleted the whole clone, including local changes, and installed nothing. It now stops with an error before it changes any target, also when `skills/` in the clone is a symlink to another place.
- `install.sh` run through a symlink to the clone in the target skills folder now installs a copy. Before, it removed the symlink and then failed, so nothing was installed.
- `install.sh` now checks that it found the skill files before it changes any target, and ignores `CDPATH`. Before, a start through a symlink to `install.sh` itself, or with `CDPATH` set, could delete the installed skill or the clone and then fail. A start through such a symlink now stops with an error if the skill files are not next to the symlink.
- `install.sh` now keeps the installed skill when the copy fails, for example on a full disk. Before, it deleted the installed skill first. It now copies to a temporary folder in the skills folder and then swaps the two.

### Changed
- Some `MAX_LINES` values that got a list before are now refused: `+5`, numbers with spaces in front, numbers with a leading zero such as `050` (which could give a wrong count of the hidden workflows), suffixes such as `1K` and numbers of more than 18 digits.
- The README shows sample output and has a new Limits section: the confirmation before a run is an instruction to the model, not a technical lock. It also says that a 404 counts as no workflows, also for a private repo you can't access.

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
