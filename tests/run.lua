-- Test runner: luajit tests/run.lua (from the repo root).
-- Runs the unit tests of the pure modules, the game-side tests and the load smoke test.
local here = (debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/[^/]*$")) or "."
local T = dofile(here .. "/lib.lua")

-- every tests/test_*.lua, then the smoke test; a single file: luajit tests/run.lua test_board_rows.lua
local FILES = {}
if arg and arg[1] then
  FILES[1] = arg[1]
else
  local list = io.popen('ls "' .. here .. '"')
  for name in list:lines() do
    if name:match("^test_.*%.lua$") then FILES[#FILES + 1] = name end
  end
  list:close()
  table.sort(FILES)
  local smoke = io.open(here .. "/smoke.lua")
  if smoke then smoke:close() FILES[#FILES + 1] = "smoke.lua" end
end

for _, file in ipairs(FILES) do
  local chunk, err = loadfile(here .. "/" .. file)
  if not chunk then
    T.failed = T.failed + 1
    T.failures[#T.failures + 1] = file .. ": " .. tostring(err)
  else
    local ok, runErr = xpcall(function() chunk(T) end, debug.traceback)
    if not ok then
      T.failed = T.failed + 1
      T.failures[#T.failures + 1] = file .. ": " .. tostring(runErr)
    end
  end
end

for _, failure in ipairs(T.failures) do print("FAIL " .. failure) end
print(string.format("%d passed, %d failed", T.passed, T.failed))
os.exit(T.failed == 0 and 0 or 1)
