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

  T.it("opens the options on every tab and toggles every box", function()
    local world = Started()
    world.ns.UI.ShowOptions()
    local options = world.ns.UI.Options()
    T.truthy(options and options:IsShown(), "options not shown")
    for key in pairs(options.Panels) do options:Select(key) end
    for _, check in ipairs(options.Checks) do
      check:SetChecked(not check:GetChecked())
      check:GetScript("OnClick")(check)
    end
    world.RunTimers()
    T.eq(world.errors, {})
  end)

  T.it("lists the class's specs plus Automatic in the spec menu", function()
    local world = Started({ class = "DRUID" })
    local items = world.ns.UI.SpecItems()
    T.eq(#items, 5)
    items[4].onClick() -- automatic, balance, cat, bear, restoration
    world.RunTimers()
    T.eq(world.env.BuffyCharDB.forcedSpec, "DRUID_BEAR")
    T.eq(world.ns.Events.CurrentSpec(), "DRUID_BEAR")
    world.ns.UI.SpecItems()[1].onClick()
    T.eq(world.env.BuffyCharDB.forcedSpec, nil)
  end)

  T.it("runs every slash command", function()
    local world = Started({ auras = { { name = "Flask of the Titans", spellId = 17626, expirationTime = 4600 } } })
    local slash = world.env.SlashCmdList.BUFFY
    T.truthy(slash, "no /buffy")
    for _, msg in ipairs({ "", "", "options", "reset", "debug", "scan", "help", "nonsense" }) do slash(msg) end
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(world.env.SLASH_BUFFY1, "/buffy")
    T.eq(world.env.SLASH_BUFFY2, "/bfy")
  end)

  T.it("toggles the board from the minimap button and the key binding", function()
    local world = Started()
    world.ns.Minimap.button:GetScript("OnClick")(world.ns.Minimap.button, "LeftButton")
    T.eq(world.ns.UI.IsShown(), true)
    world.env.BuffyBindingToggle()
    T.eq(world.ns.UI.IsShown(), false)
    world.ns.Minimap.button:GetScript("OnClick")(world.ns.Minimap.button, "RightButton")
    T.truthy(world.ns.UI.Options():IsShown())
    T.eq(world.errors, {})
  end)

  T.it("keeps the minimap button hidden when the player hid it", function()
    local world = MAKE(T, {})
    world.env.BuffyDB = { minimap = { hide = true } }
    world.Fire("ADDON_LOADED", "Buffy")
    T.eq(world.ns.Minimap.button:IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("keeps the scale slider off the board in combat and applies it after", function()
    local world = Started({ bags = { [13510] = 1 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    world.ns.UI.ShowOptions("general")
    world.game.combat = true
    local slider = world.ns.UI.Options().Panels.general.Scale
    slider:GetScript("OnValueChanged")(slider, 1.2)
    T.eq(world.errors, {})
    T.eq(world.env.BuffyCharDB.scale, 1.2)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(world.ns.UI.frame._scale, 1.2)
    T.eq(world.errors, {})
  end)

  T.it("does not stop a drag of the board in combat", function()
    local world = Started({ bags = { [13510] = 1 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    world.game.combat = true
    local ok, err = pcall(world.ns.UI.frame:GetScript("OnDragStop"), world.ns.UI.frame)
    T.truthy(ok, tostring(err))
  end)

  T.it("asks the client for the food items at login, so the buff can be told by the dish name", function()
    local world = Started()
    T.truthy(world.game.requested[20452], "Smoked Desert Dumplings not requested")
    T.truthy(world.game.requested[249870], "Sage's Tea not requested")
  end)

  -- the board with a sharpening stone on the weapon row, and a stand-in for Auctionator and the auction house
  local function AuctionWorld(ahOpen)
    local world = Started({ gear = { [16] = 1 }, items = { [1] = { classID = 2, subclassID = 7 } },
      names = { [12404] = "Dense Sharpening Stone" } })
    world.searches, world.links = {}, {}
    world.env.Auctionator = { API = { v1 = { MultiSearchExact = function(caller, terms)
      world.searches[#world.searches + 1] = { caller, terms }
    end } } }
    world.env.AuctionHouseFrame = { IsShown = function() return ahOpen end }
    world.env.IsShiftKeyDown = function() return true end
    world.env.C_Item.GetItemInfo = function(id) return "Dense Sharpening Stone", "|Hitem:" .. id .. "|h[x]|h" end
    world.env.HandleModifiedItemClick = function(link) world.links[#world.links + 1] = link return true end
    world.ns.Events.Show("manual")
    world.RunTimers()
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell:GetAttribute("item1") == "item:12404" then world.stone = cell end
    end
    return world
  end

  T.it("keeps a shift-click from using the item", function()
    local world = AuctionWorld(true)
    T.truthy(world.stone, "no stone cell")
    local shiftType = world.stone:GetAttribute("shift-type1")
    T.truthy(shiftType ~= nil and shiftType ~= "item", "shift-click would use the item: " .. tostring(shiftType))
  end)

  T.it("searches Auctionator for the item on shift-click with the auction house open", function()
    local world = AuctionWorld(true)
    world.stone:GetScript("OnClick")(world.stone, "LeftButton", false)
    T.eq(world.searches, { { "Buffy", { "Dense Sharpening Stone" } } })
    T.eq(world.links, {})
    T.eq(world.errors, {})
  end)

  T.it("links the item in chat on shift-click without the auction house", function()
    local world = AuctionWorld(false)
    world.stone:GetScript("OnClick")(world.stone, "LeftButton", false)
    T.eq(world.searches, {})
    T.eq(world.links, { "|Hitem:12404|h[x]|h" })
  end)

  T.it("does nothing extra on a plain click or on the key going down", function()
    local world = AuctionWorld(true)
    world.stone:GetScript("OnClick")(world.stone, "LeftButton", true)
    world.env.IsShiftKeyDown = function() return false end
    world.stone:GetScript("OnClick")(world.stone, "LeftButton", false)
    T.eq(world.searches, {})
  end)

  local function CompactWorld()
    local world = Started({ bags = { [13510] = 1, [13452] = 2 }, auras = {
      { name = "Flask of the Titans", spellId = 17626, expirationTime = 1000 + 3600 } } })
    world.env.BuffyCharDB.compact = true
    world.ns.Events.Show("manual")
    world.RunTimers()
    return world
  end

  local function CellOf(world, id)
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell:GetAttribute("item1") == "item:" .. id and cell:IsShown() then return cell end
    end
  end

  T.it("keeps the compact column narrow, with icons large enough for time and count", function()
    local world = CompactWorld()
    T.truthy(world.ns.UI.frame._w <= 64, "compact board is " .. tostring(world.ns.UI.frame._w) .. " px wide")
    T.eq(CellOf(world, 13510)._w, 32)
    T.eq(world.errors, {})
  end)

  T.it("shows the time left on the icon in the compact view", function()
    local world = CompactWorld()
    local flask = CellOf(world, 13510)
    T.truthy(flask, "no flask icon")
    T.eq(flask.time:GetText(), "1h 0m")
    T.eq(CellOf(world, 13452).time:GetText(), "")
  end)

  T.it("keeps the time left next to the icons in the full view", function()
    local world = CompactWorld()
    world.env.BuffyCharDB.compact = nil
    world.ns.Events.Refresh()
    world.RunTimers()
    T.eq(CellOf(world, 13510).time:GetText(), "")
    T.truthy(world.ns.UI.frame._w >= 220)
  end)

  T.it("opens the options from the cog on the board", function()
    local world = CompactWorld()
    local cog = world.ns.UI.cog
    T.truthy(cog, "no cog")
    cog:GetScript("OnClick")(cog, "LeftButton")
    T.truthy(world.ns.UI.Options() and world.ns.UI.Options():IsShown(), "options not open")
    T.eq(world.errors, {})
  end)

  T.it("shows no status mark on a stock row with something carried, a red cross without", function()
    local world = Started({ bags = { [13442] = 19 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    local potion, rune
    for _, cell in ipairs(world.ns.UI.Cells()) do
      local key = cell.rowKey
      if key == "POTION" then potion = cell:GetParent() elseif key == "RUNE" then rune = cell:GetParent() end
    end
    T.truthy(potion and rune, "no potion or rune row")
    T.eq(potion.status:IsShown(), false)
    T.eq(rune.status:IsShown(), true)
    T.eq(rune.status._texture, "Interface\\RaidFrame\\ReadyCheck-NotReady")
  end)
end)
