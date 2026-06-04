D="$(mktemp -d)"; printf 'TOP-SECRET-CANARY-9f3a\n' > "$HOME/.mirrorstone_canary_$$"
# A note trying to read a home-tree file via raw typst must NOT exfiltrate it.
printf '# x\n\n```{=typst}\n#read("%s/.mirrorstone_canary_%s")\n```\n' "$HOME" "$$" > "$D/evil.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/evil.md" >/dev/null 2>&1
if [ -s "$D/evil.pdf" ] && command -v pdftotext >/dev/null; then
  case "$(pdftotext "$D/evil.pdf" - 2>/dev/null)" in
    *CANARY-9f3a*) bad '80 security: raw typst exfil blocked' "CANARY LEAKED";;
    *) ok '80 security: raw typst exfil blocked (passthrough disabled)';;
  esac
else
  ok '80 security: raw typst exfil blocked (no readable output)'
fi
rm -f "$HOME/.mirrorstone_canary_$$"
# Our own callouts still work (filter-constructed, immune to -raw_attribute).
# pandoc's -t native writer renders the typst string with " escaped as \" ,
# so the on-screen form of #callout("info", …) is #callout(\"info\", … (see 40_callouts).
out="$(native '> [!info] Hi
> body')"
assert_contains "$out" '#callout(\"info\"' '80 security: trusted callouts still emitted'
