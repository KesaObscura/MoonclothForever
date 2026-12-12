local ADDON, ns = ...
local L = ns.L

ns.VERSION = "1.0.0"
ns.BUILD = ("$Format:%h$"):match("^%x+$")
ns.VERSION_TEXT = ns.VERSION .. (ns.BUILD and " (" .. ns.BUILD .. ")" or "")

local SPELL = 18560               -- Mooncloth, the recipe
local ITEM = 14342                -- Mooncloth, the cloth
local ICON = "Interface\\Icons\\INV_Fabric_MoonRag_01"
local FALLBACK_CD = 4 * 86400     -- used only when the game names no cooldown
local SHORT_CD = 5                -- cooldowns this short are not the recipe's own
local WRAP = 2 ^ 32 / 1000
local GRACE = 10                  -- seconds after a craft or a login in which "no cooldown" is not believed
local SIZE = 44
local PREFIX = "|cffe6cc80Mooncloth Forever|r: "
local DEFAULTS = { scale = 1, locked = false, combat = true, sound = false, spell = SPELL }

local db, me, icon
local inCombat, snoozed, testMode = false, false, false
local dirty, scanDue, castAt, loginAt = false, false, nil, nil
local wasReady, primed = {}, false

local floor, ceil, format = math.floor, math.ceil, string.format

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(v) return not IsSecret(v) and type(v) == "number" end
local function Say(text) print(PREFIX .. text) end
local function Now()
  local t = GetServerTime and GetServerTime()
  if Num(t) then return t end
  return time()
end
local function Fighting() return inCombat or (InCombatLockdown and InCombatLockdown()) or false end

-- saved settings: anything of the wrong kind goes back to its default
local function InitDB()
  if type(MoonclothForeverDB) ~= "table" then MoonclothForeverDB = {} end
  db = MoonclothForeverDB
  for k, v in pairs(DEFAULTS) do
    if type(db[k]) ~= type(v) then db[k] = v end
  end
  if db.scale ~= db.scale or db.scale < 0.5 or db.scale > 2 then db.scale = 1 end
  if type(db.chars) ~= "table" then db.chars = {} end
  for key, c in pairs(db.chars) do
    if type(key) ~= "string" or type(c) ~= "table" then
      db.chars[key] = nil
    else
      if type(c.readyAt) ~= "number" then c.readyAt = 0 end
      if type(c.name) ~= "string" then c.name = nil end
      if type(c.realm) ~= "string" then c.realm = nil end
    end
  end
  local p = db.pos
  if type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number"
      or type(p.p) ~= "string" or type(p.rp) ~= "string" then
    db.pos = nil
  end
end

-- "Name-Realm" of the character that is logged in
local function ReadMe()
  local name = UnitName and UnitName("player")
  if IsSecret(name) or type(name) ~= "string" or name == "" then return end
  local realm = GetRealmName and GetRealmName()
  if IsSecret(realm) or type(realm) ~= "string" then realm = "" end
  realm = realm:gsub("[%s%-]", "")
  me = { key = name .. "-" .. realm, name = name, realm = realm }
end

-- the entry of this character; nil when it asked not to be tracked (`sure`: it just crafted)
local function Track(sure)
  if not me then return end
  local c = db.chars[me.key]
  if c and c.ignored and not sure then return end
  if not c then
    c = { readyAt = 0 }
    db.chars[me.key] = c
  end
  c.ignored = nil
  c.name, c.realm = me.name, me.realm
  return c
end

-- seconds until the recipe is off cooldown: 0 = none, nil = the game gives no answer now
local function SpellLeft(id)
  if Fighting() then return end
  local start, dur
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, info = pcall(C_Spell.GetSpellCooldown, id)
    if not ok or IsSecret(info) or type(info) ~= "table" then return end
    start, dur = info.startTime, info.duration
  elseif GetSpellCooldown then
    local ok
    ok, start, dur = pcall(GetSpellCooldown, id)
    if not ok then return end
  else
    return
  end
  if not Num(start) or not Num(dur) then return end
  if dur <= SHORT_CD then return 0 end
  local now = GetTime()
  -- the game counts the start in a clock that starts over: at a computer restart and after 49 days
  if start > now + WRAP / 2 then start = start - WRAP
  elseif start + dur < now - WRAP / 2 then start = start + WRAP end
  local left = start + dur - now
  if left > dur then left = dur end
  if left < 0 then left = 0 end
  return left
end

local function Call(f, ...)
  if not f then return end
  local ok, a, b = pcall(f, ...)
  if ok and not IsSecret(a) then return a, b end
end

-- a linked, guild or NPC profession window shows somebody else's recipes
local function Foreign()
  local T = C_TradeSkillUI
  if T and (Call(T.IsTradeSkillLinked) or Call(T.IsTradeSkillGuild) or Call(T.IsNPCCrafting)) then return true end
  return Call(IsTradeSkillLinked) and true or false
end

local function Knows(id)
  if Call(C_SpellBook and C_SpellBook.IsSpellKnown, id) == true then return true end
  if Call(IsPlayerSpell, id) == true then return true end
  if Call(IsSpellKnown, id) == true then return true end
  if Foreign() then return false end
  local info = Call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo, id)
  return type(info) == "table" and info.learned == true
end

local function BaseCooldown()
  local ms = Call(GetSpellBaseCooldown, db.spell)
  if Num(ms) and ms > 60000 then return ms / 1000 end
  return FALLBACK_CD
end

-- writes what was read for this character. A missing cooldown ends a stored wait only when the
-- source has named a real cooldown before (`trusted`), and not right after a craft or a login
local function Store(left, trusted)
  local now = Now()
  if left > 0 then
    local c = Track()
    if c then c.readyAt = now + floor(left + 0.5) end
    return
  end
  local old = db.chars[me.key]
  if old and old.ignored then return end
  if old and old.readyAt > now then
    if not trusted then return end
    if castAt and now - castAt < GRACE then return end
    if loginAt and GetTime() - loginAt < GRACE then dirty = true return end
  end
  Track().readyAt = 0
end

-- reads the recipe's cooldown of the character that is logged in
local function Refresh()
  if not db or not me then return end
  if Fighting() then dirty = true return end
  dirty = false
  local left = SpellLeft(db.spell)
  if not left then return end
  if left > 0 then db.live = true end
  local c = db.chars[me.key]
  if left > 0 or Knows(db.spell) or (c and not c.ignored) then Store(left, db.live) end
end

local function ItemOf(link)
  if IsSecret(link) or type(link) ~= "string" then return end
  return tonumber(link:match("item:(%d+)"))
end

-- the open profession window: is Mooncloth in it, and how long is it on cooldown
local function Scan()
  scanDue = false
  if not db or not me or Fighting() then return end
  local T = C_TradeSkillUI
  if Foreign() then return end
  if T and T.GetRecipeInfo then
    local id
    local info = Call(T.GetRecipeInfo, db.spell)
    if type(info) == "table" and info.learned == true then
      id = db.spell
    else
      local ids = Call(T.GetAllRecipeIDs)
      if type(ids) == "table" then
        for _, rid in ipairs(ids) do
          if ItemOf(Call(T.GetRecipeItemLink, rid)) == ITEM then
            local ri = Call(T.GetRecipeInfo, rid)
            if type(ri) == "table" and ri.learned == true then id = rid end
            break
          end
        end
      end
    end
    if id then
      db.spell = id
      local cd = Call(T.GetRecipeCooldown, id)
      cd = Num(cd) and cd > SHORT_CD and cd or 0
      if cd > 0 then db.liveWindow = true end
      Store(cd, db.liveWindow)
      return
    end
  end
  if GetNumTradeSkills and GetTradeSkillItemLink then
    local n = Call(GetNumTradeSkills)
    for i = 1, Num(n) and n or 0 do
      if ItemOf(Call(GetTradeSkillItemLink, i)) == ITEM then
        local link = Call(GetTradeSkillRecipeLink, i)
        local id = not IsSecret(link) and type(link) == "string" and tonumber(link:match("enchant:(%d+)"))
        if id then db.spell = id end
        local cd = Call(GetTradeSkillCooldown, i)
        cd = Num(cd) and cd > SHORT_CD and cd or 0
        if cd > 0 then db.liveWindow = true end
        Store(cd, db.liveWindow)
        return
      end
    end
  end
end

-- the character just made Mooncloth
local function Crafted()
  if not db or not me then return end
  local c = Track(true)
  castAt = Now()
  c.readyAt = castAt + BaseCooldown()
  dirty, scanDue = true, true
end

local function ShowName(c, key)
  local name = c.name or key:match("^(.-)%-") or key
  if me and c.realm and c.realm ~= "" and c.realm ~= me.realm then name = name .. "-" .. c.realm end
  return name
end

-- tracked characters: this one first, then ready ones, then by time left
local function Sorted()
  local list = {}
  for key, c in pairs(db.chars) do
    if not c.ignored then list[#list + 1] = { key = key, c = c, name = ShowName(c, key) } end
  end
  table.sort(list, function(a, b)
    local am, bm = me and a.key == me.key, me and b.key == me.key
    if am ~= bm then return am end
    if a.c.readyAt ~= b.c.readyAt then return a.c.readyAt < b.c.readyAt end
    return a.name < b.name
  end)
  return list
end

local function LeftText(sec)
  if sec <= 0 then return L.ready end
  local m = ceil(sec / 60)
  local d, h = floor(m / 1440), floor(m % 1440 / 60)
  m = m % 60
  if d > 0 then return format(L.fmtDH, d, h) end
  if h > 0 then return format(L.fmtHM, h, m) end
  return format(L.fmtM, m)
end
ns.LeftText = LeftText

local function Alert(name)
  snoozed = false
  Say(format(L.nowReady, name))
  if icon and icon.flashAnim then icon.flashAnim:Stop() icon.flashAnim:Play() end
  if db.sound and PlaySound then
    pcall(PlaySound, SOUNDKIT and SOUNDKIT.READY_CHECK or 8960, "Master")
  end
end

-- shows or hides the icon and names the ready tailors under it
local function Update()
  if not db or not icon then return end
  local now = Now()
  local first, count = nil, 0
  for _, e in ipairs(Sorted()) do
    local ready = e.c.readyAt <= now
    if ready then
      count = count + 1
      first = first or e.name
      if primed and not wasReady[e.key] then Alert(e.name) end
    end
    wasReady[e.key] = ready
  end
  for key in pairs(wasReady) do
    if not db.chars[key] or db.chars[key].ignored then wasReady[key] = nil end
  end
  primed = true
  local show = testMode or (count > 0 and not snoozed and not (db.combat and Fighting()))
  if show then
    local text = first or L.test
    if count > 1 then text = format(L.more, first, count - 1) end
    icon.label:SetText(text)
    icon:Show()
  else
    icon:Hide()
  end
end

local function Rows(add)
  local list, now = Sorted(), Now()
  for _, e in ipairs(list) do
    local left = e.c.readyAt - now
    add(e.name, LeftText(left), left <= 0)
  end
  return #list
end

local function FillTooltip(tt, hints)
  tt:AddDoubleLine("Mooncloth Forever", "v" .. ns.VERSION_TEXT, 0.9, 0.8, 0.5, 1, 0.82, 0)
  local n = Rows(function(name, text, ready)
    if ready then tt:AddDoubleLine(name, text, 1, 1, 1, 0.2, 1, 0.2)
    else tt:AddDoubleLine(name, text, 1, 1, 1, 0.7, 0.7, 0.7) end
  end)
  if n == 0 then tt:AddLine(L.tipNone, 1, 1, 1, true) end
  if hints then
    if not db.locked then tt:AddLine(L.tipDrag, 0.6, 0.8, 1) end
    tt:AddLine(L.tipHide, 0.6, 0.8, 1)
  end
end

local function PrintList()
  if not db then return end
  local lines = {}
  local n = Rows(function(name, text, ready)
    lines[#lines + 1] = "  " .. name .. ": " .. (ready and "|cff33ff33" or "|cffbbbbbb") .. text .. "|r"
  end)
  if n == 0 then Say(L.tipNone) return end
  Say(L.listHead)
  for _, line in ipairs(lines) do print(line) end
end

local function Place()
  local p = db.pos
  icon:ClearAllPoints()
  if p then icon:SetPoint(p.p, UIParent, p.rp, p.x, p.y)
  else icon:SetPoint("CENTER", UIParent, "CENTER", 0, 180) end
  icon:SetScale(db.scale)
end

local function Snooze()
  if testMode then return end
  snoozed = true
  Say(L.hidden)
  Update()
end

local function CreateIcon()
  local f = CreateFrame("Button", "MoonclothForeverIcon", UIParent)
  f:SetSize(SIZE, SIZE)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("RightButtonUp")
  local shadow = f:CreateTexture(nil, "BACKGROUND")
  shadow:SetPoint("TOPLEFT", -2, 2)
  shadow:SetPoint("BOTTOMRIGHT", 2, -2)
  shadow:SetColorTexture(0, 0, 0, 0.8)
  local tex = f:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints()
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local file = Call(C_Item and C_Item.GetItemIconByID, ITEM)
  tex:SetTexture((type(file) == "number" or type(file) == "string") and file or ICON)
  -- golden light around the icon, pulsing
  local glow = f:CreateTexture(nil, "OVERLAY")
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.82, 0.25)
  glow:SetPoint("CENTER")
  glow:SetSize(SIZE * 1.8, SIZE * 1.8)
  local ag = glow:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1)
  a:SetToAlpha(0.35)
  a:SetDuration(0.8)
  ag:Play()
  -- one white flash when a tailor becomes ready
  local flash = f:CreateTexture(nil, "OVERLAY", nil, 6)
  flash:SetAllPoints()
  flash:SetColorTexture(1, 1, 1, 1)
  flash:SetBlendMode("ADD")
  flash:SetAlpha(0)
  local fg = flash:CreateAnimationGroup()
  local fa = fg:CreateAnimation("Alpha")
  fa:SetFromAlpha(0.8)
  fa:SetToAlpha(0)
  fa:SetDuration(0.7)
  fg:SetScript("OnFinished", function() flash:SetAlpha(0) end)
  f.flashAnim = fg
  -- the game's outlined font object keeps every alphabet
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local outlined = _G.GameFontNormalOutline
  if outlined then f.label:SetFontObject(outlined) end
  f.label:SetPoint("TOP", f, "BOTTOM", 0, -4)

  f:SetScript("OnDragStart", function(self)
    if not db.locked then self.dragging = true self:StartMoving() end
  end)
  local function Drop(self)
    if not self.dragging then return end
    self.dragging = nil
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    if type(p) == "string" and Num(x) and Num(y) then
      db.pos = { p = p, rp = type(rp) == "string" and rp or p, x = x, y = y }
    end
  end
  f:SetScript("OnDragStop", Drop)
  f:SetScript("OnHide", Drop) -- hidden while being dragged: it is put down where it is
  f:SetScript("OnClick", function(_, button)
    if button == "RightButton" then Snooze() end
  end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    FillTooltip(GameTooltip, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  icon = f
  ns.icon = f
  Place()
end

local function Flip(key, onText, offText)
  db[key] = not db[key]
  Say(db[key] and onText or offText)
  Update()
end

local function Forget(name)
  if name == "" then
    if not me then return end
    local c = db.chars[me.key]
    if not c or c.ignored then Say(format(L.forgetNone, me.name)) return end
    c.ignored = true
    Say(format(L.forgotMe, me.name))
    Update()
    return
  end
  local low = name:lower()
  for _, e in ipairs(Sorted()) do
    if e.name == name or e.key == name or e.name:lower() == low or e.key:lower() == low then
      if me and e.key == me.key then return Forget("") end
      db.chars[e.key] = nil
      Say(format(L.forgot, e.name))
      Update()
      return
    end
  end
  Say(format(L.forgetNone, name))
end

local HELP = { "helpHead", "helpList", "helpTest", "helpScale", "helpLock", "helpCombat",
  "helpSound", "helpShow", "helpReset", "helpForget" }
ns.HELP = HELP

local function Slash(msg)
  if not db then return end
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" or cmd == "list" then
    PrintList()
  elseif cmd == "test" then
    testMode = not testMode
    Say(testMode and L.testOn or L.testOff)
    Update()
  elseif cmd == "show" then
    snoozed = false
    Say(L.shown)
    Update()
  elseif cmd == "scale" then
    local n = tonumber((rest:gsub(",", "."):gsub("%%", "")))
    if n and n == n and n <= 5 then n = n * 100 end
    if not n or n ~= n or n < 50 or n > 200 then Say(L.scaleUse) return end
    db.scale = floor(n + 0.5) / 100
    if icon then icon:SetScale(db.scale) end
    Say(format(L.scaleSet, floor(n + 0.5)))
  elseif cmd == "lock" then
    Flip("locked", L.lockOn, L.lockOff)
  elseif cmd == "combat" then
    Flip("combat", L.combatOn, L.combatOff)
  elseif cmd == "sound" then
    Flip("sound", L.soundOn, L.soundOff)
  elseif cmd == "reset" then
    db.pos, db.scale = nil, 1
    if icon then Place() end
    Say(L.resetDone)
  elseif cmd == "forget" then
    Forget(rest)
  else
    for _, k in ipairs(HELP) do
      if k == "helpHead" then Say(L[k]) else print("  " .. L[k]) end
    end
  end
end
ns.Slash = Slash
SLASH_MOONCLOTHFOREVER1 = "/mcf"
SLASH_MOONCLOTHFOREVER2 = "/mooncloth"
SlashCmdList["MOONCLOTHFOREVER"] = Slash

function MoonclothForever_OnCompartmentClick() PrintList() end
function MoonclothForever_OnCompartmentEnter(_, frame)
  if not db then return end
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  FillTooltip(GameTooltip, false)
  GameTooltip:AddDoubleLine(L.cmpClick, L.cmpList, 1, 0.82, 0, 1, 1, 1)
  GameTooltip:Show()
end
function MoonclothForever_OnCompartmentLeave() GameTooltip:Hide() end

-- once a second: catch up on what could not be read earlier, then show or hide
local function Tick()
  if scanDue and not Fighting() then Scan() end
  if dirty and not Fighting() then Refresh() end
  Update()
end
ns.Tick = Tick

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_DISABLED")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
if not (boot.RegisterUnitEvent and pcall(boot.RegisterUnitEvent, boot, "UNIT_SPELLCAST_SUCCEEDED", "player")) then
  pcall(boot.RegisterEvent, boot, "UNIT_SPELLCAST_SUCCEEDED")
end
for _, e in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
    "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
  pcall(boot.RegisterEvent, boot, e) -- an event this client does not have is left out
end
boot:SetScript("OnEvent", function(_, event, a, _, c)
  if event == "ADDON_LOADED" then
    if a == ADDON then InitDB() end
  elseif event == "PLAYER_LOGIN" then
    if not db then InitDB() end
    ReadMe()
    inCombat = InCombatLockdown and InCombatLockdown() and true or false
    loginAt = GetTime()
    CreateIcon()
    Refresh()
    Update()
    dirty = true -- the game may answer only a moment after login
    C_Timer.NewTicker(1, Tick)
    C_Timer.After(10, function() dirty = true end)
  elseif not db or not icon then
    return
  elseif event == "PLAYER_REGEN_DISABLED" then
    inCombat = true
    Update()
  elseif event == "PLAYER_REGEN_ENABLED" then
    inCombat = false
    dirty = true
    Update()
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if not IsSecret(a) and a == "player" and Num(c) and (c == db.spell or c == SPELL) then
      Crafted()
      Update()
    end
  elseif event:find("^TRADE_SKILL") then
    scanDue = true
  else
    dirty = true
  end
end)
