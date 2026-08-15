# v1.2.0: dark token theme for code blocks. Typst applies its DEFAULT LIGHT
# token theme when a fence has a language, so tokens rendered light-on-dark
# against the #1e1e2e block (several below WCAG AA). Fixed by embedding a
# minimal Catppuccin Mocha tmTheme via `theme: bytes(...)` — a theme FILE in
# the install dir would be unreadable under `typst --root <docdir>`.
# 1) The embedded copy must be exactly escape(assets/code-theme.tmTheme).
if perl -0777 -e '
    open my $a, "<", $ARGV[0] or exit 2; local $/; my $t = <$a>;
    $t =~ s/\\/\\\\/g; $t =~ s/"/\\"/g;
    open my $b, "<", $ARGV[1] or exit 2; my $m = <$b>;
    exit(index($m, "bytes(\"" . $t . "\")") >= 0 ? 0 : 1);
  ' "$ROOT/assets/code-theme.tmTheme" "$ROOT/md-pretty.typ"; then
  ok '27 theme: md-pretty.typ embeds exactly assets/code-theme.tmTheme'
else
  bad '27 theme: embedded theme matches asset' 'copies drifted (or asset missing)'
fi

# 2) Behavioral: a highlighted python block must use Mocha token colors, not
#    the default light theme's (e.g. its keyword red #d73948).
D="$(mktemp -d)"
{ cat "$ROOT/md-pretty.typ"
  printf '%s\n' '#raw("def f(x):\n    return \"s\" + 1", lang: "python", block: true)'
} > "$D/t.typ"
if typst compile --root "$D" "$D/t.typ" "$D/t.svg" >/dev/null 2>&1 && [ -s "$D/t.svg" ]; then
  svg="$(cat "$D/t.svg")"
  assert_contains     "$svg" 'cba6f7' '27 theme: keyword uses Mocha mauve'
  assert_contains     "$svg" 'a6e3a1' '27 theme: string uses Mocha green'
  assert_not_contains "$svg" 'd73948' '27 theme: default light-theme red is gone'
else
  bad '27 theme: svg render of a python block' 'typst compile failed'
fi
