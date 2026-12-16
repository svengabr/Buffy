-- The talent points per tree of the player and of an inspected unit. Ported from Guildy's Game/Talents.lua (same author).
-- Classic Era reads GetTalentTabInfo; WoW Forever has none (and C_SpecializationInfo knows one spec per class)
-- and keeps the points in the trait system: ONE tree whose nodes stand in three blocks of columns side by side
-- (posX 1020-2820, 5020-6820, 9080-10880, seen in game 2026-11). The tabs are read by x position; three
-- trees, or one tree whose nodes name their tab by subTreeID, are read as well should a client have them.
-- Anything secret stops the read.
local _, ns = ...

local GameTalents = {}
ns.GameTalents = GameTalents

local function Api(space, name)
  local t = rawget(_G, space)
  if type(t) ~= "table" or ns.IsSecret(t) then return nil end
  local fn = rawget(t, name)
  return type(fn) == "function" and fn or nil
end

local function Field(t, key)
  if type(t) ~= "table" or ns.IsSecret(t) then return nil end
  return t[key]
end

local function IsPoints(n) return type(n) == "number" and n >= 0 and n <= 100 and n == math.floor(n) end

-- One tab of GetTalentTabInfo: Classic gives name, icon, pointsSpent; later clients id, name, ..., pointsSpent
local function TabPoints(a, b, c, _, e)
  if type(a) == "string" then return IsPoints(c) and c or nil end
  if type(b) == "string" then return IsPoints(e) and e or nil end
  return nil
end

local function ClassicTabs(info)
  local tabs = {}
  for i = 1, 3 do
    local a, b, c, d, e = ns.Try(info, i)
    if ns.AnySecret(a, b, c, d, e) then return nil end
    tabs[i] = TabPoints(a, b, c, d, e)
    if not tabs[i] then return nil end
  end
  return tabs
end

local RANK_FIELDS = { "ranksPurchased", "activeRank", "currentRank" }
-- The ranks spent in a node: a number, or nil, true when secret
local function NodeRanks(node)
  for _, key in ipairs(RANK_FIELDS) do
    local v = Field(node, key)
    if ns.IsSecret(v) then return nil, true end
    if type(v) == "number" then return v end
  end
  return 0
end

local function EntryOf(node)
  local entry = Field(Field(node, "activeEntry"), "entryID")
  if type(entry) ~= "number" or ns.IsSecret(entry) then entry = Field(Field(node, "entryIDs"), 1) end
  return type(entry) == "number" and not ns.IsSecret(entry) and entry or nil
end

local function SubTreeOf(configID, node)
  local sub = Field(node, "subTreeID")
  if ns.IsSecret(sub) then return nil, true end
  if type(sub) == "number" and sub ~= 0 then return sub end
  local entryInfo = Api("C_Traits", "GetEntryInfo")
  local entry = EntryOf(node)
  if not (entryInfo and entry) then return nil end
  local info = ns.Try(entryInfo, configID, entry)
  if ns.IsSecret(info) then return nil, true end
  sub = Field(info, "subTreeID")
  if ns.IsSecret(sub) then return nil, true end
  return type(sub) == "number" and sub ~= 0 and sub or nil
end

-- The ranks of configID: { trees = { { ranks, nodes } }, subs = { [subTreeID] = ranks }, subOrder }, nil
-- without the API or config, or with anything secret
local function ReadConfig(configID)
  local getConfig, getNodes, getNode = Api("C_Traits", "GetConfigInfo"), Api("C_Traits", "GetTreeNodes"),
    Api("C_Traits", "GetNodeInfo")
  if not (getConfig and getNodes and getNode) or type(configID) ~= "number" or ns.IsSecret(configID) then return nil end
  local treeIDs = Field(ns.Try(getConfig, configID), "treeIDs")
  if type(treeIDs) ~= "table" or ns.IsSecret(treeIDs) then return nil end
  local read = { trees = {}, subs = {}, subOrder = {} }
  for i, treeID in ipairs(treeIDs) do
    if ns.IsSecret(treeID) then return nil end
    local nodes = ns.Try(getNodes, treeID)
    if type(nodes) ~= "table" or ns.IsSecret(nodes) then return nil end
    local tree = { ranks = 0, nodes = {} }
    read.trees[i] = tree
    for _, nodeID in ipairs(nodes) do
      if ns.IsSecret(nodeID) then return nil end
      local node = ns.Try(getNode, configID, nodeID)
      if ns.IsSecret(node) then return nil end
      if type(node) == "table" then
        local ranks, secret = NodeRanks(node)
        if secret then return nil end
        tree.ranks = tree.ranks + ranks
        tree.nodes[#tree.nodes + 1] = node
        local sub, subSecret = SubTreeOf(configID, node)
        if subSecret then return nil end
        if sub then
          if not read.subs[sub] then
            read.subs[sub] = 0
            read.subOrder[#read.subOrder + 1] = sub
          end
          read.subs[sub] = read.subs[sub] + ranks
        end
      end
    end
  end
  table.sort(read.subOrder)
  return read
end

-- The three tabs of one tree without subtrees, by the nodes' x position: the distinct posX sorted and split
-- at the gaps that are more than X_GAP times the median gap; nil unless there are exactly two such gaps
local X_GAP = 2
local function TabsByX(nodes)
  local seen, xs = {}, {}
  for _, node in ipairs(nodes) do
    local x = Field(node, "posX")
    if type(x) ~= "number" or ns.IsSecret(x) then return nil end
    if not seen[x] then
      seen[x] = true
      xs[#xs + 1] = x
    end
  end
  table.sort(xs)
  if #xs < 3 then return nil end
  local gaps, sorted = {}, {}
  for i = 1, #xs - 1 do
    gaps[i] = xs[i + 1] - xs[i]
    sorted[i] = gaps[i]
  end
  table.sort(sorted)
  local n = #sorted
  local median = n % 2 == 1 and sorted[(n + 1) / 2] or (sorted[n / 2] + sorted[n / 2 + 1]) / 2
  local cuts = {}
  for i, gap in ipairs(gaps) do
    if gap > X_GAP * median then cuts[#cuts + 1] = (xs[i] + xs[i + 1]) / 2 end
  end
  if #cuts ~= 2 then return nil end
  local points = { 0, 0, 0 }
  for _, node in ipairs(nodes) do
    local x = node.posX
    local tab = x < cuts[1] and 1 or x < cuts[2] and 2 or 3
    points[tab] = points[tab] + (NodeRanks(node))
  end
  return points
end

-- The config the client keeps for the unit inspected last (Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID)
local function InspectConfigID()
  local id = Field(Field(rawget(_G, "Constants"), "TraitConsts"), "INSPECT_TRAIT_CONFIG_ID")
  return type(id) == "number" and not ns.IsSecret(id) and id or -1
end

local function TraitPoints(inspect)
  local configID = inspect and InspectConfigID() or ns.Try(Api("C_ClassTalents", "GetActiveConfigID"))
  if type(configID) ~= "number" or ns.IsSecret(configID) then return nil end
  local read = ReadConfig(configID)
  if not read then return nil end
  if #read.subOrder == 3 then
    return { read.subs[read.subOrder[1]], read.subs[read.subOrder[2]], read.subs[read.subOrder[3]] }
  end
  if #read.trees == 3 then return { read.trees[1].ranks, read.trees[2].ranks, read.trees[3].ranks } end
  if #read.trees == 1 and #read.subOrder == 0 then return TabsByX(read.trees[1].nodes) end
  return nil
end

-- The points per talent tree { p1, p2, p3 } in the game's tab order, nil when they cannot be read: of the player, or
-- (inspect) of the unit whose INSPECT_READY just came
function GameTalents.Points(inspect)
  if inspect then return TraitPoints(true) end
  local info = rawget(_G, "GetTalentTabInfo")
  -- (Forever may have GetTalentTabInfo as a deprecation shim that knows one tree only: then the traits)
  return info and ClassicTabs(info) or TraitPoints()
end
