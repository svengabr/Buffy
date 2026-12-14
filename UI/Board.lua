-- The board: one row per stacking group (status · name · icons · time left), or in the compact view one icon
-- per row. Every icon is a secure button: a left click uses the item like from the bags (oils, stones and
-- poisons go straight onto the row's hand), a right click pins it for the compact view.
-- Secure buttons cannot change in combat: Render (layout, attributes, size) only runs outside of it; Update
-- (colours, counts, cooldowns, times) runs any time. Show and Hide come only from Game/Events.lua.
local _, ns = ...
local W = ns.Widgets

local UI = {}
ns.UI = UI

local ICON, GAP, ROW_GAP, PAD = 30, 4, 6, 10
local STATUS, LABEL_W, TIMER_W, HEADER_H = 16, 132, 44, 26
-- the compact column: smaller icons, the time left written on the icon instead of beside it
local SIZES = {
  full = { icon = ICON, gap = GAP, rowGap = ROW_GAP, pad = PAD, status = STATUS, header = HEADER_H, button = 18 },
  compact = { icon = 32, gap = 0, rowGap = 4, pad = 6, status = 14, header = 21, button = 16 },
}
local function Sizes() return ns.Char().compact and SIZES.compact or SIZES.full end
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

local function StartMove()
  if not ns.Char().locked and not InCombat() then board:StartMoving() end
end
local function StopMove()
  if InCombat() then return end -- (a protected frame cannot be moved in combat; it stays where it is)
  board:StopMovingOrSizing()
  local point, _, relPoint, x, y = board:GetPoint()
  ns.Char().point = { point, relPoint, x, y }
end
board:SetScript("OnDragStart", StartMove)
board:SetScript("OnDragStop", StopMove)

local function Place()
  local point = ns.Char().point
  board:ClearAllPoints()
  if type(point) == "table" and point[1] then
    board:SetPoint(point[1], UIParent, point[2], point[3], point[4])
  else
    board:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  end
  local scale = tonumber(ns.Char().scale)
  if scale and board.SetScale then board:SetScale(scale) end
end

local specText = W.Text(board, "GameFontNormalSmall", "")
specText:SetPoint("TOPLEFT", PAD, -8)
specText:SetJustifyH("LEFT")

-- Full or compact view; the top right corner stays where it is
local sizeButton = ns.CreateFrame("Button", nil, board)
sizeButton:SetSize(18, 18)
sizeButton:SetPoint("TOPRIGHT", -6, -5)
local function SizeArrows()
  local base = ns.Char().compact and "Interface\\Buttons\\UI-SpellbookIcon-NextPage-" or
    "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
  sizeButton:SetNormalTexture(base .. "Up")
  sizeButton:SetPushedTexture(base .. "Down")
  sizeButton:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
end
sizeButton:SetScript("OnClick", function()
  GameTooltip:Hide()
  if InCombat() then return end
  local char = ns.Char()
  local right, top = board:GetRight(), board:GetTop()
  char.compact = not char.compact or nil
  if right and top then
    board:ClearAllPoints()
    board:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
    char.point = { "TOPRIGHT", "BOTTOMLEFT", right, top }
  end
  if lastRows then UI.Render(lastRows, lastSpec) end
end)
sizeButton:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(ns.Char().compact and ns.L.SIZE_BIG or ns.L.SIZE_SMALL)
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
  if not ns.Char().compact then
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
  -- the time left on the icon (compact view)
  b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.time:SetPoint("TOP", 0, -1)
  b.time:SetText("")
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
    if button ~= "RightButton" or ns.Char().compact then return end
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
  b.time:SetText("")
  local missing = cell.count == 0 and not cell.active
  b.icon:SetDesaturated(missing)
  b.icon:SetAlpha(missing and 0.45 or 1)
  b.count:SetText(cell.count > 0 and tostring(cell.count) or "")
  b.glow:SetShown(cell.active == true)
  b.clash:SetShown(cell.clash ~= nil and #cell.clash > 0)
  b.partial:SetShown(cell.partial ~= nil and #cell.partial > 0)
  b.pin:SetShown(not ns.Char().compact and (ns.Char().pins or {})[row.key] == cell.id)
  local cd = row.cooldown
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
  r = ns.CreateFrame("Frame", nil, board)
  r:SetHeight(ICON)
  r.status = r:CreateTexture(nil, "ARTWORK")
  r.status:SetSize(STATUS, STATUS)
  r.status:SetPoint("LEFT", 0, 0)
  r.label = W.Text(r, "GameFontHighlightSmall", "")
  r.label:SetPoint("LEFT", r.status, "RIGHT", 6, 0)
  r.label:SetWidth(LABEL_W - 8)
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  r.timer = W.Text(r, "GameFontHighlightSmall", "")
  r.timer:SetJustifyH("LEFT")
  -- the status and name answer the mouse (tooltip) and let the board be dragged
  r.hit = ns.CreateFrame("Button", nil, r)
  r.hit:SetPoint("TOPLEFT")
  r.hit:SetPoint("BOTTOMLEFT")
  r.hit:RegisterForDrag("LeftButton")
  r.hit:SetScript("OnDragStart", StartMove)
  r.hit:SetScript("OnDragStop", StopMove)
  r.hit:SetScript("OnEnter", RowTooltip)
  r.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r.cells = {}
  rowFrames[i] = r
  return r
end

-- The icon of a row in the compact view: the pinned one, else the first carried or active, else the first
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

-- The time left: beside the icons, or in the compact view on the one icon
local function PaintTime(r)
  local text = r.row and TimeText(r.row) or ""
  if ns.Char().compact then
    r.timer:SetText("")
    if r.cells[1] then r.cells[1].time:SetText(text) end
  else
    r.timer:SetText(text)
  end
end

local function PaintRow(r, row)
  r.row = row
  local mark = STATUS_TEX[row.status]
  if mark then r.status:SetTexture(mark) end
  r.status:SetShown(mark ~= nil)
  PaintTime(r)
end

-- Builds the board anew (outside of combat only)
function UI.Render(rows, specKey)
  lastRows, lastSpec = rows, specKey
  if InCombat() then return end
  local L, char = ns.L, ns.Char()
  local scale = tonumber(char.scale)
  if scale and board.SetScale then board:SetScale(scale) end
  local compact = char.compact == true
  local m = Sizes()
  SizeArrows()
  sizeButton:SetSize(m.button, m.button)
  sizeButton:ClearAllPoints()
  sizeButton:SetPoint("TOPRIGHT", compact and -3 or -6, compact and -3 or -5)
  cog:SetSize(m.button, m.button)
  local spec = specKey and ns.Data.SPECS[specKey]
  specText:SetText(spec and (char.forcedSpec and L.SPEC_FORCED or L.SPEC_AUTO):format(L["SPEC_" .. specKey]) or L.NO_SPEC)
  specText:SetShown(not compact)
  layout = {}
  local widest = 1
  for i, row in ipairs(rows) do
    local r = GetRow(i)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", m.pad, -(m.header + (i - 1) * (m.icon + m.rowGap)))
    r:SetPoint("RIGHT", -m.pad, 0)
    r:SetHeight(m.icon)
    r.status:SetSize(m.status, m.status)
    r.label:SetText(L["ROW_" .. row.key])
    r.label:SetShown(not compact)
    r.hit:SetWidth(compact and m.status or m.status + LABEL_W)
    local shown = compact and { CompactCell(row) } or row.cells
    widest = math.max(widest, #shown)
    local left = m.status + (compact and 2 or 4 + LABEL_W)
    local hand = HandOf(row.key)
    local entry = { key = row.key, ids = {} }
    for j, cell in ipairs(shown) do
      local b = r.cells[j] or CreateCell(r)
      r.cells[j] = b
      b:ClearAllPoints()
      b:SetSize(m.icon, m.icon)
      b.glow:SetSize(m.icon * 1.8, m.icon * 1.8)
      b:SetPoint("LEFT", left + (j - 1) * (m.icon + m.gap), 0)
      b:SetAttribute("type1", "item")
      b:SetAttribute("item1", "item:" .. cell.id)
      b:SetAttribute("target-slot1", hand and HAND_SLOT[hand] or nil)
      b.cell, b.rowKey = cell, row.key
      Paint(b, row)
      b:Show()
      entry.ids[j] = cell.id
    end
    for j = #shown + 1, #r.cells do r.cells[j]:Hide() end
    r.timer:ClearAllPoints()
    r.timer:SetPoint("LEFT", left + #shown * (m.icon + m.gap) + 2, 0)
    PaintRow(r, row)
    r:Show()
    layout[i] = entry
  end
  for i = #rows + 1, #rowFrames do rowFrames[i]:Hide() end
  local height = m.header + #rows * (m.icon + m.rowGap) - m.rowGap + m.pad
  if compact then
    board:SetSize(m.pad * 2 + m.status + 2 + m.icon, height)
  else
    local width = m.pad * 2 + m.status + 4 + LABEL_W + widest * (m.icon + m.gap) + TIMER_W
    board:SetSize(math.max(width, 220), height + 4)
  end
end

-- Colours, counts, cooldowns and times of the board as it stands (any time, also in combat): a row whose key
-- or icons no longer match waits for the next Render
function UI.Update(rows)
  lastRows = rows
  for i, row in ipairs(rows) do
    local entry, r = layout[i], rowFrames[i]
    if entry and r and entry.key == row.key then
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
