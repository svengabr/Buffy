-- Stacking groups of WoW Forever (Wowhead "Consumables & Elixir Stacking", research/wowhead/_stacking-overview.md).
-- A group takes one active effect. Each item's effects name their groups (Data/Items.lua); the order of a
-- group (best first) is the order its items are defined in Data/Items.lua.
--   kind  "buff":   an aura on the player
--         "weapon": a temporary weapon enchant (GetWeaponEnchantInfo), per hand
--         "stock":  nothing to keep up; fine while some are carried (cooldown: the shared cooldown)
--   buffedBy:   the class that brings such a buff: with one in the group the elixirs of that stat are a waste
--   classBuffs: class spells that fill the group (an elixir of that stat adds nothing then)
local _, ns = ...
ns.Data = ns.Data or {}

local G = {}
ns.Data.GROUPS = G

for _, key in ipairs({ "FLASK", "STRENGTH", "AGILITY", "CRIT", "ATTACKPOWER", "SPELLPOWER", "HEALING", "INTELLECT",
  "SPIRIT", "HEALTH", "ARMOR", "MANAREGEN", "HEALTHREGEN", "PHYSICAL", "ENEMYDMG", "SCHOOL_SHADOW", "SCHOOL_FIRE",
  "SCHOOL_FROST", "SCHOOL_NATURE", "SCHOOL_HOLY", "FOOD", "CHILI", "ALCOHOL", "BLASTED", "SCROLL" }) do
  G[key] = { kind = "buff", order = {} }
end
G.WEAPON_MH = { kind = "weapon", hand = "MH", order = {} } -- oil or stone
G.WEAPON_OH = { kind = "weapon", hand = "OH", order = {} }
G.IMBUE_MH = { kind = "weapon", hand = "MH", order = {} }  -- poison, spellstone, firestone, imbue scroll, shaman imbue
G.IMBUE_OH = { kind = "weapon", hand = "OH", order = {} }
G.POTION = { kind = "stock", cooldown = "POTION", order = {} }
G.RUNE = { kind = "stock", cooldown = "RUNE", order = {} }
G.EXPLOSIVE = { kind = "stock", cooldown = "EXPLOSIVE", order = {} }
G.REPAIRBOT = { kind = "stock", order = {} }
G.AMMO = { kind = "stock", order = {} }

-- every guide names all the flasks that fit its spec: no other flask as an alternative
G.FLASK.picksOnly = true

-- Arcane Intellect, Arcane Brilliance; Divine Spirit, Prayer of Spirit (all ranks)
G.INTELLECT.classBuffs = { 1459, 1460, 1461, 10156, 10157, 23028 }
G.SPIRIT.classBuffs = { 14752, 14818, 14819, 27841, 27681 }
G.INTELLECT.buffedBy = "MAGE"
G.SPIRIT.buffedBy = "PRIEST"
