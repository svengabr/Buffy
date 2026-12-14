-- Core/Layout.lua: where the board puts each status mark, name, icon and time left, for the three layouts
local T = ...

local ns = T.pureNs()
local Compute = ns.Layout.Compute

local ROWS = { { count = 3 }, { count = 1 } }

T.describe("Layout", function()
  T.it("lays out the full view: status, name, every icon, time left", function()
    local g = Compute("full", ROWS, { iconSize = 30, labels = true, time = true })
    T.eq(g.iconSize, 30)
    T.eq(g.width, 10 * 2 + 16 + 4 + 132 + 3 * 34 + 44)
    T.eq(g.height, 26 + 2 * 36 - 6 + 10)
    local row2 = g.rows[2]
    T.eq(row2.status, { x = 10, y = 62 + 7, size = 16 })
    T.eq(row2.label, { x = 10 + 16 + 6, y = 62, w = 124, h = 30 })
    T.eq(g.rows[1].cells, { { x = 162, y = 26 }, { x = 196, y = 26 }, { x = 230, y = 26 } })
    T.eq(g.rows[1].time, { x = 162 + 3 * 34 + 2, y = 26, w = 44, h = 30, align = "LEFT", font = "small" })
  end)

  T.it("drops the names and their room in the full view when names are off", function()
    local g = Compute("full", ROWS, { iconSize = 30, labels = false, time = true })
    T.eq(g.rows[1].label, nil)
    T.eq(g.rows[1].cells[1].x, 30)
    T.eq(g.width, 10 * 2 + 16 + 4 + 3 * 34 + 44)
  end)

  T.it("lays out the column: one icon per row, the time beside it in the larger font", function()
    local g = Compute("column", ROWS, { iconSize = 32, time = true })
    T.eq(#g.rows[1].cells, 1)
    T.eq(g.rows[1].label, nil)
    T.eq(g.width, 10 * 2 + 16 + 4 + 32 + 4 + 44)
    T.eq(g.rows[2].time.font, "large")
    T.eq(g.height, 26 + 2 * 38 - 6 + 10)
  end)

  T.it("narrows the column when the time is off", function()
    local g = Compute("column", ROWS, { iconSize = 32, time = false })
    T.eq(g.rows[1].time, nil)
    T.eq(g.width, 10 * 2 + 16 + 4 + 32)
  end)

  T.it("lays out the bar: icons side by side, status in the corner, time below", function()
    local g = Compute("bar", { { count = 3 }, { count = 1 }, { count = 2 } }, { iconSize = 32, time = true })
    T.eq(g.width, 6 * 2 + 3 * 32 + 2 * 6)
    T.eq(g.height, 22 + 32 + 14 + 6)
    T.eq(g.rows[2].cells, { { x = 6 + 38, y = 22 } })
    T.eq(g.rows[2].status, { x = 6 + 38 - 4, y = 22 - 4, size = 14 })
    T.eq(g.rows[2].time, { x = 6 + 38 - 6, y = 22 + 32 + 1, w = 44, h = 12, align = "CENTER", font = "small" })
  end)

  T.it("drops the time row of the bar when the time is off", function()
    local g = Compute("bar", ROWS, { iconSize = 32, time = false })
    T.eq(g.rows[1].time, nil)
    T.eq(g.height, 22 + 32 + 6)
  end)

  T.it("keeps room for the cog and the arrow on a short bar", function()
    T.truthy(Compute("bar", { { count = 1 } }, { iconSize = 24, time = true }).width >= 52)
  end)

  T.it("keeps the icon size between 20 and 44 px, the layout's own size when none is set", function()
    T.eq(Compute("full", ROWS, { iconSize = 99 }).iconSize, 44)
    T.eq(Compute("bar", ROWS, { iconSize = 5 }).iconSize, 20)
    T.eq(Compute("column", ROWS, {}).iconSize, 32)
    T.eq(Compute("full", ROWS, {}).iconSize, 30)
  end)

  T.it("takes an unknown layout for the full view and copes with no rows", function()
    T.eq(Compute("nope", ROWS, {}).layout, "full")
    local g = Compute("bar", {}, {})
    T.eq(g.rows, {})
    T.truthy(g.width > 0 and g.height > 0)
  end)
end)
