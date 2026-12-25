#!/usr/bin/env bash
# List GitHub Actions workflows the active gh user can reach.
# Output: owner/repo | name | file | state | description
#
# Usage: list-workflows.sh [options] [keyword]
#   (default)       repos you own or collaborate on
#   --all           also every repo of every org you belong to (slow on big orgs)
#   --owner ORG     every repo of one user or org
#   --repo O/R      one repo
#   --dynamic       include GitHub-managed workflows (CodeQL, Dependabot, Copilot)
#   --no-desc       skip reading "# description:" lines (fewer API calls)
#   --refresh       ignore the 1-hour cache
# Env: MAX_LINES (default 40), PARALLEL (default 4), GH_HOST
set -euo pipefail
umask 077

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; }
need() { [[ -n "${2:-}" && "${2:-}" != -* ]] || { echo "$1 needs a value" >&2; usage >&2; exit 2; }; }

owner="" repo="" all=0 refresh=0 desc=1 dynamic=0 keyword=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --owner)   need "$1" "${2:-}"; owner="$2"; shift 2 ;;
    --repo)    need "$1" "${2:-}"; repo="$2"; shift 2 ;;
    --all)     all=1; shift ;;
    --dynamic) dynamic=1; shift ;;
    --no-desc) desc=0; shift ;;
    --refresh) refresh=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --)        shift; keyword="${1:-}"; break ;;
    -*)        echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    *)         keyword="$1"; shift ;;
  esac
done

# At most 18 digits, so the number fits in bash arithmetic. No leading zero: bash
# reads 010 as octal, head does not.
max="${MAX_LINES:-40}"
[[ "$max" =~ ^[1-9][0-9]{0,17}$ ]] || {
  echo "MAX_LINES must be a whole number, 1 or more (no leading zeros, at most 18 digits), not '$max'" >&2
  exit 2
}

command -v gh >/dev/null || { echo "gh CLI not found: https://cli.github.com" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "gh is not authenticated: run 'gh auth login'" >&2; exit 1; }

host="${GH_HOST:-github.com}"
if   [[ -n "$repo"  ]]; then scope="repo-${repo//\//_}"
elif [[ -n "$owner" ]]; then scope="owner-$owner"
elif (( all ));         then scope="all"
else                         scope="mine"
fi
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/github-workflows"
# v2: the format of the rows. Raise it when cleaning changes, or an update shows old rows.
cache="$cache_dir/${host//\//_}-$scope-d$desc-x$dynamic.v2.txt"
mkdir -p "$cache_dir"

# Workflow names and descriptions come from repo contents and land in an agent's
# context: strip control characters and the column separator, and cap the length.
# Not `cut -c`: it counts bytes in many coreutils versions and can cut a character in
# two. grep then treats the row as binary data and drops it from the list.
# LC_ALL=C on tr, sed and sort: a file can hold bytes that are not valid UTF-8, and BSD
# versions stop at such a byte in a UTF-8 locale.

# UTF-8 bytes of the C1 controls (U+0080-9F) and of the characters that change the text
# direction (U+202A-2E, U+2066-69). \302 and \342 only occur as the first byte of a
# character, so matching bytes can't hit the middle of another one.
export HIDDEN_C1=$'\302[\200-\237]' HIDDEN_DIR1=$'\342\200[\252-\256]' HIDDEN_DIR2=$'\342\201[\246-\251]'
# shellcheck disable=SC2329  # run in xargs child shells via export -f
replace_hidden() {
  # Repeat until nothing matches: in invalid UTF-8 a removal can join a new match. That
  # takes quadratic time, so callers must limit the length first.
  LC_ALL=C sed -e ':a' -e "s/$HIDDEN_C1/$1/g" -e "s/$HIDDEN_DIR1/$1/g" -e "s/$HIDDEN_DIR2/$1/g" -e 'ta'
}
export -f replace_hidden

# shellcheck disable=SC2329
clean() {
  local s
  # First cut in bash, not with `head -c`: bash does not split a character.
  s=$(printf '%s' "${1:0:2000}" | LC_ALL=C tr -d '\000-\037\177' | LC_ALL=C tr '|' '/' | replace_hidden '')
  printf '%s\n' "${s:0:$2}"
}
export -f clean

# shellcheck disable=SC2329
safe_file() {
  # Print a file name for the file column. The agent puts it in a gh command, and git
  # allows almost any name, such as $(id).yml. Allowed are letters, digits, space, non-ASCII
  # characters and . _ - / + , @ =. Mark a name with anything else, with "-" in front or of
  # more than 500 characters: a silently changed name could be the name of another workflow.
  # Check for "?" itself, because it is also the replacement.
  local s
  s=$(printf '%s' "${1:0:500}" | LC_ALL=C tr -c 'A-Za-z0-9 ._/+,@=\200-\377-' '?' | replace_hidden '?')
  if [[ "$s" == "$1" && "$s" != *\?* && "${s#.github/workflows/}" != -* ]]; then
    printf '%s\n' "$1"
  else
    printf '[unsafe file name: %s]\n' "${s#.github/workflows/}"
  fi
}
export -f safe_file

# shellcheck disable=SC2329
describe() {
  # Print the "# description:" line from the top of a workflow file, or "-".
  # Exit 1 when the file could not be read for a reason other than 404.
  local r="$1" p="$2" err body d
  err=$(mktemp)
  if ! body=$(gh api "repos/$r/contents/$p" -H "Accept: application/vnd.github.raw" 2>"$err"); then
    grep -q 'HTTP 404' "$err" && { rm -f "$err"; echo "-"; return 0; }
    rm -f "$err"; echo "-"; return 1
  fi
  rm -f "$err"
  # shellcheck disable=SC2016  # $0 is for awk
  d=$(LC_ALL=C awk 'NR > 5 { exit }
    tolower($0) ~ /^# *description:/ { sub(/^#[^:]*: */, ""); print; exit }' <<< "$body")
  d=$(clean "$d" 120)
  printf '%s\n' "${d:--}"   # not echo: a description can be "-n"
}

# shellcheck disable=SC2329
list_repo() {
  # Print one row per workflow. On a read error print "!FAILED owner/repo" instead,
  # so the caller can report partial results and skip the cache.
  local r="$1" want_desc="$2" dyn="$3" err rows row name path file state d partial=0
  err=$(mktemp)
  # Cut here: splitting a huge row in bash is slow. 600 is above the 500 of safe_file, so
  # a path that was cut is always marked as unsafe.
  if ! rows=$(gh api "repos/$r/actions/workflows" --paginate \
                -q '.workflows[] | [.name[0:2000], .path[0:600], .state] | @tsv' 2>"$err"); then
    if grep -q 'HTTP 404' "$err"; then rows=""; else echo "!FAILED $r"; rm -f "$err"; return 0; fi
  fi
  rm -f "$err"
  # Not IFS=tab: read drops a leading tab, so an empty name would shift the columns.
  while IFS= read -r row; do
    name="${row%%$'\t'*}"; row="${row#*$'\t'}"
    path="${row%%$'\t'*}"; state="${row#*$'\t'}"
    [[ -z "$path" ]] && continue
    [[ "$path" == .github/workflows/* || "$dyn" == 1 ]] || continue
    name=$(clean "$name" 80); file=$(safe_file "$path"); d="-"
    if [[ "$want_desc" == 1 && "$file" == "$path" && "$path" == .github/workflows/* ]]; then
      d=$(describe "$r" "$path") || partial=1
    fi
    printf '%s | %s | %s | %s | %s\n' "$r" "${name:--}" "$file" "$state" "$d"
  done <<< "$rows"
  if (( partial )); then echo "!FAILED $r"; fi
  return 0
}
export -f describe list_repo

repos() {
  if [[ -n "$repo" ]]; then
    echo "$repo"
  elif [[ -n "$owner" ]]; then
    gh repo list "$owner" --limit 4000 --no-archived --json nameWithOwner -q '.[].nameWithOwner'
  else
    local affiliation="owner,collaborator"
    (( all )) && affiliation="owner,collaborator,organization_member"
    gh api "user/repos?per_page=100&affiliation=$affiliation" --paginate \
      -q '.[] | select(.archived | not) | .full_name'
  fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src="$cache" failed=0

# Rebuild when forced, missing, or older than 60 minutes.
if [[ $refresh == 1 || ! -s "$cache" || -n $(find "$cache" -mmin +60 2>/dev/null) ]]; then
  if ! repos > "$tmp/repos"; then
    echo "could not list repositories; see the gh error above" >&2
    exit 1
  fi
  # shellcheck disable=SC2016  # $1..$3 expand inside the child bash, on purpose
  sort -u "$tmp/repos" | xargs -r -P "${PARALLEL:-4}" -I{} \
    bash -c 'list_repo "$1" "$2" "$3"' _ {} "$desc" "$dynamic" > "$tmp/raw"
  # -a: names are UTF-8, which is not valid text in every locale. Without it grep
  # drops such rows as binary data.
  grep -a -v '^!' "$tmp/raw" | LC_ALL=C sort > "$tmp/rows" || true
  failed=$(grep -c '^!FAILED' "$tmp/raw" || true)
  if (( failed == 0 )); then
    mv "$tmp/rows" "$cache"
  else
    # Never cache a partial list: the next run should try again.
    src="$tmp/rows"
    {
      echo "warning: $failed repo(s) could not be read fully (rate limit or permissions); results are partial and were not cached:"
      grep -a -m5 '^!FAILED' "$tmp/raw" | sed 's/^!FAILED /  /'
    } >&2
  fi
fi

# Drop the folder prefix before the search, or "github" and "workflows" match every row.
# GitHub uses the path as the name of a workflow without one, so drop it there too.
rows=$(LC_ALL=C sed -e 's/^\([^|]*| \)\.github\/workflows\//\1/' \
  -e 's/^\([^|]*|[^|]*| \)\.github\/workflows\//\1/' "$src")
keyword="${keyword#.github/workflows/}"

# Keep output small: it lands in the agent's context.
# -a: a cache written under LC_ALL=C can end a long name inside a character.
if [[ -n "$keyword" ]]; then out=$(grep -a -i -F -- "$keyword" <<< "$rows" || true); else out="$rows"; fi
total=$(printf '%s' "$out" | grep -c . || true)
no_match=0
if (( total == 0 )) && [[ -n "$keyword" && -s "$src" ]]; then
  # The right workflow may use other words ("Promote to prd" for a deploy), so
  # show what exists instead of implying there is nothing.
  no_match=1
  out="$rows"
  total=$(grep -c . "$src" || true)
  echo "no workflow matches the keyword; all $total in scope, check for one that does the job under another name:"
fi
if (( total == 0 )); then
  echo "no matching workflows"
else
  # Not `printf | head`: head closes the pipe early, and with pipefail the SIGPIPE
  # would end the script before the "... more" and "(partial" lines.
  head -n "$max" <<< "$out"
  if (( total > max )); then
    echo "... $((total - max)) more; narrow with a keyword, --owner or --repo (or set MAX_LINES)"
  fi
fi
if (( failed > 0 )); then
  echo "(partial: $failed repo(s) failed; rerun later or narrow with --owner/--repo)"
fi
if [[ -z "$repo$owner" ]] && (( ! all )); then
  (( total == 0 || no_match )) && echo "(searched your own and collaborator repos; add --all or --owner ORG for org repos)"
fi
exit 0
