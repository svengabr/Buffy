-- Made-up consumables for the gallery screenshots (/buffy shots, UI/Shots.lua): turns a snapshot of the game
-- (Game/State.lua) into one where the board shows a bit of everything: most buff rows up with time left, one
-- waiting in the bags, one missing, the potions carried with the shared cooldown running. The player's own
-- buffs, bags and weapon enchants are left out, so every picture looks the same.
-- Pure, like Core/Board.lua: each made-up buff is an aura of a spell ID of its own (minus the item ID), which
-- Core/Board.lua finds through state.itemSpell.
local _, ns = ...

local Demo = { on = false }
ns.Demo = Demo

-- what the buff and weapon rows show, in turn (a weapon row is never up: its enchant has no aura)
local PATTERN = { "active", "active", "ready", "active", "missing", "active", "ready", "active" }
-- minutes left of the rows that are up, in turn
local MINUTES = { 104, 47, 38, 52, 9, 26, 55, 17 }
-- /buffy ready test (UI/Ready.lua): every state early in the list, weapon rows up too
Demo.MIXED = { "active", "soon", "ready", "missing", "active", "active", "missing", "soon", "ready", "active", "missing" }
local SOON_MINUTES = { 8, 3, 6 } -- minutes left of the rows that run out soon, in turn
local POTION_AGO, POTION_CD = 35, 120

local function Copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

local function Nothing() return 0 end

-- The demo snapshot: base for the clock, gear and profession; specKey and opts as for Board.Build; startedAt
-- the moment the demo began (times left count from it, so they run down between refreshes); pattern: what the rows show
-- in turn, in place of PATTERN (then weapon rows can be up as well)
function Demo.State(base, specKey, opts, startedAt, pattern)
  opts = opts or {}
  local GROUPS = ns.Data.GROUPS
  local probe = Copy(base)
  probe.auras, probe.auraNames, probe.weapon, probe.cooldown, probe.count = {}, {}, {}, {}, Nothing
  local rows = ns.Board.Build(probe, specKey, { optional = opts.optional, hidden = opts.hidden })

  local counts, auras, weapon = {}, {}, {}
  local turn, up, soon = 0, 0, 0
  local loaded
  local looks = pattern or PATTERN
  for _, row in ipairs(rows) do
    local kind = GROUPS[row.groups[1]].kind
    local first, second = row.cells[1], row.cells[2]
    if kind == "stock" then
      local ammo = row.key == "AMMO"
      counts[first.id] = ammo and 1200 or row.key == "REPAIRBOT" and 1 or 5
      if second then counts[second.id] = ammo and 400 or 2 end
      if ammo then loaded = first.id end
    else
      turn = turn + 1
      local look = looks[(turn - 1) % #looks + 1]
      if kind == "weapon" and look == "active" and not pattern then look = "ready" end
      if look == "soon" or (kind == "weapon" and look == "active") then
        local minutes = 41
        if look == "soon" then
          soon = soon + 1
          minutes = SOON_MINUTES[(soon - 1) % #SOON_MINUTES + 1]
        end
        local buff = { spellID = -first.id, expires = startedAt + minutes * 60 + 30 }
        counts[first.id] = 2
        if kind == "weapon" then weapon[row.groups[1]] = buff else auras[-first.id] = buff end
      elseif look == "active" then
        up = up + 1
        counts[first.id] = 3
        auras[-first.id] = { spellID = -first.id, expires = startedAt + MINUTES[(up - 1) % #MINUTES + 1] * 60 + 30 }
        if second and up % 2 == 0 then counts[second.id] = 1 end
      elseif look == "ready" then
        counts[first.id] = 4
      end
    end
  end

  local state = Copy(base)
  state.auras, state.auraNames, state.weapon = auras, {}, weapon
  state.ammo = loaded
  state.count = function(id) return counts[id] or 0 end
  state.itemSpell = function(id) return nil, -id end
  state.itemCooldown = nil -- (the potions then show the row's)
  state.cooldown = { POTION = { start = startedAt - POTION_AGO, duration = POTION_CD } }
  return state
end

function Demo.Start(now)
  Demo.on, Demo.startedAt = true, now
end

function Demo.Stop()
  Demo.on, Demo.startedAt = false, nil
end
