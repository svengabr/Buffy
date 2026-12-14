-- Small UI toolkit from Guildy (same author; shared with Raidy and KeepOrSell): dark boxes with a gold
-- border, Blizzard atlases with a plain fallback, buttons, tooltips, a lightweight dropdown menu, a
-- segmented control and a slider. Only what Buffy uses is here.
local _, ns = ...

local W = {}
ns.Widgets = W

W.LOGO = "Interface\\Icons\\INV_Potion_97"
-- Morpheus has no Cyrillic glyphs; the client's quest title font is Morpheus in western clients and the
-- matching Cyrillic face in ruRU, so take it from there.
W.HEADER_FONT = (QuestTitleFont and QuestTitleFont.GetFont and QuestTitleFont:GetFont()) or "Fonts\\MORPHEUS.TTF"
W.GOLD = { 0.79, 0.64, 0.29 }
W.PARCHMENT = { 0.95, 0.89, 0.71 }
W.ICON_YES = "Interface\\RaidFrame\\ReadyCheck-Ready"
W.ICON_NO = "Interface\\RaidFrame\\ReadyCheck-NotReady"
W.ICON_WAIT = "Interface\\RaidFrame\\ReadyCheck-Waiting"

local BACKDROP = {
  bgFile = "Interface\\Buttons\\WHITE8x8",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}


-- Dark box with a gold-tinted border, like the panels of the quest log
function W.Box(parent, shade, border)
  local box = ns.CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  shade, border = shade or 0.08, border or 0.7
  if box.SetBackdrop then
    box:SetBackdrop(BACKDROP)
    box:SetBackdropColor(shade, shade * 0.85, shade * 0.6, 0.95)
    box:SetBackdropBorderColor(W.GOLD[1] * border, W.GOLD[2] * border, W.GOLD[3] * border)
  end
  -- (EllesmereUI's flat panel instead, painted before anything is drawn into the box: it fades the
  -- textures the box holds when it is painted)
  return ns.Skin.Apply("Panel", box)
end


function W.SetAtlasOr(texture, atlas, r, g, b)
  if C_Texture and C_Texture.GetAtlasExists and C_Texture.GetAtlasExists(atlas) then
    texture:SetAtlas(atlas)
  else
    texture:SetColorTexture(r, g, b, 0.8)
  end
end


-- Whether a texture file ships with the client; unknown (no GetFileIDFromPath) counts as yes
function W.TextureExists(path)
  local lookup = rawget(_G, "GetFileIDFromPath")
  if not lookup then return true end
  local ok, id = pcall(lookup, path)
  return ok and id ~= nil
end


-- Heading in the quest book font with an ornamental divider below
function W.Heading(parent, text, size, width)
  local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  label:SetFont(W.HEADER_FONT, size or 16, "")
  label:SetTextColor(unpack(W.PARCHMENT))
  label:SetText(text)
  local divider = parent:CreateTexture(nil, "ARTWORK")
  W.SetAtlasOr(divider, "Campaign-QuestLog-LoreDivider", unpack(W.GOLD))
  divider:SetSize(width or 300, (size or 16) > 16 and 10 or 6)
  divider:SetPoint("TOP", label, "BOTTOM", 0, -2)
  label.Divider = divider
  return label
end


function W.Text(parent, template, text)
  local label = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
  label:SetJustifyH("LEFT")
  if text then label:SetText(text) end
  return label
end


-- Sets full on a one-line label, or short where the label has no room for full
function W.Shorten(label, full, short)
  label:SetText(full)
  if label.IsTruncated and label:IsTruncated() then label:SetText(short) end
end

local measure
function W.FitWidth(font, texts, min, pad)
  if not measure then
    measure = UIParent:CreateFontString(nil, "ARTWORK")
    measure:Hide()
  end
  local object = type(font) == "string" and rawget(_G, font) or font
  if object then measure:SetFontObject(object) end
  local width = 0
  for _, text in ipairs(texts) do
    measure:SetText(text)
    width = math.max(width, measure:GetStringWidth() or 0)
  end
  return math.max(min or 0, math.ceil(width) + (pad or 0))
end


-- opts: {small = true (small font, for buttons in list rows), fit = {texts}: the button is as wide as
-- the longest of them from the start, so it keeps its width when its text changes between them,
-- pad = room in px around the text (default 24, small 20)}
function W.Button(parent, text, onClick, width, opts)
  opts = opts or {}
  local button = ns.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  local pad = opts.pad or (opts.small and 20 or 24)
  if opts.small then
    for setter, font in pairs({
      SetNormalFontObject = "GameFontNormalSmall", SetHighlightFontObject = "GameFontHighlightSmall",
      SetDisabledFontObject = "GameFontDisableSmall",
    }) do
      local object = rawget(_G, font)
      if object and button[setter] then button[setter](button, object) end
    end
  end
  local base = width or 120
  if opts.fit then base = W.FitWidth(opts.small and "GameFontNormalSmall" or "GameFontNormal", opts.fit, base, pad) end
  button:SetSize(base, 22)
  -- the given width is a minimum: longer texts (also set later) widen the button instead of overflowing,
  -- up to opts.maxWidth, beyond which the text is cut off with "..."
  local function Fit()
    local label = button:GetFontString()
    if not label then return end
    if opts.maxWidth then label:SetWidth(0) end -- measure the full text
    local textWidth = label:GetStringWidth()
    if not textWidth then return end
    local fitted = math.max(base, math.ceil(textWidth) + pad)
    if opts.maxWidth and fitted > opts.maxWidth then
      fitted = opts.maxWidth
      label:SetWordWrap(false)
      label:SetWidth(fitted - pad)
    end
    button:SetWidth(fitted)
  end
  if hooksecurefunc then hooksecurefunc(button, "SetText", Fit) end
  button:SetText(text)
  button:SetScript("OnClick", onClick)
  return ns.Skin.Apply("Button", button)
end


function W.Tooltip(frame, title, text)
  frame:SetScript("OnEnter", function(self)
    if self.sideTab then -- side tabs: beside the tab
      GameTooltip:SetOwner(self, "ANCHOR_NONE")
      GameTooltip:SetPoint("LEFT", self, "RIGHT", 6, 0)
    else
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    end
    GameTooltip:SetText(type(title) == "function" and title() or title)
    local body = type(text) == "function" and text() or text
    if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end


-- Item icon with a thin border; returns the icon texture
function W.Icon(parent, size)
  local border = parent:CreateTexture(nil, "BORDER")
  border:SetSize(size + 2, size + 2)
  border:SetColorTexture(unpack(W.GOLD))
  local icon = parent:CreateTexture(nil, "ARTWORK")
  icon:SetSize(size, size)
  icon:SetPoint("CENTER", border)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  icon.Border = border
  return icon
end

-- Dropdown menu ---------------------------------------------------------------------------------------
-- One shared menu; a full-screen catcher behind it closes it on any click outside.

local menu, catcher
local MENU_ROW = 18

local function CloseMenu()
  if menu then menu:Hide() end
  if catcher then catcher:Hide() end
end
W.CloseMenu = CloseMenu

local function BuildMenu()
  catcher = ns.CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN")
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", CloseMenu)
  catcher:Hide()
  menu = W.Box(UIParent, 0.06, 0.9)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetClampedToScreen(true)
  menu:EnableMouse(true)
  menu.buttons = {}
  menu:Hide()
  -- Escape closes the menu (and only the menu: the game stops at the first special frame it hides);
  -- however it closes, the catcher goes with it, or it would swallow every click on the screen
  menu:SetScript("OnHide", function() if catcher then catcher:Hide() end end)
  _G.BuffyMenu = menu
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BuffyMenu") end
end

-- items: {{text, onClick, checked, disabled, isTitle, color = {r, g, b}, crossed, onRightClick}}
-- crossed: a red cross in place of the check (a value the filter leaves out). onRightClick: runs on a
-- right-click and keeps the menu open; rebuild() then gives the menu's new items.


-- the width of a label as written, not cut to its row
local function LabelWidth(label)
  local fn = label.GetUnboundedStringWidth
  local width = type(fn) == "function" and fn(label) or nil
  if type(width) ~= "number" then width = label:GetStringWidth() end
  return type(width) == "number" and width or 0
end
local MENU_MAX_WIDTH = 420

function W.OpenMenu(anchor, items, width, rebuild)
  if not menu then BuildMenu() end
  width = width or 220
  local widest = 0 -- (the menu grows to its longest label: a label that broke onto a second line ran out of its row)
  for i, item in ipairs(items) do
    local button = menu.buttons[i]
    if not button then
      button = ns.CreateFrame("Button", nil, menu)
      button:SetHeight(MENU_ROW)
      button:SetPoint("TOPLEFT", 6, -6 - (i - 1) * MENU_ROW)
      button:SetPoint("RIGHT", -6, 0)
      button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
      button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      button.Check = button:CreateTexture(nil, "ARTWORK")
      button.Check:SetSize(14, 14)
      button.Check:SetPoint("LEFT", 2, 0)
      button.Check:SetTexture(W.ICON_YES)
      button.Label = W.Text(button, "GameFontHighlightSmall")
      button.Label:SetPoint("LEFT", 20, 0)
      button.Label:SetPoint("RIGHT", -4, 0)
      menu.buttons[i] = button
    end
    button.Label:SetText(item.text)
    widest = math.max(widest, LabelWidth(button.Label))
    if item.isTitle then
      button.Label:SetTextColor(1, 0.82, 0)
    elseif item.disabled then
      button.Label:SetTextColor(0.5, 0.5, 0.5)
    elseif item.color then
      button.Label:SetTextColor(unpack(item.color))
    else
      button.Label:SetTextColor(1, 1, 1)
    end
    button.Check:SetTexture(item.crossed and W.ICON_NO or W.ICON_YES)
    button.Check:SetShown(item.checked == true or item.crossed == true)
    if item.crossed then button.Label:SetTextColor(0.5, 0.5, 0.5) end
    button:SetEnabled(not item.disabled and not item.isTitle)
    button.action = item.action
    button:SetScript("OnClick", function(_, mouse)
      if mouse == "RightButton" then
        if item.onRightClick then
          item.onRightClick()
          if rebuild and menu:IsShown() then W.OpenMenu(anchor, rebuild(), width, rebuild) end
        end
        return
      end
      CloseMenu()
      if item.onClick then item.onClick() end
    end)
    button:Show()
  end
  for i = #items + 1, #menu.buttons do menu.buttons[i]:Hide() end
  -- 6 + 6 inside the menu, 20 for the check, 4 right of the label, a little air
  width = math.max(width, math.min(MENU_MAX_WIDTH, math.ceil(widest) + 42))
  menu:SetSize(width, #items * MENU_ROW + 12)
  -- as large as what it opens from (Buffy's board may have a scale of its own)
  local own, base = anchor.GetEffectiveScale and anchor:GetEffectiveScale(), UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
  if menu.SetScale and type(own) == "number" and type(base) == "number" and own > 0 and base > 0 then menu:SetScale(own / base) end
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  catcher:Show()
  menu:Show()
end

-- Button with a small arrow on the right that marks it as opening something (a menu, a flyout)
local MENU_ARROW = "Interface\\Buttons\\Arrow-Down-Up"
function W.DropButton(parent, text, onClick, width, maxWidth)
  local arrow = W.TextureExists(MENU_ARROW)
  -- small font like every other toolbar control
  local button = W.Button(parent, text, onClick, width, { small = true, pad = arrow and 34 or nil, maxWidth = maxWidth })
  if arrow then
    local icon = button:CreateTexture(nil, "OVERLAY")
    icon:SetSize(12, 12)
    icon:SetPoint("RIGHT", -8, -2)
    icon:SetTexture(MENU_ARROW)
    local label = button:GetFontString()
    if label then
      label:ClearAllPoints()
      label:SetPoint("CENTER", -6, 0)
    end
  end
  return button
end

-- Button that opens a menu built on click
function W.MenuButton(parent, text, buildItems, width, maxWidth)
  local button
  button = W.DropButton(parent, text, function()
    if menu and menu:IsShown() then CloseMenu() return end
    W.OpenMenu(button, buildItems(), math.max(width or 120, 180), buildItems)
  end, width, maxWidth)
  return button
end


-- Row of toggle buttons; only one is active. options = { {value, text} }; onSelect(value)
-- Each button follows the one before it, so a button that widens for a longer text (group:SetLabel)
-- pushes the rest along; the group's width follows.
function W.Segmented(parent, options, onSelect)
  local group = ns.CreateFrame("Frame", nil, parent)
  group.buttons = {}
  local function Measure()
    local x = 0
    for _, button in ipairs(group.buttons) do x = x + button:GetWidth() + 2 end
    group:SetSize(math.max(1, x), 22)
  end
  for i, option in ipairs(options) do
    local button = W.Button(group, option.text, function()
      group:SetValue(option.value)
      onSelect(option.value)
    end, 70, { small = true })
    if i == 1 then
      button:SetPoint("LEFT", 0, 0)
    else
      button:SetPoint("LEFT", group.buttons[i - 1], "RIGHT", 2, 0)
    end
    button.value = option.value
    group.buttons[i] = button
  end
  Measure()
  function group:SetLabel(value, text)
    for _, button in ipairs(self.buttons) do
      if button.value == value then button:SetText(text) end
    end
    Measure()
  end
  function group:SetValue(value)
    for _, button in ipairs(self.buttons) do
      local on = button.value == value
      button:SetEnabled(not on)
      local label = button:GetFontString()
      if label then label:SetTextColor(on and 1 or 1, on and 1 or 0.82, on and 1 or 0) end
    end
  end
  return group
end


-- Horizontal slider without a Blizzard template, in the game's own slider art: the framed groove, the
-- gold knob, and a gold fill from the left end up to the knob.
-- onChange(value) while it is dragged, onDone(value) when the mouse lets go; slider:Set(value) moves it
-- without calling either. Values are multiples of step.
function W.Slider(parent, width, low, high, step, onChange, onDone)
  local slider = ns.CreateFrame("Slider", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  slider:SetSize(width, 17)
  slider:SetOrientation("HORIZONTAL")
  slider:SetMinMaxValues(low, high)
  slider:SetValueStep(step)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  slider:EnableMouse(true)
  if slider.SetBackdrop then
    slider:SetBackdrop({
      bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
      tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
  end
  slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  local thumb = slider.GetThumbTexture and slider:GetThumbTexture()
  if thumb and thumb.SetSize then thumb:SetSize(32, 32) end
  if thumb and thumb.GetObjectType then
    local fill = slider:CreateTexture(nil, "BORDER")
    fill:SetPoint("LEFT", slider, "LEFT", 5, 0)
    fill:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
    fill:SetHeight(5)
    fill:SetColorTexture(W.GOLD[1], W.GOLD[2], W.GOLD[3], 0.75)
  end
  local function Snap(value)
    if type(value) ~= "number" then return nil end
    return math.max(low, math.min(high, math.floor(value / step + 0.5) * step))
  end
  function slider:Set(value)
    self.setting = true
    self.value = Snap(value)
    self:SetValue(self.value or low)
    self.setting = nil
  end
  slider:SetScript("OnValueChanged", function(self, value)
    if self.setting then return end
    value = Snap(value)
    if not value or value == self.value then return end
    self.value = value
    if onChange then onChange(value) end
  end)
  slider:SetScript("OnMouseUp", function(self)
    if onDone and self.value then onDone(self.value) end
  end)
  return slider
end
