# v1.3.0 — batch exit normalization. The batch status used to be whatever
# `xargs` returned, and BSD xargs (macOS) and GNU xargs disagree: GNU reports
# 123 when a child exits 1-125, BSD reports 1. Callers that special-case "some
# files failed" therefore saw a different code per platform. The status is now
# DERIVED from the worker log: any failure with ≥1 success → 123, all failed →
# 1, all good → 0 — identical on both platforms.
D="$(mktemp -d)"
for i in 1 2 3; do printf '# Doc %s\n\nbody %s\n' "$i" "$i" > "$D/g$i.md"; done

MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-ok" \
  "$ROOT/mirrorstone" "$D/g1.md" "$D/g2.md" "$D/g3.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && ok '98 exit-codes: all-good batch exits 0' || bad '98 exit-codes: all-good' "rc=$rc (want 0)"

MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-part" \
  "$ROOT/mirrorstone" "$D/g1.md" "$D/nope.md" "$D/g2.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 123 ] && ok '98 exit-codes: partial batch exits 123 (was 1 on BSD xargs)' \
  || bad '98 exit-codes: partial batch' "rc=$rc (want 123)"

MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-all" \
  "$ROOT/mirrorstone" "$D/nope1.md" "$D/nope2.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 1 ] && ok '98 exit-codes: all-fail batch exits 1' || bad '98 exit-codes: all-fail' "rc=$rc (want 1)"

# a single failing file is "all failed", not "partial"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-one" \
  "$ROOT/mirrorstone" "$D/nope3.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 1 ] && ok '98 exit-codes: lone failing file exits 1' || bad '98 exit-codes: lone failure' "rc=$rc (want 1)"

# a skipped (non-markdown) input counts as a failure for the batch status
printf 'x\n' > "$D/n.bin"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log-skip" \
  MIRRORSTONE_QUIET=1 "$ROOT/mirrorstone" "$D/g1.md" "$D/n.bin" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 123 ] && ok '98 exit-codes: SKIP counts toward the batch status' || bad '98 exit-codes: skip' "rc=$rc (want 123)"
