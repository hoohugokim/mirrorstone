# `mirrorstone --lint [--json] FILE` (v1.2.0): fence-aware TEXT-level scanner
# reporting constructs whose PDF meaning differs from Obsidian's, with real
# line:col. Textual by design — pandoc's markdown reader has no sourcepos and
# the editor extension needs positions. Advisory: exit 0 even with findings.
D="$(mktemp -d)"
cat > "$D/l.md" <<'LINTDOC'
# Title

paragraph text
## interrupts heading
more text
> interrupts quote

- [ ] fine
- [/] custom state

embed ![[somenote]] here

```mermaid
graph TD
```

```
## not a finding (fenced)
- [/] not a finding
```

odd %% marker
LINTDOC
out="$("$ROOT/mirrorstone" --lint --json "$D/l.md")"; rc=$?
[ "$rc" -eq 0 ] && ok '15 lint: exit 0 with findings (advisory)' || bad '15 lint: exit code' "rc=$rc"
assert_contains "$out" '"code":"heading-interrupt"' '15 lint: heading-interrupt found'
assert_contains "$out" '"line":4' '15 lint: heading-interrupt at line 4'
assert_contains "$out" '"code":"quote-interrupt"' '15 lint: quote-interrupt found'
assert_contains "$out" '"code":"task-state-nonstandard"' '15 lint: [/] state flagged'
assert_contains "$out" '"code":"embed-note"' '15 lint: note transclusion hinted'
assert_contains "$out" '"code":"plugin-block"' '15 lint: mermaid fence hinted'
assert_contains "$out" '"message":"mermaid block renders as a plain code box in the PDF"' '15 lint: plugin-block names mermaid'
assert_contains "$out" '"code":"comment-unpaired"' '15 lint: unpaired %% warned'
assert_not_contains "$out" '"line":18' '15 lint: fenced heading not flagged'
assert_not_contains "$out" '"line":19' '15 lint: fenced task state not flagged'

if printf '%s\n' "$out" | grep -Ev '^\{"line":[0-9]+,"col":[0-9]+,"code":"[a-z-]+","severity":"(warning|hint)","message":".*"\}$' | grep -q .; then
  bad '15 lint: NDJSON shape' 'malformed line in output'
else
  ok '15 lint: NDJSON shape (line/col/code/severity/message)'
fi

out="$("$ROOT/mirrorstone" --lint "$D/l.md")"
assert_contains "$out" 'l.md:4:' '15 lint: human format is file:line:col'

printf '# T\n\nclean body\n' > "$D/clean.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/clean.md")"
[ -z "$out" ] && ok '15 lint: clean file yields no findings' || bad '15 lint: clean file' "$out"

# regressions from the v1.2.0 adversarial review (F8/F9): stripped frontmatter
# is skipped (its urls/--- lines are never rendered), and a setext underline
# closes the paragraph above it.
cat > "$D/fm.md" <<'LINTFM'
---
title: Test
source: https://example.com/a
---
# First heading

Setext Title
============
> quoted after a setext heading is fine
LINTFM
out="$("$ROOT/mirrorstone" --lint --json "$D/fm.md")"
assert_not_contains "$out" 'heading-interrupt' '15 lint: heading after stripped frontmatter not flagged'
assert_not_contains "$out" 'bare-url' '15 lint: frontmatter URL not flagged'
assert_not_contains "$out" 'quote-interrupt' '15 lint: setext underline closes the paragraph'

# ── v1.4.1: text the PDF never sees must not be scanned ──
# (a) inline %%comments%% are Obsidian-hidden AND stripped by the Lua filter, so
# every finding inside one was a phantom. Blanked exactly like a code span.
cat > "$D/cmt.md" <<'LINTCMT'
# C

body %%TODO ![[ghost.png]] and <br> and https://example.com/x%% tail

real <br> here
LINTCMT
out="$("$ROOT/mirrorstone" --lint --json "$D/cmt.md")"
assert_not_contains "$out" 'embed-unresolved' '15 lint: an embed inside %%…%% is not scanned'
assert_not_contains "$out" 'bare-url' '15 lint: a url inside %%…%% is not scanned'
assert_not_contains "$out" '"line":3' '15 lint: nothing inside a comment span is reported'
assert_contains "$out" '"line":5' '15 lint: raw HTML outside the comment is still reported'
assert_not_contains "$out" 'comment-unpaired' '15 lint: a paired comment span is not read as unpaired'
# an UNPAIRED %% still warns — blanking removes pairs, never lone markers
printf '# C\n\nbody %%%% dangling\n' > "$D/cmt2.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/cmt2.md")"
assert_contains "$out" 'comment-unpaired' '15 lint: an unpaired %% still warns after blanking'

# (b) 4-space indented code blocks. Only FENCES were skipped, so an `![[…]]`
# written as a code sample inside an indented block produced a phantom finding.
# Best-effort by design (see the lint comment): the line must be >=4 spaces deep,
# follow a blank line or more indented code, and no list may be open.
cat > "$D/ind.md" <<'LINTIND'
# I

Sample:

    ![[ghost.png]]
    - [/] not a task
    <br> not raw html

- list item
    ![[ghost.png]] renders here
LINTIND
out="$("$ROOT/mirrorstone" --lint --json "$D/ind.md")"
assert_not_contains "$out" '"line":5' '15 lint: an embed inside indented code is not scanned'
assert_not_contains "$out" '"line":6' '15 lint: a task state inside indented code is not scanned'
assert_not_contains "$out" '"line":7' '15 lint: raw HTML inside indented code is not scanned'
assert_contains "$out" '"line":10' '15 lint: an indented LIST continuation is still scanned (it renders)'

# ── v1.4.1 fix round ──
# (c) a FOOTNOTE DEFINITION is continued by indented lines exactly as a list item
# is, and those continuation lines really do render — so the indented-code
# heuristic must not claim them. It did, and an unresolvable embed inside a
# footnote continuation silently lost the warning v1.4.0 gave it while the render
# still died on the missing file.
cat > "$D/fn.md" <<'LINTFN'
# F

Text with a note[^1]

[^1]: The note begins here.

    ![[ghost.png]] continues the footnote.

    Ordinary continuation prose, nothing to report.
LINTFN
out="$("$ROOT/mirrorstone" --lint --json "$D/fn.md")"
assert_contains "$out" '"line":7' '15 lint: an embed in a footnote continuation IS scanned (it renders)'
assert_contains "$out" 'embed-unresolved' '15 lint: the footnote-continuation embed is warned about'
assert_not_contains "$out" '"line":9' '15 lint: ordinary footnote continuation prose yields no finding'
# and an indented code block AFTER a footnote definition still closes on the
# blank-line-then-unindented rule, so the heuristic is not simply disabled
cat > "$D/fn2.md" <<'LINTFN2'
# F

Note[^a]

[^a]: body

Sample:

    ![[ghost.png]]
LINTFN2
out="$("$ROOT/mirrorstone" --lint --json "$D/fn2.md")"
assert_not_contains "$out" '"line":9' '15 lint: indented code after a closed footnote is still skipped'

# markdown-image destination handling. All four were reviewer-confirmed:
# (a) `%20` is decoded by pandoc before typst ever sees it, so lint must decode
#     too — `my%20pic.png` with "my pic.png" on disk was a false positive;
# (b) a data: URI is inlined as typst bytes(...), never looked up on disk;
# (c) the destination may hold a BALANCED paren pair (`Shot(1).png`), which the
#     old [^)]* capture truncated to "Shot(1";
# (d) a leading-`/` target with a `..` component cannot render (typst sandbox),
#     yet the leading-/ branch skipped the containment test its sibling has.
MI="$(mktemp -d)"
cp "$HERE/fixtures/pixel.png" "$MI/my pic.png"
cp "$HERE/fixtures/pixel.png" "$MI/Shot(1).png"
cat > "$MI/img.md" <<'LINTIMG'
# M

![c](my%20pic.png)

![d](my pic.png)

![a](Shot(1).png)

![b](Ghost(1).png)

![e](data:image/png;base64,iVBORw0KGgo=)

![f](ghost.png)
LINTIMG
out="$("$ROOT/mirrorstone" --lint --json "$MI/img.md")"
assert_not_contains "$out" '"line":3'  '15 lint: a %20-escaped destination that exists on disk is not warned about'
assert_not_contains "$out" '"line":5'  '15 lint: a space-bearing destination stays silent'
assert_not_contains "$out" '"line":7'  '15 lint: a balanced-paren destination that exists is not warned about'
assert_contains     "$out" '"line":9'  '15 lint: a MISSING balanced-paren destination is warned about'
assert_not_contains "$out" '"line":11' '15 lint: a data: URI is never treated as a file'
assert_contains     "$out" '"line":13' '15 lint: a plainly missing markdown image is still warned about'

mkdir -p "$MI/vault/notes"
cp "$HERE/fixtures/pixel.png" "$MI/outside.png"
printf '# O\n\n![[/../outside.png]]\n\n![[/inside.png]]\n' > "$MI/vault/notes/o.md"
cp "$HERE/fixtures/pixel.png" "$MI/vault/inside.png"
out="$(MIRRORSTONE_VAULT_ROOT="$MI/vault" "$ROOT/mirrorstone" --lint --json "$MI/vault/notes/o.md")"
assert_contains     "$out" '"line":3' '15 lint: a leading-/ target with .. is warned about (the render dies on it)'
assert_not_contains "$out" '"line":5' '15 lint: a contained leading-/ target that exists stays silent'
