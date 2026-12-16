-- Core/Raid.lua: who has which buffs, what counts as a gap, and the chat lines
local T = ...

local ns = T.pureNs()
local Raid = ns.Raid
local L = ns.LocaleTables.enUS

local NAMES = { [1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude", [14752] = "Divine Spirit",
  [27681] = "Prayer of Spirit", [1459] = "Arcane Intellect", [23028] = "Arcane Brilliance", [1126] = "Mark of the Wild",
  [21849] = "Gift of the Wild", [20217] = "Blessing of Kings", [25898] = "Greater Blessing of Kings",
  [19740] = "Blessing of Might", [25782] = "Greater Blessing of Might", [19742] = "Blessing of Wisdom",
  [25894] = "Greater Blessing of Wisdom" }

-- auras: { [spellID] = seconds left }; names: { [aura name] = seconds left }
local function Member(name, class, over)
  local m = { name = name, full = name, class = class, group = 1, online = true, readable = true, auras = {}, auraNames = {} }
  for k, v in pairs(over or {}) do m[k] = v end
  for id, left in pairs(m.auras) do m.auras[id] = { spellID = id, expires = 1000 + left } end
  for n, left in pairs(m.auraNames) do m.auraNames[n] = { name = n, expires = 1000 + left } end
  return m
end

local function Judge(members, rule, over)
  local opts = { now = 1000, rule = rule or { flask = true, food = true, elixirs = 3 },
    spellName = function(id) return NAMES[id] end, itemName = function(id) return id == 20452 and "Smoked Desert Dumplings" or nil end }
  for k, v in pairs(over or {}) do opts[k] = v end
  return Raid.Judge(members, opts)
end

local function Keys(list)
  local keys = {}
  for i, gap in ipairs(list) do keys[i] = gap.key end
  return keys
end

local function Row(result, name)
  for _, row in ipairs(result.rows) do if row.name == name then return row end end
end

local KINGS, MIGHT, WISDOM = 20217, 19740, 19742
local NOTHING = { flask = false, food = false, elixirs = 0 }

T.describe("Raid check", function()
  T.it("shows every class buff, but asks only for those of classes in the raid", function()
    local result = Judge({ Member("A", "WARRIOR"), Member("B", "PRIEST") }, NOTHING)
    T.eq(result.columns, { "FORTITUDE", "SPIRIT", "INTELLECT", "WILD", "BLESSING" })
    T.eq(Keys(Row(result, "A").gaps), { "FORTITUDE" })
    T.eq(result.casters.FORTITUDE, { "B" })
  end)

  T.it("shows a class buff somebody has from outside, without asking the others for it", function()
    -- (Sven's warlock, 2026-12-15: Kings and Mark from passers-by, no paladin or druid in the group)
    local result = Judge({ Member("A", "WARLOCK", { auras = { [20217] = 3000, [19740] = 240 }, auraNames = { ["Mark of the Wild"] = 240 } }),
      Member("B", "WARRIOR") }, NOTHING)
    T.eq({ Row(result, "A").buffs.WILD.up, Row(result, "A").buffs.BLESSING.up }, { 1, 1 })
    T.eq(Row(result, "B").gaps, {})
    T.eq(Row(result, "B").buffs.WILD.want, 0)
    T.eq(result.casters.WILD, {})
  end)

  T.it("keeps each blessing with its own time", function()
    local row = Row(Judge({ Member("A", "WARLOCK", { auras = { [20217] = 3000, [19740] = 240 } }) }, NOTHING), "A")
    T.eq(row.buffs.BLESSING.slots, { { id = KINGS, up = true, expires = 4000, soon = false }, { id = WISDOM, up = false, missing = false },
      { id = MIGHT, up = true, expires = 1240, soon = true } })
  end)

  T.it("finds a class buff of any rank by its name", function()
    local result = Judge({ Member("A", "WARRIOR", { auraNames = { ["Prayer of Fortitude"] = 3000 } }), Member("B", "PRIEST",
      { auras = { [1243] = 900 } }) }, NOTHING)
    T.eq(Row(result, "A").gaps, {})
    T.eq(Row(result, "B").gaps, {})
    T.eq(result.gaps, 0)
  end)

  T.it("asks mana classes only for Intellect", function()
    local result = Judge({ Member("A", "ROGUE"), Member("B", "MAGE"), Member("C", "HUNTER") }, NOTHING)
    T.eq(Row(result, "A").gaps, {})
    T.eq(Row(result, "A").buffs.INTELLECT, nil)
    T.eq(Keys(Row(result, "C").gaps), { "INTELLECT" })
  end)

  T.it("counts a missing Spirit only once somebody has it", function()
    local members = { Member("A", "PRIEST", { auras = { [1243] = 3000 } }), Member("B", "MAGE", { auras = { [1243] = 3000, [1459] = 3000 } }) }
    T.eq(Keys(Row(Judge(members, NOTHING), "B").gaps), {})
    members[1].auras[27681] = { expires = 4000 }
    T.eq(Keys(Row(Judge(members, NOTHING), "B").gaps), { "SPIRIT" })
  end)

  local function Slots(row)
    local ids, missing = {}, {}
    for i, slot in ipairs(row.buffs.BLESSING.slots) do
      ids[i] = slot.id
      if slot.missing then missing[#missing + 1] = slot.id end
    end
    return ids, missing
  end

  T.it("wants Kings and Wisdom for casters and healers, Kings and Might for everybody else", function()
    local result = Judge({ Member("A", "WARLOCK"), Member("B", "WARRIOR"), Member("C", "HUNTER"), Member("D", "PALADIN"),
      Member("E", "PALADIN", { spec = "PALADIN_RET" }), Member("G", "DRUID", { spec = "DRUID_RESTO" }) }, NOTHING)
    local second = {}
    for i, row in ipairs(result.rows) do
      local ids = Slots(row)
      T.eq({ #ids, ids[1] }, { 2, KINGS })
      second[i] = ids[2]
    end
    T.eq(second, { WISDOM, MIGHT, MIGHT, WISDOM, MIGHT, WISDOM })
  end)

  T.it("wants all three for a feral druid, as far as there are paladins", function()
    for _, spec in ipairs({ "DRUID_CAT", "DRUID_BEAR" }) do
      local members = { Member("F", "DRUID", { spec = spec, auras = { [KINGS] = 3000, [MIGHT] = 3000 } }), Member("P", "PALADIN"), Member("Q", "PALADIN") }
      local ids, missing = Slots(Row(Judge(members, NOTHING), "F"))
      T.eq({ ids, missing }, { { KINGS, MIGHT, WISDOM }, {} })
      members[4] = Member("R", "PALADIN")
      local row = Row(Judge(members, NOTHING), "F")
      T.eq(select(2, Slots(row)), { WISDOM })
      T.eq(row.gaps[2], { key = "BLESSING", up = 2, want = 3 }) -- (the first: Mark of the Wild)
    end
  end)

  T.it("asks for one blessing per paladin, two at most", function()
    local function Lacks(paladins, auras)
      local members = { Member("A", "WARLOCK", { auras = auras }) }
      for i = 1, paladins do members[i + 1] = Member("P" .. i, "PALADIN") end
      local row = Row(Judge(members, NOTHING), "A")
      return select(2, Slots(row)), row.gaps[1]
    end
    T.eq(Lacks(0, {}), {})
    T.eq(Lacks(1, {}), { KINGS })
    T.eq(Lacks(1, { [KINGS] = 3000 }), {})
    T.eq(Lacks(3, { [25898] = 3000 }), { WISDOM })
    -- (Might does nothing for a warlock: it shows, but Wisdom is still asked for)
    local missing, gap = Lacks(2, { [KINGS] = 3000, [MIGHT] = 3000 })
    T.eq(missing, { WISDOM })
    T.eq({ gap.up, gap.want }, { 1, 2 })
  end)

  T.it("reads flask, food, drink and the elixirs of the spec", function()
    local row = Row(Judge({ Member("A", "WARRIOR", { spec = "WARRIOR_FURY", auraNames = { ["Smoked Desert Dumplings"] = 800 },
      auras = { [17626] = 5000, [16323] = 1800, [17538] = 1800, [25804] = 700 } }) }), "A")
    T.eq(row.flask.item, 13510)
    T.eq(row.food.item, 20452)
    T.eq(row.drink.item, 21151)
    T.eq(row.up, 2)
    T.eq(row.gaps, { { key = "ELIXIRS", up = 2, want = 3 } })
    T.eq({ row.elixirs[1].item, row.elixirs[2].item, row.elixirs[3].missing }, { 12451, 13452, true })
    T.eq(row.elixirs[4].missing, false)
  end)

  T.it("leaves elixirs the spec has no use for out of the count", function()
    local row = Row(Judge({ Member("A", "MAGE", { spec = "MAGE_FIRE", auras = { [1459] = 3000, [17539] = 1800, [16323] = 1800 } }) },
      { elixirs = 2 }), "A")
    T.eq(row.up, 1)
    T.eq(row.extra[1].item, 12451)
    T.eq(Keys(row.gaps), { "ELIXIRS" })
  end)

  T.it("counts every elixir while the spec is unknown", function()
    local row = Row(Judge({ Member("A", "MAGE", { auras = { [1459] = 3000, [17539] = 1800, [16323] = 1800 } }) }, { elixirs = 3 }), "A")
    T.eq(row.up, 2)
    T.eq(#row.elixirs, 3)
    T.eq(row.elixirs[3].missing, true)
  end)

  T.it("counts an elixir that fills two rows once", function()
    -- (no mage: the caster has a crit and an Intellect row, Owl holds both)
    local row = Row(Judge({ Member("A", "WARLOCK", { spec = "WARLOCK_DESTRO", auras = { [1250940] = 1800 } }) }, { elixirs = 1 }), "A")
    T.eq(row.up, 1)
    T.eq(row.gaps, {})
  end)

  T.it("takes a dish it does not know by the icon of Well Fed", function()
    local eater = Member("A", "WARRIOR")
    eater.auraNames["Grilled Something"] = { name = "Grilled Something", icon = 136000, expires = 1500 }
    local row = Row(Judge({ eater }, { food = true, elixirs = 0 }, { foodIcon = 136000 }), "A")
    T.eq(row.gaps, {})
    T.eq(row.food.buff, "Grilled Something")
  end)

  T.it("names what runs out soon", function()
    local row = Row(Judge({ Member("A", "PRIEST", { auras = { [1243] = 400, [17627] = 5000 }, auraNames = { ["Smoked Desert Dumplings"] = 200 } }) },
      { flask = true, food = true, elixirs = 0 }), "A")
    T.eq(Keys(row.soon), { "FORTITUDE", "FOOD" })
    T.eq(row.buffs.FORTITUDE.soon, true)
    T.eq(row.flask.soon, false)
  end)

  T.it("judges neither who is offline nor whose buffs cannot be read", function()
    local result = Judge({ Member("A", "WARRIOR", { online = false }), Member("B", "PRIEST", { readable = false }), Member("C", "ROGUE") })
    T.eq(Row(result, "A").gaps, {})
    T.eq(Row(result, "B").gaps, {})
    T.eq(result.gaps, 1)
  end)

  T.it("counts who is ready", function()
    local result = Judge({ Member("A", "ROGUE", { answer = "yes" }), Member("B", "ROGUE", { answer = "no" }), Member("C", "ROGUE", { answer = "wait" }) }, NOTHING)
    T.eq({ result.ready, result.total }, { 1, 3 })
  end)

  T.it("sorts by group, or by the number of gaps", function()
    local result = Judge({ Member("A", "ROGUE", { group = 2 }), Member("B", "ROGUE", { auras = { [17626] = 5000 } }), Member("C", "PRIEST", { group = 2 }) },
      { flask = true, elixirs = 0 })
    local function Names(rows) local t = {} for i, r in ipairs(rows) do t[i] = r.name end return table.concat(t) end
    T.eq(Names(Raid.Sort(result.rows, "group")), "BAC")
    T.eq(Names(Raid.Sort(result.rows, "gaps")), "ACB")
  end)
end)

T.describe("Raid chat lines", function()
  T.it("says what is missing and who can buff it", function()
    local result = Judge({ Member("Ann", "WARRIOR"), Member("Bo", "PRIEST", { auras = { [1243] = 3000 } }) }, NOTHING)
    T.eq(Raid.Lines(result, L, "FORTITUDE"), { "BuffY: Fortitude missing: Ann. Can buff: Bo" })
  end)

  T.it("names the blessing that is missing", function()
    local result = Judge({ Member("Wil", "WARLOCK", { auras = { [20217] = 3000 } }), Member("Ann", "WARRIOR"),
      Member("Pal", "PALADIN", { auras = { [20217] = 3000, [19742] = 3000 } }), Member("Pia", "PALADIN", { auras = { [19742] = 3000 } }) }, NOTHING)
    T.eq(Raid.Lines(result, L, "BLESSING"), { "BuffY: Blessing of Kings missing: Ann, Pia. Can buff: Pal, Pia",
      "BuffY: Blessing of Might missing: Ann. Can buff: Pal, Pia", "BuffY: Blessing of Wisdom missing: Wil. Can buff: Pal, Pia" })
  end)

  T.it("names a whole group as the group", function()
    local members = { Member("P", "PRIEST", { group = 1, auras = { [1243] = 3000 } }) }
    for _, n in ipairs({ "A", "B", "C" }) do members[#members + 1] = Member(n, "ROGUE", { group = 3 }) end
    members[#members + 1] = Member("D", "ROGUE", { group = 3, online = false })
    T.eq(Raid.Who(Judge(members, NOTHING), "FORTITUDE", L), { "Group 3" })
  end)

  T.it("goes through every gap, class buffs first", function()
    local result = Judge({ Member("Ann", "WARRIOR"), Member("Bo", "PRIEST", { auras = { [1243] = 3000, [17627] = 4000 } }) }, { flask = true, elixirs = 1 })
    T.eq(Raid.Lines(result, L), { "BuffY: Fortitude missing: Ann. Can buff: Bo", "BuffY: Flask missing: Ann", "BuffY: Too few elixirs: Ann, Bo" })
  end)

  T.it("splits a line the chat would cut", function()
    local members = {}
    for i = 1, 40 do members[i] = Member(("Longername%02d"):format(i), "ROGUE", { group = 1 + i % 8, auras = i % 5 == 0 and { [17626] = 5000 } or {} }) end
    local lines = Raid.Lines(Judge(members, { flask = true, elixirs = 0 }), L)
    T.truthy(#lines > 1, "one line")
    local all = table.concat(lines, " ")
    for _, line in ipairs(lines) do T.truthy(#line <= 255, "too long: " .. #line) end
    T.truthy(all:find("Longername01", 1, true) and all:find("Longername39", 1, true), "a name is lost")
  end)

  T.it("whispers a player what they lack themselves, not the class buffs", function()
    local result = Judge({ Member("Ann", "WARRIOR", { auras = { [16323] = 1800 } }), Member("Bo", "PRIEST", { auras = { [17627] = 4000 } }) })
    T.eq(Raid.Whisper(Row(result, "Ann"), L), "BuffY: You still lack: Flask, Food, Elixirs (1 of 3)")
    T.eq(Raid.Whisper(Row(Judge({ Member("Ann", "WARRIOR"), Member("Bo", "PRIEST") }, NOTHING), "Ann"), L), nil)
  end)
end)

T.describe("Raid demo", function()
  T.it("makes up 20 or 40 players with a few gaps", function()
    for _, size in ipairs({ 20, 40 }) do
      local members, opts = ns.RaidDemo.Members(size, 1000)
      opts.now, opts.rule = 1000, { flask = true, food = true, elixirs = 3 }
      local result = Raid.Judge(members, opts)
      T.eq(result.total, size)
      T.eq(result.columns, { "FORTITUDE", "SPIRIT", "INTELLECT", "WILD", "BLESSING" })
      T.truthy(result.gaps > 5 and result.gaps < size, "gaps: " .. result.gaps)
      T.eq(Raid.Who(result, "FORTITUDE", L)[1], "Group 3")
    end
  end)
end)
