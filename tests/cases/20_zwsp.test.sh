# ZWSP is U+200B. pandoc 3.9's `-t native` writer escapes ALL non-ASCII as
# decimal `\NNNN` escapes (e.g. CJK 한글 → \54620\44544), so a ZWSP appears in
# the native AST as the literal text `\8203`, never as a raw U+200B byte. We
# therefore assert against that escaped form (Z) rather than a literal char.
Z='\8203'
out="$(native 'Patent 10-2012-0097335 filed.')"
assert_contains "$out" "10-${Z}" '20 zwsp: prose digit-hyphen-digit gets ZWSP'

out="$(native 'Ref `a-1-2-b` code.')"
assert_not_contains "$out" "$Z" '20 zwsp: inline code is untouched'

out="$(native 'See [doi.org/10.1/mr.43.2.260-296.1979](https://doi.org/10.1/mr.43.2.260-296.1979).')"
assert_not_contains "$out" "$Z" '20 zwsp: link text AND target are untouched'

out="$(native 'Visit https://doi.org/10.1/x.5.985-987 today.')"
assert_not_contains "$out" "$Z" '20 zwsp: bare URL in prose is untouched'

out="$(native 'Math $a_{1-2}$ here.')"
assert_not_contains "$out" "$Z" '20 zwsp: math is untouched'
