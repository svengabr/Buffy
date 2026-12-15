-- The board in one of three layouts (Core/Layout.lua): full (status · name · icons · time left per group),
-- column (status · one icon · time left) or bar (one icon per group side by side). Every icon is a secure
-- button: a left click uses the item like from the bags (oils, stones and poisons go straight onto the row's
-- hand), a right click pins it for the small layouts.
-- Secure buttons cannot change in combat: Render (layout, attributes, size) only runs outside of it; Update
-- (colours, counts, cooldowns, times) runs any time. Show and Hide come only from Game/Events.lua.
local _, ns = ...
local W = ns.Widgets

local UI = {}
ns.UI = UI

local ICON, PAD = 30, 10
local GOLD_BORDER = 0.9
local FONTS = { small = "GameFontHighlightSmall", large = "GameFontHighlight" }
local COG = "Interface\\Scenarios\\ScenarioIcon-Interact"
-- (a stocked row, potions and the like carried, shows no mark: green is for a buff that is up)
local STATUS_TEX = { active = W.ICON_YES, ready = W.ICON_WAIT, missing = W.ICON_NO }
local HAND_SLOT = { MH = 16, OH = 17 }
local PARTIAL_TEX = "Interface\\COMMON\\Indicator-Yellow"
local CLASH_TEX = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

local rowFrames, allCells, layout = {}, {}, {}
local lastRows, lastSpec

local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end
local function Now() return ns.Try(rawget(_G, "GetTime")) or 0 end

function UI.FormatTime(seconds)
  seconds = math.max(0, math.floor(seconds or 0))
  if seconds >= 3600 then return ("%dh %dm"):format(seconds / 3600, (seconds % 3600) / 60) end
  if seconds >= 60 then return ("%dm"):format(seconds / 60) end
  return ("%ds"):format(seconds)
end

local function HandOf(rowKey)
  return rowKey:match("_(MH)$") or rowKey:match("_(OH)$")
end

local function ItemName(id)
  local getName = C_Item and C_Item.GetItemNameByID
  return ns.Try(getName, id) or ("item:" .. id)
end

-- The name of what holds a group (an item, a class buff, Well Fed, a weapon enchant)
local function Label(holder)
  if holder.item then return ItemName(holder.item) end
  if holder.classBuff then return ns.Try(C_Spell and C_Spell.GetSpellName, holder.classBuff) or tostring(holder.classBuff) end
  if holder.buff then return holder.buff end
  return ns.L.WEAPON_ENCHANT
end
UI.Label = Label

local function Join(list, fn)
  local parts = {}
  for i, v in ipairs(list) do parts[i] = fn(v) end
  return table.concat(parts, ", ")
end

---------------------------------------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------------------------------------

-- The layout in use: "full", "column" or "bar" (0.1.0 had only compact = true for the column)
function UI.CurrentLayout()
  local char = ns.Char()
  if char.compact ~= nil then
    if char.compact == true and not char.layout then
      char.layout, char.smallLayout = "column", "column"
    end
    char.compact = nil
  end
  return ns.Layout.DEFAULT_ICON[char.layout] and char.layout or "full"
end

local function Small() return UI.CurrentLayout() ~= "full" end

-- The settings of one layout (iconSize, labels, time); created on first change
function UI.LayoutOpts(layout, create)
  local char = ns.Char()
  if create then
    char.layoutOpts = char.layoutOpts or {}
    char.layoutOpts[layout] = char.layoutOpts[layout] or {}
  end
  return (char.layoutOpts or {})[layout] or {}
end

---------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------

local board = W.Box(UIParent, 0.06, 0.9)
UI.frame = board
board:SetSize(200, 100)
board:SetPoint("CENTER")
board:SetFrameStrata("MEDIUM")
board:SetClampedToScreen(true)
board:SetMovable(true)
board:EnableMouse(true)
board:RegisterForDrag("LeftButton")
board:Hide()

local function Staged() return ns.Shots ~= nil and ns.Shots.staged == true end

-- The board's size from the options (on the screenshot stage larger, UI/Shots.lua)
local function Scale()
  local scale = tonumber(ns.Char().scale) or 1
  return Staged() and scale * ns.Shots.ZOOM or scale
end

local function StartMove()
  if not ns.Char().locked and not InCombat() then board:StartMoving() end
end
local function StopMove()
  if InCombat() then return end -- (a protected frame cannot be moved in combat; it stays where it is)
  board:StopMovingOrSizing()
  if Staged() then return UI.Place() end
  local point, _, relPoint, x, y = board:GetPoint()
  ns.Char().point = { point, relPoint, x, y }
end
board:SetScript("OnDragStart", StartMove)
board:SetScript("OnDragStop", StopMove)

local function Place()
  local point = ns.Char().point
  board:ClearAllPoints()
  if Staged() then
    board:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  elseif type(point) == "table" and point[1] then
    board:SetPoint(point[1], UIParent, point[2], point[3], point[4])
  else
    board:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  end
  if board.SetScale then board:SetScale(Scale()) end
end
UI.Place = Place

-- Background opacity and border (the options' Layout tab); colours may change in combat
function UI.ApplyLook()
  local char = ns.Char()
  local alpha = math.max(0, math.min(100, tonumber(char.bgAlpha) or 95)) / 100
  if board.SetBackdropColor then board:SetBackdropColor(0.06, 0.051, 0.036, alpha) end
  if board.SetBackdropBorderColor then
    board:SetBackdropBorderColor(W.GOLD[1] * GOLD_BORDER, W.GOLD[2] * GOLD_BORDER, W.GOLD[3] * GOLD_BORDER,
      char.border == false and 0 or 1)
  end
end

local specText = W.Text(board, "GameFontNormalSmall", "")
specText:SetPoint("TOPLEFT", PAD, -8)
specText:SetJustifyH("LEFT")

-- The full view or the small layout last used; the top right corner stays where it is
local sizeButton = ns.CreateFrame("Button", nil, board)
sizeButton:SetSize(18, 18)
sizeButton:SetPoint("TOPRIGHT", -6, -5)
local function SizeArrows()
  local base = Small() and "Interface\\Buttons\\UI-SpellbookIcon-NextPage-" or
    "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
  sizeButton:SetNormalTexture(base .. "Up")
  sizeButton:SetPushedTexture(base .. "Down")
  sizeButton:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
end

-- Uses a layout; in combat it is drawn after the fight
function UI.SetLayout(layout)
  local char = ns.Char()
  if not ns.Layout.DEFAULT_ICON[layout] then return end
  UI.CurrentLayout() -- (moves an old setting out of the way first)
  if not InCombat() then
    local right, top = board:GetRight(), board:GetTop()
    if right and top and board:IsShown() then
      board:ClearAllPoints()
      board:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
      char.point = { "TOPRIGHT", "BOTTOMLEFT", right, top }
    end
  end
  char.layout = layout
  if layout ~= "full" then char.smallLayout = layout end
  if not lastRows then return end
  if InCombat() then
    if ns.Events then ns.Events.RenderAfterCombat() end
  else
    UI.Render(lastRows, lastSpec)
  end
end

function UI.ToggleLayout()
  UI.SetLayout(Small() and "full" or (ns.Char().smallLayout or "column"))
end

sizeButton:SetScript("OnClick", function()
  GameTooltip:Hide()
  UI.ToggleLayout()
end)
sizeButton:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(Small() and ns.L.SIZE_BIG or ns.L.SIZE_SMALL)
  GameTooltip:AddLine(ns.L.SIZE_TIP, 1, 1, 1, true)
  GameTooltip:Show()
end)
sizeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- The options, left of the size button
local cog = ns.CreateFrame("Button", nil, board)
UI.cog = cog
cog:SetPoint("RIGHT", sizeButton, "LEFT", -2, 0)
cog:SetNormalTexture(W.TextureExists(COG) and COG or "Interface\\Buttons\\UI-OptionsButton")
cog:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
cog:SetScript("OnClick", function()
  GameTooltip:Hide()
  if UI.ToggleOptions then UI.ToggleOptions() end
end)
cog:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(ns.L.OPTIONS_TITLE)
  GameTooltip:Show()
end)
cog:SetScript("OnLeave", function() GameTooltip:Hide() end)

---------------------------------------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------------------------------------

local function CellTooltip(self)
  local cell, item = self.cell, self.cell and ns.Data.ITEMS[self.cell.id]
  if not item then return end
  local L = ns.L
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, cell.id)) then
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. cell.id)
  end
  GameTooltip:AddLine(" ")
  if cell.count > 0 then
    GameTooltip:AddLine(L.IN_BAGS:format(cell.count), 1, 1, 1)
    local hand = HandOf(self.rowKey)
    GameTooltip:AddLine(hand and L.CLICK_APPLY:format(L["HAND_" .. hand]) or L.CLICK_USE, 0.4, 0.8, 1)
  else
    GameTooltip:AddLine(L.NONE_IN_BAGS, 0.6, 0.6, 0.6)
  end
  if cell.active then
    local left = cell.expires and cell.expires - Now()
    GameTooltip:AddLine(left and L.ACTIVE:format(UI.FormatTime(left)) or L.ACTIVE_NOTIME, 0.2, 1, 0.2)
  end
  if cell.partial and #cell.partial > 0 then
    GameTooltip:AddLine(L.PARTIAL:format(Join(cell.partial, function(g) return L["ROW_" .. g] end)), 1, 0.82, 0, true)
  end
  if cell.taken and #cell.taken > 0 then
    GameTooltip:AddLine(L.TAKEN:format(Join(cell.taken, Label)), 0.7, 0.7, 0.7, true)
  end
  if cell.clash and #cell.clash > 0 then
    GameTooltip:AddLine(L.CLASH:format(Join(cell.clash, Label)), 1, 0.3, 0.3, true)
  end
  if item.zone then GameTooltip:AddLine(L.ZONE_NOTE, 0.7, 0.7, 0.7, true) end
  if (ns.Try(rawget(_G, "UnitLevel"), "player") or 60) < 60 then GameTooltip:AddLine(L.LEVEL_NOTE, 0.6, 0.6, 0.6, true) end
  GameTooltip:AddLine(L.SHIFT_SEARCH, 0.4, 0.8, 1)
  if not Small() then
    local pinned = (ns.Char().pins or {})[self.rowKey] == cell.id
    GameTooltip:AddLine(pinned and L.UNPIN or L.PIN, 0.4, 0.8, 1)
  end
  GameTooltip:Show()
end

-- Shift-click: with the auction house open, Auctionator searches for the item (exact name); otherwise the
-- game's own shift-click (the item's link into the chat line, or into Blizzard's auction house search)
local function Shown(name)
  local frame = rawget(_G, name)
  return type(frame) == "table" and ns.Try(frame.IsShown, frame) == true
end

function UI.SearchOrLink(id)
  local C = rawget(_G, "C_Item") or {}
  local name, link = ns.Try(C.GetItemInfo, id)
  name = ns.Try(C.GetItemNameByID, id) or name
  local auctionator = rawget(_G, "Auctionator")
  local search = type(auctionator) == "table" and type(auctionator.API) == "table" and type(auctionator.API.v1) == "table"
    and auctionator.API.v1.MultiSearchExact
  if name and search and (Shown("AuctionHouseFrame") or Shown("AuctionFrame")) then
    ns.SafeCall(search, ns.ADDON, { name })
    return
  end
  if link then ns.Try(rawget(_G, "HandleModifiedItemClick"), link) end
end

local function TogglePin(rowKey, id)
  local char = ns.Char()
  char.pins = char.pins or {}
  char.pins[rowKey] = char.pins[rowKey] ~= id and id or nil
end

local function CreateCell(parent)
  local b = ns.CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown")
  -- shift + left click is Buffy's own (auction house search): a type without a handler, so the secure code
  -- does nothing and the item is not used
  b:SetAttribute("shift-type1", "buffysearch")
  b:SetSize(ICON, ICON)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.cd = ns.CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints()
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.count:SetPoint("BOTTOMRIGHT", -1, 1)
  b.glow = b:CreateTexture(nil, "OVERLAY")
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetVertexColor(0.2, 1, 0.2)
  b.glow:SetPoint("CENTER")
  b.glow:SetSize(ICON * 1.8, ICON * 1.8)
  b.clash = b:CreateTexture(nil, "OVERLAY")
  b.clash:SetTexture(CLASH_TEX)
  b.clash:SetSize(14, 14)
  b.clash:SetPoint("TOPRIGHT", 2, 2)
  b.partial = b:CreateTexture(nil, "OVERLAY")
  b.partial:SetTexture(PARTIAL_TEX)
  b.partial:SetSize(10, 10)
  b.partial:SetPoint("TOPLEFT", -2, 2)
  b.pin = b:CreateTexture(nil, "OVERLAY")
  b.pin:SetColorTexture(0.25, 1, 0.25, 0.9)
  b.pin:SetPoint("BOTTOMLEFT", 0, -3)
  b.pin:SetPoint("BOTTOMRIGHT", 0, -3)
  b.pin:SetHeight(2)
  b:SetScript("OnEnter", CellTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- shift + left click: auction house search or chat link; right click (not secure: only the left button
  -- has an action): pin for the compact view
  b:HookScript("OnClick", function(self, button, down)
    if down or not self.cell then return end
    if button == "LeftButton" and ns.Try(rawget(_G, "IsShiftKeyDown")) then
      UI.SearchOrLink(self.cell.id)
      return
    end
    if button ~= "RightButton" or Small() then return end
    TogglePin(self.rowKey, self.cell.id)
    if lastRows and not InCombat() then UI.Render(lastRows, lastSpec) end
    if GameTooltip:IsOwned(self) then CellTooltip(self) end
  end)
  allCells[#allCells + 1] = b
  return b
end

-- Colours, count, glow, marks and cooldown of an icon (safe in combat)
local function Paint(b, row)
  local cell = b.cell
  local icon = ns.Try(C_Item and C_Item.GetItemIconByID, cell.id) or "Interface\\Icons\\INV_Misc_QuestionMark"
  b.icon:SetTexture(icon)
  local missing = cell.count == 0 and not cell.active
  b.icon:SetDesaturated(missing)
  b.icon:SetAlpha(missing and 0.45 or 1)
  b.count:SetText(cell.count > 0 and tostring(cell.count) or "")
  b.glow:SetShown(cell.active == true)
  b.clash:SetShown(cell.clash ~= nil and #cell.clash > 0)
  b.partial:SetShown(cell.partial ~= nil and #cell.partial > 0)
  b.pin:SetShown(not Small() and (ns.Char().pins or {})[row.key] == cell.id)
  local cd = cell.cooldown
  if cd and cd.duration and cd.duration > 0 then b.cd:SetCooldown(cd.start, cd.duration) else b.cd:Clear() end
end

---------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------

local function RowTooltip(self)
  local row = self.row
  if not row then return end
  local L = ns.L
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText(L["ROW_" .. row.key])
  local stock = ns.Data.GROUPS[row.groups[1]].kind == "stock"
  if row.status == "stocked" then
    GameTooltip:AddLine(L.STATUS_STOCKED, 1, 1, 1)
  elseif row.status == "active" then
    GameTooltip:AddLine(L.STATUS_ACTIVE:format(row.occupant and Label(row.occupant) or ""), 0.2, 1, 0.2, true)
  elseif row.status == "ready" then
    GameTooltip:AddLine(L.STATUS_READY, 1, 0.82, 0)
  else
    GameTooltip:AddLine(L.STATUS_MISSING, 1, 0.3, 0.3)
  end
  if not stock then GameTooltip:AddLine(L.ONE_PER_GROUP, 0.7, 0.7, 0.7, true) end
  GameTooltip:Show()
end

local function GetRow(i)
  local r = rowFrames[i]
  if r then return r end
  -- a row spans the board; everything in it is placed from the board's top left (Core/Layout.lua)
  r = ns.CreateFrame("Frame", nil, board)
  r:SetAllPoints(board)
  -- status mark and time above the icons (in the bar the mark sits on the icon's corner)
  r.over = ns.CreateFrame("Frame", nil, r)
  r.over:SetAllPoints(r)
  r.over:SetFrameLevel(r:GetFrameLevel() + 10)
  r.status = r.over:CreateTexture(nil, "OVERLAY")
  r.label = W.Text(r, "GameFontHighlightSmall", "")
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  r.timer = W.Text(r.over, "GameFontHighlightSmall", "")
  -- the status and name answer the mouse (tooltip) and let the board be dragged
  r.hit = ns.CreateFrame("Button", nil, r)
  r.hit:RegisterForDrag("LeftButton")
  r.hit:SetScript("OnDragStart", StartMove)
  r.hit:SetScript("OnDragStop", StopMove)
  r.hit:SetScript("OnEnter", RowTooltip)
  r.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r.cells = {}
  rowFrames[i] = r
  return r
end

-- The icon of a row in the small layouts: the pinned one, else the first carried or active, else the first
local function CompactCell(row)
  local pin = (ns.Char().pins or {})[row.key]
  for _, cell in ipairs(row.cells) do
    if cell.id == pin then return cell end
  end
  for _, cell in ipairs(row.cells) do
    if cell.active or cell.count > 0 then return cell end
  end
  return row.cells[1]
end

local function TimeText(row)
  if row.expires then return UI.FormatTime(row.expires - Now()) end
  return ""
end

-- The time left, beside the icons
local function PaintTime(r)
  r.timer:SetText(r.row and TimeText(r.row) or "")
end

local function PaintRow(r, row)
  r.row = row
  local mark = STATUS_TEX[row.status]
  if mark then r.status:SetTexture(mark) end
  r.status:SetShown(mark ~= nil)
  PaintTime(r)
end

local function At(region, place)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", board, "TOPLEFT", place.x, -place.y)
end

-- Builds the board anew (outside of combat only)
function UI.Render(rows, specKey)
  lastRows, lastSpec = rows, specKey
  if InCombat() then return end
  local L, char = ns.L, ns.Char()
  if board.SetScale then board:SetScale(Scale()) end
  UI.ApplyLook()
  local layoutKey = UI.CurrentLayout()
  local small, bar = layoutKey ~= "full", layoutKey == "bar"
  SizeArrows()
  local button = bar and 16 or 18
  sizeButton:SetSize(button, button)
  sizeButton:ClearAllPoints()
  sizeButton:SetPoint("TOPRIGHT", bar and -4 or -6, bar and -3 or -5)
  cog:SetSize(button, button)
  local spec = specKey and ns.Data.SPECS[specKey]
  local origin = ns.Events.TestSpec() and L.SPEC_TEST or char.forcedSpec and L.SPEC_FORCED or L.SPEC_AUTO
  specText:SetText(spec and origin:format(L["SPEC_" .. specKey]) or L.NO_SPEC)
  specText:SetShown(not small)

  local shownOf, counts = {}, {}
  for i, row in ipairs(rows) do
    shownOf[i] = small and { CompactCell(row) } or row.cells
    counts[i] = { count = #shownOf[i] }
  end
  local opts = UI.LayoutOpts(layoutKey)
  local g = ns.Layout.Compute(layoutKey, counts, { iconSize = opts.iconSize, labels = opts.labels, time = opts.time })
  local icon = g.iconSize

  layout = {}
  for i, row in ipairs(rows) do
    local r, place = GetRow(i), g.rows[i]
    r.status:SetSize(place.status.size, place.status.size)
    At(r.status, place.status)
    if place.label then
      r.label:SetText(L["ROW_" .. row.key])
      r.label:SetSize(place.label.w, place.label.h)
      At(r.label, place.label)
    end
    r.label:SetShown(place.label ~= nil)
    if bar then
      r.hit:Hide()
    else
      local right = place.label and (place.label.x + place.label.w) or (place.status.x + place.status.size)
      r.hit:SetSize(right - place.status.x, icon)
      At(r.hit, { x = place.status.x, y = place.cells[1] and place.cells[1].y or place.status.y })
      r.hit:Show()
    end
    local hand = HandOf(row.key)
    local entry = { key = row.key, ids = {} }
    for j, cell in ipairs(shownOf[i]) do
      local b = r.cells[j] or CreateCell(r)
      r.cells[j] = b
      b:SetSize(icon, icon)
      b.glow:SetSize(icon * 1.8, icon * 1.8)
      At(b, place.cells[j])
      b:SetAttribute("type1", "item")
      b:SetAttribute("item1", "item:" .. cell.id)
      b:SetAttribute("target-slot1", hand and HAND_SLOT[hand] or nil)
      b.cell, b.rowKey = cell, row.key
      Paint(b, row)
      b:Show()
      entry.ids[j] = cell.id
    end
    for j = #shownOf[i] + 1, #r.cells do r.cells[j]:Hide() end
    if place.time then
      local font = rawget(_G, FONTS[place.time.font])
      if font and r.timer.SetFontObject then r.timer:SetFontObject(font) end
      r.timer:SetSize(place.time.w, place.time.h)
      r.timer:SetJustifyH(place.time.align)
      r.timer:SetJustifyV(bar and "TOP" or "MIDDLE")
      At(r.timer, place.time)
    end
    r.timer:SetShown(place.time ~= nil)
    PaintRow(r, row)
    r:Show()
    layout[i] = entry
  end
  for i = #rows + 1, #rowFrames do rowFrames[i]:Hide() end
  board:SetSize(g.width, g.height)
end

-- Colours, counts, cooldowns and times of the board as it stands (any time, also in combat): rows and icons that
-- came or went (a priest joined: no Spirit row) wait for the next Render
function UI.Update(rows)
  lastRows = rows
  local byKey = {}
  for _, row in ipairs(rows) do byKey[row.key] = row end
  for i, entry in ipairs(layout) do
    local row, r = byKey[entry.key], rowFrames[i]
    if row and r then
      local byId = {}
      for _, cell in ipairs(row.cells) do byId[cell.id] = cell end
      for j, id in ipairs(entry.ids) do
        local b = r.cells[j]
        if b and byId[id] then
          b.cell = byId[id]
          Paint(b, row)
        end
      end
      PaintRow(r, row)
    end
  end
end

-- Times left tick down once a second
local elapsed = 0
board:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + (delta or 0)
  if elapsed < 1 then return end
  elapsed = 0
  for i = 1, #layout do
    local r = rowFrames[i]
    if r and r.row then PaintTime(r) end
  end
end)

function UI.Show()
  Place()
  board:Show()
end

function UI.Hide()
  board:Hide()
end

function UI.IsShown()
  return board:IsShown() == true
end

-- The board's size (the options' slider): at once out of combat, else with the next render after it
function UI.SetScale(value)
  if InCombat() then
    if ns.Events then ns.Events.RenderAfterCombat() end
    return
  end
  if board.SetScale then board:SetScale(value) end
end

function UI.ResetPosition()
  ns.Char().point = nil
  if not InCombat() then Place() end
end

-- Every icon button there is (tests)
function UI.Cells()
  return allCells
end
