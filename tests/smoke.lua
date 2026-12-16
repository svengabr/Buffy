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

  T.it("changes the language without a reload of its own, which the client blocks", function()
    local world = Started()
    local ns, reloads, printed, items = world.ns, 0, {}, nil
    world.env.ReloadUI = function() reloads = reloads + 1 end
    world.env.C_UI = { Reload = world.env.ReloadUI }
    ns.Print = function(text) printed[#printed + 1] = text end
    ns.Widgets.OpenMenu = function(_, list) items = list end
    ns.UI.ShowOptions("general")
    local button = ns.UI.Options().Panels.general.Language
    button:GetScript("OnClick")(button)
    for _, item in ipairs(items) do if item.text == "Deutsch" then item.onClick() end end
    T.eq(reloads, 0)
    T.eq(ns.Account().language, "deDE")
    T.eq(printed, { ns.LocaleTables.deDE.OPT_LANGUAGE_RELOAD })
    T.eq(button:GetText(), "Deutsch")
    T.eq(world.errors, {})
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
      for _, layout in ipairs({ "full", "column", "bar" }) do
        char.layout = layout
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

  T.it("draws an elixir's short cooldown on its icon", function()
    local world = Started({ class = "ROGUE", bags = { [13452] = 2 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    local drawn
    for _, b in ipairs(world.ns.UI.Cells()) do
      if b.cell.id == 13452 then b.cd.SetCooldown = function(_, start, duration) drawn = { start, duration } end end
    end
    world.game.cooldowns[13452] = { start = 1000, duration = 3 }
    world.Fire("BAG_UPDATE_COOLDOWN")
    world.RunTimers()
    T.eq(drawn, { 1000, 3 })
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

  T.it("keeps every row up to date when a priest joins in combat and takes the Spirit row away", function()
    local world = Started({ class = "SHAMAN", bags = { [20520] = 5 } })
    world.ns.Events.Test("SHAMAN_RESTO")
    world.ns.Events.Show("manual")
    world.RunTimers()
    local function Count(id)
      for _, b in ipairs(world.ns.UI.Cells()) do -- (hidden buttons keep their last cell)
        if b.cell.id == id and b:IsShown() and b:GetParent():IsShown() then return b.cell.count end
      end
    end
    T.eq(Count(20520), 5)
    T.truthy(Count(250347), "no Spirit row without a priest")
    world.game.combat = true
    world.game.group = { "PRIEST", "MAGE" }
    world.game.bags[20520] = 4
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers()
    T.eq(Count(20520), 4)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(Count(250347), nil)
    T.eq(Count(9179), nil)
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

  T.it("tests another class from the slash command and ends it", function()
    local world = Started()
    local slash, events = world.env.SlashCmdList.BUFFY, world.ns.Events
    slash("test Holy Priest")
    world.RunTimers()
    T.eq(events.CurrentSpec(), "PRIEST_HOLY")
    T.truthy(world.ns.UI.IsShown(), "board not opened")
    local weapon
    for _, cell in ipairs(world.ns.UI.Cells()) do if cell.cell.id == 20747 then weapon = true end end
    T.truthy(weapon, "no weapon row without a weapon in hand")
    slash("test next")
    T.eq(events.CurrentSpec(), "PRIEST_SHADOW")
    slash("test murloc")
    T.eq(events.CurrentSpec(), "PRIEST_SHADOW")
    slash("test off")
    world.RunTimers()
    T.eq(events.CurrentSpec(), "WARRIOR_ARMS")
    slash("test")
    T.truthy(world.env.BuffyMenu:IsShown(), "no menu")
    world.game.combat = true
    slash("test mage")
    T.eq(events.CurrentSpec(), "WARRIOR_ARMS")
    T.eq(world.errors, {})
  end)

  T.it("offers every spec in the test menu; choosing a spec of one's own ends the test", function()
    local world = Started()
    local items = world.ns.UI.TestItems()
    T.eq(#items, 29)
    for i = 2, #items do
      items[i].onClick()
      world.RunTimers()
      T.eq(world.ns.Events.CurrentSpec(), world.ns.Spec.All()[i - 1])
    end
    world.ns.UI.ShowOptions("general")
    world.ns.UI.SpecItems()[1].onClick()
    T.eq(world.ns.Events.CurrentSpec(), "WARRIOR_ARMS")
    T.eq(world.env.BuffyCharDB.forcedSpec, nil)
    T.eq(world.errors, {})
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
    world.ns.UI.ShowOptions("layout")
    world.game.combat = true
    local slider = world.ns.UI.Options().Panels.layout.Scale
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
    world.env.BuffyCharDB.layout = "column"
    world.ns.Events.Show("manual")
    world.RunTimers()
    return world
  end

  local function CellOf(world, id)
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell:GetAttribute("item1") == "item:" .. id and cell:IsShown() then return cell end
    end
  end

  T.it("shows the compact view as a column of status, icon and time left beside it", function()
    local world = CompactWorld()
    local flask = CellOf(world, 13510)
    T.truthy(flask, "no flask icon")
    T.eq(flask._w, 32)
    T.eq(flask:GetParent().timer:GetText(), "1h 0m")
    T.eq(CellOf(world, 13452):GetParent().timer:GetText(), "")
    T.eq(world.errors, {})
  end)

  T.it("keeps the time left next to the icons in the full view", function()
    local world = CompactWorld()
    world.env.BuffyCharDB.layout = "full"
    world.ns.Events.Refresh()
    world.RunTimers()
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

  T.it("turns the old compact setting into the column layout", function()
    local world = MAKE(T, { game = { bags = { [13510] = 1 } } })
    world.env.BuffyCharDB = { compact = true }
    world.Fire("ADDON_LOADED", "Buffy")
    world.Fire("PLAYER_ENTERING_WORLD")
    world.RunTimers()
    T.eq(world.env.BuffyCharDB.layout, "column")
    T.eq(world.env.BuffyCharDB.compact, nil)
  end)

  local function LayoutWorld()
    local world = Started({ bags = { [13510] = 1, [13452] = 2, [9421] = 1 } })
    world.ns.Events.Show("manual")
    world.RunTimers()
    world.ns.UI.ShowOptions("layout")
    return world, world.ns.UI.Options().Panels.layout
  end

  T.it("offers three layout cards and switches the board on a click", function()
    local world, panel = LayoutWorld()
    T.eq(#panel.cards, 3)
    local bar = panel.cards[3]
    T.eq(bar.layout, "bar")
    bar:GetScript("OnClick")(bar)
    world.RunTimers()
    T.eq(world.env.BuffyCharDB.layout, "bar")
    T.truthy(world.ns.UI.frame._w > world.ns.UI.frame._h, "the bar is not wider than high")
    T.eq(world.errors, {})
  end)

  T.it("draws a preview of every layout without secure buttons", function()
    local world, panel = LayoutWorld()
    for _, card in ipairs(panel.cards) do
      T.truthy(card.preview and #card.preview.icons > 0, card.layout .. " preview has no icons")
      for _, icon in ipairs(card.preview.icons) do T.eq(rawget(icon, "_protected"), nil) end
    end
  end)

  T.it("sets the background opacity and the border", function()
    local world, panel = LayoutWorld()
    panel.Opacity:GetScript("OnValueChanged")(panel.Opacity, 30)
    T.eq(world.env.BuffyCharDB.bgAlpha, 30)
    T.eq(world.ns.UI.frame._backdrop[4], 0.3)
    panel.Border:SetChecked(false)
    panel.Border:GetScript("OnClick")(panel.Border)
    T.eq(world.env.BuffyCharDB.border, false)
    T.eq(world.ns.UI.frame._border[4], 0)
  end)

  T.it("keeps names, time and icon size per layout", function()
    local world, panel = LayoutWorld()
    panel.IconSize:GetScript("OnValueChanged")(panel.IconSize, 40)
    panel.Labels:SetChecked(false)
    panel.Labels:GetScript("OnClick")(panel.Labels)
    world.RunTimers()
    local opts = world.env.BuffyCharDB.layoutOpts
    T.eq(opts.full.iconSize, 40)
    T.eq(opts.full.labels, false)
    T.eq(opts.column, nil)
    local flask
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell:GetAttribute("item1") == "item:13510" and cell:IsShown() then flask = cell end
    end
    T.eq(flask._w, 40)
  end)

  T.it("switches the layout in combat only after the fight", function()
    local world, panel = LayoutWorld()
    world.game.combat = true
    panel.cards[2]:GetScript("OnClick")(panel.cards[2])
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(world.env.BuffyCharDB.layout, "column")
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(world.errors, {})
    T.truthy(world.ns.UI.frame._w < 200, "the column did not come after the fight")
  end)

  T.it("toggles with the arrow between the full view and the last small layout", function()
    local world = LayoutWorld()
    world.env.BuffyCharDB.layout = "bar"
    world.env.BuffyCharDB.smallLayout = "bar"
    world.ns.UI.ToggleLayout()
    T.eq(world.env.BuffyCharDB.layout, "full")
    world.ns.UI.ToggleLayout()
    T.eq(world.env.BuffyCharDB.layout, "bar")
  end)

  T.it("turns the ready check showing off and on again", function()
    local world = Started()
    world.ns.UI.ShowOptions("general")
    local box
    for _, check in ipairs(world.ns.UI.Options().Checks) do
      if check.Label and check.Label:GetText() == world.ns.L.OPT_AUTO_READY then box = check end
    end
    T.truthy(box, "no ready check box")
    box:SetChecked(false)
    box:GetScript("OnClick")(box)
    T.eq(world.env.BuffyCharDB.auto.readyCheck, false)
    box:SetChecked(true)
    box:GetScript("OnClick")(box)
    T.eq(world.env.BuffyCharDB.auto.readyCheck, nil)
    world.Fire("READY_CHECK")
    T.eq(world.ns.UI.IsShown(), true)
  end)

  T.it("draws the made-up raid of 20 and 40 players, closes and opens it again", function()
    local world = Started({ items = {} })
    local slash = world.env.SlashCmdList.BUFFY
    slash("raid test")
    T.eq(world.errors, {})
    local ui = world.ns.RaidUI
    T.eq(ui.IsShown(), true)
    local function Shown(list) local n = 0 for _, f in ipairs(list) do if f:IsShown() then n = n + 1 end end return n end
    T.eq(Shown(ui.Rows()), 20)
    local narrow = ui.frame._w
    slash("raid test 40")
    T.eq({ Shown(ui.Rows()), #ui.Halves() }, { 40, 2 })
    T.truthy(ui.frame._w > narrow, "40 players are no wider than 20")
    slash("raid test")
    T.eq({ Shown(ui.Rows()), ui.frame._w }, { 20, narrow })
    -- Kessa: flask and food with a red frame, her elixirs up
    local kessa
    for _, f in ipairs(ui.Rows()) do if f:IsShown() and f.row.name:match("^Kessa ") then kessa = f end end
    local looks = {}
    for i, cell in ipairs(kessa.cells) do looks[i] = cell.look or "-" end
    T.eq(table.concat(looks, " "), "up - - missing - missing missing -")
    T.eq({ kessa.blessings[1].look, kessa.blessings[2].look }, { "up", "up" })
    T.truthy(kessa.Name:GetText():find(" ", 1, true), "no last name")
    T.eq(kessa.elixirs[1].look, "up")
    -- tooltips and clicks of every row and head
    for _, f in ipairs(ui.Rows()) do f:GetScript("OnEnter")(f) f:GetScript("OnClick")(f) end
    for _, b in ipairs(ui.Halves()[1].buttons) do b:GetScript("OnEnter")(b) b:GetScript("OnClick")(b) end
    for _, name in ipairs({ "Order", "Announce", "Check", "Rule" }) do ui.frame[name]:GetScript("OnClick")(ui.frame[name]) end
    for _, item in ipairs(ui.RuleItems()) do item.onClick() end
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(world.game.sent, {})
    slash("raid")
    T.eq(ui.IsShown(), false)
  end)

  T.it("opens for the raid leader on a ready check, next to the own board", function()
    local world = Started({ raid = true, leader = true, group = { "WARRIOR", "PRIEST" }, units = {
      raid1 = { name = "Me", class = "WARRIOR", answer = "ready" }, raid2 = { name = "Bo", class = "PRIEST", answer = "waiting" } } })
    world.Fire("READY_CHECK", "Me", 30)
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq({ world.ns.RaidUI.IsShown(), world.ns.UI.IsShown() }, { true, true })
    T.eq(world.ns.RaidUI.frame.Left:GetText(), world.ns.L.RAID_TIME:format(30))
    world.game.combat = true
    world.Fire("PLAYER_REGEN_DISABLED")
    T.eq(world.ns.RaidUI.IsShown(), false)
    T.eq(world.errors, {})
  end)
end)
