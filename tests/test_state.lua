-- Game/Talents.lua and Game/State.lua against the stub client: talent points, auras, gear, enchants
local T = ...

local MAKE = dofile(T.testsDir .. "/wow.lua")
local FILES = { "Core/Runtime.lua", "Data/Groups.lua", "Data/Items.lua", "Game/Talents.lua", "Game/State.lua" }

local function World(game) return MAKE(T, { files = FILES, game = game }) end

-- the one talent tree Forever has: three blocks of node columns (posX) side by side
local function Traits(p1, p2, p3)
  local nodes, id = {}, 1
  for block, points in ipairs({ p1, p2, p3 }) do
    local base = ({ 1020, 5020, 9080 })[block]
    for column = 0, 3 do
      for row = 1, 4 do
        local ranks = 0
        if points > 0 then
          ranks = math.min(points, 5)
          points = points - ranks
        end
        nodes[id] = { posX = base + column * 600, ranks = ranks }
        id = id + 1
      end
    end
  end
  return nodes
end

T.describe("Game state", function()
  T.it("reads the classes of the group without the player", function()
    local world = World({ class = "MAGE", group = { "PRIEST", "WARRIOR" } })
    T.eq(world.ns.State.Read().group, { PRIEST = true, WARRIOR = true })
    world.game.raid = true -- (raid units count the player too)
    world.game.group = { "MAGE", "PRIEST", "DRUID" }
    T.eq(world.ns.State.Read().group, { PRIEST = true, DRUID = true })
    world.game.group = {}
    world.game.raid = false
    T.eq(world.ns.State.Read().group, {})
    T.eq(world.errors, {})
  end)

  T.it("reads three talent trees from the trait config by x position", function()
    local world = World({ traits = Traits(7, 31, 0) })
    T.eq(world.errors, {})
    T.eq(world.ns.GameTalents.Points(), { 7, 31, 0 })
  end)

  T.it("reads the trait config when Forever's GetTalentTabInfo shim knows only one tree", function()
    local world = MAKE(T, { files = {}, game = { traits = Traits(0, 31, 20) } })
    world.env.GetTalentTabInfo = function(tab)
      if tab == 1 then return 1, "Arms", "", 0, 0 end
      return nil
    end
    for _, file in ipairs(FILES) do world.Load(file) end
    T.eq(world.ns.GameTalents.Points(), { 0, 31, 20 })
  end)

  T.it("returns nil points when the trait API is missing", function()
    T.eq(World({}).ns.GameTalents.Points(), nil)
  end)

  T.it("reads auras and skips secret ones", function()
    local world = World({})
    world.game.auras = { { name = "Flask of the Titans", spellId = 17626, expirationTime = 4600 },
      { name = world.SECRET, spellId = 17538, expirationTime = 3000 },
      { name = "Juju Power", spellId = world.SECRET, expirationTime = 2000 },
      { name = "Well Fed", spellId = 1248401, expirationTime = world.SECRET } }
    local state = world.ns.State.Read()
    T.eq(world.errors, {})
    T.eq(state.auras[17626].expires, 4600)
    T.eq(state.auras[17538], nil)
    T.eq(state.auraNames["Juju Power"], nil)
    T.eq(state.auraNames["Well Fed"], nil)
    T.eq(state.wellFedName, "Well Fed")
  end)

  T.it("classifies a staff, a mace, a dagger, a shield, a held-in-off-hand and a gun", function()
    local world = World({ items = {
      [1] = { classID = 2, subclassID = 10, equipLoc = "INVTYPE_2HWEAPON" }, [2] = { classID = 2, subclassID = 4 },
      [3] = { classID = 2, subclassID = 15 }, [4] = { classID = 4, subclassID = 6, equipLoc = "INVTYPE_SHIELD" },
      [5] = { classID = 4, subclassID = 0, equipLoc = "INVTYPE_HOLDABLE" }, [6] = { classID = 2, subclassID = 3 },
      [7] = { classID = 2, subclassID = 18 } } })
    local Gear = world.ns.State.Gear
    world.game.gear = { [16] = 1 }
    T.eq(Gear(), { MH = "staff", twoHand = true })
    world.game.gear = { [16] = 2, [17] = 4, [18] = 6 }
    T.eq(Gear(), { MH = "blunt", OH = "shield", ranged = "gun", twoHand = false })
    world.game.gear = { [16] = 3, [17] = 5, [18] = 7 }
    T.eq(Gear(), { MH = "blade", OH = "held", ranged = "bow", twoHand = false })
    world.game.gear = { [16] = 3, [17] = 3 }
    T.eq(Gear(), { MH = "blade", OH = "blade", twoHand = false })
    world.game.gear = {}
    T.eq(Gear(), { twoHand = false })
  end)

  T.it("reads weapon enchants per hand with the time they run out", function()
    local world = World({ weapon = { MH = { ms = 1800000, enchant = 25 } } })
    local state = world.ns.State.Read()
    T.eq(state.weapon.MH, { enchant = 25, expires = 1000 + 1800 })
    T.eq(state.weapon.OH, nil)
  end)

  T.it("reads oil and poison on the same hand apart through C_Item.GetWeaponEnchantInfo", function()
    local world = World({ weaponEnchants = {
      [0] = { { hasEnchant = true, enchantType = 2, timeLeft = 1800000, enchantID = 1643 },
        { hasEnchant = true, enchantType = 3, timeLeft = 600000, enchantID = 323 } },
      [1] = { { hasEnchant = true, enchantType = 3, timeLeft = 900000, enchantID = 2630 } },
      [2] = {} } })
    local weapon = world.ns.State.Read().weapon
    T.eq(weapon.WEAPON_MH, { enchant = 1643, expires = 1000 + 1800 })
    T.eq(weapon.IMBUE_MH, { enchant = 323, expires = 1000 + 600 })
    T.eq(weapon.IMBUE_OH, { enchant = 2630, expires = 1000 + 900 })
    T.eq(weapon.WEAPON_OH, nil)
    T.eq(weapon.MH, nil)
  end)

  T.it("hands out the item's own use spell from the client", function()
    local world = World({ itemSpells = { [13510] = { "Flask of the Titans", 17626 } } })
    local state = world.ns.State.Read()
    T.eq({ state.itemSpell(13510) }, { "Flask of the Titans", 17626 })
    T.eq(state.itemSpell(1), nil)
  end)

  T.it("counts bags and knows engineers", function()
    local world = World({ bags = { [13510] = 2 }, professions = { { name = "Mining", skillLine = 186 },
      { name = "Engineering", skillLine = 202 } } })
    local state = world.ns.State.Read()
    T.eq(state.count(13510), 2)
    T.eq(state.engineer, true)
    world.game.professions = { { name = "Herbalism", skillLine = 182 } }
    T.eq(world.ns.State.Read().engineer, false)
  end)

  T.it("returns nil names for uncached items without erroring", function()
    local world = World({})
    local state = world.ns.State.Read()
    T.eq(state.itemName(13510), nil)
    T.eq(world.errors, {})
  end)

  T.it("reads the shared cooldowns from a carried item of each group", function()
    local world = World({ bags = { [13446] = 1 }, cooldowns = { [13446] = { start = 900, duration = 120 } } })
    T.eq(world.ns.State.Read().cooldown.POTION, { start = 900, duration = 120 })
  end)

  T.it("reads an item's own cooldown, nil when it has none or it is secret", function()
    local world = World({ cooldowns = { [13452] = { start = 998, duration = 3 } } })
    local state = world.ns.State.Read()
    T.eq(state.itemCooldown(13452), { start = 998, duration = 3 })
    T.eq(state.itemCooldown(13510), nil)
    world.game.cooldowns[13452] = { start = world.SECRET, duration = world.SECRET }
    T.eq(state.itemCooldown(13452), nil)
    T.eq(world.errors, {})
  end)

  T.it("hands out the worn pieces' stats for the feral decision", function()
    local world = World({ gear = { [1] = 11, [5] = 12 }, stats = { [11] = { ITEM_MOD_STAMINA_SHORT = 20 },
      [12] = { ITEM_MOD_AGILITY_SHORT = 15 } } })
    T.eq(world.ns.State.Worn(), { { ITEM_MOD_STAMINA_SHORT = 20 }, { ITEM_MOD_AGILITY_SHORT = 15 } })
  end)
end)
