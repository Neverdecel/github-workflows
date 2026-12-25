#!/usr/bin/env bash
# Install the github-workflows skill globally.
# Usage: ./install.sh [opencode|claude|agents|all]   (default: opencode)
set -euo pipefail

# With CDPATH set, cd can go to another folder and also prints its path.
unset CDPATH
# pwd -P: the paths must stay valid when an installed symlink to this clone is replaced.
here="$(cd "$(dirname "$0")" && pwd -P)"
src="$(cd "$here/skills/github-workflows" 2>/dev/null && pwd -P)" || src=""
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

exists() { [[ -e "$1" || -L "$1" ]]; }

# Installing replaces $1/github-workflows. Stop if that folder is a git clone, or if it is,
# or contains, this clone or the source. Both count: skills/ in the clone can be a symlink
# to another place.
# -ef compares the folders themselves, so symlinked parents are found too.
check_dir() {
  local dest="$1/github-workflows" dir
  [[ -L "$dest" ]] && return 0   # only the link is replaced, not what it points to
  for dir in "$here" "$src"; do
    while :; do
      if [[ "$dir" -ef "$dest" ]]; then
        echo "Error: $dest contains install.sh or the files to install, and installing would delete them." >&2
        echo "Nothing was changed. Move this clone out of the skills folder and run install.sh again." >&2
        exit 1
      fi
      [[ "$dir" == / ]] && break
      dir="$(dirname "$dir")"
    done
  done
  # An installed copy has no .git. In a worktree or submodule .git is a file.
  if exists "$dest/.git"; then
    echo "Error: $dest is a git clone, and installing would delete it with its local changes." >&2
    echo "Nothing was changed. Move that folder out of the skills folder and run install.sh again." >&2
    exit 1
  fi
}

# Runs at every exit, also after an error or Ctrl-C.
tmp="" dest=""
cleanup() {
  [[ -n "$tmp" ]] || return 0
  # Both still here: the swap stopped halfway. Put the old skill back, or keep it.
  if exists "$tmp/new" && exists "$tmp/old"; then
    if exists "$dest" || ! mv "$tmp/old" "$dest"; then
      echo "Error: could not restore $dest. The old files are in $tmp/old" >&2
      return 0
    fi
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT
# With a trap set, bash first waits for the running command, so cleanup never races with mv.
trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM

# Copy first, then swap by renaming, so that a failed copy leaves the old skill in place.
# A leftover temporary folder is not removed later: old/ in it can be the only copy.
install_to() {
  dest="$1/github-workflows"
  mkdir -p "$1"
  tmp="$(mktemp -d "$1/.github-workflows.XXXXXX")"
  # -L: copy real files, also when a file in the clone links into the installed skill.
  cp -RL "$src" "$tmp/new" || { echo "Error: the copy failed. $dest was not changed." >&2; exit 1; }
  chmod -R u+w "$tmp/new"   # a folder that is read-only can't be renamed
  chmod +x "$tmp/new/scripts/"*.sh
  if exists "$dest"; then mv "$dest" "$tmp/old"; fi
  mv "$tmp/new" "$dest"
  rm -rf "$tmp" || echo "Warning: could not remove the old files in $tmp" >&2
  tmp=""
  echo "Installed to $dest"
}

# Check every target before changing the first one.
for dir in "${dirs[@]}"; do check_dir "$dir"; done
for dir in "${dirs[@]}"; do install_to "$dir"; done

echo "Restart your agent so it picks up the skill."
