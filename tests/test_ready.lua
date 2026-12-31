-- The shaman's weapon imbues on the board (cast, not carried) and the strip on a ready check
-- (Core/Ready.lua, UI/Ready.lua)
local T = ...

local ns = T.pureNs()
local MAKE = dofile(T.testsDir .. "/wow.lua")
local WINDFURY, FLAMETONGUE = -16362, -16342

local function State(over)
  local state = { now = 1000, auras = {}, auraNames = {}, count = function() return 0 end, weapon = {},
    gear = { MH = "blunt", twoHand = true }, engineer = false, itemName = function() return nil end, cooldown = {} }
  for k, v in pairs(over or {}) do state[k] = v end
  return state
end

local function RowOf(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

local function Imbue(over, opts) return RowOf(ns.Board.Build(State(over), "SHAMAN_ENH", opts or {}), "IMBUE_MH") end

T.describe("Shaman imbues", function()
  T.it("asks enhancement shamans for an imbue, Windfury first, as missing and never as carried", function()
    local row = Imbue()
    T.eq(row.status, "missing")
    T.eq(row.cells[1].id, WINDFURY)
    T.eq(row.cells[1].cast, 16362)
    T.eq(#row.cells, 4)
    T.eq(ns.Board.Wanted(row), 1)
  end)

  T.it("casts the highest rank the player knows and leaves out what they do not", function()
    local known = { [8235] = true, [8232] = true, [8024] = true }
    local row = Imbue({ known = function(id) return known[id] == true end })
    T.eq(#row.cells, 2)
    T.eq(row.cells[1].cast, 8235)
    T.eq(row.cells[2].cast, 8024)
    T.eq(Imbue({ known = function() return false end }), nil)
  end)

  T.it("keeps the row while only carried items are shown", function()
    T.eq(#Imbue(nil, { onlyCarried = true }).cells, 4)
  end)

  T.it("is up with any imbue and tells which one by its picture", function()
    local weapon = { IMBUE_MH = { enchant = 99, icon = 7, expires = 4000 } }
    local row = Imbue({ weapon = weapon, spellIcon = function(id) return id == 16342 and 7 or 1 end })
    T.eq(row.status, "active")
    T.eq(row.expires, 4000)
    T.eq(row.occupant.item, FLAMETONGUE)
    row = Imbue({ weapon = weapon })
    T.eq(row.status, "active")
    T.eq(row.occupant.weapon, "MH")
  end)

  T.it("is not filled by an oil", function()
    T.eq(Imbue({ weapon = { WEAPON_MH = { enchant = 1, expires = 4000 } } }).status, "missing")
  end)

  T.it("offers them to no other class", function()
    for key, spec in pairs(ns.Data.SPECS) do
      if spec.class ~= "SHAMAN" then
        for _, row in ipairs(ns.Board.Build(State({ gear = { MH = "staff" } }), key, {})) do
          for _, cell in ipairs(row.cells) do T.truthy(not cell.cast, key) end
        end
      end
    end
  end)
end)

T.describe("Ready entries", function()
  T.it("lists the board's rows with their state", function()
    local bags = { [8928] = 5, [13446] = 3 }
    local rows = ns.Board.Build(State({ gear = { MH = "blade", OH = "blade" }, count = function(id) return bags[id] or 0 end,
      auras = { [17626] = { expires = 1300 }, [17538] = { expires = 4000 } } }), "ROGUE_COMBAT", {})
    local list = ns.Ready.Entries(rows, 1000)
    local state = {}
    for _, entry in ipairs(list) do
      state[entry.key] = entry.state
    end
    T.eq(state.FLASK, "soon")
    T.eq(state.AGICRIT, "up")
    T.eq(state.IMBUE_MH, "bags")
    T.eq(state.IMBUE_OH, "missing")
    T.eq(state.POTION, "stocked")
    T.eq(state.RUNE, "missing")
    T.eq(#list, #rows)
  end)
end)

local function Started(over)
  local game = { class = "SHAMAN", gear = { [16] = 1 }, items = { [1] = { classID = 2, subclassID = 5, equipLoc = "INVTYPE_2HWEAPON" } },
    weaponEnchants = {} }
  for k, v in pairs(over or {}) do game[k] = v end
  local world = MAKE(T, { game = game })
  world.env.C_SpellBook = { IsSpellKnown = function(id) return id == 16362 or id == 16342 end }
  world.env.BuffyCharDB = { askFirstUse = false, forcedSpec = "SHAMAN_ENH" }
  world.Fire("ADDON_LOADED", "Buffy")
  world.Fire("PLAYER_LOGIN")
  world.Fire("PLAYER_ENTERING_WORLD")
  world.RunTimers()
  return world
end

local function ButtonOf(world, key)
  for _, b in ipairs(world.ns.ReadyStrip.Buttons()) do if b.entry and b.entry.key == key then return b end end
end

T.describe("Ready strip", function()
  T.it("shows on a ready check, with the imbue to cast, and goes when it is over", function()
    local world = Started()
    local strip = world.ns.ReadyStrip
    T.truthy(not strip.Shown())
    world.Fire("READY_CHECK", "Someone", 30)
    T.truthy(strip.Shown())
    T.truthy(not world.ns.UI.IsShown(), "the board opened too")
    local b = ButtonOf(world, "IMBUE_MH")
    T.eq(b:GetAttribute("type1"), "spell")
    T.eq(b:GetAttribute("spell1"), 16362)
    T.eq(b:GetAttribute("item1"), nil)
    world.Fire("READY_CHECK_FINISHED")
    T.truthy(not strip.Shown())
    T.eq(world.errors, {})
  end)

  T.it("follows the weapon while it shows, and takes the click off what is up", function()
    local world = Started()
    world.Fire("READY_CHECK", "Someone", 30)
    world.game.weaponEnchants[0] = { { hasEnchant = true, enchantType = 3, timeLeft = 3600000, enchantID = 5 } }
    world.Fire("UNIT_INVENTORY_CHANGED", "player")
    world.RunTimers()
    local b = ButtonOf(world, "IMBUE_MH")
    T.eq(b.entry.state, "up")
    T.eq(b:GetAttribute("type1"), nil)
    T.eq(b.time:GetText(), "1h")
    T.eq(world.errors, {})
  end)

  T.it("uses a carried item, but asks before the first one", function()
    local world = Started({ bags = { [3824] = 2 } })
    world.Fire("READY_CHECK", "Someone", 30)
    local b = ButtonOf(world, "WEAPON_MH")
    T.eq(b:GetAttribute("item1"), "item:3824")
    T.eq(b:GetAttribute("target-slot1"), 16)
    world.env.BuffyCharDB.askFirstUse = nil
    world.Fire("BAG_UPDATE_DELAYED")
    world.RunTimers()
    T.eq(b:GetAttribute("type1"), nil)
    T.eq(ButtonOf(world, "IMBUE_MH"):GetAttribute("type1"), "spell")
    T.eq(world.errors, {})
  end)

  T.it("stays away in combat, hides on the pull and when switched off", function()
    local world = Started()
    local strip = world.ns.ReadyStrip
    world.Fire("READY_CHECK", "Someone", 30)
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = true
    T.truthy(not strip.Shown())
    world.Fire("READY_CHECK", "Someone", 30)
    T.truthy(not strip.Shown())
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    world.env.BuffyCharDB.auto = { readyStrip = false }
    world.Fire("READY_CHECK", "Someone", 30)
    T.truthy(not strip.Shown())
    T.eq(world.errors, {})
  end)

  T.it("is never left standing when the lockdown came before the hiding", function()
    local world = Started()
    world.Fire("READY_CHECK", "Someone", 30)
    world.game.combat = true
    world.Fire("PLAYER_REGEN_DISABLED")
    world.game.combat = false
    world.Fire("PLAYER_REGEN_ENABLED")
    T.truthy(not world.ns.ReadyStrip.Shown())
    T.eq(world.errors, {})
  end)

  T.it("casts from the board and shows with /buffy ready", function()
    local world = Started()
    world.ns.Events.Show("manual")
    world.RunTimers()
    local cast
    for _, cell in ipairs(world.ns.UI.Cells()) do if cell:GetAttribute("spell1") == 16362 then cast = cell end end
    T.eq(cast and cast:GetAttribute("type1"), "spell")
    cast:GetScript("OnEnter")(cast)
    world.env.SlashCmdList.BUFFY("ready")
    T.truthy(world.ns.ReadyStrip.Shown())
    local b = ButtonOf(world, "IMBUE_MH")
    b:GetScript("OnEnter")(b)
    world.env.SlashCmdList.BUFFY("ready")
    T.truthy(not world.ns.ReadyStrip.Shown())
    T.eq(world.errors, {})
  end)

  T.it("is one line high, dims what is not carried and never drinks a potion", function()
    local world = Started({ bags = { [13444] = 5 } })
    world.Fire("READY_CHECK", "Someone", 30)
    local potion, flask = ButtonOf(world, "POTION"), ButtonOf(world, "FLASK")
    T.eq(potion.count:GetText(), "5")
    T.eq(potion:GetAttribute("type1"), nil)
    T.eq(flask.time:GetText(), "")
    T.eq(world.ns.ReadyStrip.frame:GetHeight(), 48)
    T.eq(flask.icon:GetAlpha(), 0.45)
    potion:GetScript("OnEnter")(potion)
    T.eq(world.errors, {})
  end)

  T.it("shows made-up buffs in every state with /buffy ready test, none to click, for every spec", function()
    local world = Started({ bags = { [3824] = 2 } })
    local strip, slash = world.ns.ReadyStrip, world.env.SlashCmdList.BUFFY
    for _, key in ipairs(world.ns.Spec.All()) do
      world.ns.Events.Test(key)
      slash("ready test")
      local seen = {}
      for _, b in ipairs(strip.Buttons()) do
        if b.entry then
          seen[b.entry.state] = true
          T.eq(b.glow:IsShown(), b.entry.state == "soon", key .. " glow")
          b.glow:GetScript("OnUpdate")(b.glow, 0.1)
          T.truthy(b.glow:GetAlpha() >= 0.25 and b.glow:GetAlpha() <= 1, key .. " pulse")
          T.eq(b:GetAttribute("type1"), nil, key)
        end
      end
      for _, state in ipairs({ "up", "soon", "bags", "missing", "stocked" }) do T.truthy(seen[state], key .. " lacks " .. state) end
      slash("ready test")
      T.truthy(not strip.Shown(), key)
    end
    world.ns.Events.Test(nil)
    -- a real ready check takes over with the real ones
    slash("ready test")
    world.Fire("READY_CHECK", "Someone", 30)
    T.eq(ButtonOf(world, "FLASK").entry.state, "missing")
    T.eq(ButtonOf(world, "WEAPON_MH"):GetAttribute("item1"), "item:3824")
    T.eq(world.errors, {})
  end)

  T.it("warns a hunter about worse ammo in the slot, loads the better on a click without asking, on strip and board", function()
    local BOW = 2
    local items = { [1] = { classID = 2, subclassID = 5, equipLoc = "INVTYPE_2HWEAPON" }, [BOW] = { classID = 2, subclassID = 2 } }
    local world = Started({ class = "HUNTER", gear = { [0] = 18042, [16] = 1, [18] = BOW }, items = items,
      bags = { [18042] = 400, [274387] = 1200 } })
    world.env.BuffyCharDB.forcedSpec, world.env.BuffyCharDB.askFirstUse = "HUNTER_MM", nil
    world.Fire("READY_CHECK", "Someone", 30)
    local ammo = ButtonOf(world, "AMMO")
    T.eq({ ammo.entry.state, ammo.count:GetText(), ammo:GetAttribute("item1") }, { "bags", "1k", "item:274387" })
    world.game.gear[0] = 274387
    world.Fire("PLAYER_EQUIPMENT_CHANGED", 0)
    world.RunTimers()
    ammo = ButtonOf(world, "AMMO")
    T.eq({ ammo.entry.state, ammo:GetAttribute("type1") or "none" }, { "stocked", "none" })
    T.eq(ammo.edgeColor, world.ns.UI.COLORS.up)
    T.eq(ButtonOf(world, "POTION").edgeColor, world.ns.UI.COLORS.missing)
    world.env.SlashCmdList.BUFFY("")
    world.RunTimers()
    local seen = {}
    for _, b in ipairs(world.ns.UI.Cells()) do
      if b:IsShown() and b.rowKey == "AMMO" then seen[#seen + 1] = { b.cell.id, b.cell.active == true, b:GetAttribute("type1") or "none" } end
    end
    T.eq(seen[1], { 274387, true, "item" })
    T.eq(#seen, 4)
    T.eq(world.errors, {})
  end)

  T.it("shows a warrior's ammo in the test mode of a character without an ammo slot, on strip and board", function()
    local world = Started()
    world.env.UnitUsesAmmo = function() return false end
    world.ns.Events.Test("WARRIOR_FURY")
    world.ns.ReadyStrip.Preview()
    T.truthy(ButtonOf(world, "AMMO"))
    if not world.ns.UI.IsShown() then world.env.SlashCmdList.BUFFY("") end
    world.RunTimers()
    local seen = false
    for _, b in ipairs(world.ns.UI.Cells()) do if b.rowKey == "AMMO" then seen = true end end
    T.truthy(seen, "board")
    T.eq(world.errors, {})
  end)

  T.it("asks a rogue or warrior for ammo with a gun, not with a thrown weapon, also after a swap", function()
    local GUN, THROWN = 2, 3
    local items = { [1] = { classID = 2, subclassID = 7 }, [GUN] = { classID = 2, subclassID = 3 },
      [THROWN] = { classID = 2, subclassID = 16, equipLoc = "INVTYPE_THROWN" } }
    for class, spec in pairs({ ROGUE = "ROGUE_COMBAT", WARRIOR = "WARRIOR_FURY" }) do
      -- (bullets still in the bags and in the slot)
      local world = Started({ class = class, gear = { [0] = 15997, [16] = 1, [18] = THROWN }, items = items, bags = { [15997] = 200 } })
      world.env.BuffyCharDB.forcedSpec = spec
      world.Fire("READY_CHECK", "Someone", 30)
      T.truthy(world.ns.ReadyStrip.Shown() and not ButtonOf(world, "AMMO"), class .. " thrown")
      world.game.gear[18] = GUN
      world.Fire("PLAYER_EQUIPMENT_CHANGED", 18)
      world.RunTimers()
      T.eq(ButtonOf(world, "AMMO").entry.cell.id, 15997, class .. " gun")
      world.game.gear[18] = THROWN
      world.Fire("PLAYER_EQUIPMENT_CHANGED", 18)
      world.RunTimers()
      T.eq(ButtonOf(world, "AMMO"), nil, class .. " thrown again")
      T.eq(world.errors, {})
    end
  end)

  T.it("switches an engineer's rows off and on again in the options, and shows neither to others", function()
    local world = Started({ professions = { { name = "Engineering", skillLine = 202 } } })
    local ns = world.ns
    local function Rows()
      local rows = ns.Events.ReadRows("SHAMAN_ENH")
      return { RowOf(rows, "EXPLOSIVE") ~= nil, RowOf(rows, "REPAIRBOT") ~= nil }
    end
    T.eq(Rows(), { true, true })
    ns.UI.ShowOptions("rows")
    local bot = ns.UI.Options().Panels.rows.optional.REPAIRBOT
    T.truthy(bot:IsShown() and bot:GetChecked())
    bot:SetChecked(false)
    bot:GetScript("OnClick")(bot)
    T.eq(Rows(), { true, false })
    T.eq(world.env.BuffyCharDB.optional.REPAIRBOT, false)
    bot:SetChecked(true)
    bot:GetScript("OnClick")(bot)
    T.eq(Rows(), { true, true })
    T.eq(world.errors, {})
    local other = Started()
    local rows = other.ns.Events.ReadRows("SHAMAN_ENH")
    T.eq({ RowOf(rows, "EXPLOSIVE"), RowOf(rows, "REPAIRBOT") }, {})
    other.ns.UI.ShowOptions("rows")
    T.truthy(not other.ns.UI.Options().Panels.rows.optional.REPAIRBOT:IsShown())
    T.eq(other.errors, {})
  end)

  T.it("shows for every spec in the test mode", function()
    local world = Started()
    for _, key in ipairs(world.ns.Spec.All()) do
      world.ns.Events.Test(key)
      world.ns.ReadyStrip.Preview()
      T.truthy(world.ns.ReadyStrip.Shown(), key)
      world.ns.ReadyStrip.Hide()
    end
    T.eq(world.errors, {})
  end)
end)
