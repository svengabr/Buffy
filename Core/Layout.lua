-- Where the panel beside the character frame puts things, pure: the rows in sections, spread over the frame's
-- height with no scrolling (the row height and icon size follow the number of rows), every icon of a row on one
-- line (the panel grows wider for a long row). UI/Board.lua draws from it. Coordinates from the panel's top left
-- corner, y growing downwards.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.SECTIONS = { "ELIXIRS", "FOOD", "WEAPON", "EXTRA", "STOCK" }
local SECTION_OF = { FOOD = "FOOD", CHILI = "FOOD", ALCOHOL = "FOOD", WEAPON_MH = "WEAPON", WEAPON_OH = "WEAPON",
  IMBUE_MH = "WEAPON", IMBUE_OH = "WEAPON", BLASTED = "EXTRA", SCROLL = "EXTRA", POTION = "STOCK", SITUATIONAL = "STOCK",
  RUNE = "STOCK", EXPLOSIVE = "STOCK", AMMO = "STOCK" }

Layout.ROW_MAX, Layout.ROW_MIN = 26, 15
Layout.MIN_WIDTH = 250
Layout.PAD = 8
Layout.HEADER = 34   -- spec, count, buttons
Layout.STRIP = 10    -- a stroke per row in its status colour, with room below
Layout.FOOTER = 16   -- what a click does
Layout.EDIT_BAR = 44 -- the edit mode's hint and buttons
local SECTION, SECTION_TIGHT = 16, 13
local STATUS, TIME_W, ICON_MAX = 11, 40, 22
local GAP, GAP_EDIT = 3, 7 -- (edit mode: room between the icons to see where one is dropped)
Layout.LABEL_MIN, Layout.LABEL_MAX = 70, 150

function Layout.SectionOf(rowKey)
  return SECTION_OF[rowKey] or "ELIXIRS"
end

-- rows: { { key, count = icons } }; opts: { height = the character frame's, edit = bool, labelWidth = the longest
-- row name in px (UI/Board.lua measures it in the client's font) }
-- -> { width, height, rowHeight, icon, order = { row index in display order }, sections = { { key, y, h } },
--      strip = { y, h }|nil, footer = { y, h }|nil, editBar = { y, h }|nil,
--      rows = { [index] = { y, h, status = { x, y, size }, label = { x, y, w, h }, cells = { { x, y } },
--      add = { x, y }|nil, time = { x, y, w, h }|nil } } }
function Layout.Panel(rows, opts)
  opts = opts or {}
  local edit = opts.edit == true
  local frame = math.max(200, tonumber(opts.height) or 420)
  local n = #rows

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

  local top = Layout.HEADER + (edit and Layout.EDIT_BAR or Layout.STRIP)
  local bottom = edit and Layout.PAD or Layout.FOOTER + 4
  local sectionH = n > 14 and SECTION_TIGHT or SECTION
  local room = frame - top - bottom - #sections * sectionH
  local rowH = n > 0 and math.floor(room / n) or Layout.ROW_MAX
  rowH = math.max(Layout.ROW_MIN, math.min(Layout.ROW_MAX, rowH))
  local icon = math.min(ICON_MAX, rowH - 4)

  local gap = edit and GAP_EDIT or GAP
  local widest = 0
  for _, row in ipairs(rows) do widest = math.max(widest, (row.count or 0) + (edit and 1 or 0)) end
  local labelW = math.max(Layout.LABEL_MIN, math.min(Layout.LABEL_MAX, math.ceil(tonumber(opts.labelWidth) or 0)))
  local left = Layout.PAD + STATUS + 5 + labelW + 4
  local icons = widest * (icon + gap)
  local width = math.max(Layout.MIN_WIDTH, left + icons + (edit and 0 or TIME_W) + Layout.PAD)
  local timeX = width - Layout.PAD - TIME_W

  local g = { width = width, rowHeight = rowH, icon = icon, order = order, sections = {}, rows = {} }
  if edit then
    g.editBar = { y = Layout.HEADER, h = Layout.EDIT_BAR }
  else
    g.strip = { y = Layout.HEADER, h = Layout.STRIP }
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
    local cy = y + (rowH - icon) / 2
    local cells = {}
    for j = 1, row.count or 0 do cells[j] = { x = left + (j - 1) * (icon + gap), y = cy } end
    g.rows[i] = {
      y = y, h = rowH,
      status = { x = Layout.PAD, y = y + (rowH - STATUS) / 2, size = STATUS },
      label = { x = Layout.PAD + STATUS + 5, y = y, w = labelW, h = rowH },
      cells = cells,
      add = edit and { x = left + (row.count or 0) * (icon + gap) + 2, y = cy } or nil,
      time = not edit and { x = timeX, y = y, w = TIME_W, h = rowH } or nil,
    }
    y = y + rowH
  end

  g.height = math.max(frame, y + bottom)
  if not edit then g.footer = { y = g.height - Layout.FOOTER - 2, h = Layout.FOOTER } end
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
