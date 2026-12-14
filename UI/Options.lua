-- Buffy's options: a window of its own like Guildy's (ButtonFrameTemplate, tabs on top): General (spec,
-- automatic showing, minimap button, language, size, position), Rows (extra rows, rows of the spec, only
-- what is carried) and FAQ. Everything is per character except language and minimap button.
local _, ns = ...
local W = ns.Widgets
local UI = ns.UI

local WIDTH, HEIGHT = 520, 560
local options

local function Refresh()
  if ns.Events then ns.Events.Refresh() end
end

local function ClassFile()
  local _, classFile = ns.Try(rawget(_G, "UnitClass"), "player")
  return classFile
end

-- A checkbox with its label; get() -> bool, set(bool)
local function Check(parent, label, get, set)
  local check = ns.Skin.Apply("Checkbox", ns.CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"))
  check:SetSize(24, 24)
  check.Label = W.Text(parent, "GameFontHighlightSmall", label)
  check.Label:SetPoint("LEFT", check, "RIGHT", 2, 0)
  check.get = get
  check:SetScript("OnClick", function(self)
    set(self:GetChecked() == true)
    Refresh()
  end)
  options.Checks[#options.Checks + 1] = check
  return check
end

local function Sync(panel)
  for _, check in ipairs(panel.checks or {}) do
    if check.get then check:SetChecked(check.get() == true) end
  end
end

-- The spec menu: automatic (what the talents say), then every spec of the class
function UI.SpecItems()
  local L, char = ns.L, ns.Char()
  local function Choose(key)
    char.forcedSpec = key
    ns.Events.SpecChanged()
    if options and options:IsShown() then options:Select(options.selected) end
  end
  local saved = char.forcedSpec
  -- what the talents say (Decide without the forced spec)
  local auto = ns.Spec.Decide(ClassFile(), ns.GameTalents.Points(), ns.State.Worn(), char.lastSpec)
  local items = { { text = L.OPT_SPEC_AUTO:format(auto and L["SPEC_" .. auto] or L.NO_SPEC), checked = saved == nil,
    onClick = function() Choose(nil) end } }
  for _, key in ipairs(ns.Spec.ForClass(ClassFile())) do
    items[#items + 1] = { text = L["SPEC_" .. key], checked = saved == key, onClick = function() Choose(key) end }
  end
  return items
end

local function SpecText()
  local L, char = ns.L, ns.Char()
  if char.forcedSpec then return L["SPEC_" .. char.forcedSpec] end
  local current = ns.Events.CurrentSpec()
  return L.OPT_SPEC_AUTO:format(current and L["SPEC_" .. current] or L.NO_SPEC)
end

local function LanguageItems()
  local L, account = ns.L, ns.Account()
  local client = ns.Locale.Resolve(nil, ns.Try(rawget(_G, "GetLocale")))
  local function Choose(code)
    account.language = code
    local wanted = ns.Locale.Resolve(code, ns.Try(rawget(_G, "GetLocale")))
    if wanted ~= ns.Locale.current then
      ns.Locale.Use(wanted)
      -- the options' texts are written once: the interface loads anew (allowed from a click)
      local reload = (rawget(_G, "C_UI") or {}).Reload or rawget(_G, "ReloadUI")
      ns.Try(reload)
    end
  end
  local items = { { text = L.OPT_LANGUAGE_AUTO:format(ns.Locale.NAMES[client]), checked = account.language == nil,
    onClick = function() Choose(nil) end } }
  for _, code in ipairs(ns.Locale.Languages()) do
    items[#items + 1] = { text = ns.Locale.NAMES[code], checked = account.language == code,
      onClick = function() Choose(code) end }
  end
  return items
end

local function LanguageText()
  local code = ns.Account().language
  if code then return ns.Locale.NAMES[code] end
  return ns.L.OPT_LANGUAGE_AUTO:format(ns.Locale.NAMES[ns.Locale.Resolve(nil, ns.Try(rawget(_G, "GetLocale")))])
end

local function Auto(key)
  return function() local auto = ns.Char().auto return not (type(auto) == "table" and auto[key] == false) end,
    function(on)
      local char = ns.Char()
      char.auto = char.auto or {}
      char.auto[key] = on and nil or false
    end
end

local function BuildGeneral(panel)
  local L = ns.L
  panel.checks = {}
  local about = W.Box(panel)
  about:SetPoint("TOPLEFT", 0, 0)
  about:SetPoint("TOPRIGHT", 0, 0)
  about:SetHeight(56)
  local icon = W.Icon(about, 36)
  icon.Border:SetPoint("LEFT", 12, 0)
  icon:SetTexture(W.LOGO)
  local name = W.Text(about, "GameFontNormalLarge", "Buffy")
  name:SetPoint("TOPLEFT", icon.Border, "TOPRIGHT", 12, -2)
  local getMeta = (rawget(_G, "C_AddOns") or {}).GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
  local version = getMeta and ns.Try(getMeta, ns.ADDON, "Version") or "dev"
  local by = W.Text(about, "GameFontHighlightSmall", L.OPT_ABOUT:format(tostring(version), "Conoar"))
  by:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)

  local specLabel = W.Text(panel, "GameFontHighlightSmall", L.OPT_SPEC)
  specLabel:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 8, -22)
  panel.Spec = W.MenuButton(panel, "", UI.SpecItems, 230, 300)
  panel.Spec:SetPoint("LEFT", specLabel, "RIGHT", 70, 0)
  W.Tooltip(panel.Spec, L.OPT_SPEC, L.OPT_SPEC_TIP)

  local languageLabel = W.Text(panel, "GameFontHighlightSmall", L.OPT_LANGUAGE)
  languageLabel:SetPoint("TOPLEFT", specLabel, "BOTTOMLEFT", 0, -24)
  panel.Language = W.MenuButton(panel, "", LanguageItems, 230, 300)
  panel.Language:SetPoint("LEFT", panel.Spec, "LEFT", 0, 0)
  panel.Language:SetPoint("TOP", languageLabel, "TOP", 0, 6)

  local last = languageLabel
  for i, def in ipairs({
    { L.OPT_AUTO_RAID, Auto("raid") }, { L.OPT_AUTO_READY, Auto("readyCheck") }, { L.OPT_AUTO_PULL, Auto("closeOnPull") },
    { L.OPT_LOCK, function() return ns.Char().locked end, function(on) ns.Char().locked = on or nil end },
    { L.OPT_MINIMAP, function() return not (ns.Account().minimap or {}).hide end,
      function(on) if ns.Minimap then ns.Minimap.SetShown(on) end end },
  }) do
    local check = Check(panel, def[1], def[2], def[3])
    check:SetPoint("TOPLEFT", last, "BOTTOMLEFT", i == 1 and -4 or 0, i == 1 and -18 or -2)
    panel.checks[#panel.checks + 1] = check
    last = check
  end

  panel.ScaleLabel = W.Text(panel, "GameFontHighlightSmall", "")
  panel.ScaleLabel:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -18)
  panel.Scale = W.Slider(panel, 200, 0.6, 1.6, 0.05, function(value)
    value = math.floor(value * 100 + 0.5) / 100 -- (the slider's steps add up to 1.2000000000000002)
    ns.Char().scale = value
    panel.ScaleLabel:SetText(L.OPT_SCALE:format(math.floor(value * 100 + 0.5)))
    UI.SetScale(value)
  end)
  panel.Scale:SetPoint("LEFT", panel.ScaleLabel, "RIGHT", 16, 0)

  panel.Reset = W.Button(panel, L.OPT_RESET, function() UI.ResetPosition() end, 160)
  panel.Reset:SetPoint("TOPLEFT", panel.ScaleLabel, "BOTTOMLEFT", 0, -20)

  function panel:Refresh()
    self.Spec:SetText(SpecText())
    self.Language:SetText(LanguageText())
    local scale = tonumber(ns.Char().scale) or 1
    self.Scale:Set(scale)
    self.ScaleLabel:SetText(L.OPT_SCALE:format(math.floor(scale * 100 + 0.5)))
    Sync(self)
  end
end

local OPTIONAL = { "BLASTED", "SITUATIONAL", "EXPLOSIVE", "SCROLL", "AMMO" }

local function CarriedItems()
  local L, char = ns.L, ns.Char()
  local items = {}
  for _, choice in ipairs({ { nil, L.OPT_CARRIED_NEVER }, { "raid", L.OPT_CARRIED_RAID }, { "always", L.OPT_CARRIED_ALWAYS } }) do
    items[#items + 1] = { text = choice[2], checked = char.onlyCarried == choice[1], onClick = function()
      char.onlyCarried = choice[1]
      Refresh()
      if options then options:Select("rows") end
    end }
  end
  return items
end

local function CarriedText()
  local mode = ns.Char().onlyCarried
  return ns.L[mode == "raid" and "OPT_CARRIED_RAID" or mode == "always" and "OPT_CARRIED_ALWAYS" or "OPT_CARRIED_NEVER"]
end

local function BuildRows(panel)
  local L = ns.L
  panel.checks = {}
  local carriedLabel = W.Text(panel, "GameFontHighlightSmall", L.OPT_CARRIED)
  carriedLabel:SetPoint("TOPLEFT", 8, -10)
  panel.Carried = W.MenuButton(panel, "", CarriedItems, 140, 200)
  panel.Carried:SetPoint("LEFT", carriedLabel, "RIGHT", 16, 0)

  local optionalHead = W.Text(panel, "GameFontNormal", L.OPT_OPTIONAL)
  optionalHead:SetPoint("TOPLEFT", carriedLabel, "BOTTOMLEFT", 0, -22)
  panel.optional = {}
  for i, key in ipairs(OPTIONAL) do
    local check = Check(panel, L["ROW_" .. key],
      function() return (ns.Char().optional or {})[key] end,
      function(on)
        local char = ns.Char()
        char.optional = char.optional or {}
        char.optional[key] = on or nil
      end)
    local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
    check:SetPoint("TOPLEFT", optionalHead, "BOTTOMLEFT", column * 240 - 4, -6 - line * 24)
    panel.checks[#panel.checks + 1] = check
    panel.optional[key] = check
  end

  panel.SpecHead = W.Text(panel, "GameFontNormal", "")
  panel.SpecHead:SetPoint("TOPLEFT", optionalHead, "BOTTOMLEFT", 0, -88)
  panel.rowChecks = {}

  function panel:Refresh()
    self.Carried:SetText(CarriedText())
    local specKey = ns.Events.CurrentSpec()
    local spec = specKey and ns.Data.SPECS[specKey]
    self.SpecHead:SetText(L.OPT_SHOWN_ROWS:format(specKey and L["SPEC_" .. specKey] or L.NO_SPEC))
    self.optional.AMMO:SetShown(spec ~= nil and spec.class == "HUNTER")
    self.optional.AMMO.Label:SetShown(spec ~= nil and spec.class == "HUNTER")
    local n = 0
    for _, row in ipairs(spec and spec.rows or {}) do
      if not row.optional then
        n = n + 1
        local check = self.rowChecks[n]
        if not check then
          check = Check(self, "", nil, function() end)
          local column, line = (n - 1) % 2, math.floor((n - 1) / 2)
          check:SetPoint("TOPLEFT", self.SpecHead, "BOTTOMLEFT", column * 240 - 4, -6 - line * 22)
          self.rowChecks[n] = check
          self.checks[#self.checks + 1] = check
        end
        local key = row.key
        check.Label:SetText(L["ROW_" .. key])
        check.get = function() return not (ns.Char().hidden or {})[key] end
        check:SetScript("OnClick", function(box)
          local char = ns.Char()
          char.hidden = char.hidden or {}
          char.hidden[key] = not box:GetChecked() or nil
          Refresh()
        end)
        check:Show()
        check.Label:Show()
      end
    end
    for i = n + 1, #self.rowChecks do
      self.rowChecks[i]:Hide()
      self.rowChecks[i].Label:Hide()
    end
    Sync(self)
  end
end

local function BuildFaq(panel)
  local text = W.Text(panel, "GameFontHighlight", ns.L.FAQ_TEXT)
  text:SetPoint("TOPLEFT", 8, -10)
  text:SetPoint("RIGHT", -8, 0)
  text:SetJustifyH("LEFT")
  text:SetSpacing(2)
  function panel:Refresh() end
end

local function Build()
  local L = ns.L
  options = ns.CreateFrame("Frame", "BuffyOptions", UIParent, "ButtonFrameTemplate")
  options:Hide()
  options.Checks = {}
  ns.Skin.Apply("Window", options)
  options:SetSize(WIDTH, HEIGHT)
  options:SetPoint("CENTER")
  options:SetFrameStrata("DIALOG")
  if options.SetToplevel then options:SetToplevel(true) end
  options:EnableMouse(true)
  options:SetMovable(true)
  options:SetClampedToScreen(true)
  options:RegisterForDrag("LeftButton")
  options:SetScript("OnDragStart", options.StartMoving)
  options:SetScript("OnDragStop", options.StopMovingOrSizing)
  local hidePortrait = rawget(_G, "ButtonFrameTemplate_HidePortrait")
  if hidePortrait then pcall(hidePortrait, options) end
  local hideBar = rawget(_G, "ButtonFrameTemplate_HideButtonBar")
  if hideBar then pcall(hideBar, options) end
  if options.Inset then options.Inset:Hide() end
  if options.SetTitle then options:SetTitle(L.OPTIONS_TITLE) elseif options.TitleText then options.TitleText:SetText(L.OPTIONS_TITLE) end
  local close = options.CloseButton or rawget(_G, "BuffyOptionsCloseButton")
  if type(close) == "table" and close.SetScript then
    ns.Skin.Apply("CloseButton", close)
    close:SetScript("OnClick", function() options:Hide() end)
  end
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BuffyOptions") end

  local body = ns.CreateFrame("Frame", nil, options)
  body:SetPoint("TOPLEFT", 14, -62)
  body:SetPoint("BOTTOMRIGHT", -12, 12)
  options.Panels = {}
  local tabs = {}
  for i, def in ipairs({ { "general", L.OPT_GENERAL, BuildGeneral }, { "rows", L.OPT_ROWS, BuildRows },
    { "faq", L.OPT_FAQ, BuildFaq } }) do
    local panel = ns.CreateFrame("Frame", nil, body)
    panel:SetAllPoints()
    panel:Hide()
    def[3](panel)
    options.Panels[def[1]] = panel
    tabs[i] = { value = def[1], text = def[2] }
  end
  -- the client's own top tabs; toggle buttons where the client lacks the template
  local select, deselect = rawget(_G, "PanelTemplates_SelectTab"), rawget(_G, "PanelTemplates_DeselectTab")
  local resize = rawget(_G, "PanelTemplates_TabResize")
  options.TopTabs = {}
  for i, def in ipairs(tabs) do
    local ok, tab = pcall(ns.CreateFrame, "Button", "BuffyOptionsTab" .. i, options, "PanelTopTabButtonTemplate")
    if not (ok and tab and select and deselect) then
      if ok and tab then tab:Hide() end
      options.TopTabs = nil
      break
    end
    tab:SetID(i)
    tab:SetText(def.text)
    tab.value = def.value
    tab:SetScript("OnClick", function(self) options:Select(self.value) end)
    if resize then pcall(resize, tab, 15, nil, 70) end
    if i == 1 then
      tab:SetPoint("BOTTOMLEFT", options, "TOPLEFT", 12, -54)
    else
      tab:SetPoint("BOTTOMLEFT", options.TopTabs[i - 1], "BOTTOMRIGHT", 4, 0)
    end
    options.TopTabs[i] = tab
  end
  if not rawget(options, "TopTabs") then
    options.Toggles = W.Segmented(options, tabs, function(value) options:Select(value) end)
    options.Toggles:SetPoint("TOPLEFT", 14, -32)
  end

  function options:Select(key)
    self.selected = key
    local toggles = rawget(self, "Toggles")
    if toggles then toggles:SetValue(key) end
    for _, tab in ipairs(rawget(self, "TopTabs") or {}) do
      pcall(tab.value == key and select or deselect, tab)
    end
    for name, panel in pairs(self.Panels) do
      panel:SetShown(name == key)
      if name == key then panel:Refresh() end
    end
  end
  options:HookScript("OnShow", function(self) self:Select(self.selected or "general") end)
end

function UI.ShowOptions(key)
  if not options then Build() end
  if key and options.Panels[key] then options.selected = key end
  options:Show()
  options:Select(options.selected or "general")
end

function UI.ToggleOptions()
  if options and options:IsShown() then options:Hide() else UI.ShowOptions() end
end

function UI.Options()
  return options
end
