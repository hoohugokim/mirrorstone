SCRIPT="$ROOT/mirrorstone"
assert_not_contains "$(cat "$SCRIPT")" '--pdf-engine=typst' '88 render: no pandoc pdf-engine (two-step)'
assert_contains     "$(cat "$SCRIPT")" 'typst compile'      '88 render: explicit typst compile step'
assert_contains     "$(cat "$SCRIPT")" '.mirrorstone.XXXXXX' '88 render: hidden dot-prefixed intermediate'
# behavioral: render works and leaves no stray scratch (only source + pdf + log)
D="$(mktemp -d)"
printf '# Hi\n\nbody and 한글.\n' > "$D/x.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/x.md" >/dev/null 2>&1
[ -s "$D/x.pdf" ] && ok '88 render: pdf produced (two-step)' || bad '88 render: pdf produced' "no pdf"
extra="$(ls -A "$D" | grep -vE '^(x\.md|x\.pdf|log)$' || true)"
[ -z "$extra" ] && ok '88 render: no leftover scratch files' || bad '88 render: leftover scratch' "found: $extra"
