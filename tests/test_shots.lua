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

  T.it("shows the raid check with the made-up raid, as if it were a real one", function()
    local world = Started()
    local ns, seen = world.ns, {}
    ns.RaidCheck.Settings().order = "gaps"
    ns.RaidCheck.SetRule("flask", false)
    world.env.Screenshot = function()
      if not ns.RaidUI.IsShown() then return end
      local up, missing, players = 0, 0, 0
      for _, row in ipairs(ns.RaidUI.Rows()) do
        if row:IsShown() then
          players = players + 1
          if row.row.flask then up = up + 1 elseif row.row.online then missing = missing + 1 end
        end
      end
      seen[#seen + 1] = players
      T.truthy(up > missing and missing > 0, "some flasks up, some missing")
      T.eq(ns.RaidUI.frame.Title:GetText(), ns.L.RAID_TITLE)
      T.eq(ns.RaidCheck.Rule(), { flask = true, food = true, elixirs = 3 })
      T.truthy(ns.RaidUI.frame:GetParent() ~= world.env.UIParent, "raid check not on the stage")
      T.eq(ns.UI.frame:GetAlpha(), 0)
    end
    Slash(world, "shots")
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(seen, { 20, 40 })
    T.eq(ns.RaidUI.IsShown(), false)
    T.eq(ns.RaidUI.frame:GetParent(), world.env.UIParent)
    T.eq(ns.RaidCheck.Rule().flask, false)
    T.eq(ns.RaidCheck.Settings().order, "gaps")
  end)

  T.it("opens the raid check again when it was open, and keeps a real ready check out of the pictures", function()
    local world = Started()
    local ns = world.ns
    Slash(world, "raid test 40")
    Slash(world, "shots")
    T.eq(ns.RaidUI.IsShown(), false)
    ns.RaidCheck.Open(20)
    world.Fire("READY_CHECK", "Somebody", 30)
    T.eq(ns.RaidCheck.Size(), 20)
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(ns.RaidUI.IsShown(), true)
    T.eq(ns.RaidCheck.Size(), 40)
  end)

  T.it("shows the board in its pictures with the character window open, and leaves it docked and folded as it was", function()
    local world = Started()
    local ns, seen = world.ns, 0
    local host, parent = world.env.CharacterFrame, world.env.UIParent
    host:Show()
    ns.UI.SetFolded(true)
    -- (as in the game: hiding the interface hides the character window in it)
    local hide, show = parent.Hide, parent.Show
    parent.Hide = function(self) hide(self) host:Hide() end
    parent.Show = function(self) show(self) host:Show() end
    world.env.Screenshot = function()
      if ns.UI.IsShown() and ns.UI.frame:GetAlpha() == 1 then seen = seen + 1 end
    end
    Slash(world, "shots")
    world.RunTimers()
    T.eq(seen, 2)
    T.eq({ ns.UI.IsShown(), ns.UI.HandleShown() }, { false, true })
    T.eq(world.errors, {})
  end)

  T.it("lets go of the character window when combat stops it", function()
    local world = Started()
    world.env.CharacterFrame:Show()
    Slash(world, "shots")
    world.Fire("PLAYER_REGEN_DISABLED")
    local point = world.ns.UI.frame._points[1]
    T.truthy(world.ns.UI.IsShown() or point[2] ~= world.env.CharacterFrame, "hidden but still anchored")
  end)

  T.it("hides an open own window when a pull stops it, and brings it back after the fight", function()
    local world = Started()
    world.env.BuffyCharDB.window = "free"
    world.ns.Events.Show("manual")
    world.RunTimers()
    Slash(world, "shots")
    world.Fire("PLAYER_REGEN_DISABLED")
    T.eq(world.ns.UI.IsShown(), false)
    world.game.combat = true
    world.RunTimers()
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq({ world.ns.UI.IsShown(), world.ns.UI.close:IsShown() }, { true, true })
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
