-- The 28 specs of WoW Forever and their rows, from the Wowhead Forever guides (Appendix A of the design;
-- the guide links are in each spec below). Each spec names, per row, the guide's picks in the guide's order; the board
-- adds alternatives of the same stacking group behind them (Core/Board.lua).
-- Second source: the presets of the simulator wowsims/forever, for what a guide leaves out.
-- The guides differ from class to class where the classes do not, so healers share one list and tanks another.
--   rows: { { key, groups = { group, ... }, picks = { itemID, ... }, optional = true|nil } } in ROW_ORDER
-- Row keys are group keys, except AGICRIT (agility + the 2% crit), HEALTHARMOR (Phalanx: health + armor) and
-- SITUATIONAL (the situational potions, sharing the potion cooldown).
local _, ns = ...

-- One display order for every spec: buffs, food and drink, weapon, then what is used in the fight
local ROW_ORDER = { "FLASK", "STRENGTH", "AGICRIT", "AGILITY", "CRIT", "ATTACKPOWER", "SPELLPOWER", "SCHOOL_SHADOW",
  "SCHOOL_FIRE", "SCHOOL_FROST", "SCHOOL_NATURE", "SCHOOL_HOLY", "HEALING", "INTELLECT", "SPIRIT", "HEALTHARMOR",
  "HEALTH", "ARMOR", "MANAREGEN", "HEALTHREGEN", "PHYSICAL", "ENEMYDMG", "FOOD", "CHILI", "ALCOHOL", "BLASTED",
  "WEAPON_MH", "WEAPON_OH", "IMBUE_MH", "IMBUE_OH", "SCROLL", "POTION", "SITUATIONAL", "RUNE", "EXPLOSIVE", "REPAIRBOT", "AMMO" }
ns.Data.ROW_ORDER = ROW_ORDER

local ROW_GROUPS = { AGICRIT = { "AGILITY", "CRIT" }, HEALTHARMOR = { "HEALTH", "ARMOR" }, SITUATIONAL = { "POTION" } }
local OPTIONAL = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, REPAIRBOT = true }
-- (these are on by default for engineers)
ns.Data.ENGINEER_ROWS = { EXPLOSIVE = true, REPAIRBOT = true }

-- Picks of the optional rows where a guide names none
local BLASTED_BY_ROLE = { TANK = { 8411, 8412, 8410 }, MELEE = { 8410, 8412 }, RANGED = { 8412 },
  CASTER = { 8423 }, HEALER = { 8424, 8423 } }
local SITUATIONAL = { 3387, 5634, 20008, 2459, 13457, 13456, 13458, 13459, 13461, 13460, 9224, 250955, 250953,
  250951, 250950 }
local SITUATIONAL_CASTER = { 250954, 3387, 5634, 20008, 2459, 13457, 13456, 13458, 13459, 13461, 13460, 9224, 250955 }
local EXPLOSIVES = { 10646, 18641, 260814, 260817, 18588 }
local SCROLLS_BY_ROLE = { CASTER = { 10305, 277493 }, HEALER = { 10305, 277493 } } -- (others: protection only)
-- Rows every spec has, whether or not its guide thinks of them (the guides differ from class to class): health, and
-- health regeneration (Major Troll's Blood 20 every 5 seconds, its recipe needs the Zandalar Tribe; the other 12)
local HEALTH = { 250329, 250335 }
local HEALTHREGEN = { 20004, 3826 }

local SPECS = {}
ns.Data.SPECS = SPECS

local function Merge(...)
  local all = {}
  for i = 1, select("#", ...) do
    for key, picks in pairs((select(i, ...))) do all[key] = picks end
  end
  return all
end

local function Spec(key, class, role, path, picks)
  picks = Merge({ BLASTED = BLASTED_BY_ROLE[role], SCROLL = SCROLLS_BY_ROLE[role] or { 10305 }, EXPLOSIVE = EXPLOSIVES,
    REPAIRBOT = { 18232, 279949 },
    SITUATIONAL = (role == "CASTER" or role == "HEALER") and SITUATIONAL_CASTER or SITUATIONAL }, picks)
  picks.HEALTHREGEN = HEALTHREGEN
  if not picks.HEALTHARMOR then picks.HEALTH = picks.HEALTH or HEALTH end
  if class == "HUNTER" or class == "WARRIOR" or class == "ROGUE" then picks.AMMO = picks.AMMO or { 274387, 274388 } end
  local rows = {}
  for _, rowKey in ipairs(ROW_ORDER) do
    if picks[rowKey] then
      rows[#rows + 1] = { key = rowKey, groups = ROW_GROUPS[rowKey] or { rowKey }, picks = picks[rowKey],
        optional = OPTIONAL[rowKey] }
    end
  end
  SPECS[key] = { key = key, class = class, role = role, rows = rows,
    source = "https://www.wowhead.com/forever/guide/classes/" .. path }
end

-- CRIT rows of casters and healers: Mongoose first, whatever the guide names behind it. Its 2% crit counts for spells
-- too, and in a raid the others give no more: the Intellect of Owl adds nothing under Arcane Intellect, the Spirit of
-- Sages and Whale nothing under Divine Spirit (checked in game: wowsims/forever EV-0185; no hotfix changed it up to
-- 2026-12-14). Without a mage or priest in the group the board puts those first, and shows the INTELLECT and SPIRIT
-- rows (Core/Board.lua). Those name the crit elixirs as well: their 25 Spirit or Intellect count like any other's.

-- Shared blocks (Appendix A, "Gemeinsame Bausteine")
local STONES = { 12404, 12643 }
local STR_MELEE = { STRENGTH = { 12451, 9206, 250351 }, AGICRIT = { 13452, 9187, 250328 },
  ATTACKPOWER = { 12460, 12820, 246948 }, HEALTHARMOR = { 250329, 250335, 13445 }, PHYSICAL = { 247755, 5206 } }
local CASTER = { FLASK = { 13512 }, SPELLPOWER = { 13454, 9155 }, FOOD = { 13933, 13935 },
  CRIT = { 13452, 250337, 250338, 250348 }, INTELLECT = { 250337, 9179, 250328 }, SPIRIT = { 250338, 250348, 250347 },
  MANAREGEN = { 250341 }, WEAPON_MH = { 20750, 20749 }, POTION = { 250937, 13444 }, RUNE = { 12662, 20520, 9421 } }
-- every healer, with nothing of its own
local HEALER = { FLASK = { 13511, 274274, 274276 }, HEALING = { 250333 }, CRIT = { 13452, 250348, 250338, 250337 },
  INTELLECT = { 250337, 9179, 250328 }, SPIRIT = { 250348, 250338, 250347 }, MANAREGEN = { 250341 }, FOOD = { 249870, 249876, 250066 },
  ALCOHOL = { 18284, 21151 }, WEAPON_MH = { 20747, 20750, 20746 }, POTION = { 13444, 250949 },
  RUNE = { 20520, 12662, 11952, 9421 } }
-- every tank; rage and mana items only show for the classes that can use them (Data/Items.lua). Greater Arcane Elixir
-- and Elixir of Fire Power raise the fire of Dragonbreath Chili.
local TANK = Merge(STR_MELEE, {
  FLASK = { 13510, 274275, 13513, 13506 }, SPELLPOWER = { 13454, 9155 }, SCHOOL_FIRE = { 6373 }, ENEMYDMG = { 9088 },
  FOOD = { 250081, 250068, 250070, 250071 }, CHILI = { 12217 }, ALCOHOL = { 21151, 227286, 18269, 21114 },
  BLASTED = { 8411, 8412, 8410 }, WEAPON_MH = { 12404, 12643, 3829, 3824 },
  POTION = { 13455, 13442, 5633, 250943, 13444, 282013, 18253, 13446, 241650 },
  RUNE = { 9421, 11951, 15723, 7676, 20520, 12662, 11952 } })
local TANK_MANA = { 250341, 250336 }
local SAGES = { 250338, 250348, 250347 } -- Spirit for those who take their crit from Mongoose anyway

-- Warrior
local ARMS = Merge(STR_MELEE, {
  FLASK = { 13510, 274274 }, FOOD = { 20452, 250070, 250071 }, CHILI = { 12217 },
  ALCOHOL = { 21151, 227286, 18269 }, WEAPON_MH = { 12404, 12643, 3829, 3824 }, WEAPON_OH = STONES,
  BLASTED = { 8410, 8412 }, POTION = { 13442, 5633, 250943, 13446, 241650 }, RUNE = { 9421, 11951, 15723 } })
Spec("WARRIOR_ARMS", "WARRIOR", "MELEE", "warrior/arms/enchants-consumables-pve-dps", ARMS)
Spec("WARRIOR_FURY", "WARRIOR", "MELEE", "warrior/fury/enchants-consumables-pve-dps", ARMS)
Spec("WARRIOR_PROT", "WARRIOR", "TANK", "warrior/protection/enchants-consumables-pve-tank",
  Merge(TANK, { WEAPON_OH = STONES }))

-- Paladin
Spec("PALADIN_HOLY", "PALADIN", "HEALER", "paladin/holy/enchants-consumables-pve-healer", HEALER)
Spec("PALADIN_PROT", "PALADIN", "TANK", "paladin/protection/enchants-consumables-pve-tank", Merge(TANK, {
  FLASK = { 13510, 274275, 13512, 13513, 13506 }, SCHOOL_HOLY = { 21546 }, MANAREGEN = TANK_MANA,
  FOOD = { 250081, 250068, 13933, 13935, 250070, 250071 }, WEAPON_MH = { 3829, 3824, 20750, 12404, 12643 },
  POTION = { 13455, 13444, 282013, 18253, 250937, 13446, 241650 } }))
Spec("PALADIN_RET", "PALADIN", "MELEE", "paladin/retribution/enchants-consumables-pve-dps", {
  FLASK = { 13512 }, SPELLPOWER = { 13454 }, SCHOOL_HOLY = { 21546 }, AGICRIT = { 13452 },
  HEALTHARMOR = { 250329 }, STRENGTH = { 12451 }, ATTACKPOWER = { 12460, 12820 },
  WEAPON_MH = { 3824, 20749 }, FOOD = { 13933, 13935 }, CHILI = { 12217 }, ALCOHOL = { 21151, 18269 },
  BLASTED = { 8410, 8412, 8423 }, POTION = { 250937, 13446, 13444 }, RUNE = { 12662, 20520, 9421 } })

-- Hunter
local HUNTER = {
  FLASK = { 274274, 13511 }, AGICRIT = { 13452 }, ATTACKPOWER = { 12460 }, MANAREGEN = { 250341 },
  HEALTH = { 250335 }, INTELLECT = { 9179, 250328 }, SPIRIT = SAGES, BLASTED = { 8412 }, POTION = { 250943, 13444 },
  RUNE = { 12662, 9421 }, WEAPON_MH = { 20747 }, FOOD = { 250072 }, CHILI = { 12217 },
  EXPLOSIVE = { 18588, 10646 } }
Spec("HUNTER_BM", "HUNTER", "RANGED", "hunter/beast-mastery/enchants-consumables-pve-dps", HUNTER)
Spec("HUNTER_MM", "HUNTER", "RANGED", "hunter/marksmanship/enchants-consumables-pve-dps", HUNTER)
Spec("HUNTER_SV", "HUNTER", "RANGED", "hunter/survival/enchants-consumables-pve-dps", Merge(HUNTER, {
  FLASK = { 274274, 274275, 13511 }, STRENGTH = { 9206 }, WEAPON_MH = { 12404, 20747 }, WEAPON_OH = { 12404 } }))

-- Rogue (the three guides are the same)
local ROGUE = {
  AGICRIT = { 13452, 9187 }, STRENGTH = { 12451, 9206 }, ATTACKPOWER = { 12460, 12820, 246948 },
  BLASTED = { 8412, 8410 }, FLASK = { 274275, 274274, 274273, 274276, 13510 },
  FOOD = { 13932, 13934, 250069, 250072 }, CHILI = { 12217 }, IMBUE_MH = { 8928 }, IMBUE_OH = { 20844, 8985 },
  WEAPON_MH = STONES, WEAPON_OH = STONES, -- (they stack with the poisons)
  POTION = { 250943, 13446 }, SITUATIONAL = { 250953, 250951, 250955, 9224, 13458, 13459, 5634 },
  HEALTH = { 250335, 250329 }, RUNE = { 7676, 9421 }, EXPLOSIVE = { 260814, 18641, 10646 } }
Spec("ROGUE_ASSA", "ROGUE", "MELEE", "rogue/assassination/enchants-consumables-pve-dps", ROGUE)
Spec("ROGUE_COMBAT", "ROGUE", "MELEE", "rogue/combat/enchants-consumables-pve-dps", ROGUE)
Spec("ROGUE_SUB", "ROGUE", "MELEE", "rogue/subtlety/enchants-consumables-pve-dps", ROGUE)

-- Priest
Spec("PRIEST_DISC", "PRIEST", "HEALER", "priest/discipline/enchants-consumables-pve-healer", HEALER)
Spec("PRIEST_HOLY", "PRIEST", "HEALER", "priest/holy/enchants-consumables-pve-healer", HEALER)
Spec("PRIEST_SHADOW", "PRIEST", "CASTER", "priest/shadow/enchants-consumables-pve-dps", Merge(CASTER, {
  SCHOOL_SHADOW = { 9264 }, HEALTH = { 250335 },
  POTION = { 250937, 13444, 13446 }, RUNE = { 20520, 12662, 9421 }, EXPLOSIVE = { 18641, 260814 } }))

-- Shaman
Spec("SHAMAN_ELE", "SHAMAN", "CASTER", "shaman/elemental/enchants-consumables-pve-dps", Merge(CASTER, {
  SCHOOL_NATURE = { 250343 }, SCHOOL_FIRE = { 6373 }, BLASTED = { 8423 }, WEAPON_MH = { 20750 }, RUNE = { 12662, 9421 } }))
Spec("SHAMAN_ENH", "SHAMAN", "MELEE", "shaman/enhancement/enchants-consumables-pve-dps", {
  FLASK = { 13512 }, AGICRIT = { 13452 }, STRENGTH = { 9206, 12451 }, SPELLPOWER = { 13454 },
  HEALTHARMOR = { 250329 }, MANAREGEN = { 250341 }, INTELLECT = { 9179, 250328 }, SPIRIT = SAGES,
  ATTACKPOWER = { 12820, 246948, 12460 }, BLASTED = { 8410 }, SCHOOL_NATURE = { 250343 }, SCHOOL_FIRE = { 6373 }, SCHOOL_SHADOW = { 9264 },
  POTION = { 13444 }, RUNE = { 12662, 20520, 9421 }, WEAPON_MH = { 3824 }, FOOD = { 250067 }, CHILI = { 12217 },
  IMBUE_MH = { -16362, -16342, -16316, -16356 } }) -- (cast, beside the oil; Windfury first as in wowsims/forever)
Spec("SHAMAN_RESTO", "SHAMAN", "HEALER", "shaman/restoration/enchants-consumables-pve-healer", HEALER)

-- Mage
local MAGE = Merge(CASTER, {
  SCHOOL_FIRE = { 6373 }, CRIT = { 13452, 250338, 250351, 250337, 250348 }, BLASTED = { 8423 },
  IMBUE_MH = { 277502, 277500 }, SCROLL = { 10305, 277493 },
  POTION = { 13444, 250937 }, RUNE = { 8008, 8007, 5513, 5514, 20520, 12662, 9421 },
  EXPLOSIVE = { 10646, 18641, 260814, 277499, 13180 } })
Spec("MAGE_ARCANE", "MAGE", "CASTER", "mage/arcane/enchants-consumables-pve-dps", MAGE)
Spec("MAGE_FIRE", "MAGE", "CASTER", "mage/fire/enchants-consumables-pve-dps", Merge(MAGE, { IMBUE_MH = { 277500, 277502 } }))
Spec("MAGE_FROST", "MAGE", "CASTER", "mage/frost/enchants-consumables-pve-dps", Merge(MAGE, {
  SCHOOL_FIRE = false, SCHOOL_FROST = { 17708 }, IMBUE_MH = { 277502, 277501 },
  SITUATIONAL = { 3387, 5634, 2459, 9172, 20008, 13457, 13456, 13458, 13459, 13461, 13460 } }))

-- Warlock
local WARLOCK = Merge(CASTER, {
  SCHOOL_SHADOW = { 9264 }, IMBUE_MH = { 13603 }, BLASTED = { 8423 },
  HEALTH = { 250335 }, POTION = { 250937, 13444 }, RUNE = { 9421, 12662, 20520 },
  EXPLOSIVE = { 18588, 10646, 18641 } })
Spec("WARLOCK_AFFLI", "WARLOCK", "CASTER", "warlock/affliction/enchants-consumables-pve-dps", WARLOCK)
Spec("WARLOCK_DEMO", "WARLOCK", "CASTER", "warlock/demonology/enchants-consumables-pve-dps", Merge(WARLOCK, {
  SCHOOL_FIRE = { 6373 }, IMBUE_MH = { 13603, 13701 } }))
Spec("WARLOCK_DESTRO", "WARLOCK", "CASTER", "warlock/destruction/enchants-consumables-pve-dps", Merge(WARLOCK, {
  SCHOOL_FIRE = { 6373 }, IMBUE_MH = { 13701 } }))

-- Druid
Spec("DRUID_BALANCE", "DRUID", "CASTER", "druid/balance/enchants-consumables-pve-dps", Merge(CASTER, {
  FLASK = { 13512, 274273, 274274 }, SCHOOL_NATURE = { 250343 }, FOOD = { 13935, 250066 }, RUNE = { 20520, 12662, 9421 },
  SITUATIONAL = { 5634, 20008, 2459, 3387, 13457, 13456, 13458, 13459, 13461, 13460, 250954 } }))
Spec("DRUID_CAT", "DRUID", "MELEE", "druid/feral/enchants-consumables-pve-dps", {
  FLASK = { 13510, 274275, 274274 }, POTION = { 13442, 13444, 250943, 13446 },
  SPELLPOWER = { 13454, 9155 }, SCHOOL_FIRE = { 6373 }, PHYSICAL = { 247755, 5206 },
  SITUATIONAL = { 250955, 9224, 3387, 5634, 20008, 2459, 13457, 13456, 13458, 13459, 13461, 13460 },
  RUNE = { 7676, 12662, 9421, 20520, 11951 }, AGICRIT = { 13452, 9187 }, STRENGTH = { 12451, 9206 },
  ATTACKPOWER = { 12460, 12820 }, MANAREGEN = { 250341, 20007 }, HEALTH = { 250329, 250335 },
  WEAPON_MH = { 12643, 12404, 3829 }, FOOD = { 250072, 250069, 250070, 250071, 20452 },
  ALCOHOL = { 18284, 21151, 18269 }, BLASTED = { 8412, 8410 }, ENEMYDMG = { 9088 }, CHILI = { 12217 },
  EXPLOSIVE = { 10646, 260814, 260817 } })
Spec("DRUID_BEAR", "DRUID", "TANK", "druid/feral/enchants-consumables-pve-tank", Merge(TANK, {
  MANAREGEN = TANK_MANA, WEAPON_MH = { 12643, 12404, 3829, 3824 } }))
Spec("DRUID_RESTO", "DRUID", "HEALER", "druid/restoration/enchants-consumables-pve-healer", HEALER)

-- The specs of each class's talent trees in the game's tab order (feral: cat or bear, decided by Core/Spec.lua)
ns.Data.TREES = {
  WARRIOR = { "WARRIOR_ARMS", "WARRIOR_FURY", "WARRIOR_PROT" },
  PALADIN = { "PALADIN_HOLY", "PALADIN_PROT", "PALADIN_RET" },
  HUNTER = { "HUNTER_BM", "HUNTER_MM", "HUNTER_SV" },
  ROGUE = { "ROGUE_ASSA", "ROGUE_COMBAT", "ROGUE_SUB" },
  PRIEST = { "PRIEST_DISC", "PRIEST_HOLY", "PRIEST_SHADOW" },
  SHAMAN = { "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO" },
  MAGE = { "MAGE_ARCANE", "MAGE_FIRE", "MAGE_FROST" },
  WARLOCK = { "WARLOCK_AFFLI", "WARLOCK_DEMO", "WARLOCK_DESTRO" },
  DRUID = { "DRUID_BALANCE", "DRUID_FERAL", "DRUID_RESTO" },
}

-- The order of the classes in lists of all specs (Core/Spec.lua)
ns.Data.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
