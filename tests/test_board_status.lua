-- Core/Board.lua, status: what is active, what is ready, Forever's stacking rules (one crit bonus, class buffs,
-- food by its dish name, weapon enchants per hand, shared cooldowns)
local T = ...

local ns = T.pureNs()
local Build = ns.Board.Build

local function State(over)
  local state = { now = 1000, auras = {}, auraNames = {}, count = function() return 0 end, weapon = {},
    gear = { MH = "blade" }, engineer = false, itemName = function() return nil end, cooldown = {} }
  for k, v in pairs(over or {}) do state[k] = v end
  return state
end

local function Carry(map) return function(id) return map[id] or 0 end end

local function RowOf(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

local function Cell(row, id)
  for _, cell in ipairs(row.cells) do if cell.id == id then return cell end end
end

local function Items(list)
  local ids = {}
  for i, occupant in ipairs(list or {}) do ids[i] = occupant.item or occupant.classBuff or occupant.buff end
  return ids
end

local MONGOOSE, GRIZZLY = { expires = 3000 }, { expires = 2500 }

T.describe("Board status", function()
  T.it("marks the row active while the buff is up", function()
    local rows = Build(State({ auras = { [17626] = { expires = 4600 } } }), "WARRIOR_FURY", {})
    local flask = RowOf(rows, "FLASK")
    T.eq(flask.status, "active")
    T.eq(flask.expires, 4600)
    T.eq(flask.occupant.item, 13510)
    T.eq(Cell(flask, 13510).active, true)
  end)

  T.it("finds a buff by the item's spell from the client when Data/Items.lua has another ID", function()
    local rows = Build(State({ auras = { [99999] = { expires = 4600 } },
      itemSpell = function(id) if id == 13510 then return "Flask of the Titans", 99999 end end }), "WARRIOR_FURY", {})
    T.eq(RowOf(rows, "FLASK").status, "active")
    T.eq(RowOf(rows, "FLASK").occupant.item, 13510)
  end)

  T.it("is missing with nothing up or carried, and ready with a carried item", function()
    T.eq(RowOf(Build(State(), "WARRIOR_FURY", {}), "FLASK").status, "missing")
    local rows = Build(State({ count = Carry({ [13510] = 2 }) }), "WARRIOR_FURY", {})
    T.eq(RowOf(rows, "FLASK").status, "ready")
    T.eq(Cell(RowOf(rows, "FLASK"), 13510).ready, true)
  end)

  T.it("counts Grizzly as partial, not clash, while Mongoose is up", function()
    local rows = Build(State({ auras = { [17538] = MONGOOSE }, count = Carry({ [250351] = 1 }) }), "WARRIOR_FURY", {})
    local cell = Cell(RowOf(rows, "STRENGTH"), 250351)
    T.eq(cell.partial, { "CRIT" })
    T.eq(cell.clash, {})
    T.eq(cell.ready, true)
    T.eq(RowOf(rows, "STRENGTH").status, "ready")
    T.eq(RowOf(rows, "AGICRIT").status, "active")
  end)

  T.it("does not count Grizzly as ready for a mage while Mongoose is up", function()
    local rows = Build(State({ auras = { [17538] = MONGOOSE }, count = Carry({ [250351] = 1 }) }), "MAGE_ARCANE", {})
    local crit = RowOf(rows, "CRIT")
    local cell = Cell(crit, 250351)
    T.eq(cell.ready, false)
    T.eq(Items(cell.taken), { 13452 })
    T.eq(cell.clash, {})
    T.eq(crit.status, "active")
  end)

  T.it("marks a clash when all of an item's groups are held by others", function()
    -- warrior: Juju Power holds strength, Mongoose holds crit: Grizzly would add nothing
    local rows = Build(State({ auras = { [16323] = { expires = 2000 }, [17538] = MONGOOSE },
      count = Carry({ [250351] = 1 }) }), "WARRIOR_FURY", {})
    local cell = Cell(RowOf(rows, "STRENGTH"), 250351)
    T.eq(Items(cell.clash), { 13452 })
    T.eq(Items(cell.taken), { 12451 })
    T.eq(cell.ready, false)
  end)

  T.it("keeps AGICRIT yellow when only crit is filled", function()
    local rows = Build(State({ auras = { [1250986] = GRIZZLY }, count = Carry({ [13452] = 1 }) }), "ROGUE_COMBAT", {})
    local row = RowOf(rows, "AGICRIT")
    T.eq(row.status, "ready")
    T.eq(Cell(row, 13452).partial, { "CRIT" })
    T.eq(RowOf(rows, "STRENGTH").status, "active")
  end)

  T.it("fills both regeneration rows with Wicked Regeneration and the health row with either elixir", function()
    local up = { expires = 2000 }
    local rows = Build(State({ auras = { [1250932] = up, [1250931] = up } }), "PRIEST_HOLY", {})
    for _, key in ipairs({ "MANAREGEN", "HEALTHREGEN", "HEALTH" }) do T.eq(RowOf(rows, key).status, "active", key) end
    T.eq(RowOf(Build(State({ auras = { [1250920] = up } }), "PRIEST_HOLY", {}), "HEALTH").status, "active")
  end)

  T.it("counts the Intellect of Elixir of Cunning", function()
    local rows = Build(State({ auras = { [1250918] = { expires = 2000 } } }), "SHAMAN_RESTO", {})
    T.eq(RowOf(rows, "INTELLECT").status, "active")
    T.eq(RowOf(rows, "CRIT").status, "missing")
  end)

  T.it("fills INTELLECT with Arcane Brilliance", function()
    local rows = Build(State({ auras = { [23028] = { expires = 5000 } } }), "SHAMAN_ELE", {})
    local row = RowOf(rows, "INTELLECT")
    T.eq(row.status, "active")
    T.eq(row.occupant.classBuff, 23028)
    T.eq(Items(Cell(row, 9179).taken), { 23028 })
  end)

  T.it("treats Juju Power and Greater Strength as one row", function()
    local rows = Build(State({ auras = { [11405] = { expires = 2000 } }, count = Carry({ [12451] = 1 }) }), "WARRIOR_FURY", {})
    local row = RowOf(rows, "STRENGTH")
    T.eq(row.status, "active")
    T.eq(row.occupant.item, 9206)
    T.eq(Cell(row, 12451).ready, false)
    T.eq(Cell(row, 12451).clash, {})
  end)

  T.it("detects food by its dish name", function()
    local names = { [20452] = "Smoked Desert Dumplings" }
    local rows = Build(State({ auraNames = { ["Smoked Desert Dumplings"] = { expires = 1900 } },
      itemName = function(id) return names[id] end }), "WARRIOR_FURY", {})
    local row = RowOf(rows, "FOOD")
    T.eq(row.status, "active")
    T.eq(row.occupant.item, 20452)
    T.eq(Cell(row, 20452).active, true)
  end)

  T.it("detects food by the Well Fed name", function()
    local rows = Build(State({ wellFedName = "Well Fed", auraNames = { ["Well Fed"] = { expires = 1900 } } }),
      "WARRIOR_FURY", {})
    local row = RowOf(rows, "FOOD")
    T.eq(row.status, "active")
    T.eq(row.occupant.buff, "Well Fed")
    T.eq(row.expires, 1900)
  end)

  T.it("calls a stock row stocked, not active, when anything is carried", function()
    T.eq(RowOf(Build(State(), "WARRIOR_FURY", {}), "POTION").status, "missing")
    T.eq(RowOf(Build(State({ count = Carry({ [5633] = 3 }) }), "WARRIOR_FURY", {}), "POTION").status, "stocked")
    T.eq(RowOf(Build(State({ count = Carry({ [9421] = 1 }) }), "WARRIOR_FURY", {}), "RUNE").status, "stocked")
  end)

  T.it("passes the shared potion cooldown to POTION and SITUATIONAL", function()
    local cd = { start = 900, duration = 120 }
    local rows = Build(State({ cooldown = { POTION = cd } }), "ROGUE_COMBAT", { optional = { SITUATIONAL = true } })
    T.eq(RowOf(rows, "POTION").cooldown, cd)
    T.eq(RowOf(rows, "SITUATIONAL").cooldown, cd)
    T.eq(RowOf(rows, "RUNE").cooldown, nil)
  end)

  T.it("gives every carried icon its item's own cooldown (elixirs: 3 seconds)", function()
    local cd = { start = 999, duration = 3 }
    local rows = Build(State({ count = Carry({ [13452] = 2 }), itemCooldown = function() return cd end }), "ROGUE_COMBAT", {})
    local found
    for _, row in ipairs(rows) do
      for _, cell in ipairs(row.cells) do
        if cell.id == 13452 then found = cell end
        if cell.count == 0 then T.eq(cell.cooldown, nil) end
      end
    end
    T.eq(found.cooldown, cd)
  end)

  T.it("shows the shared cooldown on potions not carried, the own one on those carried", function()
    local shared = { start = 900, duration = 120 }
    local rows = Build(State({ count = Carry({ [5633] = 3 }), cooldown = { POTION = shared },
      itemCooldown = function() return nil end }), "WARRIOR_FURY", {})
    for _, cell in ipairs(RowOf(rows, "POTION").cells) do
      if cell.count > 0 then T.eq(cell.cooldown, nil) else T.eq(cell.cooldown, shared) end
    end
  end)

  T.it("fills the off-hand imbue row for a rogue's unknown enchant", function()
    local rows = Build(State({ gear = { MH = "blade", OH = "blade" }, weapon = { OH = { enchant = 77, expires = 2800 } } }),
      "ROGUE_COMBAT", {})
    T.eq(RowOf(rows, "IMBUE_OH").status, "active")
    T.eq(RowOf(rows, "IMBUE_OH").expires, 2800)
    T.eq(RowOf(rows, "IMBUE_MH").status, "missing")
  end)

  T.it("fills weapon and imbue rows of the same hand apart when the client tells them apart", function()
    local rows = Build(State({ gear = { MH = "blade", OH = "blade" },
      weapon = { IMBUE_OH = { enchant = 2630, expires = 2800 } } }), "ROGUE_COMBAT", {})
    T.eq(RowOf(rows, "IMBUE_OH").status, "active")
    local rows2 = Build(State({ weapon = { WEAPON_MH = { enchant = 1643, expires = 2800 } } }), "WARLOCK_AFFLI", {})
    T.eq(RowOf(rows2, "WEAPON_MH").status, "active")
    T.eq(RowOf(rows2, "IMBUE_MH").status, "missing")
  end)

  T.it("fills the weapon row for a warrior's unknown enchant", function()
    local rows = Build(State({ weapon = { MH = { enchant = 77, expires = 2800 } } }), "WARRIOR_FURY", {})
    T.eq(RowOf(rows, "WEAPON_MH").status, "active")
  end)

  T.it("knows an oil by its enchant once Data/Items.lua has it", function()
    local saved = ns.Data.ITEMS[3824].enchant
    ns.Data.ITEMS[3824].enchant = 25
    local rows = Build(State({ weapon = { MH = { enchant = 25, expires = 2800 } } }), "PALADIN_RET", {})
    ns.Data.ITEMS[3824].enchant = saved
    T.eq(Cell(RowOf(rows, "WEAPON_MH"), 3824).active, true)
  end)

  T.it("judges a stone per hand: the other hand's enchant does not touch it", function()
    local saved = ns.Data.ITEMS[12404].enchant
    ns.Data.ITEMS[12404].enchant = 1643
    local rows = Build(State({ gear = { MH = "blade", OH = "blade" }, count = Carry({ [12404] = 4 }),
      weapon = { OH = { enchant = 1643, expires = 2800 } } }), "WARRIOR_FURY", {})
    ns.Data.ITEMS[12404].enchant = saved
    local main = Cell(RowOf(rows, "WEAPON_MH"), 12404)
    T.eq(main.partial, {})
    T.eq(main.active, false)
    T.eq(main.ready, true)
    T.eq(Cell(RowOf(rows, "WEAPON_OH"), 12404).active, true)
  end)

  T.it("does not compare a secret expiry", function()
    local SECRET = {}
    local saved = rawget(_G, "issecretvalue")
    rawset(_G, "issecretvalue", function(v) return v == SECRET end)
    local ok, rows = pcall(Build, State({ auras = { [17626] = { expires = SECRET } } }), "WARRIOR_FURY", {})
    rawset(_G, "issecretvalue", saved)
    T.truthy(ok, tostring(rows))
    local flask = RowOf(rows, "FLASK")
    T.eq(flask.status, "active")
    T.eq(flask.expires, nil)
  end)

  T.it("keeps active cells with onlyCarried", function()
    local rows = Build(State({ auras = { [17626] = { expires = 4600 } } }), "WARRIOR_FURY", { onlyCarried = true })
    T.eq(#RowOf(rows, "FLASK").cells, 1)
  end)
end)
