# The (1-1/n)^n \to 1 limit must compile to a PDF (regression: v1.x FATAL'd).
D="$(mktemp -d)"
printf 'Limit: $(1-1/n)^n \\to 1$ holds.\n' > "$D/m.md"
MIRRORSTONE_INSTALL_DIR="$ROOT" MIRRORSTONE_SKIP_FONT_CHECK=1 MIRRORSTONE_LOG="$D/log" \
  "$ROOT/mirrorstone" "$D/m.md" >/dev/null 2>&1
if [ -s "$D/m.pdf" ]; then ok '30 math: (1-1/n)^n limit renders to a PDF'; \
  else bad '30 math: (1-1/n)^n limit renders to a PDF' "no PDF (see $D/log)"; fi

# Simple sup/sub unaffected at the AST level (still valid math).
out="$(native 'Energy $E=mc^2$ today.')"
assert_contains "$out" 'Math' '30 math: simple math still a Math node'
