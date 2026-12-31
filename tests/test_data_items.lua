-- Data/Groups.lua and Data/Items.lua: consistent groups, orders and effects, Forever items only
local T = ...

local ns = {}
for _, file in ipairs({ "Data/Groups.lua", "Data/Items.lua" }) do T.loadInto(ns, file) end
local GROUPS, ITEMS = ns.Data.GROUPS, ns.Data.ITEMS

local EXPECTED = { "FLASK", "STRENGTH", "AGILITY", "CRIT", "ATTACKPOWER", "SPELLPOWER", "HEALING", "INTELLECT",
  "SPIRIT", "HEALTH", "ARMOR", "MANAREGEN", "HEALTHREGEN", "PHYSICAL", "ENEMYDMG", "SCHOOL_SHADOW", "SCHOOL_FIRE",
  "SCHOOL_FROST", "SCHOOL_NATURE", "SCHOOL_HOLY", "FOOD", "CHILI", "ALCOHOL", "BLASTED", "WEAPON_MH", "WEAPON_OH",
  "IMBUE_MH", "IMBUE_OH", "SCROLL", "POTION", "RUNE", "EXPLOSIVE", "REPAIRBOT", "AMMO" }

T.describe("Data items", function()
  T.it("has exactly the stacking groups of the design", function()
    local want = {}
    for _, key in ipairs(EXPECTED) do want[key] = true; T.truthy(GROUPS[key], "missing group " .. key) end
    for key in pairs(GROUPS) do T.truthy(want[key], "unexpected group " .. key) end
  end)

  T.it("uses only known groups", function()
    for id, item in pairs(ITEMS) do
      T.eq(item.id, id, "id field of " .. id)
      T.truthy(#item.effects > 0, "no effects: " .. id)
      for _, effect in ipairs(item.effects) do T.truthy(GROUPS[effect.group], id .. " has unknown group " .. tostring(effect.group)) end
    end
  end)

  T.it("lists every item of a group's order exactly once and only items with that group as an effect", function()
    local listed = {}
    for key, group in pairs(GROUPS) do
      local seen = {}
      for _, id in ipairs(group.order) do
        T.truthy(ITEMS[id], key .. " orders unknown item " .. id)
        T.truthy(not seen[id], key .. " lists " .. id .. " twice")
        seen[id] = true
        local has = false
        for _, effect in ipairs(ITEMS[id].effects) do if effect.group == key then has = true end end
        T.truthy(has, key .. " lists " .. id .. " which has no such effect")
        listed[key .. ":" .. id] = true
      end
    end
    for id, item in pairs(ITEMS) do
      for _, effect in ipairs(item.effects) do
        T.truthy(listed[effect.group .. ":" .. id], id .. " missing from the order of " .. effect.group)
      end
    end
  end)

  T.it("has no Zanza or classic-only items", function()
    for _, id in ipairs({ 20079, 20080, 20081, 13447, 9185 }) do T.eq(ITEMS[id], nil, "item " .. id) end
  end)

  T.it("gives Mongoose agility first and crit second", function()
    T.eq(ITEMS[13452].effects[1].group, "AGILITY")
    T.eq(ITEMS[13452].effects[2].group, "CRIT")
  end)

  T.it("puts Elixir of Holy Power in the holy school (Forever tooltip)", function()
    T.eq(ITEMS[21546].effects[1].group, "SCHOOL_HOLY")
  end)

  T.it("has a buff spell for every buff-kind effect except food", function()
    for id, item in pairs(ITEMS) do
      for _, effect in ipairs(item.effects) do
        if GROUPS[effect.group].kind == "buff" and effect.group ~= "FOOD" then
          T.truthy(type(effect.spell) == "number", id .. " lacks the buff spell of " .. effect.group)
        end
      end
    end
  end)

  T.it("limits oils to the main hand", function()
    for id, item in pairs(ITEMS) do
      if item.family == "spelloil" or item.family == "manaoil" or item.family == "procoil" then
        T.eq(item.hands, { MH = true }, "hands of " .. id)
      end
    end
  end)

  T.it("knows the class buffs that fill intellect and spirit", function()
    T.eq(GROUPS.INTELLECT.classBuffs, { 1459, 1460, 1461, 10156, 10157, 23028 })
    T.eq(GROUPS.SPIRIT.classBuffs, { 14752, 14818, 14819, 27841, 27681 })
  end)
end)
