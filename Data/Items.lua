-- The consumables Buffy knows: only what the Wowhead Forever raid guides name (Appendix A of the design),
-- each checked against Forever's own data (tools/verify_items.py, research/item-verification.json).
-- No Zanza (not in Forever). The order inside a section is the order of its group, best first.
--   effects   { { group, spell } }: the first is the main effect (the row the item shows in when a spec
--             covers several of its groups); spell: the buff aura the item gives (buff groups only).
--             Weapon groups (WEAPON_*/IMBUE_*) name the hands it can go on: it fills only the hand it is put on
--   family    kind within a group (food stat, oil kind, potion kind): a row's alternatives keep to the
--             families of its picks (Data/Specs.lua)
--   weapon    "blade" | "blunt" | "staff": only for that weapon; hands: { MH = true } only on the main hand
--   classes / noClasses: only for / never for these classes
--   engineer  needs Engineering; ezThro the same thing for everybody else (engineers see it once carried); ammo "arrow" | "bullet"; situational: situational potions row
--   zone      Natural flasks: their 2% only work in Mount Hyjal, Hyjal Summit and the Barrow Deeps
--   later     hidden until it is carried or up: not to be had yet (Zul'Gurub, Zandalar Tribe), or lesser ammo
--   alt       other item IDs that count as the same item (healthstone ranks from talents)
--   enchant   the weapon enchant ID it gives (to tell which oil is on a weapon), once known in game
local _, ns = ...
local GROUPS = ns.Data.GROUPS

local ITEMS = {}
ns.Data.ITEMS = ITEMS

local function Item(id, effects, opts)
  local item = opts or {}
  item.id, item.effects = id, effects
  ITEMS[id] = item
  for _, effect in ipairs(effects) do
    local order = GROUPS[effect.group].order
    order[#order + 1] = id
  end
end

-- Flasks (one at a time, last through death)
Item(13510, { { group = "FLASK", spell = 17626 } }) -- Flask of the Titans
Item(13512, { { group = "FLASK", spell = 17628 } }) -- Flask of Supreme Power
Item(13511, { { group = "FLASK", spell = 17627 } }, { noClasses = { WARRIOR = true, ROGUE = true } }) -- Flask of Distilled Wisdom
Item(274275, { { group = "FLASK", spell = 1293742 } }, { zone = true }) -- Flask of Natural Precision
Item(274274, { { group = "FLASK", spell = 1293741 } }, { zone = true }) -- Flask of Natural Aggression
Item(274273, { { group = "FLASK", spell = 1293740 } }, { zone = true }) -- Flask of Natural Accuracy
Item(274276, { { group = "FLASK", spell = 1293743 } }, { zone = true }) -- Flask of Natural Swiftness
Item(13513, { { group = "FLASK", spell = 17629 } }) -- Flask of Chromatic Resistance
Item(13506, { { group = "FLASK", spell = 17624 } }) -- Flask of Petrification

-- Elixirs and Juju, one per stat; the +2% crit part of five elixirs counts once
Item(12451, { { group = "STRENGTH", spell = 16323 } }) -- Juju Power
Item(9206, { { group = "STRENGTH", spell = 11405 } }) -- Elixir of Greater Strength
Item(250351, { { group = "STRENGTH", spell = 1250986 }, { group = "CRIT", spell = 1250986 } }) -- Elixir of the Grizzly
Item(13452, { { group = "AGILITY", spell = 17538 }, { group = "CRIT", spell = 17538 } }) -- Elixir of the Mongoose
Item(9187, { { group = "AGILITY", spell = 11334 } }) -- Elixir of Greater Agility
Item(250328, { { group = "AGILITY", spell = 1250918 }, { group = "INTELLECT", spell = 1250918 } }) -- Elixir of Cunning
Item(250337, { { group = "INTELLECT", spell = 1250940 }, { group = "CRIT", spell = 1250940 } }) -- Elixir of the Owl
Item(250338, { { group = "SPIRIT", spell = 1250941 }, { group = "CRIT", spell = 1250941 } }) -- Elixir of Sages
Item(250348, { { group = "SPIRIT", spell = 1250981 }, { group = "CRIT", spell = 1250981 } }) -- Elixir of the Whale
Item(12460, { { group = "ATTACKPOWER", spell = 16329 } }) -- Juju Might
Item(12820, { { group = "ATTACKPOWER", spell = 17038 } }) -- Winterfall Firewater
Item(246948, { { group = "ATTACKPOWER", spell = 17038 } }) -- Distilled Firewater
Item(13454, { { group = "SPELLPOWER", spell = 17539 } }) -- Greater Arcane Elixir
Item(9155, { { group = "SPELLPOWER", spell = 11390 } }) -- Arcane Elixir
Item(250333, { { group = "HEALING", spell = 1250926 } }) -- Greater Cleric's Elixir
Item(9179, { { group = "INTELLECT", spell = 11396 } }) -- Elixir of Greater Intellect
Item(250347, { { group = "SPIRIT", spell = 1250979 } }) -- Elixir of Greater Spirit
Item(250329, { { group = "HEALTH", spell = 1250920 }, { group = "ARMOR", spell = 1250920 } }) -- Elixir of the Phalanx
Item(250335, { { group = "HEALTH", spell = 1250931 } }) -- Elixir of Greater Fortitude
Item(13445, { { group = "ARMOR", spell = 11348 } }) -- Elixir of Greater Defense
Item(250341, { { group = "MANAREGEN", spell = 1250948 } }) -- Greater Mageblood Elixir
Item(20007, { { group = "MANAREGEN", spell = 24363 } }, { later = true }) -- Mageblood Elixir
Item(250336, { { group = "MANAREGEN", spell = 1250932 }, { group = "HEALTHREGEN", spell = 1250932 } }) -- Elixir of Wicked Regeneration
Item(20004, { { group = "HEALTHREGEN", spell = 24361 } }, { later = true }) -- Major Troll's Blood Elixir
Item(3826, { { group = "HEALTHREGEN", spell = 3223 } }) -- Troll's Blood Elixir
Item(247755, { { group = "PHYSICAL", spell = 1245249 } }) -- Elixir of Minor Force
Item(5206, { { group = "PHYSICAL", spell = 5665 } }) -- Bogling Root
Item(9088, { { group = "ENEMYDMG", spell = 11371 } }) -- Gift of Arthas
Item(9264, { { group = "SCHOOL_SHADOW", spell = 11474 } }) -- Elixir of Shadow Power
Item(6373, { { group = "SCHOOL_FIRE", spell = 7844 } }) -- Elixir of Fire Power
Item(17708, { { group = "SCHOOL_FROST", spell = 21920 } }) -- Elixir of Frost Power
Item(250343, { { group = "SCHOOL_NATURE", spell = 1250972 } }) -- Elixir of Nature Power
Item(21546, { { group = "SCHOOL_HOLY", spell = 1310077 } }) -- Elixir of Holy Power

-- Well Fed food (one at a time; Forever names the buff after the dish)
Item(250081, { { group = "FOOD" } }, { family = "STA" }) -- Clam Linguine
Item(250068, { { group = "FOOD" } }, { family = "STA" }) -- Savory Turtle Stew
Item(20452, { { group = "FOOD" } }, { family = "STR" }) -- Smoked Desert Dumplings
Item(250070, { { group = "FOOD" } }, { family = "STR" }) -- Bear Bruscitti
Item(250071, { { group = "FOOD" } }, { family = "STR" }) -- Steaming Stag Steak
Item(250072, { { group = "FOOD" } }, { family = "AGI" }) -- Swiftstrike Steak
Item(250069, { { group = "FOOD" } }, { family = "AGI" }) -- Flank au Poivre
Item(13932, { { group = "FOOD" } }, { family = "AP" }) -- Poached Sunscale Salmon
Item(13934, { { group = "FOOD" } }, { family = "AP" }) -- Mightfish Steak
Item(13933, { { group = "FOOD" } }, { family = "SP" }) -- Lobster Stew
Item(13935, { { group = "FOOD" } }, { family = "SP" }) -- Baked Salmon
Item(249870, { { group = "FOOD" } }, { family = "HEAL" }) -- Sage's Tea
Item(249876, { { group = "FOOD" } }, { family = "SPI" }) -- Wicked Smoothie
Item(250066, { { group = "FOOD" } }, { family = "INT" }) -- Soaring Pamplona
Item(250067, { { group = "FOOD" } }, { family = "INT" }) -- Bat Hachee

-- Dragonbreath Chili (stacks with any Well Fed food)
Item(12217, { { group = "CHILI", spell = 15852 } }) -- Dragonbreath Chili

-- Alcohol (one at a time)
Item(21151, { { group = "ALCOHOL", spell = 25804 } }, { family = "STA" }) -- Rumsey Rum Black Label
Item(227286, { { group = "ALCOHOL", spell = 460332 } }, { family = "STA" }) -- Warmed Rumsey Rum with Cream
Item(18269, { { group = "ALCOHOL", spell = 22789 } }, { family = "STA" }) -- Gordok Green Grog
Item(21114, { { group = "ALCOHOL", spell = 25722 } }, { family = "STA" }) -- Rumsey Rum Dark
Item(18284, { { group = "ALCOHOL", spell = 22790 } }, { family = "SPI" }) -- Kreeg's Stout Beatdown

-- Blasted Lands (one at a time, one of each in the bags)
Item(8410, { { group = "BLASTED", spell = 10667 } }, { family = "STR" }) -- R.O.I.D.S.
Item(8411, { { group = "BLASTED", spell = 10668 } }, { family = "STA" }) -- Lung Juice Cocktail
Item(8412, { { group = "BLASTED", spell = 10669 } }, { family = "AGI" }) -- Ground Scorpok Assay
Item(8423, { { group = "BLASTED", spell = 10692 } }, { family = "INT" }) -- Cerebral Cortex Compound
Item(8424, { { group = "BLASTED", spell = 10693 } }, { family = "SPI" }) -- Gizzard Gum

-- Oils and stones (one per weapon; oils only on the main hand or a two-hander)
Item(18262, { { group = "WEAPON_MH" }, { group = "WEAPON_OH" } }, { family = "stone" }) -- Elemental Sharpening Stone
Item(12404, { { group = "WEAPON_MH" }, { group = "WEAPON_OH" } }, { family = "stone", weapon = "blade" }) -- Dense Sharpening Stone
Item(12643, { { group = "WEAPON_MH" }, { group = "WEAPON_OH" } }, { family = "stone", weapon = "blunt" }) -- Dense Weightstone
Item(3824, { { group = "WEAPON_MH" } }, { family = "procoil", hands = { MH = true } }) -- Shadow Oil
Item(3829, { { group = "WEAPON_MH" } }, { family = "procoil", hands = { MH = true } }) -- Frost Oil
Item(20749, { { group = "WEAPON_MH" } }, { family = "spelloil", hands = { MH = true }, later = true }) -- Brilliant Wizard Oil
Item(20750, { { group = "WEAPON_MH" } }, { family = "spelloil", hands = { MH = true } }) -- Wizard Oil
Item(20746, { { group = "WEAPON_MH" } }, { family = "spelloil", hands = { MH = true } }) -- Lesser Wizard Oil
Item(20748, { { group = "WEAPON_MH" } }, { family = "manaoil", hands = { MH = true }, later = true }) -- Brilliant Mana Oil
Item(20747, { { group = "WEAPON_MH" } }, { family = "manaoil", hands = { MH = true } }) -- Lesser Mana Oil

-- Imbues (stack with an oil or stone on the same weapon)
Item(8928, { { group = "IMBUE_MH" }, { group = "IMBUE_OH" } }, { family = "instant", classes = { ROGUE = true } }) -- Instant Poison VI
Item(20844, { { group = "IMBUE_MH" }, { group = "IMBUE_OH" } }, { family = "deadly", classes = { ROGUE = true } }) -- Deadly Poison V
Item(8985, { { group = "IMBUE_MH" }, { group = "IMBUE_OH" } }, { family = "deadly", classes = { ROGUE = true } }) -- Deadly Poison IV
Item(13603, { { group = "IMBUE_MH" } }, { family = "spellstone", classes = { WARLOCK = true }, hands = { MH = true } }) -- Major Spellstone
Item(13701, { { group = "IMBUE_MH" } }, { family = "firestone", classes = { WARLOCK = true }, hands = { MH = true } }) -- Major Firestone
Item(277502, { { group = "IMBUE_MH" } }, { family = "critscroll", classes = { MAGE = true }, weapon = "staff", hands = { MH = true } }) -- Scroll of Imbue Precision
Item(277500, { { group = "IMBUE_MH" } }, { family = "firescroll", classes = { MAGE = true }, weapon = "staff", hands = { MH = true } }) -- Scroll of Imbue Greater Flame
Item(277501, { { group = "IMBUE_MH" } }, { family = "frostscroll", classes = { MAGE = true }, weapon = "staff", hands = { MH = true } }) -- Scroll of Imbue Greater Frost

-- Weapon imbues a shaman casts (no item): keyed by the negative ID of the highest rank, spells = every rank, highest
-- first. Main hand only: Forever has no dual wield for shamans. They stack with an oil or stone, and last 60 minutes.
-- (Ranks checked against Wowhead's Forever data on 2026-12-31.)
local function Cast(family, spells)
  local id = -spells[1]
  ns.Data.ITEMS[id] = { id = id, effects = { { group = "IMBUE_MH" } }, family = family, classes = { SHAMAN = true },
    hands = { MH = true }, spells = spells }
  table.insert(ns.Data.GROUPS.IMBUE_MH.order, id)
end
Cast("windfury", { 16362, 10486, 8235, 8232 }) -- Windfury Weapon
Cast("flametongue", { 16342, 16341, 16339, 8030, 8027, 8024 }) -- Flametongue Weapon
Cast("rockbiter", { 16316, 16315, 16314, 10399, 8019, 8018, 8017 }) -- Rockbiter Weapon
Cast("frostbrand", { 16356, 16355, 10456, 8038, 8033 }) -- Frostbrand Weapon

-- Scrolls
Item(10305, { { group = "SCROLL", spell = 12175 } }, { family = "armor" }) -- Scroll of Protection IV
Item(277493, { { group = "SCROLL", spell = 1302303 } }, { family = "int" }) -- Scroll of Cat Familiar

-- Potions (one 2 min cooldown for all)
Item(13442, { { group = "POTION" } }, { family = "rage", classes = { WARRIOR = true, DRUID = true } }) -- Mighty Rage Potion
Item(5633, { { group = "POTION" } }, { family = "rage", classes = { WARRIOR = true, DRUID = true } }) -- Great Rage Potion
Item(250943, { { group = "POTION" } }, { family = "frenzy" }) -- Major Frenzy Potion
Item(250937, { { group = "POTION" } }, { family = "spellblast" }) -- Major Spellblasting Potion
Item(13455, { { group = "POTION" } }, { family = "stoneshield" }) -- Greater Stoneshield Potion
Item(13444, { { group = "POTION" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Major Mana Potion
Item(282013, { { group = "POTION" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Restored Mana Potion
Item(18253, { { group = "POTION" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Major Rejuvenation Potion
Item(250949, { { group = "POTION" } }, { family = "mender", noClasses = { WARRIOR = true, ROGUE = true } }) -- Major Mender's Potion
Item(13446, { { group = "POTION" } }, { family = "heal" }) -- Major Healing Potion
Item(241650, { { group = "POTION" } }, { family = "heal" }) -- Major Discolored Healing Potion

-- Situational potions (same cooldown; own row, off by default)
Item(3387, { { group = "POTION" } }, { situational = true }) -- Limited Invulnerability Potion
Item(5634, { { group = "POTION" } }, { situational = true }) -- Free Action Potion
Item(20008, { { group = "POTION" } }, { situational = true }) -- Living Action Potion
Item(2459, { { group = "POTION" } }, { situational = true }) -- Swiftness Potion
Item(9172, { { group = "POTION" } }, { situational = true }) -- Invisibility Potion
Item(13457, { { group = "POTION" } }, { situational = true }) -- Greater Fire Protection Potion
Item(13456, { { group = "POTION" } }, { situational = true }) -- Greater Frost Protection Potion
Item(13458, { { group = "POTION" } }, { situational = true }) -- Greater Nature Protection Potion
Item(13459, { { group = "POTION" } }, { situational = true }) -- Greater Shadow Protection Potion
Item(13461, { { group = "POTION" } }, { situational = true }) -- Greater Arcane Protection Potion
Item(13460, { { group = "POTION" } }, { situational = true }) -- Greater Holy Protection Potion
Item(9224, { { group = "POTION" } }, { situational = true }) -- Potion of Demon Slaying
Item(250955, { { group = "POTION" } }, { situational = true }) -- Potion of Beast Slaying
Item(250953, { { group = "POTION" } }, { situational = true }) -- Dragonfire Potion
Item(250951, { { group = "POTION" } }, { situational = true }) -- Caustic Smog Potion
Item(250950, { { group = "POTION" } }, { situational = true }) -- Potion of Venomous Blood
Item(250954, { { group = "POTION" } }, { situational = true, noClasses = { WARRIOR = true, ROGUE = true, HUNTER = true } }) -- Potion of Elemental Purging

-- Healthstones, runes, mana gems and teas (one 2 min cooldown)
Item(9421, { { group = "RUNE" } }, { family = "health", alt = { 19012, 19013 } }) -- Major Healthstone
Item(11951, { { group = "RUNE" } }, { family = "health" }) -- Whipper Root Tuber
Item(15723, { { group = "RUNE" } }, { family = "health" }) -- Tea with Sugar
Item(7676, { { group = "RUNE" } }, { family = "energy", classes = { ROGUE = true, DRUID = true } }) -- Thistle Tea
Item(20520, { { group = "RUNE" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Dark Rune
Item(12662, { { group = "RUNE" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Demonic Rune
Item(11952, { { group = "RUNE" } }, { family = "mana", noClasses = { WARRIOR = true, ROGUE = true } }) -- Night Dragon's Breath
Item(8008, { { group = "RUNE" } }, { family = "gem", classes = { MAGE = true } }) -- Mana Ruby
Item(8007, { { group = "RUNE" } }, { family = "gem", classes = { MAGE = true } }) -- Mana Citrine
Item(5513, { { group = "RUNE" } }, { family = "gem", classes = { MAGE = true } }) -- Mana Jade
Item(5514, { { group = "RUNE" } }, { family = "gem", classes = { MAGE = true } }) -- Mana Agate

-- Explosives (one 1 min cooldown; most need Engineering)
Item(10646, { { group = "EXPLOSIVE" } }, { engineer = true }) -- Goblin Sapper Charge
Item(18641, { { group = "EXPLOSIVE" } }, { engineer = true }) -- Dense Dynamite
Item(260814, { { group = "EXPLOSIVE" } }) -- SAF-T Clever Dynamite
Item(260817, { { group = "EXPLOSIVE" } }, { ezThro = true }) -- EZ-Thro Dark Bomb
Item(18588, { { group = "EXPLOSIVE" } }, { ezThro = true }) -- Ez-Thro Dynamite II
Item(16005, { { group = "EXPLOSIVE" } }, { engineer = true }) -- Dark Iron Bomb
Item(15993, { { group = "EXPLOSIVE" } }, { engineer = true }) -- Thorium Grenade
Item(260816, { { group = "EXPLOSIVE" } }, { ezThro = true }) -- EZ-Thro Thorium Grenade
Item(16040, { { group = "EXPLOSIVE" } }, { engineer = true }) -- Arcane Bomb
Item(260818, { { group = "EXPLOSIVE" } }, { ezThro = true }) -- EZ-Thro Mana Bomb
Item(277499, { { group = "EXPLOSIVE" } }, { classes = { MAGE = true } }) -- Scroll of Greater Cryoblast
Item(13180, { { group = "EXPLOSIVE" } }) -- Stratholme Holy Water

-- Repair bots (engineers): the field bot stands anywhere for 10 minutes, the other one needs a campfire
Item(18232, { { group = "REPAIRBOT" } }, { engineer = true }) -- Field Repair Bot 74A
Item(279949, { { group = "REPAIRBOT" } }, { engineer = true }) -- Repair Bot

-- Ammunition, by the damage it adds: the best of each quality (epic, rare, uncommon, common); the rest shows once carried
local SHOOTERS = { HUNTER = true, WARRIOR = true, ROGUE = true } -- (who can wear a bow, crossbow or gun)
Item(274387, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS }) -- Swiftfeather Arrow
Item(12654, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS }) -- Doomshot
Item(18042, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS }) -- Thorium Headed Arrow
Item(19316, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Ice Threaded Arrow
Item(10579, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Explosive Arrow
Item(11285, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS }) -- Jagged Arrow
Item(9399, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Precision Arrow
Item(3464, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Feathered Arrow
Item(3030, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Razor Arrow
Item(2515, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Sharp Arrow
Item(2512, { { group = "AMMO" } }, { ammo = "arrow", classes = SHOOTERS, later = true }) -- Rough Arrow
Item(274388, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS }) -- Swiftstrike Shot
Item(13377, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS }) -- Miniature Cannon Balls
Item(11630, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Rockshard Pellets
Item(15997, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS }) -- Thorium Shells
Item(19317, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Ice Threaded Bullet
Item(10513, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Mithril Gyro-Shot
Item(11284, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS }) -- Accurate Slugs
Item(10512, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Hi-Impact Mithril Slugs
Item(8069, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Crafted Solid Shot
Item(3033, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Solid Shot
Item(8068, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Crafted Heavy Shot
Item(5568, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Smooth Pebble
Item(2519, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Heavy Shot
Item(8067, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Crafted Light Shot
Item(4960, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Flash Pellet
Item(2516, { { group = "AMMO" } }, { ammo = "bullet", classes = SHOOTERS, later = true }) -- Light Shot
