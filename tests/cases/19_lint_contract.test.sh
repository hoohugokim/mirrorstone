# v1.4.2 — the `--lint` exit-code contract, and the two silent degraded states.
#
# EXIT CODES. The old codes were accidents of whatever perl happened to do:
# a missing file leaked errno as 2, an unreadable one as 13, a DIRECTORY exited
# 0 with an empty payload (an affirmative all-clear on something that is not a
# document), and a FIFO made perl block in open() forever, so `--lint` on one
# never returned at all. The contract now: 0 = lint ran (findings, if any, are
# in the payload) · 64 = usage · 66 = EX_NOINPUT, the argument is not a readable
# regular file. BREAKING for anyone keying on the old codes, deliberately.
#
# DEGRADED VAULT STATES (F-11). Two branches used to fall into one silent
# `else`: the attachment index coming back EMPTY, and mktemp failing — which
# ALSO loses the vault root, so leading-`/` and vault-relative targets stop
# resolving too. Either way lint can report embeds that render fine, and neither
# said anything, so a degraded run was indistinguishable from a healthy one.
# The gate is signature IDENTITY (degraded-with-a-vault-root ≡ vault-root-unset,
# byte for byte) plus render-succeeds-anyway — never absolute finding counts,
# which are geometry-dependent.
D="$(mktemp -d)"
printf '# ok\n\nbody\n' > "$D/good.md"

# macOS ships no timeout(1). This is the same perl alarm shim the script uses
# for its own steps, in its process-group form: without it a regression in the
# not-a-regular-file guard would hang the whole suite instead of failing one
# assertion (the FIFO case blocked forever before v1.4.2).
_t19_wd() { perl -e 'my $s=shift; my $p=fork; if($p==0){ setpgrp(0,0); exec @ARGV or exit 127 } local $SIG{ALRM}=sub{ kill "TERM",-$p; waitpid $p,0; exit 124 }; alarm $s; waitpid $p,0; exit($?>>8)' "$@"; }

lintrc() { "$ROOT/mirrorstone" --lint --json "$1" >"$D/o" 2>"$D/e"; echo $?; }

rc="$(lintrc "$D/good.md")"
[ "$rc" -eq 0 ] && ok '19 contract: a readable note exits 0' || bad '19 contract: readable note' "rc=$rc"
rc="$(lintrc "$D/nope.md")"
[ "$rc" -eq 66 ] && ok '19 contract: missing file exits 66 (was 2 — perl errno)' || bad '19 contract: missing file' "rc=$rc"
assert_contains "$(cat "$D/e")" 'No such file or directory' '19 contract: missing file says so on stderr'
mkdir -p "$D/adir"
rc="$(lintrc "$D/adir")"
[ "$rc" -eq 66 ] && ok '19 contract: a DIRECTORY exits 66 (was 0 with an empty payload)' || bad '19 contract: directory' "rc=$rc"
[ ! -s "$D/o" ] && ok '19 contract: the directory case emits no payload' || bad '19 contract: directory payload' "$(cat "$D/o")"
assert_contains "$(cat "$D/e")" 'is a directory' '19 contract: the directory case names the reason'
ln -sf "$D/nowhere.md" "$D/dangling.md"
rc="$(lintrc "$D/dangling.md")"
[ "$rc" -eq 66 ] && ok '19 contract: a dangling symlink exits 66' || bad '19 contract: dangling symlink' "rc=$rc"
ln -sf "$D/good.md" "$D/link.md"
rc="$(lintrc "$D/link.md")"
[ "$rc" -eq 0 ] && ok '19 contract: a symlink to a real note still lints (0)' || bad '19 contract: good symlink' "rc=$rc"
# FIFO — the case that used to HANG. Wrapped in the watchdog: 124 means the
# guard regressed and perl is blocked in open() again.
if mkfifo "$D/fifo.md" 2>/dev/null; then
  _t19_wd 10 "$ROOT/mirrorstone" --lint --json "$D/fifo.md" >/dev/null 2>"$D/e"; rc=$?
  [ "$rc" -eq 66 ] && ok '19 contract: a FIFO exits 66 instead of hanging forever' \
    || bad '19 contract: FIFO' "rc=$rc (124 = still hanging)"
  assert_contains "$(cat "$D/e")" 'not a regular file' '19 contract: the FIFO case names the reason'
else
  ok '19 contract: FIFO case skipped (mkfifo unavailable)'
fi
# permission-denied. Skipped as root, for whom mode 000 is still readable.
if [ "$(id -u)" != 0 ]; then
  printf 'x\n' > "$D/locked.md"; chmod 000 "$D/locked.md"
  rc="$(lintrc "$D/locked.md")"
  [ "$rc" -eq 66 ] && ok '19 contract: permission-denied exits 66 (was 13 — perl errno)' || bad '19 contract: permission denied' "rc=$rc"
  assert_contains "$(cat "$D/e")" 'Permission denied' '19 contract: permission-denied says so on stderr'
  chmod 644 "$D/locked.md"
else
  ok '19 contract: permission-denied case skipped (running as root)'
fi
# 70 = EX_SOFTWARE, and it must NOT be 66. The four tests above prove the
# argument is a readable regular file, so a nonzero from the scanner after that
# is the scanner failing, not the input — and calling it "not a readable regular
# file" would be a new lie in the release that exists to remove them. Two
# deterministic ways in: a perl that cannot start, and a caller that closes the
# stream early on a note with a large findings payload (SIGPIPE, 141).
PERL5OPT='-Mno::such::module' "$ROOT/mirrorstone" --lint --json "$D/good.md" >/dev/null 2>"$D/e"; rc=$?
[ "$rc" -eq 70 ] && ok '19 contract: a scanner that cannot start exits 70, not 66' || bad '19 contract: scanner failure' "rc=$rc (66 = the old lie)"
assert_contains "$(cat "$D/e")" 'the lint scanner failed' '19 contract: the scanner failure says what failed'
{ printf '# T\n\n'; i=1; while [ "$i" -le 4000 ]; do printf 'para with ^x^ and ~y~ marks\n'; i=$((i+1)); done; } > "$D/big.md"
( set -o pipefail; "$ROOT/mirrorstone" --lint --json "$D/big.md" | head -1 >/dev/null ) 2>"$D/e"; rc=$?
[ "$rc" -eq 70 ] && ok '19 contract: SIGPIPE on a large findings stream exits 70, not 66' || bad '19 contract: SIGPIPE' "rc=$rc"
assert_contains "$(cat "$D/e")" 'the lint scanner failed' '19 contract: the SIGPIPE case says the scanner failed'

"$ROOT/mirrorstone" --lint >/dev/null 2>&1; rc=$?
[ "$rc" -eq 64 ] && ok '19 contract: no file argument is a usage error (64)' || bad '19 contract: usage' "rc=$rc"
"$ROOT/mirrorstone" --lint --json >/dev/null 2>&1; rc=$?
[ "$rc" -eq 64 ] && ok '19 contract: --json with no file is a usage error (64)' || bad '19 contract: usage --json' "rc=$rc"

# ── the degraded vault states ──
# Geometry: a note under a NON-ASCII directory whose attachment sits beside it.
# That is the shape the corpus proved is the precondition for the empty-index
# class, and it is the shape whose render must keep succeeding.
KDIR="$(printf '\355\217\264\353\215\224')"
mkdir -p "$D/v/$KDIR"
cp "$HERE/fixtures/pixel.png" "$D/v/$KDIR/pic.png"
printf '# T\n\n![[pic.png]]\n\n![](pic.png)\n' > "$D/v/$KDIR/n.md"
N="$D/v/$KDIR/n.md"
"$ROOT/mirrorstone" --lint --json "$N" > "$D/sig-unset" 2>/dev/null
MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$N" > "$D/sig-healthy" 2>"$D/e-healthy"
[ ! -s "$D/e-healthy" ] && ok '19 contract: a HEALTHY vault index warns about nothing' || bad '19 contract: healthy stderr' "$(cat "$D/e-healthy")"

# branch 1 — the index comes back EMPTY. A vault with no image files at all
# reaches the same state as an unlistable one and is testable everywhere.
mkdir -p "$D/w/sub"; printf '# T\n\nno embeds\n' > "$D/w/sub/e.md"
MIRRORSTONE_VAULT_ROOT="$D/w" "$ROOT/mirrorstone" --lint --json "$D/w/sub/e.md" >/dev/null 2>"$D/e-empty"
assert_contains "$(cat "$D/e-empty")" 'index for' '19 contract: an EMPTY vault index says so on stderr'
assert_contains "$(cat "$D/e-empty")" 'may report embeds that render fine' '19 contract: the empty-index notice says what it costs'
# and the unlistable-vault form of the same state, with the signature gate
if [ "$(id -u)" != 0 ]; then
  chmod 111 "$D/v"
  MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$N" > "$D/sig-degraded" 2>"$D/e-degraded"
  chmod 755 "$D/v"
  assert_contains "$(cat "$D/e-degraded")" 'could not be listed' '19 contract: an unlistable vault says so on stderr'
  cmp -s "$D/sig-degraded" "$D/sig-unset" \
    && ok '19 contract: degraded-with-VR output is byte-identical to the VR-unset signature' \
    || bad '19 contract: degraded signature identity' "$(diff "$D/sig-unset" "$D/sig-degraded" | head -4)"
  chmod 111 "$D/v"
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
    MIRRORSTONE_LOG="$D/dlog" MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" "$N" >/dev/null 2>&1; rc=$?
  chmod 755 "$D/v"
  [ "$rc" -eq 0 ] && ok '19 contract: and the same note still RENDERS under the degraded vault' \
    || bad '19 contract: degraded render' "rc=$rc, see $D/dlog"
else
  ok '19 contract: unlistable-vault case skipped (running as root)'
fi

# branch 2 — mktemp fails, which loses the index AND the vault root (the worse
# state, and the one that used to be indistinguishable from "not in the vault").
TMPDIR="$D/no-such-dir/" MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$N" \
  > "$D/sig-mktemp" 2>"$D/e-mktemp"
assert_contains "$(cat "$D/e-mktemp")" 'mktemp failed' '19 contract: a failed index mktemp says so on stderr'
assert_contains "$(cat "$D/e-mktemp")" 'vault-root path resolution' '19 contract: the mktemp notice names the lost vault root too'
cmp -s "$D/sig-mktemp" "$D/sig-unset" \
  && ok '19 contract: mktemp-degraded output is byte-identical to the VR-unset signature' \
  || bad '19 contract: mktemp signature identity' "$(diff "$D/sig-unset" "$D/sig-mktemp" | head -4)"
# advisory only: every notice above leaves the exit code alone
TMPDIR="$D/no-such-dir/" MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$N" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && ok '19 contract: the degraded-state notices are advisory (exit 0)' || bad '19 contract: notice exit code' "rc=$rc"
rm -f "$D"/*.pdf "$D/v/$KDIR"/*.pdf; rm -rf "$D"
