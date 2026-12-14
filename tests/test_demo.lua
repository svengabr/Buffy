-- Core/Demo.lua: the made-up consumables of /buffy shots. The board built from them shows a bit of everything
-- (up with time left, waiting in the bags, missing, potions carried with the cooldown running), for every spec.
local T = ...

local ns = T.pureNs()
local Build, State = ns.Board.Build, ns.Demo.State

local NOW, START = 5000, 4900

local function Base()
  return { now = NOW, auras = { [17626] = { expires = 9999 } }, auraNames = {}, count = function() return 7 end,
    weapon = { WEAPON_MH = { enchant = 1, expires = 9999 } }, gear = { MH = "blade", OH = "blade", ranged = "bow" },
    engineer = false, itemName = function() return nil end, cooldown = {} }
end

local function Statuses(rows)
  local seen = {}
  for _, row in ipairs(rows) do seen[row.status] = (seen[row.status] or 0) + 1 end
  return seen
end

local function RowOf(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

T.describe("Demo", function()
  T.it("shows rows up, waiting in the bags and missing, and the potions carried", function()
    local rows = Build(State(Base(), "WARRIOR_FURY", {}, START), "WARRIOR_FURY", {})
    local seen = Statuses(rows)
    T.truthy((seen.active or 0) >= 3, "fewer than three rows up")
    T.truthy((seen.ready or 0) >= 1, "no row waiting in the bags")
    T.truthy((seen.missing or 0) >= 1, "no row missing")
    T.eq(RowOf(rows, "POTION").status, "stocked")
  end)

  T.it("runs the potion cooldown and counts the time left from the start of the demo", function()
    local state = State(Base(), "WARRIOR_FURY", {}, START)
    T.eq(state.cooldown.POTION, { start = START - 35, duration = 120 })
    local rows = Build(state, "WARRIOR_FURY", {})
    for _, row in ipairs(rows) do
      if row.status == "active" then
        T.truthy(row.expires and row.expires > NOW, row.key .. " has no time left")
      end
    end
    local later = Base()
    later.now = NOW + 60
    T.eq(Build(State(later, "WARRIOR_FURY", {}, START), "WARRIOR_FURY", {})[1].expires, rows[1].expires)
  end)

  T.it("leaves out the player's own buffs, bags and weapon enchants", function()
    local state = State(Base(), "WARRIOR_FURY", {}, START)
    T.eq(state.auras[17626], nil)
    T.eq(state.weapon, {})
    T.eq(state.count(13510) <= 5, true)
  end)

  T.it("keeps to the rows the options show", function()
    local rows = Build(State(Base(), "WARRIOR_FURY", { hidden = { FLASK = true } }, START), "WARRIOR_FURY",
      { hidden = { FLASK = true } })
    T.eq(RowOf(rows, "FLASK"), nil)
    T.truthy(#rows > 0)
  end)

  T.it("has rows up for every spec", function()
    for key in pairs(ns.Data.SPECS) do
      local rows = Build(State(Base(), key, {}, START), key, {})
      T.truthy((Statuses(rows).active or 0) >= 1, key .. " has no row up")
    end
  end)
end)
