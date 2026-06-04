SCRIPT="$ROOT/mirrorstone"
assert_contains "$(cat "$SCRIPT")" 'notify-send -i' '94 icon: Linux notifications use a custom icon'
[ -f "$ROOT/assets/mirrorstone.png" ] && ok '94 icon: assets/mirrorstone.png present' || bad '94 icon: asset' "missing assets/mirrorstone.png"
