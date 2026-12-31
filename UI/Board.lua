-- The board: a panel beside the character frame, right of its side tabs (Core/Layout.lua). It shows and hides with
-- the character frame and can be folded into a slim handle. Every icon is a secure button: a left click uses the
-- item like from the bags (oils, stones and poisons go straight onto the row's hand).
-- Edit mode: drag an icon left or right (left is the first choice), hide it with the cross, add an item with the
-- plus (a name search, an item dropped onto it from the bags, or a shift-click while the search box has focus).
-- The changes hold per spec for every character (Core/Custom.lua, BuffyDB.custom).
-- Secure buttons cannot change in combat: Render (layout, attributes, size) only runs outside of it; Update
-- (colours, counts, cooldowns, times) runs any time. The panel is hidden in combat; Game/Events.lua decides when
-- it shows. Opened in combat, a second board shows in its place (UI.combat): the same rows, drawn by the same code,
-- with plain icons to look at, which the game lets addons show then.
local _, ns = ...
local W = ns.Widgets

local UI = {}
ns.UI = UI

local Layout = ns.Layout
local HAND_SLOT = { MH = 16, OH = 17 }
local STATUS_TEX = { active = W.ICON_YES, ready = W.ICON_WAIT, missing = W.ICON_NO }
local PARTIAL_TEX = "Interface\\COMMON\\Indicator-Yellow"
local CLASH_TEX = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local COG = "Interface\\Scenarios\\ScenarioIcon-Interact"
local PEN = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"
local NUMBER_FONT = "Fonts\\ARIALN.TTF"
local SOON = 600 -- seconds left from which a time turns orange

-- colours carry state only: green up, yellow carried but not used, red missing, orange running out, blue own item
local C = {
  up = { 0.31, 0.86, 0.31 }, bags = { 1, 0.82, 0.29 }, missing = { 1, 0.35, 0.29 }, soon = { 1, 0.52, 0.05 },
  own = { 0.5, 0.77, 1 }, text = { 0.96, 0.94, 0.89 }, soft = { 0.79, 0.75, 0.67 }, dim = { 0.6, 0.56, 0.48 },
  brass = { 0.79, 0.64, 0.29 }, line = { 0.23, 0.2, 0.14 }, slot = { 0.3, 0.26, 0.19 },
}

local allCells, layout = {}, {}
local lastRows, lastSpec
local editing = false
-- The redraw after an edit: Game/Events.lua reads the game and builds the rows anew
local function Draw()
  if ns.Events and ns.Events.Redraw then
    ns.Events.Redraw()
  elseif lastRows then
    UI.Render(lastRows, lastSpec)
  end
end

local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end
local function Now() return ns.Try(rawget(_G, "GetTime")) or 0 end
local function Staged() return ns.Shots ~= nil and ns.Shots.staged == true end
local function Host() return rawget(_G, "CharacterFrame") end

function UI.FormatTime(seconds)
  seconds = math.max(0, math.floor(seconds or 0))
  if seconds >= 3600 then return ("%dh %dm"):format(seconds / 3600, (seconds % 3600) / 60) end
  if seconds >= 60 then return ("%dm"):format(seconds / 60) end
  return ("%ds"):format(seconds)
end

local function HandOf(rowKey)
  return rowKey:match("_(MH)$") or rowKey:match("_(OH)$")
end

local function Entry(id) return ns.Data.ITEMS[id] or {} end

-- The picture of an item, or of a spell of Data/Items.lua (a shaman's weapon imbue)
function UI.IconOf(id)
  local spells = Entry(id).spells
  local icon
  if spells then icon = ns.Try(C_Spell and C_Spell.GetSpellTexture, spells[1]) else icon = ns.Try(C_Item and C_Item.GetItemIconByID, id) end
  return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- The number on an icon (ammo runs into the thousands, wider than the icon)
function UI.CountText(cell)
  if cell.cast or cell.count == 0 then return "" end
  return cell.count >= 1000 and ("%dk"):format(cell.count / 1000) or tostring(cell.count)
end

-- Whether a click uses nothing up: an imbue to cast, ammo to put in its slot
function UI.Free(cell)
  return cell.cast ~= nil or Entry(cell.id).ammo ~= nil
end

local function ItemName(id)
  local spells = Entry(id).spells
  if spells then return ns.Try(C_Spell and C_Spell.GetSpellName, spells[1]) or ("spell:" .. spells[1]) end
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

local function Color(region, c, a)
  if region.SetTextColor then region:SetTextColor(c[1], c[2], c[3], a or 1) else region:SetVertexColor(c[1], c[2], c[3], a or 1) end
end

UI.COLORS = C -- (UI/Preview.lua)

-- The player's changes of every spec (Core/Custom.lua)
function UI.CustomDB()
  local account = ns.Account()
  account.custom = account.custom or {}
  return account.custom
end

---------------------------------------------------------------------------------------------------------
-- The panel and its handle
---------------------------------------------------------------------------------------------------------

local board = W.Box(UIParent, 0.055, 0.75)
UI.frame = board
-- What is drawn on a board: the panel's, and that of the board to look at in combat (view, below)
local main = { frame = board, rows = {}, sections = {}, strips = {} }
board:SetSize(250, 420)
board:SetFrameStrata("MEDIUM")
board:EnableMouse(true)
board:SetMovable(true)
board:Hide()

-- folded: a slim handle at the character frame's edge (not secure: it may show in combat)
local handle = ns.CreateFrame("Button", nil, UIParent)
UI.handle = handle
handle:SetSize(22, 86)
handle:SetFrameStrata("MEDIUM")
handle:Hide()
do
  local back = handle:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.055, 0.047, 0.033, 0.95)
  local edge = handle:CreateTexture(nil, "BORDER")
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  edge:SetColorTexture(C.brass[1], C.brass[2], C.brass[3], 0.6)
  back:SetDrawLayer("ARTWORK")
  local logo = handle:CreateTexture(nil, "OVERLAY")
  logo:SetSize(16, 16)
  logo:SetPoint("TOP", 0, -5)
  logo:SetTexture(W.LOGO)
  logo:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  handle.count = W.Text(handle, "GameFontHighlightSmall", "")
  handle.count:SetPoint("TOP", logo, "BOTTOM", 0, -6)
  handle.count:SetJustifyH("CENTER")
  local arrow = handle:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(18, 18)
  arrow:SetPoint("BOTTOM", 0, 4)
  arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
  handle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
end

-- The board as a window of its own (Options -> Layout) in place of beside the character frame: opened with /buffy or
-- the minimap button, moved by dragging it (char.window = "free")
function UI.Detached()
  return ns.Char().window == "free" and not Staged()
end

-- Dragging the window. Its top right corner is what is kept: the fold arrow stays where it is when the size changes.
local moving = false
local function StopMove()
  if not moving then return end
  moving = false
  if InCombat() then return end
  board:StopMovingOrSizing()
  local right, top, screenRight, screenTop = board:GetRight(), board:GetTop(), UIParent:GetRight(), UIParent:GetTop()
  if right and top and screenRight and screenTop then
    ns.Char().freePoint = { right - screenRight, top - screenTop }
  end
  UI.Place()
end
local function StartMove()
  if moving or not UI.Detached() or ns.Char().freeLocked or InCombat() then return end
  moving = true
  board:StartMoving()
end
local function Movable(frame)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", StartMove)
  frame:SetScript("OnDragStop", StopMove)
end
Movable(board)

-- Where a board (or its handle, dy lower) goes: its own place as a free window, else right of the character frame's
-- side tabs, its top level with the frame's
local function PlaceFrame(f, dy)
  f:ClearAllPoints()
  local host = Host()
  if UI.Detached() then
    if f == handle then return end -- (the free window has none)
    local point = ns.Char().freePoint
    if type(point) == "table" and tonumber(point[1]) and tonumber(point[2]) then
      f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", point[1], point[2])
    else
      f:SetPoint("TOPRIGHT", UIParent, "CENTER", 200, 260)
    end
    f:SetFrameStrata("MEDIUM")
  elseif Staged() or not host then
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  elseif not ns.Try(host.GetRight, host) then
    -- (the character frame was never open, so it has no place yet: where the game puts it, left on the screen)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16 + (ns.Try(host.GetWidth, host) or 640) + 50, -104 + dy)
  else
    -- (the side tabs stick out of the frame's right edge; their width depends on the client's art)
    local tab, gap = rawget(_G, "CharacterFrameModeTab1"), 4
    local hostRight = ns.Try(host.GetRight, host)
    local tabRight = tab and ns.Try(tab.IsVisible, tab) and ns.Try(tab.GetRight, tab)
    if hostRight and tabRight and tabRight > hostRight then
      local ratio = (ns.Try(tab.GetEffectiveScale, tab) or 1) / (ns.Try(f.GetEffectiveScale, f) or 1)
      gap = gap + (tabRight - hostRight) * ratio
    end
    f:SetPoint("TOPLEFT", host, "TOPRIGHT", gap, dy)
    local strata = ns.Try(host.GetFrameStrata, host)
    if strata then f:SetFrameStrata(strata) end
  end
end

local function Place()
  board:SetClampedToScreen(UI.Detached())
  PlaceFrame(board, 0)
  PlaceFrame(handle, -2)
  -- (no frame scale for the size from the options: it would put text between pixels and blur it, Core/Layout.lua;
  -- only the screenshot stage zooms)
  local scale = Staged() and ns.Shots.ZOOM or 1
  if board.SetScale then board:SetScale(scale) end
  if handle.SetScale then handle:SetScale(scale) end
end
UI.Place = Place

-- The height to fill: the character frame's (in the panel's own scale)
local function HostHeight()
  local host = Host()
  if Staged() or not host then return 520 end
  local h = ns.Try(host.GetHeight, host) or 520
  if h < 300 then h = 520 end -- (not laid out yet)
  local mine, theirs = ns.Try(board.GetEffectiveScale, board) or 1, ns.Try(host.GetEffectiveScale, host) or 1
  return h * theirs / mine
end

-- The size from the options (a little larger by default): a factor on every measure and font, not a frame scale
UI.DEFAULT_SCALE, UI.MIN_SCALE, UI.MAX_SCALE = Layout.SIZE, Layout.SIZE_MIN, Layout.SIZE_MAX
function UI.Scale()
  return Layout.Size(ns.Char().scale)
end

-- The spacing from the options (0.4.x had one, the vertical one)
function UI.Spacing()
  local char = ns.Char()
  if char.spacing ~= nil then char.spacingY, char.spacing = char.spacingY or char.spacing, nil end
  return Layout.SpacingX(char.spacingX), Layout.SpacingY(char.spacingY)
end

-- A font string at the size from the options: the font of a game font object, its size times the factor
-- (setting one file drops the game's per-alphabet fonts, so a language in another script needs its own file)
local function Font(region, object, size)
  local font = type(object) == "string" and rawget(_G, object) or nil
  local file, base, flags
  if font and font.GetFont then file, base, flags = font:GetFont() end
  if type(object) == "table" then file, base, flags = object[1], object[2], object[3] end
  -- (words only; the number fonts show digits)
  if file and font and object:find("^GameFont") then file = ns.Locale.FontFile(file) end
  if file and base and region.SetFont then pcall(region.SetFont, region, file, math.floor(base * size + 0.5), flags or "") end
end
UI.Font = Font

-- The size and the spacing changed in the options: at once out of combat, else after the fight
function UI.SetLook()
  if InCombat() or not (board:IsShown() or handle:IsShown()) then return end
  Place()
  Draw()
end

-- Folding in two steps: nil open, "compact" one icon per row (as the old column), "handle" only a slim handle. The free
-- window has its own state and no handle: it is closed instead.
function UI.FoldLevel()
  local char = ns.Char()
  if UI.Detached() then return char.freeFold == "compact" and "compact" or nil end
  if char.folded == true then char.folded, char.fold = nil, "handle" end -- (0.4.0 knew only the handle)
  if char.fold ~= "compact" and char.fold ~= "handle" then char.fold = nil end
  return char.fold
end
function UI.Folded() return UI.FoldLevel() == "handle" end
function UI.Compact() return UI.FoldLevel() == "compact" end

---------------------------------------------------------------------------------------------------------
-- Header, strip, footer, edit bar
---------------------------------------------------------------------------------------------------------

local head = ns.CreateFrame("Frame", nil, board)
head:EnableMouse(true)
Movable(head)
head:SetPoint("TOPLEFT", 4, -4)
head:SetPoint("TOPRIGHT", -4, -4)
head:SetHeight(28) -- (set again with the size, UI.Render)
do
  local back = head:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.1, 0.088, 0.06, 0.9)
  local line = head:CreateTexture(nil, "BORDER")
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(1)
  line:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
end

local specText = W.Text(head, "GameFontNormalSmall", "")
specText:SetPoint("TOPLEFT", 6, -4)
specText:SetWordWrap(false)
local originText = W.Text(head, "GameFontDisableSmall", "")
originText:SetPoint("TOPLEFT", specText, "BOTTOMLEFT", 0, -2)
originText:SetWordWrap(false)

local function HeadButton(texture, onClick, title, text)
  local b = ns.CreateFrame("Button", nil, head)
  b:SetSize(18, 18)
  b:SetNormalTexture(W.TextureExists(texture) and texture or "Interface\\Buttons\\UI-OptionsButton")
  b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  b:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    onClick(self)
  end)
  W.Tooltip(b, title, text)
  return b
end

local fold = HeadButton("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", function() UI.FoldStep() end,
  function() return ns.L.FOLD end, function()
    return UI.Detached() and ns.L.FOLD_TIP_FREE or UI.Compact() and ns.L.FOLD_TIP_COMPACT or ns.L.FOLD_TIP
  end)
UI.fold = fold
fold:SetPoint("RIGHT", -2, 0)
-- (the free window: closes it)
local close = HeadButton("Interface\\Buttons\\UI-Panel-MinimizeButton-Up", function() ns.Events.Hide("manual") end,
  function() return ns.L.CLOSE end, function() return ns.L.CLOSE_TIP end)
UI.close = close
close:SetPoint("RIGHT", -2, 0)
close:Hide()
-- (compact: back to the whole board)
local expand = HeadButton("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", function() UI.SetFold(nil) end,
  function() return ns.L.UNFOLD end)
UI.expand = expand
expand:SetPoint("RIGHT", fold, "LEFT", -2, 0)
expand:Hide()
local cog = HeadButton(COG, function() if UI.ToggleOptions then UI.ToggleOptions() end end,
  function() return ns.L.OPTIONS_TITLE end)
UI.cog = cog
cog:SetPoint("RIGHT", fold, "LEFT", -2, 0)
-- Edit: a framed button with the game's pencil (the note icon before was not read as a button), gold while editing
local pen = ns.CreateFrame("Button", nil, head)
UI.pen = pen
pen:SetSize(24, 20)
pen:SetPoint("RIGHT", cog, "LEFT", -4, 0)
local penBack = pen:CreateTexture(nil, "BACKGROUND")
penBack:SetAllPoints()
penBack:SetColorTexture(0.16, 0.14, 0.09, 1)
local penOn = pen:CreateTexture(nil, "BORDER")
penOn:SetAllPoints()
penOn:SetColorTexture(1, 0.82, 0, 0.45)
penOn:Hide()
pen.icon = pen:CreateTexture(nil, "ARTWORK")
pen.icon:SetSize(14, 14)
pen.icon:SetPoint("CENTER")
local atlases = rawget(_G, "C_Texture") or {}
if ns.Try(atlases.GetAtlasInfo, "Pencil-Icon") then pen.icon:SetAtlas("Pencil-Icon") else pen.icon:SetTexture(PEN) end
pen:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
pen:SetScript("OnClick", function()
  GameTooltip:Hide()
  UI.SetEditing(not editing)
end)
W.Tooltip(pen, function() return ns.L.EDIT end, function() return ns.L.EDIT_TIP end)

-- "4/14 active" on one line, the label on the number's baseline
local countLabel = W.Text(head, "GameFontDisableSmall", "")
countLabel:SetPoint("RIGHT", pen, "LEFT", -8, -2)
countLabel:SetWordWrap(false)
local countText = head:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
countText:SetWordWrap(false)
specText:SetPoint("RIGHT", countText, "LEFT", -6, 0)
originText:SetPoint("RIGHT", countText, "LEFT", -6, 0)

local footer = W.Text(board, "GameFontDisableSmall", "")
footer:SetJustifyH("LEFT")

-- edit mode: the hint and its buttons, in place of the strip
local editBar = ns.CreateFrame("Frame", nil, board)
editBar:Hide()
do
  local back = editBar:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.14, 0.12, 0.07, 0.95)
end
editBar.text = W.Text(editBar, "GameFontHighlightSmall", "")
editBar.text:SetPoint("TOPLEFT", 6, -4)
editBar.text:SetPoint("TOPRIGHT", -6, -4)
editBar.text:SetJustifyV("TOP")
editBar.done = W.Button(editBar, "", function() UI.SetEditing(false) end, 60, { small = true })
editBar.done:SetPoint("BOTTOMRIGHT", -4, 3)
editBar.done:SetHeight(18)
editBar.reset = W.Button(editBar, "", function()
  if lastSpec then ns.Custom.Reset(UI.CustomDB(), lastSpec) end
  Draw()
end, 80, { small = true })
editBar.reset:SetPoint("RIGHT", editBar.done, "LEFT", -4, 0)
editBar.reset:SetHeight(18)

local function Strip(p, i)
  local s = p.strips[i]
  if not s then
    s = p.frame:CreateTexture(nil, "ARTWORK")
    p.strips[i] = s
  end
  return s
end

local function Section(p, i)
  local s = p.sections[i]
  if s then return s end
  s = { label = W.Text(p.frame, "GameFontNormalSmall", ""), line = p.frame:CreateTexture(nil, "BORDER") }
  Color(s.label, C.brass)
  s.line:SetHeight(1)
  s.line:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  p.sections[i] = s
  return s
end

---------------------------------------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------------------------------------

local function CellTooltip(self)
  local cell = self.cell
  if not cell then return end
  local item = ns.Data.ITEMS[cell.id]
  local L = ns.L
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if cell.cast then
    pcall(GameTooltip.SetSpellByID, GameTooltip, cell.cast)
  elseif not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, cell.id)) then
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. cell.id)
  end
  GameTooltip:AddLine(" ")
  if editing then
    GameTooltip:AddLine(L.EDIT_CELL_TIP:format(self.index or 1), 1, 0.82, 0, true)
    if cell.own then GameTooltip:AddLine(L.OWN_ITEM, C.own[1], C.own[2], C.own[3]) end
    GameTooltip:Show()
    return
  end
  if cell.cast then
    GameTooltip:AddLine(self.viewOnly and L.COMBAT_VIEW_ONLY or L.CLICK_CAST, 0.4, 0.8, 1)
  elseif cell.count > 0 then
    GameTooltip:AddLine(L.IN_BAGS:format(cell.count), 1, 1, 1)
    local hand = HandOf(self.rowKey)
    if self.viewOnly then
      GameTooltip:AddLine(L.COMBAT_VIEW_ONLY, 0.7, 0.7, 0.7, true)
    else
      GameTooltip:AddLine(hand and L.CLICK_APPLY:format(L["HAND_" .. hand]) or L.CLICK_USE, 0.4, 0.8, 1)
    end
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
  if cell.own then GameTooltip:AddLine(L.OWN_ITEM, C.own[1], C.own[2], C.own[3]) end
  if item and item.zone then GameTooltip:AddLine(L.ZONE_NOTE, 0.7, 0.7, 0.7, true) end
  if (ns.Try(rawget(_G, "UnitLevel"), "player") or 60) < 60 then GameTooltip:AddLine(L.LEVEL_NOTE, 0.6, 0.6, 0.6, true) end
  if not cell.cast then GameTooltip:AddLine(L.SHIFT_SEARCH, 0.4, 0.8, 1) end
  GameTooltip:Show()
end

-- Shift-click: with the auction house open, Auctionator searches for the item (exact name); otherwise the
-- game's own shift-click (the item's link into the chat line, or into Blizzard's auction house search)
local function Shown(name)
  local frame = rawget(_G, name)
  return type(frame) == "table" and ns.Try(frame.IsShown, frame) == true
end

function UI.SearchOrLink(id)
  if Entry(id).spells then return end
  local Ci = rawget(_G, "C_Item") or {}
  local name, link = ns.Try(Ci.GetItemInfo, id)
  name = ns.Try(Ci.GetItemNameByID, id) or name
  local auctionator = rawget(_G, "Auctionator")
  local search = type(auctionator) == "table" and type(auctionator.API) == "table" and type(auctionator.API.v1) == "table"
    and auctionator.API.v1.MultiSearchExact
  if name and search and (Shown("AuctionHouseFrame") or Shown("AuctionFrame")) then
    ns.SafeCall(search, ns.ADDON, { name })
    return
  end
  if link then ns.Try(rawget(_G, "HandleModifiedItemClick"), link) end
end

-- A 1 px frame in a colour around an icon
local EDGES = { -- { from, x, y, to, x, y, horizontal }
  { "TOPLEFT", -1, 1, "TOPRIGHT", 1, 1, true }, { "BOTTOMLEFT", -1, -1, "BOTTOMRIGHT", 1, -1, true },
  { "TOPLEFT", -1, 1, "BOTTOMLEFT", -1, -1, false }, { "TOPRIGHT", 1, 1, "BOTTOMRIGHT", 1, -1, false },
}
local function Frame(b)
  local edges = {}
  for i, e in ipairs(EDGES) do
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetPoint(e[1], e[2], e[3])
    t:SetPoint(e[4], e[5], e[6])
    if e[7] then t:SetHeight(1) else t:SetWidth(1) end
    edges[i] = t
  end
  return edges
end

local function SetFrame(b, c, a)
  for _, t in ipairs(b.edges) do t:SetColorTexture(c[1], c[2], c[3], a or 1) end
end

UI.EdgesOf, UI.SetEdges = Frame, SetFrame -- (UI/Ready.lua)

local Drag -- the edit mode's dragging (below)

-- What every icon has: the picture, cooldown, count, frame and marks
local function DressCell(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.cd = ns.CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints()
  -- (the swipe only: the game's countdown numbers run into each other on small icons; the right column has the time)
  if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.count:SetPoint("BOTTOMRIGHT", 0, 1)
  b.edges = Frame(b)
  b.clash = b:CreateTexture(nil, "OVERLAY")
  b.clash:SetTexture(CLASH_TEX)
  b.clash:SetSize(12, 12)
  b.clash:SetPoint("TOPRIGHT", 3, 3)
  b.partial = b:CreateTexture(nil, "OVERLAY")
  b.partial:SetTexture(PARTIAL_TEX)
  b.partial:SetSize(9, 9)
  b.partial:SetPoint("TOPLEFT", -2, 2)
  b.own = b:CreateTexture(nil, "OVERLAY")
  b.own:SetSize(5, 5)
  b.own:SetPoint("TOPLEFT", 0, 0)
  b.own:SetColorTexture(C.own[1], C.own[2], C.own[3], 1)
end

-- An icon to look at (the board in combat): no secure button; shift-click still searches or links
local function CreateViewCell(parent)
  local b = ns.CreateFrame("Button", nil, parent)
  b.viewOnly = true
  DressCell(b)
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnEnter", CellTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    if self.cell and ns.Try(rawget(_G, "IsShiftKeyDown")) then UI.SearchOrLink(self.cell.id) end
  end)
  return b
end

local function CreateCell(parent)
  local b = ns.CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown")
  -- shift + left click is Buffy's own (auction house search): a type without a handler, so the secure code
  -- does nothing and the item is not used
  b:SetAttribute("shift-type1", "buffysearch")
  DressCell(b)
  -- edit mode: the place in the row, and a cross that hides the icon
  b.rank = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.rank:SetPoint("TOPLEFT", 1, -1)
  Color(b.rank, { 1, 0.82, 0 })
  -- (only on the icon under the mouse, inside its corner: on every icon the crosses ran into the neighbours)
  b.remove = ns.CreateFrame("Button", nil, b)
  b.remove:SetSize(11, 11)
  b.remove:SetPoint("TOPRIGHT", 3, 3)
  b.remove:SetNormalTexture(CLASH_TEX)
  b.remove:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  b.remove:SetScript("OnClick", function() UI.RemoveCell(b) end)
  W.Tooltip(b.remove, function() return ns.L.EDIT_REMOVE end)
  b.remove:HookScript("OnLeave", function(self)
    if not ns.Try(b.IsMouseOver, b) then self:Hide() end
  end)
  b.remove:Hide()
  b:SetScript("OnEnter", function(self)
    if editing and self.row and #self.row.cells > 1 then self.remove:Show() end
    CellTooltip(self)
  end)
  b:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
    if not ns.Try(self.remove.IsMouseOver, self.remove) then self.remove:Hide() end
  end)
  -- A drag never uses the item: the game uses it on the release, and a drag that starts cancels that click. To be sure,
  -- the item leaves the button while a drag runs outside of edit mode (out of combat only: the panel is hidden in it).
  b:SetScript("OnDragStart", function(self)
    if editing then return Drag.Start(self) end
    if not InCombat() then self:SetAttribute("type1", nil) end
    self.dragging = true
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.L.DRAG_NEEDS_EDIT, 1, 0.82, 0, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnDragStop", function(self)
    Drag.Stop(self)
    if self.dragging then
      self.dragging = nil
      GameTooltip:Hide()
      -- (after the release's click has passed)
      C_Timer.After(0, function() if not InCombat() then UI.Arm(self) end end)
    end
  end)
  -- shift + left click: auction house search or chat link; in edit mode a right click hides the icon
  b:HookScript("OnClick", function(self, button, down)
    if down or not self.cell then return end
    if editing then
      if button == "RightButton" then UI.RemoveCell(self) end
      return
    end
    if button ~= "LeftButton" then return end
    if ns.Try(rawget(_G, "IsShiftKeyDown")) then
      UI.SearchOrLink(self.cell.id)
    elseif UI.Locked() and not UI.Free(self.cell) then
      UI.AskFirstUse(self.cell.id)
    end
  end)
  allCells[#allCells + 1] = b
  return b
end

local Wanted = ns.Board.Wanted

-- Colours, count, frame, marks and cooldown of an icon (safe in combat)
local function Paint(b, row, j)
  local cell = b.cell
  b.icon:SetTexture(UI.IconOf(cell.id))
  local missing = cell.count == 0 and not cell.active
  b.icon:SetDesaturated(missing)
  b.icon:SetAlpha(missing and (editing and 0.7 or 0.45) or 1)
  b.count:SetText(not editing and UI.CountText(cell) or "")
  local want = not editing and Wanted(row) == j
  if cell.active and not editing then
    SetFrame(b, C.up)
  elseif want then
    SetFrame(b, row.status == "missing" and C.missing or C.bags)
  else
    SetFrame(b, C.slot)
  end
  b.clash:SetShown(not editing and cell.clash ~= nil and #cell.clash > 0)
  b.partial:SetShown(not editing and cell.partial ~= nil and #cell.partial > 0)
  b.own:SetShown(cell.own == true)
  if not b.viewOnly then
    b.rank:SetText(editing and tostring(j) or "")
    b.remove:SetShown(editing and #row.cells > 1 and ns.Try(b.IsMouseOver, b) == true)
  end
  local cd = cell.cooldown
  if not editing and cd and cd.duration and cd.duration > 0 then b.cd:SetCooldown(cd.start, cd.duration) else b.cd:Clear() end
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

local function CreateAdd(r)
  local add = ns.CreateFrame("Button", nil, r)
  add.back = add:CreateTexture(nil, "BACKGROUND")
  add.back:SetAllPoints()
  add.back:SetColorTexture(0.12, 0.1, 0.07, 0.9)
  add.edges = Frame(add)
  SetFrame(add, C.brass, 0.7)
  add.plus = add:CreateTexture(nil, "ARTWORK")
  add.plus:SetPoint("CENTER")
  add.plus:SetSize(12, 12)
  add.plus:SetTexture("Interface\\Buttons\\UI-PlusButton-Up")
  add:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  add:RegisterForClicks("LeftButtonUp")
  add:SetScript("OnClick", function(self) UI.AddTo(self) end)
  add:SetScript("OnReceiveDrag", function(self) UI.AddTo(self) end)
  W.Tooltip(add, function() return ns.L.EDIT_ADD end, function() return ns.L.EDIT_ADD_TIP end)
  return add
end

local function GetRow(p, i)
  local r = p.rows[i]
  if r then return r end
  -- a row spans the panel; everything in it is placed from the panel's top left (Core/Layout.lua)
  r = ns.CreateFrame("Frame", nil, p.frame)
  r:SetAllPoints(p.frame)
  r.over = ns.CreateFrame("Frame", nil, r)
  r.over:SetAllPoints(r)
  r.over:SetFrameLevel(r:GetFrameLevel() + 10)
  r.status = r.over:CreateTexture(nil, "OVERLAY")
  r.label = W.Text(r, "GameFontHighlightSmall", "")
  r.label:SetWordWrap(false)
  r.timer = W.Text(r.over, "GameFontHighlight", "")
  r.timer:SetJustifyH("RIGHT")
  if r.timer.SetFont then pcall(r.timer.SetFont, r.timer, NUMBER_FONT, 13, "") end
  r.tag = W.Text(r.over, "GameFontHighlightSmall", "")
  r.tag:SetJustifyH("RIGHT")
  r.hit = ns.CreateFrame("Button", nil, r)
  r.hit:SetScript("OnEnter", RowTooltip)
  r.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if not p.viewOnly then
    Movable(r.hit)
    r.add = CreateAdd(r)
  end
  r.cells = {}
  p.rows[i] = r
  return r
end

local function At(p, region, place, w, h)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", place.x, -place.y)
  if w then region:SetSize(w, h or w) end
end

local function Seconds(cd)
  if not (cd and cd.duration and cd.duration > 0) then return 0 end
  return math.max(0, cd.start + cd.duration - Now())
end

-- The right column: time left, "bags", "missing", a stock row's cooldown or "ready"
-- (compact board: the row's short name in place of "bags", "missing" and "ready", there being no name column)
local function PaintTime(r)
  local row, L = r.row, ns.L
  r.timer:SetText("")
  r.tag:SetText("")
  if not row or editing then return end
  local short = UI.Compact() and L["ROW_SHORT_" .. row.key] or nil
  if row.status == "stocked" then
    local left = Seconds(row.cooldown)
    if left > 0 then
      r.timer:SetText(("%d:%02d"):format(left / 60, left % 60))
      Color(r.timer, C.dim)
    else
      r.tag:SetText(short or L.TAG_STOCKED)
      Color(r.tag, C.dim)
    end
  elseif row.status == "active" then
    if row.expires then
      local left = row.expires - Now()
      r.timer:SetText(UI.FormatTime(left))
      Color(r.timer, left < SOON and C.soon or C.text)
    end
  elseif row.status == "ready" then
    r.tag:SetText(short or L.TAG_BAGS)
    Color(r.tag, C.bags)
  else
    r.tag:SetText(short or L.TAG_MISSING)
    Color(r.tag, C.missing)
  end
end

local function StatusColor(row)
  if row.status == "active" then
    return row.expires and row.expires - Now() < SOON and C.soon or C.up
  end
  return row.status == "ready" and C.bags or C.missing
end

local function PaintRow(r, row)
  r.row = row
  local mark = STATUS_TEX[row.status]
  if mark then r.status:SetTexture(mark) end
  r.status:SetShown(mark ~= nil)
  Color(r.label, row.status == "missing" and C.text or C.soft)
  PaintTime(r)
end

-- The count in the header and the strokes of the strip: the rows to keep up (not the stock)
local function Kept(rows)
  local kept = {}
  for _, row in ipairs(rows) do
    if row.status ~= "stocked" and ns.Data.GROUPS[row.groups[1]].kind ~= "stock" then kept[#kept + 1] = row end
  end
  return kept
end

local function PaintHead(rows)
  local kept, up = Kept(rows), 0
  for _, row in ipairs(kept) do if row.status == "active" then up = up + 1 end end
  countText:SetText(("%d|cff999080/%d|r"):format(up, #kept))
  handle.count:SetText(("%d\n|cff999080%d|r"):format(up, #kept))
  return kept
end

local function PaintStrip(p, rows, g)
  local kept = PaintHead(rows)
  if not g or not g.strip then
    for _, s in ipairs(p.strips) do s:Hide() end
    return
  end
  local x0, x1 = g.metrics.pad, g.width - g.metrics.pad
  local each = #kept > 0 and (x1 - x0 - (#kept - 1) * 2) / #kept or 0
  for i, row in ipairs(kept) do
    local s = Strip(p, i)
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", p.frame, "TOPLEFT", x0 + (i - 1) * (each + 2), -(g.strip.y + 2))
    s:SetSize(math.max(1, each), 3)
    local c = StatusColor(row)
    s:SetColorTexture(c[1], c[2], c[3], 1)
    s:Show()
  end
  for i = #kept + 1, #p.strips do p.strips[i]:Hide() end
end

-- The places of everything for these rows (Core/Layout.lua) at the size and spacing from the options
local function Measure(rows)
  local L, size, compact, free = ns.L, UI.Scale(), UI.Compact(), UI.Detached()
  local spacingX, spacingY = UI.Spacing()
  local counts, names = {}, {}
  for i, row in ipairs(rows) do
    counts[i] = { key = row.key, count = #row.cells }
    names[i] = L["ROW_" .. row.key]
  end
  -- the name column as wide as the longest name in the client's font (German names run longer)
  local labelWidth = math.ceil(W.FitWidth("GameFontHighlightSmall", names, 0, 0) * size) + 4
  -- (compact: the right column as wide as the longest short name)
  local shorts = {}
  for i, row in ipairs(rows) do shorts[i] = L["ROW_SHORT_" .. row.key] end
  local shortWidth = compact and math.ceil(W.FitWidth("GameFontHighlightSmall", shorts, 0, 0) * size) + 4 or nil
  local g = Layout.Panel(counts, { height = HostHeight(), free = free, edit = editing, labelWidth = labelWidth, shortWidth = shortWidth,
    size = size, spacingX = spacingX, spacingY = spacingY, compact = compact })
  return g, size, compact, free
end

local function DrawSections(p, g, size)
  local L, m = ns.L, g.metrics
  for i, section in ipairs(g.sections) do
    local s = Section(p, i)
    s.label:SetText(L["SECTION_" .. section.key])
    s.label:ClearAllPoints()
    Font(s.label, "GameFontNormalSmall", size)
    s.label:SetPoint("BOTTOMLEFT", p.frame, "TOPLEFT", m.pad, -(section.y + section.h - 2))
    s.line:ClearAllPoints()
    s.line:SetPoint("LEFT", s.label, "RIGHT", 6, 0)
    s.line:SetPoint("RIGHT", p.frame, "RIGHT", -m.pad, 0)
    s.label:Show()
    s.line:Show()
  end
  for i = #g.sections + 1, #p.sections do
    p.sections[i].label:Hide()
    p.sections[i].line:Hide()
  end
end

-- Draws the rows and returns which icons they show
local function DrawRows(p, rows, g, size, compact)
  local L, entries = ns.L, {}
  for i, row in ipairs(rows) do
    local r, place = GetRow(p, i), g.rows[i]
    Font(r.label, "GameFontHighlightSmall", size)
    Font(r.tag, "GameFontHighlightSmall", size)
    Font(r.timer, { NUMBER_FONT, 13 }, size)
    At(p, r.status, place.status, place.status.size)
    if place.label then
      r.label:SetText(L["ROW_" .. row.key])
      At(p, r.label, place.label, place.label.w, place.label.h)
      At(p, r.hit, { x = place.status.x, y = place.y }, place.label.x + place.label.w - place.status.x, place.h)
    else
      At(p, r.hit, { x = place.status.x, y = place.y }, place.status.size + 4, place.h)
    end
    r.label:SetShown(place.label ~= nil)
    if place.time then
      At(p, r.timer, place.time, place.time.w, place.time.h)
      At(p, r.tag, place.time, place.time.w, place.time.h)
      -- (compact: beside the icon, so from the left)
      r.timer:SetJustifyH(compact and "LEFT" or "RIGHT")
      r.tag:SetJustifyH(compact and "LEFT" or "RIGHT")
    end
    local hand = HandOf(row.key)
    local entry = { key = row.key, ids = {} }
    -- (compact: only the icon that is up, else the one to use, else the first)
    local shown = {}
    if compact then
      shown[1] = Wanted(row) or 1
      if row.status == "stocked" and not row.load then
        for j = #row.cells, 1, -1 do if row.cells[j].count > 0 then shown[1] = j end end
      end
      for j, cell in ipairs(row.cells) do if cell.active then shown[1] = j end end
    else
      for j = 1, #row.cells do shown[j] = j end
    end
    for slot, j in ipairs(shown) do
      local cell = row.cells[j]
      local b = r.cells[slot] or (p.viewOnly and CreateViewCell or CreateCell)(r)
      r.cells[slot] = b
      At(p, b, place.cells[slot], g.icon)
      -- (edit mode: a click does nothing, the icon is dragged instead)
      b.cell, b.rowKey, b.index, b.row = cell, row.key, j, row
      Font(b.count, "NumberFontNormalSmall", size)
      if not p.viewOnly then
        Font(b.rank, "NumberFontNormalSmall", size)
        UI.Arm(b)
        -- (also outside of edit mode: a drag that starts cancels the click that would use the item)
        b:RegisterForDrag("LeftButton")
      end
      Paint(b, row, j)
      b:Show()
      entry.ids[slot] = cell.id
    end
    for j = #shown + 1, #r.cells do r.cells[j]:Hide() end
    if place.add and r.add then
      At(p, r.add, place.add, g.icon)
      r.add.rowKey = row.key
      r.add:Show()
    elseif r.add then
      r.add:Hide()
    end
    PaintRow(r, row)
    r:Show()
    entries[i] = entry
  end
  for i = #rows + 1, #p.rows do p.rows[i]:Hide() end
  return entries
end

-- Builds the panel anew (outside of combat only)
function UI.Render(rows, specKey)
  lastRows, lastSpec = rows, specKey
  if InCombat() then return end
  local L, char = ns.L, ns.Char()
  local spec = specKey and ns.Data.SPECS[specKey]
  specText:SetText(spec and L["SPEC_" .. specKey] or L.NO_SPEC)
  local origin = ns.Events.TestSpec() and L.ORIGIN_TEST or char.forcedSpec and L.ORIGIN_FORCED or L.ORIGIN_AUTO
  originText:SetText(spec and origin or "")
  countLabel:SetText(L.COUNT_ACTIVE)
  penOn:SetShown(editing)
  footer:SetText(UI.Locked() and L.FOOTER_LOCKED or L.FOOTER)
  editBar.text:SetText(L.EDIT_HINT)
  editBar.done:SetText(L.EDIT_DONE)
  editBar.reset:SetText(L.EDIT_RESET)
  editBar.reset:SetEnabled(specKey ~= nil and ns.Custom.Changed(UI.CustomDB(), specKey))

  local g, size, compact, free = Measure(rows)
  local m = g.metrics
  -- the fonts and the header's buttons at the size
  head:SetHeight(m.header - 6)
  Font(specText, "GameFontNormalSmall", size)
  Font(originText, "GameFontDisableSmall", size)
  Font(countText, "GameFontHighlightLarge", size)
  Font(countLabel, "GameFontDisableSmall", size)
  Font(footer, "GameFontDisableSmall", size)
  Font(editBar.text, "GameFontHighlightSmall", size)
  local button = math.floor(18 * size + 0.5)
  for _, b in ipairs({ fold, cog, expand, close }) do b:SetSize(button, button) end
  pen:SetSize(math.floor(24 * size + 0.5), math.floor(20 * size + 0.5))
  pen.icon:SetSize(math.floor(14 * size + 0.5), math.floor(14 * size + 0.5))
  -- the header of the compact board: the count and the two arrows
  for _, region in ipairs({ specText, originText, cog, pen }) do region:SetShown(not compact) end
  expand:SetShown(compact)
  -- (the free window: a cross in the corner, and nothing to fold any further once compact)
  close:SetShown(free)
  fold:SetShown(not (free and compact))
  fold:ClearAllPoints()
  if free then fold:SetPoint("RIGHT", close, "LEFT", -2, 0) else fold:SetPoint("RIGHT", -2, 0) end
  expand:ClearAllPoints()
  expand:SetPoint("RIGHT", free and close or fold, "LEFT", -2, 0)
  -- The compact header has room for a two-digit count and the arrows, but not every translated label.
  countLabel:SetShown(not compact)
  countText:ClearAllPoints()
  countText:SetJustifyH(compact and "CENTER" or "RIGHT")
  if compact then
    countText:SetPoint("LEFT", head, "LEFT", 0, 0)
    countText:SetPoint("RIGHT", expand, "LEFT", 0, 0)
  else
    countText:SetPoint("BOTTOMRIGHT", countLabel, "BOTTOMLEFT", -4, -1)
  end
  board:SetSize(g.width, g.height)
  DrawSections(main, g, size)
  layout = DrawRows(main, rows, g, size, compact)
  layout.geometry = g

  if g.footer then
    footer:ClearAllPoints()
    footer:SetPoint("TOPLEFT", board, "TOPLEFT", m.pad, -(g.footer.y + 3))
    footer:Show()
  else
    footer:Hide()
  end
  if g.editBar then
    editBar:ClearAllPoints()
    editBar:SetPoint("TOPLEFT", board, "TOPLEFT", 4, -g.editBar.y)
    editBar:SetPoint("TOPRIGHT", board, "TOPRIGHT", -4, -g.editBar.y)
    editBar:SetHeight(g.editBar.h - 4)
    editBar:Show()
  else
    editBar:Hide()
  end
  -- the handle at the size
  handle:SetSize(math.floor(22 * size + 0.5), math.floor(86 * size + 0.5))
  Font(handle.count, "GameFontHighlightSmall", size)
  PaintStrip(main, rows, g)
end

-- Colours, counts, cooldowns and times of the panel as it stands (any time, also in combat): rows and icons that
-- came or went (a priest joined: no Spirit row) wait for the next Render
function UI.Update(rows)
  lastRows = rows
  local byKey = {}
  for _, row in ipairs(rows) do byKey[row.key] = row end
  for i, entry in ipairs(layout) do
    local row, r = byKey[entry.key], main.rows[i]
    if row and r then
      local byId = {}
      for _, cell in ipairs(row.cells) do byId[cell.id] = cell end
      for j, id in ipairs(entry.ids) do
        local b = r.cells[j]
        if b and byId[id] then
          b.cell, b.row = byId[id], row
          Paint(b, row, b.index or j)
        end
      end
      PaintRow(r, row)
    end
  end
  PaintStrip(main, rows, layout.geometry)
end

-- Times left tick down once a second
local elapsed = 0
board:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + (delta or 0)
  if elapsed < 1 then return end
  elapsed = 0
  for i = 1, #layout do
    local r = main.rows[i]
    if r and r.row then PaintTime(r) end
  end
  if lastRows then PaintStrip(main, lastRows, layout.geometry) end
end)

---------------------------------------------------------------------------------------------------------
-- The board to look at in combat
---------------------------------------------------------------------------------------------------------

-- No secure button may ever get into it: the frame would be protected then, and could not open in combat
local combat = W.Box(UIParent, 0.055, 0.75)
UI.combat = combat
combat:SetFrameStrata("MEDIUM")
combat:EnableMouse(true)
combat:Hide()
local view = { frame = combat, rows = {}, sections = {}, strips = {}, viewOnly = true }
combat.spec = W.Text(combat, "GameFontNormalSmall", "")
combat.spec:SetWordWrap(false)
combat.count = W.Text(combat, "GameFontHighlight", "")
combat.count:SetJustifyH("RIGHT")
combat.footer = W.Text(combat, "GameFontDisableSmall", "")
combat.footer:SetJustifyH("LEFT")
-- (the free window: closes it)
combat.close = ns.CreateFrame("Button", nil, combat)
combat.close:SetPoint("TOPRIGHT", -6, -9)
combat.close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
combat.close:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
combat.close:SetScript("OnClick", function()
  GameTooltip:Hide()
  ns.Events.Hide("manual")
end)
W.Tooltip(combat.close, function() return ns.L.CLOSE end, function() return ns.L.CLOSE_TIP end)

-- Draws it anew (any time); remembered: some buffs are those from before the fight (Game/State.lua)
function UI.RenderCombat(rows, specKey, remembered)
  local L = ns.L
  local g, size, compact, free = Measure(rows)
  local m = g.metrics
  combat:SetSize(g.width, g.height)
  DrawSections(view, g, size)
  DrawRows(view, rows, g, size, compact)
  PaintStrip(view, rows, g)
  view.data, view.geometry = rows, g

  local button = math.floor(18 * size + 0.5)
  combat.close:SetSize(button, button)
  combat.close:SetShown(free)
  Font(combat.count, "GameFontHighlight", size)
  combat.count:SetText(countText:GetText())
  combat.count:ClearAllPoints()
  combat.count:SetPoint("RIGHT", combat, "TOPRIGHT", -(m.pad + (free and button or 0)), -(m.header / 2))
  Font(combat.spec, "GameFontNormalSmall", size)
  combat.spec:SetText(specKey and L["SPEC_" .. specKey] or L.NO_SPEC)
  combat.spec:ClearAllPoints()
  combat.spec:SetPoint("LEFT", combat, "TOPLEFT", m.pad, -(m.header / 2))
  combat.spec:SetPoint("RIGHT", combat.count, "LEFT", -6, 0)
  combat.spec:SetShown(not compact)
  combat.footer:SetShown(g.footer ~= nil)
  if g.footer then
    Font(combat.footer, "GameFontDisableSmall", size)
    combat.footer:SetText(remembered and L.FOOTER_COMBAT_HIDDEN or L.FOOTER_COMBAT)
    combat.footer:ClearAllPoints()
    combat.footer:SetPoint("TOPLEFT", combat, "TOPLEFT", m.pad, -(g.footer.y + 3))
  end
end

local combatElapsed = 0
combat:SetScript("OnUpdate", function(_, delta)
  combatElapsed = combatElapsed + (delta or 0)
  if combatElapsed < 1 or not view.data then return end
  combatElapsed = 0
  for i = 1, #view.data do PaintTime(view.rows[i]) end
  PaintStrip(view, view.data, view.geometry)
end)

-- In place of UI.Show in combat (folded, the handle: it is not secure)
function UI.ShowCombat()
  local folded = UI.Folded()
  local f = folded and handle or combat
  combat:SetClampedToScreen(UI.Detached())
  PlaceFrame(f, folded and -2 or 0)
  combat:SetShown(not folded)
  handle:SetShown(folded)
end

function UI.HideCombat() combat:Hide() end
function UI.CombatShown() return combat:IsShown() == true end
function UI.CombatRows() return view.rows end

---------------------------------------------------------------------------------------------------------
-- Asking before the first use in an instance (opt-in, Options -> General)
---------------------------------------------------------------------------------------------------------

-- Where the player is: the instance, outside of one the zone (a city is not an instance)
local function InstanceKey()
  local name, kind, _, _, _, _, _, id = ns.Try(rawget(_G, "GetInstanceInfo"))
  if kind and kind ~= "none" then return "instance:" .. tostring(id or name) end
  local maps = rawget(_G, "C_Map") or {}
  local map = ns.Try(maps.GetBestMapForUnit, "player")
  return "zone:" .. tostring(map or ns.Try(rawget(_G, "GetRealZoneText")) or "?")
end

local unlocked -- the instance in which the player said yes (this session only)

-- Whether a click must ask first: the option is on (by default) and the player has not said yes in this instance
function UI.Locked()
  return ns.Char().askFirstUse ~= false and unlocked ~= InstanceKey()
end

-- The secure attributes of an icon: the item to use (or the imbue to cast; that and ammo use nothing up and ask nothing) on
-- a left click, or nothing in edit mode or while locked
-- (out of combat only)
function UI.Arm(b)
  local cell = b.cell
  local use = cell and not editing and (UI.Free(cell) or not UI.Locked())
  local hand = use and HandOf(b.rowKey)
  b:SetAttribute("type1", use and (cell.cast and "spell" or "item") or nil)
  b:SetAttribute("spell1", use and cell.cast or nil)
  b:SetAttribute("item1", use and not cell.cast and ("item:" .. cell.id) or nil)
  b:SetAttribute("target-slot1", hand and HAND_SLOT[hand] or nil)
end

-- The question; a yes unlocks the icons for this instance (a dialog may not use an item itself: the next click does)
function UI.AskFirstUse(id)
  if InCombat() then return end
  local popups, show = rawget(_G, "StaticPopupDialogs"), rawget(_G, "StaticPopup_Show")
  local function Yes()
    unlocked = InstanceKey()
    Draw()
    if ns.ReadyStrip then ns.ReadyStrip.Refresh() end
  end
  if type(popups) ~= "table" or not show then return Yes() end
  popups.BUFFY_FIRST_USE = popups.BUFFY_FIRST_USE or {
    button1 = rawget(_G, "YES") or "Yes", button2 = rawget(_G, "NO") or "No",
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  popups.BUFFY_FIRST_USE.text = ns.L.ASK_FIRST_USE:format(ItemName(id))
  popups.BUFFY_FIRST_USE.OnAccept = Yes
  show("BUFFY_FIRST_USE")
end

---------------------------------------------------------------------------------------------------------
-- Edit mode
---------------------------------------------------------------------------------------------------------

local function SpecRows()
  local spec = lastSpec and ns.Data.SPECS[lastSpec]
  return spec and spec.rows or {}
end

local function RowIds(rowKey)
  for _, row in ipairs(lastRows or {}) do
    if row.key == rowKey then
      local ids = {}
      for j, cell in ipairs(row.cells) do ids[j] = cell.id end
      return ids
    end
  end
  return {}
end

function UI.Editing() return editing end

-- Edit mode on or off (outside of combat: the icons' secure attributes change)
function UI.SetEditing(on)
  on = on == true
  if on and InCombat() then return end
  if editing == on then return end
  editing = on
  if not on then
    Drag.Cancel()
    if UI.ClosePicker then UI.ClosePicker() end
  end
  if lastRows and not InCombat() then
    Draw()
  end
end

function UI.RemoveCell(b)
  if not (editing and b.cell and lastSpec) then return end
  GameTooltip:Hide()
  local ids = RowIds(b.rowKey)
  if not ns.Custom.Remove(UI.CustomDB(), lastSpec, b.rowKey, b.cell.id, #ids) then
    ns.Print(ns.L.EDIT_LAST)
    return
  end
  Draw()
end

-- Puts an item into a row, if it belongs there
function UI.AddItem(rowKey, id)
  if not (lastSpec and rowKey and id) then return false end
  local rows = SpecRows()
  if not ns.Custom.Fits(id, rows, rowKey) then
    local home = ns.Custom.HomeOf(id, rows)
    ns.Print(home and ns.L.EDIT_WRONG_ROW:format(ItemName(id), ns.L["ROW_" .. home]) or ns.L.EDIT_NOT_FOR_SPEC:format(ItemName(id)))
    return false
  end
  ns.Custom.Add(UI.CustomDB(), lastSpec, rowKey, id)
  Draw()
  return true
end

-- The plus: an item on the cursor goes in at once, else the search opens
function UI.AddTo(add)
  local kind, id = ns.Try(rawget(_G, "GetCursorInfo"))
  if kind == "item" and id then
    ns.Try(rawget(_G, "ClearCursor"))
    UI.AddItem(add.rowKey, id)
    return
  end
  UI.OpenPicker(add)
end

-- Dragging an icon: a ghost follows the cursor, a gold bar shows where it lands
Drag = {}
local ghost = ns.CreateFrame("Frame", nil, UIParent)
ghost:SetFrameStrata("TOOLTIP")
ghost:SetSize(24, 24)
ghost:Hide()
ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
ghost.icon:SetAllPoints()
ghost.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
ghost.icon:SetAlpha(0.8)
local marker = board:CreateTexture(nil, "OVERLAY")
marker:SetColorTexture(1, 0.82, 0, 1)
marker:SetWidth(2)
marker:Hide()

local function CursorX()
  local x, y = ns.Try(rawget(_G, "GetCursorPosition"))
  local scale = ns.Try(UIParent.GetEffectiveScale, UIParent) or 1
  return (x or 0) / scale, (y or 0) / scale
end

local function Centers(rowFrame, count)
  local xs = {}
  for j = 1, count do
    local cx = ns.Try(rowFrame.cells[j].GetCenter, rowFrame.cells[j])
    xs[j] = cx or j
  end
  return xs
end

local function DragTarget(b)
  local r = b:GetParent()
  local n = #(b.row and b.row.cells or {})
  local scale = (ns.Try(board.GetEffectiveScale, board) or 1) / (ns.Try(UIParent.GetEffectiveScale, UIParent) or 1)
  local x = CursorX() / scale
  return r, Layout.DropIndex(Centers(r, n), x)
end

function Drag.Start(b)
  if InCombat() then return end
  Drag.from = b
  ghost.icon:SetTexture(b.icon:GetTexture())
  ghost:SetSize(b:GetWidth(), b:GetHeight())
  ghost:Show()
  ghost:SetScript("OnUpdate", function(self)
    local x, y = CursorX()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    local r, slot = DragTarget(b)
    local n = #(b.row and b.row.cells or {})
    local ref = r.cells[math.min(slot, n)]
    marker:ClearAllPoints()
    if slot <= n then
      marker:SetPoint("TOPRIGHT", ref, "TOPLEFT", -1, 1)
      marker:SetPoint("BOTTOMRIGHT", ref, "BOTTOMLEFT", -1, -1)
    else
      marker:SetPoint("TOPLEFT", ref, "TOPRIGHT", 1, 1)
      marker:SetPoint("BOTTOMLEFT", ref, "BOTTOMRIGHT", 1, -1)
    end
    marker:Show()
  end)
end

-- Ends a drag without moving anything (edit mode ended or the panel closed while dragging)
function Drag.Cancel()
  ghost:SetScript("OnUpdate", nil)
  ghost:Hide()
  marker:Hide()
  Drag.from = nil
end

function UI.Dragging() return Drag.from ~= nil end

function Drag.Stop(b)
  local from = Drag.from
  Drag.Cancel()
  if not (from == b and editing and lastSpec and b.cell) then return end
  local _, slot = DragTarget(b)
  local to = Layout.MoveTarget(b.index, slot)
  if ns.Custom.Move(UI.CustomDB(), lastSpec, b.rowKey, RowIds(b.rowKey), b.index, to) then Draw() end
end

---------------------------------------------------------------------------------------------------------
-- The search behind the plus
---------------------------------------------------------------------------------------------------------

local PICKS = 7
local picker

-- What may go into a row: Buffy's items of the row's groups not shown in it, then consumables in the bags
function UI.PickerItems(rowKey, query)
  query = tostring(query or ""):lower()
  local shown, list, seen = {}, {}, {}
  for _, id in ipairs(RowIds(rowKey)) do shown[id] = true end
  local rows = SpecRows()
  local function Offer(id, carried)
    if seen[id] or shown[id] then return end
    seen[id] = true
    local entry, spec = Entry(id), ns.Data.SPECS[lastSpec or ""]
    if entry.spells then -- (cast: only for the class that has it)
      local name = ItemName(id)
      if spec and entry.classes[spec.class] and (query == "" or name:lower():find(query, 1, true)) then
        list[#list + 1] = { id = id, name = name, count = 1, cast = true }
      end
      return
    end
    local name = ns.Try(C_Item and C_Item.GetItemNameByID, id)
    if not name then
      ns.Try(C_Item and C_Item.RequestLoadItemDataByID, id)
      return
    end
    if query ~= "" and not name:lower():find(query, 1, true) then return end
    list[#list + 1] = { id = id, name = name, count = carried or (ns.Try(C_Item and C_Item.GetItemCount, id) or 0) }
  end
  -- the bags first (what the player carries is most likely what they want), then Buffy's own
  local Cc, info = rawget(_G, "C_Container") or {}, (rawget(_G, "C_Item") or {}).GetItemInfoInstant
  for bag = 0, 4 do
    for slot = 1, ns.Try(Cc.GetContainerNumSlots, bag) or 0 do
      local id = ns.Try(Cc.GetContainerItemID, bag, slot)
      if id and select(6, ns.Try(info, id)) == 0 and ns.Custom.Fits(id, rows, rowKey) then Offer(id) end
    end
  end
  local ids = {}
  for id in pairs(ns.Data.ITEMS) do
    if ns.Custom.Fits(id, rows, rowKey) then ids[#ids + 1] = id end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do Offer(id) end
  table.sort(list, function(a, b)
    if (a.count > 0) ~= (b.count > 0) then return a.count > 0 end
    return a.name < b.name
  end)
  return list
end

local function FillPicker()
  local list = UI.PickerItems(picker.rowKey, picker.box:GetText())
  for i = 1, PICKS do
    local line, entry = picker.lines[i], list[i]
    line.entry = entry
    if entry then
      line.icon:SetTexture(UI.IconOf(entry.id))
      line.icon:SetDesaturated(entry.count == 0)
      line.name:SetText(entry.name)
      line.sub:SetText(entry.cast and "" or entry.count > 0 and ns.L.IN_BAGS:format(entry.count) or ns.L.NONE_IN_BAGS)
      line:Show()
    else
      line:Hide()
    end
  end
  picker.empty:SetShown(#list == 0)
end

local function BuildPicker()
  picker = W.Box(UIParent, 0.07, 0.9)
  picker:SetSize(250, 60 + PICKS * 26 + 34)
  picker:SetFrameStrata("DIALOG")
  picker:EnableMouse(true)
  picker.title = W.Text(picker, "GameFontNormal", "")
  picker.title:SetPoint("TOPLEFT", 10, -9)
  picker.close = ns.CreateFrame("Button", nil, picker, "UIPanelCloseButton")
  picker.close:SetPoint("TOPRIGHT", 2, 2)
  picker.close:SetScript("OnClick", function() UI.ClosePicker() end)
  picker.box = ns.CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
  picker.box:SetSize(222, 20)
  picker.box:SetPoint("TOPLEFT", 14, -28)
  picker.box:SetAutoFocus(false)
  picker.box:SetScript("OnTextChanged", FillPicker)
  picker.box:SetScript("OnEscapePressed", function() UI.ClosePicker() end)
  picker.box:SetScript("OnEnterPressed", function()
    local first = picker.lines[1].entry
    if first then
      UI.AddItem(picker.rowKey, first.id)
      UI.ClosePicker()
    end
  end)
  picker.lines = {}
  for i = 1, PICKS do
    local line = ns.CreateFrame("Button", nil, picker)
    line:SetSize(230, 24)
    line:SetPoint("TOPLEFT", 10, -54 - (i - 1) * 26)
    line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(22, 22)
    line.icon:SetPoint("LEFT", 1, 0)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    line.name = W.Text(line, "GameFontHighlightSmall", "")
    line.name:SetPoint("TOPLEFT", line.icon, "TOPRIGHT", 6, 0)
    line.name:SetWidth(196)
    line.name:SetWordWrap(false)
    line.sub = W.Text(line, "GameFontDisableSmall", "")
    line.sub:SetPoint("BOTTOMLEFT", line.icon, "BOTTOMRIGHT", 6, 0)
    line:SetScript("OnClick", function(self)
      if not self.entry then return end
      UI.AddItem(picker.rowKey, self.entry.id)
      UI.ClosePicker()
    end)
    picker.lines[i] = line
  end
  picker.empty = W.Text(picker, "GameFontDisableSmall", "")
  picker.empty:SetPoint("TOPLEFT", 14, -58)
  picker.empty:SetWidth(222)
  picker.tip = W.Text(picker, "GameFontDisableSmall", "")
  picker.tip:SetPoint("BOTTOMLEFT", 12, 9)
  picker.tip:SetWidth(226)
  picker:Hide()
  -- a shift-clicked item (bags, chat, loot) goes into the row while the search box has focus
  -- (Forever's chat utility; ChatEdit_InsertLink is only an old name for it that the game's own code does not call)
  local function Inserted(link)
    if not (picker:IsShown() and picker.box:HasFocus()) then return end
    local id = tonumber(tostring(link or ""):match("item:(%d+)"))
    if id and UI.AddItem(picker.rowKey, id) then UI.ClosePicker() end
  end
  local hook, util = rawget(_G, "hooksecurefunc"), rawget(_G, "ChatFrameUtil")
  if hook and type(util) == "table" and util.InsertLink then
    hook(util, "InsertLink", Inserted)
  elseif hook and rawget(_G, "ChatEdit_InsertLink") then
    hook("ChatEdit_InsertLink", Inserted)
  end
  -- names the client had not loaded yet come in later
  picker:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  picker:SetScript("OnEvent", function(self) if self:IsShown() then FillPicker() end end)
end

function UI.OpenPicker(add)
  if not picker then BuildPicker() end
  picker.rowKey = add.rowKey
  picker.title:SetText(ns.L.PICK_TITLE:format(ns.L["ROW_" .. add.rowKey]))
  picker.empty:SetText(ns.L.PICK_EMPTY)
  picker.tip:SetText(ns.L.PICK_TIP)
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", add, "TOPRIGHT", 8, 8)
  picker:SetClampedToScreen(true)
  picker.box:SetText("")
  picker:Show()
  picker.box:SetFocus()
  FillPicker()
end

function UI.ClosePicker()
  if picker then
    picker.box:ClearFocus()
    picker:Hide()
  end
end

function UI.Picker() return picker end

---------------------------------------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------------------------------------

function UI.Show()
  combat:Hide()
  Place()
  if UI.Folded() and not Staged() then
    board:Hide()
    handle:Show()
  else
    handle:Hide()
    board:Show()
  end
end

-- Hides the panel and lets go of the character frame: a secure frame anchored to it would make the character frame
-- protected too, and the game moves it in combat (another window opening beside it). In combat the panel is
-- already hidden (Game/Events.lua hides it on the pull) and cannot change; only the handle and the board to look at go then.
function UI.Hide()
  handle:Hide()
  combat:Hide()
  Drag.Cancel()
  StopMove() -- (closed or pulled while it was dragged)
  if InCombat() then return end
  if editing then
    editing = false
    UI.ClosePicker()
  end
  board:Hide()
  board:ClearAllPoints()
  board:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- Shown: the panel itself (not the handle)
function UI.IsShown()
  return board:IsShown() == true
end

function UI.HandleShown()
  return handle:IsShown() == true
end

-- Folds the board to a level (nil, "compact", "handle"; remembered per character)
function UI.SetFold(level)
  local char = ns.Char()
  if UI.Detached() then
    char.freeFold = level == "compact" and level or nil
  else
    char.fold, char.folded = level, nil
  end
  if InCombat() then
    if not level and handle:IsShown() then ns.Events.Show("manual") end -- (a click on the handle)
    return
  end
  if level then UI.SetEditing(false) end
  if board:IsShown() or handle:IsShown() then
    UI.Show()
    Draw()
  end
  if UI.RefreshOptions then UI.RefreshOptions() end -- (the layout card in use)
end

-- The arrow: open -> compact -> handle
function UI.FoldStep()
  UI.SetFold(UI.FoldLevel() == nil and "compact" or "handle")
end

-- The layout in use, as the options' cards have it: "docked" beside the character frame, "free" a window of its own,
-- "column" that window with one icon per row
function UI.LayoutKey()
  if not UI.Detached() then return "docked" end
  return UI.Compact() and "column" or "free"
end

function UI.SetLayoutKey(key)
  if InCombat() then return ns.Print(ns.L.LAYOUT_COMBAT) end
  UI.SetEditing(false)
  StopMove()
  local char = ns.Char()
  char.window = key ~= "docked" and "free" or nil
  if char.window then char.freeFold = key == "column" and "compact" or nil end
  ns.Events.WindowChanged()
end

-- The free window back to the middle
function UI.ResetPosition()
  ns.Char().freePoint = nil
  if UI.Detached() and board:IsShown() and not InCombat() then Place() end
end

function UI.SetFolded(on)
  UI.SetFold(on and "handle" or nil)
end
handle:SetScript("OnClick", function() UI.SetFold(nil) end)
W.Tooltip(handle, "BuffY", function() return ns.L.UNFOLD_TIP end)

-- Every icon button there is (tests)
function UI.Cells()
  return allCells
end

function UI.Rows()
  return main.rows
end
