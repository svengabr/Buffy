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
      { "FLASK", "STRENGTH", "AGICRIT", "ATTACKPOWER", "HEALTHARMOR", "HEALTHREGEN" })
  end)

  T.it("puts the pick first and alternatives after", function()
    T.eq(Ids(RowOf(Build(State(), "WARRIOR_FURY", {}), "STRENGTH")), { 12451, 9206, 250351 })
    T.eq(Ids(RowOf(Build(State(), "PALADIN_RET", {}), "STRENGTH")), { 12451, 9206, 250351 })
  end)

  T.it("keeps alternatives to the families of the picks", function()
    local food = Ids(RowOf(Build(State(), "WARRIOR_FURY", {}), "FOOD"))
    T.eq(food, { 20452, 250070, 250071 })
    local hunterOil = Ids(RowOf(Build(State(), "HUNTER_BM", {}), "WEAPON_MH"))
    T.eq(hunterOil, { 20747 })
  end)

  T.it("puts Owl in a hunter's intellect row and in a balance druid's crit row", function()
    local hunter = Build(State(), "HUNTER_BM", {})
    T.truthy(Has(Ids(RowOf(hunter, "INTELLECT")), 250337))
    T.truthy(not Has(Ids(RowOf(hunter, "AGICRIT")), 250337))
    local balance = Build(State(), "DRUID_BALANCE", {})
    T.eq(Ids(RowOf(balance, "CRIT")), { 250338, 250348, 250337, 13452 })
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
    T.eq(Ids(row), { 12404, 18262 })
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

  T.it("gives engineers explosives and a repair bot by default, unless switched off", function()
    local function Shown(over, optional)
      local rows = Build(State(over), "WARRIOR_FURY", { optional = optional })
      return { RowOf(rows, "EXPLOSIVE") ~= nil, RowOf(rows, "REPAIRBOT") ~= nil }
    end
    T.eq(Shown({ engineer = true }), { true, true })
    T.eq(Shown({ engineer = true }, { EXPLOSIVE = false }), { false, true })
    T.eq(Shown({ engineer = true }, { REPAIRBOT = false }), { true, false })
    T.eq(Shown({}), { false, false })
    T.eq(Shown({}, { EXPLOSIVE = true, REPAIRBOT = true }), { true, false }) -- (no bot without Engineering)
    T.eq(Shown({ engineer = true, trueEngineer = false }), { false, false }) -- (test mode of somebody else)
    local rows = Build(State({ engineer = true }), "WARRIOR_FURY", {})
    T.eq(Ids(RowOf(rows, "REPAIRBOT")), { 18232, 279949 })
    T.eq(RowOf(rows, "REPAIRBOT").status, "missing")
    -- the EZ-Thro ones only once carried
    T.truthy(not Has(Ids(RowOf(rows, "EXPLOSIVE")), 260816))
    rows = Build(State({ engineer = true, count = function(id) return id == 260816 and 5 or 0 end }), "WARRIOR_FURY", {})
    T.truthy(Has(Ids(RowOf(rows, "EXPLOSIVE")), 260816))
  end)

  T.it("drops rows the player hid", function()
    T.eq(RowOf(Build(State(), "WARRIOR_FURY", { hidden = { PHYSICAL = true } }), "PHYSICAL"), nil)
  end)

  T.it("never shows an item in two rows of the same spec, except once per hand and crit elixirs with their stat", function()
    local all = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true }
    for key in pairs(ns.Data.SPECS) do
      local rows = Build(State({ gear = { MH = "blade", OH = "blade", ranged = "bow" }, engineer = true }), key,
        { optional = all })
      local seen = {}
      for _, row in ipairs(rows) do
        local hand = row.key:match("_(MH)$") or row.key:match("_(OH)$") or ""
        for _, cell in ipairs(row.cells) do
          local both = (row.key == "SPIRIT" or row.key == "INTELLECT") and #ns.Data.ITEMS[cell.id].effects > 1
          local tag = cell.id .. hand .. (both and row.key or "")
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
    local bow, gun = { MH = "blade", ranged = "bow" }, { MH = "blade", ranged = "gun" }
    T.eq(Ids(RowOf(Build(State({ gear = bow }), "HUNTER_MM", {}), "AMMO")), { 274387, 12654, 18042, 11285 })
    T.eq(Ids(RowOf(Build(State({ gear = gun }), "HUNTER_MM", {}), "AMMO")), { 274388, 13377, 15997, 11284 })
    T.eq(RowOf(Build(State({ gear = { MH = "blade" } }), "HUNTER_MM", {}), "AMMO"), nil)
    T.eq(RowOf(Build(State({ gear = bow }), "HUNTER_MM", { hidden = { AMMO = true } }), "AMMO"), nil)
    -- warriors and rogues shoot too, the others cannot; and no row where the game has no ammo slot
    T.eq(Ids(RowOf(Build(State({ gear = bow }), "WARRIOR_FURY", {}), "AMMO")), { 274387, 12654, 18042, 11285 })
    T.eq(Ids(RowOf(Build(State({ gear = gun }), "ROGUE_COMBAT", {}), "AMMO")), { 274388, 13377, 15997, 11284 })
    T.eq(RowOf(Build(State({ gear = { MH = "blade", ranged = "other" } }), "ROGUE_COMBAT", {}), "AMMO"), nil)
    T.eq(RowOf(Build(State({ gear = bow }), "PALADIN_RET", {}), "AMMO"), nil)
    T.eq(RowOf(Build(State({ gear = bow, usesAmmo = false }), "WARRIOR_FURY", {}), "AMMO"), nil)
    -- lesser arrows only once carried, in their place
    local count = function(id) return id == 3030 and 200 or 0 end
    T.eq(Ids(RowOf(Build(State({ gear = bow, count = count }), "HUNTER_MM", {}), "AMMO")), { 274387, 12654, 18042, 11285, 3030 })
  end)

  T.it("marks the loaded ammo and asks for better one in the bags", function()
    local function Ammo(ammo, bags, spec)
      local row = RowOf(Build(State({ gear = { MH = "blade", ranged = "bow" }, ammo = ammo,
        count = function(id) return bags[id] or 0 end }), spec or "HUNTER_MM", {}), "AMMO")
      local loaded
      for _, cell in ipairs(row.cells) do if cell.active then loaded = cell.id end end
      local wanted = ns.Board.Wanted(row)
      return { row.status, loaded or 0, wanted and row.cells[wanted].id or 0 }
    end
    T.eq(Ammo(nil, {}), { "missing", 0, 274387 })
    T.eq(Ammo(274387, { [274387] = 800, [18042] = 400 }), { "stocked", 274387, 0 })
    T.eq(Ammo(18042, { [274387] = 800, [18042] = 400 }), { "stocked", 18042, 274387 })
    T.eq(Ammo(nil, { [18042] = 400 }), { "stocked", 0, 18042 })
    -- (a warrior only pulls with it: any loaded ammo will do, an empty slot will not)
    T.eq(Ammo(18042, { [274387] = 800, [18042] = 400 }, "WARRIOR_FURY"), { "stocked", 18042, 0 })
    T.eq(Ammo(nil, { [18042] = 400 }, "WARRIOR_FURY"), { "stocked", 0, 18042 })
    T.eq(Ammo(999999, { [18042] = 400 }), { "stocked", 0, 0 }) -- (one Buffy does not know)
  end)

  T.it("offers a bear the guide's flasks only, no caster flasks", function()
    T.eq(Ids(RowOf(Build(State({ gear = { MH = "staff" } }), "DRUID_BEAR", {}), "FLASK")), { 13510, 274275, 13513, 13506 })
  end)

  T.it("shows a Holy Priest in a raid with a mage the healers' full list", function()
    local rows = Build(State({ gear = { MH = "staff", twoHand = true }, group = { MAGE = true } }), "PRIEST_HOLY", {})
    local shown = {}
    for _, row in ipairs(rows) do shown[row.key] = Ids(row) end
    T.eq(shown, { FLASK = { 13511, 274274, 274276 }, CRIT = { 13452, 250348, 250338, 250337 }, HEALING = { 250333 },
      HEALTH = { 250329, 250335 }, MANAREGEN = { 250341, 250336 }, HEALTHREGEN = { 3826 },
      FOOD = { 249870, 249876, 250066, 250067 }, ALCOHOL = { 18284, 21151, 227286, 18269, 21114 },
      WEAPON_MH = { 20747, 20750, 20746 }, POTION = { 13444, 250949, 282013, 18253 },
      RUNE = { 20520, 12662, 11952, 9421, 11951, 15723 } })
  end)

  T.it("hides what cannot be had yet until it is carried or up", function()
    local later = { 20004, 20007, 20748, 20749 }
    for key in pairs(ns.Data.SPECS) do
      for _, row in ipairs(Build(State({ gear = ns.Spec.TypicalGear(key) }), key, {})) do
        for _, id in ipairs(later) do T.truthy(not Has(Ids(row), id), key .. " shows " .. id) end
        T.truthy(#row.cells > 0, key .. " " .. row.key .. " is empty")
      end
    end
    local carried = Build(State({ count = function(id) return id == 20004 and 2 or 0 end }), "WARRIOR_PROT", {})
    T.eq(Ids(RowOf(carried, "HEALTHREGEN")), { 20004, 3826 })
    local up = Build(State({ auras = { [24361] = { expires = 2000 } } }), "WARRIOR_PROT", {})
    T.eq(Ids(RowOf(up, "HEALTHREGEN")), { 20004, 3826 })
    T.eq(RowOf(up, "HEALTHREGEN").status, "active")
  end)

  T.it("shows every healer the same items in a full raid", function()
    local raid = { MAGE = true, PRIEST = true }
    local function Sets(spec)
      local sets = {}
      for _, row in ipairs(Build(State({ gear = { MH = "staff", twoHand = true }, group = raid }), spec, {})) do
        local ids = Ids(row)
        table.sort(ids)
        sets[row.key] = ids
      end
      return sets
    end
    for _, spec in ipairs({ "PALADIN_HOLY", "PRIEST_DISC", "SHAMAN_RESTO", "DRUID_RESTO" }) do
      T.eq(Sets(spec), Sets("PRIEST_HOLY"), spec)
    end
  end)

  T.it("shows every tank the same rows, apart from what the class itself needs", function()
    local function Shown(spec)
      local shown = {}
      for _, row in ipairs(Build(State({ gear = { MH = "blade", OH = "shield" } }), spec, {})) do shown[row.key] = Ids(row) end
      return shown
    end
    local warrior, paladin, bear = Shown("WARRIOR_PROT"), Shown("PALADIN_PROT"), Shown("DRUID_BEAR")
    T.eq(warrior.MANAREGEN, nil)
    T.eq(paladin.MANAREGEN, bear.MANAREGEN)
    T.truthy(paladin.SCHOOL_HOLY and not warrior.SCHOOL_HOLY and not bear.SCHOOL_HOLY)
    for key, ids in pairs(warrior) do
      T.truthy(paladin[key] and bear[key], key .. " is missing for a tank")
      if key ~= "POTION" and key ~= "RUNE" and key ~= "WEAPON_MH" and key ~= "FLASK" and key ~= "FOOD" then
        T.eq(paladin[key], ids, "paladin " .. key)
      end
      if key ~= "POTION" and key ~= "RUNE" and key ~= "WEAPON_MH" then T.eq(bear[key], ids, "bear " .. key) end
    end
    T.truthy(Has(warrior.POTION, 13442) and not Has(warrior.POTION, 13444), "warrior: rage, no mana")
    T.truthy(Has(paladin.POTION, 13444) and not Has(paladin.POTION, 13442), "paladin: mana, no rage")
    T.truthy(Has(bear.POTION, 13444) and Has(bear.POTION, 13442), "bear: both")
  end)

  T.it("offers Intellect and Spirit elixirs only without a mage or priest in the group", function()
    local function Rows(spec, group, auras)
      local rows = Build(State({ group = group, auras = auras }), spec, {})
      return Ids(RowOf(rows, "CRIT"))[1], RowOf(rows, "INTELLECT") ~= nil, RowOf(rows, "SPIRIT") ~= nil
    end
    local both, mage, priest = { MAGE = true, PRIEST = true }, { MAGE = true }, { PRIEST = true }
    T.eq({ Rows("SHAMAN_RESTO", both) }, { 13452, false, false })
    T.eq({ Rows("SHAMAN_RESTO", mage) }, { 250348, false, true })
    T.eq({ Rows("SHAMAN_RESTO", priest) }, { 250337, true, false })
    -- neither: a Spirit crit elixir and Greater Intellect, 25 of each
    T.eq({ Rows("SHAMAN_RESTO", nil) }, { 250348, true, true })
    -- the player's own class brings its buff
    T.eq({ Rows("PRIEST_HOLY", nil) }, { 250337, true, false })
    T.eq({ Rows("MAGE_FIRE", nil) }, { 250338, false, true })
    -- buffed by someone outside of the group: the row shows the buff, the crit comes from Mongoose
    T.eq({ Rows("PRIEST_HOLY", nil, { [23028] = { expires = 2000 } }) }, { 13452, true, false })
  end)

  T.it("shows the crit elixirs in the row of their stat too, strongest first", function()
    local function Row(spec, key, group) return Ids(RowOf(Build(State({ group = group }), spec, {}), key)) end
    T.eq(Row("SHAMAN_RESTO", "SPIRIT"), { 250348, 250338, 250347 })
    T.eq(Row("WARLOCK_AFFLI", "SPIRIT"), { 250338, 250348, 250347 })
    T.eq(Row("HUNTER_BM", "SPIRIT"), { 250338, 250348, 250347 })
    -- only the mage is missing: Owl gives the Intellect and the crit
    T.eq(Row("PRIEST_HOLY", "INTELLECT"), { 250337, 9179, 250328 })
    T.eq(Row("WARLOCK_AFFLI", "INTELLECT", { PRIEST = true }), { 250337, 9179, 250328 })
    -- both are missing: the crit comes with the Spirit, so plain Intellect first
    T.eq(Row("WARLOCK_AFFLI", "INTELLECT"), { 9179, 250328, 250337 })
  end)

  T.it("fills the crit and the Spirit row with one Elixir of Sages", function()
    local rows = Build(State({ auras = { [1250941] = { expires = 2000 } } }), "SHAMAN_RESTO", {})
    T.eq(RowOf(rows, "CRIT").status, "active")
    T.eq(RowOf(rows, "SPIRIT").status, "active")
    T.eq(RowOf(rows, "INTELLECT").status, "missing")
  end)

  T.it("marks the Whale's Spirit as wasted under Divine Spirit, not the Mongoose", function()
    for _, buff in ipairs({ 27841, 27681 }) do
      local rows = Build(State({ auras = { [buff] = { expires = 2000 } }, group = { MAGE = true },
        count = function() return 1 end }), "PRIEST_HOLY", {})
      local crit = RowOf(rows, "CRIT")
      T.eq(crit.status, "ready")
      T.eq(crit.cells[1].id, 13452)
      T.eq(crit.cells[1].partial, {})
      T.eq(crit.cells[2].partial, { "SPIRIT" })
    end
  end)

  T.it("shows every row of every spec with the gear typical for it", function()
    for key, spec in pairs(ns.Data.SPECS) do
      local rows = Build(State({ gear = ns.Spec.TypicalGear(key), engineer = true }), key,
        { optional = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true } })
      local own = { MAGE = "INTELLECT", PRIEST = "SPIRIT" } -- (their own buff)
      local expected = #spec.rows
      for _, row in ipairs(spec.rows) do if row.key == own[spec.class] then expected = expected - 1 end end
      T.eq(#rows, expected, key)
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
    T.eq(Ids(RowOf(Build(State({ group = { PRIEST = true } }), "MAGE_ARCANE", {}), "CRIT")), { 13452, 250338, 250351, 250337, 250348 })
  end)

  T.it("offers what the sims use and the guides leave out", function()
    local function Row(spec, key, gear) return Ids(RowOf(Build(State({ gear = gear }), spec, {}), key)) end
    local daggers = { MH = "blade", OH = "blade" }
    T.eq(Row("ROGUE_COMBAT", "WEAPON_MH", daggers), { 12404, 18262 })
    T.eq(Row("ROGUE_COMBAT", "WEAPON_OH", daggers), { 12404, 18262 })
    T.eq(Row("ROGUE_COMBAT", "IMBUE_MH", daggers)[1], 8928)
    T.eq(Row("ROGUE_COMBAT", "WEAPON_MH", { MH = "blunt" }), { 12643, 18262 })
    for _, key in ipairs({ "PHYSICAL", "SPELLPOWER", "SCHOOL_FIRE" }) do T.truthy(#Row("DRUID_CAT", key) > 0, key) end
    for _, spec in ipairs({ "DRUID_CAT", "WARRIOR_ARMS", "WARRIOR_FURY" }) do T.truthy(Has(Row(spec, "FLASK"), 274274), spec) end
    T.truthy(Has(Row("WARRIOR_PROT", "POTION"), 250943) and Has(Row("DRUID_BEAR", "POTION"), 250943))
  end)

  T.it("offers each mage the imbue scrolls of their school, on a staff only", function()
    local function Imbue(spec, weapon) return Ids(RowOf(Build(State({ gear = { MH = weapon } }), spec, {}), "IMBUE_MH")) end
    T.eq(Imbue("MAGE_FROST", "staff"), { 277502, 277501 })
    T.eq(Imbue("MAGE_FIRE", "staff"), { 277500, 277502 })
    T.eq(Imbue("MAGE_ARCANE", "staff"), { 277502, 277500 })
    T.eq(Imbue("MAGE_FROST", "blade"), {})
  end)

  T.it("offers Greater Cryoblast to mages only", function()
    for key, spec in pairs(ns.Data.SPECS) do
      local rows = Build(State({ engineer = true }), key, { optional = { EXPLOSIVE = true } })
      T.eq(Has(Ids(RowOf(rows, "EXPLOSIVE")), 277499), spec.class == "MAGE", key)
    end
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
