# ==highlight== → pandoc's `mark` extension (enabled v1.2.0) → Span .mark →
# the typst writer emits #highlight[…]. Obsidian renders the same construct;
# before v1.2.0 the == markers leaked into the PDF as literal text.
out="$(native 'a ==marked== b')"
assert_contains "$out" '"mark"' '25 mark: ==…== parses to a mark Span'
assert_contains "$out" 'Str "marked"' '25 mark: highlighted text preserved'

out="$(native 'compare a == b here')"
assert_not_contains "$out" '"mark"' '25 mark: spaced == comparison stays literal'

out="$(native 'see http://x.test/?a==b for details')"
assert_not_contains "$out" '"mark"' '25 mark: == inside a URL stays literal'

out="$(native 'code `==x==` here')"
assert_not_contains "$out" '"mark"' '25 mark: == inside a code span is untouched'
