-- UI/Shots.lua: /buffy shots takes the gallery screenshots in front of a neutral backdrop and puts everything
-- back afterwards; combat ends it at once.
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")

local function Started()
  local world = MAKE(T, { game = { bags = { [13510] = 1 } } })
  world.shots = 0
  world.env.Screenshot = function() world.shots = world.shots + 1 end
  world.Fire("ADDON_LOADED", "Buffy")
  world.Fire("PLAYER_LOGIN")
  world.Fire("PLAYER_ENTERING_WORLD")
  world.RunTimers()
  return world
end

local function Slash(world, msg) world.env.SlashCmdList.BUFFY(msg) end

T.describe("Shots", function()
  T.it("takes a picture of each layout and options tab and puts everything back", function()
    local world = Started()
    local char = world.env.BuffyCharDB
    char.layout = "column"
    local board = world.ns.UI.frame
    Slash(world, "shots")
    T.truthy(world.ns.Shots.staged, "not on the stage")
    T.eq(world.env.UIParent:IsShown(), false)
    T.truthy(board:GetParent() ~= world.env.UIParent, "board not on the stage")
    T.truthy(world.ns.Demo.on, "demo not on")
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(world.shots, #world.ns.Shots.STEPS)
    T.eq(world.ns.Shots.staged, false)
    T.eq(world.env.UIParent:IsShown(), true)
    T.eq(board:GetParent(), world.env.UIParent)
    T.eq(world.ns.Demo.on, false)
    T.eq(char.layout, "column")
    T.eq(world.ns.UI.IsShown(), false)
    T.eq(world.ns.UI.Options():IsShown(), false)
  end)

  T.it("leaves the board open when it was open", function()
    local world = Started()
    world.ns.Events.Show("manual")
    world.RunTimers()
    Slash(world, "shots")
    world.RunTimers()
    T.eq(world.ns.UI.IsShown(), true)
    T.eq(world.errors, {})
  end)

  T.it("stops at once when combat starts", function()
    local world = Started()
    Slash(world, "shots")
    world.Fire("PLAYER_REGEN_DISABLED")
    T.eq(world.ns.Shots.staged, false)
    T.eq(world.env.UIParent:IsShown(), true)
    T.eq(world.ns.UI.frame:GetParent(), world.env.UIParent)
    world.RunTimers()
    T.eq(world.shots, 0)
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.ns.UI.IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("does not start in combat", function()
    local world = Started()
    world.game.combat = true
    Slash(world, "shots")
    T.eq(world.ns.Shots.staged, false)
    T.eq(world.env.UIParent:IsShown(), true)
    world.RunTimers()
    T.eq(world.shots, 0)
  end)
end)
