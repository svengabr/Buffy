-- The two languages have the same keys; a missing text reads in English, an unknown key as its name.
local T = ...

local function Fresh()
  local ns = {}
  for _, file in ipairs({ "Locales/enUS.lua", "Locales/deDE.lua", "Locales/Locales.lua" }) do T.loadInto(ns, file) end
  return ns
end

T.describe("Locales", function()
  T.it("has every enUS key in deDE and no extra keys", function()
    local ns = Fresh()
    local en, de = ns.LocaleTables.enUS, ns.LocaleTables.deDE
    T.truthy(next(en), "enUS is empty")
    for key in pairs(en) do T.truthy(de[key], "deDE lacks " .. key) end
    for key in pairs(de) do T.truthy(en[key], "deDE has extra " .. key) end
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
