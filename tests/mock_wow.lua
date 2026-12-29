-- Minimal World of Warcraft: Forever mock for headless tests (Lua 5.1).
-- A secret value may be stored and passed on; comparing, arithmetic, concatenation and indexing
-- raise, and `type` names the type of the value inside. Limits: `secret == number` does not raise in
-- Lua 5.1 (different types), nor does `if secret then`.
-- Widgets know only the methods listed below: a misspelt or missing method raises, as in the game.
local M = {}
local SECRET = setmetatable({}, { __mode = "k" })
local function raise() error("secret touched", 2) end
function M.secret(v)
  local p = newproxy(true)
  local mt = getmetatable(p)
  mt.__eq, mt.__lt, mt.__le, mt.__concat = raise, raise, raise, raise
  mt.__add, mt.__sub, mt.__mul, mt.__div, mt.__unm = raise, raise, raise, raise, raise
  mt.__index = raise
  SECRET[p] = v
  return p
end
local rawtype = type
function type(...)
  if select("#", ...) > 0 and SECRET[(...)] ~= nil then return rawtype(SECRET[(...)]) end
  return rawtype(...)
end
function issecretvalue(v) return SECRET[v] ~= nil end

-- Sets the world back: one account, nobody logged in.
function M.reset()
  M.server, M.uptime = 1765000000, 5000 -- server clock (December 2025) and seconds since the computer started
  M.screen = { 1365, 768 } -- size of the interface in its own units
  M.serverTime = nil    -- what the server clock answers instead, e.g. 0 or a secret
  M.clock = nil         -- the computer's own clock; nil = the server's
  M.combat = false
  M.name, M.realm = "Tailor", "Realm"
  M.cd = nil            -- { start, duration } of the recipe, in uptime seconds
  M.book = false        -- what the spell book says about the recipe: true, false, nil (no answer)
  M.noSpell = false     -- the game has no cooldown call at all
  M.baseCd = nil        -- the recipe's base cooldown in ms
  M.window = nil        -- the profession window: { learned =, cd =, ready =, linked =, guild = }
  M.learnedAnywhere = false -- the recipe is reported as learned also without the window
  M.secretCd = false    -- the game keeps cooldowns to itself although there is no fight
  M.raising = false     -- every game call about spells and professions fails
  M.windowFails = false -- only the window's cooldown call fails
  M.foreignFails = false -- only the call that asks for a linked window fails
  M.npc, M.member = false, false -- the window is an NPC's / a guild member's
  M.oldClient = false   -- a client that lacks the newer events and extras
  M.secretName = false
  M.noAnimations = false -- the client fails to make animations
  M.surname = nil       -- Forever gives a surname where other clients give the realm
  M.ctrl = false        -- the Ctrl key is held
  UNKNOWNOBJECT = "Unknown"
  M.locale = "enUS"
  M.chat, M.sounds, M.timers, M.tickers = {}, {}, {}, {}
  M.channels = {}       -- the sound channel of each sound played
  M.tickEvery = {}      -- the interval of each ticker
  M.errors = 0          -- lines in which the addon told of an error
  M.frames, M.tooltip, M.tipOwner, M.asked = {}, {}, nil, nil
  M.tipColor = {}       -- tooltip text -> { r, g, b } of its right side (a single line: of itself)
  M.tipLeft = {}        -- left text of a two-sided tooltip line -> { r, g, b }
  M.badPoint, M.unwrapped = nil, nil -- set by single tests; never carried into the next one
end

function GetTime() return M.uptime + 0.37 end
function GetServerTime() if M.serverTime ~= nil then return M.serverTime end return M.server end
function time() return M.clock or M.server end
function GetLocale() return M.locale end
function InCombatLockdown() return M.combat end
function IsControlKeyDown() return M.ctrl end
function UnitName() if M.secretName then return M.secret(M.name) end return M.name, M.surname end
function GetRealmName() return M.realm end
function print(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  M.chat[#M.chat + 1] = table.concat(t, " ")
  if M.toldError(M.chat[#M.chat]) then M.errors = M.errors + 1 end
end
-- a chat line in which the addon tells of an error, in any of its languages
function M.toldError(line)
  local L = M.ns and M.ns.LOCALES or M.loading and M.loading.LOCALES
  if not L then return line:find("Something went wrong", 1, true) ~= nil end
  for _, t in pairs(L) do
    local f = t.failed
    local cut = f and (f:find("(", 1, true) or f:find("（", 1, true))
    local head = cut and f:sub(1, cut - 1):gsub("%s+$", "")
    if head and head ~= "" and line:find(head, 1, true) then return true end
  end
  return false
end
function PlaySound(id, channel) M.sounds[#M.sounds + 1] = id M.channels[#M.sounds] = channel end
SOUNDKIT = { READY_CHECK = 8960, ALARM_CLOCK_WARNING_2 = 12867 }
SlashCmdList = {}
C_Timer = {
  After = function(sec, f) M.timers[#M.timers + 1] = { at = M.server + sec, f = f } end,
  NewTicker = function(sec, f) M.tickers[#M.tickers + 1] = f M.tickEvery[#M.tickers] = sec end,
}
C_Item = { GetItemIconByID = function(id) return id == 14342 and 132895 or nil end }
-- compares without regard to case, also for the Cyrillic letters the tests use
local FOLD = { ["П"] = "п", ["Э"] = "э", ["É"] = "é" }
local function fold(s) return (s:lower():gsub("[\192-\255][\128-\191]*", function(ch) return FOLD[ch] or ch end)) end
local function utf8cmp(a, b) a, b = fold(a), fold(b) return a == b and 0 or (a < b and -1 or 1) end

-- The game calls change with the scenario, so they are put in place before every step.
local function install()
  strcmputf8i = not M.oldClient and utf8cmp or nil
  GetSpellBaseCooldown = M.baseCd and function() return M.baseCd end or nil
  C_Spell = not M.noSpell and { GetSpellCooldown = function(id)
    M.asked = id
    if M.raising then error("blocked") end
    if M.combat or M.secretCd then
      return { startTime = M.secret(0), duration = M.secret(0), isEnabled = true }
    end
    local cd = M.cd or { 0, 0 }
    return { startTime = cd[1], duration = cd[2], isEnabled = true }
  end } or nil
  C_SpellBook = { IsSpellKnown = function(id)
    if M.raising then error("blocked") end
    if id == 18560 then return M.book end
    return false
  end }
  local w = M.window
  local function learned() return (w and w.learned) or M.learnedAnywhere end
  C_TradeSkillUI = {
    GetRecipeInfo = function(id) if M.raising then error("blocked") end if id == 18560 and (w or M.learnedAnywhere) then return { learned = learned() } end end,
    GetRecipeCooldown = function(id)
      if M.raising or M.windowFails then error("blocked") end
      if M.secretCd or M.combat then return M.secret(0) end
      if id == 18560 and w then return w.cd end
    end,
    IsTradeSkillReady = function() return not w or w.ready ~= false end,
    GetChildProfessionInfo = function() return { professionID = 0 } end,
    IsTradeSkillLinked = function() if M.foreignFails then error("blocked") end return w and w.linked or false end,
    IsTradeSkillGuild = function() return w and w.guild or false end,
    IsNPCCrafting = function() return M.npc end,
    GetBaseProfessionInfo = function() if w then return { professionID = w.profession or 197, professionName = w.name or "Tailoring" } end end,
    GetProfessionInfoByRecipeID = function(id) if id == 18560 then return { professionID = 2948, parentProfessionID = 197, professionName = "Classic Tailoring", parentProfessionName = "Tailoring" } end end,
  }
  if not M.oldClient then C_TradeSkillUI.IsTradeSkillGuildMember = function() return M.member end end
end

local POINTS = { TOPLEFT = 1, TOP = 1, TOPRIGHT = 1, LEFT = 1, CENTER = 1, RIGHT = 1,
  BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }
local function nop() end
local function setPoint(self, point, rel, relPoint, x, y)
  if not POINTS[point] then error("SetPoint: bad point " .. tostring(point), 2) end
  if M.badPoint and rel == UIParent and relPoint == "BOTTOMLEFT" then error("SetPoint: refused", 2) end
  if type(relPoint) == "string" and not POINTS[relPoint] then error("SetPoint: bad point " .. relPoint, 2) end
  for _, v in ipairs({ type(rel) == "number" and rel or 0, type(relPoint) == "number" and relPoint or 0, x or 0, y or 0 }) do
    if type(v) ~= "number" or v ~= v then error("SetPoint: bad offset", 2) end
  end
  self.point = { point, rel, relPoint, x, y }
  self.points = self.points or {}
  self.points[point] = { rel, relPoint, x or 0, y or 0 }
end
local REGION = {
  Show = function(self) if not self.shown then self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end,
  Hide = function(self) if self.shown then self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end end,
  IsShown = function(self) return self.shown end,
  SetPoint = setPoint, SetAllPoints = function(self) self.fills = true end,
  SetSize = function(self, w, h) self.size = { w, h } end,
  ClearAllPoints = function(self) self.point, self.points = nil, nil end,
  GetWidth = function(self) if self == UIParent then return M.screen[1] end return self.size and self.size[1] or 0 end,
  GetHeight = function(self) if self == UIParent then return M.screen[2] end return self.size and self.size[2] or 0 end,
  GetCenter = function(self) if self.center then return self.center[1], self.center[2] end end,
}
local METHODS = {
  Frame = {
    SetScript = function(self, k, f) self.scripts[k] = f end,
    RegisterEvent = function(self, e)
      if M.oldClient and (e == "TRADE_SKILL_DATA_SOURCE_CHANGED" or e == "NEW_RECIPE_LEARNED") then error("unknown event " .. e) end
      self.events[e] = true
    end,
    RegisterUnitEvent = function(self, e, unit) if M.oldClient then return false end self.events[e] = unit return true end,
    SetScale = function(self, s) if type(s) ~= "number" or s <= 0 then error("SetScale: bad scale") end self.scale = s end,
    GetScale = function(self) return self.scale or 1 end,
    SetFrameStrata = function(self, s) self.strata = s end,
    SetClampedToScreen = function(self, c) self.clamped = c end, SetMovable = function(self, v) self.movable = v end,
    EnableMouse = function(self, v) self.mouse = v end, RegisterForDrag = function(self, b) self.drag = b end,
    SetClampRectInsets = function(self, l, r, t, b) self.insets = { l, r, t, b } end,
    RegisterForClicks = function(self, ...) self.clicks = { ... } end,
    StartMoving = function(self) if not self.movable then error("StartMoving: not movable") end self.moving = true end,
    StopMovingOrSizing = function(self) self.moving = false end,
  },
  Texture = { SetColorTexture = function(self, r, g, b, a) self.color = { r, g, b, a } end,
    SetTexCoord = nop, SetVertexColor = nop,
    SetBlendMode = function(self, m) self.blend = m end, SetAlpha = function(self, a) self.alpha = a end,
    SetTexture = function(self, t) self.texture = t end },
  FontString = { SetFontObject = nop, SetWidth = nop, SetWordWrap = nop,
    SetText = function(self, t) self.text = t end, GetText = function(self) return self.text end,
    GetStringWidth = function(self) return #(self.text or "") * 7 end }, -- about 7 units a letter
  AnimationGroup = { SetLooping = function(self, l) self.looping = l end,
    SetScript = function(self, k, f) self.scripts[k] = f end,
    Play = function(self) self.playing = true self.playedHidden = M.ns and M.ns.icon and not M.ns.icon.shown self.played = (self.played or 0) + 1 end,
    Stop = function(self) self.playing = false end },
  Animation = { SetFromAlpha = function(self, a) self.from = a end, SetToAlpha = function(self, a) self.to = a end,
    SetDuration = function(self, d) self.duration = d end },
}
METHODS.Button = METHODS.Frame
local function widget(kind, name)
  local w = { kind = kind, name = name, shown = true, scripts = {}, events = {}, children = {} }
  local own = METHODS[kind] or {}
  local function child(k) return function(self) local c = widget(k) self.children[#self.children + 1] = c return c end end
  local make = {}
  if kind == "Frame" or kind == "Button" then
    make.CreateTexture, make.CreateFontString = child("Texture"), child("FontString")
  elseif kind == "Texture" then
    local group = child("AnimationGroup")
    make.CreateAnimationGroup = function(self)
      if M.noAnimations then error("CreateAnimationGroup failed") end
      return group(self)
    end
  elseif kind == "AnimationGroup" then
    make.CreateAnimation = child("Animation")
  end
  return setmetatable(w, { __index = function(_, k)
    local f = own[k] or make[k] or (kind ~= "AnimationGroup" and kind ~= "Animation" and REGION[k])
    if f then return f end
    if type(k) == "string" and k:find("^%u") then error(kind .. " has no method " .. k, 2) end
  end })
end
function CreateFrame(kind, name)
  local f = widget(kind, name)
  M.frames[#M.frames + 1] = f
  return f
end
UIParent = widget("Frame", "UIParent")
GameFontNormalOutline = {}
GameTooltip = {
  SetOwner = function(_, owner) M.tooltip, M.tipOwner = {}, owner end,
  AddLine = function(_, t, r, g, b, wrap)
    M.tooltip[#M.tooltip + 1] = t
    M.tipColor[t] = { r, g, b }
    if not wrap and #t > 40 then M.unwrapped = t end
  end,
  AddDoubleLine = function(_, a, b, lr, lg, lb, r, g, bl)
    M.tooltip[#M.tooltip + 1] = a .. " | " .. b
    M.tipColor[a] = { r, g, bl }
    M.tipLeft[a] = { lr, lg, lb }
  end,
  Show = function() M.tipShown = true end,
  ClearLines = function() M.tooltip, M.cleared = {}, (M.cleared or 0) + 1 end,
  Hide = function() M.tipOwner = nil end,
  IsOwned = function(_, f) return M.tipOwner == f end,
}

-- The Lua files the TOC names, in its order.
function M.tocFiles(root)
  local f = assert(io.open(root .. "/MoonclothForever.toc", "rb"))
  local files = {}
  for line in f:lines() do
    line = line:gsub("%s+$", "")
    if line ~= "" and not line:find("^#") then
      local file = line:gsub("\\", "/")
      assert(file:find("%.lua$"), "the toc names a file the tests cannot load: " .. file)
      files[#files + 1] = file
    end
  end
  f:close()
  return files
end

-- Loads the addon like the game does and logs the character in. Returns its private table.
function M.login(root)
  install()
  M.chat, M.sounds, M.timers, M.tickers, M.frames = {}, {}, {}, {}, {}
  M.tipOwner = nil
  SlashCmdList = {}
  local ns = {}
  M.loading = ns
  for _, file in ipairs(M.tocFiles(root)) do
    assert(loadfile(root .. "/" .. file))("MoonclothForever", ns)
  end
  M.boot = M.frames[1]
  M.fire("ADDON_LOADED", "SomeOtherAddon")
  M.fire("ADDON_LOADED", "MoonclothForever")
  M.fire("PLAYER_LOGIN")
  M.ns = ns
  return ns
end
function M.fire(event, ...)
  install()
  local reg = M.boot.events[event]
  if reg and (reg == true or reg == (...)) then M.boot.scripts.OnEvent(M.boot, event, ...) end
end
-- Opens, changes or closes the profession window.
function M.open(w) M.window = w M.fire("TRADE_SKILL_SHOW") end
function M.close() M.window = nil M.fire("TRADE_SKILL_CLOSE") end
-- Lets time pass, second by second, like the game's timers do.
function M.pass(sec)
  for _ = 1, sec do
    M.server, M.uptime = M.server + 1, M.uptime + 1
    install()
    for i = #M.timers, 1, -1 do
      if M.timers[i].at <= M.server then table.remove(M.timers, i).f() end
    end
    for _, f in ipairs(M.tickers) do f() end
  end
end
-- Jumps ahead without running every second (days of being logged in).
function M.jump(sec)
  M.server, M.uptime = M.server + sec, M.uptime + sec
  M.pass(1)
end
function M.slash(msg, alias) install() SlashCmdList["MOONCLOTHFOREVER"](msg) end
function M.said(pattern)
  for _, line in ipairs(M.chat) do if line:find(pattern, 1, true) then return true end end
  return false
end

M.reset()
return M
