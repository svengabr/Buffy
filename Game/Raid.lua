-- The raid check in the game: reads the members of the group, their buffs and their answers, and learns their specs by
-- inspecting them. It needs nobody else to have BuffY: everything comes from the player's own client.
-- Reads only while the window is open (UI/Raid.lua); inspecting goes on in the background, one member after the other,
-- for the leader and the assistants. In combat the game hides the buffs of others: the window closes on the pull.
local _, ns = ...

local RaidCheck = {}
ns.RaidCheck = RaidCheck

local DEBOUNCE = 0.5
local CHECK_TIME = 30     -- a ready check, when the event's own time is secret
local INSPECT_GAP = 1.5   -- seconds between two inspects
local INSPECT_WAIT = 4    -- seconds to wait for an answer
local INSPECT_READS = 3   -- the talents can come a moment after INSPECT_READY
local INSPECT_AGAIN = 30  -- seconds before somebody who did not answer is asked again
local INSPECT_OLD = 1800  -- seconds after which a spec is read anew (talents change between raids)
local WELL_FED = 19705

local answers = {}        -- [full name] = "yes"|"no"|"wait" of the last ready check
local endsAt = nil        -- while a ready check runs: when it ends
local specs = {}          -- [GUID] = { spec, at }
local askAgain = {}       -- [GUID] = time
local job = nil           -- the inspect under way: { unit, guid, class }
local stepping = false
local demo = nil          -- 20 or 40: the made-up raid
local pending = false
local result, judged = nil, nil

local function Global(name) return rawget(_G, name) end
local function Api(space, name) return (Global(space) or {})[name] end
local function Now() return ns.Try(Global("GetTime")) or 0 end
local function InCombat() return ns.Try(Global("InCombatLockdown")) == true end
local function InRaid() return ns.Try(Global("IsInRaid")) == true end
local function InGroup() return InRaid() or ns.Try(Global("IsInGroup")) == true end
local function IsOpen() return ns.RaidUI ~= nil and ns.RaidUI.IsShown() end

-- A value that is no secret, nil else
local function Plain(value)
  if ns.IsSecret(value) then return nil end
  return value
end

-- Leader or assistant: who may start a ready check, and for whom the window opens by itself
function RaidCheck.Allowed()
  if not InGroup() then return false end
  return ns.Try(Global("UnitIsGroupLeader"), "player") == true or ns.Try(Global("UnitIsGroupAssistant"), "player") == true
end

---------------------------------------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------------------------------------

function RaidCheck.Settings()
  local char = ns.Char()
  if type(char.raid) ~= "table" then char.raid = {} end
  return char.raid
end

-- What the raid leader asks for (settings keep only what differs)
-- (on the screenshot stage, UI/Shots.lua, the defaults: every picture looks the same)
local function Staged() return ns.Shots ~= nil and ns.Shots.staged == true end

function RaidCheck.Rule()
  if Staged() then return { flask = true, food = true, elixirs = 3 } end
  local s = RaidCheck.Settings()
  return { flask = s.flask ~= false, food = s.food ~= false, elixirs = tonumber(s.elixirs) or 3 }
end

function RaidCheck.SetRule(key, value)
  RaidCheck.Settings()[key] = value
  RaidCheck.Refresh()
end

---------------------------------------------------------------------------------------------------------
-- The members
---------------------------------------------------------------------------------------------------------

local function Units()
  local units = {}
  local n = Plain(ns.Try(Global("GetNumGroupMembers"))) or 0
  if InRaid() then
    for i = 1, n do units[i] = "raid" .. i end
  else
    units[1] = "player"
    for i = 1, n - 1 do units[#units + 1] = "party" .. i end
  end
  return units
end

local function IsPlayer(unit) return unit == "player" or ns.Try(Global("UnitIsUnit"), unit, "player") == true end

-- "First Last", "First-Last" (as the server wants it in a whisper): Forever gives the last name as UnitName's second value
local function Names(unit)
  local name, last = ns.Try(Global("UnitName"), unit)
  name, last = Plain(name), Plain(last)
  if type(name) ~= "string" then return nil end
  if type(last) ~= "string" or last == "" then return name, (name:gsub(" ", "-", 1)) end
  return name .. " " .. last, name .. "-" .. last
end

local STATUS = { ready = "yes", notready = "no", waiting = "wait" }
local function ReadAnswers()
  for _, unit in ipairs(Units()) do
    local _, full = Names(unit)
    local answer = STATUS[Plain(ns.Try(Global("GetReadyCheckStatus"), unit)) or ""]
    if full and answer then answers[full] = answer end
  end
end

local function Member(unit)
  local name, full = Names(unit)
  local _, class = ns.Try(Global("UnitClass"), unit)
  class = Plain(class)
  if not name or type(class) ~= "string" then return nil end
  local index = unit:match("^raid(%d+)$")
  local group = 1
  if index then group = Plain(select(3, ns.Try(Global("GetRaidRosterInfo"), tonumber(index)))) or 1 end
  local member = { unit = unit, name = name, full = full, class = class, group = group,
    online = Plain(ns.Try(Global("UnitIsConnected"), unit)) ~= false, answer = answers[full] }
  if IsPlayer(unit) then
    member.spec = ns.Events.OwnSpec()
  else
    local guid = Plain(ns.Try(Global("UnitGUID"), unit))
    member.spec = guid and specs[guid] and specs[guid].spec or nil
  end
  local hidden
  member.auras, member.auraNames, hidden = ns.State.Auras(unit)
  -- no buffs at all: none up, or the game hides them (secret values), or the member is too far away to know
  member.far = Plain(ns.Try(Global("UnitIsVisible"), unit)) == false
  member.readable = next(member.auraNames) ~= nil or next(member.auras) ~= nil or not (member.far or hidden > 0)
  return member
end

-- Reads and judges the raid (or the made-up one) and hands it to the window
local function Draw()
  local now = Now()
  local members, opts = {}, nil
  if demo then
    members, opts = ns.RaidDemo.Members(demo, now)
  else
    if endsAt then ReadAnswers() end
    for _, unit in ipairs(Units()) do members[#members + 1] = Member(unit) end
    opts = { itemName = function(id) return ns.Try(Api("C_Item", "GetItemNameByID"), id) end, itemSpell = ns.State.ItemSpell,
      wellFedName = ns.Try(Api("C_Spell", "GetSpellName"), WELL_FED), foodIcon = Plain(ns.Try(Api("C_Spell", "GetSpellTexture"), WELL_FED)) }
  end
  opts.now, opts.rule = now, RaidCheck.Rule()
  opts.spellName = function(id) return ns.Try(Api("C_Spell", "GetSpellName"), id) end
  result, judged = ns.Raid.Judge(members, opts), opts
  if endsAt and now >= endsAt then endsAt = nil end
  local staged = Staged() -- (the pictures show the made-up raid like a real one)
  ns.RaidUI.Render(result, { left = not demo and endsAt and endsAt - now or nil, demo = not staged and demo or nil,
    allowed = staged or RaidCheck.Allowed(), order = not staged and RaidCheck.Settings().order or "group", rule = judged.rule, now = now })
end

function RaidCheck.Refresh()
  if pending or not IsOpen() then return end
  pending = true
  C_Timer.After(DEBOUNCE, function()
    pending = false
    if IsOpen() then ns.SafeCall(Draw) end
  end)
end

---------------------------------------------------------------------------------------------------------
-- Specs: one inspect at a time
---------------------------------------------------------------------------------------------------------

local Step

local function InspectWindowOpen()
  local frame = Global("InspectFrame")
  return type(frame) == "table" and frame.IsShown ~= nil and frame:IsShown() == true
end

local function Candidate()
  local now = Now()
  for _, unit in ipairs(Units()) do
    if not IsPlayer(unit) and Plain(ns.Try(Global("UnitIsConnected"), unit)) ~= false
      and Plain(ns.Try(Global("UnitIsVisible"), unit)) ~= false then
      local guid = Plain(ns.Try(Global("UnitGUID"), unit))
      local known = guid and specs[guid]
      if guid and (not known or now - known.at > INSPECT_OLD) and (askAgain[guid] or 0) <= now
        and Plain(ns.Try(Global("CanInspect"), unit)) == true then
        return unit, guid
      end
    end
  end
end

local function StepLater()
  if stepping then return end
  stepping = true
  C_Timer.After(INSPECT_GAP, function()
    stepping = false
    ns.SafeCall(Step)
  end)
end

local function Finish(spec)
  local done = job
  job = nil
  if spec then
    specs[done.guid] = { spec = spec, at = Now() }
    RaidCheck.Refresh()
  end
  if not InspectWindowOpen() then ns.Try(Global("ClearInspectPlayer")) end
  StepLater()
end

function Step()
  if job or InCombat() or not RaidCheck.Allowed() or InspectWindowOpen() then return end
  if not (InRaid() or IsOpen()) then return end
  local unit, guid = Candidate()
  if not unit then return end
  local _, class = ns.Try(Global("UnitClass"), unit)
  job = { unit = unit, guid = guid, class = Plain(class) }
  askAgain[guid] = Now() + INSPECT_AGAIN
  ns.Try(Global("NotifyInspect"), unit)
  local this = job
  C_Timer.After(INSPECT_WAIT, function()
    if job == this and not this.answered then Finish(nil) end
  end)
end

-- The spec of the inspected unit, nil while its talents are not there or say nothing (Core/Spec.lua would guess then)
local function SpecOf(this)
  local points = ns.GameTalents.Points(true)
  if not points then return nil end
  local top, tops = math.max(points[1], points[2], points[3]), 0
  for i = 1, 3 do if points[i] == top then tops = tops + 1 end end
  if top < ns.Spec.MIN_POINTS or tops > 1 then return nil end
  return (ns.Spec.Decide(this.class, points, this.class == "DRUID" and ns.State.Worn(this.unit) or nil))
end

local function ReadInspect(this, n)
  if job ~= this then return end
  if Plain(ns.Try(Global("UnitGUID"), this.unit)) ~= this.guid then return Finish(nil) end -- (the raid was rearranged)
  -- a druid's gear, which tells bear from cat, arrives after the talents: look a second time
  local spec = not (this.class == "DRUID" and n == 1) and SpecOf(this) or nil
  if spec or n >= INSPECT_READS then return Finish(spec) end
  C_Timer.After(1, function() ns.SafeCall(ReadInspect, this, n + 1) end)
end

local function InspectReady(guid)
  if not job or job.answered or Plain(guid) ~= job.guid then return end
  job.answered = true
  ReadInspect(job, 1)
end

---------------------------------------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------------------------------------

local frame = ns.CreateFrame("Frame")
local ticker

-- size: 20 or 40 for the made-up raid, nil for the own group
function RaidCheck.Open(size)
  if not ns.RaidUI then return end
  if not size and not InGroup() then return ns.Print(ns.L.RAID_NO_GROUP) end
  if InCombat() then return ns.Print(ns.L.RAID_IN_COMBAT) end
  demo = size
  ns.State.Prime()
  ns.SafeCall(Draw)
  if not IsOpen() then
    ns.RaidUI.Show()
    pcall(frame.RegisterEvent, frame, "UNIT_AURA")
    -- (times run down, buffs run out, and somebody to inspect may have come near)
    ticker = C_Timer.NewTicker(5, function()
      RaidCheck.Refresh()
      ns.SafeCall(Step)
    end)
  end
  StepLater()
end

-- 20 or 40 while the made-up raid is on, nil for the own group
function RaidCheck.Size() return demo end

-- The window was closed, however that came (UI/Raid.lua)
function RaidCheck.Closed()
  frame:UnregisterEvent("UNIT_AURA")
  if ticker then ticker:Cancel() end
  ticker, demo = nil, nil
end

-- What the client says about each member, then the buffs of the target (/buffy raid debug, for bug reports)
function RaidCheck.Debug()
  for _, unit in ipairs(Units()) do
    local member = Member(unit)
    if member then
      local _, _, hidden = ns.State.Auras(unit)
      local n = 0
      for _ in pairs(member.auraNames) do n = n + 1 end
      ns.Print(("%s %s %s spec %s: %d buffs, %d hidden%s%s"):format(unit, member.name, member.class, tostring(member.spec), n, hidden,
        member.far and ", out of sight" or "", member.online and "" or ", offline"))
    end
  end
  local unit = ns.Try(Global("UnitExists"), "target") and "target" or "player"
  ns.Print("buffs of " .. unit .. ":")
  for name, aura in pairs((select(2, ns.State.Auras(unit)))) do
    ns.Print(("%s %s icon %s %s"):format(name, tostring(aura.spellID), tostring(aura.icon),
      aura.expires and math.floor(aura.expires - Now()) .. "s" or "-"))
  end
end

function RaidCheck.Toggle()
  if IsOpen() then ns.RaidUI.Hide() else RaidCheck.Open() end
end

function RaidCheck.SetOrder(order)
  RaidCheck.Settings().order = order ~= "group" and order or nil
  if IsOpen() then ns.SafeCall(Draw) end
end

function RaidCheck.NewCheck()
  if demo or not RaidCheck.Allowed() then return end
  ns.Try(Api("C_PartyInfo", "DoReadyCheck") or Global("DoReadyCheck"))
end

---------------------------------------------------------------------------------------------------------
-- Chat (only ever from a click)
---------------------------------------------------------------------------------------------------------

local function Send(lines, kind, target)
  local send = Api("C_ChatInfo", "SendChatMessage") or Global("SendChatMessage")
  local locked = ns.Try(Api("C_ChatInfo", "InChatMessagingLockdown")) == true
  if not demo and (locked or not send) then ns.Print(ns.L.RAID_CHAT_LOCKED) end
  for _, line in ipairs(lines) do
    if demo or locked or not send then ns.Print(line) else ns.Try(send, line, kind, nil, target) end
  end
end

-- Says who lacks the buff of one column (key), or everything, in the group's chat
function RaidCheck.Announce(key)
  if not result then return end
  local lines = ns.Raid.Lines(result, ns.L, key)
  if #lines == 0 then return ns.Print(ns.L.RAID_NOTHING_MISSING) end
  Send(lines, InRaid() and "RAID" or "PARTY")
end

-- Whispers a player what they lack and can fix themselves
function RaidCheck.Whisper(full)
  for _, row in ipairs(result and result.rows or {}) do
    if row.full == full then
      local text = ns.Raid.Whisper(row, ns.L)
      if text then Send({ text }, "WHISPER", full) else ns.Print(ns.L.RAID_NOTHING_MISSING) end
      return
    end
  end
end

---------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------

local function AutoOpen()
  local auto = ns.Char().auto
  return not (type(auto) == "table" and auto.raidCheck == false)
end

for _, event in ipairs({ "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "GROUP_ROSTER_UPDATE", "INSPECT_READY",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "UNIT_AURA" then
    -- (nameplates, targets and pets change all the time)
    if type(Plain(arg1)) == "string" and (arg1 == "player" or arg1:match("^raid%d") or arg1:match("^party%d")) then RaidCheck.Refresh() end
  elseif event == "READY_CHECK" then
    local left = Plain(arg2)
    for name in pairs(answers) do answers[name] = nil end
    endsAt = Now() + (type(left) == "number" and left > 0 and left or CHECK_TIME)
    if Staged() then
      return StepLater() -- (no real names in the pictures)
    elseif IsOpen() then
      demo = nil
      RaidCheck.Refresh()
    elseif InRaid() and RaidCheck.Allowed() and AutoOpen() and not InCombat() then -- (not in every dungeon group)
      RaidCheck.Open()
    end
    StepLater()
  elseif event == "READY_CHECK_CONFIRM" then
    local unit, ready = Plain(arg1), Plain(arg2)
    local _, full = Names(type(unit) == "string" and unit or "none")
    if full and ready ~= nil then answers[full] = ready and "yes" or "no" end
    RaidCheck.Refresh()
  elseif event == "READY_CHECK_FINISHED" then
    endsAt = nil
    RaidCheck.Refresh()
  elseif event == "GROUP_ROSTER_UPDATE" then
    RaidCheck.Refresh()
    StepLater()
  elseif event == "INSPECT_READY" then
    InspectReady(arg1)
  elseif event == "PLAYER_REGEN_DISABLED" then
    if IsOpen() then ns.RaidUI.Hide() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    StepLater()
  end
end)
