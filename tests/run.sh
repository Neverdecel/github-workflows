#!/usr/bin/env bash
# Tests for list-workflows.sh against a fake `gh` (no network, no token), and for
# install.sh in temporary home folders.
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
  repos/odd/desc/actions/workflows)
    printf 'Coffee\t.github/workflows/coffee.yml\tactive\n' ;;
  repos/odd/files/actions/workflows)
    # @tsv prints a tab as \t and a backslash as \\, other control characters as they are.
    printf 'Pipe\t.github/workflows/a|b.yml\tactive\n'
    printf 'Escape\t.github/workflows/c\033d.yml\tactive\n'
    printf 'Tab\t.github/workflows/e\\tf.yml\tactive\n'
    printf 'C1\t.github/workflows/g\302\233h.yml\tactive\n'
    printf 'Direction\t.github/workflows/i\342\200\256j\342\201\246.yml\tactive\n'
    printf 'Shell\t.github/workflows/$(id).yml\tactive\n'
    printf 'Quote\t.github/workflows/k%sl.yml\tactive\n' "'"
    printf 'Question\t.github/workflows/deploy.yml?x=.yml\tactive\n'
    printf "Long\t.github/workflows/$(printf 'x%.0s' {1..600}).yml\tactive\n"
    printf 'Dash\t.github/workflows/-R.yml\tactive\n'
    printf 'Accent\t.github/workflows/d\303\251ploie_\342\200\223_\346\227\245.v2+x.yml\tactive\n'
    printf 'Plain\t.github/workflows/my file-1.yml\tactive\n' ;;
  repos/odd/huge/actions/workflows)
    # Applies the real -q filter, unlike the other answers.
    while [[ "$1" != -q ]]; do shift; done
    long=$(head -c 200000 /dev/zero | tr '\000' x)
    printf '{"workflows":[{"name":"%s","path":".github/workflows/name.yml","state":"active"},
      {"name":"Path","path":".github/workflows/%s","state":"active"},
      {"name":"","path":".github/workflows/empty.yml","state":"active"},
      {"name":null,"path":".github/workflows/null.yml","state":"active"},
      {"name":".github/workflows/same.yml","path":".github/workflows/same.yml","state":"active"},
      {"name":"D\303\251ploie \360\237\232\200","path":".github/workflows/d\303\251.yml","state":"active"}]}' "$long" "$long" | jq -r "$2" ;;
  repos/odd/slow/actions/workflows)
    printf 'Slow\t.github/workflows/slow.yml\tactive\n' ;;
  repos/odd/hidden/actions/workflows)
    printf 'A\302\233B\342\200\256C\342\201\251D \303\233 \342\200\223 \360\237\232\200\t.github/workflows/name.yml\tactive\n'
    printf 'Nested\t.github/workflows/nested.yml\tactive\n'
    printf 'Option\t.github/workflows/option.yml\tactive\n' ;;
  repos/odd/names/actions/workflows)
    printf '\t.github/workflows/empty.yml\tactive\n'
    printf '.github/workflows/unnamed.yml\t.github/workflows/unnamed.yml\tactive\n'
    printf 'GitHub release\t.github/workflows/release.yml\tactive\n' ;;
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
    printf "# description: x$(printf 'é%.0s' {1..3000})\n" ;;
  repos/odd/desc/contents/*) printf '# description: Caf\351 deploy to prod\n' ;;
  repos/odd/slow/contents/*)
    printf '# description: '
    head -c 65536 /dev/zero | LC_ALL=C tr '\000' '\302'
    head -c 65536 /dev/zero | LC_ALL=C tr '\000' '\233' ;;
  repos/odd/hidden/contents/*name.yml) printf '# description: x\302\205y\342\200\252z \303\205 \342\200\246\n' ;;
  repos/odd/hidden/contents/*nested.yml) printf '# description: p\302\302\233\233q\n' ;;
  repos/odd/hidden/contents/*option.yml) printf '# description: -n\n' ;;
  repos/odd/files/contents/*ploie*) printf 'on: push\n' ;;
  repos/odd/files/contents/*my*) printf '# description: Fine\n' ;;
  repos/odd/files/contents/*) echo "gh: invalid control character in URL" >&2; exit 1 ;;
  repos/odd/names/contents/*) printf 'on: push\n' ;;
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

# A description that is not valid UTF-8 (here Latin-1) gives the same row on every system.
# The fake commands fail like BSD versions do in a UTF-8 locale. `sort -u` gets only repo names.
mkdir "$work/bsd"
for cmd in tr sed sort; do
  # shellcheck disable=SC2016  # these expand inside the fake command
  printf '#!/bin/sh\ncase "$LC_ALL $*" in "C "*|*" -u "*) exec %s "$@";; esac\necho "%s: Illegal byte sequence" >&2; exit 1\n' \
    "$(command -v "$cmd")" "$cmd" > "$work/bsd/$cmd"
  chmod +x "$work/bsd/$cmd"
done
want=$'odd/desc | Coffee | coffee.yml | active | Caf\351 deploy to prod.'
for loc in C C.UTF-8; do
  out=$(LC_ALL=$loc bash "$script" --repo odd/desc --refresh 2>&1) || true
  check "description that is not UTF-8, $loc" "[$want" "[$out."
  out=$(PATH="$work/bsd:$PATH" LC_ALL=$loc bash "$script" --repo odd/desc --refresh 2>&1) || true
  check "description that is not UTF-8, $loc, BSD-like tools" "[$want" "[$out."
done

# A file name that can't be used in a command must not add a column or look like a real one.
rc=0; out=$(bash "$script" --repo odd/files 2>&1) || rc=$?
check  "file name with |"                    "| Pipe | [unsafe file name: a?b.yml] | active | -" "$out"
check  "file name with a control character"  "| Escape | [unsafe file name: c?d.yml] | active | -" "$out"
check  "file name with a tab"                "| Tab | [unsafe file name: e?tf.yml] | active | -" "$out"
check  "file name with shell syntax"         "| Shell | [unsafe file name: ??id?.yml] | active | -" "$out"
check  "file name with a quote"              "| Quote | [unsafe file name: k?l.yml] | active | -" "$out"
check  "file name with ?"                    "| Question | [unsafe file name: deploy.yml?x=.yml] | active | -" "$out"
check  "file name that is very long"         "| Long | [unsafe file name: xxx" "$out"
check  "file name with - in front"           "| Dash | [unsafe file name: -R.yml] | active | -" "$out"
for loc in C C.UTF-8; do
  out=$(LC_ALL=$loc bash "$script" --repo odd/files --refresh 2>&1) || true
  check "file name with a C1 control, $loc"  "| C1 | [unsafe file name: g?h.yml] | active | -" "$out"
  check "file name with direction characters, $loc" "| Direction | [unsafe file name: i?j?.yml] | active | -" "$out"
  check "file name with normal non-ASCII text, $loc" $'| Accent | d\303\251ploie_\342\200\223_\346\227\245.v2+x.yml | active | -' "$out"
  out=$(PATH="$work/bsd:$PATH" LC_ALL=$loc bash "$script" --repo odd/hidden --refresh 2>&1) || true
  check "hidden characters in a name, $loc"  $'| ABCD \303\233 \342\200\223 \360\237\232\200 | name.yml' "$out"
  check "hidden characters in a description, $loc" $'| name.yml | active | xyz \303\205 \342\200\246' "$out"
  check "hidden character inside another, $loc" "| nested.yml | active | pq" "$out"
  check "description that is an echo option, $loc" "| option.yml | active | -n" "$out"
done
out=$(bash "$script" --repo odd/files 2>&1)
check  "file name with a space is not marked" "| Plain | my file-1.yml | active | Fine" "$out"
refute "unsafe file names are not a failure" "partial" "$out"

# Nested hidden characters must not stall the scan. Without a limit on the length this takes
# about a minute; with it, well under a second.
start=$SECONDS
out=$(bash "$script" --repo odd/slow 2>&1)
check  "long nested hidden characters: row is listed" "odd/slow | Slow | slow.yml | active | " "$out"
check  "long nested hidden characters: less than 20 seconds" "fast" "$( (( SECONDS - start < 20 )) && echo fast || echo "$((SECONDS - start)) seconds")"

# The same for a huge name or path. This needs jq, to apply the filter that gh applies itself.
if command -v jq >/dev/null; then
  start=$SECONDS
  out=$(LC_ALL=C.UTF-8 bash "$script" --repo odd/huge --no-desc 2>&1)
  check "huge name and path: less than 20 seconds" "fast" "$( (( SECONDS - start < 20 )) && echo fast || echo "$((SECONDS - start)) seconds")"
  check "huge name: cut to 80 characters"    "odd/huge | $(printf 'x%.0s' {1..80}) | name.yml | active | -" "$out"
  check "huge path: marked as unsafe"        "odd/huge | Path | [unsafe file name: xxx" "$out"
  check "real filter: empty name"            "odd/huge | - | empty.yml | active | -" "$out"
  check "real filter: no name"               "odd/huge | - | null.yml | active | -" "$out"
  check "real filter: path as name"          "odd/huge | same.yml | same.yml | active | -" "$out"
  check "real filter: non-ASCII name"        $'odd/huge | D\303\251ploie \360\237\232\200 | d\303\251.yml | active | -' "$out"
else
  echo "skip huge name and path: jq is not installed"
fi

# A cache from version 0.2.1 has rows that were not cleaned.
mkdir -p "$work/cache-old/github-workflows"
printf 'odd/names | Old | .github/workflows/x\033|y.yml | active | -\n' > "$work/cache-old/github-workflows/github.com-repo-odd_names-d1-x0.txt"
out=$(XDG_CACHE_HOME="$work/cache-old" bash "$script" --repo odd/names 2>&1)
refute "cache of an older version is not used" "Old" "$out"

out=$(bash "$script" --repo odd/names 2>&1)
check  "workflow with an empty name is listed" "odd/names | - | empty.yml | active | -" "$out"
check  "path as name: prefix is gone in both columns" "odd/names | unnamed.yml | unnamed.yml | active | -" "$out"

# The keyword searches what is shown, not the .github/workflows/ prefix.
out=$(bash "$script" --repo odd/names github 2>&1)
check  "keyword github: matches a name"      "GitHub release" "$out"
refute "keyword github: not every row"       "unnamed.yml" "$out"
out=$(bash "$script" --repo odd/names .github/workflows/empty.yml 2>&1)
check  "keyword can be a full path"          "[odd/names | - | empty.yml | active | -]" "[$out]"

# install.sh replaces the installed skill, but must never delete the clone it runs from.
new_clone() { # folder
  mkdir -p "$1"
  cp -R "$root/install.sh" "$root/skills" "$1/"
  echo work > "$1/my-notes.txt"
}
run_install() { # home, clone, target; sets rc and out
  rc=0; out=$(cd "$2" && HOME="$1" XDG_CONFIG_HOME="$1/.config" ./install.sh "$3" 2>&1) || rc=$?
}
same_skill() { diff -r "$root/skills/github-workflows" "$1" >/dev/null 2>&1 && echo same || echo different; }

home="$work/home-normal"; new_clone "$home/src/github-workflows"
for run in first second; do
  run_install "$home" "$home/src/github-workflows" all
  check "install all, $run run: exits 0"     "rc=0" "rc=$rc"
  for dir in .config/opencode .claude .agents; do
    check "install all, $run run: $dir"      "same" "$(same_skill "$home/$dir/skills/github-workflows")"
    echo old > "$home/$dir/skills/github-workflows/old-file"
  done
done
run_install "$home" "$home/src/github-workflows" nope
check  "install to an unknown target fails"  "rc=1 Unknown target: nope" "rc=$rc $out"

for dir in .config/opencode .claude .agents; do
  name="${dir##*[./]}"
  home="$work/home-$name"; clone="$home/$dir/skills/github-workflows"; new_clone "$clone"
  for target in "$name" all; do
    run_install "$home" "$clone" "$target"
    check "clone in $dir/skills, $target: stops" "rc=1 Error: $clone contains install.sh or the files to install" "rc=$rc $out"
    check "clone in $dir/skills, $target: clone stays" "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"
    check "clone in $dir/skills, $target: installs nothing" "n=1." "n=$(find "$home" -name install.sh -o -name SKILL.md ! -path "$clone/*" | grep -c .)."
  done
done

# Another clone in the target folder: stop before any target changes. In a worktree, .git is a file.
for kind in folder file; do
  home="$work/home-other-$kind"; new_clone "$home/src"; clone="$home/.agents/skills/github-workflows"; new_clone "$clone"
  if [[ $kind == folder ]]; then mkdir "$clone/.git"; else echo "gitdir: x" > "$clone/.git"; fi
  run_install "$home" "$home/src" all
  check "other clone, .git $kind: stops"     "rc=1 Error: $clone is a git clone" "rc=$rc $out"
  check "other clone, .git $kind: stays"     "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"
  check "other clone, .git $kind: installs nothing" "n=0." "n=$(find "$home/.config" "$home/.claude" -name SKILL.md 2>/dev/null | grep -c .)."
done

# The skills folder is a symlink to the folder that holds the clone, or to the clone's skills/.
for link in src src/github-workflows/skills; do
  home="$work/home-link-${link##*/}"; clone="$home/src/github-workflows"; new_clone "$clone"
  mkdir "$home/.claude"; ln -s "$home/$link" "$home/.claude/skills"
  run_install "$home" "$clone" claude
  check "skills folder links to $link: stops" "rc=1 Error:" "rc=$rc $out"
  check "skills folder links to $link: clone stays" "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"
done

# The installed skill is a symlink to the clone: only the link is replaced.
home="$work/home-linked-skill"; clone="$home/src/github-workflows"; new_clone "$clone"
mkdir -p "$home/.claude/skills"; ln -s "$clone" "$home/.claude/skills/github-workflows"
run_install "$home" "$home/.claude/skills/github-workflows" claude
check  "linked skill: exits 0"               "rc=0" "rc=$rc"
check  "linked skill: replaced by a copy"    "same" "$([[ -L "$home/.claude/skills/github-workflows" ]] || same_skill "$home/.claude/skills/github-workflows")"
check  "linked skill: clone stays"           "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"

# install.sh must find its own clone, or stop before it changes anything.
run_from() { # home, folder, command...; sets rc and out
  local h="$1" from="$2"; shift 2
  rc=0; out=$(cd "$from" && HOME="$h" XDG_CONFIG_HOME="$h/.config" "$@" 2>&1) || rc=$?
}

home="$work/home-symlink"; clone="$home/src/github-workflows"; new_clone "$clone"
mkdir "$home/bin"; ln -s "$clone/install.sh" "$home/bin/inst"
run_install "$home" "$clone" all
for dir in .config/opencode .claude .agents; do echo untouched > "$home/$dir/skills/github-workflows/marker"; done
run_from "$home" "$home" "$home/bin/inst" all
check  "symlink to install.sh: stops"        "rc=1 Error: no skill to install" "rc=$rc $out"
for dir in .config/opencode .claude .agents; do
  check "symlink to install.sh: $dir stays"  "untouched" "$(cat "$home/$dir/skills/github-workflows/marker" 2>&1)"
done
check  "symlink to install.sh: clone stays"  "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"

# Here the folder of the symlink does hold skills/github-workflows: a link to the clone.
home="$work/home-symlink-near"; clone="$home/src/github-workflows"; new_clone "$clone"
mkdir -p "$home/.claude/skills"; ln -s "$clone/install.sh" "$home/.claude/install.sh"
ln -s "$clone/skills/github-workflows" "$home/.claude/skills/github-workflows"
run_from "$home" "$home" "$home/.claude/install.sh" claude
check  "symlink next to a linked skill: exits 0" "rc=0" "rc=$rc"
check  "symlink next to a linked skill: skill works" "same" "$(same_skill "$home/.claude/skills/github-workflows")"

# With CDPATH set, a plain `cd github-workflows` can end up in another clone.
home="$work/home-cdpath"; clone="$home/.claude/skills/github-workflows"; new_clone "$clone"
other="$home/src/github-workflows"; new_clone "$other"
echo other > "$other/skills/github-workflows/other-file"
run_from "$home" "$home/.claude/skills" env CDPATH="$home/src" bash github-workflows/install.sh claude
check  "CDPATH, clone in the target: stops"  "rc=1 Error: $clone contains install.sh or the files to install" "rc=$rc $out"
check  "CDPATH, clone in the target: clone stays" "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"
home="$work/home-cdpath-away"; new_clone "$home/here/github-workflows"
run_from "$home" "$home/here" env CDPATH="$other/.." bash github-workflows/install.sh claude
check  "CDPATH, clone elsewhere: exits 0"    "rc=0" "rc=$rc"
check  "CDPATH, clone elsewhere: installs its own files" "same" "$(same_skill "$home/.claude/skills/github-workflows")"

# The clone is in the target, but its skills/ or skills/github-workflows links to a folder outside.
for link in skills skills/github-workflows; do
  home="$work/home-out-${link##*/}"; clone="$home/.claude/skills/github-workflows"; new_clone "$clone"
  mv "$clone/$link" "$home/outside"; ln -s "$home/outside" "$clone/$link"
  run_install "$home" "$clone" claude
  check "clone with linked $link: stops"     "rc=1 Error: $clone contains install.sh" "rc=$rc $out"
  check "clone with linked $link: clone stays" "work same" "$(cat "$clone/my-notes.txt" 2>&1) $(same_skill "$clone/skills/github-workflows")"
done

# A copy or a swap that fails must leave the installed skill, or the installed symlink, in
# place. Fake commands, because root can read files without read permission.
mkdir "$work/badcp" "$work/badmv"
# shellcheck disable=SC2016  # these expand inside the fake command
printf '#!/bin/sh\nfor last; do :; done\nmkdir -p "$last"; echo part > "$last/SKILL.md"\necho "cp: disk full" >&2; exit 1\n' > "$work/badcp/cp"
# shellcheck disable=SC2016  # these expand inside the fake command
printf '#!/bin/sh\ncase "$1" in */new) echo "mv: failed" >&2; exit 1;; esac\nexec %s "$@"\n' "$(command -v mv)" > "$work/badmv/mv"
chmod +x "$work/badcp/cp" "$work/badmv/mv"
for bad in badcp badmv; do
  for kind in folder link; do
    home="$work/home-$bad-$kind"; clone="$home/src/github-workflows"; new_clone "$clone"
    skill="$home/.claude/skills/github-workflows"; mkdir -p "$home/.claude/skills" "$home/mine"
    echo untouched > "$home/mine/marker"
    if [[ $kind == link ]]; then ln -s "$home/mine" "$skill"; else mv "$home/mine" "$skill"; fi
    run_from "$home" "$clone" env PATH="$work/$bad:$PATH" ./install.sh claude
    check "$bad, installed $kind: fails"     "rc=1" "rc=$rc"
    check "$bad, installed $kind: stays"     "untouched $kind" "$(cat "$skill/marker" 2>&1) $([[ -L "$skill" ]] && echo link || echo folder)"
    check "$bad, installed $kind: no temporary files" "[github-workflows]" "[$(ls -A "$home/.claude/skills")]"
    run_from "$home" "$clone" ./install.sh claude
    check "$bad, installed $kind: next run installs" "rc=0 same [github-workflows]" "rc=$rc $(same_skill "$skill") [$(ls -A "$home/.claude/skills")]"
    if [[ $kind == link ]]; then
      check "$bad, installed link: target stays" "untouched" "$(cat "$home/mine/marker" 2>&1)"
    fi
  done
done

# A signal sent only to install.sh while mv runs: cleanup must wait until mv has ended, or it
# can delete the skill that mv is moving. The fake mv gives cleanup time to start too early.
mkdir "$work/sigmv" "$work/badrm"
# shellcheck disable=SC2016  # these expand inside the fake command
printf '#!/bin/sh\ncase "$2" in */old)\n  kill -"$SIG" "$PPID"; sleep 0.2\n  [ -d "${2%%/old}" ] || echo "cleanup ran during mv" ;;\nesac\nexec %s "$@"\n' "$(command -v mv)" > "$work/sigmv/mv"
# shellcheck disable=SC2016
printf '#!/bin/sh\ncase "$2" in */.github-workflows.*) echo "rm: failed" >&2; exit 1;; esac\nexec %s "$@"\n' "$(command -v rm)" > "$work/badrm/rm"
chmod +x "$work/sigmv/mv" "$work/badrm/rm"
for sig in "HUP 129" "TERM 143"; do
  home="$work/home-sig-${sig% *}"; new_clone "$home/src"
  skill="$home/.claude/skills/github-workflows"; mkdir -p "$skill"; echo untouched > "$skill/marker"
  run_from "$home" "$home/src" env SIG="${sig% *}" PATH="$work/sigmv:$PATH" ./install.sh claude
  check  "${sig% *} during the swap: exit code" "rc=${sig#* }." "rc=$rc."
  refute "${sig% *} during the swap: cleanup waits for mv" "cleanup ran during mv" "$out"
  check  "${sig% *} during the swap: skill stays" "untouched [github-workflows]" "$(cat "$skill/marker" 2>&1) [$(ls -A "$home/.claude/skills")]"
done

# Old files that can't be removed (a read-only subfolder) must not stop the other targets.
home="$work/home-badrm"; new_clone "$home/src"
run_install "$home" "$home/src" all
run_from "$home" "$home/src" env PATH="$work/badrm:$PATH" ./install.sh all
check  "old files stay behind: exits 0"      "rc=0" "rc=$rc"
for dir in .config/opencode .claude .agents; do
  check "old files stay behind: warns for $dir" "Warning: could not remove the old files in $home/$dir/skills/.github-workflows." "$out"
  check "old files stay behind: $dir installed" "Installed to $home/$dir/skills/github-workflows" "$out"
done

echo
if (( fails )); then echo "$fails test(s) failed"; exit 1; fi
echo "all tests passed"
