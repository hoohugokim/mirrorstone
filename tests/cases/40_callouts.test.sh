out="$(native '> [!warning] Be careful
> body text here')"
assert_contains "$out" 'RawBlock (Format "typst")' '40 callout: emits typst raw block'
# pandoc's -t native writer renders the typst string with " escaped as \" ,
# so the on-screen form of #callout("warning", "Be careful")[ is the below.
assert_contains "$out" '#callout(\"warning\", \"Be careful\")' '40 callout: type+title wired'
assert_contains "$out" 'Str "body"' '40 callout: body kept as parsed AST'

out="$(native '> [!note]
> just body')"
assert_contains "$out" '#callout(\"note\", \"Note\")' '40 callout: empty title → capitalized type'

out="$(native '> a plain quote
> second line')"
assert_not_contains "$out" '#callout' '40 callout: plain blockquote untouched'
assert_contains "$out" 'BlockQuote' '40 callout: plain blockquote stays a BlockQuote'

# Disable smart quotes so a literal " reaches the filter and esc_typ escapes it.
# In the typst string esc_typ yields \"hi\" ; the native writer then doubles the
# backslash and escapes the quote, printing \\\"hi\\\" .
out="$(printf '%s' '> [!tip] Say "hi" \ ok' | pandoc --from="$FROM-smart" --lua-filter="$FILTER" -M title=T -t native 2>&1)"
assert_contains "$out" '\\\"hi\\\"' '40 callout: title quotes/backslashes escaped'

out="$(native '> [!info] List
> - one
> - two')"
assert_contains "$out" 'BulletList' '40 callout: list body preserved as a list'
assert_not_contains "$out" 'LineBreak' '40 callout: list items not hard-broken (no bloat)'
