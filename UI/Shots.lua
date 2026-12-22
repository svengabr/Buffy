-- /buffy shots: screenshots for the CurseForge gallery, like Cooldowny's. Turns the demo on (made-up
-- consumables, Core/Demo.lua), then shows the board, the board in edit mode, the raid check with a made-up raid (Core/RaidDemo.lua) and the
-- options tabs in turn and takes a screenshot of each (Screenshot(), saved in the client's Screenshots folder). Puts everything back as it was afterwards.
--
-- The pictures get a neutral background: BuffY's frames move onto a "stage" (a dark full-screen frame outside
-- UIParent) and the rest of the interface is hidden, so neither the game world nor action bars or chat show up.
-- The board's buttons are secure: moving and hiding works only outside of combat, so combat or an error ends it
-- at once and brings the interface back (PLAYER_REGEN_DISABLED comes just before the lockdown).
local _, ns = ...
local UI = ns.UI

local Shots = { staged = false }
ns.Shots = Shots

local WAIT = 2 -- seconds per step: the board settles; the game names a picture after its second
local AFTER = 0.4 -- seconds between a picture and the next step: Screenshot() captures the end of the frame,
                  -- so changing the screen in the same frame would land in the picture
Shots.ZOOM = 1.6 -- the board is drawn this much larger while the pictures are taken

local running, abort, stage = false, nil, nil
local generation = 0 -- each run's timers check it, so a stopped run's timers do nothing
local moved = {} -- [frame] = its parent before the stage

local function L() return ns.L end
local function InCombat() return ns.Try(rawget(_G, "InCombatLockdown")) == true end

local function Snap()
  local shot = rawget(_G, "Screenshot")
  if shot then pcall(shot) end
end

local function MakeStage()
  stage = ns.CreateFrame("Frame", nil, nil)
  stage:SetFrameStrata("BACKGROUND")
  stage:SetAllPoints(rawget(_G, "WorldFrame"))
  local back = stage:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  -- a quiet dark slate, lighter towards the top, so the dark board and its gold frame still stand out
  local ok, color = false, rawget(_G, "CreateColor")
  if back.SetGradient and color then
    back:SetColorTexture(1, 1, 1, 1)
    ok = pcall(back.SetGradient, back, "VERTICAL", color(0.07, 0.08, 0.1, 1), color(0.17, 0.18, 0.21, 1))
  end
  if not ok then back:SetColorTexture(0.12, 0.13, 0.15, 1) end
  stage:Hide()
end

local function EnterStage()
  if not stage then MakeStage() end
  UI.Show()
  stage:SetScale(UIParent:GetScale())
  stage:Show()
  Shots.staged = true
  for _, f in ipairs({ UI.frame, UI.Options(), ns.RaidUI.frame }) do
    if f:GetParent() == UIParent then
      moved[f] = UIParent
      f:SetParent(stage)
    end
  end
  UI.Place()
  UIParent:Hide()
end

local function LeaveStage()
  for f, parent in pairs(moved) do f:SetParent(parent) end
  moved = {}
  Shots.staged = false
  UI.frame:SetAlpha(1)
  -- (a hidden panel must not stay anchored to the character frame: combat may be what stopped the run)
  if UI.IsShown() then UI.Place() else UI.Hide() end
  if stage then stage:Hide() end
  if not UIParent:IsShown() then UIParent:Show() end
end

-- What each picture shows: the board (on its own: the character window stays behind with the rest of the interface),
-- in edit mode, then the raid check and the options alone (the board would sit half behind them)
local function Board(edit)
  return function()
    UI.frame:SetAlpha(1)
    UI.SetEditing(edit)
    ns.Events.Refresh()
  end
end

local function Raid(size)
  return function()
    UI.SetEditing(false)
    UI.frame:SetAlpha(0)
    ns.RaidCheck.Open(size)
  end
end

local function Options(tab)
  return function()
    ns.RaidUI.Hide()
    UI.frame:SetAlpha(0)
    UI.ShowOptions(tab)
  end
end

Shots.STEPS = { Board(false), Board(true), Raid(20), Raid(40), Options("general"), Options("layout"),
  Options("rows") }

function Shots.Run()
  if running then
    ns.Print(L().SHOTS_BUSY)
    return
  end
  if InCombat() then
    ns.Print(L().SHOTS_COMBAT)
    return
  end
  running = true
  generation = generation + 1
  local mine = generation
  local char = ns.Char()
  local before = { fold = char.fold, shown = UI.IsShown(), handle = UI.HandleShown(), raid = ns.RaidUI.IsShown(), raidSize = ns.RaidCheck.Size() }
  local index, taken = 0, 0

  local function Finish(message, combat)
    abort = nil
    ns.RaidUI.Hide()
    ns.SafeCall(LeaveStage)
    local options = UI.Options()
    if options then options:Hide() end
    UI.SetEditing(false)
    char.fold = before.fold
    ns.Demo.Stop()
    if not before.shown then UI.Hide() end
    if before.handle and not combat then UI.Show() end
    -- (a pull ended it, just before the lockdown: the board must not stay on screen for the fight)
    if combat and (before.shown or before.handle) then
      UI.Hide("pull")
      ns.Events.ReopenAfterCombat()
    end
    ns.Events.Refresh()
    if before.raid and not combat then ns.RaidCheck.Open(before.raidSize) end
    running = false
    ns.Print(message)
  end
  abort = Finish

  local Next
  local function Advance()
    if not abort or mine ~= generation then return end
    index = index + 1
    local step = Shots.STEPS[index]
    if not step then
      Finish(L().SHOTS_DONE:format(taken))
      return
    end
    local ok, err = pcall(step)
    if not ok then
      Finish(L().SHOTS_STOPPED:format(tostring(err)))
      return
    end
    C_Timer.After(WAIT, Next)
  end
  -- take the picture of the step on screen, then change the screen a moment later
  Next = function()
    if not abort or mine ~= generation then return end
    if index > 0 then
      Snap()
      taken = taken + 1
    end
    C_Timer.After(AFTER, Advance)
  end

  ns.Print(L().SHOTS_START:format(math.ceil((#Shots.STEPS + 1) * (WAIT + AFTER))))
  if not UI.Options() then UI.ShowOptions() end
  UI.Options():Hide()
  ns.RaidCheck.Open(20) -- (builds the window)
  ns.RaidUI.Hide()
  ns.Demo.Start(ns.Try(rawget(_G, "GetTime")) or 0)
  char.fold, char.folded = nil, nil
  local ok, err = pcall(EnterStage)
  if not ok then
    Finish(L().SHOTS_STOPPED:format(tostring(err)))
    return
  end
  ns.Events.Refresh()
  C_Timer.After(WAIT, Next)
end

-- combat ends the run at once: the interface must be back before the lockdown
local frame = ns.CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:SetScript("OnEvent", function()
  if abort then abort(L().SHOTS_STOPPED_COMBAT, true) end
end)
