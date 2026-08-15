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

local function wikilink_link(el)
  if not el.classes:includes("wikilink") then return nil end
  el.content = strip_display_hashes(el.content)
  el.target = VAULT_ROOT and el.target or "."
  return el
end

-- ![[…]] embeds: a real Image only for image-suffixed targets. Anything else
-- (a note transclusion) degrades to the pre-v1.2.0 "!" + link form — handing
-- typst a non-image path would fail the whole render.
local IMG_EXT = {
  png=true, jpg=true, jpeg=true, gif=true, svg=true, webp=true,
  bmp=true, tif=true, tiff=true, avif=true, jxl=true,
}
local function wikilink_image(el)
  if not el.classes:includes("wikilink") then return nil end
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
    return el
  end
  local link = pandoc.Link(strip_display_hashes(el.caption), VAULT_ROOT and el.src or ".")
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
        local ln = pandoc.Link(pandoc.Inlines({ pandoc.Str(disp) }), VAULT_ROOT and target or ".")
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
local function wikilink_figure(fig)
  local c = fig.content[1]
  if c and (c.t == "Plain" or c.t == "Para") and #c.content == 1
     and c.content[1].t == "Image" and c.content[1].classes:includes("wikilink") then
    return pandoc.Para(c.content)
  end
end

local wikilink_filter = {
  Inlines = rewrite_wikilinks,
  Link = wikilink_link,
  Image = wikilink_image,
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

return { comment_filter, callout_filter, wikilink_filter, zwsp_filter, h1_filter }
