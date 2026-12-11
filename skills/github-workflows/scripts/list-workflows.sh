#!/usr/bin/env bash
# List every GitHub Actions workflow available to the active gh user.
# Output: owner/repo | name | path | state | description
#
# Usage: list-workflows.sh [--owner ORG] [--repo OWNER/REPO] [--refresh] [--no-desc] [keyword]
set -euo pipefail

owner="" repo="" refresh=0 desc=1 keyword=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --owner)   owner="$2"; shift 2 ;;
    --repo)    repo="$2"; shift 2 ;;
    --refresh) refresh=1; shift ;;
    --no-desc) desc=0; shift ;;
    -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)         keyword="$1"; shift ;;
  esac
done

command -v gh >/dev/null || { echo "gh CLI not found" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "gh is not authenticated: run 'gh auth login'" >&2; exit 1; }

host="${GH_HOST:-github.com}"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/github-workflows-skill"
cache="$cache_dir/${host//\//_}-${owner:-all}-${repo//\//_}.txt"
mkdir -p "$cache_dir"

describe() {
  # Print the "# description:" line from the top of a workflow file, or "-".
  local r="$1" p="$2" d
  d=$(gh api "repos/$r/contents/$p" -H "Accept: application/vnd.github.raw" 2>/dev/null \
      | head -n 5 | grep -m1 -i '^# *description:' | sed 's/^# *[Dd]escription: *//') || true
  echo "${d:--}"
}
export -f describe

list_repo() {
  local r="$1" want_desc="$2"
  gh api "repos/$r/actions/workflows" --paginate \
    -q '.workflows[] | [.name, .path, .state] | @tsv' 2>/dev/null \
  | while IFS=$'\t' read -r name path state; do
      d="-"
      [[ "$want_desc" == 1 && "$path" == .github/workflows/* ]] && d=$(describe "$r" "$path")
      printf '%s | %s | %s | %s | %s\n' "$r" "$name" "$path" "$state" "$d"
    done
}
export -f list_repo

build() {
  # shellcheck disable=SC2016  # $1/$2 expand inside the child bash, on purpose
  if [[ -n "$repo" ]]; then
    echo "$repo"
  elif [[ -n "$owner" ]]; then
    gh repo list "$owner" --limit 4000 --no-archived --json nameWithOwner -q '.[].nameWithOwner'
  else
    gh api "user/repos?per_page=100&affiliation=owner,collaborator,organization_member" --paginate \
      -q '.[] | select(.archived | not) | .full_name'
  fi | sort -u | xargs -P 8 -I{} bash -c 'list_repo "$1" "$2"' _ {} "$desc" | sort
}

# Rebuild when forced, missing, or older than 60 minutes.
if [[ $refresh == 1 || ! -s "$cache" || -n $(find "$cache" -mmin +60 2>/dev/null) ]]; then
  build > "$cache.tmp" && mv "$cache.tmp" "$cache"
fi

# Keep output small: it lands in the agent's context.
max="${MAX_LINES:-40}"
if [[ -n "$keyword" ]]; then out=$(grep -i -- "$keyword" "$cache" || true); else out=$(cat "$cache"); fi
total=$(printf '%s' "$out" | grep -c . || true)
if (( total == 0 )); then echo "no matching workflows"; exit 0; fi
printf '%s\n' "$out" | head -n "$max" | sed 's/ | \.github\/workflows\// | /'
if (( total > max )); then
  echo "... $((total - max)) more; narrow with a keyword, --owner or --repo (or set MAX_LINES)"
fi
