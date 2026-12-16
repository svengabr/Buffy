-- The raid check, pure: from the members of the raid with their buffs (Game/Raid.lua) and what the raid leader asks for
-- to rows, gaps and chat lines. No WoW calls here; tests/test_raid.lua drives it with made-up members.
--
-- member = { name, full = name as a whisper needs it, class, group = 1-8, online, readable = its buffs could be read,
--   far = the client says it is out of sight,
--   answer = "yes"|"no"|"wait"|nil, spec = specKey|nil, auras = { [spellID] = { name, expires, icon } }, auraNames = { [name] = same } }
-- opts = { now, rule = { flask, food = bool, elixirs = n }, spellName = function(spellID), itemName, itemSpell, wellFedName
--   (as in Core/Board.lua), foodIcon = the icon of Well Fed }
local _, ns = ...

local Raid = {}
ns.Raid = Raid

Raid.SOON = { buff = 600, flask = 600, food = 300, elixir = 300 } -- seconds left that count as running out
Raid.CHAT_MAX = 255
local MANA = { DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true, SHAMAN = true, WARLOCK = true }
-- buffs of their own column, or none at all: everything else that is a buff is an elixir
local NO_ELIXIR = { FLASK = true, FOOD = true, CHILI = true, ALCOHOL = true, BLASTED = true, SCROLL = true }
Raid.OWN = { "FLASK", "FOOD", "ELIXIRS" }
local OWN = { FLASK = true, FOOD = true, ELIXIRS = true }

local function Buff(key)
  for _, buff in ipairs(ns.Data.RAID_BUFFS) do if buff.key == key then return buff end end
end
Raid.Buff = Buff

-- The aura of member that one of spells gives: by ID, else by name (the ranks of a spell share it)
local function Find(member, spells, spellName)
  for _, id in ipairs(spells) do
    local name = spellName and spellName(id)
    local aura = member.auras[id] or (name and member.auraNames[name])
    if aura then return aura end
  end
end

local function Soon(expires, now, limit)
  return expires ~= nil and expires - now < limit
end

-- Whether a member wants a blessing: all want Kings, the others go by the role of the spec, or by the class until the
-- spec is known (a paladin, shaman or druid is taken for a healer then)
local PHYSICAL_ROLE = { TANK = true, MELEE = true, RANGED = true }
local PHYSICAL_CLASS = { WARRIOR = true, ROGUE = true, HUNTER = true }
function Raid.Wants(member, kind)
  if not kind.use or ns.Data.BLESSINGS_ALL[member.spec or ""] then return true end
  local spec = ns.Data.SPECS[member.spec or ""]
  local physical = PHYSICAL_CLASS[member.class] == true
  if spec then physical = PHYSICAL_ROLE[spec.role] == true end
  return (kind.use == "physical") == physical
end

-- Buffs of which a member wants some (the blessings): the wanted ones each in their place, then others that are up.
-- up counts the wanted ones only: Might does nothing for a warlock
local function Kinds(member, buff, opts)
  local entry, others = { up = 0, most = 0, slots = {} }, {}
  for _, kind in ipairs(buff.kinds) do
    local aura = Find(member, kind, opts.spellName)
    local slot = { id = kind[1], up = aura ~= nil }
    if aura then
      slot.expires, slot.soon = aura.expires, Soon(aura.expires, opts.now, Raid.SOON.buff)
    else
      slot.missing = false
    end
    if Raid.Wants(member, kind) then
      entry.slots[#entry.slots + 1] = slot
      entry.most = entry.most + 1
      if aura then
        entry.up = entry.up + 1
        if aura.expires and (not entry.expires or aura.expires < entry.expires) then entry.expires = aura.expires end
      end
    elseif aura then
      others[#others + 1] = slot
    end
  end
  for _, slot in ipairs(others) do entry.slots[#entry.slots + 1] = slot end
  return entry
end

-- The class buffs of a member: { [key] = { up, expires, soon, slots = { { id, up, expires, soon, missing } } (blessings) } };
-- expires: the first to run out. Also those nobody in the raid can cast: they come from outside.
local function ClassBuffs(member, opts)
  local buffs = {}
  for _, buff in ipairs(ns.Data.RAID_BUFFS) do
    if buff.kinds then
      buffs[buff.key] = Kinds(member, buff, opts)
    elseif not buff.mana or MANA[member.class] then
      local aura = Find(member, buff.spells, opts.spellName)
      buffs[buff.key] = { up = aura and 1 or 0, expires = aura and aura.expires }
    end
    local entry = buffs[buff.key]
    if entry then entry.soon = Soon(entry.expires, opts.now, Raid.SOON.buff) end
  end
  return buffs
end

local function Holder(occupant, now, limit)
  if not occupant then return nil end
  return { item = occupant.item, buff = occupant.buff, expires = occupant.expires, soon = Soon(occupant.expires, now, limit) }
end

-- Food whose name Data/Items.lua does not know: the buff with the icon of Well Fed
local function UnknownFood(member, icon)
  if not icon then return nil end
  for name, aura in pairs(member.auraNames) do
    if aura.icon == icon then return { buff = name, expires = aura.expires } end
  end
end

-- The elixirs of a member: cells in the row order of the spec, each { row, item, expires, soon } or { row, missing }
-- (missing: one of those still asked for); how many different ones count; what is up beyond the spec's rows.
-- Without a spec every elixir counts.
local function Elixirs(member, occ, present, wanted, now)
  local GROUPS, ORDER = ns.Data.GROUPS, ns.Data.ROW_ORDER
  local spec = ns.Data.SPECS[member.spec or ""]
  local cells, seen, up, extra = {}, {}, 0, {}
  local function Take(group, row)
    local occupant = occ[group]
    if not (occupant and occupant.item) or seen[occupant.item] then return nil end
    seen[occupant.item] = true
    local cell = Holder(occupant, now, Raid.SOON.elixir)
    cell.row = row
    return cell
  end
  for _, row in ipairs(spec and spec.rows or {}) do
    local def = GROUPS[row.groups[1]]
    if def.kind == "buff" and not NO_ELIXIR[row.groups[1]] and not row.optional and not (def.buffedBy and present[def.buffedBy]) then
      local cell
      for _, group in ipairs(row.groups) do cell = cell or Take(group, row.key) end
      if cell then up = up + 1 end
      cells[#cells + 1] = cell or { row = row.key, missing = false }
    end
  end
  for _, key in ipairs(ORDER) do
    if GROUPS[key] and GROUPS[key].kind == "buff" and not NO_ELIXIR[key] then
      local cell = Take(key, key)
      if cell and spec then
        extra[#extra + 1] = cell
      elseif cell then
        up = up + 1
        cells[#cells + 1] = cell
      end
    end
  end
  local open = math.max(0, wanted - up)
  for _, cell in ipairs(cells) do
    if not cell.item and open > 0 then cell.missing, open = true, open - 1 end
  end
  while not spec and open > 0 do
    cells[#cells + 1] = { missing = true }
    open = open - 1
  end
  return cells, up, extra
end

local function JudgeMember(member, present, opts)
  local rule, now = opts.rule or {}, opts.now
  local row = { name = member.name, full = member.full or member.name, class = member.class, group = member.group or 1,
    unit = member.unit, spec = member.spec, online = member.online ~= false, answer = member.answer, gaps = {}, soon = {} }
  row.readable = row.online and member.readable ~= false
  row.far = member.far == true
  if not row.readable then return row end
  row.buffs = ClassBuffs(member, opts)
  local occ = ns.Board.Occupy({ auras = member.auras, auraNames = member.auraNames, itemName = opts.itemName,
    itemSpell = opts.itemSpell, wellFedName = opts.wellFedName }, member.class)
  row.flask = Holder(occ.FLASK, now, Raid.SOON.flask)
  row.food = Holder(occ.FOOD or UnknownFood(member, opts.foodIcon), now, Raid.SOON.food)
  row.drink = Holder(occ.ALCOHOL, now, 0)
  row.elixirs, row.up, row.extra = Elixirs(member, occ, present, rule.elixirs or 0, now)
  for _, key in ipairs({ "CHILI", "BLASTED" }) do
    if occ[key] then row.extra[#row.extra + 1] = Holder(occ[key], now, 0) end
  end
  return row
end

-- What row lacks and what runs out, class buffs first. seen: the buffs somebody in the raid has; want: how many of each
-- the classes in the raid can give (nothing is asked for that nobody there can cast)
local function Gaps(row, seen, want, rule)
  local function Gap(key, up, wanted) row.gaps[#row.gaps + 1] = { key = key, up = up, want = wanted } end
  local function Late(key, holder) if holder and holder.soon then row.soon[#row.soon + 1] = { key = key, expires = holder.expires } end end
  for _, buff in ipairs(ns.Data.RAID_BUFFS) do
    local entry = row.buffs[buff.key]
    if entry then
      entry.want = (not buff.seen or seen[buff.key]) and math.min(want[buff.key] or 0, entry.most or 1) or 0
      local open = entry.want - entry.up
      for _, slot in ipairs(entry.slots or {}) do
        if not slot.up and open > 0 then slot.missing, open = true, open - 1 end
      end
      if entry.up < entry.want then Gap(buff.key, entry.up, entry.want) else Late(buff.key, entry) end
    end
  end
  if rule.flask then if row.flask then Late("FLASK", row.flask) else Gap("FLASK", 0, 1) end end
  if rule.food then if row.food then Late("FOOD", row.food) else Gap("FOOD", 0, 1) end end
  if row.up < (rule.elixirs or 0) then Gap("ELIXIRS", row.up, rule.elixirs) end
end

-- -> { rows = { { name, full, class, group, unit, spec, online, readable, answer, buffs, flask, food, drink, elixirs, up, extra,
--      gaps = { { key, up, want } }, soon = { { key, expires } } } } (in the order of members),
--      columns = { every class buff key }, casters = { [key] = { name } }, missing = { [key] = { row } }, ready, total, gaps = rows with any,
--      names = { [spellID] = name } of the blessings }
function Raid.Judge(members, opts)
  local present, want, seen = {}, {}, {}
  local result = { rows = {}, columns = {}, casters = {}, missing = {}, ready = 0, total = #members, gaps = 0, names = {} }
  local count = {}
  for _, member in ipairs(members) do
    if member.online ~= false then
      present[member.class] = true
      count[member.class] = (count[member.class] or 0) + 1
    end
  end
  for _, buff in ipairs(ns.Data.RAID_BUFFS) do
    result.columns[#result.columns + 1] = buff.key
    result.casters[buff.key] = {}
    for _, kind in ipairs(buff.kinds or {}) do result.names[kind[1]] = opts.spellName and opts.spellName(kind[1]) or nil end
    if present[buff.class] then
      want[buff.key] = count[buff.class]
      for _, member in ipairs(members) do
        if member.class == buff.class and member.online ~= false then
          table.insert(result.casters[buff.key], member.name)
        end
      end
    end
  end
  for i, member in ipairs(members) do
    local row = JudgeMember(member, present, opts)
    result.rows[i] = row
    for key, entry in pairs(row.buffs or {}) do if entry.up > 0 then seen[key] = true end end
    if row.answer == "yes" then result.ready = result.ready + 1 end
  end
  for _, row in ipairs(result.rows) do
    if row.readable then Gaps(row, seen, want, opts.rule or {}) end
    if #row.gaps > 0 then result.gaps = result.gaps + 1 end
    for _, gap in ipairs(row.gaps) do
      result.missing[gap.key] = result.missing[gap.key] or {}
      table.insert(result.missing[gap.key], row)
    end
  end
  return result
end

-- A sorted copy of rows: "group" (then as the raid lists them) or "gaps" (most first, then who is not ready)
function Raid.Sort(rows, order)
  local sorted, place = {}, {}
  for i, row in ipairs(rows) do sorted[i], place[row] = row, i end
  local function Weight(row) return #row.gaps * 10 + ((row.answer == "no" or row.answer == "wait") and 5 or 0) + (#row.soon > 0 and 1 or 0) end
  table.sort(sorted, function(a, b)
    if order == "gaps" and Weight(a) ~= Weight(b) then return Weight(a) > Weight(b) end
    if a.group ~= b.group then return a.group < b.group end
    return place[a] < place[b]
  end)
  return sorted
end

local function LacksKind(row, key, kind)
  for _, slot in ipairs(row.buffs[key].slots) do if slot.id == kind then return slot.missing == true end end
  return false
end

-- Who lacks key (kind: only those who lack that blessing), for a chat line: a group of three or more that all lack it is
-- named as the group
function Raid.Who(result, key, L, kind)
  local lacking, size, names = {}, {}, {}
  for _, row in ipairs(result.rows) do if row.readable then size[row.group] = (size[row.group] or 0) + 1 end end
  for _, row in ipairs(result.missing[key] or {}) do
    if not kind or LacksKind(row, key, kind) then
      lacking[row.group] = lacking[row.group] or {}
      table.insert(lacking[row.group], row.name)
    end
  end
  for group = 1, 8 do
    local list = lacking[group] or {}
    if #list >= 3 and #list == size[group] then
      names[#names + 1] = L.RAID_GROUP:format(group)
    else
      for _, name in ipairs(list) do names[#names + 1] = name end
    end
  end
  return names
end

-- The chat lines that say who lacks what: of one column (key) or of everything, class buffs with who can give them, the
-- blessings one by one.
-- A list too long for one line goes on in the next.
function Raid.Lines(result, L, key)
  local keys = {}
  local function Ask(each)
    local kinds = (Buff(each) or {}).kinds
    for _, kind in ipairs(kinds or {}) do keys[#keys + 1] = { each, kind[1], result.names[kind[1]] } end
    if not kinds then keys[#keys + 1] = { each } end
  end
  if key then
    Ask(key)
  else
    for _, each in ipairs(result.columns) do Ask(each) end
    for _, each in ipairs(Raid.OWN) do Ask(each) end
  end
  local lines = {}
  for _, ask in ipairs(keys) do
    local each = ask[1]
    local names = Raid.Who(result, each, L, ask[2])
    if #names > 0 then
      local head = "BuffY: " .. (each == "ELIXIRS" and L.RAID_LINE_ELIXIRS or L.RAID_LINE:format(ask[3] or L["RAID_" .. each]))
      local line = head
      local function Add(text, glue)
        if #line + #glue + #text > Raid.CHAT_MAX then
          lines[#lines + 1] = line
          line = head .. text
        else
          line = line .. glue .. text
        end
      end
      for i, name in ipairs(names) do Add(name, i == 1 and "" or ", ") end
      local casters = result.casters[each]
      if casters and #casters > 0 then
        local can = L.RAID_CAN:format(table.concat(casters, ", "))
        if #line + 2 + #can <= Raid.CHAT_MAX then line = line .. ". " .. can end
      end
      lines[#lines + 1] = line
    end
  end
  return lines
end

-- "Elixirs (1 of 3)": a gap in words
function Raid.GapText(gap, L)
  local name = L["RAID_" .. gap.key]
  if gap.want > 1 then return L.RAID_COUNT:format(name, gap.up, gap.want) end
  return name
end

-- What to whisper to a player: what they can fix themselves; nil when that is nothing
function Raid.Whisper(row, L)
  local parts = {}
  for _, gap in ipairs(row.gaps) do
    if OWN[gap.key] then parts[#parts + 1] = Raid.GapText(gap, L) end
  end
  if #parts == 0 then return nil end
  return "BuffY: " .. L.RAID_WHISPER:format(table.concat(parts, ", "))
end
