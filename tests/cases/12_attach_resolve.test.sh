# v1.4.0: Obsidian-style vault-wide attachment resolution. A bare
# `![[image.png]]` carries no path — Obsidian finds it anywhere in the vault,
# but the CLI used to hand the basename to typst as a DOC-relative path, so a
# note embedding an attachment from `Attachments/` FATALed its whole render
# (MIRRORSTONE_VAULT_ROOT only widened typst's permission boundary, never
# resolution). Under MIRRORSTONE_VAULT_ROOT the parent now indexes the vault
# once per invocation and the filter rewrites such an embed to a doc-relative
# path.

IMG="$ROOT/tests/fixtures/pixel.png"

# ── AST level: the rewrite itself ──
# The filter reads the doc dir from `-M mirrorstonedir` and the index from
# MIRRORSTONE_ATTACH_MAP, so both are set explicitly here (the CLI does it for
# real runs). Asserting on the native src is sharper than a render smoke: it
# pins WHICH path was chosen, not merely that something resolved.
nat_dir() {  # nat_dir DOCDIR MARKDOWN  → native AST after the filter
  printf '%s' "$2" | pandoc --from="$FROM" --lua-filter="$FILTER" \
    -M mirrorstonefile=T -M mirrorstonedir="$1" -t native 2>&1
}

A="$(mktemp -d)"
mkdir -p "$A/vault/Attachments" "$A/vault/Sub/Guides" "$A/vault/.obsidian/plugins"
cp "$IMG" "$A/vault/Attachments/pixel.png"
V="$A/vault"; DD="$V/Sub/Guides"
printf 'pixel.png\tAttachments/pixel.png\n' > "$A/map1"

out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[pixel.png]] x')"
assert_contains "$out" '"../../Attachments/pixel.png"' \
  '12 attach: bare basename rewritten to the doc-relative vault path'

# the ../ climb is counted from the DOC dir, not fixed
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$V" 'e ![[pixel.png]] x')"
assert_contains "$out" '"Attachments/pixel.png"' \
  '12 attach: a note AT the vault root needs no ../ climb'
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$V/Sub" 'e ![[pixel.png]] x')"
assert_contains "$out" '"../Attachments/pixel.png"' '12 attach: one level deep climbs once'

# a doc OUTSIDE the vault root is never rewritten (the CLI also blanks the root
# for those, so this is belt-and-braces)
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$A" 'e ![[pixel.png]] x')"
assert_contains "$out" '"pixel.png"' '12 attach: doc outside the vault root is not rewritten'
assert_not_contains "$out" 'Attachments' '12 attach: no climb computed for an outside doc'

# behavior unchanged without the vault root (the pre-v1.4.0 render still fails)
out="$(MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[pixel.png]] x')"
assert_contains "$out" '"pixel.png"' '12 attach: no rewrite without VAULT_ROOT'
assert_not_contains "$out" 'Attachments' '12 attach: index ignored without VAULT_ROOT'

# v1.4.1 — a PATHED target (`![[Attachments/x.png]]`) is Obsidian's "Absolute
# path in vault" link format: vault-root-relative there, doc-relative here, so it
# used to FATAL the render. It is still read doc-relative FIRST; the vault-root
# fallback only applies when that misses and the file is really at the root.
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[Attachments/pixel.png]] x')"
assert_contains "$out" '"../../Attachments/pixel.png"' \
  '12 attach: pathed src falls back to the vault root when doc-relative misses'
# doc-relative still wins: the same pathed target with a file beside the note
mkdir -p "$DD/Attachments"; cp "$IMG" "$DD/Attachments/pixel.png"
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[Attachments/pixel.png]] x')"
assert_contains "$out" '"Attachments/pixel.png"' '12 attach: pathed src reads doc-relative first'
assert_not_contains "$out" '../../Attachments' '12 attach: doc-relative pathed src is not re-rooted'
rm -rf "$DD/Attachments"
# nowhere at all: left verbatim, so the render fails exactly as it did before
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[Nope/pixel.png]] x')"
assert_contains "$out" '"Nope/pixel.png"' '12 attach: pathed src resolving nowhere is left verbatim'
# a `..` component is refused rather than re-rooted (the load_attach invariant:
# no rewritten #image() may climb out of the render root)
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[../../Attachments/pixel.png]] x')"
assert_not_contains "$out" '../../../' '12 attach: a .. component is never re-rooted'
# a LEADING "/" is already root-relative for typst (--root is the vault), so it
# renders untouched — no probe, no rewrite
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[/Attachments/pixel.png]] x')"
assert_contains "$out" '"/Attachments/pixel.png"' '12 attach: leading-/ target kept verbatim (typst root-relative)'

# a file beside the note wins over the index (Obsidian picks it too)
cp "$IMG" "$DD/pixel.png"
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[pixel.png]] x')"
assert_not_contains "$out" 'Attachments' '12 attach: doc-relative file beats the index'
rm -f "$DD/pixel.png"

# unknown basename: left untouched, so the render fails exactly as before
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[nope.png]] x')"
assert_contains "$out" '"nope.png"' '12 attach: unknown basename left untouched'

# ambiguity → SHORTEST vault-relative path, ties lexicographic (deterministic)
printf 'p.png\tSub/Guides/deep/p.png\np.png\tAtt/p.png\np.png\tzz/nested/p.png\n' > "$A/map2"
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map2" nat_dir "$DD" 'e ![[p.png]] x')"
assert_contains "$out" '"../../Att/p.png"' '12 attach: ambiguous basename → shortest path wins'
printf 'q.png\tbb/q.png\nq.png\taa/q.png\n' > "$A/map3"
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map3" nat_dir "$DD" 'e ![[q.png]] x')"
assert_contains "$out" '"../../aa/q.png"' '12 attach: equal-length tie broken lexicographically'

# SECURITY: the CLI never writes an escaping path, so a map holding one is not
# ours — the filter refuses the entry instead of emitting an #image() that
# climbs out of the render root.
printf 'evil.png\t../../../etc/passwd.png\nevil2.png\t/etc/passwd.png\nevil3.png\tok/../../out.png\n' > "$A/map4"
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map4" nat_dir "$DD" 'e ![[evil.png]] ![[evil2.png]] ![[evil3.png]] x')"
assert_not_contains "$out" 'passwd' '12 attach: crafted map entry escaping the vault is refused'
assert_not_contains "$out" 'out.png' '12 attach: crafted map entry with a mid-path .. is refused'

# a missing / unreadable index degrades to pre-v1.4.0 behavior, never an error
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/does-not-exist" nat_dir "$DD" 'e ![[pixel.png]] x')"
assert_contains "$out" '"pixel.png"' '12 attach: unreadable index degrades silently'

# sizing still applies to a rewritten embed, and no figure caption comes back
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" 'e ![[pixel.png|300]] x')"
assert_contains "$out" '"../../Attachments/pixel.png"' '12 attach: rewrite composes with |WxH sizing'
assert_contains "$out" '300px' '12 attach: |300 width survives the rewrite'
out="$(MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_ATTACH_MAP="$A/map1" nat_dir "$DD" '![[pixel.png]]')"
assert_not_contains "$out" 'Figure' '12 attach: rewritten standalone embed keeps no figure caption'

# ── the index builder itself, through the real CLI ──
# Behavioral, not temp-file archaeology: an attachment the index must NOT offer
# leaves the embed doc-relative, which fails the render → no PDF.
T="$A/tmp"; mkdir -p "$T"
cp "$IMG" "$A/vault/.obsidian/plugins/hidden.png"
mkdir -p "$A/outside"; cp "$IMG" "$A/outside/escaped.png"
ln -s "$A/outside" "$A/vault/link" 2>/dev/null || true
attach_probe() {  # attach_probe NAME EMBED → echoes yes/no (a PDF was produced)
  printf '# %s\n\n![[%s]]\n' "$1" "$2" > "$DD/$1.md"
  TMPDIR="$T" MIRRORSTONE_VAULT_ROOT="$V" MIRRORSTONE_INSTALL_DIR="$ROOT" \
    MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$T/log" \
    "$ROOT/mirrorstone" "$DD/$1.md" >/dev/null 2>&1
  [ -s "$DD/$1.pdf" ] && echo yes || echo no
}
[ "$(attach_probe real pixel.png)" = yes ] \
  && ok '12 attach: the real CLI index resolves a vault attachment' \
  || bad '12 attach: CLI index' 'pixel.png did not resolve through the built index'
[ "$(attach_probe hid hidden.png)" = no ] \
  && ok '12 attach: a copy under .obsidian/ is never indexed' \
  || bad '12 attach: dot-dir prune' 'hidden.png resolved — dot-directories are not pruned'
[ "$(attach_probe esc escaped.png)" = no ] \
  && ok '12 attach: find does not traverse a symlinked dir out of the vault' \
  || bad '12 attach: symlink escape' 'escaped.png resolved from outside the vault'
n="$(find "$T" -maxdepth 1 -name 'mirrorstone_amap.*' 2>/dev/null | wc -l | tr -d ' ')"
[ "${n:-1}" -eq 0 ] && ok '12 attach: index temp removed on exit' \
                    || bad '12 attach: index temp leak' "$n mirrorstone_amap.* left"

# ── e2e: the motivating real failure ──
E="$(mktemp -d)"
mkdir -p "$E/vault/Attachments" "$E/vault/Reference/Guides"
cp "$IMG" "$E/vault/Attachments/pixel.png"
printf '# Note\n\nbody\n\n![[pixel.png]]\n' > "$E/vault/Reference/Guides/note.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l1" \
  "$ROOT/mirrorstone" "$E/vault/Reference/Guides/note.md" >/dev/null 2>&1
[ ! -s "$E/vault/Reference/Guides/note.pdf" ] \
  && ok '12 attach e2e: still fails without VAULT_ROOT (resolution stays opt-in)' \
  || bad '12 attach e2e: no VAULT_ROOT' 'note.pdf exists'
MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l2" "$ROOT/mirrorstone" "$E/vault/Reference/Guides/note.md" >/dev/null 2>&1
[ -s "$E/vault/Reference/Guides/note.pdf" ] \
  && ok '12 attach e2e: vault-wide bare embed renders under VAULT_ROOT' \
  || bad '12 attach e2e: VAULT_ROOT render' 'no note.pdf'

# Korean filename (the motivating vault is Korean; macOS may store the name
# decomposed while the note text is composed, so the index carries both keys).
cp "$IMG" "$E/vault/Attachments/한글이미지.png"
printf '# K\n\n![[한글이미지.png]]\n' > "$E/vault/Reference/Guides/k.md"
MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l3" "$ROOT/mirrorstone" "$E/vault/Reference/Guides/k.md" >/dev/null 2>&1
[ -s "$E/vault/Reference/Guides/k.pdf" ] \
  && ok '12 attach e2e: Korean attachment basename resolves' \
  || bad '12 attach e2e: Korean basename' 'no k.pdf'

# an attachment name with a SPACE (pandoc keeps the target verbatim, unencoded)
cp "$IMG" "$E/vault/Attachments/two words.png"
printf '# S\n\n![[two words.png]]\n' > "$E/vault/Reference/Guides/s.md"
MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l5" "$ROOT/mirrorstone" "$E/vault/Reference/Guides/s.md" >/dev/null 2>&1
[ -s "$E/vault/Reference/Guides/s.pdf" ] \
  && ok '12 attach e2e: spaced attachment basename resolves' \
  || bad '12 attach e2e: spaced basename' 'no s.pdf'

# a note OUTSIDE the vault is unaffected even with the index exported (F13 kin)
printf '# O\n\nplain body\n' > "$E/outside.md"
MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l4" "$ROOT/mirrorstone" "$E/outside.md" >/dev/null 2>&1
[ -s "$E/outside.pdf" ] && ok '12 attach e2e: doc outside the vault still renders' \
                       || bad '12 attach e2e: outside-vault render' 'no outside.pdf'

# …and it SAYS so. The prefix test that gates vault features used to fail
# silently, so a case-mismatched root (APFS), a symlink on one side only, or a
# genuinely outside note all read as "no vault" and the author saw only a
# `file not found` render failure. One advisory stderr line now names the cause.
# `2>&1 >/dev/null` captures stderr ALONE (stdout carries the status line).
rm -f "$E/outside.pdf"
werr="$(MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" \
  MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l6" \
  "$ROOT/mirrorstone" "$E/outside.md" 2>&1 >/dev/null)"
assert_contains "$werr" 'not under MIRRORSTONE_VAULT_ROOT' \
  '12 attach e2e: an outside-vault doc warns on stderr that vault features are off'
[ -s "$E/outside.pdf" ] && ok '12 attach e2e: the warning is advisory — the render still succeeds' \
                        || bad '12 attach e2e: warned render' 'no outside.pdf'
# the no-vault DEFAULT is not a misconfiguration, so it must stay silent
rm -f "$E/outside.pdf"
werr="$(MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$E/l7" "$ROOT/mirrorstone" "$E/outside.md" 2>&1 >/dev/null)"
assert_not_contains "$werr" 'MIRRORSTONE_VAULT_ROOT' \
  '12 attach e2e: no warning when MIRRORSTONE_VAULT_ROOT is unset'
[ -s "$E/outside.pdf" ] && ok '12 attach e2e: unset-root conversion unchanged' \
                        || bad '12 attach e2e: unset-root render' 'no outside.pdf'

# ── e2e: a NON-ASCII vault root ──
# `perl -CSD` decodes STDIN but NOT @ARGV, so the vault-root argument stayed a
# BYTE string while the walked paths were CHAR strings: the in-vault index()
# guard matched nothing and the map came out silently EMPTY under a Korean root
# (the motivating vault is Korean). -CSDA decodes @ARGV too. Behavioral check —
# an empty index leaves the embed doc-relative, which fails the render.
K="$(mktemp -d)"
mkdir -p "$K/볼트/Attachments" "$K/볼트/Sub"
cp "$IMG" "$K/볼트/Attachments/pixel.png"
printf '# K\n\n![[pixel.png]]\n' > "$K/볼트/Sub/note.md"
MIRRORSTONE_VAULT_ROOT="$K/볼트" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$K/l" "$ROOT/mirrorstone" "$K/볼트/Sub/note.md" >/dev/null 2>&1
[ -s "$K/볼트/Sub/note.pdf" ] \
  && ok '12 attach e2e: a non-ASCII vault root still builds the index' \
  || bad '12 attach e2e: non-ASCII vault root' 'no note.pdf — the index came out empty'

# ── e2e: a SYMLINKED vault root ──
# `cd … && pwd` yields the LOGICAL path, so the root handed to find IS the
# symlink — and find does not traverse a symlink operand without -H, so the walk
# emitted nothing. -H follows the OPERAND ONLY: in-vault symlinks are still never
# descended (the escaped.png probe above asserts that property).
S="$(mktemp -d)"
mkdir -p "$S/real/Attachments" "$S/real/Sub"
cp "$IMG" "$S/real/Attachments/pixel.png"
printf '# S\n\n![[pixel.png]]\n' > "$S/real/Sub/note.md"
ln -s "$S/real" "$S/link"
MIRRORSTONE_VAULT_ROOT="$S/link" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$S/l" "$ROOT/mirrorstone" "$S/link/Sub/note.md" >/dev/null 2>&1
[ -s "$S/real/Sub/note.pdf" ] \
  && ok '12 attach e2e: a symlinked vault root still builds the index (find -H)' \
  || bad '12 attach e2e: symlinked vault root' 'no note.pdf — the index came out empty'

# ── lint: embed-unresolved ──
L="$(mktemp -d)"
mkdir -p "$L/vault/Attachments" "$L/vault/Sub"
cp "$IMG" "$L/vault/Attachments/pixel.png"
cp "$IMG" "$L/vault/Sub/beside.png"
cat > "$L/vault/Sub/n.md" <<'ATTLINT'
# N

![[beside.png]]

![[pixel.png]]

![[ghost.png]]

![[Attachments/pixel.png]]

![[somenote]]

![[/Attachments/pixel.png]]

![](ghost.png)

![](beside.png)

![](pixel.png)

![alt](https://example.com/r.png)

![[https://example.com/r.png]]
ATTLINT
out="$("$ROOT/mirrorstone" --lint --json "$L/vault/Sub/n.md")"
assert_contains "$out" '"code":"embed-unresolved"' '12 lint: unresolved image embed warned'
assert_contains "$out" 'the render will fail' '12 lint: message names the consequence'
assert_contains "$out" '"line":5' '12 lint: vault-only embed warns without VAULT_ROOT'
assert_contains "$out" '"line":7' '12 lint: missing embed warns'
assert_not_contains "$out" '"line":3' '12 lint: doc-relative existing embed not flagged'
assert_contains "$out" '"code":"embed-note"' '12 lint: note transclusion still hinted'
assert_contains "$out" '"line":9' '12 lint: a pathed embed warns when no vault root reached lint'
assert_contains "$out" '"line":13' '12 lint: a leading-/ embed warns when the render root is the doc dir'
# v1.4.1 — markdown-syntax images are scanned too (they were invisible to lint
# yet just as FATAL in the render as a wikilink embed)
assert_contains "$out" '"line":15' '12 lint: missing markdown-syntax image warned'
assert_not_contains "$out" '"line":17' '12 lint: resolving markdown-syntax image not flagged'
assert_contains "$out" '"line":19' '12 lint: vault-only markdown-syntax image warned'
# v1.4.1 — remote images: BOTH syntaxes, and neither is a bare-url finding
assert_contains "$out" '"code":"image-remote"' '12 lint: remote image warned'
assert_contains "$out" '"line":21' '12 lint: markdown-syntax remote image warned'
assert_contains "$out" '"line":23' '12 lint: wikilink-syntax remote image warned'
assert_contains "$out" 'typst cannot fetch URLs' '12 lint: image-remote message names the cause'
assert_not_contains "$out" 'bare-url' '12 lint: a url inside [[…]] is not a bare-url finding'
out="$(TMPDIR="$L" MIRRORSTONE_VAULT_ROOT="$L/vault" "$ROOT/mirrorstone" --lint --json "$L/vault/Sub/n.md")"
assert_not_contains "$out" '"line":5' '12 lint: embed resolved via the vault index is not flagged'
assert_contains "$out" '"line":7' '12 lint: a genuinely missing embed still warns under VAULT_ROOT'
# v1.4.1 — a pathed embed now falls back to the vault root, and a leading-/ one
# is root-relative for typst; both resolve, so neither may be warned about
assert_not_contains "$out" '"line":9' '12 lint: a pathed embed resolving vault-relatively is not flagged'
assert_not_contains "$out" '"line":13' '12 lint: a leading-/ embed under VAULT_ROOT is not flagged'
# …but a MARKDOWN-syntax image is not vault-resolved by the render, so one that
# only the index could find is still fatal, and the message must say so
assert_contains "$out" '"line":19' '12 lint: vault-only markdown image still warns under VAULT_ROOT'
assert_contains "$out" 'not resolved vault-wide' '12 lint: message names the markdown-syntax divergence'
n="$(find "$L" -maxdepth 1 -name 'mirrorstone_lmap.*' 2>/dev/null | wc -l | tr -d ' ')"
[ "${n:-1}" -eq 0 ] && ok '12 lint: index temp removed on exit' \
                    || bad '12 lint: index temp leak' "$n mirrorstone_lmap.* left"
# the same vault root must not silence an unresolvable embed OUTSIDE the vault
printf '# X\n\n![[ghost.png]]\n' > "$L/away.md"
out="$(MIRRORSTONE_VAULT_ROOT="$L/vault" "$ROOT/mirrorstone" --lint --json "$L/away.md")"
assert_contains "$out" '"code":"embed-unresolved"' '12 lint: index not applied to a note outside the vault'
# ── v1.4.1: a size pipe ESCAPED for a table cell (`![[x.png\|120]]`) ──
# A `|` inside a pipe-table cell must be written `\|`, and the reader hands the
# backslash on to the TARGET (`pixel.png\`), which used to fail the image-
# extension test — so the one place the escape is mandatory was the one place a
# sized embed degraded to "!" + link garbage. The filter strips a trailing
# backslash before the test now, and the lint strips it too so the two agree.
printf '# T\n\n| a | b |\n|---|---|\n| x | ![[beside.png\\|120]] |\n' > "$L/vault/Sub/tbl.md"
out="$("$ROOT/mirrorstone" --lint --json "$L/vault/Sub/tbl.md")"
assert_not_contains "$out" 'embed-unresolved' '12 lint: table-escaped size pipe resolves (not unresolved)'
assert_not_contains "$out" 'embed-note' '12 lint: table-escaped size pipe is an image, not a transclusion'
printf '# T\n\n| a | b |\n|---|---|\n| x | ![[ghost.png\\|120]] |\n' > "$L/vault/Sub/tbl2.md"
out="$("$ROOT/mirrorstone" --lint --json "$L/vault/Sub/tbl2.md")"
assert_contains "$out" 'embed-unresolved' '12 lint: table-escaped size pipe on a MISSING image warns'
out="$(MIRRORSTONE_VAULT_ROOT="$L/vault" nat_dir "$L/vault/Sub" '| a |
|---|
| ![[beside.png\|120]] |')"
assert_contains "$out" 'Image' '12 attach: table-escaped size pipe is a real Image in the renderer'
assert_contains "$out" '"beside.png"' '12 attach: the trailing backslash is stripped from the src'
assert_contains "$out" '120px' '12 attach: the escaped size pipe still sets the width'

# …and the width reaches the typst SOURCE as a real dimension: pandoc's typst
# writer converts px at 96 dpi, so |120 is `width: 1.25in`. A successful render
# deletes the generated source, so the writer is asked directly.
typ_dir() {  # typ_dir DOCDIR MARKDOWN  → typst source after the filter
  printf '%s' "$2" | pandoc --from="$FROM" --lua-filter="$FILTER" \
    -M mirrorstonefile=T -M mirrorstonedir="$1" -t typst 2>&1
}
out="$(MIRRORSTONE_VAULT_ROOT="$L/vault" typ_dir "$L/vault/Sub" '| a | b |
|---|---|
| x | ![[beside.png\|120]] |')"
assert_contains "$out" 'width: 1.25in' '12 attach: |120 becomes width: 1.25in in the typst source'
assert_contains "$out" 'image("beside.png"' '12 attach: the table cell holds a real #image()'

# …and end to end, through the real CLI, with the file in the vault Attachments/
printf '# T\n\n| a | b |\n|---|---|\n| x | ![[pixel.png\\|120]] |\n' > "$E/vault/Reference/Guides/tbl.md"
MIRRORSTONE_VAULT_ROOT="$E/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$E/l8" "$ROOT/mirrorstone" "$E/vault/Reference/Guides/tbl.md" >/dev/null 2>&1
[ -s "$E/vault/Reference/Guides/tbl.pdf" ] \
  && ok '12 attach e2e: a table cell with an escaped size pipe renders' \
  || bad '12 attach e2e: escaped size pipe' 'no tbl.pdf'
