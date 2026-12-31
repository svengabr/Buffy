-- What the strip on a ready check shows (UI/Ready.lua), pure: one entry per row of the board (Core/Board.lua's rows),
-- in its order.
--   { key, row, cell = the icon to show and use, holder = what fills the row|nil, expires|nil,
--     state = "up", "soon" (runs out within Ready.SOON), "bags" (carried, not used), "missing" or
--     "stocked" (potions and the like: some are carried; ammo is "bags" while better than the loaded is) }
local _, ns = ...

local Ready = {}
ns.Ready = Ready

Ready.SOON = 600 -- seconds left, as on the board

function Ready.Entries(rows, now)
  local byKey, list = {}, {}
  for _, row in ipairs(rows) do
    if row.cells[1] then
      local entry = { key = row.key, row = row, cell = row.cells[ns.Board.Wanted(row) or 1] }
      if row.status == "stocked" then
        entry.state = row.load and "bags" or "stocked"
        for _, cell in ipairs(row.load and {} or row.cells) do
          if cell.active then
            entry.cell = cell
            break
          end
          if cell.count > 0 and entry.cell.count == 0 then entry.cell = cell end
        end
      elseif row.status == "active" then
        entry.holder, entry.expires = row.occupant, row.expires
        entry.state = row.expires and row.expires - now < Ready.SOON and "soon" or "up"
        for _, cell in ipairs(row.cells) do
          if cell.active then
            entry.cell = cell
            break
          end
        end
      else
        entry.state = row.status == "ready" and "bags" or "missing"
      end
      byKey[#byKey + 1] = entry
    end
  end
  for _, section in ipairs(ns.Layout.SECTIONS) do
    for _, entry in ipairs(byKey) do
      if ns.Layout.SectionOf(entry.key) == section then list[#list + 1] = entry end
    end
  end
  return list
end
