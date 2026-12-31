#!/usr/bin/env bash
set -euo pipefail

case "${1:?Provide the built demo binary}" in
    /*) demo=$1 ;;
    *) demo="$PWD/$1" ;;
esac
scratch=$(mktemp -d "${TMPDIR:-/tmp}/blood-kit-test.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_ALLOW_PROTOCOL=file
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$scratch/source.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/example/notes.git

git init -q -b main "$scratch/source"
mkdir -p "$scratch/source/skills/notes/references"
printf '%s\n' '---' 'name: notes' '---' 'Read notes.' > "$scratch/source/skills/notes/SKILL.md"
printf '%s\n' 'A companion file.' > "$scratch/source/skills/notes/references/workflows.md"
git -C "$scratch/source" add skills
git -C "$scratch/source" -c user.name=Fixture -c user.email=fixture@example.com commit -qm skill

export AGENT=0
"$demo" --help > "$scratch/help"
grep -q 'Command tree:' "$scratch/help"
grep -q 'List documents' "$scratch/help"
for columns in 44 90; do
    COLUMNS="$columns" "$demo" --help > "$scratch/help"
    grep -Fq 'inspect <ID> [LINE]' "$scratch/help"
    grep -Fq 'completion <SHELL>' "$scratch/help"
    grep -Fq '(bash, zsh, fish)' "$scratch/help"
    grep -Fq 'Use "notes [command] --help"' "$scratch/help"
    COLUMNS="$columns" "$demo" doc --help > "$scratch/group"
    grep -Fq 'Use "notes doc [command] --help"' "$scratch/group"
done
"$demo" doc inspect 42 7 | grep -Fxq '[OK] document: 42, line: 7'
"$demo" skill > "$scratch/human"
AGENT=yes "$demo" skill > "$scratch/agent"
cmp "$scratch/human" "$scratch/agent"
AGENT=1 COLUMNS=33 "$demo" doc list --help > "$scratch/narrow"
AGENT=true COLUMNS=120 "$demo" help doc list > "$scratch/wide"
cmp "$scratch/narrow" "$scratch/wide"
grep -q 'ALERT: Agents must read' "$scratch/wide"
grep -q '^usage: notes doc list ' "$scratch/wide"

"$demo" completion bash > "$scratch/bash-completion"
bash -n "$scratch/bash-completion"
grep -q 'list' "$scratch/bash-completion"
"$demo" --version | grep -qx '0.1.0'
AGENT=1 "$demo" doc list -l 12 | grep -qx 'OK: limit: 12'

expect_failure() {
    local mode=$1 expected=$2 status=0
    shift 2
    AGENT="$mode" "$demo" "$@" > "$scratch/stdout" 2> "$scratch/stderr" || status=$?
    test "$status" -eq "$expected"
    test ! -s "$scratch/stdout"
    test -s "$scratch/stderr"
}

expect_failure 1 2 doc list -l potato
grep -q '^ERR:' "$scratch/stderr"
expect_failure 0 2 skill install
grep -qi 'required' "$scratch/stderr"

# A staged install only sees the configured Git branch, including nested companions.
target="$scratch/with spaces/skills"
HOME="$scratch" AGENT=1 "$demo" skill install "$target" > "$scratch/installed"
grep -Fxq 'installed: ~/with spaces/skills/notes' "$scratch/installed"
cmp "$scratch/source/skills/notes/SKILL.md" "$target/notes/SKILL.md"
cmp "$scratch/source/skills/notes/references/workflows.md" "$target/notes/references/workflows.md"
expect_failure 1 1 skill install "$target"
grep -q '^ERR: skill destination already exists:' "$scratch/stderr"
test "$(find "$target" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" = 1

collision="$scratch/collision"
mkdir "$collision"
ln -s absent "$collision/notes"
expect_failure 1 1 skill install "$collision"
test -L "$collision/notes"

# A target that is not a directory is reported as such.
printf '%s\n' x > "$scratch/file-target"
expect_failure 1 1 skill install "$scratch/file-target"
grep -qi 'not a directory' "$scratch/stderr"

# Broken source and an invalid checked-out skill must both leave no staging debris.
GIT_CONFIG_KEY_0="url.file://$scratch/does-not-exist.insteadOf" \
    expect_failure 1 1 skill install "$scratch/failed"
grep -q '^ERR: Git could not fetch' "$scratch/stderr"
test -z "$(ls -A "$scratch/failed")"
mv "$scratch/source/skills/notes/SKILL.md" "$scratch/source/skills/notes/references/original.md"
ln -s references/original.md "$scratch/source/skills/notes/SKILL.md"
git -C "$scratch/source" add skills
git -C "$scratch/source" -c user.name=Fixture -c user.email=fixture@example.com commit -qm invalid
expect_failure 0 1 skill install "$scratch/invalid"
grep -q 'does not contain a skill directory with a regular SKILL.md' "$scratch/stderr"
test -z "$(ls -A "$scratch/invalid")"

printf '%s\n' 'ok: native CLI and offline Git installer'
