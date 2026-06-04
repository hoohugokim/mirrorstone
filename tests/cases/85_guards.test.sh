D="$(mktemp -d)"
printf 'plain\n' > "$D/a.txt"; printf '%%PDF-1.4 fake\n' > "$D/b.pdf"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/b.pdf" >/dev/null 2>&1; rc=$?
[ ! -e "$D/b.pdf.pdf" ] && ok '85 guard: non-markdown .pdf is skipped, no b.pdf.pdf' || bad '85 guard: non-markdown skipped' "made b.pdf.pdf"
[ "$rc" -ne 0 ] && ok '85 guard: skipped input yields non-zero exit' || bad '85 guard: non-zero exit on skip' "rc=$rc"
# .markdown stem handled (no double extension)
printf '# Hi\n\nbody\n' > "$D/c.markdown"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log2" \
  "$ROOT/mirrorstone" "$D/c.markdown" >/dev/null 2>&1
[ -s "$D/c.pdf" ] && ok '85 guard: .markdown → c.pdf (single extension)' || bad '85 guard: .markdown stem' "no c.pdf"
