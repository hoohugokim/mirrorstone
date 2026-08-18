SCRIPT="$ROOT/mirrorstone"; STYLE="$ROOT/md-pretty.typ"
# wiring (deterministic, cross-platform)
assert_contains     "$(cat "$SCRIPT")" 'MIRRORSTONE_FONT'   '89 fonts: script reads MIRRORSTONE_FONT'
assert_contains     "$(cat "$SCRIPT")" 'mirrorstone-font='  '89 fonts: typst --input mirrorstone-font'
assert_contains     "$(cat "$SCRIPT")" 'mirrorstone-os='    '89 fonts: typst --input mirrorstone-os (platform-scoped fallbacks)'
assert_not_contains "$(cat "$SCRIPT")" 'mainfont='          '89 fonts: no -V mainfont (font flows only via safe --input)'
assert_contains     "$(cat "$STYLE")"  'sys.inputs'         '89 fonts: stylesheet reads sys.inputs primary'
assert_contains     "$(cat "$STYLE")"  'mirrorstone-os'     '89 fonts: stylesheet reads sys.inputs platform'
assert_contains     "$(cat "$STYLE")"  'Noto Sans CJK KR'   '89 fonts: Linux CJK fallback in chains'
assert_contains     "$(cat "$STYLE")"  'DejaVu Sans'        '89 fonts: Linux Latin fallback in chains'
# behavioral (best-effort): capture fc-list ONCE (a `fc-list | grep -q` trips pipefail via SIGPIPE)
fclist="$(fc-list 2>/dev/null || true)"
probe=""
# Match the fc-list family field with delimiters (`: Family:style` / `: Family,alias`),
# NOT a bare substring — a loose match picks "Georgia" out of "Noto Sans Georgian"
# (and similar), selecting a font that isn't actually installed.
for f in "Georgia" "Times New Roman" "DejaVu Sans" "Helvetica"; do
  case "$fclist" in *": $f:"*|*": $f,"*) probe="$f"; break;; esac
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
  # body fallback: a Latin primary + Korean → Korean must render AND be carried by a
  # CJK-capable family from our chain (pdftotext alone passes even via typst's implicit
  # last-resort font, so also assert the embedded family).
  printf '# Mixed\n\nHello 한글 world.\n' > "$D/m.md"
  MIRRORSTONE_FONT="$probe" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
    MIRRORSTONE_LOG="$D/log2" "$ROOT/mirrorstone" "$D/m.md" >/dev/null 2>&1
  assert_contains "$(pdftotext "$D/m.pdf" - 2>/dev/null)" '한글' '89 fonts: Korean still renders under a Latin primary'
  case "$(pdffonts "$D/m.pdf" 2>/dev/null)" in
    *Pretendard*|*Noto*|*"Apple SD"*|*AppleSDGothic*) ok '89 fonts: Korean carried by a CJK family from the chain';;
    *)                                bad '89 fonts: CJK fallback family' "no Pretendard/Noto/Apple SD in pdffonts";;
  esac
  # Linux-only: with Noto CJK present but Pretendard ABSENT, Korean must use Noto.
  # (Unreachable on macOS, where Pretendard is installed — skips cleanly there.)
  case "$fclist" in
    *[Pp]retendard*) ok '89 fonts: Noto-without-Pretendard check skipped (Pretendard present)';;
    *"Noto Sans CJK KR"*)
      printf '# KR\n\n한글 문서.\n' > "$D/k.md"
      MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
        MIRRORSTONE_LOG="$D/log3" "$ROOT/mirrorstone" "$D/k.md" >/dev/null 2>&1
      case "$(pdffonts "$D/k.pdf" 2>/dev/null)" in
        *Noto*) ok '89 fonts: [Linux] Korean falls back to Noto when Pretendard absent';;
        *)      bad '89 fonts: [Linux] Noto fallback' "no Noto in pdffonts";;
      esac ;;
    *) ok '89 fonts: Noto-without-Pretendard check skipped (no Noto CJK)';;
  esac
else
  ok '89 fonts: behavioral font check skipped (no probe font / poppler tools)'
fi
