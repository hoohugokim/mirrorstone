# v1.4.2 — the frontmatter CLASS fix. Two changes, one class: PANDOC_FROM gains
# -yaml_metadata_block (pandoc's YAML reader leaves the pipeline entirely) and
# the pre-pandoc anchor widens from (?=\S) to (?= *\S) in BOTH mirrored sites.
#
# Before this, frontmatter had TWO consumers and neither was authoritative: the
# pre-pandoc pass stripped colon-bearing anchored blocks, and pandoc's YAML
# reader then ate whatever was left — turning a valid-YAML leftover into a
# printed document TITLE and killing the render outright on an invalid one
# ("Error parsing YAML metadata", pandoc exit 64). Now the pre-pandoc pass is
# the only frontmatter authority: what it strips is hidden, what it keeps
# renders as ordinary Markdown, and nothing about a leading `---` block can
# fail an export.
#
# The anchor is SPACES-ONLY on purpose, matching Obsidian measured on the same
# shapes (2026-08-22): a SPACE-indented first inner line is parsed as Properties
# and hidden, a TAB-indented one is shown as body text (YAML accepts spaces as
# indentation, never tabs).
D="$(mktemp -d)"

# ── reader level: the YAML reader is gone ──
out="$(native '---
title: x
---

body')"
assert_not_contains "$out" 'Error parsing YAML' '17 frontmatter: reader no longer parses YAML metadata'
assert_not_contains "$out" '"title"'            '17 frontmatter: no title metadata reaches the template'
# the F10 repro: a tab-indented line followed by a mapping line. This is the
# exact shape that gave pandoc "mapping values are not allowed in this context".
out="$(native '---
	a
b: c
---
body')"
assert_not_contains "$out" 'Error parsing YAML' '17 frontmatter: F10 tab shape no longer a reader error'
assert_contains     "$out" 'Str "body"'         '17 frontmatter: F10 body survives'
# the F6 repro: one blank line above an otherwise perfect block.
out="$(native '
---
foo
bar: x
---
body')"
assert_not_contains "$out" 'Error parsing YAML' '17 frontmatter: F6 blank-line-above shape no longer a reader error'

# ── pre-pandoc level: what the widened anchor strips, and what it keeps ──
printf -- '---\n key: space indented\n---\n\nbody\n' > "$D/sp.md"
out="$("$ROOT/mirrorstone" --prepass "$D/sp.md")"
assert_not_contains "$out" 'space indented' '17 frontmatter: SPACE-indented block is stripped (Obsidian hides it)'
assert_contains     "$out" 'body'           '17 frontmatter: body survives the strip'
printf -- '---\n  key: two spaces\n  more: y\n---\n\nbody\n' > "$D/sp2.md"
out="$("$ROOT/mirrorstone" --prepass "$D/sp2.md")"
assert_not_contains "$out" 'two spaces' '17 frontmatter: two-space-indented block is stripped'
printf -- '---\n\tkey: tab indented\n---\n\nbody\n' > "$D/tab.md"
out="$("$ROOT/mirrorstone" --prepass "$D/tab.md")"
assert_contains "$out" 'tab indented' '17 frontmatter: TAB-indented block is KEPT (Obsidian shows it)'
printf -- '---\nkey: plain\n---\n\nbody\n' > "$D/plain.md"
out="$("$ROOT/mirrorstone" --prepass "$D/plain.md")"
assert_not_contains "$out" 'key: plain' '17 frontmatter: ordinary frontmatter still stripped'
printf '\n---\nkey: value\n---\n\nbody\n' > "$D/blank.md"
out="$("$ROOT/mirrorstone" --prepass "$D/blank.md")"
assert_contains "$out" 'key: value' '17 frontmatter: blank line above disqualifies the block (kept)'

# ── THE TERMINATOR. Obsidian ends frontmatter at "the next line that is exactly
#    ---", so a note whose last byte is that closing --- has a valid terminator
#    and a closing line with trailing whitespace does not. The strip follows both
#    halves of that rule: `\r?(?:\n|\z)` for end-of-file, and deliberately no
#    `[ \t]*`. Without the first half, v1.4.2 would have started SHOWING a block
#    v1.4.1 hid — a new divergence, not a moved one. ──
printf -- '---\ntags: a\n---' > "$D/nonl.md"          # closer is the last byte
out="$("$ROOT/mirrorstone" --prepass "$D/nonl.md")"
assert_not_contains "$out" 'tags: a' '17 frontmatter: a closing --- at end-of-file terminates (block stripped)'
out="$("$ROOT/mirrorstone" --lint --json "$D/nonl.md")"
assert_not_contains "$out" 'frontmatter-kept' '17 frontmatter: and it is real frontmatter, so no hint'
# a bare URL rather than a ghost embed: this fixture is rendered below too, and
# an unresolvable embed would fail that render for an unrelated reason.
printf -- '---\ntags: a\n---\nbody https://example.com here\n' > "$D/nonl2.md"
out="$("$ROOT/mirrorstone" --prepass "$D/nonl2.md")"
assert_contains "$out" 'body' '17 frontmatter: the end-of-file terminator did not eat the body of a normal note'
out="$("$ROOT/mirrorstone" --lint --json "$D/nonl2.md")"
assert_contains "$out" '"line":4,"col":6,"code":"bare-url"' '17 frontmatter: and that body line is still SCANNED, at its real line'

# ── LINE ACCOUNTING. Skipping the stripped block is arithmetic on the matched
#    text, and it is the kind of arithmetic that fails silently: one line too
#    many and the first body line after the closing `---` is never scanned, so
#    every finding on it disappears with no error anywhere. That is the most
#    ordinary note shape in a real vault (`---`/`tags: x`/`---`/content), and a
#    blank line after the closer masks it completely — which is exactly how it
#    slipped through a green suite once. Assert the LINE NUMBERS, not presence. ──
printf -- '---\ntags: a\n---\n![[ghost.png]]\n' > "$D/la1.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la1.md")"
assert_contains "$out" '"line":4,"col":1,"code":"embed-unresolved"' '17 frontmatter: the line directly after the closing --- is scanned'
printf -- '---\r\ntags: a\r\n---\r\n![[ghost.png]]\r\n' > "$D/la2.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la2.md")"
assert_contains "$out" '"line":4,"col":1,"code":"embed-unresolved"' '17 frontmatter: same for the CRLF spelling of that note'
printf -- '---\ntags: a\n---\n![[g1.png]]\n![[g2.png]]\n' > "$D/la3.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la3.md")"
assert_contains "$out" '"line":4,"col":1,"code":"embed-unresolved"' '17 frontmatter: two-embed variant reports the first at line 4'
assert_contains "$out" '"line":5,"col":1,"code":"embed-unresolved"' '17 frontmatter: two-embed variant reports the second at line 5'
printf -- '---\ntags: a\n---\n- [/] custom\n' > "$D/la4.md"
assert_contains "$("$ROOT/mirrorstone" --lint --json "$D/la4.md")" '"line":4' '17 frontmatter: a non-embed rule on that line fires too'
printf -- '---\ntags: a\n---\nhttps://example.com bare\n' > "$D/la5.md"
assert_contains "$("$ROOT/mirrorstone" --lint --json "$D/la5.md")" '"line":4' '17 frontmatter: and so does a hint-severity rule'
# the count must be EXACT, not merely large enough: a URL inside the frontmatter
# and another in the body must yield exactly ONE finding, on the body line.
printf -- '---\nurl: https://in-frontmatter.example\n---\nsee https://in-body.example here\n' > "$D/la6.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la6.md")"
assert_contains "$out" '"line":4' '17 frontmatter: the body URL is reported'
[ "$(printf '%s\n' "$out" | grep -c 'bare-url')" -eq 1 ] \
  && ok '17 frontmatter: exactly one bare-url — the block is skipped, the body is not' \
  || bad '17 frontmatter: exact skip width' "$out"
# and with the closer at end-of-file there is no body, so nothing may be scanned
# — in particular the block and the closing --- must not be re-read as content.
printf -- '---\nurl: https://in-frontmatter.example\n---' > "$D/la7.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la7.md")"
[ -z "$out" ] && ok '17 frontmatter: an end-of-file block is fully skipped (no ghost scan of the closer)' \
  || bad '17 frontmatter: EOF block skipped' "$out"
printf -- '---\nurl: https://in-frontmatter.example\n---\n' > "$D/la8.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/la8.md")"
[ -z "$out" ] && ok '17 frontmatter: same when the closer carries its newline' || bad '17 frontmatter: closer+newline skipped' "$out"
printf -- '---   \ntags: a\n---\n\nbody\n' > "$D/openws.md"
out="$("$ROOT/mirrorstone" --prepass "$D/openws.md")"
assert_contains "$out" 'tags: a' '17 frontmatter: an opener with trailing whitespace is not exactly --- (kept)'
printf -- '---\ntags: a\n---   \n\nbody\n' > "$D/closews.md"
out="$("$ROOT/mirrorstone" --prepass "$D/closews.md")"
assert_contains "$out" 'tags: a' '17 frontmatter: a closer with trailing whitespace is not exactly --- (kept)'
for w in nonl nonl2 openws closews; do
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
    MIRRORSTONE_LOG="$D/log-$w" "$ROOT/mirrorstone" "$D/$w.md" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] && ok "17 frontmatter: $w renders" || bad "17 frontmatter: $w renders" "rc=$rc, see $D/log-$w"
done

# ── the three shapes the class fix RESCUES from a hard render fatal ──
printf -- '---\n\ta\nb: c\n---\nbody\n'            > "$D/r1.md"   # F10
printf '\n---\nfoo\nbar: x\n---\nbody\n'           > "$D/r2.md"   # F6
printf -- '---\n%%%%comment%%%%\n---\n\nbody\n'    > "$D/r3.md"   # %% inside the block
for r in r1 r2 r3; do
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
    MIRRORSTONE_LOG="$D/log-$r" "$ROOT/mirrorstone" "$D/$r.md" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] && [ -s "$D/$r.pdf" ] && ok "17 frontmatter: $r renders (was a pandoc YAML fatal)" \
    || bad "17 frontmatter: $r renders" "rc=$rc, see $D/log-$r"
done

# ── the lint hint, re-derived. It used to end "it renders as a rule plus text",
#    an affirmative prediction of a render that FAILED. Each branch below is
#    derived from what the kept block does plus Obsidian measured on it. ──
out="$("$ROOT/mirrorstone" --lint --json "$D/tab.md")"
assert_contains "$out" '"code":"frontmatter-kept"'    '17 frontmatter: tab shape hinted'
assert_contains "$out" 'a tab is not YAML indentation' '17 frontmatter: tab hint names the real reason'
assert_contains "$out" 'Obsidian shows it too'         '17 frontmatter: tab hint says we match Obsidian'
out="$("$ROOT/mirrorstone" --lint --json "$D/blank.md")"
assert_contains "$out" 'blank line above'  '17 frontmatter: F6 hint names the blank line'
assert_contains "$out" '"line":2'          '17 frontmatter: F6 hint points at the --- line, not line 1'
printf -- '---\n---\n\nbody\n' > "$D/empty.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/empty.md")"
assert_contains "$out" 'hidden by Obsidian but kept by the PDF' '17 frontmatter: the empty block declares the divergence'
printf -- '---\nnocolon\n---\n\nbody\n' > "$D/nocolon.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/nocolon.md")"
assert_contains "$out" 'holds no colon' '17 frontmatter: colon-free block hinted'
out="$("$ROOT/mirrorstone" --lint --json "$D/plain.md")"
assert_not_contains "$out" 'frontmatter-kept' '17 frontmatter: stripped frontmatter yields no hint'
out="$("$ROOT/mirrorstone" --lint --json "$D/sp.md")"
assert_not_contains "$out" 'frontmatter-kept' '17 frontmatter: space-indented block is stripped, so no hint'
# EVERY hint must name the disqualifier that actually applies to ITS shape. One
# shared message used to say "the block must close with a --- line" — an
# affirmatively wrong reason for a block that does close with one, and for the
# whitespace-opener shape it never even detected.
out="$("$ROOT/mirrorstone" --lint --json "$D/openws.md")"
assert_contains "$out" 'the opening line is not exactly ---' '17 frontmatter: whitespace opener gets its own reason'
assert_contains "$out" 'Obsidian behavior unverified'        '17 frontmatter: and says the Obsidian side is unverified'
out="$("$ROOT/mirrorstone" --lint --json "$D/closews.md")"
assert_contains "$out" 'no line that is exactly --- closes this block' '17 frontmatter: whitespace closer gets its own reason'
printf -- '---\ntags: a\n\nbody\n' > "$D/noclose.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/noclose.md")"
assert_contains "$out" 'no line that is exactly --- closes this block' '17 frontmatter: an unclosed block gets the closer reason'
printf -- '---\n\ntags: a\n---\n\nbody\n' > "$D/blankafter.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/blankafter.md")"
assert_contains "$out" 'followed DIRECTLY by content' '17 frontmatter: a blank line after the opener gets its own reason'
# and no hint may claim the wrong disqualifier, or predict a rendering (F10's lie)
for f in tab blank empty nocolon openws closews blankafter; do
  out="$("$ROOT/mirrorstone" --lint --json "$D/$f.md")"
  assert_not_contains "$out" 'a rule plus text' "17 frontmatter: $f hint no longer predicts 'a rule plus text'"
done
for f in tab empty blankafter; do
  assert_not_contains "$("$ROOT/mirrorstone" --lint --json "$D/$f.md")" 'must close with a --- line' \
    "17 frontmatter: $f hint does not blame the closer"
done

# THE ONE DECLARED OUTPUT CHANGE (ratified 2026-08-22, item 12a): an empty
# colon-free block is hidden by Obsidian and kept by the export, where pandoc
# reads the `---`/`---` pair as a setext heading. Asserted so it can never
# change silently, in either direction.
out="$(native '---
---

body')"
assert_contains "$out" 'Header 2' '17 frontmatter: DECLARED — empty --- block becomes a heading'
rm -f "$D"/*.pdf; rm -rf "$D"
