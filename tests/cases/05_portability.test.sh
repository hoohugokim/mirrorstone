SCRIPT="$ROOT/mirrorstone"
head -1 "$SCRIPT" | grep -q '^#!/usr/bin/env bash' \
  && ok '05 portability: env-bash shebang' || bad '05 portability: shebang' "not /usr/bin/env bash"
assert_contains "$(cat "$SCRIPT")" 'nproc'                  '05 portability: nproc cpu probe'
assert_contains "$(cat "$SCRIPT")" 'getconf _NPROCESSORS_ONLN' '05 portability: getconf cpu fallback'
assert_contains "$(cat "$SCRIPT")" 'XDG_DATA_HOME'          '05 portability: XDG_DATA_HOME honored'
case "$(grep -m1 'export PATH=' "$SCRIPT")" in
  *"/usr/bin"*) ok '05 portability: PATH includes Linux dirs';;
  *)            bad '05 portability: PATH Linux dirs' "no /usr/bin in PATH export";;
esac
