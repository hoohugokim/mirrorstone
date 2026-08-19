-- obsidian.lua — Mirrorstone's pandoc Lua filter (built on pandoc 3.9 / Lua 5.4).
-- Operates on the parsed AST, replacing v1.15 text-preprocessor steps
-- 1 (wikilinks), 1.5 (callouts), 4 (filename-H1), 5 (ZWSP), 6 (hard-break),
-- and the math half of 1.7 (_SUPSUB). Filter-constructed RawBlock("typst",…)
-- callouts bypass the disabled reader `raw_attribute`, so untrusted input
-- cannot inject typst.

-- ── %%comments%%: Obsidian-hidden authoring notes — strip, never print ──
-- (v1.2.0: before this, comments PRINTED into the PDF — a privacy leak.)
-- Same Str-run join as the wikilink pass below (pandoc splits "%% note %%"
-- across Str/Space tokens). Math/Code/Link elements never enter the join
-- (they are not Str/Space/SoftBreak), so $50\%\%$ and `%%x%%` are
-- structurally safe. Only PAIRED markers strip; an unpaired %% stays literal
-- (Obsidian would hide the whole remainder of the note — too destructive for
-- a printer). Multi-line block comments are removed earlier, by the prepass.
-- This pass runs FIRST so callout titles are clean before stringification.
-- Non-Str inlines (Emph, Link, Math, Code, …) join as a \1 sentinel so a
-- comment CONTAINING them still pairs up and strips them — "%%TODO: see
-- [[Project X]]%%" is the canonical Obsidian comment, and with reader-level
-- wikilinks that [[…]] is already a Link by the time this pass runs. A
-- sentinel that survives outside every stripped span is re-emitted as its
-- original element, in order. (\1 cannot occur in markdown-parsed Str text.)
local SENT = "\1"
local function strip_comments(inlines)
  local out = pandoc.List({})
  local i, n = 1, #inlines
  while i <= n do
    local el = inlines[i]
    if el.t == "Str" and el.text:match("%%%%") then
      local parts, others, j = { el.text }, {}, i
      local _, cnt = el.text:gsub("%%%%", "")
      if cnt % 2 == 1 then  -- pair not closed inside this token: join forward
        j = i + 1
        while j <= n do
          local e = inlines[j]
          if e.t == "Str" then parts[#parts+1] = e.text
          elseif e.t == "Space" or e.t == "SoftBreak" then parts[#parts+1] = " "
          else others[#others+1] = e; parts[#parts+1] = SENT end
          if e.t == "Str" and e.text:match("%%%%") then break end
          j = j + 1
        end
      end
      local seg = table.concat(parts)
      -- collect the stripped [start,end] ranges
      local strip, p = {}, 1
      while true do
        local s, e2 = seg:find("%%%%.-%%%%", p)
        if not s then break end
        strip[#strip+1] = { s, e2 }
        p = e2 + 1
      end
      if #strip > 0 then
        local oidx, cur = 0, 1
        local function emit_span(a, b)  -- kept span: text→Str, sentinel→element
          local chunk = seg:sub(a, b)
          local from = 1
          while true do
            local sp = chunk:find(SENT, from, true)
            if not sp then break end
            local pre = chunk:sub(from, sp - 1)
            if #pre > 0 then out:insert(pandoc.Str(pre)) end
            oidx = oidx + 1
            out:insert(others[oidx])
            from = sp + 1
          end
          local tail = chunk:sub(from)
          if #tail > 0 then out:insert(pandoc.Str(tail)) end
        end
        for _, r in ipairs(strip) do
          if r[1] > cur then emit_span(cur, r[1] - 1) end
          local _, sk = seg:sub(r[1], r[2]):gsub(SENT, "")
          oidx = oidx + sk  -- sentinels inside the comment: drop their elements
          cur = r[2] + 1
        end
        if cur <= #seg then emit_span(cur, #seg) end
        i = j + 1
      else
        out:insert(el); i = i + 1
      end
    else
      out:insert(el); i = i + 1
    end
  end
  return out
end

local comment_filter = { Inlines = strip_comments }

-- ── Wikilinks (v1.2.0: reader-first) ──
-- The `wikilinks_title_after_pipe` reader extension tokenizes [[target]],
-- [[target|display]] and ![[embeds]] at parser level (code/math immune,
-- CJK-adjacent runs free, class "wikilink", REAL target kept). Targets are
-- neutralized to "." — the pre-v1.2.0 behavior — unless MIRRORSTONE_VAULT_ROOT
-- is set (a link/image path is only meaningful when the render root is
-- widened to the vault; see the typst --root line in the CLI).
local VAULT_ROOT = os.getenv("MIRRORSTONE_VAULT_ROOT")
if VAULT_ROOT == "" then VAULT_ROOT = nil end  -- the CLI passes "" for "not applicable"

-- Obsidian shows [[#heading]] as "heading" — the reader keeps the # verbatim
-- in the display, so strip a LEADING #-run only (mid-string # survives).
local function strip_display_hashes(content)
  local first = content[1]
  if first and first.t == "Str" then
    local stripped = first.text:gsub("^#+", "")
    if stripped ~= first.text then
      if stripped == "" then content:remove(1) else content[1] = pandoc.Str(stripped) end
    end
  end
  return content
end

-- ── Same-note anchors [[#heading]] (v1.4.1) ──
-- Handing a leading-`#` target straight to pandoc used to FATAL the whole
-- render under MIRRORSTONE_VAULT_ROOT. pandoc's typst writer reads such a
-- target as a LABEL REFERENCE (`#link(<anchor>)`, or `#link(label("has
-- space"))` when the text is not a bare identifier) — but a heading carries
-- pandoc's SLUG identifier (`## Real Heading` → `<real-heading>`), so the raw
-- anchor text can never match any label and typst aborts with "label does not
-- exist in the document".
--
-- So: collect the headings' OWN identifiers in a doc-level pass ahead of the
-- wikilink pass (never reimplement pandoc's slug algorithm — the identifier is
-- right there on the node), key them by lowercased heading text (Obsidian
-- matches anchors case-insensitively), and rewrite a matching anchor to
-- `#<identifier>` so pandoc emits a WORKING internal link. Anything that does
-- not match degrades to the styled dead-link form (target "."), which can never
-- fatal. `[[note#heading]]` is NOT affected: it carries no leading `#`, so the
-- writer emits a plain string URL.
local ANCHORS = {}

-- …and the identifiers THEMSELVES, for the other half of the same bug: a PLAIN
-- markdown intra-doc link `[text](#anchor)` (v1.4.1 fix round). That form carries
-- no "wikilink" class, so the pass below used to leave it completely alone and the
-- raw fragment reached the writer — which emits `#link(<anchor>)`, or
-- `#link(label("has space"))` once the fragment is not a bare identifier, and
-- typst aborts the document when no such label exists. GitHub-style tables of
-- contents are the guaranteed-fatal case: pandoc strips a leading digit run, so
-- `## 1. Optimizer` gets the identifier `optimizer` while every hand-written or
-- GitHub-generated TOC points at `#1-optimizer`.
--
-- Whitelisted node types, not a generic attr walk: the typst writer emits a label
-- only where typst can carry one. A CodeBlock's, an Image's or a Link's pandoc
-- identifier is silently DROPPED (verified on pandoc 3.10.2 + typst 0.13), so
-- recording those would "keep" a target that still fatals — exactly what the
-- guard exists to prevent.
local IDS = {}
local function record_id(el)
  if el.identifier ~= "" then IDS[el.identifier] = true end
  return nil
end

-- `## 한글 제목` → "한글 제목"; the first heading of a given text wins, which is
-- what Obsidian links to when a note repeats a heading (pandoc disambiguates
-- the later ones as `-1`, `-2`, … and those stay reachable by nothing).
local anchor_filter = {
  Header = function(h)
    record_id(h)
    if h.identifier == "" then return nil end
    local key = pandoc.utils.stringify(h.content):gsub("^%s+", ""):gsub("%s+$", ""):lower()
    if key ~= "" and ANCHORS[key] == nil then ANCHORS[key] = h.identifier end
    return nil
  end,
  Div = record_id, Span = record_id, Table = record_id, Figure = record_id,
}

-- Obsidian's nested-heading path `[[#Parent#Child]]` points at Child, so match
-- on the FINAL segment; that also makes `[[###deep]]` resolve to "deep".
local function resolve_anchor(target)
  local text = target:match("[^#]*$"):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return nil end
  local id = ANCHORS[text:lower()]
  return id and ("#" .. id) or nil
end

-- `[t](#a%20b)` reaches us percent-ENCODED (pandoc encodes the destination it
-- read, and its typst writer decodes again on the way out), while `[t](#한글-제목)`
-- reaches us raw — so a fragment must be matched in BOTH spellings. Lua strings
-- are byte strings, which makes the decode exact for UTF-8 too.
local function pct_decode(s)
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function link_target(target)
  -- A wikilink inside a pipe-table cell must escape its `|`, and the reader
  -- leaves that backslash ON THE TARGET (`[[#Real Heading\|see]]` →
  -- `#Real Heading\`, `[[Note\|disp]]` → `Note\`) — so the anchor missed every
  -- heading and a note link named a path that cannot exist. No legitimate target
  -- ends in a backslash, so strip it here, before the tests below: one place
  -- covers anchors, note links and the degraded-embed link alike. (image_embed
  -- strips separately — it needs a clean src for the extension test.)
  target = (target:gsub("\\+$", ""))
  -- An EMPTY target (`[[|display]]`, `![[|300]]`) is degenerate but easy to
  -- type, and typst rejects `#link("")` outright, so one such typo used to cost
  -- the whole PDF. Only under a vault root: the neutralizing fallback below
  -- treats "" as a target worth keeping, because in Lua it is truthy.
  if target == "" then return "." end
  if target:sub(1, 1) == "#" then return resolve_anchor(target) or "." end
  return VAULT_ROOT and target or "."
end

local function wikilink_link(el)
  if not el.classes:includes("wikilink") then
    -- A plain markdown `[text](#anchor)`. Unlike a wikilink this is an explicit
    -- IDENTIFIER reference, not heading text, so it is matched exactly against
    -- the identifiers the document really emits — no case folding, no slug
    -- guessing. A miss degrades to the dead-link form, which cannot fatal;
    -- keeping it would hand the writer a label that does not exist.
    if el.target:sub(1, 1) == "#" then
      local frag = el.target:sub(2)
      if not (IDS[frag] or IDS[pct_decode(frag)]) then
        el.target = "."
        return el
      end
    end
    return nil
  end
  el.content = strip_display_hashes(el.content)
  el.target = link_target(el.target)
  return el
end

-- ![[…]] embeds: a real Image only for image-suffixed targets. Anything else
-- (a note transclusion) degrades to the pre-v1.2.0 "!" + link form — handing
-- typst a non-image path would fail the whole render.
local IMG_EXT = {
  png=true, jpg=true, jpeg=true, gif=true, svg=true, webp=true,
  bmp=true, tif=true, tiff=true, avif=true, jxl=true,
}

-- ── Vault-wide attachment resolution (v1.4.0) ──
-- Obsidian resolves a BARE `![[image.png]]` across the whole vault: the target
-- carries no path at all. pandoc hands that basename to the typst writer
-- verbatim, typst reads it DOC-RELATIVE, and so a note that embeds an
-- attachment kept elsewhere in the vault (the usual `Attachments/` folder)
-- failed its ENTIRE render with "file not found" — even with
-- MIRRORSTONE_VAULT_ROOT set, which widens typst's PERMISSION boundary but
-- never touched resolution.
--
-- The CLI indexes the vault once per invocation into a `basename<TAB>vault-
-- relative-path` file and names it in MIRRORSTONE_ATTACH_MAP, and passes the
-- document's own directory as the `mirrorstonedir` metadata key. Both are
-- consulted lazily: a note whose embeds all resolve doc-relative never opens
-- the map. (v1.4.1 adds the second half of Obsidian parity here: an explicitly
-- PATHED target that misses doc-relative is retried against the vault root.)
local DOC_DIR = nil
local ATTACH, ATTACH_LOADED = nil, false

-- `mirrorstonedir` must be readable BEFORE the Image handler runs. Within one
-- filter table pandoc applies Meta only after the block/inline walk, so this is
-- its own pass, placed first in the returned list (passes run in order).
local meta_filter = {
  Meta = function(m)
    if m.mirrorstonedir then
      local d = pandoc.utils.stringify(m.mirrorstonedir)
      if d ~= "" then DOC_DIR = d end
    end
    return nil
  end,
}

local function load_attach()
  ATTACH_LOADED = true
  local path = os.getenv("MIRRORSTONE_ATTACH_MAP")
  if not path or path == "" then return end
  local fh = io.open(path, "r")
  if not fh then return end
  local t = {}
  for line in fh:lines() do
    local base, rel = line:match("^([^\t]+)\t(.+)$")
    -- Defense in depth: the CLI only ever writes vault-INTERNAL relative paths.
    -- An absolute path or a `..` component means the map is not what we wrote,
    -- so refuse it rather than emit an #image() that climbs out of the vault.
    if base and rel and rel:sub(1, 1) ~= "/"
       and not ("/" .. rel .. "/"):find("/%.%./") then
      local cur = t[base]
      -- Ambiguity is normal in a vault (the same basename at several depths).
      -- Resolve it deterministically — SHORTEST vault-relative path, ties
      -- broken lexicographically — never "whichever line find emitted first".
      if not cur or #rel < #cur or (#rel == #cur and rel < cur) then t[base] = rel end
    end
  end
  fh:close()
  ATTACH = t
end

-- Vault-relative path → doc-dir-relative path: the `../` climb from the
-- document's directory up to the vault root, then the indexed path. The
-- generated typst source is written INTO the document's directory, so its
-- relative #image() resolves from there. Both inputs are absolute and already
-- normalized by the CLI (`cd && pwd`, hence no trailing slash except for "/"),
-- which makes the climb a pure string-prefix count.
local function doc_relative(rel)
  local vr = (VAULT_ROOT:gsub("/+$", ""))
  local dd = (DOC_DIR:gsub("/+$", ""))
  local up = ""
  if dd ~= vr then
    if dd:sub(1, #vr + 1) ~= vr .. "/" then return nil end   -- doc outside the vault
    local n = 1
    for _ in dd:sub(#vr + 2):gmatch("/") do n = n + 1 end
    up = string.rep("../", n)
  end
  return up .. rel
end

local function resolve_attachment(src)
  if not (VAULT_ROOT and DOC_DIR) then return src end
  -- A leading "/" already IS root-relative for typst, and `typst --root` is the
  -- vault whenever the note lives inside it — so `![[/Attachments/x.png]]`
  -- (Obsidian's absolute-in-vault form) resolves with no help from us.
  if src:sub(1, 1) == "/" then return src end
  -- A file beside the note wins; that is what Obsidian picks too.
  local probe = io.open(DOC_DIR .. "/" .. src, "r")
  if probe then probe:close(); return src end
  -- A src containing "/" is the author being EXPLICIT about the path, and it is
  -- read relative to the NOTE first (the probe above). v1.4.1: Obsidian's
  -- "Absolute path in vault" link format writes exactly such a target
  -- (`![[Attachments/x.png]]`) meaning VAULT-relative, which used to FATAL the
  -- render — so when the doc-relative reading misses and the file does exist at
  -- the vault root, fall back to that. A `..` component is refused rather than
  -- resolved: the same invariant load_attach() enforces (no #image() may climb
  -- out of the render root), and a doc-relative `![[../x.png]]` that really
  -- exists was already accepted by the probe above.
  if src:find("/", 1, true) then
    if ("/" .. src .. "/"):find("/%.%./") then return src end
    local vprobe = io.open(VAULT_ROOT .. "/" .. src, "r")
    if not vprobe then return src end
    vprobe:close()
    return doc_relative(src) or src
  end
  if not ATTACH_LOADED then load_attach() end
  local rel = ATTACH and ATTACH[src]
  if not rel then return src end   -- unknown basename: leave it, fail as before
  return doc_relative(rel) or src
end

-- ── Remote images (v1.4.1) ──
-- typst has no network access: `#image("https://…")` FATALs the whole render,
-- and BOTH syntaxes hit it — `![alt](https://…/a.png)` and `![[https://…]]`.
-- Degrade to a Link, which keeps the URL in the PDF (clickable) instead of
-- losing the document. The marker class lets the Figure pass below unwrap an
-- implicit figure whose image just became a link (its caption was copied from
-- the alt text at READ time and would otherwise print as "Figure N: alt").
local function is_remote(src) return src:match("^%a[%w+.%-]*://") ~= nil end

local function remote_link(el)
  local alt = pandoc.utils.stringify(el.caption)
  local text = nil
  -- Obsidian keeps an image SIZE in the alt slot — `![250](url)`,
  -- `![Engelbart|100](url)`, `![[url|300x200]]` — and a size is not alt text, so
  -- it must never become the VISIBLE link text. The pipe form keeps its head.
  local head, size = alt:match("^(.*)|(%d+x?%d*)$")
  if size then
    if head ~= "" then text = pandoc.Inlines({ pandoc.Str(head) }) end
  elseif alt:match("^%d+$") or alt:match("^%d+x%d+$") then
    text = nil
  -- A pipe-less ![[url]] embed's display text IS the url; that is not a caption
  -- the author wrote, so it reads as "no alt text" here.
  elseif alt ~= "" and alt ~= el.src then
    text = el.caption   -- kept as inlines: real alt text may carry emphasis
  end
  local link = pandoc.Link(text or pandoc.Inlines({ pandoc.Str(el.src) }), el.src)
  link.classes = pandoc.List({ "remote-image" })
  return link
end

local function image_embed(el)
  -- Remote FIRST: a markdown-syntax image carries no "wikilink" class, so this
  -- must sit ahead of the class test to cover both syntaxes.
  if is_remote(el.src) then return remote_link(el) end
  if not el.classes:includes("wikilink") then return nil end
  -- A size pipe escaped for a table cell (`![[img.svg\|120]]`) reaches the
  -- reader with the backslash still ON the target, so the extension test below
  -- used to fail and a perfectly good sized image degraded to "!" + link
  -- garbage. Strip it before the test; the caption is already just "120".
  el.src = (el.src:gsub("\\+$", ""))
  local ext = el.src:match("%.(%w+)$")
  if ext and IMG_EXT[ext:lower()] then
    -- Obsidian size syntax ![[img|300]] / ![[img|300x200]] arrives as the
    -- display text. Convert to dimensions; a pipe-less embed's display equals
    -- the src and is cleared (else implicit_figures prints it as a caption).
    local alt = pandoc.utils.stringify(el.caption)
    local w, h = alt:match("^(%d+)x(%d+)$")
    if not w then w = alt:match("^(%d+)$") end
    if w then
      el.attributes.width = w .. "px"
      if h then el.attributes.height = h .. "px" end
    end
    if w or alt == el.src then el.caption = pandoc.Inlines({}) end
    -- LAST: the caption test above compares against the ORIGINAL src (a
    -- pipe-less embed's display text equals it), so rewriting earlier would
    -- resurrect the implicit-figure caption.
    el.src = resolve_attachment(el.src)
    return el
  end
  local link = pandoc.Link(strip_display_hashes(el.caption), link_target(el.src))
  link.classes = pandoc.List({ "wikilink" })
  return pandoc.Inlines({ pandoc.Str("!"), link })
end

-- MOP-UP for the one form the reader misses: a wikilink spanning a soft line
-- break. pandoc splits it across Str/Space/SoftBreak tokens, so we walk the
-- inline run, join the [[…]] span's text, and rebuild.
local function rewrite_wikilinks(inlines)
  local out = pandoc.List({})
  local i, n = 1, #inlines
  while i <= n do
    local el = inlines[i]
    if el.t == "Str" and el.text:match("%[%[") then
      local parts, j = { el.text }, i
      if not el.text:match("%]%]") then
        j = i + 1
        while j <= n do
          local e = inlines[j]
          if e.t == "Str" then parts[#parts+1] = e.text
          elseif e.t == "Space" or e.t == "SoftBreak" then parts[#parts+1] = " "
          else break end
          if e.t == "Str" and e.text:match("%]%]") then break end
          j = j + 1
        end
      end
      local seg = table.concat(parts)
      -- Rescan the whole joined segment: emit every [[…]] as a Link, with the
      -- literal text between matches preserved. Adjacent wikilinks (no spaces,
      -- common in CJK prose) must each be rewritten, not just the first.
      local pos, found_any = 1, false
      while true do
        local s, e2, inner = seg:find("%[%[([^%[%]\n]+)%]%]", pos)
        if not inner then break end
        found_any = true
        local pre = seg:sub(pos, s - 1)
        if #pre > 0 then out:insert(pandoc.Str(pre)) end
        local disp, target
        local bar = inner:find("|", 1, true)
        if bar then disp = inner:sub(bar + 1); target = inner:sub(1, bar - 1)
        else disp = (inner:gsub("^#+", "")); target = inner end
        -- Same target policy as the Link handler (which never sees these: a Link
        -- this pass CONSTRUCTS is not re-walked), anchors included.
        local ln = pandoc.Link(pandoc.Inlines({ pandoc.Str(disp) }), link_target(target))
        ln.classes = pandoc.List({ "wikilink" })
        out:insert(ln)
        pos = e2 + 1
      end
      if found_any then
        local tail = seg:sub(pos)
        if #tail > 0 then out:insert(pandoc.Str(tail)) end
        i = j + 1
      else
        out:insert(el); i = i + 1
      end
    else
      out:insert(el); i = i + 1
    end
  end
  return out
end

-- Standalone image embeds: implicit_figures wraps a lone image into a Figure
-- whose caption was copied at READ time — clearing the Image's own caption is
-- not enough (typst still prints a bare "Figure N:" supplement). Obsidian
-- shows no caption for ![[img]], so unwrap the Figure back to a paragraph.
-- Runs after the Image handler (bottom-up), so the class is still present.
-- v1.4.1: a REMOTE image in that same position is now a Link (see remote_link),
-- and the Figure wrapper is still holding the caption pandoc copied from the alt
-- text at read time — unwrap it too, or the degraded link prints inside a
-- "Figure N: alt" block that was never a figure.
local function wikilink_figure(fig)
  local c = fig.content[1]
  if not (c and (c.t == "Plain" or c.t == "Para") and #c.content == 1) then return nil end
  local only = c.content[1]
  if (only.t == "Image" and only.classes:includes("wikilink"))
     or (only.t == "Link" and only.classes:includes("remote-image")) then
    return pandoc.Para(c.content)
  end
end

local wikilink_filter = {
  Inlines = rewrite_wikilinks,
  Link = wikilink_link,
  Image = image_embed,
  Figure = wikilink_figure,
}

-- ── Math sup/sub gluing repair (pandoc typst-writer quirk, still needed 3.9) ──
-- After a sup/sub argument on a grouped base, if the next non-space token is a
-- letter or \command, pandoc drops the separating space and glues them
-- (`^n \to` → `^narrow` → FATAL). Insert an empty group {} to force the space.
local function repair_supsub(tex)
  local out, i, n = {}, 1, #tex
  while i <= n do
    local c = tex:sub(i, i)
    if c == "_" or c == "^" then
      local nxt, arg, j = tex:sub(i + 1, i + 1), nil, nil
      if nxt == "{" then
        local depth, k = 0, i + 1
        while k <= n do
          local ch = tex:sub(k, k)
          if ch == "{" then depth = depth + 1
          elseif ch == "}" then depth = depth - 1; if depth == 0 then break end end
          k = k + 1
        end
        arg, j = tex:sub(i + 1, k), k + 1
      elseif nxt == "\\" then
        local s2, e2 = tex:find("^\\%a+", i + 1)
        if s2 then arg, j = tex:sub(s2, e2), e2 + 1 end
      elseif nxt:match("%w") then
        arg, j = nxt, i + 2
      end
      if arg then
        local rest = tex:sub(j)
        if rest:match("^%s*\\%a") or rest:match("^%s*%a") then
          out[#out + 1] = c .. arg .. "{}"
        else
          out[#out + 1] = c .. arg
        end
        i = j
      else
        out[#out + 1] = c; i = i + 1
      end
    else
      out[#out + 1] = c; i = i + 1
    end
  end
  return table.concat(out)
end

-- ── ZWSP at digit-hyphen-digit, prose only ──
local ZWSP = "\u{200B}"
local function is_urlish(s)
  return s:match("^%a[%w+.%-]*://") ~= nil
      or s:match("^doi:") ~= nil or s:match("^mailto:") ~= nil
end
local zwsp_filter = {
  traverse = "topdown",
  -- halt descent so ZWSP never enters link text / code / math
  Link = function(el) return el, false end,
  Code = function(el) return el, false end,
  Math = function(el)
    local fixed = repair_supsub(el.text)
    if fixed ~= el.text then el = pandoc.Math(el.mathtype, fixed) end
    return el, false  -- still halt descent (math has no Str children to ZWSP)
  end,
  Str = function(el)
    if is_urlish(el.text) then return nil end
    local t = el.text:gsub("(%d)%-(%d)", function(a, b) return a .. "-" .. ZWSP .. b end)
    if t ~= el.text then return pandoc.Str(t) end
    return nil
  end,
}

-- ── Obsidian callouts: > [!type] Title + body → trusted typst callout() ──
local function esc_typ(s)
  s = s:gsub("\\", "\\\\"); s = s:gsub('"', '\\"'); return s
end

-- replace SoftBreak with LineBreak in a block list, except inside list items
-- (a List has no :walk; wrap in a Div and walk top-down so returning `false`
-- from the list handlers halts descent into their items).
local function hardbreak_blocks(blocks)
  local div = pandoc.Div(blocks):walk({
    traverse = "topdown",
    BulletList = function(el) return el, false end,
    OrderedList = function(el) return el, false end,
    SoftBreak = function() return pandoc.LineBreak() end,
  })
  return div.content
end

local function callout_blockquote(bq)
  local blocks = bq.content
  if #blocks == 0 or blocks[1].t ~= "Para" then return nil end
  local inl = blocks[1].content
  if #inl == 0 or inl[1].t ~= "Str" then return nil end
  local ctype = inl[1].text:match("^%[!(%w+)%][+-]?$")
  if not ctype then return nil end
  ctype = ctype:lower()

  -- title = inlines after the marker up to the first line break
  local title_inlines = pandoc.List({})
  local k = 2
  if inl[2] and inl[2].t == "Space" then k = 3 end
  while inl[k] and inl[k].t ~= "SoftBreak" and inl[k].t ~= "LineBreak" do
    title_inlines:insert(inl[k]); k = k + 1
  end
  local title = pandoc.utils.stringify(title_inlines)
  if title == "" then title = ctype:sub(1,1):upper() .. ctype:sub(2) end

  -- rebuild the body: remainder of the first Para after the title line, then the rest
  local body = pandoc.List({})
  local rest_first = pandoc.List({})
  local j = k
  if inl[j] and (inl[j].t == "SoftBreak" or inl[j].t == "LineBreak") then j = j + 1 end
  while inl[j] do rest_first:insert(inl[j]); j = j + 1 end
  if #rest_first > 0 then body:insert(pandoc.Para(rest_first)) end
  for bi = 2, #blocks do body:insert(blocks[bi]) end
  body = hardbreak_blocks(body)

  local open = pandoc.RawBlock("typst",
    '#callout("' .. ctype .. '", "' .. esc_typ(title) .. '")[')
  local out = pandoc.List({ open })
  out:extend(body)
  out:insert(pandoc.RawBlock("typst", "]"))
  return out
end

local callout_filter = { BlockQuote = callout_blockquote }

-- ── Inject filename as H1 if the document doesn't start with one ──
-- The filename is passed as a CUSTOM metadata key (mirrorstonefile), NOT `title`:
-- pandoc's standalone typst template renders `title` as a document title block
-- (a near-empty title page), which we don't want. A custom key is invisible to
-- the template but still readable here.
local h1_filter = {
  Pandoc = function(doc)
    local first = doc.blocks[1]
    if not (first and first.t == "Header" and first.level == 1) then
      local title = doc.meta.mirrorstonefile and pandoc.utils.stringify(doc.meta.mirrorstonefile) or ""
      if title ~= "" then
        doc.blocks:insert(1, pandoc.Header(1, { pandoc.Str(title) }))
      end
    end
    return doc
  end,
}

-- meta_filter first: it only captures `mirrorstonedir`, which the wikilink pass
-- needs for vault-wide attachment resolution. anchor_filter likewise runs ahead
-- of the wikilinks — it needs EVERY heading's identifier recorded before the
-- first `[[#anchor]]` is rewritten (a filter table applies Meta/Header only
-- within its own pass, so both must be separate passes; passes run in order).
return { meta_filter, comment_filter, callout_filter, anchor_filter, wikilink_filter,
         zwsp_filter, h1_filter }
