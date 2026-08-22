# Mirrorstone — Linux smoke test (Pop!_OS / Ubuntu / Debian)

Manual acceptance checklist for running Mirrorstone headlessly on Linux. Complements
the automated `tests/run.sh`; covers the platform-specific things a macOS dev box can't
exercise (the Linux font fallback, the installer, BSD↔GNU divergences).

Commands assume `apt`; translate to dnf/pacman as needed. Run from the repo root.
Tick each box; if a step fails, capture the command's full output.

---

## 0. Prerequisites

```bash
# Toolchain
pandoc --version | head -1     # need 3.9+  (distro build is often older → use the
                               #             official .deb from github.com/jgm/pandoc/releases)
typst --version                # need 0.14+ (release binary, `cargo install typst-cli`, or snap)
perl --version | sed -n 2p     # preinstalled
sudo apt install poppler-utils # pdftotext/pdffonts — used by the suite + checks below

# Fonts
#  Pretendard (primary): download the OTF/TTF, then:
mkdir -p ~/.local/share/fonts && cp /path/to/Pretendard*.{otf,ttf} ~/.local/share/fonts/ 2>/dev/null
sudo apt install fonts-noto-cjk   # Korean fallback
fc-cache -f
fc-list | grep -i -E 'pretendard|noto sans cjk kr|dejavu sans' | sort -u   # confirm all three
```

- [ ] pandoc ≥ 3.9, typst ≥ 0.14, perl, poppler-utils all present
- [ ] `fc-list` shows Pretendard, Noto Sans CJK KR, and DejaVu Sans

---

## 1. Install

```bash
./install.sh
mirrorstone --version          # → "Mirrorstone 1.4.2" (must match VERSION in the script)
command -v mirrorstone         # → ~/.local/bin/mirrorstone (a symlink)
```

- [ ] `install.sh` exits 0 and reports the data dir + symlink
- [ ] `mirrorstone --version` works **from any directory** (CLI is on PATH)
- [ ] If it warns `~/.local/bin is not on your PATH`, add the printed line to your shell
      rc, re-open the shell, and re-check `command -v mirrorstone`

---

## 2. Basic render + no visible scratch files

Render a copy in `/tmp` so the repo's committed `example.pdf` stays pristine.

```bash
D=$(mktemp -d); cp example.md "$D/"
mirrorstone "$D/example.md"
ls -A "$D"                      # expect ONLY: example.md  example.pdf   (+ maybe a log)
[ -s "$D/example.pdf" ] && echo OK || echo "FAIL: no pdf"
```

- [ ] A non-empty `example.pdf` is produced
- [ ] **No `toPdfViaTempFile*` or `.mirrorstone.*` scratch files** are left beside the source
- [ ] (Watch the directory during the run — no stray *visible* files should flash in either)

---

## 3. Korean fidelity — Pretendard present

```bash
pdftotext "$D/example.pdf" - | grep -E '항목|점수|데이터인사이트' && echo "Korean text OK"
pdffonts  "$D/example.pdf" | grep -i pretendard && echo "carried by Pretendard"
```

- [ ] Korean text is extractable (renders, not tofu)
- [ ] `pdffonts` shows Pretendard carrying it

---

## 4. Korean fidelity — Pretendard ABSENT (the core fallback)

This is the path that only exists on Linux. Two ways:

**Easy (chain engages):** force a Latin-only primary and confirm Korean still renders.
```bash
printf '# KR\n\nHello 한글 world.\n' > "$D/kr.md"
MIRRORSTONE_FONT="DejaVu Sans" mirrorstone "$D/kr.md"
pdftotext "$D/kr.pdf" - | grep 한글 && echo "Korean still renders under a Latin primary"
pdffonts  "$D/kr.pdf"           # expect DejaVu (Latin) + a CJK family (Pretendard/Noto)
```

**Rigorous (Noto specifically):** temporarily hide Pretendard, then restore.
```bash
mkdir -p /tmp/pretendard-stash
mv ~/.local/share/fonts/Pretendard* /tmp/pretendard-stash/ 2>/dev/null; fc-cache -f
mirrorstone "$D/kr.md"
pdffonts "$D/kr.pdf" | grep -i noto && echo "Korean falls back to Noto when Pretendard absent"
# RESTORE:
mv /tmp/pretendard-stash/* ~/.local/share/fonts/ 2>/dev/null; fc-cache -f
```

- [ ] Easy: Korean still renders with a Latin `MIRRORSTONE_FONT`
- [ ] Rigorous (optional): with Pretendard removed, `pdffonts` shows **Noto** carrying Korean
- [ ] Pretendard restored afterward (`fc-list | grep -i pretendard`)

---

## 5. Configurable font

```bash
printf '# Latin\n\nThe quick brown fox.\n' > "$D/lat.md"
MIRRORSTONE_FONT="DejaVu Serif" mirrorstone "$D/lat.md"
pdffonts "$D/lat.pdf" | grep -i 'dejavu serif' && echo "MIRRORSTONE_FONT applied"
```

- [ ] The chosen family appears in `pdffonts` output (font override works)

---

## 5b. v1.4.2 — decode discipline on a Linux filesystem

Linux is the only side that can hold the shapes this release is about: ext4 will
create a filename whose bytes are not valid UTF-8, while macOS/APFS refuses to
(`illegal byte sequence`). Everything else here is covered by the automated
suite on both platforms; these two are Linux-only exposure.

```bash
# a note under a non-ASCII directory: must lint SILENT and print a real path
K=$(printf '\355\217\264\353\215\224'); mkdir -p "$D/v/$K"
cp tests/fixtures/pixel.png "$D/v/$K/pic.png"
printf '# T\n\n![[pic.png]]\n' > "$D/v/$K/n.md"
mirrorstone --lint "$D/v/$K/n.md"; echo "rc=$?"     # expect: no output, rc=0
MIRRORSTONE_VAULT_ROOT="$D/v" mirrorstone --lint "$D/v/$K/n.md"; echo "rc=$?"

# a filename whose BYTES are not valid UTF-8 (ext4 allows it; APFS does not)
printf 'x\n' > "$D/bad$(printf '\377')name.md"
mirrorstone --lint "$D/bad$(printf '\377')name.md"; echo "rc=$?"
```

- [ ] The Korean-directory note lints with **no findings**, `rc=0`, in both modes
- [ ] Its printed path shows the Korean folder name, not `í´ë`-style mojibake
- [ ] The invalid-UTF-8 **filename** case reports `66` with a `cannot read` line
      rather than crashing — a known, documented limitation of `perl -CSA`
      (`-A` marks such an argument decoded without validating it). Obsidian
      always writes UTF-8 names, so this shape only arises hand-made.

---

## 6. Automated suite

```bash
./tests/run.sh        # expect: "N passed, 0 failed"
```

- [ ] Ends with `0 failed`
- [ ] Look for `89 fonts: [Linux] Korean falls back to Noto when Pretendard absent` —
      it only runs on a box with Noto **and without** Pretendard (skips otherwise). If you
      keep Pretendard installed, it will print the "skipped (Pretendard present)" line — fine.

**If anything fails:** the most likely cause is a BSD↔GNU divergence the macOS dev box
couldn't surface — e.g. a `grep`/`sed`/`mktemp` flag, a font-name detail, or a
pandoc/typst version quirk. Capture the failing assertion's full output (and the
`MIRRORSTONE_LOG` it points to) — that's a real fix, not just a config issue.

---

## 7. Sign-off

- [ ] Steps 1–6 pass on this machine
- [ ] (Optional) repeat on a second distro / a fresh container to confirm portability

When green, the branch is ready to merge. Cleanup: `rm -rf "$D"`.
