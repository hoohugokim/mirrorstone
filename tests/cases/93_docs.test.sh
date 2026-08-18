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
# the version string in the Linux smoke checklist must track VERSION
V="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' "$ROOT/mirrorstone")"
assert_contains "$(cat "$ROOT/tests/LINUX-SMOKE.md")" "Mirrorstone $V" \
  '93 docs: LINUX-SMOKE.md names the current version'
