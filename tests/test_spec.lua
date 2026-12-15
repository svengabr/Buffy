-- Core/Spec.lua: talent points (and worn gear for feral) -> one of the 28 specs
local T = ...

local ns = T.pureNs()
local Decide = ns.Spec.Decide

local function Key(...) return (Decide(...)) end

T.describe("Spec.Decide", function()
  T.it("takes the tree with the most points", function()
    T.eq(Key("WARRIOR", { 31, 20, 0 }), "WARRIOR_ARMS")
    T.eq({ Decide("WARRIOR", { 0, 5, 31 }) }, { "WARRIOR_PROT", 3 })
    T.eq(Key("PRIEST", { 21, 30, 0 }), "PRIEST_HOLY")
    T.eq(Key("SHAMAN", { 0, 31, 20 }), "SHAMAN_ENH")
  end)

  T.it("keeps the last spec on a tie between different specs", function()
    T.eq(Key("PALADIN", { 20, 20, 11 }, nil, "PALADIN_RET"), "PALADIN_RET")
  end)

  T.it("falls back to the first tree on a tie without a last spec", function()
    T.eq(Key("ROGUE", { 10, 10, 0 }), "ROGUE_ASSA")
  end)

  T.it("needs five points in the main tree", function()
    T.eq(Key("MAGE", { 0, 0, 0 }), "MAGE_ARCANE")
    T.eq(Key("MAGE", { 0, 0, 4 }, nil, "MAGE_FIRE"), "MAGE_FIRE")
    T.eq(Key("MAGE", { 0, 0, 5 }, nil, "MAGE_FIRE"), "MAGE_FROST")
  end)

  T.it("uses the last spec when no points can be read", function()
    T.eq(Key("MAGE", nil, nil, "MAGE_FROST"), "MAGE_FROST")
    T.eq(Key("MAGE", nil, nil, "DRUID_BEAR"), "MAGE_ARCANE")
  end)

  T.it("tells a feral bear from a cat by the worn gear", function()
    T.eq(Key("DRUID", { 0, 31, 20 }, { { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 12 } }), "DRUID_BEAR")
    T.eq(Key("DRUID", { 0, 31, 20 }, { { ITEM_MOD_AGILITY_SHORT = 30, ITEM_MOD_STAMINA_SHORT = 10 } }), "DRUID_CAT")
    T.eq(Key("DRUID", { 0, 31, 20 }, { { ITEM_MOD_STAMINA_SHORT = 40, ITEM_MOD_AGILITY_SHORT = 20, ITEM_MOD_STRENGTH_SHORT = 10 } }), "DRUID_BEAR")
    T.eq(Key("DRUID", { 0, 31, 20 }), "DRUID_CAT")
  end)

  T.it("takes a forced spec of the player's class", function()
    T.eq(Key("DRUID", { 0, 31, 0 }, nil, nil, "DRUID_BEAR"), "DRUID_BEAR")
    T.eq(Key("MAGE", { 31, 0, 0 }, nil, nil, "DRUID_BEAR"), "MAGE_ARCANE")
  end)

  T.it("knows nothing of an unknown class", function()
    T.eq(Key("MONK", { 31, 0, 0 }), nil)
  end)

  T.it("lists the specs of a class for the options", function()
    T.eq(ns.Spec.ForClass("DRUID"), { "DRUID_BALANCE", "DRUID_CAT", "DRUID_BEAR", "DRUID_RESTO" })
    T.eq(ns.Spec.ForClass("MAGE"), { "MAGE_ARCANE", "MAGE_FIRE", "MAGE_FROST" })
  end)

  T.it("lists all 28 specs once, class by class", function()
    local all, seen = ns.Spec.All(), {}
    T.eq(#all, 28)
    for _, key in ipairs(all) do
      T.truthy(ns.Data.SPECS[key] and not seen[key], key)
      seen[key] = true
    end
  end)

  T.it("finds a spec by words of its name or key, in any order", function()
    local de = ns.LocaleTables.deDE
    local function Name(key) return de["SPEC_" .. key] end
    T.eq(ns.Spec.Find("holy priest", Name), "PRIEST_HOLY")
    T.eq(ns.Spec.Find("Priest Holy", Name), "PRIEST_HOLY")
    T.eq(ns.Spec.Find("heilig priester", Name), "PRIEST_HOLY")
    T.eq(ns.Spec.Find("mage", Name), "MAGE_ARCANE")
    T.eq(ns.Spec.Find("murloc", Name), nil)
    T.eq(ns.Spec.Find("", Name), nil)
    T.eq(ns.Spec.Find("%a (", Name), nil)
  end)
end)
