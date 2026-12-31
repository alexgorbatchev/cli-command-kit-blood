set shell := ["bash", "-euo", "pipefail", "-c"]

blood := env("BLOOD_BIN", "blood")

default:
    @just --list

setup:
    {{ blood }} --version
    {{ blood }} --frozen pkg fetch

lint:
    {{ blood }} --frozen lint

[positional-arguments]
test *args:
    {{ blood }} --frozen test "$@"

# The demo and tests both depend on the sole library package.
test-affected base="origin/main":
    #!/usr/bin/env bash
    set -euo pipefail
    if git diff --quiet "{{ base }}" -- '*.blood' package.lock tests/ justfile; then
        printf '%s\n' 'No Blood, smoke-test, lockfile, or recipe inputs changed.'
    else
        result=$?
        test "$result" -eq 1
        printf '%s\n' 'Changed inputs reach the library or its demo. Running the package and CLI tests.'
        just test
        just smoke
    fi

smoke:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p .tmp
    scratch=$(mktemp -d .tmp/smoke.XXXXXXXX)
    trap 'rm -rf -- "$scratch"' EXIT
    {{ blood }} --frozen build kit_demo.main -o "$scratch/notes"
    bash tests/smoke.sh "$scratch/notes"

check: lint test smoke
