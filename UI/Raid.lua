-- The raid check's window: one row per player, one column per buff (docs/mockups/readycheck.html, variant A). Present buffs
-- are quiet, a gap has a red frame, what runs out a yellow one. More than 20 players stand in two halves side by side.
-- No secure frames in here: it may open, close and change at any time. What it shows comes from Game/Raid.lua.
local _, ns = ...
local W = ns.Widgets

local RaidUI = {}
ns.RaidUI = RaidUI

local PAD, ROW, CELL, COL, SMALL = 12, 20, 18, 24, 17
local GROUP_W, ANSWER_W, GAP, HALF_GAP = 16, 20, 10, 22
local NAME_MIN, NAME_MAX = 70, 170 -- (first and last name may have 12 letters each)
local nameW = NAME_MIN
local HEAD, COLUMNS_H, FOOT, PER_HALF = 44, 46, 44, 20
local COLORS = { up = { 0.43, 0.35, 0.16 }, soon = { 1, 0.71, 0.18 }, missing = { 1, 0.35, 0.29 }, empty = { 0.24, 0.2, 0.12 } }
local RED, AMBER, GREEN, GREY, SOFT = { 1, 0.35, 0.29 }, { 1, 0.71, 0.18 }, { 0.31, 0.86, 0.31 }, { 0.64, 0.6, 0.52 }, { 0.81, 0.78, 0.69 }
local ANSWERS = { yes = W.ICON_YES, no = W.ICON_NO, wait = W.ICON_WAIT }
local OFFLINE = "Interface\\CharacterFrame\\Disconnect-Icon"
local OWN_ICON = { FLASK = 13510, DRINK = 21151 } -- (the items in the column heads)
local WELL_FED = 19705

local win, shown, current
local rows, halves = {}, {}

local function Global(name) return rawget(_G, name) end
local function SpellIcon(id) return ns.Try((Global("C_Spell") or {}).GetSpellTexture, id) end
local function ItemIcon(id) return ns.Try((Global("C_Item") or {}).GetItemIconByID, id) end

local function ColumnIcon(key)
  if key == "FOOD" then return SpellIcon(WELL_FED) end
  if OWN_ICON[key] then return ItemIcon(OWN_ICON[key]) end
  local spells = ns.Raid.Buff(key).spells
  return SpellIcon(spells[#spells])
end

local function HolderIcon(holder)
  return holder.item and ItemIcon(holder.item) or SpellIcon(WELL_FED)
end

local function ClassColor(class)
  local color = (Global("RAID_CLASS_COLORS") or {})[class]
  return color and color.r or 1, color and color.g or 1, color and color.b or 1
end

---------------------------------------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------------------------------------

-- A framed icon of plain textures (a raid of 40 has some 600 of them)
local function Cell(parent, size)
  local cell = { border = parent:CreateTexture(nil, "BORDER"), back = parent:CreateTexture(nil, "ARTWORK"),
    icon = parent:CreateTexture(nil, "OVERLAY") }
  cell.border:SetSize(size, size)
  for _, part in ipairs({ cell.back, cell.icon }) do part:SetPoint("CENTER", cell.border) end
  cell.back:SetColorTexture(0.1, 0.085, 0.055)
  cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- look: "up", "soon", "missing", "empty", or nil for nothing at all; faded: the icon of a buff that is not up (which of
  -- the blessings it is, the column's head does not say)
  function cell:Set(look, icon, faded)
    self.look = look
    local on = look ~= nil
    self.border:SetShown(on)
    self.back:SetShown(on)
    self.icon:SetShown(on and icon ~= nil)
    if not on then return end
    self.border:SetColorTexture(unpack(COLORS[look]))
    local frame = (look == "soon" or look == "missing") and 4 or 2
    self.back:SetSize(size - frame, size - frame)
    self.icon:SetSize(size - frame, size - frame)
    if icon then
      self.icon:SetTexture(icon)
      self.icon:SetDesaturated(faded == true)
      self.icon:SetAlpha(faded and 0.35 or 1)
    end
  end
  return cell
end

local function Put(region, parent, x, y)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

local function Time(holder, now)
  if not holder.expires then return ns.L.RAID_UP, GREEN end
  return ns.UI.FormatTime(holder.expires - now), holder.soon and AMBER or GREEN
end

local function ItemName(id) return ns.Try((Global("C_Item") or {}).GetItemNameByID, id) or ("item:" .. id) end

local function Line(left, right, color, leftColor)
  local l = leftColor or { 1, 1, 1 }
  GameTooltip:AddDoubleLine(left, right, l[1], l[2], l[3], color[1], color[2], color[3])
end

---------------------------------------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------------------------------------

local function RowTooltip(frame)
  local row, L, now = frame.row, ns.L, current.status.now
  if not row then return end
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:SetText(row.full, ClassColor(row.class))
  GameTooltip:AddLine(row.spec and L["SPEC_" .. row.spec] or L.RAID_SPEC_UNKNOWN, unpack(SOFT))
  if not row.readable then
    GameTooltip:AddLine(not row.online and L.RAID_OFFLINE or row.far and L.RAID_FAR or L.RAID_UNREADABLE, unpack(GREY))
    return GameTooltip:Show()
  end
  for _, key in ipairs(current.result.columns) do
    local buff = row.buffs[key]
    if buff and buff.slots then
      for _, slot in ipairs(buff.slots) do
        local name = tostring(ns.Try((Global("C_Spell") or {}).GetSpellName, slot.id))
        if slot.up then
          Line(name, Time(slot, now))
        else
          Line(name, slot.missing and L.RAID_MISSING or L.RAID_EMPTY, slot.missing and RED or GREY)
        end
      end
    elseif buff and buff.up > 0 then
      Line(L["RAID_" .. key], Time(buff, now))
    elseif buff then
      Line(L["RAID_" .. key], buff.want > 0 and L.RAID_MISSING or L.RAID_EMPTY, buff.want > 0 and RED or GREY)
    end
  end
  local rule = current.status.rule
  for _, own in ipairs({ { "FLASK", row.flask, rule.flask }, { "FOOD", row.food, rule.food }, { "DRINK", row.drink, false } }) do
    local holder = own[2]
    if holder then
      Line(holder.item and ItemName(holder.item) or holder.buff or L["RAID_" .. own[1]], Time(holder, now))
    elseif own[3] then
      Line(L["RAID_" .. own[1]], L.RAID_MISSING, RED)
    end
  end
  GameTooltip:AddLine(" ")
  for _, cell in ipairs(row.elixirs) do
    if cell.item then
      Line(ItemName(cell.item), Time(cell, now))
    elseif cell.row then
      Line(L["ROW_" .. cell.row], L.RAID_EMPTY, GREY, GREY)
    end
  end
  if #row.extra > 0 then
    GameTooltip:AddLine(L.RAID_OTHER, unpack(SOFT))
    for _, holder in ipairs(row.extra) do Line(ItemName(holder.item), Time(holder, now)) end
  end
  if ns.Raid.Whisper(row, L) then GameTooltip:AddLine(L.RAID_CLICK_WHISPER, 0.25, 1, 0.25) end
  GameTooltip:Show()
end

local function ColumnTooltip(button)
  local key, L, result = button.key, ns.L, current.result
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  GameTooltip:SetText(L["RAID_" .. key])
  local names = ns.Raid.Who(result, key, L)
  local rule = { FLASK = current.status.rule.flask, FOOD = current.status.rule.food, ELIXIRS = current.status.rule.elixirs > 0, DRINK = false }
  local anybody = false
  for _, row in ipairs(result.rows) do if row.buffs and row.buffs[key] and row.buffs[key].up > 0 then anybody = true end end
  if #names > 0 then
    GameTooltip:AddLine((key == "ELIXIRS" and L.RAID_LINE_ELIXIRS or L.RAID_LINE:format(L["RAID_" .. key])) .. table.concat(names, ", "), 1, 1, 1, true)
  elseif result.casters[key] and #result.casters[key] == 0 then
    GameTooltip:AddLine(L.RAID_NO_CASTER, GREY[1], GREY[2], GREY[3], true)
  elseif rule[key] == false then
    GameTooltip:AddLine(L.RAID_NOT_ASKED, unpack(GREY))
  elseif key == "SPIRIT" and not anybody then
    GameTooltip:AddLine(L.RAID_SPIRIT_UNSEEN, GREY[1], GREY[2], GREY[3], true)
  else
    GameTooltip:AddLine(L.RAID_ALL, unpack(GREEN))
  end
  local casters = result.casters[key]
  if casters and #casters > 0 then GameTooltip:AddLine(L.RAID_CAN:format(table.concat(casters, ", ")), SOFT[1], SOFT[2], SOFT[3], true) end
  if #names > 0 then GameTooltip:AddLine(L.RAID_CLICK_ANNOUNCE, 0.25, 1, 0.25) end
  GameTooltip:Show()
end

local function HideTooltip() GameTooltip:Hide() end

---------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------

local function Staged() return ns.Shots ~= nil and ns.Shots.staged == true end

local function Place()
  local point = ns.RaidCheck.Settings().point
  win:ClearAllPoints()
  if Staged() then
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  elseif type(point) == "table" and point[1] then
    win:SetPoint(point[1], UIParent, point[2], point[3], point[4])
  else
    win:SetPoint("LEFT", UIParent, "LEFT", 24, 40) -- (the player's own board opens in the middle)
  end
end

local function RuleText()
  local L, rule = ns.L, ns.RaidCheck.Rule()
  local parts = {}
  if rule.flask then parts[#parts + 1] = L.RAID_FLASK end
  if rule.food then parts[#parts + 1] = L.RAID_FOOD end
  if rule.elixirs > 0 then parts[#parts + 1] = rule.elixirs == 1 and L.RAID_RULE_ELIXIR or L.RAID_RULE_ELIXIRS:format(rule.elixirs) end
  return L.RAID_RULE:format(#parts > 0 and table.concat(parts, ", ") or L.RAID_RULE_NOTHING)
end

-- The menu of the rule: flask and food on or off, how many elixirs
function RaidUI.RuleItems()
  local L, rule = ns.L, ns.RaidCheck.Rule()
  local function Choose(key, value)
    return function()
      ns.RaidCheck.SetRule(key, value)
      win.Rule:SetText(RuleText())
    end
  end
  local items = { { text = L.RAID_FLASK, checked = rule.flask, onClick = Choose("flask", not rule.flask) },
    { text = L.RAID_FOOD, checked = rule.food, onClick = Choose("food", not rule.food) } }
  for n = 0, 6 do
    items[#items + 1] = { text = n == 0 and L.RAID_RULE_NO_ELIXIRS or n == 1 and L.RAID_RULE_ELIXIR or L.RAID_RULE_ELIXIRS:format(n),
      checked = rule.elixirs == n, onClick = Choose("elixirs", n) }
  end
  return items
end

-- While a ready check runs: the seconds left and the bar, between two readings of the raid
local function Countdown()
  local left = shown and shown.endsAt and shown.endsAt - (ns.Try(Global("GetTime")) or 0) or 0
  local on = left > 0
  win.Bar:SetShown(on)
  win.BarBack:SetShown(on)
  if on then win.Bar:SetWidth(math.max(1, (win:GetWidth() - 2 * PAD) * math.min(1, left / shown.length))) end
  local text = on and ns.L.RAID_TIME:format(math.ceil(left)) or ""
  if text ~= win.timeText then
    win.timeText = text
    win.Left:SetText(text)
  end
  if not on then win:SetScript("OnUpdate", nil) end
end

local function Build()
  local L = ns.L
  win = W.Box(UIParent, 0.06, 0.9)
  RaidUI.frame = win
  win:Hide()
  win:SetFrameStrata("MEDIUM")
  if win.SetToplevel then win:SetToplevel(true) end
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    ns.RaidCheck.Settings().point = { point, relPoint, x, y }
  end)
  -- (also runs when the whole interface hides, Alt-Z or a cinematic: the window is then still shown)
  win:SetScript("OnHide", function(self)
    if self:IsShown() then return end
    W.CloseMenu()
    ns.RaidCheck.Closed()
  end)
  _G.BuffyRaid = win
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BuffyRaid") end

  win.Title = W.Text(win, "GameFontNormal", L.RAID_TITLE)
  win.Title:SetPoint("TOPLEFT", PAD, -11)
  win.Sum = W.Text(win, "GameFontHighlightSmall", "")
  win.Sum:SetPoint("LEFT", win.Title, "RIGHT", 10, 0)
  win.Left = W.Text(win, "GameFontHighlightSmall", "")
  win.Left:SetPoint("LEFT", win.Sum, "RIGHT", 10, 0)
  win.Close = ns.Skin.Apply("CloseButton", ns.CreateFrame("Button", nil, win, "UIPanelCloseButton"))
  win.Close:SetSize(22, 22)
  win.Close:SetPoint("TOPRIGHT", -5, -5)
  win.Close:SetScript("OnClick", function() win:Hide() end)
  win.BarBack = win:CreateTexture(nil, "ARTWORK")
  win.BarBack:SetColorTexture(0, 0, 0, 0.8)
  win.BarBack:SetPoint("TOPLEFT", PAD, -32)
  win.BarBack:SetPoint("TOPRIGHT", -PAD, -32)
  win.BarBack:SetHeight(4)
  win.Bar = win:CreateTexture(nil, "OVERLAY")
  win.Bar:SetColorTexture(unpack(W.GOLD))
  win.Bar:SetPoint("TOPLEFT", PAD, -32)
  win.Bar:SetHeight(4)

  win.Rule = W.MenuButton(win, RuleText(), RaidUI.RuleItems, 200, 320)
  win.Rule:SetPoint("BOTTOMLEFT", PAD, 12)
  W.Tooltip(win.Rule, RuleText, L.RAID_RULE_TIP)
  win.Order = W.Button(win, L.RAID_GAPS_FIRST, function()
    ns.RaidCheck.SetOrder(current.status.order == "gaps" and "group" or "gaps")
  end, 90, { small = true })
  win.Order:SetPoint("LEFT", win.Rule, "RIGHT", 6, 0)
  win.Check = W.Button(win, L.RAID_CHECK, function() ns.RaidCheck.NewCheck() end, 90, { small = true })
  win.Check:SetPoint("BOTTOMRIGHT", -PAD, 12)
  W.Tooltip(win.Check, L.RAID_CHECK, L.RAID_CHECK_TIP)
  win.Announce = W.Button(win, L.RAID_ANNOUNCE, function() ns.RaidCheck.Announce() end, 90, { small = true })
  win.Announce:SetPoint("RIGHT", win.Check, "LEFT", -6, 0)
  W.Tooltip(win.Announce, L.RAID_ANNOUNCE, L.RAID_ANNOUNCE_TIP)
end

-- The head of one half: an icon per column with the number of gaps below
local function Half(i)
  local half = halves[i]
  if half then return half end
  half = { buttons = {}, player = W.Text(win, "GameFontNormalSmall", ns.L.RAID_PLAYER) }
  halves[i] = half
  function half:Button(n)
    local button = self.buttons[n]
    if button then return button end
    button = ns.CreateFrame("Button", nil, win)
    button:SetSize(COL, 36)
    button.Cell = Cell(button, 22)
    button.Cell.border:SetPoint("TOP")
    button.Count = W.Text(button, "GameFontHighlightSmall", "")
    button.Count:SetPoint("BOTTOM")
    button.Name = W.Text(button, "GameFontNormalSmall", "")
    button.Name:SetPoint("BOTTOMLEFT")
    button:SetScript("OnEnter", ColumnTooltip)
    button:SetScript("OnLeave", HideTooltip)
    button:SetScript("OnClick", function(self) if current.result.missing[self.key] then ns.RaidCheck.Announce(self.key) end end)
    self.buttons[n] = button
    return button
  end
  return half
end

local function RowFrame(i)
  local frame = rows[i]
  if frame then return frame end
  frame = ns.CreateFrame("Button", nil, win)
  frame:SetHeight(ROW)
  frame:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  frame.Line = frame:CreateTexture(nil, "BACKGROUND")
  frame.Line:SetColorTexture(0.23, 0.19, 0.12)
  frame.Line:SetPoint("TOPLEFT")
  frame.Line:SetPoint("TOPRIGHT")
  frame.Line:SetHeight(1)
  frame.Group = W.Text(frame, "GameFontDisableSmall", "")
  frame.Group:SetPoint("LEFT", 2, 0)
  frame.Answer = frame:CreateTexture(nil, "ARTWORK")
  frame.Answer:SetSize(14, 14)
  frame.Answer:SetPoint("LEFT", GROUP_W, 0)
  frame.Name = W.Text(frame, "GameFontHighlightSmall", "")
  frame.Name:SetPoint("LEFT", GROUP_W + ANSWER_W, 0)
  if frame.Name.SetWordWrap then frame.Name:SetWordWrap(false) end
  frame.Note = W.Text(frame, "GameFontDisableSmall", "")
  frame.cells, frame.blessings, frame.elixirs = {}, {}, {}
  function frame:CellAt(list, n, size)
    local cell = self[list][n] or Cell(self, size)
    self[list][n] = cell
    return cell
  end
  frame:SetScript("OnEnter", RowTooltip)
  frame:SetScript("OnLeave", HideTooltip)
  frame:SetScript("OnClick", function(self)
    if self.row and ns.Raid.Whisper(self.row, ns.L) then ns.RaidCheck.Whisper(self.row.full) end
  end)
  rows[i] = frame
  return frame
end

---------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------

-- The blessings of a row: those the player wants, each in its place, then any other that is up
local function Blessings(row)
  return row.buffs and row.buffs.BLESSING.slots or {}
end

-- The columns from left to right: { { key, x, w } }, where the elixirs begin and how wide a half is
local function Columns(result)
  local names, blessings = {}, 1
  for i, row in ipairs(result.rows) do
    names[i] = row.name
    blessings = math.max(blessings, #Blessings(row))
  end
  nameW = math.min(NAME_MAX, W.FitWidth("GameFontHighlightSmall", names, NAME_MIN, 12))
  local columns, x = {}, GROUP_W + ANSWER_W + nameW
  for _, key in ipairs(result.columns) do
    local w = key == "BLESSING" and COL + (blessings - 1) * (CELL + 2) or COL
    columns[#columns + 1] = { key = key, x = x, w = w }
    x = x + w
  end
  x = x + GAP
  for _, key in ipairs({ "FLASK", "FOOD", "DRINK" }) do
    columns[#columns + 1] = { key = key, x = x, w = COL }
    x = x + COL
  end
  local elixirs = x + GAP
  local most = 4
  for _, row in ipairs(result.rows) do most = math.max(most, #(row.elixirs or {})) end
  return columns, elixirs, elixirs + most * (SMALL + 1) + 4
end

local function DrawHead(half, x, result, columns, elixirs)
  Put(half.player, win, x + GROUP_W + ANSWER_W, HEAD + 22)
  half.player:Show()
  for n = 1, math.max(#columns + 1, #half.buttons) do
    local button, column = half:Button(n), columns[n]
    local key = column and column.key or n == #columns + 1 and "ELIXIRS" or nil
    button:SetShown(key ~= nil)
    if key then
      local count = #(result.missing[key] or {})
      button.key = key
      Put(button, win, x + (column and column.x or elixirs), HEAD)
      button:SetWidth(column and column.w or 90)
      button.Cell:Set(column and "up" or nil, column and ColumnIcon(key) or nil)
      button.Count:SetText(column and count > 0 and count or "")
      button.Count:SetTextColor(unpack(RED))
      button.Name:SetText(column and "" or ns.L.RAID_ELIXIRS .. (count > 0 and (" |cffff5a4a%d|r"):format(count) or ""))
    end
  end
end

-- how a buff of a column looks in a row: look, icon
local function Look(row, key, rule)
  if key == "FLASK" or key == "FOOD" or key == "DRINK" then
    local holder = row[key:lower()]
    if holder then return holder.soon and "soon" or "up", HolderIcon(holder) end
    if key == "DRINK" then return nil end
    return rule[key:lower()] and "missing" or "empty"
  end
  local buff = row.buffs[key]
  if not buff then return nil end -- (no mana, no Intellect)
  if buff.up > 0 then return buff.soon and "soon" or "up", ColumnIcon(key) end
  return buff.want > 0 and "missing" or "empty"
end

local function DrawRow(frame, row, first, columns, elixirs, rule)
  frame.row = row
  frame.Line:SetShown(first)
  frame.Group:SetText((first or current.status.order == "gaps") and row.group or "")
  local answer = not row.online and OFFLINE or ANSWERS[row.answer or ""]
  frame.Answer:SetShown(answer ~= nil)
  if answer then frame.Answer:SetTexture(answer) end
  frame.Name:SetText(row.name)
  frame.Name:SetTextColor(ClassColor(row.class))
  frame.Name:SetWidth(nameW - 4)
  frame.Note:ClearAllPoints()
  frame.Note:SetPoint("LEFT", GROUP_W + ANSWER_W + nameW + 4, 0)
  frame.Note:SetText(not row.online and ns.L.RAID_OFFLINE or not row.readable and (row.far and ns.L.RAID_FAR or ns.L.RAID_UNREADABLE) or "")
  for _, cell in ipairs(frame.blessings) do cell:Set(nil) end
  for n = 1, math.max(#columns, #frame.cells) do
    local cell, column = frame:CellAt("cells", n, CELL), columns[n]
    local look, icon
    if column and row.readable and column.key == "BLESSING" then
      for i, slot in ipairs(Blessings(row)) do
        local cell = frame:CellAt("blessings", i, CELL)
        Put(cell.border, frame, column.x + (COL - CELL) / 2 + (i - 1) * (CELL + 2), 1)
        cell:Set(slot.up and (slot.soon and "soon" or "up") or slot.missing and "missing" or "empty", SpellIcon(slot.id), not slot.up)
      end
    elseif column and row.readable then
      look, icon = Look(row, column.key, rule)
    end
    if column then Put(cell.border, frame, column.x + (COL - CELL) / 2, 1) end
    cell:Set(look, icon)
  end
  local list = row.elixirs or {}
  for n = 1, math.max(#list, #frame.elixirs) do
    local cell, elixir = frame:CellAt("elixirs", n, SMALL), list[n]
    Put(cell.border, frame, elixirs + (n - 1) * (SMALL + 1), 1)
    if not elixir then
      cell:Set(nil)
    elseif elixir.item then
      cell:Set(elixir.soon and "soon" or "up", ItemIcon(elixir.item))
    else
      cell:Set(elixir.missing and "missing" or "empty")
    end
  end
  frame:Show()
end

-- result: ns.Raid.Judge's; status: { left = seconds of the running ready check|nil, demo, allowed, order, rule, now }
function RaidUI.Render(result, status)
  if not win then Build() end
  local L = ns.L
  current = { result = result, status = status }
  local list = ns.Raid.Sort(result.rows, status.order)
  local columns, elixirs, width = Columns(result)
  local count = math.max(1, math.ceil(#list / PER_HALF))
  for i = 1, math.max(count, #halves) do
    local half = Half(i)
    if i <= count then
      DrawHead(half, PAD + (i - 1) * (width + HALF_GAP), result, columns, elixirs)
    else
      half.player:Hide()
      for _, button in ipairs(half.buttons) do button:Hide() end
    end
  end
  local last, lastHalf
  for i, row in ipairs(list) do
    local half, line = math.ceil(i / PER_HALF), (i - 1) % PER_HALF
    local frame = RowFrame(i)
    Put(frame, win, PAD + (half - 1) * (width + HALF_GAP), HEAD + COLUMNS_H + line * ROW)
    frame:SetWidth(width)
    DrawRow(frame, row, status.order ~= "gaps" and (row.group ~= last or half ~= lastHalf), columns, elixirs, status.rule)
    last, lastHalf = row.group, half
  end
  for i = #list + 1, #rows do rows[i]:Hide() end

  win.Rule:SetText(RuleText())
  win.Order:SetText(L.RAID_GAPS_FIRST)
  local label = win.Order:GetFontString()
  if label then label:SetTextColor(1, status.order == "gaps" and 1 or 0.82, status.order == "gaps" and 1 or 0) end
  win.Announce:SetEnabled(result.gaps > 0)
  win.Check:SetEnabled(status.allowed == true and not status.demo)
  win.Title:SetText(status.demo and L.RAID_DEMO or L.RAID_TITLE)
  win.Sum:SetText(L.RAID_READY:format(result.ready, result.total) .. ", "
    .. (result.gaps > 0 and ("|cffff5a4a%s|r"):format(L.RAID_WITH_GAPS:format(result.gaps)) or ("|cff4fdc4f%s|r"):format(L.RAID_NO_GAPS)))
  local footer = win.Rule:GetWidth() + win.Order:GetWidth() + win.Announce:GetWidth() + win.Check:GetWidth() + 30
  local total = math.max(count * width + (count - 1) * HALF_GAP, footer) + 2 * PAD
  local height = HEAD + COLUMNS_H + math.min(PER_HALF, math.max(1, #list)) * ROW + FOOT
  win:SetSize(total, height)
  -- (40 players on a narrow screen; on the screenshot stage as large as the screen allows)
  local screen, screenH = UIParent.GetWidth and UIParent:GetWidth(), UIParent.GetHeight and UIParent:GetHeight()
  local scale = Staged() and ns.Shots.ZOOM or 1
  if type(screen) == "number" and screen > 600 then scale = math.min(scale, (screen - 20) / total) else scale = 1 end
  if Staged() and type(screenH) == "number" and screenH > 400 then scale = math.min(scale, (screenH - 40) / height) end
  if win.SetScale then win:SetScale(scale) end

  if status.left then
    local endsAt = status.now + status.left
    -- the same check goes on: its length stays, the bar does not jump
    if not (shown and shown.endsAt and math.abs(shown.endsAt - endsAt) < 1) then shown = { endsAt = endsAt, length = status.left } end
    win:SetScript("OnUpdate", Countdown)
  else
    shown = nil
  end
  Countdown()
end

function RaidUI.Show()
  if not win then return end
  Place()
  win:Show()
end

function RaidUI.Hide()
  if win then win:Hide() end
end

function RaidUI.IsShown()
  return win ~= nil and win:IsShown() == true
end

-- for the tests
function RaidUI.Rows() return rows end
function RaidUI.Halves() return halves end
