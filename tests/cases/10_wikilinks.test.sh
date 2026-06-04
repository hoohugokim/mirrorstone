out="$(native 'See [[note]] here.')"
assert_contains "$out" 'Link' '10 wikilink: [[note]] becomes a Link'
assert_contains "$out" '[ Str "note" ]' '10 wikilink: display text is the target (inside Link)'

out="$(native 'Jump [[#heading]] now.')"
assert_contains "$out" 'Str "heading"' '10 wikilink: leading # stripped from display'

out="$(native 'Open [[note|My Note]] please.')"
assert_contains "$out" 'My' '10 wikilink: piped display text used'
assert_not_contains "$out" 'note|My' '10 wikilink: target side dropped'

# Adjacent wikilinks (no separating whitespace) must EACH be rewritten — common
# in CJK prose where words run together. Regression from v1.15's global re.sub.
out="$(native '[[a]][[b]]')"
assert_contains "$out" '[ Str "a" ]' '10 wikilink: adjacent first link rewritten'
assert_contains "$out" '[ Str "b" ]' '10 wikilink: adjacent second link rewritten'
assert_not_contains "$out" '[[b]]' '10 wikilink: adjacent second not left literal'

out="$(native '참고 [[가]][[나]] 끝.')"
assert_not_contains "$out" '[[' '10 wikilink: CJK adjacent wikilinks both rewritten'
