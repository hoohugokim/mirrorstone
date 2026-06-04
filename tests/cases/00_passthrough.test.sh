out="$(native 'Hello **world**.')"
assert_contains "$out" 'Str "Hello"' '00 passthrough: plain text survives'
