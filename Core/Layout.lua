-- Where the panel beside the character frame puts things, pure: the rows in sections, spread over the frame's
-- height with no scrolling: rows grow a little to fill it and shrink a little to fit it, beyond that the panel is
-- longer than the frame (a larger size in the options would otherwise be undone). Every icon of a row on one line
-- (the panel grows wider for a long row). UI/Board.lua draws from it. Coordinates from the panel's top left corner,
-- y growing downwards, all whole numbers.
-- The size (options) is not a frame scale: a scaled frame puts text and icons between pixels, which blurs them.
-- Every measure here grows with it instead, and UI/Board.lua sets its fonts to the same factor.
-- The spacing (options) is the room around the icons: horizontal between them, vertical between the rows.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.SECTIONS = { "ELIXIRS", "FOOD", "WEAPON", "EXTRA", "STOCK" }
local SECTION_OF = { FOOD = "FOOD", CHILI = "FOOD", ALCOHOL = "FOOD", WEAPON_MH = "WEAPON", WEAPON_OH = "WEAPON",
  IMBUE_MH = "WEAPON", IMBUE_OH = "WEAPON", BLASTED = "EXTRA", SCROLL = "EXTRA", POTION = "STOCK", SITUATIONAL = "STOCK",
  RUNE = "STOCK", EXPLOSIVE = "STOCK", REPAIRBOT = "STOCK", AMMO = "STOCK" }

Layout.SIZE, Layout.SIZE_MIN, Layout.SIZE_MAX = 1.15, 0.7, 1.6
Layout.SPACING_X, Layout.SPACING_Y, Layout.SPACING_MAX = 3, 4, 10 -- the room around the icons: defaults, largest

-- The measures at size 1
local BASE = { icon = 22, status = 11, time = 42, header = 34, strip = 10, footer = 20, editBar = 44, section = 16,
  sectionTight = 13, pad = 8, stretch = 4, labelMin = 70, labelMax = 150, minWidth = 250, compactWidth = 124,
  editGap = 4 }

function Layout.SectionOf(rowKey)
  return SECTION_OF[rowKey] or "ELIXIRS"
end

function Layout.Size(size)
  return math.max(Layout.SIZE_MIN, math.min(Layout.SIZE_MAX, tonumber(size) or Layout.SIZE))
end

local function Spacing(value, default)
  return math.max(0, math.min(Layout.SPACING_MAX, math.floor(tonumber(value) or default)))
end
function Layout.SpacingX(value) return Spacing(value, Layout.SPACING_X) end
function Layout.SpacingY(value) return Spacing(value, Layout.SPACING_Y) end

-- Every measure at a size, in whole pixels
function Layout.Metrics(size)
  local s = Layout.Size(size)
  local m = { size = s }
  for key, value in pairs(BASE) do m[key] = math.floor(value * s + 0.5) end
  return m
end

-- The heights a row may take: least, natural, most (opts: size, spacingY). Squeezed, a row keeps the spacing the
-- player chose and only its icon gets a little smaller, so a larger size stays larger; beyond that the panel is longer.
function Layout.RowRange(opts)
  opts = opts or {}
  local m = Layout.Metrics(opts.size)
  local natural = m.icon + Layout.SpacingY(opts.spacingY)
  return natural - math.floor(m.stretch / 2), natural, natural + m.stretch
end

local function Half(n) return math.floor(n / 2) end

-- rows: { { key, count = icons } }; opts: { height = the character frame's, edit = bool, labelWidth = the longest
-- row name in px at this size (UI/Board.lua measures it in the client's font), size, spacingX, spacingY, compact,
-- shortWidth = compact: the longest short row name in px (it stands in the time column),
-- free = a window of its own: no frame to fill, the rows at their natural height and the panel as tall as they are }
-- compact (the first step of folding): status, one icon and the time per row, no names and no section heads, as
-- tall as its rows (not the frame)
-- -> { width, height, rowHeight, icon, metrics, order = { row index in display order }, sections = { { key, y, h } },
--      strip = { y, h }|nil, footer = { y, h }|nil, editBar = { y, h }|nil,
--      rows = { [index] = { y, h, status = { x, y, size }, label = { x, y, w, h }|nil, cells = { { x, y } },
--      add = { x, y }|nil, time = { x, y, w, h }|nil } } }
function Layout.Panel(rows, opts)
  opts = opts or {}
  local m = Layout.Metrics(opts.size)
  local edit = opts.edit == true and not opts.compact
  local frame = opts.free and 0 or math.max(200, math.floor(tonumber(opts.height) or 420))
  local n = #rows
  local spacingX, spacingY = Layout.SpacingX(opts.spacingX), Layout.SpacingY(opts.spacingY)

  -- display order: by section, the spec's order inside one
  local order, sections = {}, {}
  for _, key in ipairs(Layout.SECTIONS) do
    local first = true
    for i, row in ipairs(rows) do
      if Layout.SectionOf(row.key) == key then
        if first then sections[#sections + 1] = { key = key, first = i } end
        first = false
        order[#order + 1] = i
      end
    end
  end

  local least, natural, most = Layout.RowRange({ size = m.size, spacingY = spacingY })
  local gap = 2 + spacingX + (edit and m.editGap or 0)

  if opts.compact then
    local rowH, icon = natural, m.icon
    local left = m.pad + m.status + 5
    local timeW = math.max(m.time, math.ceil(tonumber(opts.shortWidth) or 0))
    local timeX = left + icon + 4 + spacingX
    local width = math.max(m.compactWidth, timeX + timeW + m.pad)
    local g = { width = width, rowHeight = rowH, icon = icon, metrics = m, order = order, sections = {}, rows = {},
      compact = true, strip = { y = m.header, h = m.strip } }
    local y = m.header + m.strip
    for _, i in ipairs(order) do
      g.rows[i] = {
        y = y, h = rowH,
        status = { x = m.pad, y = y + Half(rowH - m.status), size = m.status },
        cells = { { x = left, y = y + Half(rowH - icon) } },
        time = { x = timeX, y = y, w = timeW, h = rowH },
      }
      y = y + rowH
    end
    g.height = y + m.pad
    return g
  end

  local top = m.header + (edit and m.editBar or m.strip)
  local bottom = edit and m.pad or m.footer + 4
  local sectionH = (n > 14 and m.sectionTight or m.section) + Half(spacingY)
  local room = frame - top - bottom - #sections * sectionH
  local rowH = n > 0 and not opts.free and math.floor(room / n) or natural
  rowH = math.max(least, math.min(most, rowH))
  local icon = math.max(m.icon - math.floor(m.stretch / 2), math.min(m.icon + 2, rowH - spacingY))

  local widest = 0
  for _, row in ipairs(rows) do widest = math.max(widest, (row.count or 0) + (edit and 1 or 0)) end
  local labelW = math.max(m.labelMin, math.min(m.labelMax, math.ceil(tonumber(opts.labelWidth) or 0)))
  local labelX = m.pad + m.status + 5
  local left = labelX + labelW + 4 + spacingX
  local icons = widest * (icon + gap)
  local width = math.max(m.minWidth, left + icons + (edit and 0 or m.time + spacingX) + m.pad)
  local timeX = width - m.pad - m.time

  local g = { width = width, rowHeight = rowH, icon = icon, metrics = m, order = order, sections = {}, rows = {} }
  if edit then
    g.editBar = { y = m.header, h = m.editBar }
  else
    g.strip = { y = m.header, h = m.strip }
  end

  local y, s = top, 1
  for _, i in ipairs(order) do
    local section = sections[s]
    if section and section.first == i then
      g.sections[#g.sections + 1] = { key = section.key, y = y, h = sectionH }
      y = y + sectionH
      s = s + 1
    end
    local row = rows[i]
    local cy = y + Half(rowH - icon)
    local cells = {}
    for j = 1, row.count or 0 do cells[j] = { x = left + (j - 1) * (icon + gap), y = cy } end
    g.rows[i] = {
      y = y, h = rowH,
      status = { x = m.pad, y = y + Half(rowH - m.status), size = m.status },
      label = { x = labelX, y = y, w = labelW, h = rowH },
      cells = cells,
      add = edit and { x = left + (row.count or 0) * (icon + gap) + 2, y = cy } or nil,
      time = not edit and { x = timeX, y = y, w = m.time, h = rowH } or nil,
    }
    y = y + rowH
  end

  g.height = math.max(frame, y + bottom)
  if not edit then g.footer = { y = g.height - m.footer - 2, h = m.footer } end
  return g
end

-- Edit mode, dragging an icon: xs are the centres of the row's icons from left to right, x the cursor's;
-- -> the slot it lands in, 1 (before the first) to #xs + 1 (behind the last)
function Layout.DropIndex(xs, x)
  for i, cx in ipairs(xs) do
    if x < cx then return i end
  end
  return #xs + 1
end

-- The place an icon taken from `from` gets when dropped into `slot` (its own going away shifts the slots behind it)
function Layout.MoveTarget(from, slot)
  if slot > from then return slot - 1 end
  return slot
end
