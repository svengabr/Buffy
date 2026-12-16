-- A made-up raid for /buffy raid test: 20 or 40 players with the buffs of their spec and a few gaps, to see the raid
-- check without a raid. Pure, like Core/Raid.lua.
local _, ns = ...

local RaidDemo = {}
ns.RaidDemo = RaidDemo

-- name, spec; five to a group
local PLAYERS = {
  { "Brokkar", "WARRIOR_PROT" }, { "Lysanne", "PRIEST_HOLY" }, { "Torvin", "PALADIN_PROT" }, { "Grimmea", "DRUID_BEAR" }, { "Halvard", "WARRIOR_FURY" },
  { "Dornwin", "ROGUE_COMBAT" }, { "Kessa", "ROGUE_COMBAT" }, { "Aldric", "PALADIN_RET" }, { "Rauko", "WARRIOR_FURY" }, { "Mirell", "DRUID_RESTO" },
  { "Felindra", "MAGE_FIRE" }, { "Ysolde", "MAGE_FROST" }, { "Varnok", "WARLOCK_DESTRO" }, { "Sybill", "WARLOCK_AFFLI" }, { "Nerion", "PRIEST_SHADOW" },
  { "Eldrin", "HUNTER_MM" }, { "Thessaly", "HUNTER_BM" }, { "Josmund", "PALADIN_HOLY" }, { "Orlena", "PRIEST_DISC" }, { "Caelia", "DRUID_BALANCE" },
  { "Ragmar", "WARRIOR_PROT" }, { "Ilvara", "PRIEST_HOLY" }, { "Bredo", "WARRIOR_ARMS" }, { "Sigrun", "WARRIOR_FURY" }, { "Quill", "ROGUE_ASSA" },
  { "Tavish", "HUNTER_MM" }, { "Odalys", "MAGE_FROST" }, { "Fenja", "MAGE_ARCANE" }, { "Korwin", "WARLOCK_DEMO" }, { "Maelis", "PRIEST_DISC" },
  { "Hadrian", "PALADIN_HOLY" }, { "Ulvar", "PALADIN_RET" }, { "Nessa", "DRUID_CAT" }, { "Perrin", "ROGUE_COMBAT" }, { "Dagna", "HUNTER_SV" },
  { "Wendelin", "MAGE_FIRE" }, { "Isolt", "WARLOCK_DESTRO" }, { "Barnabas", "PALADIN_HOLY" }, { "Rhea", "DRUID_RESTO" }, { "Gorm", "HUNTER_BM" },
}
local LAST = { "Dornfels", "Abendrot", "Lichtwart", "Moosgrund", "Eisenfaust", "Schattenklinge", "Nachtwind", "Goldhammer", "Blutaxt", "Weidenhain" }
-- what they lack; elixirs: how many are up; minutes: what runs out
local GAPS = {
  Felindra = { FORTITUDE = true }, Ysolde = { FORTITUDE = true, FOOD = true }, Varnok = { FORTITUDE = true, FLASK = true, answer = "no" },
  Sybill = { FORTITUDE = true, answer = "wait" }, Nerion = { FORTITUDE = true }, Kessa = { WILD = true, FLASK = true, FOOD = true },
  Eldrin = { WILD = true }, Josmund = { INTELLECT = true, answer = "wait" }, Thessaly = { elixirs = 2 }, Rauko = { FOOD = true, elixirs = 1 },
  Halvard = { minutes = { FOOD = 4 } }, Aldric = { minutes = { FORTITUDE = 6 } }, Torvin = { blessings = 1 },
  Odalys = { FORTITUDE = true }, Korwin = { FORTITUDE = true, FLASK = true }, Wendelin = { offline = true }, Quill = { FOOD = true, answer = "wait" },
  Nessa = { elixirs = 2 }, Gorm = { minutes = { FLASK = 8 } },
}

local function Dish(id) return "dish:" .. id end

local function Pick(row)
  for _, id in ipairs(row.picks) do if not ns.Data.ITEMS[id].later then return id end end
end

-- -> members, opts for Raid.Judge (without now and rule)
function RaidDemo.Members(size, now)
  local members = {}
  for i = 1, math.min(size, #PLAYERS) do
    local name, specKey = PLAYERS[i][1], PLAYERS[i][2]
    local spec, lack = ns.Data.SPECS[specKey], GAPS[PLAYERS[i][1]] or {}
    local minutes = lack.minutes or {}
    local last = LAST[(i * 3) % #LAST + 1]
    local member = { name = name .. " " .. last, full = name .. "-" .. last, class = spec.class, spec = specKey, group = math.ceil(i / 5), online = not lack.offline,
      readable = true, answer = not lack.offline and (lack.answer or "yes") or nil, auras = {}, auraNames = {} }
    local function Up(id, left) member.auras[id] = { spellID = id, expires = now + left * 60 + 30 } end
    for _, buff in ipairs(ns.Data.RAID_BUFFS) do
      if buff.kinds then
        local n = 0
        for _, kind in ipairs(buff.kinds) do
          if ns.Raid.Wants(member, kind) and n < (lack.blessings or #buff.kinds) then
            n = n + 1
            Up(kind[1], 25 + i % 20)
          end
        end
      elseif not lack[buff.key] then
        Up(buff.spells[#buff.spells], minutes[buff.key] or 20 + (i * 7) % 30)
      end
    end
    local elixirs = 0
    for _, row in ipairs(spec.rows) do
      local id, group = Pick(row), row.groups[1]
      local item = ns.Data.ITEMS[id]
      if group == "FOOD" then
        if not lack.FOOD then member.auraNames[Dish(id)] = { name = Dish(id), expires = now + (minutes.FOOD or 6 + i % 8) * 60 + 30 } end
      elseif group == "FLASK" then
        if not lack.FLASK then Up(item.effects[1].spell, minutes.FLASK or 60 + i) end
      elseif group == "ALCOHOL" then
        if i % 4 > 0 then Up(item.effects[1].spell, 8 + i % 5) end
      elseif ns.Data.GROUPS[group].kind == "buff" and not row.optional and group ~= "CHILI" and not ns.Data.GROUPS[group].buffedBy then
        elixirs = elixirs + 1
        -- (most players leave out the last one or two of their list)
        if elixirs <= (lack.elixirs or math.max(3, 5 - i % 3)) then Up(item.effects[1].spell, 15 + (i * elixirs) % 40) end
      end
    end
    members[i] = member
  end
  return members, { itemName = Dish }
end
