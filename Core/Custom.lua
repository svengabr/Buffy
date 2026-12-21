-- The player's own changes to the rows of a spec (the board's edit mode), pure: the order of a row's icons,
-- icons hidden and items added. They hold per spec for every character of the account (BuffyDB.custom).
-- Core/Board.lua applies them; UI/Board.lua changes them.
--   db[specKey][rowKey] = { order = { itemID, ... }, added = { itemID, ... }, removed = { [itemID] = true } }
-- order: the row's icons as the player sorted them (an icon not in it, new in a later version or carried for the
-- first time, goes behind); added: items the player put into the row, Buffy's own or not; removed: icons hidden.
local _, ns = ...

local Custom = {}
ns.Custom = Custom

local function Index(list, value)
  for i, v in ipairs(list or {}) do if v == value then return i end end
end

local function Row(db, specKey, rowKey)
  db[specKey] = db[specKey] or {}
  db[specKey][rowKey] = db[specKey][rowKey] or {}
  return db[specKey][rowKey]
end

-- Drops what holds nothing any more, so an untouched spec has no table
local function Tidy(db, specKey, rowKey)
  local spec = db[specKey]
  local row = spec and spec[rowKey]
  if not row then return end
  if row.order and #row.order == 0 then row.order = nil end
  if row.added and #row.added == 0 then row.added = nil end
  if row.removed and next(row.removed) == nil then row.removed = nil end
  if next(row) == nil then spec[rowKey] = nil end
  if next(spec) == nil then db[specKey] = nil end
end

-- The changes of a spec: { [rowKey] = { order, added, removed } } (never nil)
function Custom.Of(db, specKey)
  return type(db) == "table" and type(db[specKey]) == "table" and db[specKey] or {}
end

function Custom.Changed(db, specKey)
  return next(Custom.Of(db, specKey)) ~= nil
end

-- ids: the row's icons as shown; moves the icon at from to to (1 = first choice) and keeps that order
function Custom.Move(db, specKey, rowKey, ids, from, to)
  if not (ids[from] and to >= 1 and to <= #ids) or from == to then return false end
  local order = {}
  for i, id in ipairs(ids) do order[i] = id end
  local id = table.remove(order, from)
  table.insert(order, to, id)
  Row(db, specKey, rowKey).order = order
  return true
end

-- Hides an icon (an added one is forgotten instead); shown: how many icons the row shows, the last one stays
function Custom.Remove(db, specKey, rowKey, id, shown)
  if shown and shown <= 1 then return false end
  local row = Row(db, specKey, rowKey)
  local at = Index(row.added, id)
  if at then
    table.remove(row.added, at)
  else
    row.removed = row.removed or {}
    row.removed[id] = true
  end
  local inOrder = Index(row.order, id)
  if inOrder then table.remove(row.order, inOrder) end
  Tidy(db, specKey, rowKey)
  return true
end

-- Puts an item into a row: a hidden icon comes back, anything else is added at the end
function Custom.Add(db, specKey, rowKey, id)
  local row = Row(db, specKey, rowKey)
  if row.removed and row.removed[id] then
    row.removed[id] = nil
  elseif not Index(row.added, id) then
    row.added = row.added or {}
    row.added[#row.added + 1] = id
  end
  if row.order and not Index(row.order, id) then row.order[#row.order + 1] = id end
  Tidy(db, specKey, rowKey)
  return true
end

-- Forgets every change of a spec (or of one row of it)
function Custom.Reset(db, specKey, rowKey)
  if type(db) ~= "table" or not db[specKey] then return end
  if rowKey then
    db[specKey][rowKey] = nil
    if next(db[specKey]) == nil then db[specKey] = nil end
  else
    db[specKey] = nil
  end
end

-- Whether an item may go into a row: one Buffy knows only into a row of one of its groups; an unknown one anywhere
function Custom.Fits(id, rows, rowKey)
  local item = ns.Data.ITEMS[id]
  if not item then return true end
  for _, row in ipairs(rows) do
    if row.key == rowKey then
      for _, effect in ipairs(item.effects) do
        for _, group in ipairs(row.groups) do
          if group == effect.group then return true end
        end
      end
      return false
    end
  end
  return false
end

-- The row a known item belongs in for a spec (for the message when it is dropped onto the wrong one)
function Custom.HomeOf(id, rows)
  local item = ns.Data.ITEMS[id]
  if not item then return nil end
  for _, row in ipairs(rows) do
    if Custom.Fits(id, rows, row.key) then return row.key end
  end
end

-- cells (Core/Board.lua) in the player's order: the ordered ones first, the rest behind in Buffy's order
function Custom.Sort(cells, order)
  if not order or #order == 0 then return cells end
  local sorted, used = {}, {}
  for _, id in ipairs(order) do
    for i, cell in ipairs(cells) do
      if cell.id == id and not used[i] then
        sorted[#sorted + 1] = cell
        used[i] = true
        break
      end
    end
  end
  for i, cell in ipairs(cells) do
    if not used[i] then sorted[#sorted + 1] = cell end
  end
  return sorted
end
