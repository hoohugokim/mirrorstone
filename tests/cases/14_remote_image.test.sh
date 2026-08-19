# v1.4.1: REMOTE images. typst has no network access, so `#image("https://…")`
# aborted the whole render — and both syntaxes reached it, `![alt](https://…)`
# and `![[https://…]]` (a markdown-syntax one carries no "wikilink" class, so the
# check has to sit ahead of that test). They now degrade to a Link, which keeps
# the URL in the PDF instead of losing the document.

typst_of() {  # typst_of MARKDOWN → typst source after the filter
  printf '%s' "$1" | pandoc --from="$FROM" --lua-filter="$FILTER" \
    -M mirrorstonefile=T -t typst 2>&1
}

out="$(native 'md ![alt text](https://example.com/a.png) here')"
assert_not_contains "$out" 'Image' '14 remote: markdown-syntax remote image is not an Image'
assert_contains "$out" 'Link' '14 remote: markdown-syntax remote image becomes a Link'
assert_contains "$out" 'Str "alt"' '14 remote: alt text becomes the link text'
assert_contains "$out" '"https://example.com/a.png"' '14 remote: the URL is kept as the target'

out="$(native 'wl ![[https://example.com/b.png]] here')"
assert_not_contains "$out" 'Image' '14 remote: wikilink-syntax remote embed is not an Image'
assert_contains "$out" '"https://example.com/b.png"' '14 remote: wikilink remote URL kept as the target'

# no alt text → the URL itself is the link text (a pipe-less ![[url]] embed
# whose display text merely repeats the src counts as "no alt text" too)
out="$(native 'x ![](https://example.com/c.png) y')"
assert_contains "$out" 'Str "https://example.com/c.png"' '14 remote: empty alt falls back to the URL as text'

# a scheme other than http(s) is remote too — nothing typst can read as a file
out="$(native 'x ![a](ftp://h/i.png) y')"
assert_not_contains "$out" 'Image' '14 remote: any URL scheme is treated as remote'

# Obsidian keeps a SIZE in the alt slot, and a size must never surface as the
# visible link text: `![250](url)` has no alt text at all, `![Alt|100](url)` has
# "Alt". (Both spellings are in Obsidian's own reference note.)
out="$(native 'x ![250](https://e.com/a.png) y')"
assert_contains "$out" 'Str "https://e.com/a.png"' '14 remote: a bare size alt falls back to the URL'
assert_not_contains "$out" 'Str "250"' '14 remote: the size is not printed as link text'
out="$(native 'x ![Engelbart|100](https://e.com/a.png) y')"
assert_contains "$out" 'Str "Engelbart"' '14 remote: alt|size keeps only the alt half'
assert_not_contains "$out" 'Engelbart|100' '14 remote: the |size suffix is dropped from the text'
out="$(native 'x ![[https://e.com/a.png|300x200]] y')"
assert_contains "$out" 'Str "https://e.com/a.png"' '14 remote: a wikilink |WxH size falls back to the URL'

# a LOCAL image must be untouched by the remote check
out="$(native 'x ![a](pic.png) y')"
assert_contains "$out" 'Image' '14 remote: a local image is still an Image'

# ── implicit figures ──
# A lone image is wrapped in a Figure whose caption pandoc copied from the alt
# text at READ time. Once the image is a link that wrapper would print
# "Figure N: alt" around something that is not a figure at all — so unwrap it.
out="$(native '![standalone](https://example.com/c.png)')"
assert_not_contains "$out" 'Figure' '14 remote: an implicit figure around a remote image is unwrapped'
assert_contains "$out" 'Link' '14 remote: the unwrapped paragraph holds the link'
out="$(native '![[https://example.com/d.png]]')"
assert_not_contains "$out" 'Figure' '14 remote: a standalone remote EMBED is unwrapped too'
out="$(typst_of '![standalone](https://example.com/c.png)')"
assert_not_contains "$out" 'caption' '14 remote: no caption is resurrected in the typst source'

# nothing anywhere may reach typst as a network #image()
out="$(typst_of 'a ![x](https://e.com/a.png) b ![[https://e.com/b.png]] c

![lone](https://e.com/c.png)

| h |
|---|
| ![t](https://e.com/d.png) |
')"
assert_not_contains "$out" 'image("http' '14 remote: no #image() with a URL is emitted (any position)'
assert_contains "$out" '#link("https://e.com/d.png")' '14 remote: a remote image in a table cell is a link'

# ── e2e: each position produces a PDF (all four used to be FATAL) ──
RD="$(mktemp -d)"
printf '# R\n\nmd ![alt](https://example.com/a.png) and wl ![[https://example.com/b.png]].\n\n![lone](https://example.com/c.png)\n\n| h | i |\n|---|---|\n| ![t](https://example.com/d.png) | y |\n' \
  > "$RD/r.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$RD/l1" "$ROOT/mirrorstone" "$RD/r.md" >/dev/null 2>&1
[ -s "$RD/r.pdf" ] && ok '14 remote e2e: remote images in every position render' \
                   || bad '14 remote e2e: render' 'no r.pdf — a remote image still fatals'
# …and under a vault root, where the target used to be passed through verbatim
mkdir -p "$RD/vault/Sub"; cp "$RD/r.md" "$RD/vault/Sub/r.md"
MIRRORSTONE_VAULT_ROOT="$RD/vault" MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 \
  MIRRORSTONE_QUIET=1 MIRRORSTONE_LOG="$RD/l2" "$ROOT/mirrorstone" "$RD/vault/Sub/r.md" >/dev/null 2>&1
[ -s "$RD/vault/Sub/r.pdf" ] && ok '14 remote e2e: also renders under MIRRORSTONE_VAULT_ROOT' \
                            || bad '14 remote e2e: VAULT_ROOT render' 'no r.pdf'
# The degraded link must be READABLE on paper, not just clickable: an embed with
# no alt text prints the URL itself. (With alt text the alt is what prints — the
# same trade Obsidian's own alt handling makes, and the URL survives as the
# clickable target.)
if command -v pdftotext >/dev/null; then
  txt="$(pdftotext "$RD/r.pdf" - 2>/dev/null)"
  assert_contains "$txt" 'example.com/b.png' '14 remote e2e: an alt-less remote embed prints its URL'
  assert_contains "$txt" 'alt' '14 remote e2e: alt text prints when the author wrote one'
else
  ok '14 remote e2e: URL-in-PDF check (degraded: no pdftotext)'
  ok '14 remote e2e: alt-in-PDF check (degraded: no pdftotext)'
fi

# ── lint: image-remote, both syntaxes ──
printf '# R\n\n![a](https://example.com/a.png)\n\n![[https://example.com/b.png]]\n\n![local](pic.png)\n' > "$RD/lint.md"
out="$("$ROOT/mirrorstone" --lint --json "$RD/lint.md")"
assert_contains "$out" '"code":"image-remote"' '14 remote lint: image-remote reported'
assert_contains "$out" '"line":3' '14 remote lint: markdown syntax flagged'
assert_contains "$out" '"line":5' '14 remote lint: wikilink syntax flagged'
assert_contains "$out" 'renders as a link in the PDF' '14 remote lint: message names the outcome'
assert_not_contains "$out" '"code":"embed-note"' '14 remote lint: a remote embed is not called a transclusion'
assert_not_contains "$out" '"code":"bare-url"' '14 remote lint: the URL is not also a bare-url finding'
n="$(printf '%s\n' "$out" | grep -c '"code":"image-remote"' || true)"
[ "${n:-0}" -eq 2 ] && ok '14 remote lint: exactly one finding per remote image' \
                    || bad '14 remote lint: count' "image-remote count=$n (want 2)"
