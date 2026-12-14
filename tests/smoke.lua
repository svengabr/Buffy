-- Load smoke test: every TOC file in order against the stub client, the start-up events, the board for every
-- spec in both views, a refresh in combat; fails on any Lua error (also those sent to geterrorhandler)
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")

local function Started(game)
  local world = MAKE(T, { game = game })
  world.Fire("ADDON_LOADED", "Buffy")
  world.Fire("PLAYER_LOGIN")
  world.Fire("PLAYER_ENTERING_WORLD")
  world.RunTimers()
  return world
end

T.describe("Smoke", function()
  T.it("loads every file without errors", function()
    local world = Started()
    T.eq(world.errors, {})
    T.truthy(world.ns.UI and world.ns.UI.Render, "no board UI")
  end)

  T.it("creates every frame through ns.CreateFrame", function()
    for _, file in ipairs(T.tocFiles()) do
      if file:match("%.lua$") and file ~= "Core/Runtime.lua" then
        local source = T.readFile(T.addonDir .. "/" .. file):gsub("%-%-[^\n]*", "")
        T.truthy(not source:find("[^%w_.]CreateFrame[%(,]"), file .. " calls CreateFrame directly")
      end
    end
  end)

  T.it("has a name for every row and spec in English", function()
    local world = Started()
    local en = world.ns.LocaleTables.enUS
    for _, key in ipairs(world.ns.Data.ROW_ORDER) do T.truthy(en["ROW_" .. key], "ROW_" .. key) end
    for key in pairs(world.ns.Data.SPECS) do T.truthy(en["SPEC_" .. key], "SPEC_" .. key) end
  end)

  T.it("opens the board for every spec in both views", function()
    local world = Started({ gear = { [16] = 1, [17] = 2, [18] = 3 }, items = {
      [1] = { classID = 2, subclassID = 15 }, [2] = { classID = 2, subclassID = 7 }, [3] = { classID = 2, subclassID = 2 } },
      bags = { [13510] = 1, [13452] = 2, [12404] = 5, [9421] = 1 } })
    local char = world.env.BuffyCharDB
    char.optional = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true }
    for key, spec in pairs(world.ns.Data.SPECS) do
      world.game.class = spec.class
      char.forcedSpec = key
      for _, compact in ipairs({ false, true }) do
        char.compact = compact or nil
        world.ns.Events.SpecChanged()
        world.ns.Events.Show("manual")
        world.RunTimers()
        T.eq(world.ns.Events.CurrentSpec(), key)
        T.truthy(world.ns.UI.IsShown(), key .. " not shown")
        world.ns.Events.Hide("manual")
      end
    end
    T.eq(world.errors, {})
  end)

  T.it("updates the board in combat without touching the secure buttons", function()
    local world = Started({ bags = { [13510] = 1 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    world.game.combat = true
    world.game.bags[13510] = 0
    world.game.auras = { { name = "Flask of the Titans", spellId = 17626, expirationTime = 4600 } }
    world.Fire("UNIT_AURA", "player")
    world.Fire("BAG_UPDATE_DELAYED")
    world.RunTimers()
    T.eq(world.errors, {})
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(world.errors, {})
  end)

  T.it("puts left-click item use and the weapon slot on the cells", function()
    local world = Started({ gear = { [16] = 1 }, items = { [1] = { classID = 2, subclassID = 7 } } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    local found
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell:GetAttribute("item1") == "item:12404" then found = cell end
    end
    T.truthy(found, "no cell for the sharpening stone")
    T.eq(found:GetAttribute("type1"), "item")
    T.eq(found:GetAttribute("target-slot1"), 16)
    T.eq(found:GetAttribute("type2"), nil)
  end)
end)
