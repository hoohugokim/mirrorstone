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
