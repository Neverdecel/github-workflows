#!/usr/bin/env bash
# Install the github-workflows skill globally.
# Usage: ./install.sh [opencode|claude|agents|all]   (default: opencode)
set -euo pipefail

# With CDPATH set, cd can go to another folder and also prints its path.
unset CDPATH
# pwd -P: the path must stay valid when an installed symlink to this clone is replaced.
src="$(cd "$(dirname "$0")/skills/github-workflows" 2>/dev/null && pwd -P)" || src=""
if [[ ! -f "$src/SKILL.md" || ! -f "$src/scripts/list-workflows.sh" ]]; then
  echo "Error: no skill to install in $(dirname "$0")/skills/github-workflows." >&2
  echo "Nothing was changed. Run install.sh from its clone, not through a symlink to the file." >&2
  exit 1
fi
target="${1:-opencode}"

opencode="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills"
claude="$HOME/.claude/skills"
agents="$HOME/.agents/skills"

case "$target" in
  opencode) dirs=("$opencode") ;;
  claude)   dirs=("$claude") ;;
  agents)   dirs=("$agents") ;;
  all)      dirs=("$opencode" "$claude" "$agents") ;;
  *) echo "Unknown target: $target (use opencode, claude, agents or all)" >&2; exit 1 ;;
esac

# Installing replaces $1/github-workflows. Stop if that folder is, or contains, the
# source. -ef compares the folders themselves, so symlinked parents are found too.
check_dir() {
  local dest="$1/github-workflows" dir="$src"
  [[ -L "$dest" ]] && return 0   # only the link is replaced, not what it points to
  while :; do
    if [[ "$dir" -ef "$dest" ]]; then
      echo "Error: $dest contains the files to install, and installing would delete it." >&2
      echo "Nothing was changed. Move this clone out of the skills folder and run install.sh again." >&2
      exit 1
    fi
    [[ "$dir" == / ]] && return 0
    dir="$(dirname "$dir")"
  done
}

install_to() {
  mkdir -p "$1"
  rm -rf "$1/github-workflows"
  cp -r "$src" "$1/github-workflows"
  chmod +x "$1/github-workflows/scripts/"*.sh
  echo "Installed to $1/github-workflows"
}

# Check every target before changing the first one.
for dir in "${dirs[@]}"; do check_dir "$dir"; done
for dir in "${dirs[@]}"; do install_to "$dir"; done

echo "Restart your agent so it picks up the skill."
