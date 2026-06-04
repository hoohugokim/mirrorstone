INSTALLER="$ROOT/install.sh"
if [ ! -f "$INSTALLER" ]; then
  bad '92 install: install.sh exists' "missing"
else
  ok '92 install: install.sh exists'
  H="$(mktemp -d)"
  HOME="$H" XDG_DATA_HOME="$H/.local/share" bash "$INSTALLER" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] && ok '92 install: runs clean (exit 0)' || bad '92 install: exit 0' "rc=$rc"
  [ -f "$H/.local/share/mirrorstone/mirrorstone" ] && ok '92 install: CLI copied to data dir' || bad '92 install: CLI copy' "no CLI in data dir"
  [ -f "$H/.local/share/mirrorstone/md-pretty.typ" ] && ok '92 install: stylesheet copied' || bad '92 install: style copy' "no md-pretty.typ"
  [ -f "$H/.local/share/mirrorstone/mirrorstone.png" ] && ok '92 install: notification icon copied' || bad '92 install: icon copy' "no mirrorstone.png in data dir"
  [ -L "$H/.local/bin/mirrorstone" ] && ok '92 install: symlink in ~/.local/bin' || bad '92 install: symlink' "no ~/.local/bin/mirrorstone"
  HOME="$H" XDG_DATA_HOME="$H/.local/share" bash "$INSTALLER" >/dev/null 2>&1 \
    && ok '92 install: idempotent re-run' || bad '92 install: idempotent' "second run failed"
fi
