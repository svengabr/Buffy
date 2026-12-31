-- The board, pure: from a game-state snapshot (Game/State.lua) and the player's spec to rows of icons with
-- their status. No WoW calls here; tests/test_board_*.lua drive it with hand-made states.
--
-- state = { now, auras = { [spellID] = { name, expires } }, auraNames = { [name] = { spellID, expires } },
--   count = function(itemID) -> n, weapon = { WEAPON_MH|IMBUE_MH|WEAPON_OH|IMBUE_OH|MH|OH = { enchant, expires } },
--   gear = { MH = "blade"|"blunt"|"staff"|"other"|nil, OH = same|"shield"|"held"|nil, twoHand, ranged = "bow"|"gun"|"other"|nil },
--   ammo = itemID in the ammo slot|nil, usesAmmo = bool|nil (false: the game gives this character no ammo slot),
--   engineer = bool, trueEngineer = bool|nil (the player's own profession while the test mode sets engineer), itemName = function(itemID) -> string|nil, itemSpell = function(itemID) -> name, spellID,
--   wellFedName = string|nil,
--   group = { [class] = true } of the others in the party or raid,
--   cooldown = { POTION|RUNE|EXPLOSIVE = { start, duration } },
--   itemCooldown = function(itemID) -> { start, duration }|nil,
--   known = function(spellID) -> bool (nil: every spell counts as known), spellIcon = function(spellID) -> fileID|nil }
-- An entry of Data/Items.lua with `spells` is cast, not carried (a shaman's weapon imbues): its cell has cast = the
-- highest rank the player knows, and a row waiting for one is "missing", never "ready".
-- opts = { optional = { [rowKey] = true|false (nil: the default, Board.OptionalOn) }, hidden = { [rowKey] = true }, onlyCarried = bool,
--   custom = { [rowKey] = { order, added, removed } } (the player's own changes, Core/Custom.lua) }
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
    if state.usesAmmo == false then return false end
    local ranged = (state.gear or {}).ranged
    if not ((item.ammo == "arrow" and ranged == "bow") or (item.ammo == "bullet" and ranged == "gun")) then
      return false
    end
  end
  return true
end

-- The highest rank of a cast entry the player knows, nil when none
local function KnownRank(item, state)
  for _, spell in ipairs(item.spells) do
    if not state.known or state.known(spell) then return spell end
  end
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

-- The item IDs of a row: its picks, then the items of its groups in group order that land in this row, have
-- their main effect in it (no Owl in an agility + crit row) and keep to the families of the picks. A group
-- marked picksOnly (flasks: the guides name every fitting one) takes no alternatives.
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
  if GROUPS[row.groups[1]].picksOnly then return list end
  for _, group in ipairs(row.groups) do
    for _, id in ipairs(GROUPS[group].order) do
      local item = ITEMS[id]
      local home = hand and row or HomeRow(item, rows)
      -- (a weapon row takes what goes on its hand: a stone's first group is the main hand, the off hand row wants it too)
      local main = hand and group or item.effects[1].group
      if not seen[id] and home == row and Has(row.groups, main)
        and (not families or families[item.family]) then
        list[#list + 1] = id
        seen[id] = true
      end
    end
  end
  return list
end

local function Secret(value)
  return ns.IsSecret ~= nil and ns.IsSecret(value)
end

-- A time to compare, nil when there is none or it is secret
local function Time(value)
  if type(value) ~= "number" or Secret(value) then return nil end
  return value
end

-- What fills each group: { [group] = { item = itemID }|{ classBuff = spellID }|{ buff = name }|{ weapon = hand },
-- with expires }. Items first in group order (the best active one wins), then food names, class buffs,
-- weapon enchants (an enchant Data/Items.lua does not know fills IMBUE_* for rogues and warlocks,
-- WEAPON_* for everyone else).
-- extra (optional): items the player added that Buffy does not know, { items = { [id] = item }, order = { [group] = { id } } };
-- they come after Buffy's own items of the group.
local function Each(list, more)
  local all = {}
  for _, id in ipairs(list) do all[#all + 1] = id end
  for _, id in ipairs(more or {}) do all[#all + 1] = id end
  return all
end

function Board.Occupy(state, class, extra)
  local GROUPS = ns.Data.GROUPS
  local more = extra or {}
  local ITEMS = setmetatable({}, { __index = function(_, id) return ns.Data.ITEMS[id] or (more.items or {})[id] end })
  local occ = {}
  local auras, names = state.auras or {}, state.auraNames or {}
  for group, def in pairs(GROUPS) do
    if def.kind == "buff" then
      for _, id in ipairs(Each(def.order, (more.order or {})[group])) do
        if occ[group] then break end
        -- (the client's own use spell of the item counts too, should it differ from Data/Items.lua)
        local _, clientSpell = nil, nil
        if state.itemSpell then _, clientSpell = state.itemSpell(id) end
        for _, effect in ipairs(ITEMS[id].effects) do
          local aura = (effect.spell and auras[effect.spell]) or (clientSpell and GROUPS[effect.group].kind == "buff" and auras[clientSpell])
          if aura then
            for _, each in ipairs(ITEMS[id].effects) do
              if GROUPS[each.group].kind == "buff" and not occ[each.group] then
                occ[each.group] = { item = id, expires = Time(aura.expires) }
              end
            end
            break
          end
        end
      end
    end
  end
  if not occ.FOOD then
    for _, id in ipairs(GROUPS.FOOD.order) do
      local name = state.itemName and state.itemName(id)
      local aura = name and names[name]
      if aura then
        occ.FOOD = { item = id, expires = Time(aura.expires) }
        break
      end
    end
  end
  if not occ.FOOD and state.wellFedName and names[state.wellFedName] then
    occ.FOOD = { buff = state.wellFedName, expires = Time(names[state.wellFedName].expires) }
  end
  for group, def in pairs(GROUPS) do
    if def.classBuffs and not occ[group] then
      for _, spell in ipairs(def.classBuffs) do
        if auras[spell] then
          occ[group] = { classBuff = spell, expires = Time(auras[spell].expires) }
          break
        end
      end
    end
  end
  local weapon = state.weapon or {}
  -- an enchant of a known kind (Forever's C_Item.GetWeaponEnchantInfo): the item with that enchant ID, else the hand
  for _, group in ipairs({ "WEAPON_MH", "WEAPON_OH", "IMBUE_MH", "IMBUE_OH" }) do
    local enchant = weapon[group]
    if enchant then
      local holder = { weapon = GROUPS[group].hand, expires = Time(enchant.expires) }
      for _, id in ipairs(GROUPS[group].order) do
        local item = ITEMS[id]
        -- (which imbue a shaman cast shows in the enchant's picture: the spell's own)
        local cast = item.spells and item.classes[class] and enchant.icon and state.spellIcon
          and state.spellIcon(item.spells[1]) == enchant.icon
        if cast or (item.enchant ~= nil and item.enchant == enchant.enchant) then holder.item, holder.weapon = id, nil end
      end
      occ[group] = holder
    end
  end
  -- one enchant per hand (the older API): its item if known, else IMBUE_* for rogues and warlocks, WEAPON_* else
  for _, hand in ipairs({ "MH", "OH" }) do
    local enchant = weapon[hand]
    if enchant then
      local found
      for id, item in pairs(ns.Data.ITEMS) do
        if item.enchant ~= nil and item.enchant == enchant.enchant then
          for _, effect in ipairs(item.effects) do
            if GROUPS[effect.group].hand == hand then found = { group = effect.group, item = id } end
          end
        end
      end
      if found then
        occ[found.group] = { item = found.item, expires = Time(enchant.expires) }
      else
        local kind = (class == "ROGUE" or class == "WARLOCK") and "IMBUE_" or "WEAPON_"
        occ[kind .. hand] = { weapon = hand, expires = Time(enchant.expires) }
      end
    end
  end
  return occ
end

-- The state of one icon: active, ready (in the bags and filling a free group of its row), partial (some of
-- its groups held by another), taken (its own row's groups held by another), clash (everything held by others,
-- part of it outside its row)
local function Judge(cell, item, row, occ)
  cell.partial, cell.taken, cell.clash, cell.ready, cell.active = {}, {}, {}, false, false
  local rowFree, outside = 0, {}
  for _, effect in ipairs(item.effects) do
    local group = effect.group
    local inRow = Has(row.groups, group)
    -- a weapon group of the other hand is where else the item could go, not a second effect of it
    local otherHand = ns.Data.GROUPS[group].hand ~= nil and not inRow
    local holder = not otherHand and occ[group] or nil
    if otherHand then
      -- (nothing to judge)
    elseif holder and holder.item == item.id then
      cell.active = true
      cell.expires = holder.expires
    elseif holder then
      if inRow then cell.taken[#cell.taken + 1] = holder else outside[#outside + 1] = holder end
      cell.partial[#cell.partial + 1] = group
    elseif inRow then
      rowFree = rowFree + 1
    end
  end
  if cell.active then
    cell.partial, cell.taken = {}, {}
  elseif rowFree > 0 then
    cell.taken = {}
    cell.ready = cell.count > 0
  else
    cell.partial = {}
    if #outside > 0 then cell.clash = outside end
  end
end

-- Row status: stock rows (potions, runes, explosives, ammo: nothing to keep up) are "stocked" while anything
-- is carried; buff and weapon rows "active" when every group is held, "ready" when a carried icon would fill a
-- free one; "missing" otherwise
local function Status(row, occ, state, class)
  local def = ns.Data.GROUPS[row.groups[1]]
  row.status = "missing"
  if def.kind == "stock" then
    row.cooldown = def.cooldown and (state.cooldown or {})[def.cooldown] or nil
    for _, cell in ipairs(row.cells) do
      if cell.count > 0 then row.status = "stocked" end
      -- (ammo: the one in the ammo slot is up)
      if ns.Data.GROUPS.AMMO == def and cell.id == state.ammo and cell.count > 0 then cell.active = true end
    end
    -- better ammo in the bags than in the slot, or none in it (one Buffy does not know: the player's choice;
    -- warriors and rogues only pull with it: any will do)
    if ns.Data.GROUPS.AMMO == def then
      for j, cell in ipairs(row.cells) do
        if cell.active then break end
        if cell.count > 0 then row.load = row.load or j end
      end
      local loaded = false
      for _, cell in ipairs(row.cells) do loaded = loaded or cell.active == true end
      if state.ammo and (not loaded or class ~= "HUNTER") then row.load = nil end
    end
    return row
  end
  local held = true
  for _, group in ipairs(row.groups) do
    local holder = occ[group]
    if holder then
      row.occupant = row.occupant or holder
      if holder.expires and (not row.expires or holder.expires < row.expires) then row.expires = holder.expires end
    else
      held = false
    end
  end
  if held then
    row.status = "active"
  else
    for _, cell in ipairs(row.cells) do
      if cell.ready and not cell.cast then row.status = "ready" end
    end
  end
  return row
end

-- Which icon of a row asks to be used: the first carried one when the row is ready, the first when it is missing;
-- nil when nothing does
function Board.Wanted(row)
  if row.status == "ready" then
    for j, cell in ipairs(row.cells) do if cell.count > 0 and cell.ready then return j end end
    for j, cell in ipairs(row.cells) do if cell.count > 0 then return j end end
  elseif row.status == "missing" then
    return 1
  end
  return row.load -- (ammo to put in the slot)
end

-- The cooldown on an icon: the item's own when it is carried (buff items have one too: 3 seconds between two
-- elixirs), the row's shared one on potions and the like that are not
local function CellCooldown(cell, row, state)
  if cell.cast then return nil end
  if cell.count == 0 or not state.itemCooldown then return row.cooldown end
  for _, id in ipairs({ cell.id, unpack((ns.Data.ITEMS[cell.id] or {}).alt or {}) }) do
    if (state.count(id) or 0) > 0 then return state.itemCooldown(id) end
  end
end

-- Whether somebody in the group, or the player, brings the class buff of this stat
local function Provided(group, state, class)
  local by = ns.Data.GROUPS[group].buffedBy
  return by ~= nil and (by == class or (state.group or {})[by] == true)
end

-- Whether an elixir of this stat is worth it: nobody in the group buffs it, and nobody from outside has
local function Lacking(group, state, class, occ)
  return not Provided(group, state, class) and not (occ[group] and occ[group].classBuff)
end

-- The 2% crit row: first the elixirs whose other stat nobody buffs. Spirit before Intellect: next to Sages or Whale
-- goes Greater Intellect (25 of each), next to Owl only Greater Spirit (18).
local function CritFirst(cells, state, class, occ, ITEMS)
  local sorted, rest = {}, cells
  for _, group in ipairs({ "SPIRIT", "INTELLECT" }) do
    if Lacking(group, state, class, occ) then
      local left = {}
      for _, cell in ipairs(rest) do
        local list = ITEMS[cell.id].effects[1].group == group and sorted or left
        list[#list + 1] = cell
      end
      rest = left
    end
  end
  for _, cell in ipairs(rest) do sorted[#sorted + 1] = cell end
  return sorted
end

-- The Intellect row when the Spirit is missing too: the crit then comes with the Spirit, so Owl goes last
local function CritLast(cells, ITEMS)
  local plain, crit = {}, {}
  for _, cell in ipairs(cells) do
    local second = ITEMS[cell.id].effects[2]
    local list = second and second.group == "CRIT" and crit or plain
    list[#list + 1] = cell
  end
  for _, cell in ipairs(crit) do plain[#plain + 1] = cell end
  return plain
end

-- Whether an optional row is on: what the player chose, else on for engineers where it is about their profession
function Board.OptionalOn(rowKey, optional, engineer)
  local chosen = (optional or {})[rowKey]
  if chosen ~= nil then return chosen == true end
  return engineer == true and ns.Data.ENGINEER_ROWS[rowKey] == true
end

function Board.Build(state, specKey, opts)
  local spec = ns.Data.SPECS[specKey]
  if not spec then return {} end
  opts = opts or {}
  local optional, hidden, custom = opts.optional or {}, opts.hidden or {}, opts.custom or {}
  local GROUPS = ns.Data.GROUPS
  local engineer = state.trueEngineer
  if engineer == nil then engineer = state.engineer end
  -- items the player added that Buffy does not know: one effect per row they were added to, that row's first group
  -- (for a buff the client's use spell tells when it is up; a stone put on both hands fills either)
  local own = { items = {}, order = {} }
  for _, row in ipairs(spec.rows) do
    for _, id in ipairs((custom[row.key] or {}).added or {}) do
      if not ns.Data.ITEMS[id] then
        local group = row.groups[1]
        own.items[id] = own.items[id] or { id = id, effects = {}, own = true }
        table.insert(own.items[id].effects, { group = group })
        own.order[group] = own.order[group] or {}
        table.insert(own.order[group], id)
      end
    end
  end
  local ITEMS = setmetatable({}, { __index = function(_, id) return ns.Data.ITEMS[id] or own.items[id] end })
  local occ = Board.Occupy(state, spec.class, own)
  local result = {}
  for _, row in ipairs(spec.rows) do
    local hand = HandOf(row)
    local shown = not hidden[row.key] and (not row.optional or Board.OptionalOn(row.key, optional, engineer))
    if shown and hand and not HandArmed(hand, state.gear or {}) then shown = false end
    if Provided(row.groups[1], state, spec.class) then shown = false end
    if shown then
      local cells = {}
      local mine = custom[row.key] or {}
      -- wanted: added by the player, shown whatever the filters say; added: not among Buffy's own for the row
      local removed, ids, added, wanted = mine.removed or {}, Candidates(row, spec.rows), {}, {}
      for _, id in ipairs(mine.added or {}) do
        local known = false
        for _, each in ipairs(ids) do if each == id then known = true end end
        if not known then ids[#ids + 1] = id end
        added[id], wanted[id] = not known or nil, true
      end
      for _, id in ipairs(ids) do
        local item = ITEMS[id]
        local rank = item.spells and KnownRank(item, state)
        if not removed[id] and (wanted[id] or Fits(item, row, spec.class, state)) and (rank or not item.spells) then
          local count = rank and 1 or 0
          if not rank then
            for _, each in ipairs({ id, unpack(item.alt or {}) }) do count = count + (state.count(each) or 0) end
          end
          local cell = { id = id, count = count, cast = rank or nil }
          if GROUPS[row.groups[1]].kind ~= "stock" then Judge(cell, item, row, occ) end
          if added[id] then cell.own = true end
          local later = item.later or (item.ezThro and state.engineer)
          if not later or count > 0 or cell.active or wanted[id] then cells[#cells + 1] = cell end
        end
      end
      if mine.order and #mine.order > 0 then
        cells = ns.Custom.Sort(cells, mine.order)
      else
        if row.key == "CRIT" then cells = CritFirst(cells, state, spec.class, occ, ITEMS) end
        if row.key == "INTELLECT" and Lacking("SPIRIT", state, spec.class, occ) then cells = CritLast(cells, ITEMS) end
      end
      if #cells > 0 then
        if opts.onlyCarried then
          local carried = {}
          for _, cell in ipairs(cells) do
            if cell.count > 0 or cell.active then carried[#carried + 1] = cell end
          end
          cells = carried
        end
        local built = Status({ key = row.key, groups = row.groups, cells = cells }, occ, state, spec.class)
        for _, cell in ipairs(cells) do cell.cooldown = CellCooldown(cell, built, state) end
        result[#result + 1] = built
      end
    end
  end
  return result
end
