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
