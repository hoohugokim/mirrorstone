IMG="$ROOT/tests/fixtures/pixel.png"
if [ ! -f "$IMG" ]; then
  bad '87 image: fixture tests/fixtures/pixel.png exists' "missing"
else
  ok '87 image: fixture pixel.png exists'
  # A relative image must resolve: the hidden .typ lives in the doc dir and typst
  # gets --root "$dir", so `#image("pic.png")` finds pic.png beside the source.
  D="$(mktemp -d)"; cp "$IMG" "$D/pic.png"
  printf '# Image\n\nText then a relative image.\n\n![pixel](pic.png)\n' > "$D/i.md"
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
    "$ROOT/mirrorstone" "$D/i.md" >/dev/null 2>&1
  [ -s "$D/i.pdf" ] && ok '87 image: relative #image renders to non-empty pdf' \
                    || bad '87 image: render' "no pdf (relative image / --root broke?)"
  extra="$(ls -A "$D" | grep -vE '^(i\.md|i\.pdf|pic\.png|log)$' || true)"
  [ -z "$extra" ] && ok '87 image: no leftover scratch' || bad '87 image: leftover' "found: $extra"
fi
