# v1.3.0 — worker-level temp trap. A cancelled batch (the VS Code extension
# kills its child on cancel) used to leave `.mirrorstone.*` / `.mirrorstone-out.*`
# dotfiles behind in the user's vault, because the per-note temps are removed
# only on the normal path. `--convert-one` now traps TERM/INT and unlinks them.
#
# STATIC TEST, deliberately: killing a worker mid-render is inherently racy (the
# signal has to land between mktemp and the final rm to prove anything), so this
# asserts the trap is wired rather than exercising it. The extension's own
# temp sweep remains the belt to this suspenders.
SCRIPT="$ROOT/mirrorstone"
src="$(cat "$SCRIPT")"
assert_contains "$src" 'trap ' '84 worker-trap: script installs traps'
if printf '%s\n' "$src" | grep -q "trap '.*rm -f .*tmpfile.*tmptyp.*tmpout" ; then
  ok '84 worker-trap: TERM/INT handler unlinks all three per-note temps (static)'
else
  bad '84 worker-trap: handler covers tmpfile/tmptyp/tmpout' 'no matching trap line'
fi
if printf '%s\n' "$src" | grep -qE "^ *trap '[^']*' (TERM|INT)" ; then
  ok '84 worker-trap: trap is bound to TERM/INT (static)'
else
  bad '84 worker-trap: signal binding' 'no TERM/INT trap found'
fi
# the trap must be installed INSIDE convert_one (after the mktemps), not at the
# top level — a top-level EXIT trap would fire for every command substitution.
if printf '%s\n' "$src" | sed -n '/^convert_one()/,/^}/p' | grep -q 'trap .*TERM'; then
  ok '84 worker-trap: trap lives inside convert_one, after the temps exist'
else
  bad '84 worker-trap: trap placement' 'no TERM trap inside convert_one'
fi
