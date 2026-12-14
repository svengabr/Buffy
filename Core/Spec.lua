-- Which of the 28 specs the player plays, pure: talent points per tree (Game/Talents.lua), the worn gear's
-- stats (feral cat or bear) and the last decided spec. (Decision and feral rule from Guildy's Core/Talents.lua.)
local _, ns = ...

local Spec = {}
ns.Spec = Spec

Spec.MIN_POINTS = 5     -- points the main tree needs before it says anything
Spec.BEAR_DEFENSE = 10  -- feral: bear with this much defense on the worn gear ...
Spec.BEAR_STAMINA = 1.2 -- ... or with stamina at least this many times agility and strength together

local STA, AGI, STR, DEF = "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STRENGTH_SHORT",
  "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT"

local function Feral(worn)
  local sta, agiStr, def = 0, 0, 0
  for _, stats in ipairs(worn or {}) do
    local function N(key) local v = stats[key] return type(v) == "number" and v > 0 and v or 0 end
    sta, agiStr, def = sta + N(STA), agiStr + N(AGI) + N(STR), def + N(DEF)
  end
  if def >= Spec.BEAR_DEFENSE or (sta > 0 and sta >= Spec.BEAR_STAMINA * agiStr) then return "DRUID_BEAR" end
  return "DRUID_CAT"
end

local function OfClass(classFile, key)
  local spec = key and ns.Data.SPECS[key]
  return spec ~= nil and spec.class == classFile
end

local function Points(points)
  if type(points) ~= "table" then return nil end
  for i = 1, 3 do
    if type(points[i]) ~= "number" then return nil end
  end
  return points
end

-- specKey, tree of the player: forced (the options) if it is of the class; else the tree with the most points
-- (at least MIN_POINTS, no tie between different specs); else the last decided spec of the class; else
-- the first tree. nil for a class Buffy does not know.
function Spec.Decide(classFile, points, worn, last, forced)
  local trees = ns.Data.TREES[classFile]
  if not trees then return nil end
  if OfClass(classFile, forced) then return forced, nil end
  points = Points(points)
  if points then
    local top = math.max(points[1], points[2], points[3])
    if top >= Spec.MIN_POINTS then
      local key, tree
      for i = 1, 3 do
        if points[i] == top then
          if not key then
            key, tree = trees[i], i
          elseif trees[i] ~= key then
            key = nil
            break
          end
        end
      end
      if key == "DRUID_FERAL" then key = Feral(worn) end
      if key then return key, tree end
    end
  end
  if OfClass(classFile, last) then return last, nil end
  local first = trees[1]
  if first == "DRUID_FERAL" then first = Feral(worn) end
  return first, 1
end

-- The specs to choose from in the options, in tree order (feral as cat and bear)
function Spec.ForClass(classFile)
  local list = {}
  for _, key in ipairs(ns.Data.TREES[classFile] or {}) do
    if key == "DRUID_FERAL" then
      list[#list + 1] = "DRUID_CAT"
      list[#list + 1] = "DRUID_BEAR"
    else
      list[#list + 1] = key
    end
  end
  return list
end
