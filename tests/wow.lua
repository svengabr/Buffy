-- The WoW Forever client as far as Buffy's tests need it: permissive frame stubs (any method exists),
-- events, timers, and a configurable game (auras, bags, gear, talents, combat).
-- dofile(...)(T, opts) returns a fresh world { env, ns, game, errors, Fire, RunTimers, SECRET, Load }.
--   opts.files   files to load in order (default: every file of Buffy.toc)
--   opts.game    overrides of the game below
return function(T, opts)
  opts = opts or {}
  local errors, registered, timers = {}, {}, {}

  -- the game the stubs answer from; tests change world.game freely
  local game = {
    class = "WARRIOR", level = 60, locale = "enUS", combat = false, instance = "none",
    group = {}, raid = false, -- classes of the others in the party; in a raid of everyone, the player first
    auras = {},          -- { { name, spellId, expirationTime } }
    units = {},          -- [unit] = { name, class, group, online, visible, guid, auras, traits, gear, answer } of raid or party members
    leader = false, assistant = false, chatLocked = false, sent = {}, -- sent: { { text, kind, target } }
    bags = {},           -- [itemID] = count
    names = {},          -- [itemID] = name (an ID missing here is not cached yet)
    items = {},          -- [itemID] = { classID, subclassID, equipLoc, icon }
    gear = {},           -- [slot] = itemID
    stats = {},          -- [itemID] = { ITEM_MOD_* = n }
    weapon = {},         -- { MH = { ms, enchant }, OH = ... }
    professions = {},    -- { { name, skillLine } }, handed out with holes like Forever does
    traits = nil,        -- { [nodeID] = { posX, ranks } } for the one talent tree, nil: no trait API
    cooldowns = {},      -- [itemID] = { start, duration }
    spells = { [19705] = "Well Fed" },
    time = 1000,
    requested = {},      -- [itemID] = true once the addon asked the client to load it
    itemSpells = {},     -- [itemID] = { spellName, spellID } (C_Item.GetItemSpell)
  }
  for k, v in pairs(opts.game or {}) do game[k] = v end

  local SECRET = setmetatable({}, { __index = function() error("secret value inspected") end })

  local function Stub(name)
    local stub = { _name = name, _scripts = {}, _shown = true, _points = {} }
    local methods = {}
    function methods:SetScript(event, fn) self._scripts[event] = fn end
    function methods:GetScript(event) return self._scripts[event] end
    function methods:HookScript(event, fn)
      local old = self._scripts[event]
      self._scripts[event] = function(...) if old then old(...) end fn(...) end
    end
    function methods:RegisterEvent(event)
      registered[event] = registered[event] or {}
      table.insert(registered[event], self)
    end
    function methods:RegisterUnitEvent(event) methods.RegisterEvent(self, event) end
    function methods:UnregisterEvent(event)
      for i, frame in ipairs(registered[event] or {}) do
        if frame == self then table.remove(registered[event], i) return end
      end
    end
    function methods:SetAttribute(key, value)
      if game.combat and rawget(self, "_protected") then error("SetAttribute on a protected frame in combat") end
      self._attrs = self._attrs or {}
      self._attrs[key] = value
    end
    function methods:GetAttribute(key) return (self._attrs or {})[key] end
    function methods:Show()
      if game.combat and rawget(self, "_protected") then error("Show of a protected frame in combat") end
      self._shown = true
      if self._scripts.OnShow then self._scripts.OnShow(self) end
    end
    function methods:Hide()
      if game.combat and rawget(self, "_protected") then error("Hide of a protected frame in combat") end
      local was = self._shown
      self._shown = false
      if was and self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    function methods:SetShown(v) if v then self:Show() else self:Hide() end end
    function methods:IsShown() return self._shown end
    function methods:IsVisible() return self._shown end
    function methods:SetText(t) self._text = t end
    function methods:SetTexture(t) self._texture = t end
    function methods:GetFrameLevel() return self._level or 1 end
    function methods:SetFrameLevel(level) self._level = level end
    function methods:SetBackdropColor(r, g, b, a) self._backdrop = { r, g, b, a } end
    function methods:SetBackdropBorderColor(r, g, b, a) self._border = { r, g, b, a } end
    function methods:GetText() return self._text end
    function methods:SetAlpha(a) self._alpha = a end
    function methods:GetAlpha() return self._alpha or 1 end
    function methods:SetSize(w, h)
      if game.combat and rawget(self, "_protected") then error("SetSize of a protected frame in combat") end
      self._w, self._h = w, h
    end
    function methods:SetWidth(w) self._w = w end
    function methods:SetHeight(h) self._h = h end
    function methods:GetWidth() return self._w or 100 end
    function methods:GetHeight() return self._h or 100 end
    function methods:GetStringWidth() return #(tostring(self._text or "")) * 6 end
    function methods:SetPoint(...)
      if game.combat and rawget(self, "_protected") then error("SetPoint of a protected frame in combat") end
      self._points[#self._points + 1] = { ... }
    end
    function methods:ClearAllPoints() self._points = {} end
    function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function methods:GetLeft() return 100 end
    function methods:GetRight() return 300 end
    function methods:GetTop() return 500 end
    function methods:GetBottom() return 300 end
    function methods:GetCenter() return 200, 400 end
    function methods:GetEffectiveScale() return 1 end
    function methods:GetScale() return 1 end
    function methods:CreateTexture() return Stub("texture") end
    function methods:CreateFontString() return Stub("fontstring") end
    function methods:CreateAnimationGroup() return Stub("anim") end
    function methods:GetParent() return self._parent end
    function methods:SetParent(p) self._parent = p end
    function methods:SetScale(v)
      if game.combat and rawget(self, "_protected") then error("SetScale of a protected frame in combat") end
      self._scale = v
    end
    function methods:StartMoving()
      if game.combat and rawget(self, "_protected") then error("StartMoving of a protected frame in combat") end
    end
    function methods:StopMovingOrSizing()
      if game.combat and rawget(self, "_protected") then error("StopMovingOrSizing of a protected frame in combat") end
    end
    function methods:SetChecked(v) self._checked = v end
    function methods:GetChecked() return self._checked end
    function methods:IsMouseOver() return false end
    function methods:GetObjectType() return "Frame" end
    function methods:IsOwned() return false end
    function methods:NumLines() return 0 end
    -- children the game's templates give a frame (ButtonFrameTemplate: Inset, TitleText, CloseButton)
    local CHILDREN = { Inset = true, TitleText = true, CloseButton = true, NineSlice = true, Text = true }
    return setmetatable(stub, { __index = function(self, key)
      if methods[key] then return methods[key] end
      if CHILDREN[key] then
        local child = Stub(key)
        rawset(self, key, child)
        return child
      end
      if type(key) == "string" and key:match("^[%l_]") then return nil end
      return function() end
    end })
  end

  local function Aura(unit, i)
    local a = ((game.units[unit] or {}).auras or (game.units[unit] and {}) or game.auras)[i]
    if not a then return nil end
    return { name = a.name, spellId = a.spellId, expirationTime = a.expirationTime, duration = 3600, icon = a.icon }
  end

  local function ItemInfo(id)
    local info = game.items[id]
    if not info then return nil end
    return id, "type", "subtype", info.equipLoc or "", info.icon or 134400, info.classID, info.subclassID
  end

  local env
  env = {
    UIParent = Stub("UIParent"), WorldFrame = Stub("WorldFrame"), GameTooltip = Stub("GameTooltip"), Minimap = Stub("Minimap"),
    SlashCmdList = {}, UISpecialFrames = {},
    GetLocale = function() return game.locale end,
    GetTime = function() return game.time end,
    InCombatLockdown = function() return game.combat end,
    UnitClass = function(unit)
      local i = tostring(unit):match("^%a+(%d+)$")
      local u = game.units[unit]
      return "Class", u and u.class or i and game.group[tonumber(i)] or not i and game.class or nil, 1
    end,
    UnitIsUnit = function(a, b) return a == b or (b == "player" and game.raid and a == "raid1") end,
    IsInRaid = function() return game.raid == true end,
    GetNumGroupMembers = function() return #game.group == 0 and 0 or game.raid and #game.group or #game.group + 1 end,
    IsInGroup = function() return #game.group > 0 end,
    UnitIsGroupLeader = function() return game.leader end,
    UnitIsGroupAssistant = function() return game.assistant end,
    UnitName = function(unit) local u = game.units[unit] return u and u.name or unit == "player" and "Me" or nil, u and u.realm end,
    UnitGUID = function(unit) local u = game.units[unit] return u and (u.guid or "guid-" .. u.name) or nil end,
    UnitIsConnected = function(unit) local u = game.units[unit] return not u or u.online ~= false end,
    UnitIsVisible = function(unit) local u = game.units[unit] return not u or u.visible ~= false end,
    GetRaidRosterInfo = function(i)
      local u = game.units["raid" .. i]
      if u then return u.name, 0, u.group or 1, 60, "Class", u.class, "Zone", u.online ~= false end
    end,
    GetReadyCheckStatus = function(unit) return (game.units[unit] or {}).answer end,
    CanInspect = function(unit) return game.units[unit] ~= nil end,
    NotifyInspect = function(unit) game.inspected = unit game.inspects = (game.inspects or 0) + 1 end,
    C_PartyInfo = { DoReadyCheck = function() game.checks = (game.checks or 0) + 1 end },
    C_ChatInfo = { InChatMessagingLockdown = function() return game.chatLocked end,
      SendChatMessage = function(text, kind, _, target) game.sent[#game.sent + 1] = { text, kind, target } end },
    UnitLevel = function() return game.level end,
    IsInInstance = function() return game.instance ~= "none", game.instance end,
    issecretvalue = function(v) return v == SECRET end,
    geterrorhandler = function() return function(err) errors[#errors + 1] = err end end,
    print = function() end,
    CreateFrame = function(kind, name, parent, template)
      local frame = Stub(name or kind)
      frame._parent = parent
      frame._protected = template ~= nil and tostring(template):find("Secure") ~= nil
      -- as in the game, a frame with a protected child is protected too
      if frame._protected then
        local up = parent
        while type(up) == "table" do
          rawset(up, "_protected", true)
          up = rawget(up, "_parent")
        end
      end
      if name then env[name] = frame end
      return frame
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end,
      NewTicker = function() return { Cancel = function() end } end },
    C_UnitAuras = { GetBuffDataByIndex = function(unit, i) return Aura(unit, i) end },
    C_Item = {
      GetItemCount = function(id) return game.bags[id] or 0 end,
      GetItemNameByID = function(id) return game.names[id] end,
      GetItemIconByID = function() return 134400 end,
      GetItemInfoInstant = ItemInfo,
      GetItemStats = function(link) return game.stats[tonumber(tostring(link):match("(%d+)"))] end,
      RequestLoadItemDataByID = function(id) game.requested[id] = true end,
      GetItemSpell = function(id) local sp = game.itemSpells[id] if sp then return sp[1], sp[2] end end,
    },
    C_Container = { GetItemCooldown = function(id) local c = game.cooldowns[id] or {} return c.start or 0, c.duration or 0, 1 end,
      GetContainerNumSlots = function() return 0 end },
    C_Spell = { GetSpellName = function(id) return game.spells[id] end, GetSpellTexture = function() return 136000 end },
    GetInventoryItemID = function(_, slot) return game.gear[slot] end,
    GetInventoryItemLink = function(unit, slot)
      local gear = game.units[unit] and (game.units[unit].gear or {}) or game.gear
      return gear[slot] and ("item:" .. gear[slot])
    end,
    GetWeaponEnchantInfo = function()
      local mh, oh = game.weapon.MH, game.weapon.OH
      return mh ~= nil, mh and mh.ms, 0, mh and mh.enchant, oh ~= nil, oh and oh.ms, 0, oh and oh.enchant
    end,
    GetProfessions = function()
      local p = game.professions
      return p[1] and 1 or nil, p[2] and 2 or nil, nil, nil, nil
    end,
    GetProfessionInfo = function(i) local p = game.professions[i] return p.name, 0, 300, 300, 0, 0, p.skillLine end,
  }
  if game.weaponEnchants then
    env.C_Item.GetWeaponEnchantInfo = function(slot) return game.weaponEnchants[slot] or {} end
  end
  if game.traits then
    env.C_ClassTalents = { GetActiveConfigID = function() return 7 end }
    env.C_Traits = {
      GetConfigInfo = function() return { treeIDs = { 1089 } } end,
      GetTreeNodes = function()
        local ids = {}
        for id in pairs(game.traits) do ids[#ids + 1] = id end
        table.sort(ids)
        return ids
      end,
      GetNodeInfo = function(config, id)
        local n = (config == -1 and (game.units[game.inspected] or {}).traits or game.traits)[id]
        return { ID = id, posX = n.posX, ranksPurchased = n.ranks } end,
    }
  end
  -- the character frame (Camelot): closed at first; its side tabs right of it
  if not game.noCharacterFrame then
    env.CharacterFrame = Stub("CharacterFrame")
    env.CharacterFrame._shown = false
    env.CharacterFrame._h = 520
    env.CharacterFrameModeTabs = Stub("CharacterFrameModeTabs")
    env.CharacterFrameModeTabs._w = 64
  end
  env.ShowUIPanel = function(frame) if frame and not frame._shown then frame:Show() end end
  env.HideUIPanel = function(frame) if frame and frame._shown then frame:Hide() end end
  env._G = env -- the addon reads globals through rawget(_G, ...), as in the game
  setmetatable(env, { __index = _G })

  local ns = {}
  local function Load(file)
    local chunk, err = loadfile(T.addonDir .. "/" .. file)
    if not chunk then error(err) end
    setfenv(chunk, env)
    local ok, runErr = pcall(chunk, "Buffy", ns)
    if not ok then errors[#errors + 1] = file .. ": " .. tostring(runErr) end
  end
  for _, file in ipairs(opts.files or T.tocFiles()) do Load(file) end

  local function Fire(event, ...)
    for _, frame in ipairs(registered[event] or {}) do
      local fn = frame._scripts.OnEvent
      if fn then
        local ok, err = pcall(fn, frame, event, ...)
        if not ok then errors[#errors + 1] = event .. ": " .. tostring(err) end
      end
    end
  end

  -- rounds: only that many (a timer set by a timer waits for the next round); all of them without it
  local function RunTimers(rounds)
    local guard = 0
    while #timers > 0 and guard < (rounds or 50) do
      local list = timers
      timers = {}
      for _, fn in ipairs(list) do
        local ok, err = pcall(fn)
        if not ok then errors[#errors + 1] = "timer: " .. tostring(err) end
      end
      guard = guard + 1
    end
  end

  return { env = env, ns = ns, game = game, errors = errors, Fire = Fire, RunTimers = RunTimers, SECRET = SECRET,
    Load = Load, registered = registered }
end
