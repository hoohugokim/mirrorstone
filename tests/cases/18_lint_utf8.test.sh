# v1.4.2 — the decode end-state of `--lint`. One reconciled change: the perl
# invocation went `-CSD` → `-CSA` (keep -CS; ADD -A so @ARGV paths decode; DROP
# -D, the implicit :utf8 layer on opened handles), plus two explicit decodes —
# the note (lossy, reporting the damage) and the attachment index (per record).
#
# Two defect classes are covered here:
#  · N-6 — with no -A, $docdir/$vault stayed BYTE strings while every embed
#    target came out of the -D-decoded note carrying the UTF8 flag, so the
#    concatenation "$docdir/$t" upgraded the path as Latin-1 into a
#    double-encoded name that never exists. Every embed under a non-ASCII
#    directory (i.e. every Korean folder) was reported as "the render will
#    fail" while the render succeeded, and text mode printed a mojibake path
#    no editor could open.
#  · invalid UTF-8 in the note — with -D the bytes arrived through a layer that
#    does not validate, so lint either DIED (exit 255, empty JSON for the
#    extension) or silently produced a clean verdict, depending on which
#    scanning regex reached the bytes. Deterministic per input, invisible either
#    way. Both are now one warning finding that names the bytes.
#
# Every Korean name below is built from VERIFIED BYTES (printf octal), never
# from a typed literal: Hangul typed into a tool call can arrive as a
# valid-but-different syllable, which would silently weaken the fixture.
D="$(mktemp -d)"
KDIR="$(printf '\355\217\264\353\215\224')"      # U+D3F4 U+B354
KPIC="$(printf '\354\202\254\354\247\204')"      # U+C0AC U+C9C4
perl -e 'exit(!($ARGV[0] eq "\xed\x8f\xb4\xeb\x8d\x94" && $ARGV[1] eq "\xec\x82\xac\xec\xa7\x84"))' "$KDIR" "$KPIC" \
  && ok '18 utf8: Korean fixture names carry the expected bytes' \
  || bad '18 utf8: Korean fixture bytes' "printf produced something else"

# ── N-6: a note under a NON-ASCII directory ──
mkdir -p "$D/v/$KDIR" "$D/v/Attachments"
cp "$HERE/fixtures/pixel.png" "$D/v/$KDIR/pic.png"
cp "$HERE/fixtures/pixel.png" "$D/v/Attachments/$KPIC.png"
printf '# T\n\n![[pic.png]]\n\n![](pic.png)\n\n![[sub/nope.png]]\n' > "$D/v/$KDIR/n.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/v/$KDIR/n.md" 2>"$D/e1")"
assert_not_contains "$out" '"line":3' '18 utf8: N-6 — wiki embed under a non-ASCII dir is not falsely flagged'
assert_not_contains "$out" '"line":5' '18 utf8: N-6 — markdown image under a non-ASCII dir is not falsely flagged'
assert_contains     "$out" '"line":7' '18 utf8: a genuinely missing embed is still flagged (no false negative)'
[ ! -s "$D/e1" ] && ok '18 utf8: N-6 lint writes nothing to stderr' || bad '18 utf8: N-6 stderr' "$(cat "$D/e1")"
out="$(MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$D/v/$KDIR/n.md" 2>/dev/null)"
assert_not_contains "$out" '"line":3' '18 utf8: N-6 — VR mode, wiki embed not falsely flagged'
assert_not_contains "$out" '"line":5' '18 utf8: N-6 — VR mode, markdown image not falsely flagged'

# F-04: the path printed in TEXT mode must round-trip as real UTF-8, or an
# editor parsing file:line:col gets a name it cannot open.
out="$("$ROOT/mirrorstone" --lint "$D/v/$KDIR/n.md" 2>/dev/null)"
case "$out" in *"$KDIR"*) ok '18 utf8: F-04 — text-mode path round-trips (no mojibake)';;
  *) bad '18 utf8: F-04 text-mode path' "printed: ${out%%:*}";; esac

# ── the attach-map decode: a KOREAN-named attachment, reachable only through
#    the vault index. This is what dropping -D would have broken silently. ──
printf '# T\n\n![[%s.png]]\n' "$KPIC" > "$D/v/$KDIR/k.md"
out="$(MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" --lint --json "$D/v/$KDIR/k.md" 2>/dev/null)"
[ -z "$out" ] && ok '18 utf8: a Korean-named attachment still resolves through the vault map' \
  || bad '18 utf8: Korean attachment via the map' "$out"
out="$("$ROOT/mirrorstone" --lint --json "$D/v/$KDIR/k.md" 2>/dev/null)"
assert_contains "$out" 'embed-unresolved' '18 utf8: without the vault root the same embed is honestly unresolved'
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$D/klog" MIRRORSTONE_VAULT_ROOT="$D/v" "$ROOT/mirrorstone" "$D/v/$KDIR/k.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ -s "$D/v/$KDIR/k.pdf" ] && ok '18 utf8: and it renders — lint and render agree' \
  || bad '18 utf8: Korean attachment renders' "rc=$rc, see $D/klog"

# ── invalid UTF-8: the three shapes, including both previously-FATAL ones and
#    the previously-SILENT one. All must exit 0, stay parseable, and say so. ──
printf '\377\376\n' > "$D/u1.md"                                    # was FATAL: bad byte at line start
printf '# T\n\n![[a\377b.png]]\n' > "$D/u2.md"                      # was FATAL: bad byte inside ![[...]]
{ printf '# Title\n\npara with \377\376 bad bytes here\n\n'
  i=1; while [ "$i" -le 15 ]; do printf 'line %s of filler text\n' "$i"; i=$((i+1)); done
} > "$D/u3.md"                                                      # was SILENT: mid-line, far from EOF
for u in u1 u2 u3; do
  out="$("$ROOT/mirrorstone" --lint --json "$D/$u.md" 2>"$D/err-$u")"; rc=$?
  [ "$rc" -eq 0 ] && ok "18 utf8: $u exits 0 (was 255 / silent)" || bad "18 utf8: $u exit code" "rc=$rc"
  assert_contains "$out" '"code":"invalid-utf8"' "18 utf8: $u reports invalid-utf8"
  assert_contains "$out" 'byte offset(s)'        "18 utf8: $u names the byte offsets"
  [ ! -s "$D/err-$u" ] && ok "18 utf8: $u writes nothing to stderr" || bad "18 utf8: $u stderr" "$(cat "$D/err-$u")"
  if printf '%s\n' "$out" | grep -Ev '^\{"line":[0-9]+,"col":[0-9]+,"code":"[a-z0-9-]+","severity":"(warning|hint)","message":".*"\}$' | grep -q .; then
    bad "18 utf8: $u NDJSON shape" 'malformed line in output'
  else ok "18 utf8: $u output is parseable NDJSON"; fi
  # DETERMINISM: 20 consecutive runs, byte-identical output and one exit code.
  sigs="$(i=1; while [ "$i" -le 20 ]; do "$ROOT/mirrorstone" --lint --json "$D/$u.md" 2>&1; echo "rc=$?"; i=$((i+1)); done | cksum)"
  one="$("$ROOT/mirrorstone" --lint --json "$D/$u.md" 2>&1; echo "rc=$?")"
  want="$(i=1; while [ "$i" -le 20 ]; do printf '%s\n' "$one"; i=$((i+1)); done | cksum)"
  [ "$sigs" = "$want" ] && ok "18 utf8: $u is identical over 20 consecutive runs" \
    || bad "18 utf8: $u determinism" "20 runs are not all identical"
done
# the exact positions, so a regression in the offset arithmetic cannot hide
out="$("$ROOT/mirrorstone" --lint --json "$D/u3.md" 2>/dev/null)"
assert_contains "$out" '"line":3,"col":11,"code":"invalid-utf8"' '18 utf8: the finding lands on the damaged byte'
assert_contains "$out" '19, 20'                                   '18 utf8: the byte offsets are exact'
# the previously-fatal in-wikilink shape keeps scanning past the damage
out="$("$ROOT/mirrorstone" --lint --json "$D/u2.md" 2>/dev/null)"
assert_contains "$out" 'embed-unresolved' '18 utf8: scanning continues past the damaged bytes'
# and such a note now EXPORTS instead of failing its pre-pandoc pass
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_QUIET=1 \
  MIRRORSTONE_LOG="$D/ulog" "$ROOT/mirrorstone" "$D/u3.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ -s "$D/u3.pdf" ] && ok '18 utf8: an invalid-UTF-8 note still exports (U+FFFD in the PDF)' \
  || bad '18 utf8: invalid-UTF-8 note exports' "rc=$rc, see $D/ulog"
# ── the count past the reported 8, and the honesty of the wording. Only the
#    first 8 positions are located individually; the rest are counted, so the
#    message says how many follow instead of trailing a "..." off a line list
#    that may well be complete. ──
perl -e 'print "# T\n\n"; print "\xff" for 1..30; print "\n"' > "$D/m.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/m.md" 2>/dev/null)"
assert_contains     "$out" '"30 byte(s) in this file are not valid UTF-8' '18 utf8: the total count is exact past the reported 8'
assert_contains     "$out" 'the first 8 are at byte offset(s) 5, 6, 7, 8, 9, 10, 11, 12 on line(s) 3, and 22 more follow' \
  '18 utf8: the message names 8 positions and counts the rest'
assert_not_contains "$out" ', ...' '18 utf8: no bare ellipsis on the line list'

# ── and it must stay LINEAR. Locating a position costs O(remaining bytes),
#    because FB_QUIET truncates the buffer in place, so walking a whole damaged
#    file was quadratic: 38 s on this 2 MB fixture and 3 s on a 232 KB
#    CP949-encoded note — realistic legacy-Korean input — against 0.33 s and
#    0.09 s once the walk stops at 8 and the remainder decodes in one pass. The
#    ceiling is deliberately ~60x the measured time and still ~2x under the
#    broken figure, so it discriminates without being machine-sensitive.
_t18_wd() { perl -e 'my $s=shift; my $p=fork; if($p==0){ setpgrp(0,0); exec @ARGV or exit 127 } local $SIG{ALRM}=sub{ kill "TERM",-$p; waitpid $p,0; exit 124 }; alarm $s; waitpid $p,0; exit($?>>8)' "$@"; }
head -c 2097152 /dev/urandom > "$D/blob.md"
_t18_wd 20 "$ROOT/mirrorstone" --lint --json "$D/blob.md" >"$D/blob.out" 2>/dev/null; rc=$?
[ "$rc" -eq 0 ] && ok '18 utf8: a 2 MB damaged file lints in well under 20 s (the walk is not quadratic)' \
  || bad '18 utf8: invalid-utf8 walk perf' "rc=$rc (124 = exceeded the ceiling)"
assert_contains "$(head -1 "$D/blob.out")" '"code":"invalid-utf8"' '18 utf8: and it still reports the damage'
# the bulk count is arithmetic, not a substitution tally (a truncated multi-byte
# sequence is ONE substitution covering several bytes), so pin it on a fixture
# whose exact bad-byte count is known by construction: 200 lines x 10 CP949-style
# double-byte pairs, every byte of which is invalid UTF-8.
perl -e 'binmode STDOUT; print "# T\n\n"; for (1..200) { print chr(0xB0+($_%20)), chr(0xA1+($_%30)) for 1..10; print "\n" }' > "$D/cp949.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/cp949.md" 2>/dev/null)"
assert_contains "$out" '"4000 byte(s) in this file are not valid UTF-8' '18 utf8: the bulk count is exact (4000 CP949 bytes)'

# a clean file must gain nothing from any of this
printf '# T\n\n%s\n' "$KPIC" > "$D/clean.md"
out="$("$ROOT/mirrorstone" --lint --json "$D/clean.md" 2>/dev/null)"
[ -z "$out" ] && ok '18 utf8: a valid Korean note reports nothing' || bad '18 utf8: clean Korean note' "$out"
rm -f "$D"/*.pdf "$D/v/$KDIR"/*.pdf; rm -rf "$D"
