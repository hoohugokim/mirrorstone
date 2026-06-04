# pandoc 3.9's native writer prints headers with the attr tuple, e.g.
# `Header 1 ( "" , [] , [] ) [ Str "T" ]`, so we match that signature.
out="$(native 'Just a paragraph, no heading.')"
assert_contains "$out" 'Header 1 ( "" , [] , [] ) [ Str "T" ]' '50 h1: missing H1 is injected from title meta'

out="$(printf '# Real Title\n\nbody' | pandoc --from="$FROM" --lua-filter="$FILTER" -M mirrorstonefile=T -t native 2>&1)"
assert_not_contains "$out" 'Str "T" ]' '50 h1: existing H1 not duplicated'
