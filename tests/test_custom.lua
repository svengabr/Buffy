-- Core/Custom.lua and Core/Board.lua with the player's own order, hidden items and added items (edit mode)
local T = ...

local ns = T.pureNs()
local Custom, Build = ns.Custom, ns.Board.Build

local function State(over)
  local state = { now = 1000, auras = {}, auraNames = {}, count = function() return 0 end, weapon = {},
    gear = { MH = "blade" }, engineer = false, itemName = function() return nil end, cooldown = {} }
  for k, v in pairs(over or {}) do state[k] = v end
  return state
end

local function RowOf(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

local function Ids(row)
  local ids = {}
  for i, cell in ipairs(row and row.cells or {}) do ids[i] = cell.id end
  return ids
end

local function BuildWith(db, spec, state)
  return Build(state or State(), spec, { custom = Custom.Of(db, spec) })
end

T.describe("Custom", function()
  T.it("moves an icon to the front and keeps that order", function()
    local db = {}
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 12451, 9206, 250351 })
    Custom.Move(db, "WARRIOR_FURY", "STRENGTH", { 12451, 9206, 250351 }, 3, 1)
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 250351, 12451, 9206 })
    Custom.Move(db, "WARRIOR_FURY", "STRENGTH", { 250351, 12451, 9206 }, 1, 2)
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 12451, 250351, 9206 })
  end)

  T.it("keeps the order per spec and leaves other specs alone", function()
    local db = {}
    Custom.Move(db, "WARRIOR_FURY", "STRENGTH", { 12451, 9206, 250351 }, 2, 1)
    T.eq(Ids(RowOf(BuildWith(db, "PALADIN_RET"), "STRENGTH")), { 12451, 9206, 250351 })
  end)

  T.it("puts items the order does not know yet behind the ordered ones", function()
    local db = { WARRIOR_FURY = { STRENGTH = { order = { 9206 } } } }
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 9206, 12451, 250351 })
  end)

  T.it("hides an item and brings it back", function()
    local db = {}
    Custom.Remove(db, "WARRIOR_FURY", "STRENGTH", 12451)
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 9206, 250351 })
    Custom.Add(db, "WARRIOR_FURY", "STRENGTH", 12451)
    T.eq(Ids(RowOf(BuildWith(db, "WARRIOR_FURY"), "STRENGTH")), { 12451, 9206, 250351 })
  end)

  T.it("never hides the last icon of a row", function()
    local db = {}
    T.eq(Custom.Remove(db, "DRUID_BEAR", "ENEMYDMG", 9088, 1), false)
    T.eq(Ids(RowOf(BuildWith(db, "DRUID_BEAR"), "ENEMYDMG")), { 9088 })
  end)

  T.it("adds an item Buffy does not know, marked as the player's own, at the end", function()
    local db = {}
    Custom.Add(db, "DRUID_BEAR", "WEAPON_MH", 99001)
    local row = RowOf(BuildWith(db, "DRUID_BEAR"), "WEAPON_MH")
    local ids = Ids(row)
    T.eq(ids[#ids], 99001)
    T.eq(row.cells[#row.cells].own, true)
    T.eq(row.cells[1].own, nil)
  end)

  T.it("takes an added item that Buffy knows for its group without a second copy", function()
    local db = {}
    Custom.Add(db, "DRUID_BEAR", "WEAPON_MH", 12643)
    local ids = Ids(RowOf(BuildWith(db, "DRUID_BEAR"), "WEAPON_MH"))
    local n = 0
    for _, id in ipairs(ids) do if id == 12643 then n = n + 1 end end
    T.eq(n, 1)
  end)

  T.it("counts and judges an unknown added buff item by the client's use spell", function()
    local db = {}
    Custom.Add(db, "DRUID_BEAR", "FLASK", 99002)
    local state = State({
      count = function(id) return id == 99002 and 3 or 0 end,
      itemSpell = function(id) if id == 99002 then return "Strange Flask", 777 end end,
    })
    local row = RowOf(BuildWith(db, "DRUID_BEAR", state), "FLASK")
    T.eq(row.status, "ready")
    state.auras = { [777] = { name = "Strange Flask", expires = 1600 } }
    row = RowOf(BuildWith(db, "DRUID_BEAR", state), "FLASK")
    T.eq(row.status, "active")
    T.eq(row.expires, 1600)
    T.eq(row.cells[#row.cells].active, true)
  end)

  T.it("forgets a hidden added item instead of hiding it", function()
    local db = {}
    Custom.Add(db, "DRUID_BEAR", "WEAPON_MH", 99001)
    Custom.Remove(db, "DRUID_BEAR", "WEAPON_MH", 99001)
    T.eq(Custom.Of(db, "DRUID_BEAR").WEAPON_MH, nil)
    T.eq(Custom.Changed(db, "DRUID_BEAR"), false)
  end)

  T.it("resets one spec", function()
    local db = {}
    Custom.Move(db, "WARRIOR_FURY", "STRENGTH", { 12451, 9206, 250351 }, 2, 1)
    Custom.Move(db, "PALADIN_RET", "STRENGTH", { 12451, 9206, 250351 }, 2, 1)
    T.eq(Custom.Changed(db, "WARRIOR_FURY"), true)
    Custom.Reset(db, "WARRIOR_FURY")
    T.eq(Custom.Changed(db, "WARRIOR_FURY"), false)
    T.eq(Custom.Changed(db, "PALADIN_RET"), true)
  end)

  T.it("tells which row a known item belongs in", function()
    local rows = ns.Data.SPECS.DRUID_BEAR.rows
    T.eq(Custom.Fits(12643, rows, "WEAPON_MH"), true)
    T.eq(Custom.Fits(13510, rows, "WEAPON_MH"), false)
    T.eq(Custom.Fits(99001, rows, "WEAPON_MH"), true) -- (unknown: the player knows best)
  end)

  T.it("copes with an unknown added item in the crit and intellect rows, which sort themselves", function()
    local db = {}
    Custom.Add(db, "PALADIN_HOLY", "CRIT", 99003)
    Custom.Add(db, "PALADIN_HOLY", "INTELLECT", 99004)
    local rows = BuildWith(db, "PALADIN_HOLY")
    local crit, int = Ids(RowOf(rows, "CRIT")), Ids(RowOf(rows, "INTELLECT"))
    T.eq(crit[#crit], 99003)
    local found = false
    for _, id in ipairs(int) do if id == 99004 then found = true end end
    T.truthy(found, "the added item is not in the intellect row")
  end)

  T.it("judges an unknown item added to both hands in each hand's row", function()
    local db = {}
    Custom.Add(db, "ROGUE_COMBAT", "WEAPON_MH", 99005)
    Custom.Add(db, "ROGUE_COMBAT", "WEAPON_OH", 99005)
    local state = State({ gear = { MH = "blade", OH = "blade" }, count = function(id) return id == 99005 and 5 or 0 end })
    local rows = BuildWith(db, "ROGUE_COMBAT", state)
    T.eq(RowOf(rows, "WEAPON_MH").status, "ready")
    T.eq(RowOf(rows, "WEAPON_OH").status, "ready")
  end)

  T.it("lets a custom order win over the crit sorting of the group", function()
    local db = {}
    local ids = Ids(RowOf(BuildWith(db, "DRUID_BALANCE"), "CRIT"))
    Custom.Move(db, "DRUID_BALANCE", "CRIT", ids, #ids, 1)
    T.eq(Ids(RowOf(BuildWith(db, "DRUID_BALANCE"), "CRIT"))[1], ids[#ids])
  end)
end)
