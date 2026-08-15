RM="$ROOT/README.md"
assert_contains "$(cat "$RM")" 'MIRRORSTONE_FONT' '93 docs: README documents MIRRORSTONE_FONT'
assert_contains "$(cat "$RM")" 'MIRRORSTONE_QUIET' '93 docs: README documents MIRRORSTONE_QUIET'
assert_contains "$(cat "$RM")" 'MIRRORSTONE_VAULT_ROOT' '93 docs: README documents MIRRORSTONE_VAULT_ROOT'
assert_contains "$(cat "$RM")" '--lint' '93 docs: README documents --lint'
assert_contains "$(cat "$RM")" 'install.sh'       '93 docs: README references install.sh'
case "$(cat "$RM")" in *Linux*) ok '93 docs: README has a Linux section';; *) bad '93 docs: Linux section' "none";; esac
case "$(cat "$RM")" in *fonts-noto-cjk*) ok '93 docs: README documents Noto CJK install';; *) bad '93 docs: Noto CJK' "none";; esac
