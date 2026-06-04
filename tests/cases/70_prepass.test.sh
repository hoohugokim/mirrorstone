D="$(mktemp -d)"
# BOM + colon-bearing frontmatter must be stripped from the rendered PDF text.
printf '\xEF\xBB\xBF---\ntitle: 분석: Claude\n---\n\nReal body here.\n' > "$D/b.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/b.md" >/dev/null 2>&1
if command -v pdftotext >/dev/null; then
  txt="$(pdftotext "$D/b.pdf" - 2>/dev/null)"
  case "$txt" in *"분석: Claude"*) bad '70 prepass: frontmatter stripped' "leaked";; *) ok '70 prepass: frontmatter stripped';; esac
  case "$txt" in *"Real body"*) ok '70 prepass: body survives';; *) bad '70 prepass: body survives' "missing";; esac
fi
# A doc that opens with two thematic breaks (no colon) keeps its first section.
printf -- '---\n\nKept Section\n\n---\n' > "$D/r.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log2" \
  "$ROOT/mirrorstone" "$D/r.md" >/dev/null 2>&1
[ -s "$D/r.pdf" ] && ok '70 prepass: non-YAML --- doc still renders' || bad '70 prepass: non-YAML --- doc still renders' "see $D/log2"
