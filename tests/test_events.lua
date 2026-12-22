-- Game/Events.lua: debounced refresh, combat-safe rendering, spec re-decision, automatic show and hide
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")
local FILES = { "Locales/enUS.lua", "Locales/deDE.lua", "Locales/Locales.lua", "Core/Runtime.lua",
  "Data/Groups.lua", "Data/Items.lua", "Data/Specs.lua", "Core/Spec.lua", "Core/Custom.lua", "Core/Board.lua",
  "Game/Talents.lua", "Game/State.lua", "Game/Events.lua" }

-- A world whose UI only records what it was asked to do; the board starts closed, as after a login
local function World(game)
  local world = MAKE(T, { files = FILES, game = game })
  local ui = { calls = {}, shown = false }
  function ui.Render(rows, spec) ui.calls[#ui.calls + 1] = "render:" .. tostring(spec) end
  function ui.Update() ui.calls[#ui.calls + 1] = "update" end
  function ui.Show(reason) ui.shown = true ui.calls[#ui.calls + 1] = "show:" .. reason end
  function ui.Hide(reason) ui.shown = false ui.calls[#ui.calls + 1] = "hide:" .. reason end
  function ui.IsShown() return ui.shown end
  world.ns.UI = ui
  world.ui = ui
  world.env.BuffyCharDB = {}
  world.ns.GameTalents.Points = function() return world.points end
  world.points = { 31, 20, 0 }
  world.ns.Events.HookHost()
  return world
end

local function OpenWorld(game)
  local world = World(game)
  world.env.CharacterFrame._shown = true
  world.ui.shown = true
  return world
end

-- Counts the calls of space[name] from now on
local function Spy(space, name)
  local spy, original = { calls = 0 }, space[name]
  space[name] = function(...)
    spy.calls = spy.calls + 1
    return original(...)
  end
  return spy
end

local function Count(list, value)
  local n = 0
  for _, v in ipairs(list) do if v == value then n = n + 1 end end
  return n
end

T.describe("Events", function()
  T.it("renders once after the debounce", function()
    local world = OpenWorld()
    world.Fire("BAG_UPDATE_DELAYED")
    world.Fire("UNIT_AURA", "player")
    T.eq(world.ui.calls, {})
    world.RunTimers()
    T.eq(world.ui.calls, { "render:WARRIOR_ARMS" })
    T.eq(world.errors, {})
  end)

  T.it("renders again when the group changes", function()
    local world = OpenWorld()
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers()
    T.eq(world.ui.calls, { "render:WARRIOR_ARMS" })
  end)

  T.it("ignores other units' auras", function()
    local world = OpenWorld()
    world.Fire("UNIT_AURA", "raid3")
    world.RunTimers()
    T.eq(world.ui.calls, {})
  end)

  T.it("only updates in combat and renders after it", function()
    local world = OpenWorld()
    world.game.combat = true
    world.Fire("UNIT_AURA", "player")
    world.RunTimers()
    T.eq(world.ui.calls, { "update" })
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(Count(world.ui.calls, "render:WARRIOR_ARMS"), 1)
  end)

  T.it("reads nothing while the board is closed, in combat or out of it", function()
    local world = World()
    local read, talents = Spy(world.ns.State, "Read"), Spy(world.ns.GameTalents, "Points")
    for _, combat in ipairs({ false, true }) do
      world.game.combat = combat
      for _, event in ipairs({ "UNIT_AURA", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_EQUIPMENT_CHANGED" }) do
        world.Fire(event, "player")
        world.RunTimers()
      end
    end
    T.eq(read.calls, 0)
    T.eq(talents.calls, 0)
    T.eq(world.ui.calls, {})
  end)

  T.it("drops a refresh that is still waiting when the board closes", function()
    local world = OpenWorld()
    local read = Spy(world.ns.State, "Read")
    world.Fire("UNIT_AURA", "player")
    world.ns.Events.Hide("manual")
    world.RunTimers()
    T.eq(read.calls, 0)
  end)

  T.it("draws the board before it shows, with the talents as they are now", function()
    local world = World()
    T.eq(world.ns.Events.CurrentSpec(), "WARRIOR_ARMS")
    world.points = { 5, 31, 0 }
    world.Fire("PLAYER_TALENT_UPDATE")
    world.ns.Events.Show("manual")
    T.eq(world.ui.calls, { "render:WARRIOR_FURY", "show:manual" })
    T.eq(world.errors, {})
  end)

  T.it("re-decides the spec after a talent change and saves it", function()
    local world = OpenWorld({ class = "MAGE" })
    world.points = { 0, 0, 31 }
    world.Fire("TRAIT_CONFIG_UPDATED")
    world.RunTimers()
    T.eq(world.ns.Events.CurrentSpec(), "MAGE_FROST")
    T.eq(world.env.BuffyCharDB.lastSpec, "MAGE_FROST")
    T.eq(world.ui.calls[#world.ui.calls], "render:MAGE_FROST")
  end)

  T.it("decides again once the talent config is ready after login", function()
    local world = World()
    world.points = nil
    world.Fire("PLAYER_ENTERING_WORLD")
    world.RunTimers()
    T.eq(world.ns.Events.CurrentSpec(), "WARRIOR_ARMS")
    world.points = { 5, 31, 0 }
    world.Fire("TRAIT_CONFIG_LIST_UPDATED")
    world.RunTimers()
    T.eq(world.ns.Events.CurrentSpec(), "WARRIOR_FURY")
    world.points = { 0, 5, 31 }
    world.Fire("PLAYER_TALENT_UPDATE")
    T.eq(world.ns.Events.CurrentSpec(), "WARRIOR_PROT")
  end)

  T.it("follows a forced spec from the options", function()
    local world = World({ class = "DRUID" })
    world.points = { 0, 31, 20 }
    world.env.BuffyCharDB.forcedSpec = "DRUID_BEAR"
    world.ns.Events.SpecChanged()
    world.RunTimers()
    T.eq(world.ns.Events.CurrentSpec(), "DRUID_BEAR")
  end)

  T.it("tests another class's spec without touching the player's own", function()
    local world = OpenWorld()
    world.ns.Events.SpecChanged()
    world.ns.Events.Test("PRIEST_HOLY")
    world.RunTimers()
    T.eq(world.ui.calls[#world.ui.calls], "render:PRIEST_HOLY")
    T.eq(world.ns.Events.CurrentSpec(), "PRIEST_HOLY")
    T.eq(world.ns.Events.OwnSpec(), "WARRIOR_ARMS")
    world.Fire("PLAYER_TALENT_UPDATE")
    T.eq(world.ns.Events.CurrentSpec(), "PRIEST_HOLY")
    T.eq(world.env.BuffyCharDB, { lastSpec = "WARRIOR_ARMS" })
    world.ns.Events.Test(nil)
    world.RunTimers()
    T.eq(world.ui.calls[#world.ui.calls], "render:WARRIOR_ARMS")
    T.eq(world.errors, {})
  end)

  T.it("shows on ready check once switched on, and hides on pull when auto-shown", function()
    local world = World()
    world.env.BuffyCharDB.auto = { readyCheck = true }
    world.Fire("READY_CHECK")
    T.eq(world.ui.shown, true)
    world.Fire("PLAYER_REGEN_DISABLED")
    T.eq(world.ui.shown, false)
    T.eq(Count(world.ui.calls, "hide:pull"), 1)
  end)

  local function Pull(world)
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = true
  end
  local function FightOver(world)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
  end

  T.it("hides in combat when opened by hand, and comes back after every fight", function()
    local world = World()
    world.ns.Events.Toggle()
    for _ = 1, 2 do
      Pull(world)
      T.eq(world.ui.shown, false)
      FightOver(world)
      T.eq(world.ui.shown, true)
    end
    world.ns.Events.Toggle()
    Pull(world)
    FightOver(world)
    T.eq(world.ui.shown, false)
    T.eq(world.errors, {})
  end)

  T.it("is drawn anew before it comes back after a fight", function()
    local world = World()
    world.ns.Events.Toggle()
    Pull(world)
    world.ui.calls = {}
    world.Fire("UNIT_AURA", "player")
    world.RunTimers()
    T.eq(world.ui.calls, {})
    FightOver(world)
    T.eq(world.ui.calls, { "render:WARRIOR_ARMS", "show:manual" })
  end)

  T.it("stays closed after the fight when it had opened itself", function()
    local world = World()
    world.env.BuffyCharDB.auto = { readyCheck = true }
    world.Fire("READY_CHECK")
    T.eq(world.ui.shown, true)
    Pull(world)
    FightOver(world)
    T.eq(world.ui.shown, false)
  end)

  T.it("brings a board that showed by itself back after the fight when closing on the pull is off", function()
    local world = World()
    world.env.BuffyCharDB.auto = { closeOnPull = false, readyCheck = true }
    world.Fire("READY_CHECK")
    Pull(world)
    T.eq(world.ui.shown, false)
    FightOver(world)
    T.eq(world.ui.shown, true)
  end)

  T.it("opens and closes with the character window", function()
    local world = World()
    world.env.CharacterFrame:Show()
    T.eq(world.ui.shown, true)
    T.eq(world.ui.calls, { "render:WARRIOR_ARMS", "show:manual" })
    world.env.CharacterFrame:Hide()
    T.eq(world.ui.shown, false)
  end)

  T.it("shows the board alone without opening the character window, and hides it again", function()
    local world = World()
    world.ns.Events.Toggle()
    T.eq(world.env.CharacterFrame:IsShown(), false)
    T.eq(world.ui.shown, true)
    world.ns.Events.Toggle()
    T.eq(world.ui.shown, false)
  end)

  T.it("keeps a board that showed by itself on the pull while the player has the character window open", function()
    local world = World()
    world.env.CharacterFrame:Show()
    world.env.BuffyCharDB.auto = { readyCheck = true }
    world.Fire("READY_CHECK")
    Pull(world)
    FightOver(world)
    T.eq(world.ui.shown, true)
  end)

  T.it("waits with the board until after the fight when the character window opens in combat", function()
    local world = World()
    world.game.combat = true
    world.env.CharacterFrame:Show()
    T.eq(world.ui.shown, false)
    FightOver(world)
    T.eq(world.ui.shown, true)
  end)

  T.it("does not bring the board back after the fight when the character window was closed in it", function()
    local world = World()
    world.env.CharacterFrame:Show()
    Pull(world)
    world.env.CharacterFrame:Hide()
    FightOver(world)
    T.eq(world.ui.shown, false)
  end)

  T.it("drops a show of a ready check in combat, which would open the board out of nowhere after the fight", function()
    local world = World()
    world.game.combat = true
    world.Fire("READY_CHECK")
    T.eq(world.ui.shown, false)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.ui.shown, false)
  end)

  T.it("keeps a show asked for by hand in combat for after the fight", function()
    local world = World()
    world.game.combat = true
    world.ns.Events.Show("manual")
    T.eq(world.ui.shown, false)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.ui.shown, true)
  end)

  T.it("shows nothing by itself by default, neither on entering a raid nor on a ready check", function()
    local world = World()
    world.game.instance = "raid"
    world.Fire("PLAYER_ENTERING_WORLD")
    T.eq(world.ui.shown, false)
    world.Fire("READY_CHECK")
    T.eq(world.ui.shown, false)
  end)

  T.it("shows when entering a raid once switched on, once per entry", function()
    local world = World()
    world.env.BuffyCharDB.auto = { raid = true }
    world.game.instance = "raid"
    world.Fire("PLAYER_ENTERING_WORLD")
    T.eq(world.ui.shown, true)
    world.ns.Events.Toggle()
    world.Fire("ZONE_CHANGED_NEW_AREA")
    T.eq(world.ui.shown, false)
    world.game.instance = "none"
    world.Fire("ZONE_CHANGED_NEW_AREA")
    world.game.instance = "raid"
    world.Fire("ZONE_CHANGED_NEW_AREA")
    T.eq(world.ui.shown, true)
  end)

  T.it("does nothing automatic when the toggles are off", function()
    local world = World()
    world.env.BuffyCharDB.auto = { raid = false, readyCheck = false, closeOnPull = false }
    world.game.instance = "raid"
    world.Fire("PLAYER_ENTERING_WORLD")
    world.Fire("READY_CHECK")
    T.eq(world.ui.shown, false)
  end)

  T.it("refreshes when item data arrives", function()
    local world = OpenWorld()
    world.Fire("GET_ITEM_INFO_RECEIVED", 13510, true)
    world.RunTimers()
    T.eq(world.ui.calls, { "render:WARRIOR_ARMS" })
  end)
end)
