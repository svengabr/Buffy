-- Data/Specs.lua: 28 Forever specs, rows from the Wowhead guides, picks that exist and land in their row
local T = ...

local ns = T.pureNs()
local SPECS, ITEMS, GROUPS = ns.Data.SPECS, ns.Data.ITEMS, ns.Data.GROUPS

local function Row(spec, key)
  for _, row in ipairs(SPECS[spec].rows) do if row.key == key then return row end end
end

local function Has(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

T.describe("Data specs", function()
  T.it("has 28 specs, three trees per class plus feral cat and bear", function()
    local n = 0
    for _ in pairs(SPECS) do n = n + 1 end
    T.eq(n, 28)
    T.eq(ns.Data.TREES.DRUID, { "DRUID_BALANCE", "DRUID_FERAL", "DRUID_RESTO" })
    T.eq(ns.Data.TREES.WARRIOR, { "WARRIOR_ARMS", "WARRIOR_FURY", "WARRIOR_PROT" })
    for key, spec in pairs(SPECS) do
      T.truthy(spec.class and spec.role and spec.source, key .. " lacks class, role or source")
      T.truthy(spec.source:match("^https://www%.wowhead%.com/forever/guide/classes/"), key .. " source")
    end
  end)

  T.it("only picks items that exist and fit one of the row's groups", function()
    for key, spec in pairs(SPECS) do
      for _, row in ipairs(spec.rows) do
        for _, group in ipairs(row.groups) do T.truthy(GROUPS[group], key .. " row " .. row.key .. " group " .. group) end
        for _, id in ipairs(row.picks) do
          local item = ITEMS[id]
          T.truthy(item, key .. " " .. row.key .. " picks unknown item " .. id)
          local fits = false
          for _, effect in ipairs(item.effects) do
            if Has(row.groups, effect.group) then fits = true end
          end
          T.truthy(fits, key .. " " .. row.key .. " picks " .. id .. " which fills none of its groups")
        end
      end
    end
  end)

  T.it("gives every spec the optional rows BLASTED, SITUATIONAL, EXPLOSIVE, SCROLL, and AMMO to who can shoot, always on", function()
    for key, spec in pairs(SPECS) do
      for _, opt in ipairs({ "BLASTED", "SITUATIONAL", "EXPLOSIVE", "SCROLL", "REPAIRBOT" }) do
        local row = Row(key, opt)
        T.truthy(row and row.optional, key .. " lacks optional " .. opt)
      end
      local shoots = spec.class == "HUNTER" or spec.class == "WARRIOR" or spec.class == "ROGUE"
      T.eq(Row(key, "AMMO") ~= nil, shoots, key .. " AMMO")
      if shoots then T.eq(Row(key, "AMMO").optional, nil) end
      for _, row in ipairs(spec.rows) do
        if row.optional then
          T.truthy(Has({ "BLASTED", "SITUATIONAL", "EXPLOSIVE", "SCROLL", "REPAIRBOT" }, row.key), key .. " optional " .. row.key)
        end
      end
    end
  end)

  T.it("puts Mongoose first in every 2% crit row of casters and healers", function()
    local with = 0
    for key, spec in pairs(SPECS) do
      local row = Row(key, "CRIT")
      if row then
        with = with + 1
        T.eq(row.picks[1], 13452, key)
        T.truthy(#row.picks > 1, key .. " lost the guide's crit elixirs")
      end
      T.truthy(row or Row(key, "AGICRIT"), key .. " has no row for the 2% crit")
      T.truthy(row or (spec.role ~= "CASTER" and spec.role ~= "HEALER"), key .. " lacks CRIT")
    end
    T.eq(with, 14)
  end)

  T.it("puts Grizzly in CRIT for mages", function()
    T.truthy(Has(Row("MAGE_ARCANE", "CRIT").picks, 250351))
    T.truthy(Has(Row("WARRIOR_FURY", "STRENGTH").picks, 250351))
  end)

  T.it("keeps the hunters' mana oil for survival next to the stone", function()
    T.truthy(Has(Row("HUNTER_SV", "WEAPON_MH").picks, 20747))
    T.truthy(Has(Row("HUNTER_SV", "WEAPON_MH").picks, 12404))
  end)

  T.it("gives casters, healers and hunters rows for a missing mage or priest", function()
    for key, spec in pairs(SPECS) do
      if spec.role == "CASTER" or spec.role == "HEALER" or spec.class == "HUNTER" then
        T.truthy(Row(key, "INTELLECT") and Row(key, "SPIRIT"), key)
      end
    end
  end)

  T.it("gives every spec a health and a health regeneration row, whatever its guide leaves out", function()
    for key in pairs(SPECS) do
      local health = Row(key, "HEALTH") or Row(key, "HEALTHARMOR")
      T.truthy(health, key .. " has no health row")
      T.truthy(Has(health.picks, 250329) or Has(health.picks, 250335), key .. " health picks")
      T.truthy(not (Row(key, "HEALTH") and Row(key, "HEALTHARMOR")), key .. " has two health rows")
      T.eq((Row(key, "HEALTHREGEN") or {}).picks, { 20004, 3826 }, key)
    end
  end)

  T.it("keeps every spec's rows in the one display order", function()
    local rank = {}
    for i, key in ipairs(ns.Data.ROW_ORDER) do rank[key] = i end
    for key, spec in pairs(SPECS) do
      local last = 0
      for _, row in ipairs(spec.rows) do
        T.truthy(rank[row.key], key .. " unknown row " .. row.key)
        T.truthy(rank[row.key] > last, key .. " row " .. row.key .. " out of order")
        last = rank[row.key]
      end
    end
  end)

  T.it("merges agility with crit and health with armor", function()
    T.eq(Row("ROGUE_COMBAT", "AGICRIT").groups, { "AGILITY", "CRIT" })
    T.eq(Row("WARRIOR_PROT", "HEALTHARMOR").groups, { "HEALTH", "ARMOR" })
    T.eq(Row("MAGE_FIRE", "SITUATIONAL").groups, { "POTION" })
  end)
end)
