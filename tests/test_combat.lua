-- The board to look at in combat (UI/Board.lua): without secure buttons, it opens where the real one may not
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")

local function Started(char, game)
  local world = MAKE(T, { game = game or { bags = { [13510] = 2 }, auras = {
    { name = "Flask of the Titans", spellId = 17626, expirationTime = 1000 + 3600 } } } })
  world.env.BuffyCharDB = char or {}
  world.Fire("ADDON_LOADED", "Buffy")
  world.Fire("PLAYER_LOGIN")
  world.Fire("PLAYER_ENTERING_WORLD")
  world.RunTimers()
  return world
end
local function Pull(world)
  world.Fire("PLAYER_REGEN_DISABLED")
  world.game.combat = true
end
local function FightOver(world)
  world.game.combat = false
  world.Fire("PLAYER_REGEN_ENABLED")
  world.RunTimers()
end
local function Shown(world)
  local ui = world.ns.UI
  return { ui.IsShown(), ui.CombatShown(), ui.HandleShown() }
end
local function Flask(world)
  for _, r in ipairs(world.ns.UI.CombatRows()) do
    if r:IsShown() and r.row.key == "FLASK" then return r end
  end
end

T.describe("Board in combat", function()
  T.it("opens and closes with the character window, the real board takes over after the fight", function()
    local world = Started()
    local host = world.env.CharacterFrame
    Pull(world)
    host:Show()
    T.eq(Shown(world), { false, true, false })
    local view = world.ns.UI.combat
    T.truthy(not rawget(view, "_protected"), "has secure buttons")
    T.eq(view._points[1][2], host)
    T.eq(Flask(world).timer:GetText(), "1h 0m")
    host:Hide()
    T.eq(Shown(world), { false, false, false })
    host:Show()
    FightOver(world)
    T.eq(Shown(world), { true, false, false })
    T.eq(world.errors, {})
  end)

  T.it("opens and closes with the minimap button, as a window of its own", function()
    for _, char in ipairs({ { window = "free" }, { window = "free", freeFold = "compact" } }) do
      local world = Started(char)
      local button = world.ns.Minimap.button
      Pull(world)
      button:GetScript("OnClick")(button, "LeftButton")
      T.eq(Shown(world), { false, true, false })
      button:GetScript("OnClick")(button, "LeftButton")
      T.eq(Shown(world), { false, false, false })
      FightOver(world)
      T.eq(Shown(world), { false, false, false })
      T.eq(world.errors, {})
    end
  end)

  T.it("has a cross as a window of its own", function()
    local world = Started({ window = "free" })
    Pull(world)
    world.ns.Events.Toggle()
    local close = world.ns.UI.combat.close
    T.eq(close:IsShown(), true)
    close:GetScript("OnClick")(close)
    T.eq(Shown(world), { false, false, false })
    T.eq(world.errors, {})
  end)

  T.it("shows the handle when folded, and a click on it opens the board", function()
    local world = Started({ fold = "handle" })
    Pull(world)
    world.env.CharacterFrame:Show()
    T.eq(Shown(world), { false, false, true })
    world.ns.UI.handle:GetScript("OnClick")(world.ns.UI.handle)
    T.eq(Shown(world), { false, true, false })
    FightOver(world)
    T.eq(Shown(world), { true, false, false })
    T.eq(world.errors, {})
  end)

  T.it("follows the bags while it is open", function()
    local world = Started()
    Pull(world)
    world.env.CharacterFrame:Show()
    world.game.bags[13510] = 1
    world.Fire("BAG_UPDATE_DELAYED")
    world.RunTimers()
    local count
    for _, b in ipairs(Flask(world).cells) do if b.cell.id == 13510 then count = b.count:GetText() end end
    T.eq(count, "1")
    T.eq(world.errors, {})
  end)

  T.it("works after a reload in combat", function()
    local world = MAKE(T, {})
    world.env.BuffyCharDB = {}
    world.game.combat = true
    world.Fire("ADDON_LOADED", "Buffy")
    world.Fire("PLAYER_ENTERING_WORLD")
    world.env.CharacterFrame:Show()
    T.eq(Shown(world), { false, true, false })
    T.eq(world.errors, {})
  end)

  T.it("shows the buffs from before the pull while the game hides them, until they run out", function()
    local world = Started()
    Pull(world)
    world.game.auras = { { name = world.SECRET, spellId = world.SECRET, expirationTime = world.SECRET } }
    world.env.CharacterFrame:Show()
    T.eq(Flask(world).row.status, "active")
    T.eq(world.ns.UI.combat.footer:GetText(), world.ns.L.FOOTER_COMBAT_HIDDEN)
    world.game.time = 1000 + 3601
    world.Fire("UNIT_AURA", "player")
    world.RunTimers()
    T.truthy(Flask(world).row.status ~= "active", "still up after it ran out")
    T.eq(world.errors, {})
  end)

  T.it("says so when a buff is gone and the game does not hide it", function()
    local world = Started()
    Pull(world)
    world.game.auras = {}
    world.env.CharacterFrame:Show()
    T.truthy(Flask(world).row.status ~= "active")
    T.eq(world.ns.UI.combat.footer:GetText(), world.ns.L.FOOTER_COMBAT)
  end)

  T.it("stays closed on a ready check in combat", function()
    local world = Started({ auto = { readyCheck = true } })
    Pull(world)
    world.Fire("READY_CHECK")
    T.eq(Shown(world), { false, false, false })
  end)
end)
