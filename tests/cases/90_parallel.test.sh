D="$(mktemp -d)"
for i in 1 2 3 4; do printf '# Doc %s\n\nbody %s\n' "$i" "$i" > "$D/d$i.md"; done
# A guaranteed-failing input (missing file). The plan originally used a non-UTF-8
# byte file, but pandoc on this platform silently falls back to latin1 and still
# produces a PDF, so that file does NOT fail here — making the "non-zero exit"
# assertion untestable. A missing path is environment-independent: convert_one
# returns 1 (SKIP not found), which the parallel fan-out must aggregate into a
# non-zero batch exit while the 4 good files still convert.
BAD="$D/does-not-exist.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/d1.md" "$D/d2.md" "$BAD" "$D/d3.md" "$D/d4.md" >/dev/null 2>&1; rc=$?
made=0; for i in 1 2 3 4; do [ -s "$D/d$i.pdf" ] && made=$((made+1)); done
[ "$made" -eq 4 ] && ok '90 parallel: all 4 good files converted despite a bad one' || bad '90 parallel: good files converted' "only $made/4 (see $D/log)"
[ "$rc" -ne 0 ] && ok '90 parallel: batch exits non-zero when a file fails' || bad '90 parallel: non-zero on failure' "rc=$rc"
