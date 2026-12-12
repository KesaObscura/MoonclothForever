-- Minimal World of Warcraft: Forever mock for headless tests (Lua 5.1).
-- A secret value may be stored and passed on; comparing, arithmetic and concatenation raise.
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
function issecretvalue(v) return SECRET[v] ~= nil end

-- Sets the world back: one account, nobody logged in.
function M.reset()
  M.server, M.uptime = 1000000, 5000   -- server clock and seconds since the computer started
  M.combat = false
  M.name, M.realm = "Tailor", "Realm"
  M.cd = nil            -- { start, duration } of the recipe, in uptime seconds
  M.known = false       -- the spell book says the character knows the recipe
  M.spellApi = "new"    -- "new" (C_Spell), "old" (GetSpellCooldown), "none"
  M.baseCd = nil        -- GetSpellBaseCooldown in ms
  M.linked = false      -- the open profession window is somebody else's
  M.recipes = nil       -- modern profession window: { [id] = { item =, learned =, cd = } }
  M.skills = nil        -- old profession window: { { item =, spell =, cd = }, ... }
  M.chat, M.sounds, M.timers, M.tickers = {}, {}, {}, {}
  M.frames, M.tooltip = {}, {}
  M.locale = M.locale or "enUS"
end

function GetTime() return M.uptime end
function GetServerTime() return M.server end
function GetLocale() return M.locale end
function InCombatLockdown() return M.combat end
function UnitName() return M.name end
function GetRealmName() return M.realm end
function print(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  M.chat[#M.chat + 1] = table.concat(t, " ")
end
function PlaySound(id) M.sounds[#M.sounds + 1] = id end
SlashCmdList = {}
C_Timer = {
  After = function(sec, f) M.timers[#M.timers + 1] = { at = M.server + sec, f = f } end,
  NewTicker = function(_, f) M.tickers[#M.tickers + 1] = f end,
}

local function cooldown()
  if M.combat then return M.secret(0), M.secret(0) end
  if not M.cd then return 0, 0 end
  return M.cd[1], M.cd[2]
end
local function install()
  C_Spell, GetSpellCooldown, C_SpellBook, C_TradeSkillUI = nil, nil, nil, nil
  GetNumTradeSkills, GetTradeSkillItemLink, GetTradeSkillRecipeLink, GetTradeSkillCooldown = nil, nil, nil, nil
  if M.spellApi == "new" then
    C_Spell = { GetSpellCooldown = function(id)
      M.asked = id
      local s, d = cooldown()
      return { startTime = s, duration = d, isEnabled = true }
    end }
    C_SpellBook = { IsSpellKnown = function() return M.known end }
  elseif M.spellApi == "old" then
    GetSpellCooldown = function(id) M.asked = id return cooldown() end
    IsPlayerSpell = function() return M.known end
  end
  if M.spellApi ~= "old" then IsPlayerSpell = nil end
  GetSpellBaseCooldown = M.baseCd and function() return M.baseCd end or nil
  if M.recipes then
    C_TradeSkillUI = {
      GetRecipeInfo = function(id) local r = M.recipes[id] return r and { learned = r.learned } end,
      GetAllRecipeIDs = function()
        local t = {}
        for id in pairs(M.recipes) do t[#t + 1] = id end
        table.sort(t)
        return t
      end,
      GetRecipeItemLink = function(id) local r = M.recipes[id] return r and ("|Hitem:" .. r.item .. ":0|h[x]|h") end,
      GetRecipeCooldown = function(id) local r = M.recipes[id] return r and r.cd end,
      IsTradeSkillLinked = function() return M.linked end,
    }
  end
  if M.skills then
    GetNumTradeSkills = function() return #M.skills end
    GetTradeSkillItemLink = function(i) return "|Hitem:" .. M.skills[i].item .. ":0|h[x]|h" end
    GetTradeSkillRecipeLink = function(i) return "|Henchant:" .. M.skills[i].spell .. "|h[x]|h" end
    GetTradeSkillCooldown = function(i) return M.skills[i].cd end
  end
end

-- Widgets: every method exists and does nothing, except the few the tests look at.
local function widget(kind, name)
  local w = { kind = kind, name = name, shown = true, scripts = {}, events = {}, children = {} }
  local methods = {}
  function methods:Show() self.shown = true end
  function methods:Hide() self.shown = false end
  function methods:IsShown() return self.shown end
  function methods:SetScript(k, f) self.scripts[k] = f end
  function methods:GetScript(k) return self.scripts[k] end
  function methods:RegisterEvent(e)
    if e == "TRADE_SKILL_DATA_SOURCE_CHANGED" and M.oldEvents then error("unknown event") end
    self.events[e] = true
  end
  function methods:RegisterUnitEvent(e, unit) self.events[e] = unit end
  function methods:SetText(t) self.text = t end
  function methods:GetText() return self.text end
  function methods:SetScale(s) self.scale = s end
  function methods:GetScale() return self.scale end
  function methods:SetPoint(...) self.point = { ... } end
  function methods:ClearAllPoints() self.point = nil end
  function methods:GetPoint() local p = self.point or {} return p[1], p[2], p[3], p[4], p[5] end
  function methods:StartMoving() self.moving = true end
  function methods:StopMovingOrSizing() self.moving = false end
  function methods:SetTexture(t) self.texture = t end
  function methods:Play() self.played = (self.played or 0) + 1 end
  local function child(k) return function(self) local c = widget(k) self.children[#self.children + 1] = c return c end end
  methods.CreateTexture, methods.CreateFontString = child("Texture"), child("FontString")
  methods.CreateAnimationGroup, methods.CreateAnimation = child("AnimationGroup"), child("Animation")
  local function nop() end
  return setmetatable(w, { __index = function(_, k)
    if methods[k] then return methods[k] end
    if type(k) == "string" and k:find("^%u") then return nop end   -- any other widget method
  end })
end
function CreateFrame(kind, name)
  local f = widget(kind, name)
  M.frames[#M.frames + 1] = f
  return f
end
UIParent = widget("Frame", "UIParent")
GameTooltip = widget("GameTooltip", "GameTooltip")
function GameTooltip:SetOwner() M.tooltip = {} end
function GameTooltip:AddLine(t) M.tooltip[#M.tooltip + 1] = t end
function GameTooltip:AddDoubleLine(a, b) M.tooltip[#M.tooltip + 1] = a .. " | " .. b end

-- Loads the addon like the game does and logs the character in. Returns its private table.
function M.login(root)
  install()
  M.chat, M.sounds, M.timers, M.tickers, M.frames = {}, {}, {}, {}, {}
  local ns = {}
  for _, file in ipairs({ "Locale.lua", "Core.lua" }) do
    assert(loadfile(root .. "/" .. file))("MoonclothForever", ns)
  end
  M.boot = M.frames[1]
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
-- Lets time pass, second by second, like the game's timers do.
function M.pass(sec)
  install()
  for _ = 1, sec do
    M.server, M.uptime = M.server + 1, M.uptime + 1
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
function M.slash(msg) install() SlashCmdList["MOONCLOTHFOREVER"](msg) end
function M.said(pattern)
  for _, line in ipairs(M.chat) do if line:find(pattern, 1, true) then return true end end
  return false
end

M.reset()
return M
