#!/usr/bin/env bash
# Install the github-workflows skill globally.
# Usage: ./install.sh [opencode|claude|agents|all]   (default: opencode)
set -euo pipefail

src="$(cd "$(dirname "$0")" && pwd)/skills/github-workflows"
target="${1:-opencode}"

install_to() {
  mkdir -p "$1"
  rm -rf "$1/github-workflows"
  cp -r "$src" "$1/github-workflows"
  chmod +x "$1/github-workflows/scripts/"*.sh
  echo "Installed to $1/github-workflows"
}

case "$target" in
  opencode) install_to "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills" ;;
  claude)   install_to "$HOME/.claude/skills" ;;
  agents)   install_to "$HOME/.agents/skills" ;;
  all)      install_to "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills"
            install_to "$HOME/.claude/skills"
            install_to "$HOME/.agents/skills" ;;
  *) echo "Unknown target: $target (use opencode, claude, agents or all)" >&2; exit 1 ;;
esac

echo "Restart your agent so it picks up the skill."
