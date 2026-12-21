-- Start-up: the saved tables and the language once the saved variables are there. Loaded last.
local _, ns = ...

local boot = ns.CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, _, name)
  if name ~= ns.ADDON then return end
  self:UnregisterEvent("ADDON_LOADED")
  ns.Char()
  -- (settings of the free-floating board: it lives beside the character window now)
  local char = ns.Char()
  for _, key in ipairs({ "compact", "layout", "smallLayout", "layoutOpts", "point", "scale", "bgAlpha", "border",
    "locked", "pins" }) do
    char[key] = nil
  end
  ns.Account().minimap = nil -- (the minimap button is gone)
  local account = ns.Account()
  local getLocale = rawget(_G, "GetLocale")
  ns.Locale.Use(ns.Locale.Resolve(account.language, getLocale and getLocale() or nil))
  if ns.OnLoaded then ns.SafeCall(ns.OnLoaded) end
end)
