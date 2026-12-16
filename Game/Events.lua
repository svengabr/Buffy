-- Events: when to read the game anew, which spec, when to rebuild the board and when to show it.
-- The board is a secure frame: in combat only colours, counts and cooldowns change (ns.UI.Update); a rebuild
-- (ns.UI.Render) and any show or hide wait for PLAYER_REGEN_ENABLED. Every show/hide goes through here
-- (Events.Show/Hide/Toggle), so Buffy knows who opened the board: hidden on the pull, it comes back after the
-- fight when the player had opened it, and stays closed when it had opened itself.
-- A closed board costs nothing: no event reads the game then, the board is drawn right before it shows.
local _, ns = ...

local Events = {}
ns.Events = Events

local DEBOUNCE = 0.2
local pending, renderAfterCombat, queued = false, false, nil
local spec, openedBy, lastInstance = nil, nil, nil
local test = nil -- the spec on trial (/buffy test), never saved: a reload ends it
local reopen = false -- hidden for the fight, to be shown again after it

local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end

local function Auto(key)
  local auto = ns.Char().auto
  return not (type(auto) == "table" and auto[key] == false)
end

local function InRaid()
  local _, kind = ns.Try(rawget(_G, "IsInInstance"))
  return kind == "raid"
end

-- The board's options from the settings (Core/Board.lua opts)
function Events.BoardOptions()
  local char = ns.Char()
  local carried = char.onlyCarried
  return { optional = char.optional or {}, hidden = char.hidden or {},
    onlyCarried = carried == "always" or (carried == "raid" and InRaid()) }
end

local function Decide()
  local _, classFile = ns.Try(rawget(_G, "UnitClass"), "player")
  local char = ns.Char()
  local points = ns.GameTalents.Points()
  local worn = classFile == "DRUID" and ns.State.Worn() or nil
  spec = ns.Spec.Decide(classFile, points, worn, char.lastSpec, char.forcedSpec)
  if spec and points then char.lastSpec = spec end
  return spec
end

-- The player's own spec, and the one the board shows: the spec on trial, else the own one
function Events.OwnSpec()
  return spec or Decide()
end

function Events.CurrentSpec()
  return test or Events.OwnSpec()
end

function Events.TestSpec() return test end

-- Shows the board as a player of specKey (any class) would see it, with the player's own bags and buffs but gear
-- typical for the spec; nil ends it
function Events.Test(specKey)
  test = ns.Data.SPECS[specKey or ""] and specKey or nil
  Events.Refresh()
end

local function Open() return ns.UI ~= nil and ns.UI.IsShown() end

local function Draw()
  local state, opts = ns.State.Read(), Events.BoardOptions()
  if test then state.gear, state.engineer = ns.Spec.TypicalGear(test), true end
  -- (/buffy shots: made-up consumables, Core/Demo.lua)
  if ns.Demo and ns.Demo.on then state = ns.Demo.State(state, Events.CurrentSpec(), opts, ns.Demo.startedAt) end
  local rows = ns.Board.Build(state, Events.CurrentSpec(), opts)
  if InCombat() then
    ns.UI.Update(rows)
    renderAfterCombat = true
  else
    ns.UI.Render(rows, Events.CurrentSpec())
  end
end

-- Read the game and show the result a moment later (many events come in bursts); nothing while the board is
-- closed, also when it closes in that moment
function Events.Refresh()
  if pending or not Open() then return end
  pending = true
  C_Timer.After(DEBOUNCE, function()
    pending = false
    if Open() then ns.SafeCall(Draw) end
  end)
end

-- Rebuild the board once the fight is over (a change that needs the secure frames)
function Events.RenderAfterCombat()
  renderAfterCombat = true
end

-- The talents or the worn gear changed, or the options' spec: decide the spec anew, once it is asked for
-- (reading the talents is many calls, and this comes with every weapon swap)
function Events.SpecChanged()
  spec = nil
  Events.Refresh()
end

local function Apply(action, reason)
  if not ns.UI then return end
  if InCombat() then
    queued = { action = action, reason = reason }
    return
  end
  reopen = false
  if action == "show" then
    if not ns.UI.IsShown() then
      openedBy = reason
      ns.SafeCall(Draw)
      ns.UI.Show(reason)
    elseif reason == "manual" then
      openedBy = "manual"
    end
  elseif ns.UI.IsShown() then
    openedBy = nil
    ns.UI.Hide(reason)
  end
end

function Events.Show(reason) Apply("show", reason or "manual") end
function Events.Hide(reason) Apply("hide", reason or "manual") end
function Events.Toggle()
  if ns.UI and ns.UI.IsShown() then Events.Hide("manual") else Events.Show("manual") end
end

local function ZoneChanged()
  local raid = InRaid()
  if raid and lastInstance ~= "raid" and Auto("raid") then Events.Show("auto") end
  lastInstance = raid and "raid" or "other"
end

local REFRESH = { BAG_UPDATE_DELAYED = true, BAG_UPDATE_COOLDOWN = true, GET_ITEM_INFO_RECEIVED = true,
  GROUP_ROSTER_UPDATE = true,
  UNIT_AURA = "player", UNIT_INVENTORY_CHANGED = "player" }
-- (TRAIT_CONFIG_LIST_UPDATED: the talent config is ready, which can be after PLAYER_ENTERING_WORLD at login)
local RESPEC = { TRAIT_CONFIG_UPDATED = true, TRAIT_CONFIG_LIST_UPDATED = true, PLAYER_TALENT_UPDATE = true,
  ACTIVE_TALENT_GROUP_CHANGED = true, CHARACTER_POINTS_CHANGED = true, PLAYER_EQUIPMENT_CHANGED = true }

local frame = ns.CreateFrame("Frame")
for event in pairs(REFRESH) do pcall(frame.RegisterEvent, frame, event) end
for event in pairs(RESPEC) do pcall(frame.RegisterEvent, frame, event) end
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "READY_CHECK", "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED" }) do
  pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, arg1)
  local unit = REFRESH[event]
  if unit then
    if unit == true or arg1 == unit then Events.Refresh() end
  elseif RESPEC[event] then
    Events.SpecChanged()
  elseif event == "PLAYER_ENTERING_WORLD" then
    ns.State.Prime()
    Events.SpecChanged()
    ZoneChanged()
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    ZoneChanged()
    Events.Refresh()
  elseif event == "READY_CHECK" then
    if Auto("readyCheck") then Events.Show("auto") end
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- (fires before the lockdown begins: the board can still be hidden)
    if Auto("closeOnPull") and ns.UI and ns.UI.IsShown() then
      local byHand = openedBy ~= "auto"
      Events.Hide("pull")
      reopen = byHand
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if reopen then Events.Show("manual") end
    if queued then
      local q = queued
      queued = nil
      Apply(q.action, q.reason)
    end
    if renderAfterCombat then
      renderAfterCombat = false
      Events.Refresh()
    end
  end
end)
