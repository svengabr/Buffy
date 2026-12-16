-- Start-up: the saved tables and the language once the saved variables are there. Loaded last.
local _, ns = ...

local boot = ns.CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, _, name)
  if name ~= ns.ADDON then return end
  self:UnregisterEvent("ADDON_LOADED")
  ns.Char()
  if ns.UI then ns.UI.CurrentLayout() end -- (takes over the old compact setting)
  local account = ns.Account()
  local getLocale = rawget(_G, "GetLocale")
  ns.Locale.Use(ns.Locale.Resolve(account.language, getLocale and getLocale() or nil))
  if ns.OnLoaded then ns.SafeCall(ns.OnLoaded) end
end)
