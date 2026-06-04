# A table written directly under a callout title (no blank line, Obsidian-style)
# must render as a real table, not as literal `|` pipe text. The prepass inserts
# the blank line pandoc needs; a broken render leaks `| 목적 |` into the PDF text.
D="$(mktemp -d)"
cat > "$D/ct.md" <<'MD'
> [!important] 두 가지 카테고리 — 강조점은 "조직 내재화"
> | 카테고리 | 목적 | 수명 |
> | --- | --- | --- |
> | **능력 향상** | 스크립트화 | 한시적 |
> | **조직 내재화** | 내부 지식 | 대체 불가 |
>
> 마무리 문장.
MD
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/ct.md" >/dev/null 2>&1
if [ -s "$D/ct.pdf" ] && command -v pdftotext >/dev/null; then
  txt="$(pdftotext "$D/ct.pdf" - 2>/dev/null)"
  assert_contains     "$txt" '카테고리' '96 callout-table: cell text present'
  assert_not_contains "$txt" '| 목적'   '96 callout-table: table parsed (no literal pipe rows leak)'
elif [ -s "$D/ct.pdf" ]; then
  ok '96 callout-table: renders (pdftotext unavailable for structure check)'
else
  bad '96 callout-table: renders' "no PDF (see $D/log)"
fi