# v1.4.2 — THE CLI SURFACE LANE. Mandatory, and new: every other assertion in
# this suite reaches the pipeline through run.sh's native() helper, which calls
# pandoc + obsidian.lua directly and never executes the mirrorstone script — so
# a CLI whose stdout was EMPTY on every path (SUCCESS, both SKIPs, every
# FAILED, a timeout) passed 405 assertions green. Nothing asserted on a stream
# nothing ever wrote to. These assertions run the real script and read its real
# stdout, its exit code, and its log block.
#
# convert_one's status line used to be captured into a shell variable and
# written ONLY to the worker log, so a headless caller — the entire CLI audience
# — saw 0 bytes of stdout and 0 bytes of stderr whether the export worked or
# was silently skipped. The only record was a GUI toast and
# $TMPDIR/mirrorstone_debug.log.
D="$(mktemp -d)"
MS="$ROOT/mirrorstone"
# Sets $out / $RC in THIS shell — a command substitution would run the script
# in a subshell and lose the exit code, which is half of what this lane asserts.
RC=0; out=""
run() {  # run LOGNAME ARGS... → stdout in $out, stderr in $D/err, code in $RC
  local log="$1"; shift
  RC=0
  MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
    MIRRORSTONE_LOG="$D/$log" "$MS" "$@" >"$D/out" 2>"$D/err" || RC=$?
  out="$(cat "$D/out")"
}

# ── SUCCESS ──
printf '# Hello\n\nbody text\n' > "$D/ok.md"
run log-ok "$D/ok.md"
[ "$RC" -eq 0 ] && ok '81 cli: SUCCESS exits 0' || bad '81 cli: SUCCESS exit' "rc=$RC"
assert_contains "$out" 'SUCCESS: ' '81 cli: SUCCESS prints its status line to STDOUT (was 0 bytes)'
assert_contains "$out" 'ok.pdf'    '81 cli: the SUCCESS line names the PDF it wrote'
assert_contains "$(cat "$D/log-ok")" 'SUCCESS: ' '81 cli: the log block still carries the same line'
case "$out" in *"$(head -1 "$D/log-ok")"*) ok '81 cli: stdout and the log block agree';;
  *) bad '81 cli: stdout vs log' "stdout=[$out] log=[$(head -1 "$D/log-ok")]";; esac

# ── SKIP (not found) — the shape a headless caller had no way to see ──
run log-miss "$D/ghost.md"
[ "$RC" -ne 0 ] && ok '81 cli: a missing file exits non-zero' || bad '81 cli: missing file exit' "rc=$RC"
assert_contains "$out" 'SKIP (not found)' '81 cli: SKIP (not found) reaches STDOUT'
assert_contains "$out" 'ghost.md'         '81 cli: the SKIP line names the file'

# ── SKIP (not markdown) ──
printf 'x\n' > "$D/thing.bin"
run log-bin "$D/thing.bin"
[ "$RC" -ne 0 ] && ok '81 cli: a non-markdown input exits non-zero' || bad '81 cli: non-markdown exit' "rc=$RC"
assert_contains "$out" 'SKIP (not markdown)' '81 cli: SKIP (not markdown) reaches STDOUT'

# ── FAILED (exit N), with the preserved-typst note as a second line ──
printf '# T\n\n![[nothere.png]]\n' > "$D/broken.md"
run log-fail "$D/broken.md"
[ "$RC" -ne 0 ] && ok '81 cli: a failing render exits non-zero' || bad '81 cli: failing render exit' "rc=$RC"
assert_contains "$out" 'FAILED (exit ' '81 cli: FAILED reaches STDOUT with its exit code'
assert_contains "$out" 'generated typst kept at' '81 cli: the preserved-typst note reaches STDOUT too'
rm -f /tmp/mirrorstone-failed.* "${TMPDIR:-/tmp}"/mirrorstone-failed.* 2>/dev/null

# ── FAILED (prepass): an unreadable note. Skipped as root. ──
if [ "$(id -u)" != 0 ]; then
  printf '# T\n' > "$D/locked.md"; chmod 000 "$D/locked.md"
  run log-pre "$D/locked.md"
  assert_contains "$out" 'FAILED (prepass)' '81 cli: FAILED (prepass) reaches STDOUT'
  chmod 644 "$D/locked.md"
else
  ok '81 cli: FAILED (prepass) case skipped (running as root)'
fi

# ── the status line is NOT gated on MIRRORSTONE_QUIET: that variable silences
#    OS notifications for callers with their own progress UI, and a caller
#    reading stdout is the opposite case. ──
printf '# Q\n\nbody\n' > "$D/q.md"
out="$(MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-q" \
  "$MS" "$D/q.md" 2>/dev/null)"
assert_contains "$out" 'SUCCESS: ' '81 cli: stdout is printed without MIRRORSTONE_QUIET as well'

# ── a batch prints one status block per file, and the derived exit code is
#    untouched by the extra stdout ──
printf '# A\n\na\n' > "$D/b1.md"; printf '# B\n\nb\n' > "$D/b2.md"
run log-batch "$D/b1.md" "$D/b2.md" "$D/ghost2.md"
[ "$RC" -eq 123 ] && ok '81 cli: a partial batch still exits 123' || bad '81 cli: partial batch' "rc=$RC"
n="$(printf '%s\n' "$out" | grep -c '^SUCCESS')"
[ "$n" -eq 2 ] && ok '81 cli: both successes print' || bad '81 cli: batch SUCCESS count' "got $n, want 2"
n="$(printf '%s\n' "$out" | grep -c '^SKIP')"
[ "$n" -eq 1 ] && ok '81 cli: the skipped file prints' || bad '81 cli: batch SKIP count' "got $n, want 1"

# ── F-05: the internal worker flag, typed by hand ──
out="$(MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_QUIET=1 "$MS" --convert-one "$D/ok.md" 2>"$D/err")"; rc=$?
[ "$rc" -eq 64 ] && ok '81 cli: bare --convert-one exits 64 (was 1, colliding with a failed render)' \
  || bad '81 cli: --convert-one exit' "rc=$rc"
assert_contains     "$(cat "$D/err")" 'internal worker flag' '81 cli: --convert-one says the flag is internal'
assert_not_contains "$(cat "$D/err")" 'parameter null or not set' '81 cli: the raw bash abort is gone'
[ -z "$out" ] && ok '81 cli: --convert-one prints nothing to stdout' || bad '81 cli: --convert-one stdout' "$out"
[ "$(grep -c . "$D/err")" -eq 1 ] && ok '81 cli: --convert-one stderr is one line' || bad '81 cli: --convert-one stderr lines' "$(cat "$D/err")"

# ── the timeout, named in words. run_timeout's 60 s / 120 s budgets are
#    hardcoded, and the script hardens its own PATH (/opt/homebrew/bin first),
#    so neither a PATH shim nor a sleep can force a real 124 inside a test
#    budget — this pins the wording and the branch at source level instead, the
#    same way 93_docs pins the changelog text. The SECOND-LINE shape is what
#    matters mechanically: the status line keeps its exact `FAILED (exit N):
#    FILE` form, which the parent counts and the extension parses. ──
src="$(cat "$MS")"
assert_contains "$src" 'timed out after ${limit} s in the ${stage} step' '81 cli: the timeout names its budget and its step'
assert_contains "$src" '(( rc == 124 ))' '81 cli: the timeout branch keys on run_timeout own code'
assert_contains "$src" 'stage="pandoc" limit=60'  '81 cli: the pandoc step sets its own stage and budget'
assert_contains "$src" 'stage="typst"; limit=120' '81 cli: the typst step sets its own stage and budget'
rm -f "$D"/*.pdf; rm -rf "$D"
