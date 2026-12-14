-- Runtime helpers: guarded calls, secret values, settings tables
local T = ...

local function Fresh(globals)
  local saved = {}
  for k, v in pairs(globals or {}) do saved[k] = rawget(_G, k); rawset(_G, k, v) end
  local ns = {}
  T.loadInto(ns, "Core/Runtime.lua")
  return ns, function() for k in pairs(globals or {}) do rawset(_G, k, saved[k]) end end
end

T.describe("Runtime", function()
  T.it("Try returns results, and nil for a missing or failing function", function()
    local ns = Fresh()
    T.eq({ ns.Try(function(a, b) return a + b, "x" end, 1, 2) }, { 3, "x" })
    T.eq(ns.Try(nil), nil)
    T.eq(ns.Try(function() error("boom") end), nil)
  end)

  T.it("IsSecret asks issecretvalue when the client has it", function()
    local ns, restore = Fresh({ issecretvalue = function(v) return v == "hidden" end })
    T.eq(ns.IsSecret("hidden"), true)
    T.eq(ns.IsSecret("open"), false)
    T.eq(ns.AnySecret(1, "open", "hidden"), true)
    restore()
    local plain = Fresh()
    T.eq(plain.IsSecret("hidden"), false)
  end)

  T.it("Char and Account create the saved tables on first use", function()
    local ns, restore = Fresh({ BuffyCharDB = false, BuffyDB = false })
    rawset(_G, "BuffyCharDB", nil); rawset(_G, "BuffyDB", nil)
    ns.Char().x = 1
    ns.Account().y = 2
    T.eq(rawget(_G, "BuffyCharDB"), { x = 1 })
    T.eq(rawget(_G, "BuffyDB"), { y = 2 })
    restore()
  end)
end)
