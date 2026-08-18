# v1.3.0 — matrix delimiter shim (user-reported FATAL).
# pandoc's typst writer emits `mat(delim: "||", …)` for BOTH \begin{vmatrix} and
# \begin{Vmatrix} (verified on pandoc 3.10.2 — it conflates the two), and typst
# 0.15 rejects a two-character delim with `expected exactly one character`. Any
# note containing a determinant or a norm therefore FATAL'd. md-pretty.typ now
# shadows `mat` and maps "||" → ‖; every other delim pandoc emits ("(", "[",
# "{") and every hand-written form (none, a (open, close) array, nested mat)
# passes through untouched.
D="$(mktemp -d)"

# ── e2e: one doc with all five delimited environments plus a bare matrix ──
cat > "$D/mx.md" <<'MD'
# Matrices

Norm $\begin{Vmatrix} 1 & 2 \\ 3 & 4 \end{Vmatrix}$ and determinant
$\begin{vmatrix} 5 & 6 \\ 7 & 8 \end{vmatrix}$ inline.

$$\begin{pmatrix} a & b \\ c & d \end{pmatrix}
\begin{bmatrix} e & f \\ g & h \end{bmatrix}
\begin{Bmatrix} i & j \\ k & l \end{Bmatrix}$$

$$\begin{matrix} m & n \\ o & p \end{matrix}$$
MD
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/mx.md" >/dev/null 2>&1
if [ -s "$D/mx.pdf" ]; then
  ok '31 math-matrices: Vmatrix+vmatrix+pmatrix+bmatrix+Bmatrix+bare matrix doc renders'
else
  bad '31 math-matrices: matrix doc renders' "no PDF (see $D/log)"
fi

# ── native: the filter must leave matrix math untouched as a Math node ──
out="$(native 'Norm $\begin{Vmatrix} 1 & 2 \\ 3 & 4 \end{Vmatrix}$ done.')"
assert_contains "$out" 'InlineMath'          '31 math-matrices: Vmatrix stays a Math node'
assert_contains "$out" '\\begin{Vmatrix}'    '31 math-matrices: Vmatrix body passed through verbatim'
out="$(native 'Det $$\begin{vmatrix} 1 \end{vmatrix}$$ done.')"
assert_contains "$out" 'Math'                '31 math-matrices: display vmatrix stays a Math node'

# ── the shim itself: exercise every delim shape against the REAL stylesheet ──
# (the doc above cannot reach `none` / an array delim — raw typst passthrough is
# disabled — so drive typst directly with md-pretty.typ as the preamble).
# Note the `#` on the non-string values: inside `$…$` a bare `(…)` is math
# content, not an array literal, so `delim: ("[", "]")` is a typst error with or
# without the shim — the hash is what reaches the array shape being tested.
cp "$ROOT/md-pretty.typ" "$D/shim.typ"
cat >> "$D/shim.typ" <<'TYP'

$ mat(delim: "||", 1, 2; 3, 4) $
$ mat(delim: "(", 1, 2; 3, 4) $
$ mat(delim: "[", 1, 2; 3, 4) $
$ mat(delim: "{", 1, 2; 3, 4) $
$ mat(delim: #none, 1, 2; 3, 4) $
$ mat(delim: #("[", "]"), 1, 2; 3, 4) $
$ mat(delim: "||", mat(delim: "(", 1, 2; 3, 4), 0; 0, 1) $
$ mat(delim: "||", augment: #1, 1, 2; 3, 4) $
$ mat(1, 2; 3, 4) $
TYP
if typst compile "$D/shim.typ" "$D/shim.pdf" >/dev/null 2>&1 && [ -s "$D/shim.pdf" ]; then
  ok '31 math-matrices: shim handles ||, (, [, {, none, array, nested, augment, default'
else
  bad '31 math-matrices: shim delim coverage' "typst compile failed (see $D/shim.typ)"
fi
assert_contains "$(cat "$ROOT/md-pretty.typ")" 'math.bar.v.double' \
  '31 math-matrices: || maps to the double-bar symbol, not a literal 2-char delim'

# ── canary: the shim only maps "||", so a NEW multi-character delim from a
#    future pandoc would silently reintroduce the FATAL. Assert that "||" is
#    still the only multi-character delim the typst writer emits. ──
# Each environment carries TWO columns on purpose: a single-column pmatrix is
# written as `vec(a)` (a column vector, no delim argument at all), which would
# make the assertions below vacuous.
emit="$(printf '%s\n' \
  '$\begin{matrix}a&b\end{matrix}$'   \
  '$\begin{pmatrix}a&b\end{pmatrix}$' \
  '$\begin{bmatrix}a&b\end{bmatrix}$' \
  '$\begin{Bmatrix}a&b\end{Bmatrix}$' \
  '$\begin{vmatrix}a&b\end{vmatrix}$' \
  '$\begin{Vmatrix}a&b\end{Vmatrix}$' \
  '$\begin{cases}a&b\end{cases}$'     \
  | pandoc --from="$FROM" -t typst 2>/dev/null)"
assert_contains "$emit" 'mat(delim: "(",'  '31 math-matrices: pandoc emits "(" for pmatrix'
assert_contains "$emit" 'mat(delim: "[",'  '31 math-matrices: pandoc emits "[" for bmatrix'
assert_contains "$emit" 'mat(delim: "{",'  '31 math-matrices: pandoc emits "{" for Bmatrix'
assert_contains "$emit" 'mat(delim: "||",' '31 math-matrices: pandoc emits "||" for v/Vmatrix'
odd="$(printf '%s' "$emit" | grep -o 'delim: "[^"]*"' | sort -u | grep -v '"."' | grep -v '"||"' || true)"
[ -z "$odd" ] && ok '31 math-matrices: "||" is the only multi-character delim pandoc emits' \
  || bad '31 math-matrices: unmapped multi-character delim' "$odd"
