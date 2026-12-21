-- Game/Raid.lua against the stub client: members and answers, inspecting for the spec, opening, announcing
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")
local FILES = { "Locales/enUS.lua", "Locales/deDE.lua", "Locales/Locales.lua", "Core/Runtime.lua", "Data/Groups.lua",
  "Data/Items.lua", "Data/Specs.lua", "Core/Spec.lua", "Core/Custom.lua", "Core/Board.lua", "Data/RaidBuffs.lua", "Core/Raid.lua",
  "Core/RaidDemo.lua", "Game/Talents.lua", "Game/State.lua", "Game/Events.lua", "Game/Raid.lua" }

local function Traits(p1, p2, p3)
  local nodes, id = {}, 1
  for block, points in ipairs({ p1, p2, p3 }) do
    for column = 0, 3 do
      nodes[id] = { posX = ({ 1020, 5020, 9080 })[block] + column * 600, ranks = column == 0 and points or 0 }
      id = id + 1
    end
  end
  return nodes
end

-- A raid of three: the player (a warrior, leader), a priest and a mage
local function World(over)
  local game = { class = "WARRIOR", raid = true, leader = true, group = { "WARRIOR", "PRIEST", "MAGE" }, traits = Traits(0, 31, 0),
    units = { raid1 = { name = "Me", class = "WARRIOR" },
      raid2 = { name = "Bo", class = "PRIEST", realm = "Everlook", group = 2, traits = Traits(0, 31, 0), auras = { { name = "Flask", spellId = 17627, expirationTime = 5000 } } },
      raid3 = { name = "Cy", class = "MAGE", group = 2, traits = Traits(0, 0, 31) } } }
  for k, v in pairs(over or {}) do game[k] = v end
  local world = MAKE(T, { files = FILES, game = game })
  local ui = { shown = false }
  world.ns.UI = { IsShown = function() return false end, Show = function() end, Hide = function() end, Render = function() end }
  world.ns.RaidUI = { IsShown = function() return ui.shown end, Show = function() ui.shown = true end,
    Hide = function() ui.shown = false world.ns.RaidCheck.Closed() end,
    Render = function(result, status) ui.result, ui.status, ui.draws = result, status, (ui.draws or 0) + 1 end }
  world.ui = ui
  return world
end

local function Row(world, name)
  for _, row in ipairs(world.ui.result.rows) do if row.name == name then return row end end
end

T.describe("Raid check in the game", function()
  T.it("opens on a ready check for leader and assistant only", function()
    local world = World()
    world.Fire("READY_CHECK", world.SECRET, world.SECRET)
    T.eq(world.ui.shown, true)
    T.eq(world.ui.result.total, 3)
    T.eq(world.errors, {})
    world = World({ leader = false })
    world.Fire("READY_CHECK", "X", 30)
    T.eq(world.ui.shown, false)
    world = World({ leader = false, assistant = true })
    world.Fire("READY_CHECK", "X", 30)
    T.eq(world.ui.shown, true)
  end)

  T.it("leaves a party of five alone unless asked", function()
    local world = World({ raid = false, group = { "PRIEST" }, units = { party1 = { name = "Bo", class = "PRIEST" } } })
    world.Fire("READY_CHECK", "X", 30)
    world.RunTimers()
    T.eq({ world.ui.shown, world.game.inspects }, { false, nil })
    world.ns.RaidCheck.Open()
    T.eq(world.ui.result.total, 2)
    world.ns.RaidCheck.Announce("FORTITUDE")
    T.eq(world.game.sent[1][2], "PARTY")
    T.eq(world.errors, {})
  end)

  T.it("stays closed when the option is off or in combat", function()
    local world = World()
    world.ns.Char().auto = { raidCheck = false }
    world.Fire("READY_CHECK", "X", 30)
    T.eq(world.ui.shown, false)
    world = World({ combat = true })
    world.Fire("READY_CHECK", "X", 30)
    T.eq(world.ui.shown, false)
  end)

  T.it("reads the buffs, group and realm of each member", function()
    local world = World()
    world.ns.RaidCheck.Open()
    T.eq(Row(world, "Bo Everlook").flask.item, 13511)
    T.eq(Row(world, "Bo Everlook").group, 2)
    T.eq(Row(world, "Bo Everlook").full, "Bo-Everlook")
    T.eq(Row(world, "Cy").flask, nil)
    T.eq(world.errors, {})
  end)

  T.it("follows the answers and keeps them after the check", function()
    local world = World()
    world.game.units.raid1.answer, world.game.units.raid2.answer, world.game.units.raid3.answer = "ready", "waiting", "waiting"
    world.Fire("READY_CHECK", "X", 30)
    T.eq({ Row(world, "Me").answer, Row(world, "Bo Everlook").answer }, { "yes", "wait" })
    T.eq(world.ui.status.left, 30)
    world.Fire("READY_CHECK_CONFIRM", "raid2", true)
    world.game.units.raid2.answer = "ready"
    world.RunTimers()
    T.eq(Row(world, "Bo Everlook").answer, "yes")
    for i = 1, 3 do world.game.units["raid" .. i].answer = nil end
    world.Fire("READY_CHECK_FINISHED", false)
    world.RunTimers()
    T.eq({ Row(world, "Bo Everlook").answer, Row(world, "Cy").answer }, { "yes", "wait" })
    T.eq(world.ui.status.left, nil)
  end)

  T.it("inspects one after the other and learns the specs", function()
    local world = World()
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers(1)
    T.eq(world.game.inspected, "raid2")
    world.Fire("INSPECT_READY", "guid-Cy") -- (somebody else's inspect)
    world.Fire("INSPECT_READY", "guid-Bo")
    world.RunTimers(1)
    T.eq(world.game.inspected, "raid3")
    world.Fire("INSPECT_READY", "guid-Cy")
    world.RunTimers()
    world.ns.RaidCheck.Open()
    T.eq({ Row(world, "Bo Everlook").spec, Row(world, "Cy").spec, Row(world, "Me").spec }, { "PRIEST_HOLY", "MAGE_FROST", "WARRIOR_FURY" })
    T.eq(world.errors, {})
  end)

  T.it("goes on with the next one when somebody does not answer, and asks again later", function()
    local world = World()
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers()
    T.eq(world.game.inspects, 2)
    world.game.time = 1060
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers()
    T.eq(world.game.inspects, 4)
  end)

  T.it("tells a bear by the gear, read a moment after the talents", function()
    local world = World({ stats = { [5] = { ITEM_MOD_STAMINA_SHORT = 30 } } })
    world.game.units.raid2 = { name = "Dru", class = "DRUID", traits = Traits(0, 31, 0) }
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers(1)
    world.Fire("INSPECT_READY", "guid-Dru")
    world.game.units.raid2.gear = { [1] = 5 }
    world.RunTimers()
    world.ns.RaidCheck.Open()
    T.eq(Row(world, "Dru").spec, "DRUID_BEAR")
  end)

  T.it("does not inspect in combat, nor for someone without rights", function()
    for _, over in ipairs({ { combat = true }, { leader = false } }) do
      local world = World(over)
      world.Fire("GROUP_ROSTER_UPDATE")
      world.RunTimers()
      T.eq(world.game.inspects, nil)
    end
  end)

  T.it("reads somebody the client calls out of sight as long as it gives their buffs", function()
    local world = World()
    world.game.units.raid2.visible = false
    world.ns.RaidCheck.Open()
    T.eq(Row(world, "Bo Everlook").readable, true)
    T.eq(Row(world, "Bo Everlook").flask.item, 13511)
  end)

  T.it("says when the buffs of somebody cannot be read", function()
    local world = World()
    world.game.units.raid3.visible = false
    world.game.units.raid2.auras = { { name = world.SECRET, spellId = world.SECRET, expirationTime = world.SECRET } }
    world.ns.RaidCheck.Open()
    T.eq({ Row(world, "Me").readable, Row(world, "Bo Everlook").readable, Row(world, "Cy").readable }, { true, false, false })
    T.eq({ Row(world, "Bo Everlook").far, Row(world, "Cy").far }, { false, true })
    T.eq(world.errors, {})
  end)

  T.it("reads nothing while it is closed", function()
    local world = World()
    world.ns.RaidCheck.Open()
    world.ns.RaidUI.Hide()
    local draws = world.ui.draws
    world.Fire("UNIT_AURA", "raid2")
    world.Fire("GROUP_ROSTER_UPDATE")
    world.RunTimers()
    T.eq(world.ui.draws, draws)
    T.eq(#(world.registered.UNIT_AURA or {}), 1) -- (the board's own)
  end)

  T.it("closes on the pull", function()
    local world = World()
    world.ns.RaidCheck.Open()
    world.Fire("PLAYER_REGEN_DISABLED")
    T.eq(world.ui.shown, false)
  end)

  T.it("says the gaps in the raid chat and whispers across realms", function()
    local world = World()
    world.ns.RaidCheck.Open()
    world.ns.RaidCheck.Announce("FORTITUDE")
    T.eq(world.game.sent[1], { "BuffY: Fortitude missing: Me, Bo Everlook, Cy. Can buff: Bo Everlook", "RAID" })
    world.ns.RaidCheck.Whisper("Bo-Everlook")
    T.eq(world.game.sent[2], { "BuffY: You still lack: Food, Elixirs (0 of 3)", "WHISPER", "Bo-Everlook" })
  end)

  T.it("keeps the text to itself while the chat is locked", function()
    local world = World({ chatLocked = true })
    local printed = {}
    world.ns.Print = function(text) printed[#printed + 1] = text end
    world.ns.RaidCheck.Open()
    world.ns.RaidCheck.Announce("FORTITUDE")
    T.eq(world.game.sent, {})
    T.eq(printed, { world.ns.L.RAID_CHAT_LOCKED, "BuffY: Fortitude missing: Me, Bo Everlook, Cy. Can buff: Bo Everlook" })
  end)

  T.it("shows the made-up raid without a group and sends nothing from it", function()
    local world = World({ raid = false, group = {}, units = {} })
    world.ns.RaidCheck.Open()
    T.eq(world.ui.shown, false)
    world.ns.RaidCheck.Open(40)
    T.eq(world.ui.result.total, 40)
    world.ns.RaidCheck.Announce()
    T.eq(world.game.sent, {})
    T.eq(world.errors, {})
  end)

  T.it("asks for what the rule says", function()
    local world = World()
    world.ns.RaidCheck.Open()
    world.ns.RaidCheck.SetRule("elixirs", 0)
    world.ns.RaidCheck.SetRule("food", false)
    world.RunTimers()
    local keys = {}
    for i, gap in ipairs(Row(world, "Bo Everlook").gaps) do keys[i] = gap.key end
    T.eq(keys, { "FORTITUDE", "INTELLECT" })
    T.eq(world.ns.RaidCheck.Rule(), { flask = true, food = false, elixirs = 0 })
  end)
end)
