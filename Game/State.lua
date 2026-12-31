-- A snapshot of what Core/Board.lua needs from the game: auras, bags, weapon enchants, gear, profession,
-- shared cooldowns. Every value that may be secret in an instance is checked before it is used.
local _, ns = ...

local State = {}
ns.State = State

local function Api(space, name)
  local t = rawget(_G, space)
  return type(t) == "table" and type(t[name]) == "function" and t[name] or nil
end

local function Now()
  return ns.Try(rawget(_G, "GetTime")) or 0
end

-- The buffs of a unit (the player, or a member of the raid: Game/Raid.lua): by spell ID and by name; an aura with any
-- secret field is left out, the third value counts those
function State.Auras(unit)
  local byId, byName, hidden = {}, {}, 0
  local get = Api("C_UnitAuras", "GetBuffDataByIndex")
  if not get then return byId, byName, hidden end
  for i = 1, 255 do
    local aura = ns.Try(get, unit, i)
    if type(aura) ~= "table" then break end
    local name, id, expires, icon = aura.name, aura.spellId, aura.expirationTime, aura.icon
    if ns.AnySecret(name, id, expires) then
      hidden = hidden + 1
    else
      if ns.IsSecret(icon) then icon = nil end
      local entry = { name = name, spellID = id, icon = icon, expires = type(expires) == "number" and expires > 0 and expires or nil }
      if type(id) == "number" then byId[id] = entry end
      if type(name) == "string" then byName[name] = entry end
    end
  end
  return byId, byName, hidden
end

-- Weapon subclasses (classID 2)
local BLADE = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [13] = true, [15] = true }
local BLUNT = { [4] = true, [5] = true }
local BOW = { [2] = true, [18] = true }
local GUN = { [3] = true }

local function Info(slot)
  local id = ns.Try(rawget(_G, "GetInventoryItemID"), "player", slot)
  if type(id) ~= "number" then return nil end
  local _, _, _, equipLoc, _, classID, subclassID = ns.Try(Api("C_Item", "GetItemInfoInstant"), id)
  return classID, subclassID, equipLoc
end

local function WeaponKind(classID, subclassID)
  if classID ~= 2 then return nil end
  if subclassID == 10 then return "staff" end
  if BLADE[subclassID] then return "blade" end
  if BLUNT[subclassID] then return "blunt" end
  return "other"
end

-- { MH = kind, OH = kind|"shield"|"held", ranged = "bow"|"gun"|"other", twoHand }: kind "blade", "blunt",
-- "staff" or "other"; a slot that is empty (or not yet known to the client) is nil
function State.Gear()
  local gear = { twoHand = false }
  local classID, subclassID, equipLoc = Info(16)
  gear.MH = WeaponKind(classID, subclassID)
  gear.twoHand = gear.MH ~= nil and equipLoc == "INVTYPE_2HWEAPON"
  classID, subclassID, equipLoc = Info(17)
  if classID == 4 and subclassID == 6 then
    gear.OH = "shield"
  elseif equipLoc == "INVTYPE_HOLDABLE" then
    gear.OH = "held"
  else
    gear.OH = WeaponKind(classID, subclassID)
  end
  classID, subclassID = Info(18)
  if classID == 2 then gear.ranged = BOW[subclassID] and "bow" or GUN[subclassID] and "gun" or "other" end
  return gear
end

-- The item in the ammo slot (0)
local function Ammo()
  local id = ns.Try(rawget(_G, "GetInventoryItemID"), "player", 0)
  if ns.IsSecret(id) or type(id) ~= "number" or id == 0 then return nil end
  return id
end

-- Whether the character has an ammo slot at all, nil when the client does not tell
local function UsesAmmo()
  local uses = ns.Try(rawget(_G, "UnitUsesAmmo"), "player")
  if ns.IsSecret(uses) or type(uses) ~= "boolean" then return nil end
  return uses
end

-- Temporary weapon enchants. Forever's C_Item.GetWeaponEnchantInfo(slot) lists every enchant of a weapon with
-- its type (2 temporary: oil or stone; 3 imbue: poison, spellstone, imbue scroll, shaman imbue): keyed by group then
-- ({ WEAPON_MH = { enchant, expires, icon }, IMBUE_MH = ... }). The older global (one per hand) gives MH and OH,
-- and Core/Board.lua guesses the group. The second value counts the enchants the game hides.
local IMBUE = 3
local function Weapon(now)
  local weapon, hidden = {}, 0
  local list = Api("C_Item", "GetWeaponEnchantInfo")
  if list then
    for slot, hand in pairs({ [0] = "MH", [1] = "OH" }) do
      for _, info in ipairs(ns.Try(list, slot) or {}) do
        if type(info) ~= "table" then info = {} end
        local icon = info.enchantIconID
        if ns.IsSecret(icon) then icon = nil end
        if ns.AnySecret(info.hasEnchant, info.enchantType, info.timeLeft, info.enchantID) then
          hidden = hidden + 1
        elseif info.hasEnchant then
          local group = (info.enchantType == IMBUE and "IMBUE_" or "WEAPON_") .. hand
          weapon[group] = { enchant = info.enchantID, icon = icon,
            expires = type(info.timeLeft) == "number" and now + info.timeLeft / 1000 or nil }
        end
      end
    end
    return weapon, hidden
  end
  local hasMH, mhMs, _, mhID, hasOH, ohMs, _, ohID = ns.Try(rawget(_G, "GetWeaponEnchantInfo"))
  if ns.AnySecret(hasMH, mhMs, mhID, hasOH, ohMs, ohID) then return weapon, 1 end
  if hasMH then
    weapon.MH = { enchant = mhID, expires = type(mhMs) == "number" and now + mhMs / 1000 or nil }
  end
  if hasOH then
    weapon.OH = { enchant = ohID, expires = type(ohMs) == "number" and now + ohMs / 1000 or nil }
  end
  return weapon, hidden
end

-- Engineering (skill line 202): the profession list has holes (Forever hands out nil for each missing one)
function State.Engineer()
  local getProfessions, getInfo = rawget(_G, "GetProfessions"), rawget(_G, "GetProfessionInfo")
  if not (getProfessions and getInfo) then return false end
  local list = { n = 0 }
  local function Collect(...)
    list.n = select("#", ...)
    for i = 1, list.n do list[i] = (select(i, ...)) end
  end
  Collect(ns.Try(getProfessions))
  for i = 1, list.n do
    if list[i] then
      local name, _, _, _, _, _, skillLine = ns.Try(getInfo, list[i])
      if skillLine == 202 or name == "Engineering" or name == "Ingenieurskunst" then return true end
    end
  end
  return false
end

-- The item's use spell from the client (name, spellID), cached once the client knows it
local spellCache = {}
function State.ItemSpell(id)
  local known = spellCache[id]
  if known then return known[1], known[2] end
  local name, spellID = ns.Try(Api("C_Item", "GetItemSpell"), id)
  if ns.AnySecret(name, spellID) then return nil end
  if name or spellID then spellCache[id] = { name, spellID } end
  return name, spellID
end

-- Asks the client to load the food items: Forever names a food buff after its dish, and Core/Board.lua finds
-- it by the item's name, which the client only knows once the item is loaded
function State.Prime()
  local request = Api("C_Item", "RequestLoadItemDataByID")
  if not request then return end
  for _, id in ipairs(ns.Data.GROUPS.FOOD.order) do ns.Try(request, id) end
end

local function Count(id)
  return ns.Try(Api("C_Item", "GetItemCount"), id, false, true) or 0
end

-- An item's cooldown as the client has it: its own, one it shares with others (elixirs 3 seconds, potions 2
-- minutes) or the global one; nil when there is none
local function ItemCooldown(id)
  local start, duration = ns.Try(Api("C_Container", "GetItemCooldown"), id)
  if ns.AnySecret(start, duration) or type(start) ~= "number" or type(duration) ~= "number" then return nil end
  return duration > 0 and { start = start, duration = duration } or nil
end

-- Whether the player knows a spell (this very rank)
local function Known(spell)
  return ns.Try(Api("C_SpellBook", "IsSpellKnown"), spell) == true
    or ns.Try(Api("C_SpellBook", "IsSpellInSpellBook"), spell) == true
end

-- The shared cooldown of each stock group, read from the first carried item of the group
local function Cooldowns()
  local result = {}
  for _, group in ipairs({ "POTION", "RUNE", "EXPLOSIVE" }) do
    for _, id in ipairs(ns.Data.GROUPS[group].order) do
      if Count(id) > 0 then
        result[group] = ItemCooldown(id)
        break
      end
    end
  end
  return result
end

-- The classes of the others in the party or raid (who brings Arcane Intellect or Divine Spirit)
local function Group()
  local classes = {}
  local raid = ns.Try(rawget(_G, "IsInRaid")) == true
  local n = ns.Try(rawget(_G, "GetNumGroupMembers"))
  if ns.AnySecret(n) or type(n) ~= "number" then return classes end
  for i = 1, raid and n or n - 1 do -- (party units leave the player out, raid units do not)
    local unit = (raid and "raid" or "party") .. i
    local _, class = ns.Try(rawget(_G, "UnitClass"), unit)
    if not ns.AnySecret(class) and type(class) == "string" and ns.Try(rawget(_G, "UnitIsUnit"), unit, "player") ~= true then
      classes[class] = true
    end
  end
  return classes
end

-- The player's buffs and weapon enchants. In a fight the game can hide them: then those of the last full look (at
-- the latest on the pull, State.Remember) fill the gaps until they run out, and the fourth value is true.
local memory
local function Upkeep(now)
  local byId, byName, hiddenAuras = State.Auras("player")
  local weapon, hiddenEnchants = Weapon(now)
  if hiddenAuras + hiddenEnchants == 0 then
    memory = { byId, byName, weapon }
    return byId, byName, weapon, false
  end
  local function Fill(list, old)
    for key, entry in pairs(old) do
      if list[key] == nil and (not entry.expires or entry.expires > now) then list[key] = entry end
    end
  end
  if memory then
    if hiddenAuras > 0 then
      Fill(byId, memory[1])
      Fill(byName, memory[2])
    end
    if hiddenEnchants > 0 then Fill(weapon, memory[3]) end
  end
  return byId, byName, weapon, memory ~= nil
end

function State.Remember() Upkeep(Now()) end

function State.Read()
  local now = Now()
  local byId, byName, weapon, remembered = Upkeep(now)
  return {
    now = now,
    remembered = remembered,
    auras = byId,
    auraNames = byName,
    count = Count,
    weapon = weapon,
    gear = State.Gear(),
    ammo = Ammo(),
    usesAmmo = UsesAmmo(),
    engineer = State.Engineer(),
    group = Group(),
    itemName = function(id) return ns.Try(Api("C_Item", "GetItemNameByID"), id) end,
    itemSpell = State.ItemSpell,
    wellFedName = ns.Try(Api("C_Spell", "GetSpellName"), 19705),
    cooldown = Cooldowns(),
    itemCooldown = ItemCooldown,
    known = Known,
    spellIcon = function(id) return ns.Try(Api("C_Spell", "GetSpellTexture"), id) end,
  }
end

-- The worn pieces' stats (feral cat or bear, Core/Spec.lua) of the player or of an inspected unit
function State.Worn(unit)
  local list = {}
  local getStats = Api("C_Item", "GetItemStats") or rawget(_G, "GetItemStats")
  if not getStats then return list end
  for slot = 1, 19 do
    local link = ns.Try(rawget(_G, "GetInventoryItemLink"), unit or "player", slot)
    if link then
      local stats = ns.Try(getStats, link)
      if type(stats) == "table" then list[#list + 1] = stats end
    end
  end
  return list
end
