-- The minimap button of the free window (Options -> Layout; beside the character frame the board needs none): left
-- click shows or hides the board, right click the options; drag it around the minimap. Its place (an angle) and whether
-- the player hid it are per account (BuffyDB.minimap).
local _, ns = ...
local W = ns.Widgets

local Minimap = {}
ns.Minimap = Minimap

local map = rawget(_G, "Minimap")

local button = ns.CreateFrame("Button", "BuffyMinimapButton", map or UIParent)
Minimap.button = button
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local icon = button:CreateTexture(nil, "BACKGROUND")
icon:SetSize(20, 20)
icon:SetPoint("TOPLEFT", 7, -5)
icon:SetTexture(W.LOGO)
local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function Settings()
  local account = ns.Account()
  account.minimap = account.minimap or {}
  return account.minimap
end

local function Place()
  local angle = math.rad(tonumber(Settings().angle) or 210)
  -- (on the rim: Forever's map is 198 px wide, not the 140 of Classic)
  local radius = (map and map:GetWidth() or 198) / 2 + 5
  button:ClearAllPoints()
  button:SetPoint("CENTER", map or UIParent, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function Minimap.Hidden() return Settings().hide == true end

function Minimap.Update()
  button:SetShown(ns.UI.Detached() and not Settings().hide)
end

function Minimap.SetShown(on)
  Settings().hide = not on or nil
  Minimap.Update()
end

function Minimap.Init()
  Place()
  Minimap.Update()
end

button:Hide()
button:SetScript("OnClick", function(_, mouse)
  if mouse == "RightButton" then
    ns.UI.ToggleOptions()
  elseif ns.Try(rawget(_G, "IsShiftKeyDown")) == true then
    ns.RaidCheck.Toggle()
  else
    ns.Events.Toggle()
  end
end)

local function Follow()
  local cx, cy = (map or UIParent):GetCenter()
  local scale = (map or UIParent):GetEffectiveScale()
  local getCursor = rawget(_G, "GetCursorPosition")
  if not (cx and getCursor) then return end
  local x, y = getCursor()
  Settings().angle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
  Place()
end
button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Follow) end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

button:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText("BuffY")
  GameTooltip:AddLine(ns.L.MINIMAP_LEFT, 1, 1, 1)
  GameTooltip:AddLine(ns.L.MINIMAP_SHIFT, 1, 1, 1)
  GameTooltip:AddLine(ns.L.MINIMAP_RIGHT, 1, 1, 1)
  GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- once the saved variables are there (Core/Init.lua)
local previous = ns.OnLoaded
ns.OnLoaded = function()
  if previous then previous() end
  Minimap.Init()
end
