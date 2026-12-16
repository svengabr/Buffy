-- Buffy's options: a window of its own like Guildy's (ButtonFrameTemplate, tabs on top): General (spec,
-- automatic showing, minimap button, language, size, position), Rows (extra rows, rows of the spec, only
-- what is carried) and FAQ. Everything is per character except language and minimap button.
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
      -- the options' texts are written once, so the interface has to load anew; Forever blocks that from an addon's
      -- code, even from a click: the player types it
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

local function Auto(key)
  return function() local auto = ns.Char().auto return not (type(auto) == "table" and auto[key] == false) end,
    function(on)
      local char = ns.Char()
      char.auto = char.auto or {}
      char.auto[key] = OffOrNil(on)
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
  local by = W.Text(about, "GameFontHighlightSmall", L.OPT_ABOUT:format(tostring(version), "Conoar"))
  by:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)

  local specLabel = W.Text(panel, "GameFontHighlightSmall", L.OPT_SPEC)
  specLabel:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 8, -22)
  panel.Spec = W.MenuButton(panel, "", UI.SpecItems, 230, 300)
  panel.Spec:SetPoint("LEFT", specLabel, "RIGHT", 70, 0)
  W.Tooltip(panel.Spec, L.OPT_SPEC, L.OPT_SPEC_TIP)
  panel.Test = W.MenuButton(panel, L.OPT_TEST, UI.TestItems, 90, 130)
  panel.Test:SetPoint("LEFT", panel.Spec, "RIGHT", 8, 0)
  W.Tooltip(panel.Test, L.OPT_TEST, L.OPT_TEST_TIP)

  local languageLabel = W.Text(panel, "GameFontHighlightSmall", L.OPT_LANGUAGE)
  languageLabel:SetPoint("TOPLEFT", specLabel, "BOTTOMLEFT", 0, -24)
  panel.Language = W.MenuButton(panel, "", LanguageItems, 230, 300)
  panel.Language:SetPoint("LEFT", panel.Spec, "LEFT", 0, 0)
  panel.Language:SetPoint("TOP", languageLabel, "TOP", 0, 6)
  W.Tooltip(panel.Language, L.OPT_LANGUAGE, L.OPT_LANGUAGE_TIP)

  local last = languageLabel
  for i, def in ipairs({
    { L.OPT_AUTO_RAID, Auto("raid") }, { L.OPT_AUTO_READY, Auto("readyCheck") }, { L.OPT_AUTO_CHECK, Auto("raidCheck") }, { L.OPT_AUTO_PULL, Auto("closeOnPull") },
    { L.OPT_LOCK, function() return ns.Char().locked end, function(on) ns.Char().locked = on or nil end },
    { L.OPT_MINIMAP, function() return not (ns.Account().minimap or {}).hide end,
      function(on) if ns.Minimap then ns.Minimap.SetShown(on) end end },
  }) do
    local check = Check(panel, def[1], def[2], def[3])
    check:SetPoint("TOPLEFT", last, "BOTTOMLEFT", i == 1 and -4 or 0, i == 1 and -18 or -2)
    panel.checks[#panel.checks + 1] = check
    last = check
  end

  panel.Reset = W.Button(panel, L.OPT_RESET, function() UI.ResetPosition() end, 160)
  panel.Reset:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -18)
  panel.Raid = W.Button(panel, L.OPT_RAID, function() ns.RaidCheck.Toggle() end, 130)
  panel.Raid:SetPoint("LEFT", panel.Reset, "RIGHT", 8, 0)

  function panel:Refresh()
    self.Spec:SetText(SpecText())
    self.Language:SetText(LanguageText())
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

-- Layout tab (like Cooldowny's): a card with a preview per layout, a click uses it; below, what applies to
-- every layout (size, background, border) and the settings of the layout in use (icon size, names, time)
local CARD_H, PREVIEW_H = 196, 118 -- (the card text takes up to three lines above the preview)
local SAMPLE_TIMES = { "57m", "46m", "", "38m", "", "21m" }
local SAMPLE_STATUS = { "active", "active", "ready", "active", "missing", "active" }
local MARKS = { active = W.ICON_YES, ready = W.ICON_WAIT, missing = W.ICON_NO }

-- Up to six rows of the current spec with their picks, for the previews
local function SampleRows()
  local spec = ns.Data.SPECS[ns.Events.CurrentSpec() or ""] or ns.Data.SPECS.WARRIOR_FURY
  local rows = {}
  for _, row in ipairs(spec.rows) do
    if not row.optional and #rows < 6 then
      local ids = {}
      for _, id in ipairs(row.picks) do
        if #ids < 3 and not ns.Data.ITEMS[id].later then ids[#ids + 1] = id end
      end
      rows[#rows + 1] = ids
    end
  end
  return rows
end

-- Draws a layout into a card's box with plain textures (no secure buttons), scaled to fit
local function DrawPreview(card)
  local p = card.preview
  local layoutKey = card.layout
  local small = layoutKey ~= "full"
  local rows = SampleRows()
  local counts = {}
  for i, ids in ipairs(rows) do counts[i] = { count = small and 1 or #ids } end
  local opts = UI.LayoutOpts(layoutKey)
  local g = ns.Layout.Compute(layoutKey, counts, { iconSize = opts.iconSize, labels = opts.labels, time = opts.time })
  local boxW, boxH = card.box:GetWidth() - 8, PREVIEW_H - 8
  local scale = math.min(boxW / g.width, boxH / g.height, 1)
  p.canvas:SetScale(scale)
  p.canvas:SetSize(g.width, g.height)
  p.canvas:ClearAllPoints()
  p.canvas:SetPoint("TOP", card.box, "TOP", 0, -4 / scale)
  local char = ns.Char()
  p.ground:SetColorTexture(0.06, 0.051, 0.036, math.max(0, math.min(100, tonumber(char.bgAlpha) or 95)) / 100)
  local nIcon, nMark, nText = 0, 0, 0
  local function Take(list, make)
    local item = list.free[#list.free]
    if item then list.free[#list.free] = nil else item = make() end
    list.used[#list.used + 1] = item
    item:Show()
    return item
  end
  for _, kind in ipairs({ "iconPool", "markPool", "textPool" }) do
    for _, item in ipairs(p[kind].used) do item:Hide() table.insert(p[kind].free, item) end
    p[kind].used = {}
  end
  p.icons = {}
  for i, ids in ipairs(rows) do
    local place = g.rows[i]
    local mark = Take(p.markPool, function() return p.canvas:CreateTexture(nil, "OVERLAY") end)
    mark:SetTexture(MARKS[SAMPLE_STATUS[i]])
    mark:SetSize(place.status.size, place.status.size)
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", p.canvas, "TOPLEFT", place.status.x, -place.status.y)
    nMark = nMark + 1
    for j, spot in ipairs(place.cells) do
      local tex = Take(p.iconPool, function() return p.canvas:CreateTexture(nil, "ARTWORK") end)
      tex:SetTexture(ns.Try(C_Item and C_Item.GetItemIconByID, ids[j] or ids[1]) or "Interface\\Icons\\INV_Misc_QuestionMark")
      tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      tex:SetSize(g.iconSize, g.iconSize)
      tex:ClearAllPoints()
      tex:SetPoint("TOPLEFT", p.canvas, "TOPLEFT", spot.x, -spot.y)
      p.icons[#p.icons + 1] = tex
      nIcon = nIcon + 1
    end
    if place.time and SAMPLE_TIMES[i] ~= "" then
      local text = Take(p.textPool, function() return W.Text(p.canvas, "GameFontHighlightSmall", "") end)
      text:SetText(SAMPLE_TIMES[i])
      text:SetSize(place.time.w, place.time.h)
      text:SetJustifyH(place.time.align)
      text:ClearAllPoints()
      text:SetPoint("TOPLEFT", p.canvas, "TOPLEFT", place.time.x, -place.time.y)
      nText = nText + 1
    end
  end
  return nIcon, nMark, nText
end

local function BuildLayout(panel)
  local L = ns.L
  panel.checks, panel.cards = {}, {}
  local cardW = math.floor((WIDTH - 26 - 2 * 8) / 3)
  for i, key in ipairs(ns.Layout.LIST) do
    local card = ns.CreateFrame("Button", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    card.layout = key
    card:SetSize(cardW, CARD_H)
    card:SetPoint("TOPLEFT", (i - 1) * (cardW + 8), 0)
    if card.SetBackdrop then
      card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      card:SetBackdropColor(0.08, 0.07, 0.05, 0.95)
    end
    card.mark = card:CreateTexture(nil, "OVERLAY")
    card.mark:SetSize(16, 16)
    card.mark:SetPoint("TOPLEFT", 8, -8)
    card.mark:SetTexture(W.ICON_YES)
    card.title = W.Text(card, "GameFontNormal", L["LAYOUT_" .. key])
    card.title:SetPoint("TOPLEFT", 28, -9)
    card.text = W.Text(card, "GameFontHighlightSmall", L["LAYOUT_TEXT_" .. key])
    card.text:SetPoint("TOPLEFT", 10, -30)
    card.text:SetWidth(cardW - 20)
    card.text:SetJustifyH("LEFT")
    card.box = ns.CreateFrame("Frame", nil, card)
    card.box:SetPoint("BOTTOMLEFT", 6, 6)
    card.box:SetPoint("BOTTOMRIGHT", -6, 6)
    card.box:SetHeight(PREVIEW_H)
    card.box:SetWidth(cardW - 12)
    local canvas = ns.CreateFrame("Frame", nil, card.box)
    local ground = canvas:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints(canvas)
    card.preview = { canvas = canvas, ground = ground, icons = {},
      iconPool = { free = {}, used = {} }, markPool = { free = {}, used = {} }, textPool = { free = {}, used = {} } }
    card:SetScript("OnClick", function(self)
      UI.SetLayout(self.layout)
      panel:Refresh()
    end)
    panel.cards[i] = card
  end

  local function Rerender()
    Refresh()
    for _, card in ipairs(panel.cards) do DrawPreview(card) end
  end

  -- every layout
  local allHead = W.Text(panel, "GameFontNormal", L.OPT_ALL_LAYOUTS)
  allHead:SetPoint("TOPLEFT", 8, -(CARD_H + 16))
  panel.ScaleLabel = W.Text(panel, "GameFontHighlightSmall", "")
  panel.ScaleLabel:SetPoint("TOPLEFT", allHead, "BOTTOMLEFT", 0, -14)
  panel.ScaleLabel:SetWidth(150)
  panel.ScaleLabel:SetJustifyH("LEFT")
  panel.Scale = W.Slider(panel, 200, 0.6, 1.6, 0.05, function(value)
    value = math.floor(value * 100 + 0.5) / 100 -- (the slider's steps add up to 1.2000000000000002)
    ns.Char().scale = value
    panel.ScaleLabel:SetText(L.OPT_SCALE:format(math.floor(value * 100 + 0.5)))
    UI.SetScale(value)
  end)
  panel.Scale:SetPoint("LEFT", panel.ScaleLabel, "RIGHT", 10, 0)
  panel.OpacityLabel = W.Text(panel, "GameFontHighlightSmall", "")
  panel.OpacityLabel:SetPoint("TOPLEFT", panel.ScaleLabel, "BOTTOMLEFT", 0, -16)
  panel.OpacityLabel:SetWidth(150)
  panel.OpacityLabel:SetJustifyH("LEFT")
  panel.Opacity = W.Slider(panel, 200, 0, 100, 5, function(value)
    ns.Char().bgAlpha = value
    panel.OpacityLabel:SetText(L.OPT_OPACITY:format(value))
    UI.ApplyLook()
    for _, card in ipairs(panel.cards) do DrawPreview(card) end
  end)
  panel.Opacity:SetPoint("LEFT", panel.OpacityLabel, "RIGHT", 10, 0)
  panel.Border = Check(panel, L.OPT_BORDER, function() return ns.Char().border ~= false end,
    function(on)
      ns.Char().border = OffOrNil(on)
      UI.ApplyLook()
    end)
  panel.Border:SetPoint("TOPLEFT", panel.OpacityLabel, "BOTTOMLEFT", -4, -10)
  panel.checks[#panel.checks + 1] = panel.Border

  -- the layout in use
  panel.OwnHead = W.Text(panel, "GameFontNormal", "")
  panel.OwnHead:SetPoint("TOPLEFT", panel.Border, "BOTTOMLEFT", 4, -14)
  panel.IconLabel = W.Text(panel, "GameFontHighlightSmall", "")
  panel.IconLabel:SetPoint("TOPLEFT", panel.OwnHead, "BOTTOMLEFT", 0, -14)
  panel.IconLabel:SetWidth(150)
  panel.IconLabel:SetJustifyH("LEFT")
  panel.IconSize = W.Slider(panel, 200, ns.Layout.MIN_ICON, ns.Layout.MAX_ICON, 1, function(value)
    UI.LayoutOpts(UI.CurrentLayout(), true).iconSize = value
    panel.IconLabel:SetText(L.OPT_ICON_SIZE:format(value))
    Rerender()
  end)
  panel.IconSize:SetPoint("LEFT", panel.IconLabel, "RIGHT", 10, 0)
  panel.Labels = Check(panel, L.OPT_LABELS, function() return UI.LayoutOpts("full").labels ~= false end,
    function(on) UI.LayoutOpts("full", true).labels = OffOrNil(on) end)
  panel.Labels:SetPoint("TOPLEFT", panel.IconLabel, "BOTTOMLEFT", -4, -10)
  panel.Time = Check(panel, L.OPT_TIME, function() return UI.LayoutOpts(UI.CurrentLayout()).time ~= false end,
    function(on) UI.LayoutOpts(UI.CurrentLayout(), true).time = OffOrNil(on) end)
  panel.Time:SetPoint("TOPLEFT", panel.IconLabel, "BOTTOMLEFT", -4, -10)
  for _, check in ipairs({ panel.Labels, panel.Time }) do
    panel.checks[#panel.checks + 1] = check
    check:HookScript("OnClick", function() for _, card in ipairs(panel.cards) do DrawPreview(card) end end)
  end

  function panel:Refresh()
    local char, current = ns.Char(), UI.CurrentLayout()
    for _, card in ipairs(self.cards) do
      local on = card.layout == current
      if card.SetBackdropBorderColor then card:SetBackdropBorderColor(on and 1 or 0.35, on and 0.82 or 0.35, on and 0 or 0.35, 1) end
      card.mark:SetShown(on)
      DrawPreview(card)
    end
    local scale = tonumber(char.scale) or 1
    self.Scale:Set(scale)
    self.ScaleLabel:SetText(L.OPT_SCALE:format(math.floor(scale * 100 + 0.5)))
    local alpha = tonumber(char.bgAlpha) or 95
    self.Opacity:Set(alpha)
    self.OpacityLabel:SetText(L.OPT_OPACITY:format(alpha))
    self.OwnHead:SetText(L.OPT_LAYOUT_OWN:format(L["LAYOUT_" .. current]))
    local size = UI.LayoutOpts(current).iconSize or ns.Layout.DEFAULT_ICON[current]
    self.IconSize:Set(size)
    self.IconLabel:SetText(L.OPT_ICON_SIZE:format(size))
    self.Labels:SetShown(current == "full")
    self.Labels.Label:SetShown(current == "full")
    self.Time:SetShown(current ~= "full")
    self.Time.Label:SetShown(current ~= "full")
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
  for i, def in ipairs({ { "general", L.OPT_GENERAL, BuildGeneral }, { "layout", L.OPT_LAYOUT, BuildLayout },
    { "rows", L.OPT_ROWS, BuildRows },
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
