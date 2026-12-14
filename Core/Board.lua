-- The board, pure: from a game-state snapshot (Game/State.lua) and the player's spec to rows of icons with
-- their status. No WoW calls here; tests/test_board_*.lua drive it with hand-made states.
--
-- state = { now, auras = { [spellID] = { name, expires } }, auraNames = { [name] = { spellID, expires } },
--   count = function(itemID) -> n, weapon = { MH = { enchant, expires }|nil, OH = ... },
--   gear = { MH = "blade"|"blunt"|"staff"|"other"|nil, OH = same|"shield"|"held"|nil, twoHand, ranged = "bow"|"gun"|"other"|nil },
--   engineer = bool, itemName = function(itemID) -> string|nil, wellFedName = string|nil,
--   cooldown = { POTION|RUNE|EXPLOSIVE = { start, duration } } }
-- opts = { optional = { [rowKey] = true }, hidden = { [rowKey] = true }, onlyCarried = bool }
local _, ns = ...

local Board = {}
ns.Board = Board

local WEAPON_KINDS = { blade = true, blunt = true, staff = true, other = true }

local function Has(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

-- The hand a row is for ("MH", "OH"), nil for rows that are not about a weapon
local function HandOf(row)
  return ns.Data.GROUPS[row.groups[1]].hand
end

-- Whether the player's gear has a weapon in the row's hand
local function HandArmed(hand, gear)
  if hand == "MH" then return gear.MH ~= nil end
  return WEAPON_KINDS[gear.OH or ""] == true and not gear.twoHand
end

local function WeaponFits(item, hand, gear)
  local kind = item.weapon
  if not kind then return true end
  local worn = gear[hand]
  if kind == "staff" then return worn == "staff" end
  if kind == "blunt" then return worn == "blunt" or worn == "staff" end
  return worn == kind
end

-- Whether item may show in row for this class and gear (not yet which row it belongs to)
local function Fits(item, row, class, state)
  if item.classes and not item.classes[class] then return false end
  if item.noClasses and item.noClasses[class] then return false end
  if item.engineer and not state.engineer then return false end
  if (row.key == "SITUATIONAL") ~= (item.situational == true) and Has(row.groups, "POTION") then return false end
  local hand = HandOf(row)
  if hand then
    if item.hands and not item.hands[hand] then return false end
    if not WeaponFits(item, hand, state.gear or {}) then return false end
  end
  if item.ammo then
    local ranged = (state.gear or {}).ranged
    if not ((item.ammo == "arrow" and ranged == "bow") or (item.ammo == "bullet" and ranged == "gun")) then
      return false
    end
  end
  return true
end

-- The row an item lands in for a spec: the row whose picks name it, else the row covering its main group,
-- else the first row covering any of its groups. Weapon rows are per hand: the caller asks per row.
local function HomeRow(item, rows)
  for _, row in ipairs(rows) do
    if Has(row.picks, item.id) then return row end
  end
  local main = item.effects[1].group
  for _, row in ipairs(rows) do
    if Has(row.groups, main) then return row end
  end
  for _, row in ipairs(rows) do
    for _, effect in ipairs(item.effects) do
      if Has(row.groups, effect.group) then return row end
    end
  end
end

-- The item IDs of a row: its picks, then the items of its groups in group order that land in this row and
-- keep to the families of the picks
local function Candidates(row, rows)
  local ITEMS, GROUPS = ns.Data.ITEMS, ns.Data.GROUPS
  local list, seen, families = {}, {}, nil
  for _, id in ipairs(row.picks) do
    list[#list + 1] = id
    seen[id] = true
    local family = ITEMS[id].family
    if family then
      families = families or {}
      families[family] = true
    end
  end
  local hand = HandOf(row)
  for _, group in ipairs(row.groups) do
    for _, id in ipairs(GROUPS[group].order) do
      local item = ITEMS[id]
      local home = hand and row or HomeRow(item, rows)
      if not seen[id] and home == row and (not families or families[item.family]) then
        list[#list + 1] = id
        seen[id] = true
      end
    end
  end
  return list
end

function Board.Build(state, specKey, opts)
  local spec = ns.Data.SPECS[specKey]
  if not spec then return {} end
  opts = opts or {}
  local optional, hidden = opts.optional or {}, opts.hidden or {}
  local ITEMS = ns.Data.ITEMS
  local result = {}
  for _, row in ipairs(spec.rows) do
    local hand = HandOf(row)
    local shown = not hidden[row.key] and (not row.optional or optional[row.key])
    if shown and hand and not HandArmed(hand, state.gear or {}) then shown = false end
    if shown then
      local cells = {}
      for _, id in ipairs(Candidates(row, spec.rows)) do
        local item = ITEMS[id]
        if Fits(item, row, spec.class, state) then
          local count = 0
          for _, each in ipairs({ id, unpack(item.alt or {}) }) do count = count + (state.count(each) or 0) end
          cells[#cells + 1] = { id = id, count = count }
        end
      end
      if #cells > 0 then
        if opts.onlyCarried then
          local carried = {}
          for _, cell in ipairs(cells) do
            if cell.count > 0 or cell.active then carried[#carried + 1] = cell end
          end
          cells = carried
        end
        result[#result + 1] = { key = row.key, groups = row.groups, cells = cells, status = "missing" }
      end
    end
  end
  return result
end
