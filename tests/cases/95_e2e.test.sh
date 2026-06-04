# Self-contained end-to-end smoke (no external sample — earlier this depended on
# a file under mirrorstone_v1.15/, which moved and made the test silently skip). A
# single doc exercises the FATAL-prone math limit, inline math with brackets, a
# callout, a wikilink, inline code, and a table; it must render to a non-empty PDF.
D="$(mktemp -d)"
cat > "$D/rf.md" <<'MD'
# Energy AI Smoke

The limit $(1-1/n)^n \to 1$ and the estimand $\mathbb{E}[Y(1)-Y(0)]$ must render.

> [!tip] 참고
> 본문과 [[관련 노트|링크]], 그리고 코드 `mfc_safe_v1.py` 를 포함.

| 모델 | 정확도 |
| --- | --- |
| Random Forest | 0.92 |
MD
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/rf.md" >/dev/null 2>&1
if [ -s "$D/rf.pdf" ]; then
  ok '95 e2e: math+callout+table doc renders'
  if command -v pdftotext >/dev/null; then
    assert_contains "$(pdftotext "$D/rf.pdf" - 2>/dev/null)" '참고' '95 e2e: callout content present in PDF'
  fi
else
  bad '95 e2e: math+callout+table doc renders' "no PDF (see $D/log)"
fi