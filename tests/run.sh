#!/bin/bash
# Mirrorstone test runner. Golden-style assertions over pandoc native output
# plus pdftotext e2e checks. Exit non-zero if any assertion fails.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
FILTER="$ROOT/obsidian.lua"
PASS=0; FAIL=0
# Derived from the script itself — a hardcoded copy here drifted once already
# (v1.0.x); extraction makes reader-extension changes a single-file edit.
FROM="$(sed -n 's/^PANDOC_FROM="\(.*\)"$/\1/p' "$ROOT/mirrorstone")"
[ -n "$FROM" ] || { echo "FATAL: could not extract PANDOC_FROM from $ROOT/mirrorstone" >&2; exit 1; }

# native AST of a markdown string after the filter (filename meta fixed for determinism).
# Use the custom mirrorstonefile key (NOT `title`, which the standalone template renders).
native() { printf '%s' "$1" | pandoc --from="$FROM" --lua-filter="$FILTER" -M mirrorstonefile=T -t native 2>&1; }

ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; printf '       %s\n' "${2:-}"; }

assert_contains()     { case "$1" in *"$2"*) ok "$3";; *) bad "$3" "missing: $2";; esac; }
assert_not_contains() { case "$1" in *"$2"*) bad "$3" "unexpected: $2";; *) ok "$3";; esac; }

# shellcheck source=/dev/null
for t in "$HERE"/cases/*.test.sh; do source "$t"; done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
