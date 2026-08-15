# %%comments%% are Obsidian-hidden authoring notes; before v1.2.0 they PRINTED
# into the PDF (a privacy leak). Inline pairs are stripped by the Lua filter
# (structurally safe: Math/Code/Link elements never enter the Str-run join);
# multi-line block comments (a line that is exactly `%%` … a matching line)
# are removed by the fence-aware prepass. Unpaired %% stays literal.
out="$(native 'a %%hidden note%% b')"
assert_not_contains "$out" 'hidden' '23 comments: inline pair stripped'
assert_contains "$out" '"b"' '23 comments: text after the comment survives'

out="$(native 'a %%one%% mid %%two%% b')"
assert_not_contains "$out" 'one' '23 comments: first of two pairs stripped'
assert_not_contains "$out" 'two' '23 comments: second of two pairs stripped'
assert_contains "$out" 'mid' '23 comments: text between pairs survives'

out="$(native 'x %%hidden
still%% y')"
assert_not_contains "$out" 'hidden' '23 comments: pair spanning a soft break stripped'
assert_not_contains "$out" 'still' '23 comments: second line of spanning pair stripped'

out="$(native 'ratio 50%% left')"
assert_contains "$out" '50%%' '23 comments: unpaired %% stays literal'

out="$(native 'keep $50\%\%$ here')"
assert_contains "$out" 'Math' '23 comments: math containing \%\% is untouched'

out="$(native 'code `%%x%%` here')"
assert_contains "$out" 'Code' '23 comments: code span is untouched'
assert_contains "$out" '%%x%%' '23 comments: code span content intact'

out="$(native '> [!note] Title %%secret%%
> body')"
assert_not_contains "$out" 'secret' '23 comments: comment in a callout title stripped'
assert_contains "$out" 'Title' '23 comments: callout title itself survives'

# block comments: prepass removes paired %%-only lines and everything between
D="$(mktemp -d)"
printf 'before\n\n%%%%\nsecret block\n%%%%\n\nafter\n' > "$D/c.md"
pp="$("$ROOT/mirrorstone" --prepass "$D/c.md")"
assert_not_contains "$pp" 'secret block' '23 comments: block comment removed by prepass'
assert_contains "$pp" 'before' '23 comments: text before block survives'
assert_contains "$pp" 'after' '23 comments: text after block survives'

printf '```\n%%%%\nkept\n%%%%\n```\n' > "$D/f.md"
pp="$("$ROOT/mirrorstone" --prepass "$D/f.md")"
assert_contains "$pp" 'kept' '23 comments: %% inside a code fence is untouched'

printf 'text\n\n%%%%\ntrailing unpaired\n' > "$D/u.md"
pp="$("$ROOT/mirrorstone" --prepass "$D/u.md")"
assert_contains "$pp" 'trailing unpaired' '23 comments: unpaired %% line eats nothing'

# regressions from the v1.2.0 adversarial review:
# (F2) comments CONTAINING non-Str inlines must strip in full — with
# reader-level wikilinks, %%TODO: see [[X]]%% is the canonical Obsidian form
out="$(native 'Note %%TODO: see [[Project X]] soon%% end.')"
assert_not_contains "$out" 'Project' '23 comments: comment containing a wikilink fully stripped'
assert_contains "$out" '"end."' '23 comments: text after a rich comment survives'
out="$(native 'Note %%has *emph* in%% end2.')"
assert_not_contains "$out" 'emph' '23 comments: comment containing emphasis fully stripped'
out="$(native 'keep [[Real Link]] %%but not [[This One]]%% ok')"
assert_contains "$out" 'Real' '23 comments: link before a comment survives'
assert_not_contains "$out" 'This' '23 comments: link inside a comment stripped'
# (F3) CRLF files: Windows-authored block comments must strip too
printf 'before\r\n\r\n%%%%\r\nCRLF SECRET\r\n%%%%\r\n\r\nafter\r\n' > "$D/crlf.md"
pp="$("$ROOT/mirrorstone" --prepass "$D/crlf.md")"
assert_not_contains "$pp" 'CRLF SECRET' '23 comments: CRLF block comment removed'
# (F4) a note OPENING with %%…%% must not become a pandoc title block
out="$(native '%%private%% The real first sentence.

Second para.')"
assert_contains "$out" 'first' '23 comments: opening-comment line keeps its text'
