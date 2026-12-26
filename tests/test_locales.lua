-- All languages have the same keys; a missing text reads in English, an unknown key as its name.
local T = ...

local function Fresh()
  local ns = {}
  for _, file in ipairs(T.tocFiles()) do
    if file:match("^Locales/") then T.loadInto(ns, file) end
  end
  return ns
end

T.describe("Locales", function()
  T.it("has every enUS key and no extra keys in each translation", function()
    local ns = Fresh()
    local en = ns.LocaleTables.enUS
    T.truthy(next(en), "enUS is empty")
    for _, code in ipairs(ns.Locale.ORDER) do
      local texts = ns.LocaleTables[code]
      T.truthy(texts, code .. " is not loaded")
      for key in pairs(en) do T.truthy(texts[key], code .. " lacks " .. key) end
      for key in pairs(texts) do T.truthy(en[key], code .. " has extra " .. key) end
    end
  end)

  T.it("offers Russian and uses it on a ruRU client unless overridden", function()
    local ns = Fresh()
    T.eq(ns.Locale.NAMES.ruRU, "Русский")
    T.eq(ns.Locale.Resolve("enUS", "ruRU"), "enUS")
    ns.Locale.Use(ns.Locale.Resolve(nil, "ruRU"))
    T.eq(ns.L.OPT_LANGUAGE, "Язык")
  end)

  T.it("falls back to enUS and to the key name", function()
    local ns = Fresh()
    ns.Locale.Use("deDE")
    ns.LocaleTables.deDE.ADDON_TITLE = nil
    T.eq(ns.L.ADDON_TITLE, ns.LocaleTables.enUS.ADDON_TITLE)
    T.eq(ns.L.NOPE, "NOPE")
    T.eq(ns.L.HELP, ns.LocaleTables.deDE.HELP)
  end)

  T.it("resolves the saved choice, then the client, then English", function()
    local ns = Fresh()
    T.eq(ns.Locale.Resolve("deDE", "enUS"), "deDE")
    T.eq(ns.Locale.Resolve(nil, "deDE"), "deDE")
    T.eq(ns.Locale.Resolve(nil, "enGB"), "enUS")
    T.eq(ns.Locale.Resolve(nil, "frFR"), "enUS")
  end)
end)
