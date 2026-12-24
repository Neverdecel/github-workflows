#!/usr/bin/env bash
# Tests for list-workflows.sh against a fake `gh` (no network, no token).
# Usage: tests/run.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/skills/github-workflows/scripts/list-workflows.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/gh" <<'FAKE'
#!/usr/bin/env bash
# Fake gh: answers only the calls list-workflows.sh makes.
echo "$*" >> "$FAKE_LOG"
case "$1 $2" in
  "auth status") exit 0 ;;
  "repo list")
    if [[ "$3" == limited ]]; then
      printf "limited/$(printf 'x%.0s' {1..225})-%03d\n" {1..350}
    else
      printf 'acme/infra\nacme/app\n'
    fi
    exit 0 ;;
esac
[[ "$1" == api ]] || { echo "fake gh: unexpected $*" >&2; exit 1; }
case "$2" in
  user/repos*organization_member*) printf 'me/tools\nacme/infra\n' ;;
  user/repos*)                     printf 'me/tools\nme/broken\nme/noactions\n' ;;
  repos/me/tools/actions/workflows)
    printf 'Deploy\t.github/workflows/deploy.yml\tactive\n'
    printf 'Lint\t.github/workflows/lint.yml\tdisabled_manually\n'
    printf 'CodeQL\tdynamic/github-code-scanning/codeql\tactive\n' ;;
  repos/acme/infra/actions/workflows)
    printf 'Terraform\t.github/workflows/tf.yml\tactive\n' ;;
  repos/big/mono/actions/workflows)
    printf "Job\t.github/workflows/$(printf 'x%.0s' {1..225})-%04d.yml\tactive\n" {1..400} ;;
  repos/intl/app/actions/workflows)
    printf "Deploy $(printf 'é%.0s' {1..100})\t.github/workflows/long-name.yml\tactive\n"
    printf 'Build\t.github/workflows/long-desc.yml\tactive\n'
    printf 'Bytes \xe2\x80 end\t.github/workflows/bytes.yml\tactive\n' ;;
  repos/limited/*/actions/workflows)
    echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1 ;;
  repos/me/broken/actions/workflows)
    [[ -n "${FAKE_FIXED:-}" ]] && exit 0
    echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1 ;;
  repos/me/noactions/actions/workflows|repos/acme/app/actions/workflows)
    echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
  repos/me/tools/contents/.github/workflows/deploy.yml)
    printf '# description: Deploys | to prod\x1b[31m via Terraform\nname: Deploy\n' ;;
  repos/intl/app/contents/.github/workflows/long-desc.yml)
    printf "# description: x$(printf 'é%.0s' {1..150})\n" ;;
  repos/intl/app/contents/*) printf 'name: x\n' ;;
  repos/me/tools/contents/*) printf 'name: Lint\n' ;;
  repos/acme/infra/contents/*) printf '# Description: Applies infra\n' ;;
  *) echo "fake gh: unexpected $*" >&2; exit 1 ;;
esac
FAKE
chmod +x "$work/bin/gh"

export PATH="$work/bin:$PATH" XDG_CACHE_HOME="$work/cache" FAKE_LOG="$work/gh.log"
fails=0
check() { # name, expected substring, actual
  if [[ "$3" == *"$2"* ]]; then echo "ok   $1"; else echo "FAIL $1: expected [$2] in:"; printf '     %s\n' "$3"; fails=$((fails+1)); fi
}
refute() { # name, unexpected substring, actual
  if [[ "$3" != *"$2"* ]]; then echo "ok   $1"; else echo "FAIL $1: did not expect [$2] in:"; printf '     %s\n' "$3"; fails=$((fails+1)); fi
}

out=$(bash "$script" 2>"$work/err"); err=$(cat "$work/err")
check  "lists workflows, strips path prefix"  "me/tools | Deploy | deploy.yml | active |" "$out"
check  "sanitises description"                "| Deploys / to prod[31m via Terraform" "$out"
check  "missing description shows -"          "lint.yml | disabled_manually | -" "$out"
refute "hides dynamic workflows by default"   "codeql" "$out"
refute "404 repo is not a failure"            "noactions" "$err"
check  "rate-limited repo is reported"        "me/broken" "$err"
check  "partial note on stdout"               "(partial: 1 repo(s) failed" "$out"
ls "$work/cache/github-workflows/" > "$work/ls" 2>/dev/null || true
refute "partial result is not cached"         "mine" "$(cat "$work/ls")"

export FAKE_FIXED=1
out=$(bash "$script" deploy 2>&1)
check  "keyword filter"                       "deploy.yml" "$out"
refute "keyword filter drops others"          "lint.yml" "$out"
check  "full result is cached"                "mine" "$(ls "$work/cache/github-workflows/")"
out=$(bash "$script" promote 2>&1)
check  "no match says so"                     "no workflow matches the keyword; all 2 in scope" "$out"
check  "no match lists what exists"           "me/tools | Deploy | deploy.yml" "$out"
check  "no match still hints at org repos"    "add --all or --owner ORG" "$out"
out=$(MAX_LINES=1 bash "$script" promote 2>&1)
check  "no-match list respects MAX_LINES"     "... 1 more" "$out"
out=$(bash "$script" --repo me/noactions deploy 2>&1)
check  "nothing in scope: plain message"      "no matching workflows" "$out"
: > "$FAKE_LOG"
bash "$script" lint >/dev/null
refute "second run uses the cache"            "actions/workflows" "$(cat "$FAKE_LOG")"

out=$(bash "$script" --dynamic --refresh 2>&1)
check  "--dynamic includes GitHub-managed"    "dynamic/github-code-scanning/codeql" "$out"

out=$(bash "$script" --all 2>&1)
check  "--all includes org repos"             "acme/infra | Terraform | tf.yml | active | Applies infra" "$out"

out=$(bash "$script" --no-desc 2>&1)
check  "--no-desc has its own cache"          "deploy.yml | active | -" "$out"

set +e
out=$(bash "$script" --owner 2>&1); rc=$?
set -e
check  "--owner without value fails"         "--owner needs a value" "$out"
check  "--owner without value exits 2"       "2" "$rc"

out=$(bash "$script" --owner acme --refresh 2>&1)
check  "--owner lists that org"              "acme/infra | Terraform" "$out"

# A bad MAX_LINES must fail before any API call, not print a wrong or empty list.
for value in abc 0 -5 1.5 1k 08 010 ' ' 99999999999999999999; do
  : > "$FAKE_LOG"
  rc=0; out=$(MAX_LINES="$value" bash "$script" --repo me/tools 2>"$work/err") || rc=$?
  check "MAX_LINES='$value' exits 2, no list" "rc=2 out=." "rc=$rc out=$out."
  check "MAX_LINES='$value' says why"       "MAX_LINES must be a whole number, 1 or more" "$(cat "$work/err")"
  check "MAX_LINES='$value' makes no API call" "calls=." "calls=$(cat "$FAKE_LOG")."
done
for value in '' 2 100 999999999999999999; do
  rc=0; out=$(MAX_LINES="$value" bash "$script" --repo me/tools 2>&1) || rc=$?
  check "MAX_LINES='$value' lists all 2 rows" "rc=0 n=2." "rc=$rc n=$(grep -c '^me/tools' <<< "$out")."
  refute "MAX_LINES='$value' cuts nothing"  " more;" "$out"
done
out=$(MAX_LINES=abc bash "$script" --help 2>&1)
check  "--help works with a bad MAX_LINES"   "Usage: list-workflows.sh" "$out"

# Both outputs below are larger than a pipe buffer (64 KB), so a writer that feeds
# `head` gets SIGPIPE, and pipefail turns that into a silent exit 141.
rc=0; out=$(bash "$script" --repo big/mono --no-desc 2>&1) || rc=$?
check  "large list exits 0"                  "rc=0" "rc=$rc"
check  "large list says it was cut"          "... 360 more" "$out"

rc=0; out=$(bash "$script" --owner limited 2>"$work/err") || rc=$?
check  "many failed repos exits 0"           "rc=0" "rc=$rc"
check  "many failed repos: partial note"     "(partial: 350 repo(s) failed" "$out"
check  "many failed repos: header + 5 names"    "n=6." "n=$(grep -c . "$work/err")."

# A long non-ASCII name or description must not cost the workflow its row. Many
# coreutils versions count bytes in `cut -c`; this `cut` does so on every machine.
mkdir "$work/bytes"
printf '#!/bin/sh\nLC_ALL=C exec %s "$@"\n' "$(command -v cut)" > "$work/bytes/cut"
chmod +x "$work/bytes/cut"
out=$(PATH="$work/bytes:$PATH" LC_ALL=C.UTF-8 bash "$script" --repo intl/app 2>&1)
check  "long non-ASCII name: 80 characters"  "| Deploy $(printf 'é%.0s' {1..73}) | long-name.yml | active | -" "$out"
check  "long non-ASCII description: 120 characters" "long-desc.yml | active | x$(printf 'é%.0s' {1..119})." "${out//$'\n'/.}."
check  "name that is invalid in the locale is listed" "| bytes.yml | active | -" "$out"

# The cache can come from a run in another locale.
LC_ALL=C bash "$script" --repo intl/app --refresh >/dev/null 2>&1
out=$(LC_ALL=C.UTF-8 bash "$script" --repo intl/app build 2>&1)
check  "keyword finds a row cached in the C locale" "Build | long-desc.yml" "$out"
refute "keyword with a C cache is a match"   "no workflow matches" "$out"

echo
if (( fails )); then echo "$fails test(s) failed"; exit 1; fi
echo "all tests passed"
