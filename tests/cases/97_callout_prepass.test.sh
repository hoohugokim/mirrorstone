# Guards the prepass callout rule (it regressed twice during development):
#  - a TEXT-body callout must NOT get a blank line inserted (else pandoc splits
#    the blockquote → empty callout + a stray quote box);
#  - a PIPE TABLE under the title MUST get a `>` continuation line so pandoc
#    parses the table inside the callout.
D="$(mktemp -d)"

printf '> [!question] Q\n> 본문 텍스트.\n' > "$D/txt.md"
txt="$("$ROOT/mirrorstone" --prepass "$D/txt.md" 2>/dev/null)"
l2_txt="$(printf '%s\n' "$txt" | sed -n '2p')"
case "$l2_txt" in
  *본문*) ok '97 prepass: text callout body stays attached (no split)' ;;
  *) bad '97 prepass: text callout body stays attached (no split)' "line2='$l2_txt'" ;;
esac

printf '> [!important] T\n> | a | b |\n> | --- | --- |\n> | 1 | 2 |\n' > "$D/tbl.md"
tbl="$("$ROOT/mirrorstone" --prepass "$D/tbl.md" 2>/dev/null)"
l2_tbl="$(printf '%s\n' "$tbl" | sed -n '2p')"
if [ "$l2_tbl" = '>' ]; then
  ok '97 prepass: blank quote line inserted before in-callout table'
else
  bad '97 prepass: blank quote line inserted before in-callout table' "line2='$l2_tbl' (want a lone '>')"
fi