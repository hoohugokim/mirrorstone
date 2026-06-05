# Parallel batch + custom font: each --convert-one worker must pick up the exported
# MIRRORSTONE_FONT from its inherited environment.
fclist="$(fc-list 2>/dev/null || true)"; probe=""
# Delimited family match (see 89_fonts): a bare substring picks "Georgia" out of
# "Noto Sans Georgian", selecting a font that isn't installed.
for f in "Georgia" "Times New Roman" "DejaVu Sans" "Helvetica"; do
  case "$fclist" in *": $f:"*|*": $f,"*) probe="$f"; break;; esac
done
if [ -n "$probe" ] && command -v pdffonts >/dev/null; then
  D="$(mktemp -d)"; printf '# A\n\nAlpha text.\n' > "$D/a.md"; printf '# B\n\nBeta text.\n' > "$D/b.md"
  MIRRORSTONE_FONT="$probe" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
    MIRRORSTONE_LOG="$D/log" "$ROOT/mirrorstone" "$D/a.md" "$D/b.md" >/dev/null 2>&1
  short="${probe%% *}"; n=0
  for p in a b; do case "$(pdffonts "$D/$p.pdf" 2>/dev/null)" in *"$short"*) n=$((n+1));; esac; done
  [ "$n" -eq 2 ] && ok "91 parallel-font: both parallel workers used MIRRORSTONE_FONT ($probe)" \
                 || bad "91 parallel-font: worker font inheritance" "$n/2 used $probe"
else
  ok '91 parallel-font: skipped (no probe font / pdffonts)'
fi
