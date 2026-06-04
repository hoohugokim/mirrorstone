SCRIPT="$ROOT/mirrorstone"; STYLE="$ROOT/md-pretty.typ"
# wiring (deterministic, cross-platform)
assert_contains "$(cat "$SCRIPT")" 'MIRRORSTONE_FONT'      '89 fonts: script reads MIRRORSTONE_FONT'
assert_contains "$(cat "$SCRIPT")" 'mainfont="$FONT"'      '89 fonts: pandoc mainfont from $FONT'
assert_contains "$(cat "$SCRIPT")" 'mirrorstone-font='     '89 fonts: typst --input mirrorstone-font'
assert_contains "$(cat "$STYLE")"  'sys.inputs'            '89 fonts: stylesheet reads sys.inputs primary'
assert_contains "$(cat "$STYLE")"  'Noto Sans CJK KR'      '89 fonts: Linux CJK fallback in chains'
assert_contains "$(cat "$STYLE")"  'DejaVu Sans'           '89 fonts: Linux Latin fallback in chains'
# behavioral (best-effort): pick a font present per fc-list, confirm it reaches the PDF.
# Capture fc-list ONCE (a `fc-list | grep -q` pipeline trips pipefail via SIGPIPE).
fclist="$(fc-list 2>/dev/null || true)"
probe=""
for f in "Georgia" "Times New Roman" "DejaVu Sans" "Helvetica"; do
  case "$fclist" in *"$f"*) probe="$f"; break;; esac
done
if [ -n "$probe" ] && command -v pdffonts >/dev/null && command -v pdftotext >/dev/null; then
  D="$(mktemp -d)"
  printf '# Latin only\n\nHello world.\n' > "$D/f.md"
  MIRRORSTONE_FONT="$probe" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
    MIRRORSTONE_LOG="$D/log" "$ROOT/mirrorstone" "$D/f.md" >/dev/null 2>&1
  short="${probe%% *}"   # pdffonts may subset-prefix (ABCDEF+Georgia); match first word
  case "$(pdffonts "$D/f.pdf" 2>/dev/null)" in
    *"$short"*) ok "89 fonts: MIRRORSTONE_FONT ($probe) reaches body";;
    *)          bad "89 fonts: custom font in body" "pdffonts has no $short";;
  esac
  # body fallback chain: a Latin-only primary + Korean text → Korean must still render
  printf '# Mixed\n\nHello 한글 world.\n' > "$D/m.md"
  MIRRORSTONE_FONT="$probe" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
    MIRRORSTONE_LOG="$D/log2" "$ROOT/mirrorstone" "$D/m.md" >/dev/null 2>&1
  assert_contains "$(pdftotext "$D/m.pdf" - 2>/dev/null)" '한글' '89 fonts: Korean still renders under a Latin primary (fallback)'
else
  ok '89 fonts: behavioral font check skipped (no probe font / poppler tools)'
fi
