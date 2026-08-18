# v1.3.0 — `--` end-of-options terminator. Mode dispatch (--lint / --prepass /
# --convert-one / --help / --version) reads $1 directly, so a file whose name
# collides with a mode flag was unreachable. `mirrorstone -- FILES…` marks
# everything after `--` as a file: mode dispatch consults $1 only when it was
# not preceded by `--`.
D="$(mktemp -d)"

# a file literally named `--lint.md` converts instead of being read as a flag
printf '# Dashy\n\nbody text\n' > "$D/--lint.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" -- "$D/--lint.md" >/dev/null 2>&1; rc=$?
{ [ -s "$D/--lint.pdf" ] && [ "$rc" -eq 0 ]; } \
  && ok '99 opt-term: `-- ./--lint.md` converts the file' \
  || bad '99 opt-term: dash-named file converts' "rc=$rc (see $D/log)"

# the terminator really disables dispatch: `-- --version` must NOT print the
# version, it must try (and fail) to convert a file named `--version`
out="$(MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$D/log2" "$ROOT/mirrorstone" -- --version 2>&1)"; rc=$?
assert_not_contains "$out" "Mirrorstone $("$ROOT/mirrorstone" --version | awk '{print $2}')" \
  '99 opt-term: `-- --version` does not print the version banner'
[ "$rc" -ne 0 ] && ok '99 opt-term: `-- --version` treats it as a missing file (non-zero)' \
  || bad '99 opt-term: `-- --version` exit' "rc=$rc"

# without the terminator, the flags still work exactly as before
out="$("$ROOT/mirrorstone" --version)"; rc=$?
{ [ "$rc" -eq 0 ] && case "$out" in Mirrorstone\ *) true;; *) false;; esac; } \
  && ok '99 opt-term: bare --version still prints the banner' || bad '99 opt-term: --version regression' "$out"
out="$("$ROOT/mirrorstone" --help)"
assert_contains "$out" '--lint' '99 opt-term: bare --help still prints usage'
assert_contains "$out" ' -- ' '99 opt-term: --help documents the -- terminator'

# `--` with nothing after it is a usage error, not a silent success
"$ROOT/mirrorstone" -- >/dev/null 2>&1; rc=$?
[ "$rc" -eq 64 ] && ok '99 opt-term: bare `--` is a usage error (64)' || bad '99 opt-term: bare --' "rc=$rc (want 64)"

# --lint still reachable after the terminator guard
printf '# T\n\nclean\n' > "$D/c.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/c.md")"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] && ok '99 opt-term: --lint unaffected by the terminator guard' \
  || bad '99 opt-term: --lint regression' "rc=$rc out=$out"
