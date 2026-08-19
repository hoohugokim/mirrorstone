# v1.4.1: same-note anchors `[[#heading]]`. Under MIRRORSTONE_VAULT_ROOT the raw
# anchor used to be handed to pandoc as the link target, and pandoc's typst
# writer reads a leading-`#` target as a LABEL REFERENCE — while a heading
# carries pandoc's SLUG identifier (`## Real Heading` → `<real-heading>`). The
# reference could therefore never match and typst aborted the WHOLE render with
# "label does not exist in the document": one `[[#heading]]` cost you the PDF.
# Now a doc-level pass records each heading's own identifier (never a
# reimplementation of pandoc's slug rules) and a case-insensitive text match
# rewrites the target to `#<identifier>`; anything unmatched degrades to the
# styled dead-link form, which cannot fatal.

# typst SOURCE, not native: the whole bug lives in what the writer emits.
typst_of() {  # typst_of MARKDOWN → typst source after the filter
  printf '%s' "$1" | pandoc --from="$FROM" --lua-filter="$FILTER" \
    -M mirrorstonefile=T -t typst 2>&1
}

ANCHORDOC='# Doc

## Real Heading

Jump [[#Real Heading]] and [[#real heading]] and [[#Real Heading|see it]].

Miss [[#nowhere]] here.

## has space here

Go [[#has space here]] and [[###has space here]] now.

## 한글 제목

Korean [[#한글 제목]] anchor.
'

out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of "$ANCHORDOC")"
assert_contains "$out" '#link(<real-heading>)[Real Heading]' \
  '13 anchor: a matching anchor becomes a working label reference'
assert_contains "$out" '#link(<real-heading>)[real heading]' \
  '13 anchor: matching is case-insensitive (as in Obsidian)'
assert_contains "$out" '#link(<real-heading>)[see it]' \
  '13 anchor: |display text is kept and the target still resolves'
assert_contains "$out" '#link(".")[nowhere]' \
  '13 anchor: an anchor matching no heading degrades to the dead-link form'
assert_contains "$out" '#link(<has-space-here>)[has space here]' \
  '13 anchor: spaces in the heading text resolve through the slug'
assert_contains "$out" '#link(<한글-제목>)[한글 제목]' \
  '13 anchor: a Korean heading resolves (its identifier is a valid typst label)'
# `[[###deep]]` is Obsidian nested-heading-path syntax; the FINAL segment wins
assert_contains "$out" '#link(<has-space-here>)[has space here] now' \
  '13 anchor: a multi-# anchor matches on its final segment'
# THE fatal shape: a label(...) reference built from raw anchor text
assert_not_contains "$out" 'label(' \
  '13 anchor: no raw label() reference is ever emitted'

# without a vault root every target was already neutralized, and an anchor is
# purely intra-document (no path, no filesystem), so it resolves there too
out="$(typst_of "$ANCHORDOC")"
assert_contains "$out" '#link(<real-heading>)[Real Heading]' \
  '13 anchor: resolution does not depend on MIRRORSTONE_VAULT_ROOT'

# `[[note#heading]]` is NOT an anchor-only target: it keeps its string URL, which
# the writer never reads as a label, so it was never part of the failure.
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

## H

see [[note#H]] there
')"
assert_contains "$out" '"note#H"' '13 anchor: [[note#heading]] stays a plain string URL'

# a repeated heading text: pandoc disambiguates the later ones (-1, -2, …) and
# Obsidian links to the FIRST, so the first identifier is the one recorded
out="$(native '# D

## Twice

a

## Twice

b

link [[#Twice]] here
')"
assert_contains "$out" '"#twice"' '13 anchor: a repeated heading resolves to the first occurrence'
assert_not_contains "$out" '"#twice-1"' '13 anchor: the disambiguated later heading is not chosen'

# an anchor EMBED (`![[#heading]]`) degrades to the "!" + link form, and that
# link took the same fatal path before — assert it is neutralized as well
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

## Real Heading

x ![[#Real Heading]] y
')"
assert_contains "$out" '!#link(<real-heading>)' '13 anchor: an anchor EMBED also resolves instead of fataling'
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

x ![[#gone]] y
')"
assert_contains "$out" '!#link(".")' '13 anchor: an unmatched anchor embed degrades to the dead link'

# ── e2e: the motivating failure. Both shapes must produce a PDF. ──
AN="$(mktemp -d)"
mkdir -p "$AN/vault/Reference"
printf '# Note\n\n## Real Heading\n\nbody\n\nJump [[#Real Heading]] and miss [[#nowhere]] and [[#Real Heading|alias]].\n' \
  > "$AN/vault/Reference/anc.md"
MIRRORSTONE_VAULT_ROOT="$AN/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$AN/l1" "$ROOT/mirrorstone" "$AN/vault/Reference/anc.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/anc.pdf" ] \
  && ok '13 anchor e2e: a note with same-note anchors renders under VAULT_ROOT' \
  || bad '13 anchor e2e: VAULT_ROOT render' 'no anc.pdf — the label reference still fatals'
# the same note without the vault root (the path that never fataled) still works
rm -f "$AN/vault/Reference/anc.pdf"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$AN/l2" "$ROOT/mirrorstone" "$AN/vault/Reference/anc.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/anc.pdf" ] \
  && ok '13 anchor e2e: the same note renders without a vault root' \
  || bad '13 anchor e2e: no-vault render' 'no anc.pdf'
# a Korean heading anchor, end to end (identifier → typst label round trip)
printf '# K\n\n## 한글 제목\n\n본문\n\n[[#한글 제목]] 참고\n' > "$AN/vault/Reference/k.md"
MIRRORSTONE_VAULT_ROOT="$AN/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$AN/l3" "$ROOT/mirrorstone" "$AN/vault/Reference/k.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/k.pdf" ] \
  && ok '13 anchor e2e: a Korean same-note anchor renders' \
  || bad '13 anchor e2e: Korean anchor' 'no k.pdf'

# ── v1.4.1 fix round: PLAIN markdown intra-doc links `[text](#anchor)` ──
# The [[#…]] rewrite above covers WIKILINKS only. A markdown-syntax `#`-link
# carries no "wikilink" class, so its raw fragment used to sail straight through
# to the writer, which emits `#link(<frag>)` — or `#link(label("has space"))`
# once the fragment is not a bare identifier — and typst aborts the whole
# document when no such label exists. A GitHub-style numbered table of contents
# is the guaranteed-fatal case: pandoc strips the leading digit run, so
# `## 1. Optimizer` becomes `<optimizer>` while every such TOC points at
# `#1-optimizer`. Now the fragment is matched against the identifiers the
# document really emits (exactly — this form is an identifier reference, not
# heading text) and a miss degrades to the dead link.
MDANCHOR='# Doc

## Real Heading

## 1. Optimizer

::: {#mydiv}
divided
:::

A [spanned]{#myspan} word.

good [t](#real-heading) and [z](#optimizer)

toc [u](#1-optimizer) here

miss [v](#no-such) here

space [w](#Has Space) here

div [x](#mydiv) span [y](#myspan)
'
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of "$MDANCHOR")"
assert_contains "$out" '#link(<real-heading>)[t]' \
  '13 md-anchor: a fragment matching a real identifier stays a working link'
assert_contains "$out" '#link(<optimizer>)[z]' \
  '13 md-anchor: the identifier pandoc actually assigned resolves'
assert_contains "$out" '#link(".")[u]' \
  '13 md-anchor: a numbered-TOC slug degrades (pandoc strips the leading digits)'
assert_contains "$out" '#link(".")[v]' \
  '13 md-anchor: a fragment matching nothing degrades to the dead link'
assert_contains "$out" '#link(".")[w]' \
  '13 md-anchor: the label("…") shape from a spaced fragment degrades too'
assert_not_contains "$out" 'label(' \
  '13 md-anchor: no raw label() reference survives'
assert_contains "$out" '#link(<mydiv>)[x]' \
  '13 md-anchor: a Div id IS a typst label, so that anchor is kept'
assert_contains "$out" '#link(<myspan>)[y]' \
  '13 md-anchor: a Span id is kept as well'
# `[t](#a%20b)` reaches the filter percent-ENCODED while `[t](#한글-제목)` reaches
# it raw, and the writer decodes on the way out — so both spellings must match.
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

## 한글 제목

raw [k](#한글-제목) and encoded [e](#%ED%95%9C%EA%B8%80-%EC%A0%9C%EB%AA%A9)
')"
assert_contains "$out" '#link(<한글-제목>)[k]' \
  '13 md-anchor: a raw UTF-8 fragment matches its identifier'
assert_contains "$out" '#link(<한글-제목>)[e]' \
  '13 md-anchor: a percent-encoded fragment is decoded before matching'
# the typst writer DROPS a CodeBlock identifier, so recording one would "keep" a
# target that still fatals — the id whitelist must not include it
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

``` {#mycode}
q
```

see [q](#mycode)
')"
assert_contains "$out" '#link(".")[q]' \
  '13 md-anchor: a CodeBlock id is no typst label, so the anchor degrades'
# every other destination must be untouched — the guard is fragment-only
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

[a](http://example.com) [b](other.md) [c](sub/other.md#frag)
')"
assert_contains "$out" '#link("http://example.com")[a]' '13 md-anchor: an external link is untouched'
assert_contains "$out" '#link("other.md")[b]' '13 md-anchor: a relative link is untouched'
assert_contains "$out" '#link("sub/other.md#frag")[c]' '13 md-anchor: a path+fragment link is untouched'

# ── v1.4.1 fix round: a wikilink in a PIPE-TABLE cell must escape its `|`, and
# the reader leaves that backslash ON THE TARGET (`[[#Real Heading\|see]]` →
# `#Real Heading\`) — so the anchor matched no heading and a note link named a
# path that cannot exist. The strip now sits in link_target, which is the one
# place anchors, note links and degraded embeds all pass through.
out="$(MIRRORSTONE_VAULT_ROOT=/tmp typst_of '# D

## Real Heading

| a | b |
|---|---|
| [[#Real Heading\|see]] | [[Some Note\|disp]] |

plain [[#Real Heading|see2]] and [[Some Note|disp2]]
')"
assert_contains "$out" '#link(<real-heading>)[see]' \
  '13 tablepipe: an anchor in a table cell resolves despite the escaped pipe'
assert_contains "$out" '#link("Some Note")[disp]' \
  '13 tablepipe: a note link in a table cell keeps a clean target'
assert_contains "$out" '#link(<real-heading>)[see2]' \
  '13 tablepipe: parity — the unescaped spelling resolves the same way'
assert_contains "$out" '#link("Some Note")[disp2]' \
  '13 tablepipe: parity — the unescaped note link has the same target'
# pre-fix the note link emitted `#link("Some Note\\")` — the writer escapes the
# stray backslash, so THAT is the shape to forbid
assert_not_contains "$out" 'Note\\' \
  '13 tablepipe: no trailing backslash reaches the renderer'

# ── e2e: the fix-round failure. Both root modes must produce a PDF. ──
printf '# Note\n\n## Real Heading\n\n## 1. Optimizer\n\nbody\n\ngood [text1](#real-heading) and bad [text2](#no-such-label) here\n\ntoc [text3](#1-optimizer) too\n' \
  > "$AN/vault/Reference/mdanc.md"
MIRRORSTONE_VAULT_ROOT="$AN/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$AN/l4" "$ROOT/mirrorstone" "$AN/vault/Reference/mdanc.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/mdanc.pdf" ] \
  && ok '13 md-anchor e2e: a note with markdown #-links renders under VAULT_ROOT' \
  || bad '13 md-anchor e2e: VAULT_ROOT render' 'no mdanc.pdf — the label reference still fatals'
rm -f "$AN/vault/Reference/mdanc.pdf"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$AN/l5" "$ROOT/mirrorstone" "$AN/vault/Reference/mdanc.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/mdanc.pdf" ] \
  && ok '13 md-anchor e2e: the same note renders without a vault root' \
  || bad '13 md-anchor e2e: no-vault render' 'no mdanc.pdf'
# and the table-cell spellings, end to end
printf '# T\n\n## Real Heading\n\n| a | b |\n|---|---|\n| [[#Real Heading\\|see]] | [[Some Note\\|disp]] |\n' \
  > "$AN/vault/Reference/tbl.md"
MIRRORSTONE_VAULT_ROOT="$AN/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$AN/l6" "$ROOT/mirrorstone" "$AN/vault/Reference/tbl.md" >/dev/null 2>&1
[ -s "$AN/vault/Reference/tbl.pdf" ] \
  && ok '13 tablepipe e2e: table-cell anchor + note link render under VAULT_ROOT' \
  || bad '13 tablepipe e2e: VAULT_ROOT render' 'no tbl.pdf'
