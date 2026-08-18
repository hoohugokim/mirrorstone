# v1.3.0 — `--lint` math-macro rules. pandoc's texmath reader fails on several
# KaTeX/MathJax extensions that Obsidian renders happily; the PDF then shows the
# RAW TeX (or, for \color, silently loses the color). All four are verified
# against pandoc 3.10.2's typst writer:
#   \ce{…} / \pu{…}          → "Could not convert TeX math", emitted as literal text
#   \substack{a \\ b}        → the rows collapse into the sub/superscript group
#   \htmlClass/\htmlId/\href → emitted as literal text
#   \color{red}              → parses, but the color is dropped from the output
# Span detection is a pragmatic single-line regex over the code-span-blanked
# line, so a $$…$$ display block SPANNING lines is a known miss (asserted below
# so the limitation is visible rather than accidental).
D="$(mktemp -d)"
cat > "$D/m.md" <<'MATHDOC'
# Math lint

Water is $\ce{H2O}$ here.

Energy $\pu{123 kJ}$ there.

Sum $\sum_{\substack{0<i<m \\ 0<j<n}} P$ over pairs.

Link $\href{page.example}{doc}$ inline.

Tagged $\htmlClass{big}{x}$ and $\htmlId{eq1}{y}$.

Colored $\color{red} x$ here.

Clean $E=mc^2$ and $\mathbb{E}[Y(1)-Y(0)]$ and $$\begin{aligned} a &= b \end{aligned}$$ and $\begin{cases} 1 \\ 2 \end{cases}$.

Code span `\ce{H2O}` and `$\substack{a}$` are not math.

```tex
$\ce{H2O}$ inside a fence
\color{red}
```
MATHDOC
out="$("$ROOT/mirrorstone" --lint --json "$D/m.md")"; rc=$?
[ "$rc" -eq 0 ] && ok '16 lint-math: exit 0 with findings (advisory)' || bad '16 lint-math: exit code' "rc=$rc"

assert_contains "$out" '"code":"math-mhchem"'   '16 lint-math: \ce{} flagged'
assert_contains "$out" '"code":"math-substack"' '16 lint-math: \substack flagged'
assert_contains "$out" '"code":"math-html"'     '16 lint-math: \href/\html* flagged'
assert_contains "$out" '"code":"math-color"'    '16 lint-math: \color flagged'
assert_contains "$out" 'mhchem is not supported' '16 lint-math: mhchem message names the cause'
assert_contains "$out" 'color is silently dropped in the PDF' '16 lint-math: color message names the cause'

# line positions (1-based; the doc has no frontmatter so no offset applies)
lint_line_has() {  # lint_line_has LINE CODE LABEL
  if printf '%s\n' "$out" | grep -q "\"line\":$1,.*\"code\":\"$2\""; then ok "$3"; else bad "$3" "no $2 on line $1"; fi
}
lint_line_has 3  math-mhchem   '16 lint-math: \ce at line 3'
lint_line_has 5  math-mhchem   '16 lint-math: \pu at line 5'
lint_line_has 7  math-substack '16 lint-math: \substack at line 7'
lint_line_has 9  math-html     '16 lint-math: \href at line 9'
lint_line_has 11 math-html     '16 lint-math: \htmlClass at line 11'
lint_line_has 13 math-color    '16 lint-math: \color at line 13'
# both \htmlClass and \htmlId on line 11 → two findings
n="$(printf '%s\n' "$out" | grep -c '"code":"math-html"' || true)"
[ "${n:-0}" -eq 3 ] && ok '16 lint-math: every occurrence reported (href + htmlClass + htmlId)' \
  || bad '16 lint-math: occurrence count' "math-html count=$n (want 3)"

# clean math must be silent, and fenced / code-span text must never fire
assert_not_contains "$out" '"line":15' '16 lint-math: clean math (E=mc^2, aligned, cases, mathbb) yields nothing'
assert_not_contains "$out" '"line":17' '16 lint-math: code spans are not scanned as math'
assert_not_contains "$out" '"line":20' '16 lint-math: fenced \ce not flagged'
assert_not_contains "$out" '"line":21' '16 lint-math: fenced \color not flagged'

# a file whose ONLY math is clean must produce no findings at all
printf '# T\n\nInline $E=mc^2$ and display:\n\n$$\n\\begin{aligned}\nx &= 1\n\\end{aligned}\n$$\n\nAlso $\\mathbb{R}^n$ and $\\begin{cases} a \\\\ b \\end{cases}$.\n' > "$D/clean.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/clean.md")"
[ -z "$out" ] && ok '16 lint-math: clean-math file yields no findings' || bad '16 lint-math: clean file' "$out"

# NDJSON shape holds for the new codes too (kebab-case, known severities)
out="$("$ROOT/mirrorstone" --lint --json "$D/m.md")"
if printf '%s\n' "$out" | grep -Ev '^\{"line":[0-9]+,"col":[0-9]+,"code":"[a-z-]+","severity":"(warning|hint)","message":".*"\}$' | grep -q .; then
  bad '16 lint-math: NDJSON shape' 'malformed line in output'
else
  ok '16 lint-math: NDJSON shape holds for math codes'
fi
if printf '%s\n' "$out" | grep -q '"code":"math-[a-z]*","severity":"warning"'; then
  ok '16 lint-math: math findings are warnings'
else
  bad '16 lint-math: severity' 'math findings are not warnings'
fi

# known miss, asserted so it is a documented limitation rather than a surprise:
# a display block whose $$ delimiters are on their OWN lines is not scanned.
printf '# T\n\n$$\n\\ce{H2O}\n$$\n' > "$D/multiline.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/multiline.md")"
[ -z "$out" ] && ok '16 lint-math: multi-line display math is a known miss (single-line scanner)' \
  || bad '16 lint-math: multi-line display math' "unexpected findings: $out"
