-- Core/Board.lua, rows: picks first, alternatives of the same group, filters by weapon, hand, class, profession
local T = ...

local ns = T.pureNs()
local Build = ns.Board.Build

local function State(over)
  local state = { now = 1000, auras = {}, auraNames = {}, count = function() return 0 end, weapon = {},
    gear = { MH = "blade" }, engineer = false, itemName = function() return nil end, cooldown = {} }
  for k, v in pairs(over or {}) do state[k] = v end
  return state
end

local function Keys(rows)
  local keys = {}
  for i, row in ipairs(rows) do keys[i] = row.key end
  return keys
end

local function RowOf(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

local function Ids(row)
  local ids = {}
  for i, cell in ipairs(row and row.cells or {}) do ids[i] = cell.id end
  return ids
end

local function Has(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

T.describe("Board rows", function()
  T.it("shows the Fury warrior's rows in display order", function()
    local keys = Keys(Build(State(), "WARRIOR_FURY", {}))
    T.eq({ keys[1], keys[2], keys[3], keys[4], keys[5], keys[6] },
      { "FLASK", "STRENGTH", "AGICRIT", "ATTACKPOWER", "HEALTHARMOR", "PHYSICAL" })
  end)

  T.it("puts the pick first and alternatives after", function()
    T.eq(Ids(RowOf(Build(State(), "WARRIOR_FURY", {}), "STRENGTH")), { 12451, 9206, 250351 })
    T.eq(Ids(RowOf(Build(State(), "PALADIN_RET", {}), "STRENGTH")), { 12451, 9206, 250351 })
  end)

  T.it("keeps alternatives to the families of the picks", function()
    local food = Ids(RowOf(Build(State(), "WARRIOR_FURY", {}), "FOOD"))
    T.eq(food, { 20452, 250070, 250071 })
    local hunterOil = Ids(RowOf(Build(State(), "HUNTER_BM", {}), "WEAPON_MH"))
    T.eq(hunterOil, { 20747, 20748 })
  end)

  T.it("puts Owl in a hunter's intellect row and in a balance druid's crit row", function()
    local hunter = Build(State(), "HUNTER_BM", {})
    T.truthy(Has(Ids(RowOf(hunter, "INTELLECT")), 250337))
    T.truthy(not Has(Ids(RowOf(hunter, "AGICRIT")), 250337))
    local balance = Build(State(), "DRUID_BALANCE", {})
    T.eq(Ids(RowOf(balance, "CRIT")), { 13452, 250337, 250338, 250348 })
    T.truthy(not Has(Ids(RowOf(balance, "INTELLECT")), 250337))
  end)

  T.it("shows sharpening stones for blades and weightstones for maces and staves", function()
    local blade = Ids(RowOf(Build(State({ gear = { MH = "blade" } }), "WARRIOR_FURY", {}), "WEAPON_MH"))
    T.truthy(Has(blade, 12404) and not Has(blade, 12643))
    local mace = Ids(RowOf(Build(State({ gear = { MH = "blunt" } }), "WARRIOR_FURY", {}), "WEAPON_MH"))
    T.truthy(Has(mace, 12643) and not Has(mace, 12404))
    local staff = Ids(RowOf(Build(State({ gear = { MH = "staff" } }), "DRUID_CAT", {}), "WEAPON_MH"))
    T.truthy(Has(staff, 12643) and not Has(staff, 12404))
  end)

  T.it("hides off-hand rows without an off-hand weapon", function()
    for _, gear in ipairs({ { MH = "blade", OH = "shield" }, { MH = "blade", OH = "held" }, { MH = "blade" },
      { MH = "blade", twoHand = true } }) do
      local rows = Build(State({ gear = gear }), "ROGUE_COMBAT", {})
      T.eq(RowOf(rows, "IMBUE_OH"), nil)
      T.eq(RowOf(Build(State({ gear = gear }), "WARRIOR_FURY", {}), "WEAPON_OH"), nil)
    end
    T.truthy(RowOf(Build(State({ gear = { MH = "blade", OH = "blade" } }), "ROGUE_COMBAT", {}), "IMBUE_OH"))
  end)

  T.it("shows no weapon rows when unarmed", function()
    local rows = Build(State({ gear = {} }), "WARRIOR_FURY", {})
    T.eq(RowOf(rows, "WEAPON_MH"), nil)
  end)

  T.it("keeps oils off the off hand", function()
    local row = RowOf(Build(State({ gear = { MH = "blade", OH = "blade" } }), "WARRIOR_FURY", {}), "WEAPON_OH")
    T.eq(Ids(row), { 12404 })
  end)

  T.it("shows imbue scrolls only with a staff", function()
    T.eq(RowOf(Build(State({ gear = { MH = "blade" } }), "MAGE_FIRE", {}), "IMBUE_MH"), nil)
    T.eq(Ids(RowOf(Build(State({ gear = { MH = "staff" } }), "MAGE_FIRE", {}), "IMBUE_MH")), { 277500, 277502 })
  end)

  T.it("shows engineer-only explosives only to engineers", function()
    local opts = { optional = { EXPLOSIVE = true } }
    local plain = Ids(RowOf(Build(State(), "WARRIOR_FURY", opts), "EXPLOSIVE"))
    T.truthy(not Has(plain, 10646) and Has(plain, 260814))
    local engineer = Ids(RowOf(Build(State({ engineer = true }), "WARRIOR_FURY", opts), "EXPLOSIVE"))
    T.eq(engineer[1], 10646)
  end)

  T.it("keeps optional rows off by default", function()
    local rows = Build(State(), "WARRIOR_FURY", {})
    for _, key in ipairs({ "BLASTED", "SITUATIONAL", "EXPLOSIVE", "SCROLL" }) do T.eq(RowOf(rows, key), nil, key) end
    T.truthy(RowOf(Build(State(), "WARRIOR_FURY", { optional = { BLASTED = true } }), "BLASTED"))
  end)

  T.it("drops rows the player hid", function()
    T.eq(RowOf(Build(State(), "WARRIOR_FURY", { hidden = { PHYSICAL = true } }), "PHYSICAL"), nil)
  end)

  T.it("never shows an item in two rows of the same spec, except once per hand", function()
    local all = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true }
    for key in pairs(ns.Data.SPECS) do
      local rows = Build(State({ gear = { MH = "blade", OH = "blade", ranged = "bow" }, engineer = true }), key,
        { optional = all })
      local seen = {}
      for _, row in ipairs(rows) do
        local hand = row.key:match("_(MH)$") or row.key:match("_(OH)$") or ""
        for _, cell in ipairs(row.cells) do
          local tag = cell.id .. hand
          T.truthy(not seen[tag], key .. ": " .. cell.id .. " in " .. tostring(seen[tag]) .. " and " .. row.key)
          seen[tag] = row.key
        end
      end
    end
  end)

  T.it("shows no class items to other classes", function()
    local rows = Build(State({ gear = { MH = "blade", OH = "blade" } }), "WARRIOR_FURY",
      { optional = { SITUATIONAL = true } })
    for _, row in ipairs(rows) do
      for _, cell in ipairs(row.cells) do
        T.truthy(not Has({ 8928, 20844, 13603, 8008, 13444, 7676, 250954 }, cell.id), row.key .. " shows " .. cell.id)
      end
    end
  end)

  T.it("keeps situational potions in their own row", function()
    local rows = Build(State(), "ROGUE_COMBAT", { optional = { SITUATIONAL = true } })
    T.truthy(not Has(Ids(RowOf(rows, "POTION")), 250953))
    T.eq(Ids(RowOf(rows, "SITUATIONAL"))[1], 250953)
  end)

  T.it("drops cells not carried with onlyCarried", function()
    local count = function(id) return id == 9206 and 3 or 0 end
    T.eq(Ids(RowOf(Build(State({ count = count }), "WARRIOR_FURY", { onlyCarried = true }), "STRENGTH")), { 9206 })
    T.eq(RowOf(Build(State({ count = count }), "WARRIOR_FURY", { onlyCarried = true }), "PHYSICAL").cells, {})
  end)

  T.it("gives arrows to bow users and bullets to gun users", function()
    local opts = { optional = { AMMO = true } }
    T.eq(Ids(RowOf(Build(State({ gear = { MH = "blade", ranged = "bow" } }), "HUNTER_MM", opts), "AMMO")), { 274387 })
    T.eq(Ids(RowOf(Build(State({ gear = { MH = "blade", ranged = "gun" } }), "HUNTER_MM", opts), "AMMO")), { 274388 })
  end)

  T.it("offers a bear the guide's flasks only, no caster flasks", function()
    T.eq(Ids(RowOf(Build(State({ gear = { MH = "staff" } }), "DRUID_BEAR", {}), "FLASK")), { 13510, 274275, 13513, 13506 })
  end)

  T.it("shows a Holy Priest the guide's list plus Mongoose, best first", function()
    local rows = Build(State({ gear = { MH = "staff", twoHand = true } }), "PRIEST_HOLY", {})
    local shown = {}
    for _, row in ipairs(rows) do shown[row.key] = Ids(row) end
    T.eq(shown, { FLASK = { 13511, 274274 }, CRIT = { 13452, 250348 }, HEALING = { 250333 }, MANAREGEN = { 250341 },
      FOOD = { 249870, 249876 }, ALCOHOL = { 18284 }, WEAPON_MH = { 20747, 20746 }, POTION = { 13444, 250949 },
      RUNE = { 20520, 12662 } })
  end)

  T.it("offers a Discipline Priest the other two crit elixirs its guide names", function()
    local rows = Build(State({ gear = { MH = "staff", twoHand = true } }), "PRIEST_DISC", {})
    T.eq(Ids(RowOf(rows, "CRIT")), { 13452, 250348, 250338, 250337 })
    T.eq(Ids(RowOf(rows, "RUNE")), { 20520, 12662 })
  end)

  T.it("marks the Whale's Spirit as wasted under Divine Spirit, not the Mongoose", function()
    for _, buff in ipairs({ 27841, 27681 }) do
      local rows = Build(State({ auras = { [buff] = { expires = 2000 } }, count = function() return 1 end }), "PRIEST_HOLY", {})
      local crit = RowOf(rows, "CRIT")
      T.eq(crit.status, "ready")
      T.eq(crit.cells[1].id, 13452)
      T.eq(crit.cells[1].partial, {})
      T.eq(crit.cells[2].partial, { "SPIRIT" })
    end
  end)

  T.it("keeps the flasks a Holy Paladin's guide does not name off the board", function()
    T.eq(Ids(RowOf(Build(State(), "PALADIN_HOLY", {}), "FLASK")), { 13511 })
  end)

  T.it("shows every row of every spec with the gear typical for it", function()
    for key, spec in pairs(ns.Data.SPECS) do
      local rows = Build(State({ gear = ns.Spec.TypicalGear(key), engineer = true }), key,
        { optional = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true } })
      T.eq(#rows, #spec.rows, key)
    end
  end)

  T.it("keeps intellect and spirit crit elixirs out of the agility row", function()
    for _, spec in ipairs({ "DRUID_BEAR", "ROGUE_COMBAT", "WARRIOR_FURY", "HUNTER_BM" }) do
      local ids = Ids(RowOf(Build(State(), spec, {}), "AGICRIT"))
      for _, id in ipairs({ 250337, 250338, 250348 }) do T.truthy(not Has(ids, id), spec .. " offers " .. id) end
    end
    T.eq(Ids(RowOf(Build(State(), "DRUID_BEAR", {}), "AGICRIT")), { 13452, 9187, 250328 })
  end)

  T.it("still offers Greater Defense in the health and armor row", function()
    T.eq(Ids(RowOf(Build(State(), "DRUID_BEAR", {}), "HEALTHARMOR")), { 250329, 250335, 13445 })
  end)

  T.it("keeps every crit elixir a mage's guide names", function()
    T.eq(Ids(RowOf(Build(State(), "MAGE_ARCANE", {}), "CRIT")), { 13452, 250338, 250351, 250337, 250348 })
  end)

  T.it("offers the cat familiar scroll to casters only", function()
    local opts = { optional = { SCROLL = true } }
    T.eq(Ids(RowOf(Build(State(), "DRUID_BEAR", opts), "SCROLL")), { 10305 })
    T.eq(Ids(RowOf(Build(State(), "MAGE_FROST", opts), "SCROLL")), { 10305, 277493 })
  end)

  T.it("returns no rows for an unknown spec", function()
    T.eq(Build(State(), "NOPE", {}), {})
  end)
end)
