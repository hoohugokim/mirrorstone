RM="$ROOT/README.md"
assert_contains "$(cat "$RM")" 'MIRRORSTONE_FONT' '93 docs: README documents MIRRORSTONE_FONT'
assert_contains "$(cat "$RM")" 'MIRRORSTONE_QUIET' '93 docs: README documents MIRRORSTONE_QUIET'
assert_contains "$(cat "$RM")" 'MIRRORSTONE_VAULT_ROOT' '93 docs: README documents MIRRORSTONE_VAULT_ROOT'
assert_contains "$(cat "$RM")" '--lint' '93 docs: README documents --lint'
assert_contains "$(cat "$RM")" 'install.sh'       '93 docs: README references install.sh'
case "$(cat "$RM")" in *Linux*) ok '93 docs: README has a Linux section';; *) bad '93 docs: Linux section' "none";; esac
case "$(cat "$RM")" in *fonts-noto-cjk*) ok '93 docs: README documents Noto CJK install';; *) bad '93 docs: Noto CJK' "none";; esac
# v1.3.0 additions — each is a user-visible contract, so it is documented.
assert_contains "$(cat "$RM")" 'mirrorstone-failed' '93 docs: README documents the preserved typst on render failure'
assert_contains "$(cat "$RM")" 'end-of-options'     '93 docs: README documents the -- terminator'
assert_contains "$(cat "$RM")" '`123`'              '93 docs: README documents the batch exit codes'
assert_contains "$(cat "$RM")" 'math-mhchem'        '93 docs: README documents the math lint codes'
# v1.4.0 — vault-wide attachment resolution: semantics, tie-break, escape hatch.
assert_contains "$(cat "$RM")" 'Attachment resolution' '93 docs: README has an attachment-resolution section'
assert_contains "$(cat "$RM")" 'shortest vault-relative path' '93 docs: README documents the shortest-path rule'
assert_contains "$(cat "$RM")" 'embed-unresolved'    '93 docs: README documents the embed-unresolved lint code'
assert_contains "$(cat "$RM")" 'never rewritten'     '93 docs: README documents the explicit-path escape hatch'
# v1.4.1 — each new behavior is a user-visible contract, so it is documented.
assert_contains "$(cat "$RM")" '### Anchors'        '93 docs: README has an anchors section'
assert_contains "$(cat "$RM")" 'Absolute path in vault' '93 docs: README documents the pathed-embed fallback'
assert_contains "$(cat "$RM")" 'image-remote'       '93 docs: README documents the image-remote lint code'
assert_contains "$(cat "$RM")" 'cannot fetch URLs'  '93 docs: README explains why remote images degrade'
assert_contains "$(cat "$RM")" 'markdown-syntax image' '93 docs: README documents the markdown-image divergence'
# v1.4.1 fix round — the honesty corrections the adversarial review demanded.
# Each pins a claim that was previously FALSE or overstated in this README.
assert_contains "$(cat "$RM")" 'ASCII-case-insensitively' \
  '93 docs: README scopes anchor matching to ASCII case folding'
assert_contains "$(cat "$RM")" 'final segment only' \
  '93 docs: README says a multi-# anchor ignores the parent path'
assert_contains "$(cat "$RM")" '[text](#anchor)' \
  '93 docs: README documents markdown intra-doc anchors'
assert_contains "$(cat "$RM")" 'as pandoc parsed it' \
  '93 docs: README warns that smart punctuation / markup degrade an anchor'
assert_contains "$(cat "$RM")" 'in fact render' \
  '93 docs: README no longer claims a space-bearing destination fails the render'
assert_contains "$(cat "$RM")" 'percent-**decoded**' \
  '93 docs: README documents the %20 decode before the existence check'
assert_contains "$(cat "$RM")" 'pair **on one line**' \
  '93 docs: README scopes %%-blanking to same-line pairs'
assert_contains "$(cat "$RM")" 'footnote definition' \
  '93 docs: README names the footnote-definition case in the indented-code limit'
assert_contains "$(cat "$RM")" 'purely numeric' \
  '93 docs: README documents the numeric-alt remote-image caveat'
assert_contains "$(cat "$RM")" 'what gets indexed' \
  '93 docs: README scopes the symlink guarantee to the index walk'
assert_not_contains "$(cat "$RM")" 'pandoc percent-encodes' \
  '93 docs: the false percent-encoding claim is gone'
# the changelog header must cover BOTH anchor syntaxes now that both are fixed
assert_contains "$(cat "$ROOT/mirrorstone")" 'in EITHER syntax' \
  '93 docs: the v1.4.1 changelog covers markdown #-links too'
# v1.4.2 — the honesty envelope. Every item below is a user-visible contract
# change (an exit code, a stream, a divergence), so each one is documented.
assert_contains "$(cat "$RM")" 'invalid-utf8' '93 docs: README documents the invalid-utf8 lint code'
assert_contains "$(cat "$RM")" 'EX_NOINPUT'   '93 docs: README documents the lint EX_NOINPUT code'
assert_contains "$(cat "$RM")" 'breaking change' \
  '93 docs: README flags the lint exit codes as breaking'
assert_contains "$(cat "$RM")" 'Status lines' \
  '93 docs: README documents the per-file status lines on stdout'
assert_contains "$(cat "$RM")" 'timed out after 60 s in the pandoc step' \
  '93 docs: README quotes the named-timeout wording'
assert_contains "$(cat "$RM")" 'degraded' \
  '93 docs: README documents the degraded vault-index notices'
assert_contains "$(cat "$RM")" '### Frontmatter' '93 docs: README has a frontmatter section'
assert_contains "$(cat "$RM")" 'spaces at most' \
  '93 docs: README documents the spaces-only frontmatter anchor'
assert_contains "$(cat "$RM")" 'A declared divergence' \
  '93 docs: README declares the empty-frontmatter output change'
assert_contains "$(cat "$RM")" 'EX_SOFTWARE' \
  '93 docs: README documents the lint scanner-failure code'
assert_contains "$(cat "$RM")" 'exactly `---`' \
  '93 docs: README states the exactly-three-dashes terminator rule'
assert_contains "$(cat "$RM")" 'last byte of the file' \
  '93 docs: README documents the end-of-file terminator'
assert_contains "$(cat "$RM")" "Obsidian's own behavior on these two shapes is unverified" \
  '93 docs: README is honest that the whitespace shapes are unmeasured in Obsidian'
assert_contains "$(cat "$RM")" 'mojibake' \
  '93 docs: README documents the non-ASCII path fix and its residual'
assert_not_contains "$(cat "$RM")" 'a rule plus text' \
  '93 docs: the old frontmatter render prediction is gone from the README'
assert_contains "$(cat "$ROOT/mirrorstone")" 'the honesty envelope' \
  '93 docs: the v1.4.2 changelog block is present'
assert_contains "$(cat "$ROOT/mirrorstone")" 'BREAKING for anyone keying on the old ones' \
  '93 docs: the changelog flags the lint exit-code break'
# the version string in the Linux smoke checklist must track VERSION
V="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' "$ROOT/mirrorstone")"
assert_contains "$(cat "$ROOT/tests/LINUX-SMOKE.md")" "Mirrorstone $V" \
  '93 docs: LINUX-SMOKE.md names the current version'
