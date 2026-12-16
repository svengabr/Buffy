-- The class buffs the raid check asks for (Core/Raid.lua), in the order of its columns. Checked against Forever's
-- spell data on 2026-12-15: paladins have three blessings there (no Salvation, Light or Sanctuary).
--   class   who casts it: without one in the raid the buff is not asked for
--   spells  one rank of each spell that gives it; the other ranks share its name. The last one is the column's icon
--   mana    only for classes with mana
--   seen    only asked for once somebody has it (a talent: nothing tells whether a priest of the raid took it)
--   kinds   several buffs of one class, one per caster: { spells, use = who wants it (nil: everybody) }, "physical" or
--           "caster" (casters and healers); the specs in BLESSINGS_ALL want every one
local _, ns = ...

-- feral druids live on their mana too in Forever (Sven, 2026-12-15)
ns.Data.BLESSINGS_ALL = { DRUID_CAT = true, DRUID_BEAR = true }

ns.Data.RAID_BUFFS = {
  { key = "FORTITUDE", class = "PRIEST", spells = { 1243, 21562 } },
  { key = "SPIRIT", class = "PRIEST", spells = { 14752, 27681 }, mana = true, seen = true },
  { key = "INTELLECT", class = "MAGE", spells = { 1459, 23028 }, mana = true },
  { key = "WILD", class = "DRUID", spells = { 1126, 21849 } },
  { key = "BLESSING", class = "PALADIN", spells = { 25898 },
    kinds = { { 20217, 25898 }, { 19740, 25782, use = "physical" }, { 19742, 25894, use = "caster" } } }, -- Kings, Might, Wisdom
}
