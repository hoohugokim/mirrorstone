#!/usr/bin/env bash
# Mirrorstone installer — copies the runtime into the data dir and puts the CLI
# on PATH. Idempotent; safe to re-run after `git pull`. Works on macOS + Linux.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/mirrorstone"
BIN_DIR="$HOME/.local/bin"

echo "Mirrorstone installer"
echo "  source:   $SRC"
echo "  data dir: $DATA_DIR"
echo "  bin dir:  $BIN_DIR"

mkdir -p "$DATA_DIR" "$BIN_DIR"
cp "$SRC/mirrorstone" "$SRC/obsidian.lua" "$SRC/md-pretty.typ" "$DATA_DIR/"
[ -f "$SRC/assets/mirrorstone.png" ] && cp "$SRC/assets/mirrorstone.png" "$DATA_DIR/"   # Linux notify-send icon
chmod +x "$DATA_DIR/mirrorstone"
ln -sf "$DATA_DIR/mirrorstone" "$BIN_DIR/mirrorstone"
echo "  installed: $BIN_DIR/mirrorstone -> $DATA_DIR/mirrorstone"

# PATH check (warn only — never edit rc files).
case ":$PATH:" in
  *":$BIN_DIR:"*) : ;;
  *) case "${SHELL:-}" in *zsh) rc="$HOME/.zshrc";; *bash) rc="$HOME/.bashrc";; *) rc="$HOME/.profile";; esac
     echo "  NOTE: $BIN_DIR is not on your PATH. Add this to $rc:"
     echo "        export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

# Dependency check (warn only — install completes regardless).
osname="$(uname -s)"
for c in pandoc typst perl; do
  if ! command -v "$c" >/dev/null 2>&1; then
    echo "  WARNING: '$c' not found."
    case "$osname" in
      Darwin) echo "           macOS: brew install $c" ;;
      *)      echo "           Linux: install $c (apt: sudo apt install $c, or an official release binary)" ;;
    esac
  fi
done

# Font check (warn only).
if command -v fc-list >/dev/null 2>&1; then
  case "$(fc-list 2>/dev/null || true)" in
    *[Pp]retendard*) : ;;
    *) echo "  NOTE: Pretendard not found (output falls back to other fonts)."
       echo "        Install it from https://github.com/orioncactus/pretendard" ;;
  esac
fi
echo "Done."
