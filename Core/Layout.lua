-- Where the board puts things, pure: for a layout and the rows to show, the board's size and the place of each
-- row's status mark, name, icons and time left. The board (UI/Board.lua) and the layout previews in the options
-- (UI/Options.lua) both draw from it. Coordinates from the board's top left corner, y growing downwards.
--   full    one row per group: status · name · every icon · time left
--   column  status · one icon · time left (as ElixirBoard had it)
--   bar     one icon per group side by side, the status in its corner, the time left below
local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.LIST = { "full", "column", "bar" }
Layout.DEFAULT_ICON = { full = 30, column = 32, bar = 32 }
Layout.MIN_ICON, Layout.MAX_ICON = 20, 44

local PAD, STATUS, LABEL_W, TIMER_W, ROW_GAP, GAP, HEADER = 10, 16, 132, 44, 6, 4, 26
local BAR_PAD, BAR_GAP, BAR_HEADER, BAR_STATUS, BAR_TIME = 6, 6, 22, 14, 14
local BUTTONS = 40 -- the cog and the arrow, top right

local function Icon(layout, size)
  size = tonumber(size) or Layout.DEFAULT_ICON[layout]
  return math.max(Layout.MIN_ICON, math.min(Layout.MAX_ICON, math.floor(size + 0.5)))
end

local function On(value) return value ~= false end

-- rows: { { count = icons in the row } }; opts: { iconSize, labels (full), time }
-- -> { layout, iconSize, width, height, rows = { { status = { x, y, size }, label = { x, y, w, h }|nil,
--      cells = { { x, y } }, time = { x, y, w, h, align, font = "small"|"large" }|nil } } }
function Layout.Compute(layout, rows, opts)
  if not Layout.DEFAULT_ICON[layout] then layout = "full" end
  opts = opts or {}
  local icon = Icon(layout, opts.iconSize)
  local showTime = On(opts.time)
  local g = { layout = layout, iconSize = icon, rows = {} }

  if layout == "bar" then
    for i in ipairs(rows) do
      local x = BAR_PAD + (i - 1) * (icon + BAR_GAP)
      g.rows[i] = {
        status = { x = x - 4, y = BAR_HEADER - 4, size = BAR_STATUS },
        cells = { { x = x, y = BAR_HEADER } },
        time = showTime and { x = x - 6, y = BAR_HEADER + icon + 1, w = icon + 12, h = 12, align = "CENTER", font = "small" } or nil,
      }
    end
    local n = #rows
    g.width = math.max(BAR_PAD * 2 + n * icon + math.max(0, n - 1) * BAR_GAP, BAR_PAD * 2 + BUTTONS)
    g.height = BAR_HEADER + icon + (showTime and BAR_TIME or 0) + BAR_PAD
    return g
  end

  local column = layout == "column"
  local labels = not column and On(opts.labels)
  local left = PAD + STATUS + 4 + (labels and LABEL_W or 0)
  local widest = column and 1 or 0
  for i, row in ipairs(rows) do
    local top = HEADER + (i - 1) * (icon + ROW_GAP)
    local count = column and 1 or (row.count or 0)
    widest = math.max(widest, count)
    local cells = {}
    for j = 1, count do cells[j] = { x = left + (j - 1) * (icon + GAP), y = top } end
    g.rows[i] = {
      status = { x = PAD, y = top + (icon - STATUS) / 2, size = STATUS },
      label = labels and { x = PAD + STATUS + 6, y = top, w = LABEL_W - 8, h = icon } or nil,
      cells = cells,
      time = showTime and { x = left + count * (icon + GAP) + 2, y = top, w = TIMER_W, h = icon, align = "LEFT",
        font = column and "large" or "small" } or nil,
    }
  end
  local icons = widest * icon + math.max(0, widest - 1) * GAP
  local width = PAD * 2 + STATUS + 4 + (labels and LABEL_W or 0) + icons + (showTime and GAP + TIMER_W or 0)
  if labels then width = math.max(width, 220) end
  g.width = math.max(width, PAD * 2 + BUTTONS)
  g.height = HEADER + math.max(0, #rows * (icon + ROW_GAP) - ROW_GAP) + PAD
  return g
end
