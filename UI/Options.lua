-- Buffy's options: a window of its own like Guildy's (ButtonFrameTemplate, tabs on top): General (spec,
-- automatic showing, language, the player's own changes of the rows), Layout (where the board is, its size and
-- spacing), Rows (extra rows, rows of the spec, only what is carried) and FAQ. Everything is per character except language and the own
-- changes of the rows (per spec, for every character).
local _, ns = ...
local W = ns.Widgets
local UI = ns.UI

local WIDTH, HEIGHT = 520, 560
local options

-- false when off, nil when on: settings only keep what differs from the default ("not on and false or nil"
-- would always give nil)
local function OffOrNil(on)
  if on then return nil end
  return false
end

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
    ns.Events.Test(nil)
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
  local current = ns.Events.OwnSpec()
  return L.OPT_SPEC_AUTO:format(current and L["SPEC_" .. current] or L.NO_SPEC)
end

-- Test mode: the board as any class and spec sees it, until it is ended or the interface reloads. nil ends it.
function UI.TestSpec(key)
  local L = ns.L
  if ns.Try(rawget(_G, "InCombatLockdown")) == true then
    ns.Print(L.NOT_IN_COMBAT)
    return
  end
  local was = ns.Events.TestSpec()
  ns.Events.Test(key)
  if key then
    ns.Events.Show("manual")
    ns.Print(L.TEST_ON:format(L["SPEC_" .. key]))
  elseif was then
    ns.Print(L.TEST_OFF)
  end
  if options and options:IsShown() then options:Select(options.selected) end
end

-- The test menu: off, then every spec of every class in its class colour
function UI.TestItems()
  local L, test = ns.L, ns.Events.TestSpec()
  local items = { { text = L.TEST_NONE, checked = test == nil, onClick = function() UI.TestSpec(nil) end } }
  for _, key in ipairs(ns.Spec.All()) do
    local color = (rawget(_G, "RAID_CLASS_COLORS") or {})[ns.Data.SPECS[key].class]
    items[#items + 1] = { text = L["SPEC_" .. key], checked = test == key,
      color = color and { color.r, color.g, color.b } or nil, onClick = function() UI.TestSpec(key) end }
  end
  return items
end

local function LanguageItems()
  local L, account = ns.L, ns.Account()
  local client = ns.Locale.Resolve(nil, ns.Try(rawget(_G, "GetLocale")))
  local function Choose(code)
    account.language = code
    local wanted = ns.Locale.Resolve(code, ns.Try(rawget(_G, "GetLocale")))
    if wanted ~= ns.Locale.current then
      ns.Locale.Use(wanted)
      options:Localize()
      -- Other windows and bindings may still need a user-initiated reload.
      ns.Print(ns.L.OPT_LANGUAGE_RELOAD)
      Refresh()
    end
    if options then options:Select("general") end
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

-- (Game/Events.lua knows which are on by default)
local function Auto(key)
  return function() return ns.Events.Auto(key) end,
    function(on)
      local char = ns.Char()
      char.auto = char.auto or {}
      if ns.Events.AUTO_OFF[key] then char.auto[key] = on and true or nil else char.auto[key] = OffOrNil(on) end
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
  local name = W.Text(about, "GameFontNormalLarge", "BuffY")
  name:SetPoint("TOPLEFT", icon.Border, "TOPRIGHT", 12, -2)
  local getMeta = (rawget(_G, "C_AddOns") or {}).GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
  local version = getMeta and ns.Try(getMeta, ns.ADDON, "Version") or "dev"
  local by = W.Text(about, "GameFontHighlightSmall")
  by:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)

  local specLabel = W.Text(panel, "GameFontHighlightSmall")
  specLabel:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 8, -22)
  panel.Spec = W.MenuButton(panel, "", UI.SpecItems, 230, 300)
  panel.Spec:SetPoint("LEFT", specLabel, "RIGHT", 70, 0)
  panel.Test = W.MenuButton(panel, "", UI.TestItems, 90, 130)
  panel.Test:SetPoint("LEFT", panel.Spec, "RIGHT", 8, 0)

  local languageLabel = W.Text(panel, "GameFontHighlightSmall")
  languageLabel:SetPoint("TOPLEFT", specLabel, "BOTTOMLEFT", 0, -24)
  panel.Language = W.MenuButton(panel, "", LanguageItems, 230, 300)
  panel.Language:SetPoint("LEFT", panel.Spec, "LEFT", 0, 0)
  panel.Language:SetPoint("TOP", languageLabel, "TOP", 0, 6)

  local last = languageLabel
  for i, def in ipairs({
    { "OPT_AUTO_RAID", Auto("raid") }, { "OPT_READY_STRIP", Auto("readyStrip") }, { "OPT_AUTO_READY", Auto("readyCheck") }, { "OPT_AUTO_CHECK", Auto("raidCheck") }, { "OPT_AUTO_PULL", Auto("closeOnPull") },
    { "OPT_ASK_FIRST", function() return ns.Char().askFirstUse ~= false end,
      function(on) ns.Char().askFirstUse = OffOrNil(on); Refresh() end },
  }) do
    local check = Check(panel, "", def[2], def[3])
    check.labelKey = def[1]
    check:SetPoint("TOPLEFT", last, "BOTTOMLEFT", i == 1 and -4 or 0, i == 1 and -18 or -2)
    panel.checks[#panel.checks + 1] = check
    last = check
  end

  panel.Reset = W.Button(panel, "", function() UI.ResetAllCustom() end, 160)
  panel.Reset:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -18)
  panel.Raid = W.Button(panel, "", function() ns.RaidCheck.Toggle() end, 130)
  panel.Raid:SetPoint("LEFT", panel.Reset, "RIGHT", 8, 0)

  function panel:Localize()
    by:SetText(L.OPT_ABOUT:format(tostring(version), "Conoar"))
    specLabel:SetText(L.OPT_SPEC)
    languageLabel:SetText(L.OPT_LANGUAGE)
    self.Test:SetText(L.OPT_TEST)
    self.Reset:SetText(L.OPT_RESET_CUSTOM)
    self.Raid:SetText(L.OPT_RAID)
    for _, check in ipairs(self.checks) do check.Label:SetText(L[check.labelKey]) end
    W.Tooltip(self.Spec, L.OPT_SPEC, L.OPT_SPEC_TIP)
    W.Tooltip(self.Test, L.OPT_TEST, L.OPT_TEST_TIP)
    W.Tooltip(self.Language, L.OPT_LANGUAGE, L.OPT_LANGUAGE_TIP)
    W.Tooltip(self.Reset, L.OPT_RESET_CUSTOM, L.OPT_RESET_CUSTOM_TIP)
  end

  function panel:Refresh()
    self.Spec:SetText(SpecText())
    self.Language:SetText(LanguageText())
    Sync(self)
  end
end

local OPTIONAL = { "BLASTED", "SITUATIONAL", "EXPLOSIVE", "SCROLL", "REPAIRBOT" }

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
  local carriedLabel = W.Text(panel, "GameFontHighlightSmall")
  carriedLabel:SetPoint("TOPLEFT", 8, -10)
  panel.Carried = W.MenuButton(panel, "", CarriedItems, 140, 200)
  panel.Carried:SetPoint("LEFT", carriedLabel, "RIGHT", 16, 0)

  local optionalHead = W.Text(panel, "GameFontNormal")
  optionalHead:SetPoint("TOPLEFT", carriedLabel, "BOTTOMLEFT", 0, -22)
  panel.optional = {}
  for i, key in ipairs(OPTIONAL) do
    local check = Check(panel, "",
      function() return ns.Board.OptionalOn(key, ns.Char().optional, ns.State.Engineer()) end,
      function(on)
        local char = ns.Char()
        char.optional = char.optional or {}
        -- (off is kept only where on is the default for engineers)
        if not on and not ns.Data.ENGINEER_ROWS[key] then on = nil end
        char.optional[key] = on
      end)
    local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
    check:SetPoint("TOPLEFT", optionalHead, "BOTTOMLEFT", column * 240 - 4, -6 - line * 24)
    panel.checks[#panel.checks + 1] = check
    panel.optional[key] = check
  end

  panel.SpecHead = W.Text(panel, "GameFontNormal", "")
  panel.SpecHead:SetPoint("TOPLEFT", optionalHead, "BOTTOMLEFT", 0, -88)
  panel.rowChecks = {}

  function panel:Localize()
    carriedLabel:SetText(L.OPT_CARRIED)
    optionalHead:SetText(L.OPT_OPTIONAL)
    for key, check in pairs(self.optional) do check.Label:SetText(L["ROW_" .. key]) end
  end

  function panel:Refresh()
    self.Carried:SetText(CarriedText())
    local specKey = ns.Events.CurrentSpec()
    local spec = specKey and ns.Data.SPECS[specKey]
    local engineer = ns.State.Engineer()
    self.optional.REPAIRBOT:SetShown(engineer)
    self.optional.REPAIRBOT.Label:SetShown(engineer)
    self.SpecHead:SetText(L.OPT_SHOWN_ROWS:format(specKey and L["SPEC_" .. specKey] or L.NO_SPEC))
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

-- Layout tab: a card with a picture per layout (UI/Preview.lua), a click uses it; below, size and spacing for all of
-- them, then what only the free window has
local CARD_H, PREVIEW_H = 206, 130 -- (up to three lines of text above the picture)
local LAYOUTS = { "docked", "free", "column" }

local function BuildLayout(panel)
  local L = ns.L
  panel.checks, panel.cards = {}, {}
  local cardW = math.floor((WIDTH - 26 - 2 * 8) / 3)
  for i, key in ipairs(LAYOUTS) do
    local card = ns.CreateFrame("Button", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    card.key = key
    card:SetSize(cardW, CARD_H)
    card:SetPoint("TOPLEFT", (i - 1) * (cardW + 8), 0)
    if card.SetBackdrop then
      card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      card:SetBackdropColor(0.08, 0.07, 0.05, 0.95)
    end
    card.mark = card:CreateTexture(nil, "OVERLAY")
    card.mark:SetSize(16, 16)
    card.mark:SetPoint("TOPRIGHT", -8, -8)
    card.mark:SetTexture(W.ICON_YES)
    card.title = W.Text(card, "GameFontNormal")
    card.title:SetPoint("TOPLEFT", 10, -9)
    card.text = W.Text(card, "GameFontHighlightSmall")
    card.text:SetPoint("TOPLEFT", 10, -28)
    card.text:SetWidth(cardW - 20)
    card.box = ns.CreateFrame("Frame", nil, card)
    card.box:SetPoint("BOTTOM", 0, 6)
    card.box:SetSize(cardW - 12, PREVIEW_H)
    card.preview = ns.Preview.Create(card.box)
    card:SetScript("OnClick", function(self)
      UI.SetLayoutKey(self.key)
      panel:Refresh()
    end)
    panel.cards[i] = card
  end
  local function DrawCards()
    for _, card in ipairs(panel.cards) do ns.Preview.Draw(card.preview, card.key) end
  end

  -- the board's size and the room around its icons
  local lookHead = W.Text(panel, "GameFontNormal")
  lookHead:SetPoint("TOPLEFT", 8, -(CARD_H + 14))
  panel.SizeLabel = W.Text(panel, "GameFontHighlightSmall", "")
  panel.SizeLabel:SetPoint("TOPLEFT", lookHead, "BOTTOMLEFT", 0, -12)
  panel.SizeLabel:SetWidth(130)
  panel.Size = W.Slider(panel, 200, UI.MIN_SCALE, UI.MAX_SCALE, 0.05, function(value)
    value = math.floor(value * 100 + 0.5) / 100 -- (the slider's steps add up to 1.2000000000000002)
    ns.Char().scale = value
    panel.SizeLabel:SetText(L.OPT_SIZE:format(math.floor(value * 100 + 0.5)))
    UI.SetLook()
    DrawCards()
  end)
  panel.Size:SetPoint("LEFT", panel.SizeLabel, "RIGHT", 10, 0)
  -- the spacing: horizontal between the icons, vertical between the rows
  local last = panel.SizeLabel
  for _, key in ipairs({ "X", "Y" }) do
    local label = W.Text(panel, "GameFontHighlightSmall", "")
    label:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -16)
    label:SetWidth(130)
    local slider = W.Slider(panel, 200, 0, ns.Layout.SPACING_MAX, 1, function(value)
      ns.Char()["spacing" .. key] = value
      label:SetText(L["OPT_SPACING_" .. key]:format(value))
      UI.SetLook()
      DrawCards()
    end)
    slider:SetPoint("LEFT", label, "RIGHT", 10, 0)
    panel["Spacing" .. key], panel["Spacing" .. key .. "Label"] = slider, label
    last = label
  end

  -- the free window only
  panel.FreeHead = W.Text(panel, "GameFontNormal")
  panel.FreeHead:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -18)
  panel.Lock = Check(panel, "", function() return ns.Char().freeLocked == true end,
    function(on) ns.Char().freeLocked = on or nil end)
  panel.Lock:SetPoint("TOPLEFT", panel.FreeHead, "BOTTOMLEFT", -4, -4)
  panel.Minimap = Check(panel, "", function() return not ns.Minimap.Hidden() end,
    function(on) ns.Minimap.SetShown(on) end)
  panel.Minimap:SetPoint("TOPLEFT", panel.Lock, "BOTTOMLEFT", 0, -2)
  panel.checks = { panel.Lock, panel.Minimap }
  panel.ResetPlace = W.Button(panel, "", function() UI.ResetPosition() end, 160)
  panel.ResetPlace:SetPoint("LEFT", panel.Lock, "LEFT", 250, 0)

  function panel:Localize()
    for _, card in ipairs(self.cards) do
      card.title:SetText(L["LAYOUT_" .. card.key])
      card.text:SetText(L["LAYOUT_TEXT_" .. card.key])
    end
    lookHead:SetText(L.OPT_LOOK)
    self.FreeHead:SetText(L.OPT_FREE)
    self.Lock.Label:SetText(L.OPT_LOCK)
    self.Minimap.Label:SetText(L.OPT_MINIMAP)
    self.ResetPlace:SetText(L.OPT_RESET_PLACE)
    W.Tooltip(self.Size, L.OPT_SIZE_TITLE, L.OPT_SIZE_TIP)
    for _, key in ipairs({ "X", "Y" }) do
      local name = "OPT_SPACING_" .. key
      W.Tooltip(self["Spacing" .. key], (L[name]:gsub(":.*$", "")), L[name .. "_TIP"])
    end
  end

  function panel:Refresh()
    local current = UI.LayoutKey()
    for _, card in ipairs(self.cards) do
      local on = card.key == current
      if card.SetBackdropBorderColor then card:SetBackdropBorderColor(on and 1 or 0.35, on and 0.82 or 0.35, on and 0 or 0.35, 1) end
      card.mark:SetShown(on)
    end
    DrawCards()
    local scale = UI.Scale()
    local spacing = {}
    spacing.X, spacing.Y = UI.Spacing()
    self.Size:Set(scale)
    self.SizeLabel:SetText(ns.L.OPT_SIZE:format(math.floor(scale * 100 + 0.5)))
    for _, key in ipairs({ "X", "Y" }) do
      self["Spacing" .. key]:Set(spacing[key])
      self["Spacing" .. key .. "Label"]:SetText(L["OPT_SPACING_" .. key]:format(spacing[key]))
    end
    local free = current ~= "docked"
    for _, region in ipairs({ self.FreeHead, self.Lock, self.Lock.Label, self.Minimap, self.Minimap.Label, self.ResetPlace }) do
      region:SetShown(free)
    end
    Sync(self)
  end
end

local function BuildFaq(panel)
  local text = W.Text(panel, "GameFontHighlight")
  text:SetPoint("TOPLEFT", 8, -10)
  text:SetPoint("RIGHT", -8, 0)
  text:SetJustifyH("LEFT")
  text:SetSpacing(2)
  function panel:Localize() text:SetText(ns.L.FAQ_TEXT) end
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
  for i, def in ipairs({ { "general", "OPT_GENERAL", BuildGeneral }, { "layout", "OPT_LAYOUT", BuildLayout },
    { "rows", "OPT_ROWS", BuildRows },
    { "faq", "OPT_FAQ", BuildFaq } }) do
    local panel = ns.CreateFrame("Frame", nil, body)
    panel:SetAllPoints()
    panel:Hide()
    def[3](panel)
    options.Panels[def[1]] = panel
    tabs[i] = { value = def[1], key = def[2], text = L[def[2]] }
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
    tab.value = def.value
    tab:SetScript("OnClick", function(self) options:Select(self.value) end)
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

  -- Keep the same frames, scripts and selections when the language changes.
  function options:Localize()
    if self.SetTitle then self:SetTitle(L.OPTIONS_TITLE) elseif self.TitleText then self.TitleText:SetText(L.OPTIONS_TITLE) end
    local top = rawget(self, "TopTabs")
    for i, def in ipairs(tabs) do
      if top then
        top[i]:SetText(L[def.key])
        if resize then pcall(resize, top[i], 15, nil, 70) end
      else
        self.Toggles:SetLabel(def.value, L[def.key])
      end
      self.Panels[def.value]:Localize()
    end
  end
  options:Localize()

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

-- Forgets the order, hidden and added items of every spec (after a question)
function UI.ResetAllCustom()
  local function Reset()
    ns.Account().custom = nil
    Refresh()
    ns.Print(ns.L.OPT_RESET_CUSTOM_DONE)
  end
  local popups = rawget(_G, "StaticPopupDialogs")
  local show = rawget(_G, "StaticPopup_Show")
  if type(popups) == "table" and show then
    popups.BUFFY_RESET_CUSTOM = popups.BUFFY_RESET_CUSTOM or {
      button1 = rawget(_G, "YES") or "Yes", button2 = rawget(_G, "NO") or "No",
      timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    popups.BUFFY_RESET_CUSTOM.text = ns.L.OPT_RESET_CUSTOM_ASK
    popups.BUFFY_RESET_CUSTOM.OnAccept = Reset
    show("BUFFY_RESET_CUSTOM")
  else
    Reset()
  end
end

-- The tab on show once more (the layout was changed on the board itself)
function UI.RefreshOptions()
  if options and options:IsShown() then options:Select(options.selected) end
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
