# v1.2.0: wikilinks come from pandoc's `wikilinks_title_after_pipe` reader
# extension — parser-level (code/math immune, CJK-adjacent free) and it keeps
# REAL targets plus a "wikilink" class. The Lua pass is now a mop-up for the
# one form the reader misses: a wikilink spanning a soft line break. Targets
# stay "." (dead, as before) unless MIRRORSTONE_VAULT_ROOT is set.
out="$(native 'See [[note]] here.')"
assert_contains "$out" '"wikilink"' '11 wl-ext: reader tags links with class wikilink'
assert_contains "$out" '"."' '11 wl-ext: target neutralized without VAULT_ROOT'
assert_not_contains "$out" '"note" ,' '11 wl-ext: real target absent without VAULT_ROOT'

out="$(MIRRORSTONE_VAULT_ROOT=/tmp native 'See [[note]] here.')"
assert_contains "$out" '"note"' '11 wl-ext: real target kept under VAULT_ROOT'

out="$(native 'pre [[a
b]] post')"
assert_contains "$out" 'Str "a b"' '11 wl-ext: soft-break-spanning link still works (mop-up)'

out="$(native 'embed ![[pixel.png]] here')"
assert_contains "$out" 'Image' '11 wl-ext: image embed becomes a real Image node'
assert_contains "$out" 'pixel.png' '11 wl-ext: image src preserved'

out="$(native 'embed ![[somenote]] here')"
assert_not_contains "$out" 'Image' '11 wl-ext: note embed does NOT become an Image'
assert_contains "$out" 'Str "!"' '11 wl-ext: note embed degrades to the !+link form'

out="$(native 'sized ![[pixel.png|300]] here')"
assert_contains "$out" '300px' '11 wl-ext: |300 becomes a width attribute'

out="$(native 'sized ![[pixel.png|300x200]] x')"
assert_contains "$out" '200px' '11 wl-ext: |WxH sets height too'

out="$(native 'edge [[a]b]] case')"
assert_contains "$out" 'Link' '11 wl-ext: [[a]b]] is now a link (reader corner case, documented)'

# v1.4.1 — an EMPTY target. Easy to type (`![[|300]]` is a size with the name
# forgotten), and typst rejects `#link("")` outright: under a vault root the
# neutralizing fallback kept "" because an empty string is TRUTHY in Lua, so one
# such typo aborted the whole PDF. Now it degrades like any dead link.
out="$(MIRRORSTONE_VAULT_ROOT=/tmp native 'x ![[|300]] y and [[|disp]] z')"
assert_not_contains "$out" '( "" , "" )' '11 wl-ext: an empty target never reaches the renderer'
assert_contains "$out" '( "." , "" )' '11 wl-ext: an empty target degrades to the dead-link form'
D0="$(mktemp -d)"
printf '# T\n\nx ![[|300]] y and [[|disp]] z\n' > "$D0/e.md"
MIRRORSTONE_VAULT_ROOT="$D0" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D0/l" "$ROOT/mirrorstone" "$D0/e.md" >/dev/null 2>&1
[ -s "$D0/e.pdf" ] && ok '11 wl-ext: an empty wikilink target no longer fatals the render' \
                   || bad '11 wl-ext: empty target' 'no e.pdf — #link("") still reaches typst'

# e2e: MIRRORSTONE_VAULT_ROOT widens `typst --root` from the doc dir to the
# vault, so a vault-relative image (../) can render — and stays BLOCKED
# without it (the security default is unchanged).
D="$(mktemp -d)"
mkdir -p "$D/vault/sub"
cp "$HERE/fixtures/pixel.png" "$D/vault/pixel.png"
printf '# T\n\n![[../pixel.png]]\n' > "$D/vault/sub/doc.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D/l1" \
  "$ROOT/mirrorstone" "$D/vault/sub/doc.md" >/dev/null 2>&1
[ ! -s "$D/vault/sub/doc.pdf" ] && ok '11 wl-ext: ../ image blocked without VAULT_ROOT' || bad '11 wl-ext: blocked without VAULT_ROOT' "doc.pdf exists"
MIRRORSTONE_VAULT_ROOT="$D/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D/l2" \
  "$ROOT/mirrorstone" "$D/vault/sub/doc.md" >/dev/null 2>&1
[ -s "$D/vault/sub/doc.pdf" ] && ok '11 wl-ext: vault-relative image renders under VAULT_ROOT' || bad '11 wl-ext: VAULT_ROOT render' "no doc.pdf"

# regressions from the v1.2.0 adversarial review:
# (F13) an exported vault root must not break conversions OUTSIDE the vault
printf '# T\n\nout [[note]] doc\n' > "$D/outside.md"
MIRRORSTONE_VAULT_ROOT="$D/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D/l3" \
  "$ROOT/mirrorstone" "$D/outside.md" >/dev/null 2>&1
[ -s "$D/outside.pdf" ] && ok '11 wl-ext: doc OUTSIDE the vault still renders (root falls back)' || bad '11 wl-ext: outside-vault render' "no outside.pdf"
# (F7) a standalone embed must not print an implicit-figure caption
printf '# T\n\n![[../pixel.png]]\n' > "$D/vault/sub/fig.md"
MIRRORSTONE_VAULT_ROOT="$D/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$D/l4" \
  "$ROOT/mirrorstone" "$D/vault/sub/fig.md" >/dev/null 2>&1
if [ -s "$D/vault/sub/fig.pdf" ] && command -v pdftotext >/dev/null; then
  case "$(pdftotext "$D/vault/sub/fig.pdf" - 2>/dev/null)" in
    *Figure*) bad '11 wl-ext: standalone embed has no figure caption' 'found "Figure"';;
    *) ok '11 wl-ext: standalone embed has no figure caption';;
  esac
else
  ok '11 wl-ext: standalone embed caption check (degraded: no pdftotext)'
fi
