-- The strip on a ready check: the player's own consumables and weapon buffs above the game's ready check window, one
-- line of icons, one per row of the board in its colours, with the time left on it (the name is in the tooltip). A click
-- uses the icon like on the board (Core/Ready.lua picks it). It goes when the check is over or a fight starts.
-- The icons are secure buttons, so it never shows in combat, and it is placed by numbers instead of being anchored
-- to the ready check window: the game would protect that window too, and others could not move it any more.
local _, ns = ...
local W, UI, C = ns.Widgets, ns.UI, ns.UI.COLORS

local Strip = {}
ns.ReadyStrip = Strip

local ICON, PITCH, PAD = 32, 37, 8
local CHECK_TIME, PREVIEW_TIME, SAMPLE_TIME = 35, 30, 120
local STATE_COLOR = { up = C.up, soon = C.soon, bags = C.bags, missing = C.missing, stocked = C.slot }
local STATE_MARK = { bags = W.ICON_WAIT, missing = W.ICON_NO }
local STATE_TEXT = { bags = "STATUS_READY", missing = "STATUS_MISSING", stocked = "STATUS_STOCKED" }

local box = W.Box(UIParent, 0.055, 0.75)
Strip.frame = box
box:SetFrameStrata("DIALOG")
box:SetClampedToScreen(true)
box:Hide()
-- (only above made-up consumables, so nobody takes them for their own)
box.title = W.Text(box, "GameFontNormalSmall", "BuffY - Test")
box.title:SetPoint("BOTTOMLEFT", box, "TOPLEFT", PAD, 2)

local buttons = {}
local endsAt, preview, pending = nil, false, false
local sampleAt = nil -- since when the strip shows made-up consumables (/buffy ready test), nil: the real ones

local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end
local function Now() return ns.Try(rawget(_G, "GetTime")) or 0 end
local function Shown() return box:IsShown() == true end

local function Tooltip(self)
  local entry, L = self.entry, ns.L
  if not entry then return end
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:SetText(L["ROW_" .. entry.key])
  if entry.holder then
    GameTooltip:AddLine(L.STATUS_ACTIVE:format(UI.Label(entry.holder)), 0.2, 1, 0.2, true)
  else
    local c = entry.state == "stocked" and C.text or STATE_COLOR[entry.state]
    GameTooltip:AddLine(L[STATE_TEXT[entry.state]], c[1], c[2], c[3])
    GameTooltip:AddLine(UI.Label({ item = entry.cell.id }), 1, 1, 1)
  end
  if self.cell then GameTooltip:AddLine(self.cell.cast and L.CLICK_CAST or L.CLICK_USE, 0.4, 0.8, 1) end
  GameTooltip:Show()
end

-- The pulsing glow around an icon that runs out soon: a frame of its own over the button, whose OnUpdate only runs while
-- it shows; by the clock, so that all of them pulse together
local PULSE = 1.2 -- seconds from bright to bright
local function Pulse(self)
  self:SetAlpha(0.25 + 0.75 * math.abs(math.sin(Now() * math.pi / PULSE)))
end

local function Glow(b)
  local glow = ns.CreateFrame("Frame", nil, b)
  glow:SetPoint("TOPLEFT", -1, 1)
  glow:SetPoint("BOTTOMRIGHT", 1, -1)
  glow.edges = UI.EdgesOf(glow)
  UI.SetEdges(glow, C.soon)
  local light = glow:CreateTexture(nil, "OVERLAY")
  light:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  light:SetBlendMode("ADD")
  light:SetVertexColor(C.soon[1], C.soon[2], C.soon[3])
  light:SetPoint("CENTER")
  light:SetSize(ICON * 1.8, ICON * 1.8)
  glow:SetScript("OnUpdate", Pulse)
  glow:Hide()
  return glow
end

local function Button(i)
  local b = buttons[i]
  if b then return b end
  b = ns.CreateFrame("Button", nil, box, "SecureActionButtonTemplate")
  b:SetSize(ICON, ICON)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.edges = UI.EdgesOf(b)
  b.glow = Glow(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.mark = b:CreateTexture(nil, "OVERLAY")
  b.mark:SetSize(16, 16)
  b.mark:SetPoint("TOPRIGHT", 5, 5)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.count:SetPoint("BOTTOMRIGHT", 0, 1)
  -- (on a frame above the glow, or its light would wash the time out)
  local over = ns.CreateFrame("Frame", nil, b)
  over:SetAllPoints()
  over:SetFrameLevel(b.glow:GetFrameLevel() + 1)
  b.time = over:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.time:SetPoint("BOTTOM", 0, 1)
  b:SetScript("OnEnter", Tooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:HookScript("OnClick", function(self, button, down)
    if down or button ~= "LeftButton" or not self.cell then return end
    if UI.Locked() and not UI.Free(self.cell) then UI.AskFirstUse(self.cell.id) end
  end)
  buttons[i] = b
  return b
end

-- On the icon: the time left ("42m", "1h": no room for minutes next to hours)
local function PaintTimes()
  local now = Now()
  for _, b in ipairs(buttons) do
    local expires = b.entry and b.entry.expires
    local left = expires and math.max(0, expires - now)
    b.time:SetText(left and (left >= 3600 and ("%dh"):format(left / 3600) or UI.FormatTime(left)) or "")
    local c = left and left < ns.Ready.SOON and C.soon or C.text
    b.time:SetTextColor(c[1], c[2], c[3])
  end
end

-- What is up needs no click, unless it runs out soon (an elixir does not renew a class buff); what is neither
-- carried nor cast cannot be used, and a potion is for the fight: a stray click must not drink it
local function Usable(entry)
  if entry.state == "up" or entry.state == "stocked" or entry.cell.count == 0 or (entry.holder and entry.holder.classBuff) then return nil end
  return entry.cell
end

-- Above the ready check window, in the middle of the screen where there is none to be found
local function Place()
  box:ClearAllPoints()
  local host = rawget(_G, "ReadyCheckFrame")
  local top, x = host and ns.Try(host.GetTop, host), host and ns.Try(host.GetCenter, host)
  if type(top) == "number" and type(x) == "number" and not ns.AnySecret(top, x) then
    local scale = (ns.Try(host.GetEffectiveScale, host) or 1) / (UIParent:GetEffectiveScale() or 1)
    box:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x * scale, top * scale + 4)
  else
    box:SetPoint("CENTER", UIParent, "CENTER", 0, 110)
  end
end

local function Draw()
  if InCombat() then return end
  local spec = preview and ns.Events.CurrentSpec() or ns.Events.OwnSpec()
  local rows, now = ns.Events.ReadRows(spec, sampleAt and function(state, opts)
    return ns.Demo.State(state, spec, opts, sampleAt, ns.Demo.MIXED)
  end)
  local list = ns.Ready.Entries(rows, now)
  if #list == 0 then return Strip.Hide() end
  for i, entry in ipairs(list) do
    local b = Button(i)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", box, "TOPLEFT", PAD + (i - 1) * PITCH, -PAD)
    b.entry, b.rowKey, b.cell = entry, entry.key, not sampleAt and Usable(entry) or nil -- (made up: nothing to click)
    UI.Arm(b)
    -- (the picture of what is really up: a class buff stands in for an elixir)
    local buff = entry.holder and entry.holder.classBuff
    b.icon:SetTexture(buff and ns.Try(C_Spell and C_Spell.GetSpellTexture, buff) or UI.IconOf(entry.cell.id))
    -- (grey and dim as on the board: not in the bags)
    local lacking = entry.state == "missing" and entry.cell.count == 0
    b.icon:SetDesaturated(lacking)
    b.icon:SetAlpha(lacking and 0.45 or 1)
    -- (the time stands in its place on what is up)
    b.count:SetText(not entry.expires and UI.CountText(entry.cell) or "")
    -- (loaded ammo is green as on the board)
    b.edgeColor = entry.state == "stocked" and entry.cell.active and C.up or STATE_COLOR[entry.state]
    UI.SetEdges(b, b.edgeColor)
    local mark = STATE_MARK[entry.state]
    if mark then b.mark:SetTexture(mark) end
    b.mark:SetShown(mark ~= nil)
    b.glow:SetShown(entry.state == "soon")
    b:Show()
  end
  for i = #list + 1, #buttons do
    buttons[i].entry, buttons[i].cell = nil, nil
    buttons[i]:Hide()
  end
  PaintTimes()
  box.title:SetShown(sampleAt ~= nil)
  box:SetSize(#list * PITCH - (PITCH - ICON) + 2 * PAD, ICON + 2 * PAD)
  Place()
  box:Show()
end

function Strip.Shown() return Shown() end
function Strip.Buttons() return buttons end

function Strip.Hide()
  endsAt, preview, sampleAt = nil, false, nil
  if Shown() and not InCombat() then
    GameTooltip:Hide()
    box:Hide()
  end
end

-- Read the game anew a moment later (events come in bursts)
function Strip.Refresh()
  if pending or not Shown() then return end
  pending = true
  C_Timer.After(0.2, function()
    pending = false
    if Shown() then ns.SafeCall(Draw) end
  end)
end

function Strip.Show(seconds, asPreview, sample)
  if InCombat() then return end
  endsAt, preview, sampleAt = Now() + seconds, asPreview == true, sample and Now() or nil
  ns.SafeCall(Draw)
end

-- /buffy ready: a look at it without a ready check; "ready test" with made-up consumables: some up, some running out,
-- some in the bags, some missing. The same command once more closes it.
function Strip.Preview(sample)
  if Shown() and (sampleAt ~= nil) == (sample == true) then return Strip.Hide() end
  if InCombat() then return ns.Print(ns.L.NOT_IN_COMBAT) end
  Strip.Show(sample and SAMPLE_TIME or PREVIEW_TIME, true, sample)
end

local elapsed = 0
box:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + (delta or 0)
  if elapsed < 1 then return end
  elapsed = 0
  -- (should the end of the check never be told)
  if endsAt and Now() > endsAt then return Strip.Hide() end
  PaintTimes()
end)

local REFRESH = { BAG_UPDATE_DELAYED = true, GET_ITEM_INFO_RECEIVED = true, GROUP_ROSTER_UPDATE = true,
  PLAYER_EQUIPMENT_CHANGED = true, UNIT_AURA = "player", UNIT_INVENTORY_CHANGED = "player" }
local frame = ns.CreateFrame("Frame")
for event in pairs(REFRESH) do pcall(frame.RegisterEvent, frame, event) end
for _, event in ipairs({ "READY_CHECK", "READY_CHECK_FINISHED", "GROUP_LEFT", "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED" }) do
  pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, arg1, arg2)
  local unit = REFRESH[event]
  if unit then
    if unit == true or arg1 == unit then Strip.Refresh() end
  elseif event == "READY_CHECK" then
    if not ns.Events.Auto("readyStrip") or (ns.Shots and ns.Shots.staged) then return end
    local left = not ns.IsSecret(arg2) and type(arg2) == "number" and arg2 > 0 and arg2 or CHECK_TIME
    Strip.Show(left + 1)
  else -- (the pull comes before the lockdown: the secure icons can still be hidden;
    -- should it have come after all, they go when the fight is over)
    Strip.Hide()
  end
end)
