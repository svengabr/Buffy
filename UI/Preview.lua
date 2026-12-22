-- The pictures on the layout cards of the options (UI/Options.lua): a small board drawn with plain textures (no
-- secure buttons) from the same measures as the real one (Core/Layout.lua), with a few rows of the current spec,
-- made-up times and the player's own size and spacing; for the docked layout next to a sketch of the character window.
local _, ns = ...
local W, UI, Layout = ns.Widgets, ns.UI, ns.Layout

local Preview = {}
ns.Preview = Preview

local PER_SECTION = { ELIXIRS = 3, FOOD = 1, WEAPON = 1, STOCK = 1 }
local STATUS = { "active", "active", "ready", "active", "missing", "active" }
local TIMES = { "57m", "46m", "", "38m", "", "21m" }
local MARKS = { active = W.ICON_YES, ready = W.ICON_WAIT, missing = W.ICON_NO }
local COLOR = { active = "up", ready = "bags", missing = "missing" }

-- Up to six rows of the current spec from every section, with their first picks
function Preview.Rows()
  local spec = ns.Data.SPECS[ns.Events.CurrentSpec() or ""] or ns.Data.SPECS.WARRIOR_FURY
  local rows, taken = {}, {}
  for _, row in ipairs(spec.rows) do
    local section = Layout.SectionOf(row.key)
    if not row.optional and (taken[section] or 0) < (PER_SECTION[section] or 0) then
      local ids = {}
      for _, id in ipairs(row.picks) do
        if #ids < 3 and not ns.Data.ITEMS[id].later then ids[#ids + 1] = id end
      end
      if #ids > 0 then
        taken[section] = (taken[section] or 0) + 1
        rows[#rows + 1] = { key = row.key, ids = ids }
      end
    end
  end
  return rows
end

function Preview.Create(box)
  local canvas = ns.CreateFrame("Frame", nil, box)
  return { box = box, canvas = canvas, textures = {}, texts = {}, icons = {}, nTex = 0, nText = 0 }
end

local function Place(p, region, x, y, w, h)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", p.canvas, "TOPLEFT", x, -y)
  region:SetSize(math.max(1, w), math.max(1, h))
  region:Show()
end

local function Texture(p, layer, x, y, w, h, sublevel)
  p.nTex = p.nTex + 1
  local t = p.textures[p.nTex]
  if not t then
    t = p.canvas:CreateTexture(nil, "ARTWORK")
    p.textures[p.nTex] = t
  end
  t:SetDrawLayer(layer, sublevel or 0)
  t:SetDesaturated(false)
  t:SetAlpha(1)
  t:SetTexCoord(0, 1, 0, 1)
  Place(p, t, x, y, w, h)
  return t
end

local function Rect(p, layer, x, y, w, h, c, a, sublevel)
  Texture(p, layer, x, y, w, h, sublevel):SetColorTexture(c[1], c[2], c[3], a or 1)
end

local function Text(p, x, y, w, h, text, c, justify, size, font)
  p.nText = p.nText + 1
  local t = p.texts[p.nText]
  if not t then
    t = W.Text(p.canvas, "GameFontHighlightSmall", "")
    t:SetWordWrap(false)
    p.texts[p.nText] = t
  end
  UI.Font(t, font or "GameFontHighlightSmall", size)
  t:SetText(text)
  t:SetJustifyH(justify or "LEFT")
  t:SetTextColor(c[1], c[2], c[3])
  Place(p, t, x, y, w, h)
end

-- The character window: a dark box with its title bar and the two columns of equipment slots
local function CharacterWindow(p, w, h)
  local C = UI.COLORS
  Rect(p, "BACKGROUND", 0, 0, w, h, C.brass, 0.7)
  Rect(p, "BORDER", 2, 2, w - 4, h - 4, { 0.09, 0.08, 0.07 })
  Rect(p, "ARTWORK", 2, 2, w - 4, h * 0.08, { 0.2, 0.15, 0.1 })
  local slot = h * 0.085
  for i = 0, 7 do
    local y = h * 0.12 + i * h * 0.105
    Rect(p, "ARTWORK", w * 0.06, y, slot, slot, C.slot)
    Rect(p, "ARTWORK", w * 0.94 - slot, y, slot, slot, C.slot)
  end
  -- (the figure in the middle)
  local x, body = w / 2, { 0.17, 0.155, 0.13 }
  Rect(p, "ARTWORK", x - h * 0.05, h * 0.2, h * 0.1, h * 0.11, body)
  Rect(p, "ARTWORK", x - h * 0.11, h * 0.33, h * 0.22, h * 0.27, body)
  Rect(p, "ARTWORK", x - h * 0.09, h * 0.62, h * 0.075, h * 0.27, body)
  Rect(p, "ARTWORK", x + h * 0.015, h * 0.62, h * 0.075, h * 0.27, body)
end

-- key: "docked", "free" or "column" (UI.LayoutKey)
function Preview.Draw(p, key)
  local L, C, size = ns.L, UI.COLORS, UI.Scale()
  local spacingX, spacingY = UI.Spacing()
  local compact = key == "column"
  local rows, counts, names, shorts = Preview.Rows(), {}, {}, {}
  for i, row in ipairs(rows) do
    -- (an icon's room more than there are, for the words of the time column: see Width)
    counts[i] = { key = row.key, count = #row.ids + (compact and 0 or 1) }
    names[i], shorts[i] = L["ROW_" .. row.key], L["ROW_SHORT_" .. row.key]
  end
  -- (more room than on the board: drawn this small, the client's letters come out wider)
  local function Width(texts) return math.ceil(W.FitWidth("GameFontHighlightSmall", texts, 0, 0) * size * 1.2) + 4 end
  local g = Layout.Panel(counts, { free = true, compact = compact, size = size, spacingX = spacingX, spacingY = spacingY,
    labelWidth = Width(names), shortWidth = compact and Width(shorts) or nil })
  local m = g.metrics
  p.nTex, p.nText, p.icons = 0, 0, {}

  local left = 0
  if key == "docked" then
    local w = math.floor(g.height * 0.5)
    CharacterWindow(p, w, g.height)
    left = w + 8
  end
  local width = left + g.width
  local scale = math.min((p.box:GetWidth() - 8) / width, (p.box:GetHeight() - 8) / g.height, 1)
  p.canvas:SetScale(scale)
  p.canvas:SetSize(width, g.height)
  p.canvas:ClearAllPoints()
  p.canvas:SetPoint("CENTER", p.box, "CENTER", 0, 0)

  Rect(p, "BACKGROUND", left, 0, g.width, g.height, C.brass, 0.7)
  Rect(p, "BORDER", left + 2, 2, g.width - 4, g.height - 4, { 0.055, 0.047, 0.033 })
  Rect(p, "ARTWORK", left + 2, 2, g.width - 4, m.header - 6, { 0.1, 0.088, 0.06 })
  local up = 0
  for i in ipairs(rows) do if STATUS[i] == "active" then up = up + 1 end end
  if not compact then
    Text(p, left + m.pad, 2, g.width - 2 * m.pad, m.header - 6, "BuffY", { 1, 0.82, 0 }, "LEFT", size, "GameFontNormalSmall")
  end
  Text(p, left + m.pad, 2, g.width - 2 * m.pad, m.header - 6, ("%d/%d"):format(up, #rows), C.text, "RIGHT", size)
  local each = (g.width - 2 * m.pad - (#rows - 1) * 2) / math.max(1, #rows)
  for i in ipairs(rows) do
    Rect(p, "ARTWORK", left + m.pad + (i - 1) * (each + 2), g.strip.y + 2, each, 3, C[COLOR[STATUS[i]]])
  end
  for _, section in ipairs(g.sections) do
    Text(p, left + m.pad, section.y, g.width - 2 * m.pad, section.h, L["SECTION_" .. section.key], C.brass, "LEFT", size,
      "GameFontNormalSmall")
  end
  for i, row in ipairs(rows) do
    local place, status = g.rows[i], STATUS[i]
    local color = C[COLOR[status]]
    Texture(p, "OVERLAY", left + place.status.x, place.status.y, place.status.size, place.status.size):SetTexture(MARKS[status])
    if place.label then
      Text(p, left + place.label.x, place.label.y, place.label.w, place.label.h, key == "docked" and shorts[i] or names[i], C.soft,
        "LEFT", size) -- (the smallest picture has no room for the long names)
    end
    for j = 1, compact and 1 or #row.ids do
      local spot = place.cells[j]
      Rect(p, "ARTWORK", left + spot.x - 1, spot.y - 1, g.icon + 2, g.icon + 2, j == 1 and color or C.slot, 1, 1)
      -- (dark behind the icon: a dimmed one would let the frame's colour through)
      Rect(p, "ARTWORK", left + spot.x, spot.y, g.icon, g.icon, { 0.04, 0.035, 0.025 }, 1, 2)
      local icon = Texture(p, "OVERLAY", left + spot.x, spot.y, g.icon, g.icon)
      icon:SetTexture(ns.Try(C_Item and C_Item.GetItemIconByID, row.ids[j]) or "Interface\\Icons\\INV_Misc_QuestionMark")
      icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      local dim = j > 1 or status == "missing"
      icon:SetDesaturated(dim)
      icon:SetAlpha(dim and 0.45 or 1)
      p.icons[#p.icons + 1] = icon
    end
    local text = status == "active" and TIMES[i] or compact and shorts[i] or status == "ready" and L.TAG_BAGS or L.TAG_MISSING
    local room = compact and 0 or g.icon
    Text(p, left + place.time.x - room, place.time.y, place.time.w + room, place.time.h, text, status == "active" and C.text or color,
      compact and "LEFT" or "RIGHT", size)
  end
  for i = p.nTex + 1, #p.textures do p.textures[i]:Hide() end
  for i = p.nText + 1, #p.texts do p.texts[i]:Hide() end
end
