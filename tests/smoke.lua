-- Load smoke test: every TOC file in order against the stub client, the start-up events, the board for every
-- spec, plain and in edit mode, a refresh in combat; fails on any Lua error (also those sent to geterrorhandler)
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")

-- (most tests click icons: asking before the first use, on by default, is switched off for them)
local function Started(game)
  local world = MAKE(T, { game = game })
  world.env.BuffyCharDB = { askFirstUse = false }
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
    for _, key in ipairs(world.ns.Data.ROW_ORDER) do T.truthy(en["ROW_SHORT_" .. key], "ROW_SHORT_" .. key) end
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

  T.it("updates existing options and tooltips when switching languages and back", function()
    for _, native in ipairs({ true, false }) do
      local world = Started()
      local ns, env, items = world.ns, world.env
      if native then
        env.PanelTemplates_SelectTab = function() end
        env.PanelTemplates_DeselectTab = function() end
      end
      ns.Widgets.OpenMenu = function(_, list) items = list end
      ns.UI.ShowOptions("general")
      local window = ns.UI.Options()
      local panels = window.Panels
      local language = panels.general.Language
      for _, code in ipairs({ "deDE", "frFR", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "enUS" }) do
        language:GetScript("OnClick")(language)
        for _, item in ipairs(items) do if item.text == ns.Locale.NAMES[code] then item.onClick() end end
        local L = ns.LocaleTables[code]
        T.eq(ns.Locale.current, code)
        T.eq(window.selected, "general")
        T.eq((native and window.TopTabs or window.Toggles.buttons)[1]:GetText(), L.OPT_GENERAL)
        T.eq(panels.general.checks[1].Label:GetText(), L.OPT_AUTO_RAID)
        T.eq(panels.general.Raid:GetText(), L.OPT_RAID)
        language:GetScript("OnEnter")(language)
        T.eq(env.GameTooltip:GetText(), L.OPT_LANGUAGE)
        window:Select("rows")
        T.eq(panels.rows.optional.BLASTED.Label:GetText(), L.ROW_BLASTED)
        window:Select("layout")
        T.eq(panels.layout.cards[1].title:GetText(), L.LAYOUT_docked)
        T.eq(panels.layout.SpacingXLabel:GetText(), L.OPT_SPACING_X:format(ns.UI.Spacing()))
        window:Select("general")
      end
      T.eq(world.errors, {})
    end
  end)

  T.it("opens the board for every spec, plain and in edit mode", function()
    local world = Started({ gear = { [16] = 1, [17] = 2, [18] = 3 }, items = {
      [1] = { classID = 2, subclassID = 15 }, [2] = { classID = 2, subclassID = 7 }, [3] = { classID = 2, subclassID = 2 } },
      bags = { [13510] = 1, [13452] = 2, [12404] = 5, [9421] = 1 } })
    local char = world.env.BuffyCharDB
    char.optional = { BLASTED = true, SITUATIONAL = true, EXPLOSIVE = true, SCROLL = true, AMMO = true }
    for key, spec in pairs(world.ns.Data.SPECS) do
      world.game.class = spec.class
      char.forcedSpec = key
      for _, edit in ipairs({ false, true }) do
        world.ns.Events.SpecChanged()
        world.ns.Events.Show("manual")
        world.RunTimers()
        T.eq(world.ns.Events.CurrentSpec(), key)
        T.truthy(world.ns.UI.IsShown(), key .. " not shown")
        world.ns.UI.SetEditing(edit)
        T.eq(world.ns.UI.Editing(), edit)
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
    for _, msg in ipairs({ "", "", "options", "debug", "scan", "help", "nonsense" }) do slash(msg) end
    world.RunTimers()
    T.eq(world.errors, {})
    T.eq(world.env.SLASH_BUFFY1, "/buffy")
    T.eq(world.env.SLASH_BUFFY2, "/bfy")
  end)

  T.it("toggles the board from /buffy", function()
    local world = Started()
    world.env.SlashCmdList.BUFFY("")
    T.eq(world.ns.UI.IsShown(), true)
    world.env.SlashCmdList.BUFFY("")
    T.eq(world.ns.UI.IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("shows the minimap button only with the board in its own window, where the player put it", function()
    local world = MAKE(T, {})
    world.env.BuffyDB = { minimap = { angle = 200 } }
    world.Fire("ADDON_LOADED", "Buffy")
    local ns = world.ns
    T.eq(ns.Minimap.button:IsShown(), false)
    ns.UI.SetLayoutKey("free")
    T.eq(ns.Minimap.button:IsShown(), true)
    ns.Minimap.SetShown(false)
    T.eq(ns.Minimap.button:IsShown(), false)
    ns.Minimap.SetShown(true)
    ns.UI.SetLayoutKey("docked")
    T.eq(ns.Minimap.button:IsShown(), false)
    T.eq(world.env.BuffyDB.minimap.angle, 200)
    T.eq(world.errors, {})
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

  local function CellOf(world, id)
    for _, cell in ipairs(world.ns.UI.Cells()) do
      if cell.cell and cell.cell.id == id and cell:IsShown() and cell:GetParent():IsShown() then return cell end
    end
  end

  local function Ids(world, rowKey)
    for _, r in ipairs(world.ns.UI.Rows()) do
      if r:IsShown() and r.row and r.row.key == rowKey then
        local ids = {}
        for j, cell in ipairs(r.row.cells) do ids[j] = cell.id end
        return ids, r
      end
    end
  end

  -- the player opens the character window (C): the board comes with it
  local function Open(game)
    local world = Started(game)
    world.env.CharacterFrame:Show()
    world.RunTimers()
    return world
  end

  T.it("shows the time left, in bags and missing in the right column", function()
    local world = Open({ bags = { [13452] = 2 }, auras = {
      { name = "Flask of the Titans", spellId = 17626, expirationTime = 1000 + 3600 } } })
    local flask = CellOf(world, 13510):GetParent()
    T.eq(flask.timer:GetText(), "1h 0m")
    T.eq(CellOf(world, 13452):GetParent().tag:GetText(), world.ns.L.TAG_BAGS)
    T.eq(CellOf(world, 12451):GetParent().tag:GetText(), world.ns.L.TAG_MISSING)
    T.eq(world.errors, {})
  end)

  T.it("opens the options from the cog on the board", function()
    local world = Open()
    local cog = world.ns.UI.cog
    cog:GetScript("OnClick")(cog, "LeftButton")
    T.truthy(world.ns.UI.Options() and world.ns.UI.Options():IsShown(), "options not open")
    T.eq(world.errors, {})
  end)

  T.it("docks right of the character window's side tabs and fills its height", function()
    local world = Open()
    local board, host = world.ns.UI.frame, world.env.CharacterFrame
    T.eq(host:IsShown(), true)
    local point = board._points[#board._points]
    T.eq({ point[1], point[2], point[3] }, { "TOPLEFT", host, "TOPRIGHT" })
    T.truthy(point[4] > 0, "not right of the side tabs")
    T.eq(board._h, 520)
  end)

  T.it("folds into a handle and opens again, remembered across the character window", function()
    local world = Open()
    local ui = world.ns.UI
    ui.SetFolded(true)
    T.eq({ ui.IsShown(), ui.HandleShown(), world.env.BuffyCharDB.fold }, { false, true, "handle" })
    world.env.CharacterFrame:Hide()
    T.eq(ui.HandleShown(), false)
    world.env.CharacterFrame:Show()
    T.eq({ ui.IsShown(), ui.HandleShown() }, { false, true })
    ui.handle:GetScript("OnClick")(ui.handle)
    T.eq({ ui.IsShown(), ui.HandleShown(), world.env.BuffyCharDB.fold }, { true, false, nil })
    T.eq(world.errors, {})
  end)

  T.it("folds in two steps: first one icon per row, then the handle", function()
    local world = Open({ bags = { [13452] = 2 }, auras = {
      { name = "Flask of the Titans", spellId = 17626, expirationTime = 1000 + 3600 } } })
    local ui = world.ns.UI
    local wide = ui.frame._w
    ui.FoldStep()
    T.eq({ ui.IsShown(), ui.Compact(), world.env.BuffyCharDB.fold }, { true, true, "compact" })
    T.truthy(ui.frame._w < wide, "compact is not narrower")
    T.eq(ui.expand:IsShown(), true)
    T.eq(ui.pen:IsShown(), false)
    local _, flaskRow = Ids(world, "FLASK")
    local shown = 0
    for _, b in ipairs(flaskRow.cells) do if b:IsShown() then shown = shown + 1 end end
    T.eq(shown, 1)
    T.eq(flaskRow.cells[1].cell.id, 13510) -- (the one that is up)
    T.eq(flaskRow.timer:GetText(), "1h 0m")
    T.eq(flaskRow.label:IsShown(), false)
    local _, agiRow = Ids(world, "AGICRIT")
    T.eq(agiRow.tag:GetText(), world.ns.L.ROW_SHORT_AGICRIT) -- (in the bags: its short name in place of "bags")
    ui.FoldStep()
    T.eq({ ui.IsShown(), ui.HandleShown(), world.env.BuffyCharDB.fold }, { false, true, "handle" })
    ui.handle:GetScript("OnClick")(ui.handle)
    T.eq({ ui.IsShown(), ui.Compact() }, { true, false })
    ui.FoldStep()
    ui.expand:GetScript("OnClick")(ui.expand)
    T.eq({ ui.Compact(), flaskRow.label:IsShown() }, { false, true })
    T.eq(world.errors, {})
  end)

  T.it("takes over the handle of 0.4.0", function()
    local world = MAKE(T, {})
    world.env.BuffyCharDB = { folded = true }
    world.Fire("ADDON_LOADED", "Buffy")
    T.eq(world.ns.UI.Folded(), true)
    T.eq({ world.env.BuffyCharDB.fold, world.env.BuffyCharDB.folded }, { "handle", nil })
  end)

  T.it("is a little larger by default, sharp at every size (no frame scale), size and spacings from the options", function()
    local world = Open({ bags = { [13510] = 1 } })
    local board = world.ns.UI.frame
    T.truthy(world.ns.UI.DEFAULT_SCALE > 1)
    T.eq(board._scale, 1)
    local icon = CellOf(world, 13510)._w
    world.ns.UI.ShowOptions("layout")
    local panel = world.ns.UI.Options().Panels.layout
    panel.Size:GetScript("OnValueChanged")(panel.Size, 1.5)
    T.eq(world.env.BuffyCharDB.scale, 1.5)
    T.eq(board._scale, 1)
    T.truthy(CellOf(world, 13510)._w > icon, "the icons did not grow")
    local w, h = board._w, board._h
    panel.SpacingX:GetScript("OnValueChanged")(panel.SpacingX, 10)
    T.eq(world.env.BuffyCharDB.spacingX, 10)
    T.truthy(board._w >= w)
    panel.SpacingY:GetScript("OnValueChanged")(panel.SpacingY, 10)
    T.eq(world.env.BuffyCharDB.spacingY, 10)
    T.truthy(board._h >= h)
    T.eq(world.errors, {})
  end)

  T.it("takes over the one spacing of 0.4.x as the vertical one", function()
    local world = Open()
    world.env.BuffyCharDB.spacing = 7
    local x, y = world.ns.UI.Spacing()
    T.eq({ x, y, world.env.BuffyCharDB.spacingY, world.env.BuffyCharDB.spacing }, { 3, 7, 7, nil })
  end)

  T.it("draws the board when it is unfolded, and keeps the handle's count current while folded", function()
    local world = MAKE(T, { game = { bags = { [13510] = 1 } } })
    world.env.BuffyCharDB = { folded = true }
    world.Fire("ADDON_LOADED", "Buffy")
    world.Fire("PLAYER_LOGIN")
    world.Fire("PLAYER_ENTERING_WORLD")
    world.RunTimers()
    world.env.CharacterFrame:Show()
    world.RunTimers()
    local ui = world.ns.UI
    T.truthy(ui.handle.count:GetText() and ui.handle.count:GetText() ~= "", "no count on the handle")
    ui.handle:GetScript("OnClick")(ui.handle)
    T.eq(ui.IsShown(), true)
    T.truthy(CellOf(world, 13510), "the board is empty after unfolding")
    T.eq(world.errors, {})
  end)

  T.it("drops a drag that is under way when edit mode ends", function()
    local world = Open()
    world.ns.UI.SetEditing(true)
    local first = CellOf(world, Ids(world, "STRENGTH")[1])
    first:GetScript("OnDragStart")(first)
    world.env.CharacterFrame:Hide()
    T.eq(world.ns.UI.Dragging(), false)
    first:GetScript("OnDragStop")(first)
    T.eq(world.errors, {})
  end)

  T.it("hooks the shift-click of the chat utility, not only its old name", function()
    local world = MAKE(T, {})
    local hooked = {}
    world.env.ChatFrameUtil = { InsertLink = function() return false end }
    world.env.hooksecurefunc = function(a, b)
      hooked[#hooked + 1] = type(a) == "table" and b or a
    end
    world.Fire("ADDON_LOADED", "Buffy")
    world.ns.Custom.Add(world.ns.UI.CustomDB(), "WARRIOR_ARMS", "FLASK", 99001)
    world.env.CharacterFrame:Show()
    world.ns.UI.SetEditing(true)
    for _, r in ipairs(world.ns.UI.Rows()) do
      if r.row and r.row.key == "FLASK" then r.add:GetScript("OnClick")(r.add) end
    end
    local found = false
    for _, name in ipairs(hooked) do if name == "InsertLink" then found = true end end
    T.truthy(found, "ChatFrameUtil.InsertLink not hooked")
  end)

  T.it("never opens or closes the character window itself, its scripts would run tainted", function()
    local world = Started()
    local calls = 0
    for _, name in ipairs({ "ToggleCharacter", "ShowUIPanel", "HideUIPanel" }) do
      world.env[name] = function() calls = calls + 1 end
    end
    world.env.SlashCmdList.BUFFY("")
    T.eq(world.ns.UI.IsShown(), true)
    T.eq(world.env.CharacterFrame:IsShown(), false)
    world.Fire("PLAYER_REGEN_DISABLED")
    world.env.SlashCmdList.BUFFY("")
    world.Fire("READY_CHECK")
    world.game.instance = "raid"
    world.Fire("ZONE_CHANGED_NEW_AREA")
    world.ns.Events.Toggle()
    T.eq(calls, 0)
    T.eq(world.errors, {})
  end)

  T.it("binds a key to a secure click on the game's character button", function()
    local world = MAKE(T, {})
    world.env.CharacterMicroButton = world.env.CreateFrame("Button", "CharacterMicroButton")
    world.Fire("ADDON_LOADED", "Buffy")
    local button = world.env.BuffyCharacterButton
    T.eq({ button:GetAttribute("type"), button:GetAttribute("clickbutton") }, { "click", world.env.CharacterMicroButton })
    T.truthy(T.readFile(T.addonDir .. "/Bindings.xml"):find("CLICK BuffyCharacterButton:LeftButton", 1, true))
    T.eq(world.env["BINDING_NAME_CLICK BuffyCharacterButton:LeftButton"], world.ns.L.BINDING_TOGGLE)
  end)

  T.it("opens a folded board when asked for by name", function()
    local world = Open()
    world.ns.UI.SetFolded(true)
    world.ns.Events.Toggle()
    T.eq(world.ns.UI.IsShown(), true)
  end)

  T.it("hides the panel and its handle on the pull, and does not touch it in combat", function()
    local world = Open()
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = true
    T.eq(world.ns.UI.IsShown(), false)
    world.Fire("UNIT_AURA", "player")
    world.RunTimers()
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.RunTimers()
    T.eq(world.ns.UI.IsShown(), true)
    T.eq(world.errors, {})
  end)

  T.it("lets go of the character window when it hides, and never touches the panel in combat", function()
    local world = Open()
    local board, host = world.ns.UI.frame, world.env.CharacterFrame
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = true
    T.truthy(board._points[1][2] ~= host, "still anchored to the character window in combat")
    host:Hide()
    host:Show()
    T.eq(world.errors, {})
    T.eq(world.ns.UI.IsShown(), false)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.ns.UI.IsShown(), true)
    T.eq(board._points[1][2], host)
  end)

  T.it("never uses an item when an icon is dragged outside edit mode, and says how to sort", function()
    local world = Open({ bags = { [13510] = 1 } })
    local flask = CellOf(world, 13510)
    T.eq(flask:GetAttribute("type1"), "item")
    flask:GetScript("OnDragStart")(flask)
    T.eq(flask:GetAttribute("type1"), nil)
    flask:GetScript("OnDragStop")(flask)
    T.eq(flask:GetAttribute("type1"), nil) -- (still off for the release's click)
    world.RunTimers()
    T.eq(flask:GetAttribute("type1"), "item")
    T.eq(next(world.env.BuffyDB.custom or {}), nil) -- (nothing sorted either)
    T.eq(world.errors, {})
  end)

  T.it("asks before the first use in a zone or instance when switched on, the next click uses", function()
    local zone = 1453
    local world = MAKE(T, { game = { bags = { [13510] = 1 } } })
    world.env.C_Map = { GetBestMapForUnit = function() return zone end }
    world.env.GetInstanceInfo = function() return "Stormwind", "none", 0, "", 0, 0, false, 0 end
    local asked = {}
    world.env.StaticPopupDialogs = {}
    world.env.StaticPopup_Show = function(name) asked[#asked + 1] = name end
    world.env.BuffyCharDB = {} -- (asking first is on by default)
    world.Fire("ADDON_LOADED", "Buffy")
    world.Fire("PLAYER_ENTERING_WORLD")
    world.RunTimers()
    world.env.CharacterFrame:Show()
    world.RunTimers()
    local flask = CellOf(world, 13510)
    T.eq(flask:GetAttribute("type1"), nil)
    flask:GetScript("OnClick")(flask, "LeftButton", false)
    T.eq(asked, { "BUFFY_FIRST_USE" })
    world.env.StaticPopupDialogs.BUFFY_FIRST_USE.OnAccept()
    T.eq(CellOf(world, 13510):GetAttribute("type1"), "item")
    zone = 1429
    world.Fire("ZONE_CHANGED_NEW_AREA")
    world.RunTimers()
    T.eq(CellOf(world, 13510):GetAttribute("type1"), nil)
    T.eq(world.errors, {})
  end)

  T.it("leaves item use alone when asking first is off", function()
    local world = Open({ bags = { [13510] = 1 } })
    local asked = 0
    world.env.StaticPopup_Show = function() asked = asked + 1 end
    local flask = CellOf(world, 13510)
    flask:GetScript("OnClick")(flask, "LeftButton", false)
    T.eq(asked, 0)
    T.eq(flask:GetAttribute("type1"), "item")
  end)

  T.it("turns item use off in edit mode and on again after it", function()
    local world = Open({ bags = { [13510] = 1 } })
    world.ns.UI.SetEditing(true)
    local flask = CellOf(world, 13510)
    T.eq(flask:GetAttribute("type1"), nil)
    T.eq(flask.count:GetText(), "")
    T.eq(flask.remove:IsShown(), false)
    flask:GetScript("OnEnter")(flask)
    T.eq(flask.remove:IsShown(), true)
    flask:GetScript("OnLeave")(flask)
    T.eq(flask.remove:IsShown(), false)
    world.ns.UI.SetEditing(false)
    T.eq(CellOf(world, 13510):GetAttribute("type1"), "item")
    T.eq(world.errors, {})
  end)

  T.it("does not start edit mode in combat and ends it when the board closes", function()
    local world = Open()
    world.game.combat = true
    world.ns.UI.SetEditing(true)
    T.eq(world.ns.UI.Editing(), false)
    world.game.combat = false
    world.ns.UI.SetEditing(true)
    world.ns.Events.Hide("manual")
    T.eq(world.ns.UI.Editing(), false)
  end)

  T.it("sorts an icon to the front by dragging it, for every character of the account", function()
    local world = Open()
    world.ns.UI.SetEditing(true)
    local before = Ids(world, "STRENGTH")
    local second = CellOf(world, before[2])
    world.env.GetCursorPosition = function() return 0, 0 end
    second:GetScript("OnDragStart")(second)
    second:GetScript("OnDragStop")(second)
    world.RunTimers()
    local after = Ids(world, "STRENGTH")
    T.eq({ after[1], after[2] }, { before[2], before[1] })
    T.eq(world.env.BuffyDB.custom.WARRIOR_ARMS.STRENGTH.order[1], before[2])
    T.eq(world.errors, {})
  end)

  T.it("hides an icon with its cross and keeps the last one of a row", function()
    local world = Open()
    world.ns.UI.SetEditing(true)
    local before = Ids(world, "STRENGTH")
    local first = CellOf(world, before[1])
    first.remove:GetScript("OnClick")(first.remove)
    world.RunTimers()
    T.eq(Ids(world, "STRENGTH")[1], before[2])
    local printed = {}
    world.ns.Print = function(text) printed[#printed + 1] = text end
    local _, row = Ids(world, "ENEMYDMG")
    if row then
      world.ns.UI.RemoveCell(row.cells[1])
      T.eq(printed, { world.ns.L.EDIT_LAST })
    end
  end)

  T.it("adds an item from the cursor onto the plus, marked as one's own", function()
    local world = Open({ gear = { [16] = 1 }, items = { [1] = { classID = 2, subclassID = 7 } } })
    world.ns.UI.SetEditing(true)
    local _, row = Ids(world, "FLASK")
    local cleared = false
    world.env.GetCursorInfo = function() return "item", 99001 end
    world.env.ClearCursor = function() cleared = true end
    row.add:GetScript("OnReceiveDrag")(row.add)
    world.RunTimers()
    local ids = Ids(world, "FLASK")
    T.eq(ids[#ids], 99001)
    T.truthy(cleared, "cursor not cleared")
    T.eq(CellOf(world, 99001).own:IsShown(), true)
    T.eq(world.errors, {})
  end)

  T.it("refuses a known item in the wrong row and names the right one", function()
    local world = Open()
    world.ns.UI.SetEditing(true)
    local printed = {}
    world.ns.Print = function(text) printed[#printed + 1] = text end
    T.eq(world.ns.UI.AddItem("FLASK", 9206), false)
    T.eq(#printed, 1)
  end)

  T.it("finds a carried consumable by name behind the plus, the bags first", function()
    local world = Open({ gear = { [16] = 1 }, items = { [1] = { classID = 2, subclassID = 7 }, [18262] = { classID = 0 },
      [77] = { classID = 0 } }, names = { [18262] = "Elemental Sharpening Stone", [12404] = "Dense Sharpening Stone",
      [77] = "Elemental Something" }, bags = { [18262] = 3 } })
    world.env.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end
    world.env.C_Container.GetContainerItemID = function(_, slot) return slot == 1 and 18262 or 77 end
    world.ns.UI.SetEditing(true)
    world.ns.Custom.Remove(world.env.BuffyDB.custom or {}, "WARRIOR_ARMS", "WEAPON_MH", 18262)
    local list = world.ns.UI.PickerItems("WEAPON_MH", "elemental")
    T.truthy(#list >= 1)
    local _, row = Ids(world, "WEAPON_MH")
    row.add:GetScript("OnClick")(row.add)
    T.truthy(world.ns.UI.Picker():IsShown(), "no search")
    world.ns.UI.SetEditing(false)
    T.eq(world.ns.UI.Picker():IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("forgets old settings of the board before 0.4, but not the size, which is in use", function()
    local world = MAKE(T, { game = { bags = { [13510] = 1 } } })
    world.env.BuffyCharDB = { compact = true, layout = "bar", point = { "CENTER" }, scale = 1.2, locked = true, optional = { SCROLL = true } }
    world.Fire("ADDON_LOADED", "Buffy")
    T.eq(world.env.BuffyCharDB, { optional = { SCROLL = true }, scale = 1.2 })
  end)

  -- the board in a window of its own, opened with /buffy
  local function Free(game)
    local world = Started(game)
    world.env.BuffyCharDB.window = "free"
    world.env.SlashCmdList.BUFFY("")
    world.RunTimers()
    return world
  end

  T.it("opens and closes the own window with /buffy and the minimap button, whatever the character window does", function()
    local world = Free({ bags = { [13510] = 1 } })
    local ui, host = world.ns.UI, world.env.CharacterFrame
    T.eq(ui.IsShown(), true)
    host:Show()
    host:Hide()
    T.eq(ui.IsShown(), true)
    host:Show()
    world.env.SlashCmdList.BUFFY("")
    T.eq({ ui.IsShown(), ui.HandleShown() }, { false, false })
    host:Hide()
    host:Show()
    T.eq(ui.IsShown(), false)
    world.ns.Minimap.button:GetScript("OnClick")(world.ns.Minimap.button, "LeftButton")
    T.eq(ui.IsShown(), true)
    T.truthy(CellOf(world, 13510), "the board is empty")
    ui.close:GetScript("OnClick")(ui.close)
    T.eq(ui.IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("moves the own window by its header and keeps its top right corner, unless it is locked", function()
    local world = Free()
    local ui, board = world.ns.UI, world.ns.UI.frame
    T.truthy(board._points[1][2] ~= world.env.CharacterFrame, "still at the character window")
    local moved = 0
    board.StartMoving = function() moved = moved + 1 end
    board.GetRight, board.GetTop = function() return 260 end, function() return 440 end
    board:GetScript("OnDragStart")(board)
    board:GetScript("OnDragStop")(board)
    T.eq(moved, 1)
    T.eq(world.env.BuffyCharDB.freePoint, { -40, -60 })
    local p = board._points[1]
    T.eq({ p[1], p[2], p[3], p[4], p[5] }, { "TOPRIGHT", world.env.UIParent, "TOPRIGHT", -40, -60 })
    world.env.BuffyCharDB.freeLocked = true
    board:GetScript("OnDragStart")(board)
    T.eq(moved, 1)
    world.env.SlashCmdList.BUFFY("reset")
    T.eq(world.env.BuffyCharDB.freePoint, nil)
    T.eq(world.errors, {})
  end)

  T.it("does not move the board beside the character window", function()
    local world = Open()
    local board = world.ns.UI.frame
    board.StartMoving = function() error("moved") end
    board:GetScript("OnDragStart")(board)
    board:GetScript("OnDragStop")(board)
    T.eq(world.env.BuffyCharDB.freePoint, nil)
  end)

  T.it("ends a drag of the own window on the pull and brings the window back after the fight", function()
    local world = Free()
    local board = world.ns.UI.frame
    board:GetScript("OnDragStart")(board)
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = true
    T.eq(world.ns.UI.IsShown(), false)
    board:GetScript("OnDragStop")(board)
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.ns.UI.IsShown(), true)
    T.eq(world.errors, {})
  end)

  T.it("folds the own window to one icon per row and back, with a cross and no handle", function()
    local world = Free()
    local ui = world.ns.UI
    world.env.BuffyCharDB.fold = "handle" -- (the state beside the character window is another one)
    T.eq({ ui.LayoutKey(), ui.close:IsShown(), ui.fold:IsShown() }, { "free", true, true })
    ui.fold:GetScript("OnClick")(ui.fold)
    T.eq({ ui.LayoutKey(), ui.IsShown(), ui.HandleShown() }, { "column", true, false })
    T.eq({ ui.close:IsShown(), ui.fold:IsShown(), ui.expand:IsShown() }, { true, false, true })
    ui.expand:GetScript("OnClick")(ui.expand)
    T.eq(ui.LayoutKey(), "free")
    T.eq(world.env.BuffyCharDB.fold, "handle")
  end)

  T.it("switches the layout with the cards of the options, each with a picture without secure buttons", function()
    local world = Open({ bags = { [13510] = 1 } })
    local ui, host = world.ns.UI, world.env.CharacterFrame
    ui.ShowOptions("layout")
    local panel = ui.Options().Panels.layout
    local function Card(key) for _, c in ipairs(panel.cards) do if c.key == key then return c end end end
    T.eq({ Card("docked").mark:IsShown(), Card("free").mark:IsShown(), panel.Lock:IsShown() }, { true, false, false })
    for _, card in ipairs(panel.cards) do
      T.truthy(#card.preview.icons > 0, card.key .. " has no picture")
      T.truthy(not rawget(card.preview.canvas, "_protected"), card.key .. " has secure buttons")
    end
    T.truthy(#Card("column").preview.icons < #Card("free").preview.icons)
    Card("free"):GetScript("OnClick")(Card("free"))
    T.eq({ ui.LayoutKey(), ui.IsShown(), panel.Lock:IsShown() }, { "free", true, true })
    T.truthy(ui.frame._points[1][2] ~= host)
    Card("column"):GetScript("OnClick")(Card("column"))
    T.eq({ ui.LayoutKey(), Card("column").mark:IsShown() }, { "column", true })
    ui.expand:GetScript("OnClick")(ui.expand)
    T.eq(Card("free").mark:IsShown(), true) -- (the cards follow the board's own arrow)
    Card("docked"):GetScript("OnClick")(Card("docked"))
    T.eq({ ui.LayoutKey(), ui.IsShown(), ui.close:IsShown() }, { "docked", true, false })
    T.eq(ui.frame._points[1][2], host)
    host:Hide()
    T.eq(ui.IsShown(), false)
    T.eq(world.errors, {})
  end)

  T.it("does not switch the layout in combat", function()
    local world = Open()
    world.game.combat = true
    world.ns.UI.SetLayoutKey("free")
    T.eq(world.ns.UI.LayoutKey(), "docked")
    T.eq(world.errors, {})
  end)

  T.it("gives the key binding to the own window: no click on the character button, one toggle per press", function()
    local world = Started()
    local button, ui = world.env.BuffyCharacterButton, world.ns.UI
    T.eq(button:GetAttribute("type"), "click")
    ui.SetLayoutKey("free")
    T.eq({ button:GetAttribute("type"), ui.IsShown() }, { nil, true })
    button:GetScript("OnClick")(button, "LeftButton", true)
    button:GetScript("OnClick")(button, "LeftButton", false)
    T.eq(ui.IsShown(), false)
    ui.SetLayoutKey("docked")
    T.eq(button:GetAttribute("type"), "click")
  end)

  T.it("sets the key up after the fight when the interface was reloaded in it", function()
    local world = MAKE(T, {})
    world.env.BuffyCharDB = { window = "free" }
    world.game.combat = true
    world.Fire("ADDON_LOADED", "Buffy")
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.eq(world.env.BuffyCharacterButton:GetAttribute("type"), nil)
    T.eq(world.errors, {})
  end)

  T.it("puts the minimap button on the rim of the map", function()
    local world = MAKE(T, {})
    world.env.Minimap._w = 198
    world.Fire("ADDON_LOADED", "Buffy")
    local p = world.ns.Minimap.button._points[1]
    T.eq(math.floor(math.sqrt(p[4] ^ 2 + p[5] ^ 2) + 0.5), 104)
  end)

  T.it("keeps the size over a reload", function()
    local world = MAKE(T, {})
    world.env.BuffyCharDB = { scale = 1.4 }
    world.Fire("ADDON_LOADED", "Buffy")
    T.eq(world.ns.UI.Scale(), 1.4)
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

  T.it("turns the ready check showing on and off again, off by default", function()
    local world = Started()
    world.ns.UI.ShowOptions("general")
    local box
    for _, check in ipairs(world.ns.UI.Options().Checks) do
      if check.Label and check.Label:GetText() == world.ns.L.OPT_AUTO_READY then box = check end
    end
    T.truthy(box, "no ready check box")
    world.Fire("READY_CHECK")
    T.eq(world.ns.UI.IsShown(), false)
    box:SetChecked(true)
    box:GetScript("OnClick")(box)
    T.eq(world.env.BuffyCharDB.auto.readyCheck, true)
    world.Fire("READY_CHECK")
    T.eq(world.ns.UI.IsShown(), true)
    box:SetChecked(false)
    box:GetScript("OnClick")(box)
    T.eq(world.env.BuffyCharDB.auto.readyCheck, nil)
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

  T.it("opens for the raid leader on a ready check, the own board too when switched on", function()
    local world = Started({ raid = true, leader = true, group = { "WARRIOR", "PRIEST" }, units = {
      raid1 = { name = "Me", class = "WARRIOR", answer = "ready" }, raid2 = { name = "Bo", class = "PRIEST", answer = "waiting" } } })
    world.env.BuffyCharDB.auto = { readyCheck = true }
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
