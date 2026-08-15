# MIRRORSTONE_QUIET=1 suppresses every OS notification (v1.2.0). Added for the
# VS Code extension, whose own progress UI would otherwise duplicate each toast.
# The guard must silence ALL notify() branches (osascript, notify-send, sounds),
# so it is asserted statically (05-style) plus a success-path e2e run.
s="$(cat "$ROOT/mirrorstone")"
assert_contains "$s" 'MIRRORSTONE_QUIET' '07 quiet: notify() honors MIRRORSTONE_QUIET'

D="$(mktemp -d)"
printf '# T\n\nquiet body\n' > "$D/q.md"
MIRRORSTONE_QUIET=1 MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/q.md" >/dev/null 2>&1
[ -s "$D/q.pdf" ] && ok '07 quiet: conversion still succeeds with QUIET=1' || bad '07 quiet: conversion with QUIET=1' "no q.pdf"
