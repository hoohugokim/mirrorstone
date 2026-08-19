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
# the version string in the Linux smoke checklist must track VERSION
V="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' "$ROOT/mirrorstone")"
assert_contains "$(cat "$ROOT/tests/LINUX-SMOKE.md")" "Mirrorstone $V" \
  '93 docs: LINUX-SMOKE.md names the current version'
