D="$(mktemp -d)"
# A markdown referencing a missing image: pandoc succeeds, the typst compile fails.
printf '# Bad\n\n![x](./does-not-exist.png)\n' > "$D/bad.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/bad.md" >/dev/null 2>&1; rc=$?
[ "$rc" -ne 0 ] && ok '86 render-fail: failed render exits non-zero' || bad '86 render-fail: rc' "rc=$rc"
[ ! -e "$D/bad.pdf" ] && ok '86 render-fail: no pdf left on failure' || bad '86 render-fail: no pdf' "bad.pdf exists"
# stale-PDF preservation: a good render, then a failing re-render must keep the prior pdf
# (the compile-to-temp-then-promote design never touches the live $output on failure).
printf '# Good\n\nbody text\n' > "$D/s.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log2" \
  "$ROOT/mirrorstone" "$D/s.md" >/dev/null 2>&1
if [ -s "$D/s.pdf" ]; then
  before="$(wc -c < "$D/s.pdf")"
  printf '# Good\n\nbody text\n\n![x](./nope.png)\n' > "$D/s.md"
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log3" \
    "$ROOT/mirrorstone" "$D/s.md" >/dev/null 2>&1
  after="$(wc -c < "$D/s.pdf" 2>/dev/null || echo 0)"
  { [ -s "$D/s.pdf" ] && [ "$before" = "$after" ]; } \
    && ok '86 render-fail: prior good pdf preserved on failed re-render' \
    || bad '86 render-fail: stale pdf preserved' "before=$before after=$after"
else
  bad '86 render-fail: setup' "first good render produced no pdf"
fi

# v1.3.0 — render-failure diagnosability. typst's error names the temp source we
# were about to delete, so the user had nothing to open. On a failed compile the
# generated .typ is moved under $TMPDIR as mirrorstone-failed.*.typ and named in
# both the status line and the log. Never kept on success.
T="$D/tmp-fail"; mkdir -p "$T"
printf '# Bad2\n\n![x](./missing2.png)\n' > "$D/bad2.md"
TMPDIR="$T" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log4" \
  "$ROOT/mirrorstone" "$D/bad2.md" >/dev/null 2>&1
kept="$(find "$T" -maxdepth 1 -name 'mirrorstone-failed.*.typ' 2>/dev/null | head -1)"
if [ -n "$kept" ] && [ -s "$kept" ]; then
  ok '86 render-fail: generated typst preserved as mirrorstone-failed.*.typ under TMPDIR'
  assert_contains "$(cat "$kept")" 'missing2.png' '86 render-fail: preserved typst is the real generated source'
else
  bad '86 render-fail: preserved typst' "no mirrorstone-failed.*.typ under $T"
  bad '86 render-fail: preserved typst content' "nothing to inspect"
fi
assert_contains "$(cat "$D/log4" 2>/dev/null)" 'generated typst kept at' '86 render-fail: log names the preserved typst'
if [ -n "$kept" ] && grep -qF "$kept" "$D/log4" 2>/dev/null; then
  ok '86 render-fail: log carries the exact preserved path'
else
  bad '86 render-fail: log path' "log does not name $kept"
fi

T2="$D/tmp-ok"; mkdir -p "$T2"
printf '# Good2\n\nbody text\n' > "$D/good2.md"
TMPDIR="$T2" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log5" \
  "$ROOT/mirrorstone" "$D/good2.md" >/dev/null 2>&1
n="$(find "$T2" -maxdepth 1 -name 'mirrorstone-failed.*' 2>/dev/null | wc -l | tr -d ' ')"
{ [ -s "$D/good2.pdf" ] && [ "${n:-1}" -eq 0 ]; } \
  && ok '86 render-fail: successful render preserves nothing' \
  || bad '86 render-fail: no leak on success' "kept=$n pdf=$( [ -s "$D/good2.pdf" ] && echo yes || echo no )"
