// md-pretty.typ — Obsidian-style PDF styling for Mirrorstone
// Injected via pandoc --include-in-header.
//
// The rich callouts below are driven by the pandoc Lua filter (obsidian.lua),
// which emits `#callout("type", "Title")[ body ]` as a filter-constructed
// RawBlock("typst", …). The `callout()` function and `_callout_styles` map
// (type → accent color + icon) live here; only the producer is the AST filter.
//
// Design rationale — the portable "why" behind the non-obvious choices:
//   • Fonts: Pretendard static family (100–900 weight files) for body,
//     headings, and code fallback. The Pretendard *variable* build registers
//     only weight 400 with Typst (variable axes unsupported), so "bold"
//     silently fell back to Regular; the static family exposes all nine real
//     weights. Apple SD Gothic Neo stays only as a heading/code fallback for
//     when Pretendard is missing — it is not required.
//   • Tables: equal-width rebuild via `#show table`; the column-spec rewrite
//     returns the figure unchanged unless pandoc emits `int` or `array`, so
//     `auto`/unknown specs are never collapsed to a single column.
//   • Inline code: rendered with `highlight` (breakable), not `box` (atomic).
//     Snippets longer than `_inline_code_break_threshold` get ZWSP break
//     opportunities injected after `_ / . , {` so long backticked paths can
//     wrap inside narrow table cells; shorter snippets stay byte-exact for
//     copy-paste fidelity.
//   • Typography: justified body + 1em first-line indent (set on `#set par`
//     in the --include-before-body file, see mirrorstone). This header adds
//     the suppression rules so the indent does NOT apply inside list items,
//     table cells, blockquote bodies, or code blocks; code blocks also
//     re-disable justification to preserve monospace alignment.
//   • Spacing: nested-list inter-item gap pinned to the body leading (0.95em)
//     so items inside callouts are as tight as top-level ones; sticky headings
//     avoid a widow heading at a page bottom; heading→list/quote breathing
//     comes from the heading block's own `below:`.
//
// Design targets (sampled from Obsidian PDF export):
//   accent blue  #2F80F1  — H3/H4, links, wiki-links
//   bold pink    #FF82B2  — strong (**text**)
//   bq border    #5C96E8  — blockquote left border
//   bq bg        #f6f9ff  — blockquote tint
//
// Page geometry (margins, page numbering) is overridden via the
// `--include-before-body` file in mirrorstone — it must run inside conf()'s
// body scope to win over pandoc's hardcoded `margin: (x: 1.25in, y: 1.25in)`.
// Do NOT put `#set page(...)` in this header file; it will be shadowed.

// Inline-code chip: paths longer than this get ZWSP break opportunities
// injected at `_`, `/`, `.`, `,`, `{` so they wrap inside narrow table
// cells. Short snippets (≤ threshold) stay byte-exact for copy-paste.
// Raise to keep more snippets byte-exact; lower to wrap more aggressively.
#let _inline_code_break_threshold = 25

// ── Configurable primary font (MIRRORSTONE_FONT) ──
// Threaded in by the CLI via `typst compile --input mirrorstone-font=…`
// (default Pretendard). `_primary` heads the text chain; the Pretendard + CJK +
// Latin fallbacks behind it keep Korean/coverage intact even for a Latin-only
// choice.
#let _primary = sys.inputs.at("mirrorstone-font", default: "Pretendard")

// ── Platform-scoped fallbacks (mirrorstone-os) ──
// The CLI passes the running OS (uname → "macos"/"linux"; "any" when unknown or
// for a bare `typst compile`). `_on(mac, linux)` names ONLY the current platform's
// fallback families, so Typst no longer warns about the OTHER platform's fonts —
// which can never resolve here anyway. (Previously one chain listed both, which
// always rendered correctly but emitted "unknown font family" noise per missing
// family.) "any" keeps both, so the stylesheet still renders everywhere without
// the CLI. A font genuinely missing on THIS platform still warns — the signal
// worth keeping (e.g. a Latin-only MIRRORSTONE_FONT, or Pretendard not installed).
#let _os = sys.inputs.at("mirrorstone-os", default: "any")
#let _on(mac, linux) = if _os == "macos" { mac } else if _os == "linux" { linux } else { mac + linux }

// CJK family first within each platform set so Korean resolves before the
// Latin-only fallback. Pretendard (cross-platform, the bundled font) stays ahead
// of both so it wins whenever installed.
#let _textstack = (_primary, "Pretendard") + _on(
  ("Apple SD Gothic Neo", "Helvetica Neue"),
  ("Noto Sans CJK KR", "DejaVu Sans"),
)

#let _accent      = rgb("#2F80F1")
#let _accent_soft = rgb("#93b4f5")
#let _bold_pink   = rgb("#FF82B2")
#let _bq_border   = rgb("#5C96E8")
#let _bq_bg       = rgb("#f6f9ff")
#let _ink         = rgb("#1a1a1a")
#let _ink_dim     = rgb("#333")
#let _rule_soft   = rgb("#ddd")
#let _rule_hard   = rgb("#222")
#let _tbl_line    = rgb("#d0d0d0")

// Body text color. (Paragraph rhythm — leading/spacing — is set in the
// --include-before-body file since pandoc's conf() overrides top-level
// `set par` calls; same reason the page margin override lives there.)
#set text(fill: _ink)

// ── Obsidian callouts ──
// Driven by obsidian.lua's BlockQuote handler, which converts `> [!type] Title`
// + body into a filter-built `#callout("type", "Title")[ body ]`. Each type maps to an accent
// color + a monochrome icon glyph (chosen to render under Pretendard's
// fallback chain). The box uses a tinted background (accent lightened),
// a colored left border, a colored icon+title header, and generous
// padding — matching Obsidian's PDF export. Unknown types fall back to
// the `note` style.
#let _callout_styles = (
  note:      (rgb("#448aff"), "✎"),
  info:      (rgb("#448aff"), "ⓘ"),
  todo:      (rgb("#448aff"), "◉"),
  abstract:  (rgb("#00b8d4"), "❝"),
  summary:   (rgb("#00b8d4"), "❝"),
  tldr:      (rgb("#00b8d4"), "❝"),
  tip:       (rgb("#00bfa5"), "★"),
  hint:      (rgb("#00bfa5"), "★"),
  important: (rgb("#00bfa5"), "★"),
  success:   (rgb("#00c853"), "✓"),
  check:     (rgb("#00c853"), "✓"),
  done:      (rgb("#00c853"), "✓"),
  question:  (rgb("#e6a700"), "？"),
  help:      (rgb("#e6a700"), "？"),
  faq:       (rgb("#e6a700"), "？"),
  warning:   (rgb("#ff9100"), "⚠"),
  caution:   (rgb("#ff9100"), "⚠"),
  attention: (rgb("#ff9100"), "⚠"),
  failure:   (rgb("#ff5252"), "✗"),
  fail:      (rgb("#ff5252"), "✗"),
  missing:   (rgb("#ff5252"), "✗"),
  danger:    (rgb("#ff1744"), "‼"),
  error:     (rgb("#ff1744"), "‼"),
  bug:       (rgb("#f50057"), "✗"),
  example:   (rgb("#7c4dff"), "≡"),
  quote:     (rgb("#9e9e9e"), "❝"),
  cite:      (rgb("#9e9e9e"), "❝"),
)

#let callout(ctype, title, body) = {
  let (accent, icon) = _callout_styles.at(ctype, default: (rgb("#448aff"), "✎"))
  // Callout body is upright (not italic) and not first-line-indented,
  // matching Obsidian; suppress the global page-setup indent here.
  set par(first-line-indent: 0pt)
  block(
    width: 100%,
    fill: accent.lighten(89%),
    stroke: (left: 3pt + accent),
    radius: 4pt,
    inset: (x: 1em, y: 0.8em),
    above: 1em, below: 1em,
  )[
    #block(below: 0.85em,
      text(font: _textstack, fill: accent, weight: 700, size: 10.5pt)[#icon~~#title])
    #body
  ]
}

// ── Headings ──
// `sticky: true` on every heading block keeps the heading attached to the
// following block — prevents a heading from being orphaned at the page
// bottom with its content pushed to the next page. Headings use the same
// `Pretendard` static family as body text — the static cut ships separate
// 700/800/900 weight files that Typst registers individually, so the
// heading weights below take effect (the variable Pretendard variants
// would silently fall back to Regular).
// Heading `below:` values are tuned so that heading→top-level-list has
// a clearly visible gap (~1.5em) WITHOUT a list/enum show-rule wrapper
// (the wrapper would also fire on nested lists and oversize them).
#let _heading_font = _textstack

#show heading.where(level: 1): it => {
  set text(font: _heading_font, size: 20pt, weight: 800, fill: rgb("#111"))
  block(above: 0pt, below: 1em, sticky: true)[
    #it.body
    #v(-0.15em)
    #line(length: 100%, stroke: 2pt + _rule_hard)
  ]
}

#show heading.where(level: 2): it => {
  set text(font: _heading_font, size: 16pt, weight: 800, fill: rgb("#111"))
  block(above: 1.6em, below: 1em, sticky: true)[
    #it.body
    #v(-0.1em)
    #line(length: 100%, stroke: 0.75pt + _rule_soft)
  ]
}

#show heading.where(level: 3): it => {
  set text(font: _heading_font, size: 13pt, weight: 700, fill: _accent)
  block(above: 1.4em, below: 1.2em, sticky: true, it.body)
}

#show heading.where(level: 4): it => {
  set text(font: _heading_font, size: 11.5pt, weight: 700, fill: _accent)
  block(above: 1.1em, below: 0.9em, sticky: true, it.body)
}

#show heading.where(level: 5): set text(font: _heading_font, size: 11pt, weight: 700, fill: rgb("#444"))
#show heading.where(level: 6): set text(font: _heading_font, size: 10pt, weight: 700, fill: rgb("#666"))

// ── Strong (bold) → Obsidian coral pink ──
#show strong: it => text(weight: "bold", fill: _bold_pink, it.body)

// ── Emphasis ──
// Pretendard has no italic cut and Typst won't synthesize oblique, so emphasis
// was rendering upright. Fall back to an italic-capable Latin family; Korean
// stays Pretendard (upright, as Korean emphasis conventionally is).
#show emph: it => text(font: (_primary, "Pretendard") + _on(("Times New Roman",), ("Liberation Serif", "Noto Serif CJK KR")), style: "italic", it.body)

// ── Links (covers real links AND wiki-links after preprocessing) ──
#show link: it => {
  set text(fill: _accent)
  underline(stroke: 0.5pt + _accent_soft, offset: 2pt, it)
}

// ── Math: matrix delimiter shim (v1.3.0) ──
// pandoc's typst writer maps LaTeX matrix environments to `mat(delim: …)`:
//   pmatrix → "("   bmatrix → "["   Bmatrix → "{"
//   vmatrix → "||"  Vmatrix → "||"  matrix/smallmatrix → no mat() at all
// but typst's `delim` takes ONE character (or a symbol, `none`, or an
// (open, close) pair), so the two-character "||" aborts the whole render with
// `expected exactly one character` — a user-reported FATAL for any note holding
// a determinant or a norm. Shadowing `mat` here maps that single bad value onto
// the ‖ symbol and forwards everything else — including `none`, an (open,
// close) array, `augment:`, and nested `mat` calls — untouched, so this is a
// pure repair with no styling opinion.
//
// Note the loss of information upstream: pandoc 3.10.2 emits "||" for BOTH
// vmatrix (single bar, determinant) and Vmatrix (double bar, norm), so a
// determinant renders with ‖ here. Rendering IS the fix relative to a fatal
// abort; if pandoc ever distinguishes them, this maps "|" through unchanged
// already. tests/cases/31_math_matrices.test.sh carries a canary that fails if
// a future pandoc introduces a different multi-character delim.
#let mat(delim: "(", ..args) = math.mat(
  delim: if delim == "||" { math.bar.v.double } else { delim },
  ..args,
)

// ── Code (inline + block) ──
// Korean inside `backticks` must have a font fallback — SF Mono / JetBrains
// Mono / Fira Code have no Hangul glyphs, so Typst falls back to a default
// serif that renders Korean as boxes or unstyled text. Adding `Pretendard`
// at the end keeps Korean legible inside code spans, in the same family as
// body text. Mono family first per platform, then Pretendard + the platform's
// mono-CJK family. Platform-scoped via `_on` for the same warning-suppression
// reason as `_textstack` above.
#let _codefont = _on(("Menlo",), ("DejaVu Sans Mono",)) + ("Pretendard",) + _on(
  ("Apple SD Gothic Neo",),
  ("Noto Sans Mono CJK KR",),
)

// Inline code chip.
//   1) `highlight` (NOT `box`) so long inline code can break across lines —
//      `box` is atomic and overflows narrow table cells.
//   2) For inline code longer than 25 chars (typically file paths), inject
//      U+200B (zero-width space) after each `_`, `/`, `.`, `,`, `{` so
//      Typst's line-breaker has somewhere to break. Latin-monospace text
//      has no native break opportunities at these chars; without ZWSPs
//      `highlight` is still inseparable. Short identifiers (≤ 25 chars)
//      stay ZWSP-free to preserve copy-paste byte fidelity for snippets
//      like `null`, `pid`, `mfc_fail_safe_v1.py`. The 25-char threshold
//      skips most identifiers but catches typical path overflows.
#show raw.where(block: false): it => {
  let body = it.text
  if body.clusters().len() > _inline_code_break_threshold {
    body = body.replace(regex("[_/.,{]"), m => m.text + "\u{200B}")
  }
  highlight(
    fill: rgb("#f3f4f6"),
    extent: 1.5pt,
    radius: 3pt,
    text(font: _codefont, size: 9.5pt, fill: rgb("#d6336c"), body),
  )
}

// v1.2.0: dark token theme for highlighted code. Typst applies its DEFAULT
// LIGHT token theme whenever a fence carries a language, so tokens rendered
// light-palette-on-dark against the #1e1e2e block below (several under WCAG
// AA). Embedded as bytes(...) because a theme FILE in the install dir is
// unreadable under `typst --root <docdir>`. SOURCE OF TRUTH:
// assets/code-theme.tmTheme (minimal Catppuccin Mocha, MIT) — edit THAT and
// re-embed; tests/cases/27_code_theme.test.sh fails if the copies drift.
// Inline code is unaffected: markdown code spans carry no language, so the
// theme never fires there and the #d6336c chip styling below still rules.
#let _code_theme = bytes("<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<!--
  Catppuccin Mocha, Mirrorstone-minimal cut.
  Palette and scope mapping from https://github.com/catppuccin/bat (MIT,
  Copyright (c) 2021 Catppuccin); reduced to the general-purpose scopes only —
  the full upstream theme is ~66 KB of language-specific scopes that typst's
  bundled grammars rarely emit. This file is the SOURCE OF TRUTH; a
  string-escaped copy is embedded in md-pretty.typ as `theme: bytes(...)`
  (typst cannot read a theme FILE from the install dir: `-\\-root` is scoped to
  the document's directory). tests/cases/27_code_theme.test.sh asserts the two
  copies never drift.
-->
<plist version=\"1.0\">
<dict>
  <key>name</key><string>Catppuccin Mocha (Mirrorstone minimal)</string>
  <key>uuid</key><string>b3f7c9d1-52ee-4ec8-9f0a-5c1e2e0d6f4a</string>
  <key>settings</key>
  <array>
    <dict>
      <key>settings</key>
      <dict>
        <key>background</key><string>#1e1e2e</string>
        <key>foreground</key><string>#cdd6f4</string>
        <key>caret</key><string>#f5e0dc</string>
        <key>selection</key><string>#9399b240</string>
      </dict>
    </dict>
    <dict>
      <key>name</key><string>Text and variables</string>
      <key>scope</key><string>text, source, variable.other.readwrite, punctuation.definition.variable</string>
      <key>settings</key><dict><key>foreground</key><string>#cdd6f4</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Punctuation</string>
      <key>scope</key><string>punctuation</string>
      <key>settings</key><dict><key>foreground</key><string>#9399b2</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Comments</string>
      <key>scope</key><string>comment, punctuation.definition.comment</string>
      <key>settings</key><dict><key>foreground</key><string>#9399b2</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Strings</string>
      <key>scope</key><string>string, punctuation.definition.string</string>
      <key>settings</key><dict><key>foreground</key><string>#a6e3a1</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Escape characters</string>
      <key>scope</key><string>constant.character.escape</string>
      <key>settings</key><dict><key>foreground</key><string>#f5c2e7</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Numbers and static constants</string>
      <key>scope</key><string>constant.numeric, variable.other.constant, entity.name.constant, constant.language.boolean, constant.language.false, constant.language.true</string>
      <key>settings</key><dict><key>foreground</key><string>#fab387</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Keywords and storage</string>
      <key>scope</key><string>keyword, keyword.operator.word, keyword.operator.new, storage.type, storage.modifier, support.type.primitive, punctuation.definition.keyword</string>
      <key>settings</key><dict><key>foreground</key><string>#cba6f7</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Operators and accessors</string>
      <key>scope</key><string>keyword.operator, punctuation.accessor, punctuation.separator.key-value, punctuation.definition.tag</string>
      <key>settings</key><dict><key>foreground</key><string>#94e2d5</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Functions</string>
      <key>scope</key><string>entity.name.function, meta.function-call.method, support.function, variable.function</string>
      <key>settings</key><dict><key>foreground</key><string>#89b4fa</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Types, classes, namespaces, attributes</string>
      <key>scope</key><string>entity.name.class, entity.name.type, entity.name.struct, entity.name.enum, entity.name.namespace, entity.other.inherited-class, support.class, support.type, meta.type, entity.other.attribute-name</string>
      <key>settings</key><dict><key>foreground</key><string>#f9e2af</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Function parameters</string>
      <key>scope</key><string>variable.parameter, meta.function.parameters</string>
      <key>settings</key><dict><key>foreground</key><string>#eba0ac</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Builtins and language constants</string>
      <key>scope</key><string>constant.language, support.function.builtin, variable.language.this, variable.language.super</string>
      <key>settings</key><dict><key>foreground</key><string>#f38ba8</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Markup tags</string>
      <key>scope</key><string>entity.name.tag</string>
      <key>settings</key><dict><key>foreground</key><string>#89b4fa</string></dict>
    </dict>
    <dict>
      <key>name</key><string>Invalid</string>
      <key>scope</key><string>invalid, invalid.illegal</string>
      <key>settings</key><dict><key>foreground</key><string>#f38ba8</string></dict>
    </dict>
  </array>
</dict>
</plist>
")
#set raw(theme: _code_theme)

// Code blocks must keep monospace alignment — re-disable the global
// `justify: true` and `first-line-indent: 1em` from the page setup.
#show raw.where(block: true): it => {
  set par(justify: false, first-line-indent: 0pt)
  block(
    width: 100%,
    fill: rgb("#1e1e2e"),
    inset: 1em,
    radius: 6pt,
    text(font: _codefont, size: 9pt, fill: rgb("#cdd6f4"), it),
  )
}

// ── Blockquote → Obsidian callout style ──
// `above: 1em` ensures a visible gap when the previous block has no
// `below:` of its own (typically a list or paragraph). A preceding
// heading still dominates via its larger heading.below (≥1em for H3/H4),
// so heading→quote spacing is driven by the heading, not this value —
// which keeps that pairing tight relative to table→quote / list→quote.
// Blockquote bodies are typically a single short paragraph; the global
// first-line-indent would shift the visible left edge by 1em, breaking
// the visual alignment with the colored left border. Suppress it.
#show quote.where(block: true): it => {
  set par(first-line-indent: 0pt)
  block(
    above: 1em,
    below: 0.8em,
    width: 100%,
    fill: _bq_bg,
    stroke: (left: 3pt + _bq_border),
    inset: (x: 1em, y: 0.55em),
    radius: 2pt,
    text(fill: _ink_dim, style: "italic", it.body),
  )
}

// ── Lists ──
// No `#show list:` / `#show enum:` wrapper. A wrapper with a generous
// `above:` correctly separates a top-level list from a preceding
// heading, but it ALSO fires on nested lists — wrapping `- child` under
// a `1. parent` item with the same generous gap, which looks wrong.
// Heading→list breathing instead comes from heading.below; nested lists
// keep Typst's default tight spacing with their parent item.
//
// Suppress the global first-line-indent on every list item — an indented
// first line on a bulleted/numbered item shifts the text away from the
// marker and looks broken. Justification stays on (Korean prose
// convention); the marker is wide enough that justify doesn't deform
// short list items.
#show list.item: set par(first-line-indent: 0pt)
#show enum.item: set par(first-line-indent: 0pt)

// Pin list/enum block spacing to the body leading. A nested list (e.g.
// sub-items under a `- 연사:` parent, common inside Obsidian callouts)
// otherwise inherits block spacing of par.spacing (1em) between its
// items, opening a visible gap that top-level items don't have. Setting
// the list's block spacing to the body leading (0.95em) keeps nested
// items as tight as top-level ones. This also governs the list's outer
// gap, but 0.95em ≈ the previous 1em default so surrounding rhythm is
// unchanged. (Heading→list breathing still comes from heading.below.)
#show list: set block(spacing: 0.95em)
#show enum: set block(spacing: 0.95em)

// ── Horizontal rule (pandoc emits `#horizontalrule` — we define it) ──
#let horizontalrule = block(above: 1.4em, below: 1.4em,
  line(length: 100%, stroke: 0.5pt + _rule_soft))

// ── Tables ──
// Force equal-fraction columns so CJK headers don't collapse to 1-char-per-line.
// Pandoc's typst writer emits #table(columns: N, ...) — we rewrite the columns
// arg so all cells share width regardless of the pipe-table dash-count hints.
// Wide CJK tables (e.g. the 8-column KIER bibliography) need a smaller cell
// font + gridlines to wrap legibly within narrow columns; mirrorstone also
// inserts zero-width spaces after digit-hyphens so patent numbers
// (10-2012-0097335) break at hyphens.
//
// If pandoc ever emits `columns: auto` (or anything non-int / non-array),
// we leave it untouched rather than collapsing to a single column.
// Equal-fraction columns so wide CJK tables don't collapse. A `set` rule can't
// override pandoc's explicit `columns:` arg, so we REBUILD the table element.
// Recursion guard: once columns are all 1fr we pass through unchanged.
#show table: it => {
  let n = if type(it.columns) == int { it.columns } else if type(it.columns) == array { it.columns.len() } else { 0 }
  let already = type(it.columns) == array and it.columns.len() > 0 and it.columns.all(c => c == 1fr)
  if n == 0 or already {
    it
  } else {
    table(columns: (1fr,) * n, align: it.align, ..it.children)
  }
}

#set table(
  stroke: 0.5pt + _tbl_line,
  inset: (x: 0.55em, y: 0.5em),
)

#show table.cell: set text(size: 9pt)
#show table.cell: set par(justify: false, leading: 0.55em, first-line-indent: 0pt)
#show table.cell.where(y: 0): set text(weight: 700)

// Tables are wrapped in `#figure(..., kind: table)` by pandoc. The figure
// block has no default outer spacing, so a table directly abutting a
// following blockquote or heading has zero visual gap. Give table figures
// generous above/below spacing matching Obsidian's rhythm.
#show figure.where(kind: table): set block(above: 1.2em, below: 1.2em)

// ── Footnotes ──
#show footnote.entry: set text(size: 9.5pt, fill: rgb("#555"))
#show footnote.entry: set par(first-line-indent: 0pt)
