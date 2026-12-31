-- /buffy and /bfy, and the key binding (Bindings.xml)
local _, ns = ...

local function Print(...) ns.Print(table.concat({ ... }, " ")) end

-- What Buffy read: class, talent points, spec, auras, weapon enchants, gear (to report a wrong board)
local function Debug()
  local _, classFile = ns.Try(rawget(_G, "UnitClass"), "player")
  local points = ns.GameTalents.Points()
  local char = ns.Char()
  Print("class", tostring(classFile), "points", points and table.concat(points, "/") or "none",
    "spec", tostring(ns.Events.CurrentSpec()), "forced", tostring(char.forcedSpec), "last", tostring(char.lastSpec),
    "test", tostring(ns.Events.TestSpec()))
  local state = ns.State.Read()
  for id, aura in pairs(state.auras) do
    Print("aura", tostring(aura.name), id, aura.expires and math.floor(aura.expires - state.now) .. "s" or "-")
  end
  for hand, enchant in pairs(state.weapon) do
    Print("weapon", hand, "enchant", tostring(enchant.enchant), enchant.expires and math.floor(enchant.expires - state.now) .. "s" or "-")
  end
  local gear = state.gear
  Print("gear", "MH", tostring(gear.MH), "OH", tostring(gear.OH), "ranged", tostring(gear.ranged),
    "twoHand", tostring(gear.twoHand), "engineer", tostring(state.engineer))
end

-- Consumables in the bags Buffy does not know, with their IDs (to add them to Data/Items.lua)
local function Scan()
  local C = rawget(_G, "C_Container") or {}
  local info = (rawget(_G, "C_Item") or {}).GetItemInfoInstant
  local seen, found = {}, 0
  for bag = 0, 4 do
    for slot = 1, ns.Try(C.GetContainerNumSlots, bag) or 0 do
      local id = ns.Try(C.GetContainerItemID, bag, slot)
      if id and not seen[id] and not ns.Data.ITEMS[id] then
        seen[id] = true
        local classID = select(6, ns.Try(info, id))
        if classID == 0 then
          if found == 0 then ns.Print(ns.L.SCAN_HEAD) end
          found = found + 1
          Print(id, tostring(ns.Try((rawget(_G, "C_Item") or {}).GetItemNameByID, id)))
        end
      end
    end
  end
  if found == 0 then ns.Print(ns.L.SCAN_NONE) end
end

-- /buffy test: a menu of every spec; "test holy priest" that spec; "test next" the one after; "test off" ends it
local function Test(words)
  if words == "" then
    ns.Events.Show("manual")
    ns.Widgets.OpenMenu(ns.UI.frame, ns.UI.TestItems())
  elseif words == "off" then
    ns.UI.TestSpec(nil)
  elseif words == "next" then
    local all, current = ns.Spec.All(), ns.Events.CurrentSpec()
    local at = 0
    for i, key in ipairs(all) do if key == current then at = i end end
    ns.UI.TestSpec(all[at % #all + 1])
  else
    local key = ns.Spec.Find(words, function(each) return ns.L["SPEC_" .. each] end)
    if key then ns.UI.TestSpec(key) else ns.Print(ns.L.TEST_UNKNOWN:format(words)) end
  end
end

-- /buffy raid: the raid check; "raid test" (or "raid test 40") with made-up players; "raid debug": what the client says
-- about each member, and the buffs of the target (to report a wrong row)
local function RaidCommand(words)
  if words == "" then
    ns.RaidCheck.Toggle()
  elseif words == "debug" then
    ns.RaidCheck.Debug()
  elseif words:find("^test") then
    ns.RaidCheck.Open(words:find("40") and 40 or 20)
  else
    ns.Print(ns.L.HELP)
  end
end

local COMMANDS = {
  options = function() ns.UI.ToggleOptions() end,
  reset = function() ns.UI.ResetPosition() end,
  debug = Debug,
  scan = Scan,
  ready = function() ns.ReadyStrip.Preview() end,
  ["ready test"] = function() ns.ReadyStrip.Preview(true) end,
  shots = function() ns.Shots.Run() end,
  help = function() ns.Print(ns.L.HELP) end,
}

SLASH_BUFFY1 = "/buffy"
SLASH_BUFFY2 = "/bfy"
SlashCmdList.BUFFY = function(msg)
  msg = tostring(msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "" then
    ns.Events.Toggle()
  elseif msg == "test" or msg:find("^test%s") then
    ns.SafeCall(Test, msg:match("^test%s*(.*)$"))
  elseif msg == "raid" or msg:find("^raid%s") then
    ns.SafeCall(RaidCommand, msg:match("^raid%s*(.*)$"))
  elseif COMMANDS[msg] then
    ns.SafeCall(COMMANDS[msg])
  else
    ns.Print(ns.L.HELP)
  end
end

-- Key binding (Bindings.xml): a secure click on the game's character button, so the character frame opens as with
-- C (Buffy's own code must not open it: its scripts would run tainted, Game/Events.lua), and the board with it.
-- With the board in a window of its own the secure click does nothing, and the button shows or hides that window.
BINDING_HEADER_BUFFY = "BuffY"
local BINDING = "CLICK BuffyCharacterButton:LeftButton"
local character = ns.CreateFrame("Button", "BuffyCharacterButton", UIParent, "SecureActionButtonTemplate")
character:RegisterForClicks("AnyUp", "AnyDown")
character:Hide()
character:HookScript("OnClick", function(_, _, down)
  if not down and ns.UI.Detached() then ns.Events.Toggle() end
end)

local waiting = ns.CreateFrame("Frame")
local function Bind()
  rawset(_G, "BINDING_NAME_" .. BINDING, ns.L.BINDING_TOGGLE)
  local micro = rawget(_G, "CharacterMicroButton")
  if ns.Try(rawget(_G, "InCombatLockdown")) then
    waiting:RegisterEvent("PLAYER_REGEN_ENABLED") -- (a /reload in combat)
    return
  end
  waiting:UnregisterEvent("PLAYER_REGEN_ENABLED")
  character:SetAttribute("type", not ns.UI.Detached() and "click" or nil)
  if micro then character:SetAttribute("clickbutton", micro) end
end
ns.Events.BindKey = Bind
waiting:SetScript("OnEvent", Bind)
Bind()
local previous = ns.OnLoaded
ns.OnLoaded = function()
  if previous then previous() end
  Bind()
end
