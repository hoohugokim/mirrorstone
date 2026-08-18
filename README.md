<p align="center">
  <img src="assets/mirrorstone.png" width="120" alt="Mirrorstone">
</p>

# Mirrorstone

**A faithful PDF mirror of your Obsidian-style Markdown.**

Mirrorstone converts Obsidian-flavored Markdown into a polished PDF that mirrors
Obsidian's own rendering — callouts, wiki-links, math, CJK/Korean typography,
tables — via **pandoc** (with a built-in Lua AST filter) → **typst**. No
headless Electron, no Obsidian app required.

> Obsidian is volcanic glass that was historically polished into mirrors.
> Mirrorstone polishes your notes into a PDF that reflects the Obsidian look.

It operates on pandoc's parsed document tree (not fragile regex over raw text),
so math / code / links can't be corrupted by the styling passes. The runtime
stack is just **pandoc + typst** — no `python3`.

> **Note:** Mirrorstone is an independent project and is **not affiliated with
> or endorsed by Obsidian** (obsidian.md). "Obsidian-style" describes the visual
> target only.

## Features

- **Obsidian callouts** — `> [!type] Title` renders as a tinted, icon-bearing,
  accent-bordered box (note/tip/warning/question/…), including tables and lists
  inside a callout.
- **Wiki-links & image embeds** — `[[note]]`, `[[#heading]]`, `[[note|display]]`;
  `![[image.png]]` renders the image (with `![[image.png|300]]` sizing). Note
  transclusion (`![[note]]`) is not rendered — it degrades to a link.
- **Math** — inline/display `$…$` / `$$…$$`, with a fix for a pandoc→typst
  sup/sub gluing bug.
- **Highlights** — `==text==` renders as a highlighted span, as in Obsidian.
- **CJK / Korean typography** — Pretendard body font, justified body with
  first-line indent, equal-width tables so wide CJK headers don't collapse,
  zero-width breaks so long patent numbers / DOIs wrap in narrow cells.
- **Parallel batch** — multiple files convert concurrently; one bad file
  doesn't abort the rest.
- **Security-conscious** — raw typst passthrough disabled, typst root scoped to
  the document directory, render timeout, randomized temp files (see below).

## Dependencies

- **pandoc** (3.9+) — its built-in Lua 5.4 runs `obsidian.lua`; no external
  filter process.
- **typst** (0.14+) — compiles the pandoc-emitted typst source to PDF
  (`typst compile --root <doc dir>`; pandoc's `--pdf-engine` is not used).
- **Pretendard** font — the primary body/heading family. Without it the output
  falls back to system fonts (a warning is printed; bold weights may be lost).
- **perl** — pre-pandoc text pass + a portable alarm-based render timeout
  (preinstalled on macOS and on mainstream Linux distributions).
- **poppler** (`pdftotext`) — optional, only for the full test-suite assertions.
  `mirrorstone` itself never calls it; without it the PDF-text checks report as
  skipped and the rest of the suite still runs.

### macOS

```bash
brew install pandoc typst poppler          # toolchain
```

### Linux (Debian / Ubuntu / Pop!_OS)

Neither tool can come from `apt`: the archive's `pandoc` is **3.1.3** (older
than the required 3.9+, and its bundled Lua would not run `obsidian.lua`), and
`typst` is not packaged at all. Install both from upstream.

**pandoc** — latest release `.deb` from
[jgm/pandoc/releases/latest](https://github.com/jgm/pandoc/releases/latest):

```bash
PANDOC_VER=3.10.1                                  # check the link above for newer
ARCH=amd64                                         # or arm64
curl -LO "https://github.com/jgm/pandoc/releases/download/${PANDOC_VER}/pandoc-${PANDOC_VER}-1-${ARCH}.deb"
sudo dpkg -i "pandoc-${PANDOC_VER}-1-${ARCH}.deb"
```

**typst** — via cargo. Rust is not installed by default, so start with rustup:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source "$HOME/.cargo/env"                          # add to ~/.bashrc / ~/.config/fish/config.fish
cargo install --locked typst-cli                   # 0.15.1; puts `typst` in ~/.cargo/bin
```

**poppler** (optional) — `sudo apt install poppler-utils`. It is usually
already present, pulled in as a CUPS dependency.

Verify: `pandoc --version` (≥ 3.9) and `typst --version` (≥ 0.14). If `typst` is
not found, `~/.cargo/bin` is missing from your `PATH`.

`mirrorstone` also prepends `$HOME/.cargo/bin` to its own `PATH`, so it still
finds `typst` when launched from a context that never sourced a login profile
(cron, a systemd user unit, a file-manager action).

### Pretendard (both platforms)

Download from [orioncactus/pretendard](https://github.com/orioncactus/pretendard).
On macOS install the OTF/TTC via Font Book; on Linux:

```bash
mkdir -p ~/.local/share/fonts
unzip -j Pretendard-*.zip 'public/static/*.otf' -d ~/.local/share/fonts/
fc-cache -f
fc-list | grep -i pretendard                       # should print matches
```

On Linux, also `sudo apt install fonts-noto-cjk` — it provides the Noto CJK
family the stylesheet falls back to for Korean text when Pretendard is absent.

The macOS Automator Quick Action is macOS-only; everything else is cross-platform.

## Install

### Quick install (macOS + Linux)

```bash
./install.sh
```

Copies the runtime to `~/.local/share/mirrorstone/` and symlinks the CLI into
`~/.local/bin/`. Re-run after `git pull` to update; if `~/.local/bin` isn't on
your `PATH`, the script prints the line to add.

### Manual install

Copy the runtime files into `~/.local/share/mirrorstone/` (the PNG is the
Linux notification icon — optional on macOS, where notifications use the
system default):

```bash
mkdir -p ~/.local/share/mirrorstone
cp mirrorstone obsidian.lua md-pretty.typ assets/mirrorstone.png ~/.local/share/mirrorstone/
chmod +x ~/.local/share/mirrorstone/mirrorstone
```

(Optional, macOS) add a Finder **Quick Action** via Automator → "Run Shell
Script", input *as arguments*, with the body:

```bash
~/.local/share/mirrorstone/mirrorstone "$@"
```

Scope it to `net.daringfireball.markdown` + `public.plain-text` (not
`public.item`) so it only appears for Markdown/plain-text files.

## Usage

```bash
mirrorstone file1.md [file2.md ...]
mirrorstone --lint [--json] file.md    # list constructs that will read
                                       # differently in the PDF than in Obsidian
mirrorstone -- ./--weird-name.md       # everything after `--` is a file, not a flag
```

Each input produces `<stem>.pdf` next to the source file (any extension is
stripped, not just `.md`). Accepted inputs: `.md`, `.markdown`, `.mdown`,
`.txt`; anything else is skipped (with a notification + log entry) and the batch
exits non-zero. Multiple files convert **in parallel** (bounded at the core
count — `nproc` on Linux, `hw.ncpu` on macOS, `getconf` as the POSIX
fallback, else 4); a
single summary notification is shown at the end. `mirrorstone --help` /
`--version` print the version.

Mode dispatch reads the first argument, so a note whose *filename* collides with
a flag (`--lint.md`, `-V.md`) needs the standard **`--` end-of-options
terminator**: after `--`, every remaining argument is treated as a file.

**Exit codes** (identical on macOS and Linux — derived from the per-file
outcomes, not from the platform's `xargs`):

| Code | Meaning |
|---|---|
| `0` | every input converted |
| `1` | no input converted (all failed or were skipped) |
| `123` | partial batch — at least one success **and** at least one failure/skip |
| `64` | usage error (no input files) |

When the typst compile step fails, the **generated typst source is preserved**
under `$TMPDIR` as `mirrorstone-failed.XXXXXX.typ`, and its path is printed in
the failure status line and the log — typst's own error message quotes line
numbers of that generated file, so it is the thing you need to open. Nothing is
preserved when the render succeeds.

### Linting

`--lint` is advisory (exit 0 even with findings) and reports `file:line:col
message [code]`, or newline-delimited JSON with `--json` for editor integration.
Codes cover Obsidian-dialect divergences (`heading-interrupt`, `quote-interrupt`,
`task-state-nonstandard`, `embed-note`, `plugin-block`, `raw-html`,
`supsub-dialect`, `bare-url`, `comment-unpaired`, `frontmatter-kept`) plus the
math macros Obsidian's KaTeX renders and the PDF math engine cannot:

| Code | What Obsidian shows vs. the PDF |
|---|---|
| `math-mhchem` | `\ce{…}` / `\pu{…}` — mhchem is unsupported; the raw TeX is printed as text. |
| `math-substack` | `\substack{a \\ b}` mis-renders — the stacked rows collapse into the sub/superscript. |
| `math-html` | `\htmlClass` / `\htmlId` / `\href` in math — printed as raw TeX text. |
| `math-color` | `\color{…}` parses, but the color is silently dropped. |

Math rules scan inside `$…$` / `$$…$$` spans only, so the same macro in prose, a
code span, or a fenced block is never flagged. Like every other rule, the
scanner is **line-local**: a display block whose `$$` delimiters sit on their own
lines is a known miss.

### Environment overrides

| Variable | Purpose |
|---|---|
| `MIRRORSTONE_INSTALL_DIR` | Where `md-pretty.typ` + `obsidian.lua` live (default `~/.local/share/mirrorstone`). |
| `MIRRORSTONE_LOG` | Log file path (default `$TMPDIR/mirrorstone_debug.log`). |
| `MIRRORSTONE_SKIP_FONT_CHECK` | Skip the warn-only Pretendard font check. |
| `MIRRORSTONE_FONT` | Primary document font across body, headings, and callouts (default `Pretendard`). Must be visible to typst; CJK/Korean falls back automatically. E.g. `MIRRORSTONE_FONT="EB Garamond" mirrorstone notes.md`. |
| `MIRRORSTONE_QUIET` | Set to any non-empty value to suppress all OS notifications — for callers (editors, scripts) that surface progress themselves. |
| `MIRRORSTONE_VAULT_ROOT` | Opt-in: widen typst's render root from the document's directory to your vault, so vault-relative `![[images]]` resolve — and wikilink targets are kept instead of neutralized. Only set this for trees you trust (see Security). |

(`MIRRORSTONE_PAGESETUP` / `MIRRORSTONE_WORKER_LOG` are internal contracts for
the parallel `--convert-one` worker mode and are set automatically.)

## How it works

A small pre-pandoc text pass (perl) strips a BOM, strips colon-bearing YAML
front-matter, and — only when a pipe table directly follows a callout title —
inserts the blank line pandoc needs to parse it. Then pandoc runs `obsidian.lua`
over the parsed AST. The filter is four passes plus a document-level pass:

1. **callouts** — `> [!type] Title` blockquotes → a trusted
   `#callout("type", "Title")[ … ]` typst block. The body keeps its parsed AST
   (lists stay lists); `SoftBreak`s become `LineBreak`s except inside list
   items. `type`/`title` are escaped for the typst string context.
2. **wiki-links** — `[[note]]`, `[[#heading]]`, `[[note|display]]` →
   `Link(display, ".")`, matched across the `Str`/`Space` run pandoc produces
   (adjacent CJK wiki-links handled).
3. **ZWSP hyphen-breaking** — inserts `U+200B` between digit-hyphen-digit in
   prose. Descent is halted into `Link` / `Code` / `Math`, and URL-shaped tokens
   are skipped, so link text, URL targets, code, and math are never touched.
4. **math sup/sub repair** — after a `_`/`^` argument on a grouped base followed
   by a letter or `\command`, insert an empty group `{}` so pandoc's typst
   writer keeps the separating space (otherwise `(1-1/n)^n \to` glues into
   `^narrow` and FATALs). Math-only.
5. **filename → H1** — document-level: if the document doesn't begin with a
   level-1 header, prepend one from the filename. The filename is passed as a
   **custom `mirrorstonefile` metadata key** (not pandoc's `title`, which the
   standalone template would render as an unwanted title page).

`md-pretty.typ` carries the styling: Obsidian accent colors, callout boxes,
equal-width table rebuild, italic-capable emphasis fallback, monochrome callout
icons, justified Korean body typography, code/quote styling. It also shadows
typst's `mat` to repair one writer/engine mismatch: pandoc emits
`mat(delim: "||", …)` for `\begin{vmatrix}` and `\begin{Vmatrix}`, and typst
rejects a two-character delimiter outright — so a note holding a determinant or
a norm used to abort the whole render. The shim maps that one value to the `‖`
symbol and forwards every other delimiter (including `none`, an
`(open, close)` pair, and nested `mat`) untouched. Since pandoc conflates the
two environments, a determinant also renders with `‖`.

## Security posture

Threat model: users convert `.md` files that may be downloaded / untrusted,
often via a Finder Quick Action whose working directory was `$HOME`.

- **Raw typst passthrough is disabled** (`…-raw_attribute`), so an input fenced
  block like ` ```{=typst} #read("~/.ssh/id_rsa") ``` ` is **not** turned into a
  raw typst node — untrusted input cannot inject typst. Mirrorstone's own
  callouts are unaffected: they are `RawBlock("typst", …)` nodes *constructed by
  the filter after parsing*, which bypass the disabled reader extension.
- **Typst root scoped to the document's directory** — the compile step runs
  `typst compile --root <doc dir>` (all other paths absolute), so a note's own
  relative `#image` resolves but the home tree is unreachable. Setting
  `MIRRORSTONE_VAULT_ROOT` widens that root to the vault you name — a
  deliberate, opt-in trade: vault-relative embeds resolve, and any note in
  that vault can now reference any file under it.
- **Render timeout** — each conversion step (the pandoc pass, then the typst
  render) is wrapped in a portable perl-alarm timeout.
- **Randomized temp files** — `mktemp` trailing-`X` templates with a `|| die`
  guard (also enabling safe parallel workers).

## Running the tests

```bash
tests/run.sh
```

Dependency-light bash. It combines **golden AST assertions** (feed a markdown
string through `pandoc --lua-filter=obsidian.lua -t native` and assert on the
node tree — wiki-links, ZWSP placement, callout emission, H1 injection, the
prepass callout-table rule, …) with **end-to-end smokes** (run the real
`mirrorstone` on self-contained fixtures and assert a non-empty PDF; where
`pdftotext` is available, assert math / table cells / body survive and secrets
do not leak — the raw-typst exfil guard, BOM / colon-YAML stripping,
non-markdown skipping, an in-callout table, and a parallel batch with a bad
file).

## License

[MIT](LICENSE) © 2026 Hoo Hugo Kim.

## Acknowledgements

[pandoc](https://pandoc.org) · [typst](https://typst.app) ·
[Pretendard](https://github.com/orioncactus/pretendard). Visual target inspired
by [Obsidian](https://obsidian.md)'s PDF export (unaffiliated).
