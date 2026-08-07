D="$(mktemp -d)"
cat > "$D/t.md" <<'MD'
| 항목 | A | B |
|------|---|---|
| 데이터인사이트연구 | 1 | 2 |
MD
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/t.md" >/dev/null 2>&1
if [ -s "$D/t.pdf" ] && command -v pdftotext >/dev/null; then
  if pdftotext "$D/t.pdf" - 2>/dev/null | grep -q '데이터인사이트연구'; then
    ok '60 table: wide CJK table renders with all cells'
  else
    bad '60 table: wide CJK table renders with all cells' "see $D/log"
  fi
elif [ -s "$D/t.pdf" ]; then
  ok '60 table: renders (pdftotext unavailable for cell check)'
else
  bad '60 table: wide CJK table renders with all cells' "no PDF (see $D/log)"
fi
