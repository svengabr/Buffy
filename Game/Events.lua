-- Events: when to read the game anew, which spec, when to rebuild the board and when to show it.
-- The board is a panel beside the character frame (UI/Board.lua): it shows when the character frame does and hides
-- with it. It holds secure buttons: in combat only colours, counts and cooldowns change (ns.UI.Update), the panel is
-- hidden from the pull on and comes back after the fight while the character frame is open. Opened in combat (the
-- character frame, the minimap button, /buffy), a board without secure buttons shows until its end. Showing the board
-- (Events.Show/Toggle, the ready check, entering a raid) without the character frame shows the panel alone in its
-- place (Buffy never opens the frame itself, see Apply); shown by itself, it goes on the pull (closeOnPull).
-- A closed board costs nothing: no event reads the game then, the board is drawn right before it shows.
local _, ns = ...

local Events = {}
ns.Events = Events

local DEBOUNCE = 0.2
local pending, renderAfterCombat = false, false
local spec, openedBy, lastInstance = nil, nil, nil
local test = nil -- the spec on trial (/buffy test), never saved: a reload ends it
local reopen = false -- hidden for the fight, to be shown again after it

local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end

-- The automatic showing (Options -> General): on unless switched off, except those here, off unless switched on
-- (showing the board on entering a raid or on a ready check surprised players, 0.5.1 and 0.5.2)
Events.AUTO_OFF = { raid = true, readyCheck = true }
function Events.Auto(key)
  local auto = ns.Char().auto
  local value = nil
  if type(auto) == "table" then value = auto[key] end -- (false stays false)
  if Events.AUTO_OFF[key] then return value == true end
  return value ~= false
end
local Auto = Events.Auto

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

-- The board to look at in combat
local function CombatShown()
  return ns.UI ~= nil and ns.UI.CombatShown ~= nil and ns.UI.CombatShown()
end
-- Open: the panel, or its handle (whose count is kept current too)
local function Open()
  return ns.UI ~= nil and (ns.UI.IsShown() or CombatShown() or (ns.UI.HandleShown ~= nil and ns.UI.HandleShown()))
end
local function Staged() return ns.Shots ~= nil and ns.Shots.staged == true end
local function Host() return rawget(_G, "CharacterFrame") end
-- (a board in a window of its own has nothing to do with the character frame)
local function Detached() return ns.UI ~= nil and ns.UI.Detached ~= nil and ns.UI.Detached() end
local function HostShown()
  if Detached() then return false end
  local host = Host()
  return host ~= nil and ns.Try(host.IsShown, host) == true
end

-- The game state for the class looked at: its gear and everything it could use, not the player's own
local function AsTest(state)
  state.trueEngineer = state.engineer
  state.gear, state.engineer, state.known, state.usesAmmo = ns.Spec.TypicalGear(test), true, nil, nil
end

-- The rows of a spec from the game as it is now, whatever the board shows (UI/Ready.lua); every row has its icons,
-- also what is not carried. change (optional): function(state, opts) -> the state to use instead
function Events.ReadRows(specKey, change)
  local state, opts = ns.State.Read(), Events.BoardOptions()
  opts.onlyCarried = false
  opts.custom = ns.Custom.Of(ns.Account().custom, specKey)
  if test and specKey == test then AsTest(state) end
  if change then state = change(state, opts) end
  return ns.Board.Build(state, specKey, opts), state.now
end

local function Draw()
  local state, opts = ns.State.Read(), Events.BoardOptions()
  if test then AsTest(state) end
  -- (/buffy shots: made-up consumables, Core/Demo.lua)
  if ns.Demo and ns.Demo.on then state = ns.Demo.State(state, Events.CurrentSpec(), opts, ns.Demo.startedAt) end
  opts.custom = ns.Custom.Of(ns.Account().custom, Events.CurrentSpec())
  local rows = ns.Board.Build(state, Events.CurrentSpec(), opts)
  if InCombat() then
    if CombatShown() then
      ns.UI.RenderCombat(rows, Events.CurrentSpec(), state.remembered)
    else
      ns.UI.Update(rows)
    end
    renderAfterCombat = true
  else
    ns.UI.Render(rows, Events.CurrentSpec())
  end
end

-- Read the game and draw the board now (after a change in edit mode), outside of combat
function Events.Redraw()
  if Open() and not InCombat() then ns.SafeCall(Draw) end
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

-- Draws the panel and shows it (folded, only its handle shows); in combat the board to look at, and the panel after it
local function ShowPanel(reason)
  if not ns.UI then return end
  if InCombat() then
    reopen = true
    if ns.UI.ShowCombat then
      ns.UI.ShowCombat()
      ns.SafeCall(Draw)
    end
    return
  end
  reopen = false
  ns.SafeCall(Draw)
  ns.UI.Show(reason)
end

-- /buffy shots ended by a pull hid the board itself: it comes back after the fight
function Events.ReopenAfterCombat() reopen = true end

-- The character frame opened (by the player): the panel comes with it
function Events.HostShown()
  if Staged() or Detached() then return end -- (/buffy shots hides the interface with the character frame in it)
  ShowPanel(openedBy or "manual")
end

-- The character frame closed: the panel goes with it
function Events.HostHidden()
  if Staged() or Detached() then return end
  openedBy, reopen = nil, false
  if ns.UI then ns.UI.Hide("host") end
end

local function Unfold() -- (asked for: a folded panel opens)
  if ns.UI.Folded and ns.UI.Folded() then ns.Char().fold, ns.Char().folded = nil, nil end
end

-- Buffy never opens or closes the character frame itself: called from addon code, the frame's own scripts run
-- tainted and fail on Forever's secret values (the player frame's health text). Showing the board without the
-- frame (the ready check, entering a raid, /buffy) shows the panel alone, where it docks; the
-- key binding clicks the game's character button securely (UI/Commands.lua) and opens the real frame.
local function Apply(action, reason)
  if not ns.UI then return end
  if InCombat() then
    -- (only what the player asked for: a board that opens by itself is no help in a fight, and none after it either)
    if action == "hide" then
      openedBy, reopen = nil, false
      ns.UI.Hide(reason)
    elseif reason ~= "auto" then
      Unfold()
      openedBy = reason
      ShowPanel(reason)
    end
    return
  end
  if action == "show" then
    Unfold()
    if not ns.UI.IsShown() then
      openedBy = reason
      ShowPanel(reason)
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
-- With the character frame open the board folds into its handle instead of going away
function Events.Toggle()
  if InCombat() then
    if CombatShown() then Events.Hide("manual") else Events.Show("manual") end
  elseif not (ns.UI and ns.UI.IsShown()) then
    Events.Show("manual")
  elseif HostShown() and ns.UI.SetFolded then
    ns.UI.SetFolded(true)
  else
    Events.Hide("manual")
  end
end

-- Another layout was chosen (UI.SetLayoutKey, outside of combat): show it at once, the board beside the character
-- frame only when that is open or the board was
function Events.WindowChanged()
  if Detached() or HostShown() or Open() then
    openedBy = "manual"
    ShowPanel("manual")
  end
  if ns.Minimap then ns.Minimap.Update() end
  if Events.BindKey then Events.BindKey() end
end

-- Hooks the character frame once it exists (it may load after Buffy)
local hooked = false
local function HookHost()
  local host = Host()
  if hooked or not host or not host.HookScript then return end
  hooked = true
  host:HookScript("OnShow", function() ns.SafeCall(Events.HostShown) end)
  host:HookScript("OnHide", function() ns.SafeCall(Events.HostHidden) end)
  if ns.Try(host.IsShown, host) then Events.HostShown() end
end
Events.HookHost = HookHost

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
  "PLAYER_REGEN_ENABLED", "ADDON_LOADED", "PLAYER_LOGIN" }) do
  pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, arg1)
  local unit = REFRESH[event]
  if unit then
    if unit == true or arg1 == unit then Events.Refresh() end
  elseif RESPEC[event] then
    Events.SpecChanged()
  elseif event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then
    HookHost()
  elseif event == "PLAYER_ENTERING_WORLD" then
    HookHost()
    ns.State.Prime()
    Events.SpecChanged()
    ZoneChanged()
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    ZoneChanged()
    Events.Refresh()
  elseif event == "READY_CHECK" then
    if Auto("readyCheck") then Events.Show("auto") end
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- (fires before the lockdown begins: the panel can still be hidden; its secure buttons must not show in combat.
    -- /buffy shots puts everything back itself.)
    ns.State.Remember()
    if Staged() then return end
    if ns.UI and (ns.UI.IsShown() or (ns.UI.HandleShown and ns.UI.HandleShown())) then
      -- (shown by itself and the character frame closed: it does not come back after the fight)
      local auto = openedBy == "auto" and not HostShown()
      if not InCombat() then ns.UI.Hide("pull") end
      if auto and Auto("closeOnPull") then
        openedBy, reopen = nil, false
      else
        reopen = true
      end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if ns.UI and ns.UI.HideCombat then ns.UI.HideCombat() end
    if reopen then ShowPanel(openedBy or "manual") end
    reopen = false
    if renderAfterCombat then
      renderAfterCombat = false
      Events.Refresh()
    end
  end
end)
