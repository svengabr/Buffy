-- Small helpers every file uses: guarded API calls, Forever's secret values, frames, settings, chat output.
-- (from Guildy's Core/Runtime.lua, same author)
local _, ns = ...

ns.ADDON = "Buffy"

-- Calls fn(...) only if it exists; returns its results, or nil when missing or failing
local function Passed(ok, ...)
  if not ok then return nil end
  return ...
end
function ns.Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  return Passed(pcall(fn, ...))
end

-- Runs fn and reports errors through the client's error handler instead of breaking the caller
function ns.SafeCall(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    local handler = rawget(_G, "geterrorhandler")
    if handler then handler()(err) else print(err) end
  end
  return ok
end

-- Forever has Retail's secret values: in instances some aura fields can be secret, and addon code must not
-- compare, index or pattern match them
function ns.IsSecret(value)
  local check = rawget(_G, "issecretvalue")
  return check ~= nil and check(value) == true
end

function ns.AnySecret(...)
  for i = 1, select("#", ...) do
    if ns.IsSecret((select(i, ...))) then return true end
  end
  return false
end

-- The game's gamepad interface is on (its CreateFrame hook searches the whole parent window again for
-- every frame created with a parent)
function ns.GamepadUI()
  local input = rawget(_G, "InputUtil")
  return type(input) == "table" and ns.Try(input.IsGamepadUIEnabled) == true
end

-- CreateFrame for all of Buffy: in the gamepad interface a plain frame is created without a parent and
-- attached right after, which the game's hook does not see. Templates may need their parent while loading.
local PLAIN = { BackdropTemplate = true, UIPanelButtonTemplate = true }
function ns.CreateFrame(kind, name, parent, template, id)
  if parent == nil or (template ~= nil and not PLAIN[template]) or not ns.GamepadUI() then
    return CreateFrame(kind, name, parent, template, id)
  end
  local frame = CreateFrame(kind, name, nil, template, id)
  frame:SetParent(parent)
  return frame
end

-- The saved settings: per character (almost everything) and per account (language, own changes of the rows)
function ns.Char()
  local db = rawget(_G, "BuffyCharDB")
  if type(db) ~= "table" then
    db = {}
    rawset(_G, "BuffyCharDB", db)
  end
  return db
end

function ns.Account()
  local db = rawget(_G, "BuffyDB")
  if type(db) ~= "table" then
    db = {}
    rawset(_G, "BuffyDB", db)
  end
  return db
end

function ns.Print(text)
  print("|cff66ccffBuffY|r " .. tostring(text))
end
