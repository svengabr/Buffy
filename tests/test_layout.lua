-- Core/Layout.lua: the panel beside the character frame. Rows in sections, spread over the frame's height with no
-- scrolling; the row height and icon size follow the number of rows.
local T = ...

local ns = T.pureNs()
local Layout = ns.Layout

local function Rows(keys, count)
  local rows = {}
  for i, key in ipairs(keys) do rows[i] = { key = key, count = count or 2 } end
  return rows
end

local BEAR = { "FLASK", "STRENGTH", "AGICRIT", "ATTACKPOWER", "HEALTHARMOR", "ENEMYDMG", "FOOD", "CHILI", "ALCOHOL",
  "WEAPON_MH", "POTION", "RUNE" }

local function Bottom(g)
  local low = 0
  for _, row in pairs(g.rows) do low = math.max(low, row.y + row.h) end
  return low
end

T.describe("Layout", function()
  T.it("sorts rows into sections: elixirs, food, weapon, extras, stock", function()
    local g = Layout.Panel(Rows({ "FLASK", "BLASTED", "FOOD", "WEAPON_MH", "SCROLL", "POTION", "ALCOHOL" }), { height = 500 })
    T.eq(g.order, { 1, 3, 7, 4, 2, 5, 6 })
    local keys = {}
    for i, section in ipairs(g.sections) do keys[i] = section.key end
    T.eq(keys, { "ELIXIRS", "FOOD", "WEAPON", "EXTRA", "STOCK" })
  end)

  T.it("leaves out sections without rows", function()
    local g = Layout.Panel(Rows({ "FLASK", "POTION" }), { height = 500 })
    T.eq(#g.sections, 2)
  end)

  T.it("fills the frame's height with no row below the footer", function()
    local g = Layout.Panel(Rows(BEAR), { height = 500 })
    T.eq(g.height, 500)
    T.truthy(Bottom(g) <= g.footer.y, "a row reaches into the footer")
    T.eq(g.rowHeight, Layout.ROW_MAX)
  end)

  T.it("makes rows lower when there are many, never below the minimum", function()
    local keys = {}
    for i = 1, 16 do keys[i] = BEAR[(i - 1) % #BEAR + 1] end
    local g12 = Layout.Panel(Rows(BEAR), { height = 420 })
    local g16 = Layout.Panel(Rows(keys), { height = 420 })
    T.truthy(g16.rowHeight < g12.rowHeight, "16 rows are not lower than 12")
    T.eq(g16.height, 420)
    T.truthy(Bottom(g16) <= g16.footer.y)
    T.truthy(g16.icon <= g16.rowHeight - 2)
  end)

  T.it("grows past the frame instead of cutting rows off", function()
    local keys = {}
    for i = 1, 30 do keys[i] = "FLASK" end
    local g = Layout.Panel(Rows(keys), { height = 300 })
    T.eq(g.rowHeight, Layout.ROW_MIN)
    T.truthy(g.height > 300)
    T.truthy(Bottom(g) <= g.footer.y)
  end)

  T.it("swaps the footer for the edit bar and adds a slot for a new item in edit mode", function()
    local plain = Layout.Panel(Rows(BEAR, 2), { height = 500 })
    local edit = Layout.Panel(Rows(BEAR, 2), { height = 500, edit = true })
    T.truthy(edit.editBar ~= nil and plain.editBar == nil)
    T.eq(#plain.rows[1].cells, 2)
    T.truthy(edit.rows[1].add ~= nil and plain.rows[1].add == nil)
    T.eq(edit.rows[1].time, nil)
    T.truthy(edit.rows[1].add.x > edit.rows[1].cells[2].x)
    local spacing = function(g) return g.rows[1].cells[2].x - g.rows[1].cells[1].x - g.icon end
    T.truthy(spacing(edit) > spacing(plain), "no more room between the icons in edit mode")
    T.truthy(Bottom(edit) <= edit.height)
  end)

  T.it("keeps every icon of a row on one line, the panel wider for a long row", function()
    local narrow = Layout.Panel(Rows({ "FLASK" }, 2), { height = 400 })
    local wide = Layout.Panel(Rows({ "FLASK", "POTION" }, 9), { height = 400 })
    T.eq(narrow.width, Layout.MIN_WIDTH)
    T.truthy(wide.width > narrow.width)
    local cells = wide.rows[2].cells
    T.eq(cells[9].y, cells[1].y)
    T.truthy(cells[9].x + wide.icon <= wide.rows[2].time.x, "icons run into the time")
  end)

  T.it("makes the name column as wide as the longest name, within limits", function()
    local short = Layout.Panel(Rows(BEAR), { height = 500 })
    local long = Layout.Panel(Rows(BEAR), { height = 500, labelWidth = 120 })
    local huge = Layout.Panel(Rows(BEAR), { height = 500, labelWidth = 900 })
    T.eq(long.rows[1].label.w, 120)
    T.eq(long.rows[1].cells[1].x - short.rows[1].cells[1].x, 120 - short.rows[1].label.w)
    T.eq(huge.rows[1].label.w, Layout.LABEL_MAX)
    T.truthy(long.width >= short.width)
  end)

  T.it("centres status, name, icons and time in each row", function()
    local g = Layout.Panel(Rows(BEAR), { height = 500 })
    local row = g.rows[1]
    T.eq(row.cells[1].y, row.y + (row.h - g.icon) / 2)
    T.eq(row.label.y, row.y)
    T.eq(row.label.h, row.h)
    T.eq(row.status.y, row.y + (row.h - row.status.size) / 2)
  end)

  T.it("finds the slot a dragged icon lands in and the place it gets", function()
    local xs = { 10, 40, 70 }
    T.eq(Layout.DropIndex(xs, 0), 1)
    T.eq(Layout.DropIndex(xs, 30), 2)
    T.eq(Layout.DropIndex(xs, 90), 4)
    T.eq(Layout.MoveTarget(3, 1), 1) -- the last to the front
    T.eq(Layout.MoveTarget(1, 4), 3) -- the first behind the last
    T.eq(Layout.MoveTarget(2, 2), 2) -- dropped where it was
    T.eq(Layout.MoveTarget(2, 3), 2) -- dropped right behind itself: stays
  end)

  T.it("copes with no rows", function()
    local g = Layout.Panel({}, { height = 400 })
    T.eq(#g.sections, 0)
    T.eq(g.height, 400)
  end)
end)
