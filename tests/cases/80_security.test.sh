D="$(mktemp -d)"
# The canary sits INSIDE the doc dir — i.e. inside typst --root — so this test
# isolates the READER guard (-raw_attribute): if that guard ever regresses, the
# #read() succeeds and the canary text lands in the PDF. (A $HOME canary would
# be masked by --root: the failed read aborts the render and the old "no
# readable output" branch reported a false pass.) --root scoping itself is
# covered in 11_wikilinks_ext. A missing PDF here is a FAILURE: with the guard
# active the block must degrade to inert text, not error out.
printf 'TOP-SECRET-CANARY-9f3a\n' > "$D/secret.txt"
printf '# x\n\n```{=typst}\n#read("secret.txt")\n```\n' > "$D/evil.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/evil.md" >/dev/null 2>&1
if [ ! -s "$D/evil.pdf" ]; then
  bad '80 security: raw typst exfil blocked' 'render failed (guard should make the block inert text)'
elif command -v pdftotext >/dev/null; then
  case "$(pdftotext "$D/evil.pdf" - 2>/dev/null)" in
    *CANARY-9f3a*) bad '80 security: raw typst exfil blocked' "CANARY LEAKED";;
    *) ok '80 security: raw typst exfil blocked (passthrough disabled)';;
  esac
else
  ok '80 security: raw typst exfil blocked (rendered inert; pdftotext unavailable)'
fi
# Our own callouts still work (filter-constructed, immune to -raw_attribute).
# pandoc's -t native writer renders the typst string with " escaped as \" ,
# so the on-screen form of #callout("info", …) is #callout(\"info\", … (see 40_callouts).
out="$(native '> [!info] Hi
> body')"
assert_contains "$out" '#callout(\"info\"' '80 security: trusted callouts still emitted'
