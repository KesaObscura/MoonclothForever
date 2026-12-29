local ADDON, ns = ...
local L = ns.L

ns.VERSION = "1.0.8"
ns.BUILD = ("$Format:%h$"):match("^%x+$")
ns.VERSION_TEXT = ns.VERSION .. (ns.BUILD and " (" .. ns.BUILD .. ")" or "")

local SPELL = 18560               -- Mooncloth, the recipe
local ITEM = 14342                -- Mooncloth, the cloth
local ICON = "Interface\\Icons\\INV_Fabric_MoonRag_01"
local DAY = 86400
local FALLBACK_CD = 342000        -- 3 days 23 hours, as the game names it; used only when it names none
local MIN_CD = 3600               -- a shorter cooldown under the recipe's number is not the recipe's own
local SHORT = 5                   -- a wait this short is left to the clock
local WRAP = 2 ^ 32 / 1000
local GRACE = 10                  -- seconds after login in which the spell book is not believed yet
local CONFIRM = 3                 -- times in a row the open window must show no cooldown
local CALM = 60                   -- seconds the game must keep saying "no cooldown" before a wait ends early
local MIN_TIME = 1.6e9            -- a clock reading before 2020 is not believed
local SIZE = 44
local COLOR = "e6cc80"             -- the addon's colour: chat prefix, tooltip title, name in the addon list
local PREFIX = "|cff" .. COLOR .. "Mooncloth Forever|r: "
local DEFAULTS = { scale = 1, locked = false, combat = true, sound = false }

local db, me, icon
local inCombat, testMode = false, false
local snoozed = false    -- the icon is hidden: every ready tailor was hidden by hand (`c.hid`, saved)
local dirty, scanDue, windowOpen = false, false, false
local loginAt          -- GetTime() at login
local sawWait = false  -- the game has named this character's running cooldown in this session
local emptyAt          -- when the spell first named no cooldown against a stored wait
local bookNoAt         -- since when the spell book says the recipe is not known
local winWait          -- the own Tailoring window named a wait in this session
local emptyScans = 0   -- times in a row the open window showed the recipe without a cooldown
local winEmptyAt = 0   -- when the window began to show no cooldown
local limit = FALLBACK_CD + DAY  -- no wait can be longer than this
local wasReady, primed = {}, false
local fresh              -- the key of a tailor just written down for the first time: told in chat
local remind             -- after login: say once on a hidden tailor that its icon is hidden
local wanted             -- whether the icon was last meant to show
local other              -- another addon hid the icon while it was meant to show: left hidden

local floor, ceil, format = math.floor, math.ceil, string.format

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(v) return not IsSecret(v) and type(v) == "number" and v == v end
local function Say(text) print(PREFIX .. text) end
local function Fighting() return inCombat or (InCombatLockdown and InCombatLockdown()) or false end

-- calls a game function that may be missing; a secret or failed answer counts as none
local function Call(f, ...)
  if not f then return end
  local ok, a = pcall(f, ...)
  if ok and not IsSecret(a) then return a end
end

-- the time of day as a number; the last good reading when the clocks answer nothing believable.
-- A reading before 2020 is not believed, nor one more than a day ahead of the last good reading of
-- the same clock plus the time played since. The server's first reading is always believed.
-- `fromServer`: the reading came from the server clock
local goodNow, fromServer
local last = { [true] = {}, [false] = {} } -- per clock: the last good reading and GetTime() then
local function Good(t, server)
  if not Num(t) or t <= MIN_TIME then return false end
  -- the computer's clock is held to the server's when it has no good reading of its own yet
  local l = last[server].t and last[server] or not server and last[true]
  if not (l and l.t) then return true end
  local since = Call(GetTime)
  if not Num(since) then return false end
  if since < l.at then l.at = since end -- the computer's uptime counter wrapped: measure from now
  return t <= l.t + (since - l.at) + DAY
end
local function Take(t, server)
  last[server].t, last[server].at = t, Call(GetTime) or 0
  goodNow = t
  return t
end
local function Now()
  local t = Call(GetServerTime)
  fromServer = Good(t, true)
  if fromServer then return Take(t, true) end
  t = Call(time)
  if Good(t, false) then return Take(t, false) end
  return goodNow
end

-- the places of this addon's code that led to an error (" < Core.lua:12 < Core.lua:34"), kept for Safe
local trace
local function Trace(err)
  trace = ""
  err = tostring(err)
  local stack = debugstack and debugstack(2, 12, 0) or debug and debug.traceback and debug.traceback("", 2)
  if type(stack) ~= "string" then return err end
  local where = {}
  for row in stack:gmatch("[^\n]+") do
    if row:find("xpcall", 1, true) then break end -- the rest is how Safe was reached
    local file, line = row:match("([%w_]+%.lua)[\"%]]*:(%d+): in")
    if file then
      local at = file .. ":" .. line
      if #where < 3 and not err:find(at .. ":", 1, true) and where[#where] ~= at then where[#where + 1] = at end
    end
  end
  if #where > 0 then trace = " < " .. table.concat(where, " < ") end
  return err
end

-- runs `f`; an error is told in chat once per text, at most a few, instead of stopping the addon
local told, nTold = {}, 0
local function Safe(f, ...)
  local args, count = { ... }, select("#", ...)
  trace = nil
  local ok, err = xpcall(function() return f(unpack(args, 1, count)) end, Trace)
  if not ok then
    err = tostring(err)
    if not told[err] and nTold < 5 then
      told[err], nTold = true, nTold + 1
      Say(format(L.failed, err .. (trace or "")))
    end
  end
  return ok
end

-- saved settings: anything of the wrong kind goes back to its default
local function InitDB()
  if type(MoonclothForeverDB) ~= "table" then MoonclothForeverDB = {} end
  db = MoonclothForeverDB
  db.v = math.max(Num(db.v) and db.v or 0, 1)
  for k, v in pairs(DEFAULTS) do
    if type(db[k]) ~= type(v) then db[k] = v end
  end
  if not Num(db.scale) or db.scale < 0.5 or db.scale > 2 then db.scale = 1 end
  if type(db.chars) ~= "table" then db.chars = {} end
  for key, c in pairs(db.chars) do
    if type(key) ~= "string" or key == "" or type(c) ~= "table" then
      db.chars[key] = nil
    else
      if not Num(c.readyAt) then c.readyAt = 0 end
      if type(c.name) ~= "string" or c.name == "" then c.name = nil end
      if type(c.realm) ~= "string" then c.realm = nil end
      c.ignored, c.gone, c.book = c.ignored == true or nil, c.gone == true or nil, c.book == true or nil
      c.hid = c.hid == true or nil
    end
  end
  local p = db.pos
  if type(p) ~= "table" or not Num(p.x) or not Num(p.y)
      or p.x < 0 or p.y < 0 or p.x > 20000 or p.y > 20000 then
    db.pos = nil
  elseif not (Num(p.w) and Num(p.h) and p.w > 0 and p.h > 0) then
    p.w, p.h = nil, nil
  end
end

-- "Name Surname-Realm" of the character that is logged in. `me.old`: keys an older version may
-- have saved it under (first name alone; no realm)
local function ReadMe()
  if not UnitName then return end
  local ok, name, surname = pcall(UnitName, "player")
  if not ok or IsSecret(name) or type(name) ~= "string" or name == "" then return end
  if UNKNOWNOBJECT and name == UNKNOWNOBJECT then return end -- not known yet: asked again later
  local realm = GetRealmName and GetRealmName()
  if IsSecret(realm) or type(realm) ~= "string" then return end -- asked again later
  realm = realm:gsub("[%s%-]", "") -- may stay empty: this game names no realm
  local full = name
  if type(surname) == "string" and not IsSecret(surname) and surname ~= "" then full = name .. " " .. surname end
  me = { key = full .. "-" .. realm, name = full, first = name, realm = realm, old = {} }
  if full ~= name then me.old[#me.old + 1] = name .. "-" .. realm end
  if realm ~= "" then me.old[#me.old + 1] = full .. "-" end
end

-- another tracked character with this first name: an entry under the first name alone may be its.
-- A forgotten or gone one does not count
local function Namesake()
  local lead, tail = me.first .. " ", "-" .. me.realm
  for k, c in pairs(db.chars) do
    if k ~= me.key and type(c) == "table" and not c.ignored and not c.gone
      and k:sub(1, #lead) == lead and k:sub(-#tail) == tail then
      return true
    end
  end
end

-- an entry under an older key moves to this character, once the game says it knows the recipe.
-- With an entry of its own, the older one is dropped (the own wait counts), so it cannot turn
-- ready on its own later. An entry under the first name alone stays untouched while another
-- tracked character has the same first name: it may be that one's
local function Adopt()
  if not me then return end
  for _, before in ipairs(me.old) do
    local c, own = db.chars[before], db.chars[me.key]
    if c and before == me.first .. "-" .. me.realm and Namesake() then
      -- left as it is
    elseif c and own then
      db.chars[before], wasReady[before] = nil, nil -- the own entry is the newer one: its wait counts
    elseif c then
      db.chars[me.key], db.chars[before] = c, nil
      c.name, c.realm = me.name, me.realm
      wasReady[me.key], wasReady[before] = wasReady[before], nil
    end
  end
end

-- the entry of this character; nil when it asked not to be tracked (`sure`: it just crafted)
local function Track(sure)
  local c = db.chars[me.key]
  if c and c.ignored and not sure then return end
  if not c then
    c = { readyAt = 0 }
    db.chars[me.key] = c
    wasReady[me.key] = true -- a tailor seen for the first time is not announced
    fresh = me.key
  end
  c.ignored, c.gone = nil, nil
  c.name, c.realm = me.name, me.realm
  return c
end

-- seconds until the recipe is off cooldown: 0 = none, nil = the game gives no answer now
local function SpellLeft()
  if Fighting() then return end
  local info = Call(C_Spell and C_Spell.GetSpellCooldown, SPELL)
  if type(info) ~= "table" then return end
  local start, dur = info.startTime, info.duration
  if not Num(start) or not Num(dur) then return end
  if dur <= 0 then return 0 end
  if dur < MIN_CD then return end -- a short cooldown hides the recipe's own: no answer
  local now = GetTime()
  -- a start counted before the clock wrapped around is moved next to now
  if start > now + WRAP / 2 then start = start - WRAP
  elseif start + dur < now - WRAP / 2 then start = start + WRAP end
  local left = start + dur - now
  if left > dur then left = dur end
  if left < 0 then left = 0 end
  return left
end

-- a linked or guild profession window shows somebody else's recipes
local function Foreign()
  local T = C_TradeSkillUI
  if not T then return false end
  return (Call(T.IsTradeSkillLinked) or Call(T.IsTradeSkillGuild) or Call(T.IsTradeSkillGuildMember)
    or Call(T.IsNPCCrafting)) and true or false
end

-- true / false as the spell book says, nil when it does not answer
local function InBook()
  local known = Call(C_SpellBook and C_SpellBook.IsSpellKnown, SPELL)
  if type(known) == "boolean" then return known end
end

local function Learned()
  if Foreign() then return false end
  local info = Call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo, SPELL)
  return type(info) == "table" and info.learned == true
end

-- another profession's window says nothing about Mooncloth; without a number, professions are compared by name
local function Text(v) return not IsSecret(v) and type(v) == "string" and v ~= "" and v or nil end
local function OtherProfession(T)
  local open, own = Call(T.GetBaseProfessionInfo), Call(T.GetProfessionInfoByRecipeID, SPELL)
  if type(open) ~= "table" or type(own) ~= "table" then return false end
  local id = Num(open.professionID) and open.professionID > 0 and open.professionID
  if id and Num(own.professionID) then return id ~= own.professionID and id ~= own.parentProfessionID end
  local name = Text(open.professionName)
  local a, b = Text(own.professionName), Text(own.parentProfessionName)
  if name and (a or b) then return name ~= a and name ~= b end
  return false
end

-- the character's own profession window is open and shows the recipe as learned
local function OwnWindow()
  return windowOpen and Learned() and not OtherProfession(C_TradeSkillUI)
end

-- the first seconds after login: the game may not name a running cooldown yet
local function Early() return not loginAt or GetTime() - loginAt < GRACE end

local function BaseCooldown()
  local ms = Call(GetSpellBaseCooldown, SPELL)
  if Num(ms) and ms >= MIN_CD * 1000 then return ms / 1000 end
  return FALLBACK_CD
end

-- the game names a running cooldown for this character
local function SetWait(left)
  if left <= SHORT then return end
  local now = Now()
  if not now then return end
  local c = Track()
  if c then c.readyAt, c.hid = now + ceil(left) + 1, nil end -- a second late rather than early
end

-- the game names no cooldown for this character. A stored wait ends only when `sure`; a new tailor
-- is written down only when the game has had time to answer
local function SetReady(sure)
  local c = db.chars[me.key]
  if c and c.ignored then return end
  local now = Now()
  if c and (not now or c.readyAt > now) and not sure then return end
  if not c and Early() then return end
  Track().readyAt = 0
end

-- may an empty answer end a stored wait: only after a wait was seen in this session, and when the
-- answer is still empty a minute later (right after login the game may name none for a while)
local function Sure(c)
  local now = Now()
  if not sawWait or not c or not now or c.readyAt <= now then emptyAt = nil return false end
  if not emptyAt then emptyAt = GetTime() return false end
  return GetTime() - emptyAt >= CALM
end

-- reads the recipe's cooldown of the character that is logged in
local function Refresh()
  if not db or not me then return end
  if Fighting() then return end -- stays due until the fight is over
  dirty = false
  local left = SpellLeft()
  if not left then
    emptyAt = nil -- an empty answer counts only next to another one
    if not db.chars[me.key] and InBook() == true then dirty = true end -- a new tailor: asked again at once
    return
  end
  local book = InBook()
  -- the recipe list counts only while the spell book does not say no: it may still show a window
  -- that was somebody else's
  local known = book == true or (book == nil and left == 0 and Learned())
  if left > 0 or known then Adopt() end
  local c = db.chars[me.key]
  if book ~= false then bookNoAt = nil end
  if c and c.gone and (book == true or left > 0) then c.gone = nil end
  if left > 0 then
    sawWait, emptyAt = true, nil
    SetWait(left)
  elseif known then
    SetReady(Sure(c))
  elseif c and not c.ignored then
    -- the spell book knew the recipe on this character before and now says it is gone
    if c.gone then return end
    if c.book and book == false and not Early() and not Foreign() then
      -- believed when the spell book still says so some seconds later; the entry is kept, hidden
      bookNoAt = bookNoAt or GetTime()
      if GetTime() - bookNoAt < GRACE then return end
      if not OwnWindow() then
        c.gone, c.hid = true, nil
        wasReady[me.key] = nil
        Say(format(L.gone, c.name or me.key))
        return
      end
      c.book, bookNoAt = nil, nil -- the own open window shows it all the same: the spell book is wrong here
    end
    SetReady(Sure(c))
  end
  c = db.chars[me.key]
  if c and book == true then c.book = true end
end

-- the character's own open profession window: is Mooncloth in it, and is it on cooldown
local function Scan()
  scanDue = false
  if not db or not me or not windowOpen then return end
  if Fighting() then scanDue = true return end
  local T = C_TradeSkillUI
  if not T or not T.GetRecipeCooldown or Foreign() then return end
  if OtherProfession(T) then emptyScans = 0 return end
  local info = Call(T.GetRecipeInfo, SPELL)
  if type(info) ~= "table" or info.learned ~= true then emptyScans = 0 return end
  Adopt()
  local read, cd = pcall(T.GetRecipeCooldown, SPELL)
  if not read or IsSecret(cd) then return end -- no answer is not "no cooldown"
  if Num(cd) and cd > 0 then
    emptyScans = 0
    SetWait(cd)
    winWait = true
    return
  end
  -- no cooldown shown: believed against a stored wait only after this window named a wait in
  -- this session, when it keeps saying so, and when the spell itself has said no wait for a minute
  local left = SpellLeft()
  if left and left > SHORT then emptyScans = 0 return end
  emptyScans = emptyScans + 1
  if emptyScans == 1 then winEmptyAt = GetTime() end
  local calm = GetTime() - winEmptyAt >= CALM
  SetReady(winWait and emptyScans >= CONFIRM and left ~= nil and calm)
  local c, now = db.chars[me.key], Now()
  if winWait and c and now and c.readyAt > now then scanDue = true end -- looked at again each second
end

-- the character just made Mooncloth
local function Crafted()
  if not db or not me then return end
  Adopt()
  local c, now = Track(true), Now()
  if now then c.readyAt, c.hid = now + BaseCooldown(), nil end
  sawWait, winWait, emptyScans = false, false, 0
  dirty, scanDue = true, true
end

local function ShowName(c, key)
  local name = c.name or key:match("^(.+)%-") or key
  if c.realm and c.realm ~= "" and not (me and c.realm == me.realm) then name = name .. "-" .. c.realm end
  return (name:gsub("|", "||"))
end

-- tracked characters: this one first, then ready ones, then by time left
local function Sorted()
  local list = {}
  for key, c in pairs(db.chars) do
    if not c.ignored and not c.gone then
      local name = ShowName(c, key)
      list[#list + 1] = { key = key, c = c, name = name, short = c.name and c.name:gsub("|", "||") or name }
    end
  end
  table.sort(list, function(a, b)
    local am, bm = me and a.key == me.key or false, me and b.key == me.key or false
    if am ~= bm then return am end
    if a.c.readyAt ~= b.c.readyAt then return a.c.readyAt < b.c.readyAt end
    return a.key < b.key
  end)
  return list
end

local function LeftText(sec)
  if sec <= 0 then return L.ready end
  -- days and hours count down as the game's own Tailoring window does; the last hour in minutes
  local d, h = floor(sec / DAY), floor(sec % DAY / 3600)
  if d > 0 then return format(L.fmtDH, d, h) end
  if h > 0 then return format(L.fmtHM, h, floor(sec % 3600 / 60)) end
  return format(L.fmtM, math.min(59, ceil(sec / 60)))
end
ns.LeftText = LeftText

local function Ring()
  if db.sound and PlaySound then
    pcall(PlaySound, SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_2 or 12867, "Master")
  end
end

-- the icon comes back, whoever hid it
local function Unhide()
  for _, c in pairs(db.chars) do c.hid = nil end
  snoozed, other, wanted = false, false, nil
end

-- tailors that became ready while playing: one chat line and one sound; ends a hiding by another
-- addon, unless they were hidden by hand before they could be told
local function Alert(names)
  if not snoozed then other, wanted = false, nil end
  Say(format(L.nowReady, table.concat(names, ", ")))
  Ring()
end

-- a wait longer than the recipe allows is cut; it is saved so only by the server's clock
local function ReadyAt(c, now)
  if c.readyAt - now <= limit then return c.readyAt end
  local at = now + limit - DAY
  if fromServer then c.readyAt = at end
  return at
end

-- the name under the icon stays on the screen like the icon itself
local function KeepOnScreen()
  local w = Call(icon.label.GetStringWidth, icon.label)
  local side = Num(w) and math.max(0, (math.min(w, SIZE * 4) - SIZE) / 2) or 0
  icon:SetClampRectInsets(-side, side, 0, -22)
end

-- tells about tailors that became ready, shows or hides the icon and names them under it
local function Update()
  if not db then return end
  local now, fight = Now(), Fighting()
  if not now then return end
  local first, count, hid, new = nil, 0, 0, nil
  local list, names = Sorted(), {}
  for _, e in ipairs(list) do
    local bare = e.short:match("^(%S+) ") or e.short
    names[bare] = (names[bare] or 0) + 1
  end
  for _, e in ipairs(list) do
    local ready = ReadyAt(e.c, now) <= now
    if ready then
      count = count + 1
      first = first or e.short
      if e.c.hid then hid = hid + 1 end
      if not primed then
        wasReady[e.key] = true
      elseif not wasReady[e.key] and not fight then -- in a fight it waits for the end
        wasReady[e.key] = true
        new = new or {}
        new[#new + 1] = e.name
      end
    else
      wasReady[e.key] = false
      if fromServer then e.c.hid = nil end -- hidden only for the Mooncloth that was ready then
    end
  end
  for key in pairs(wasReady) do
    if not db.chars[key] or db.chars[key].ignored or db.chars[key].gone then wasReady[key] = nil end
  end
  primed = true
  -- hidden by hand until another tailor is ready; in a fight that waits for the end, like its chat line
  if hid > 0 and hid < count and not fight then
    if fromServer then Unhide() end -- the computer's clock may be wrong: the marks stay
    hid = 0
  end
  snoozed = hid > 0
  if new then Alert(new) end
  if not icon then return count end
  if icon:IsShown() then other = false elseif wanted == true then other = true end
  if count == 0 and not testMode then other = false end -- nothing to show, so nothing is hidden
  local show = testMode or (count > 0 and not snoozed and not (db.combat and fight))
  if show then
    local text = first
    if testMode or not first then text = L.test
    elseif count > 1 then
      -- the first name alone keeps the count in view, unless another tailor shares it
      local bare = first:match("^(%S+) ")
      text = format(L.more, bare and names[bare] == 1 and bare or first, count - 1)
    end
    local fit = not icon:IsShown()
    if icon.label:GetText() ~= text then icon.label:SetText(text) fit = true end
    -- shown when it is due, not every second: another addon that hides it on purpose is left alone
    if not other and not icon:IsShown() then icon:Show() end
    if fit then KeepOnScreen() end
    if new and icon.flashAnim then icon.flashAnim:Stop() icon.flashAnim:Play() end -- seen only on a shown icon
  else
    icon:Hide()
  end
  wanted = show
  return count
end

local function Rows(add)
  local list, now = Sorted(), Now()
  for _, e in ipairs(list) do
    if now then
      local left = ReadyAt(e.c, now) - now
      add(e.name, LeftText(left), left <= 0)
    else
      add(e.name, "?", false)
    end
  end
  return #list
end

local function AnyForgotten()
  for _, c in pairs(db.chars) do if c.ignored or c.gone then return true end end
  return false
end

-- hidden by hand or by another addon, not just for a fight
local function Hidden() return not testMode and (snoozed or other) or false end

local function FillTooltip(tt, hints)
  tt:AddDoubleLine("Mooncloth Forever", "v" .. ns.VERSION_TEXT, 0xe6 / 255, 0xcc / 255, 0x80 / 255, 0.7, 0.7, 0.7)
  local n = Rows(function(name, text, ready)
    if ready then tt:AddDoubleLine(name, text, 1, 1, 1, 0.2, 1, 0.2)
    else tt:AddDoubleLine(name, text, 1, 1, 1, 0.7, 0.7, 0.7) end
  end)
  if n == 0 then tt:AddLine(AnyForgotten() and L.tipEmpty or L.tipNone, 1, 1, 1, true) end
  if not hints and Hidden() then tt:AddLine(L.listHidden, 0.6, 0.8, 1, true) end
  if hints then
    tt:AddLine(L.tipClick, 0.6, 0.8, 1, true)
    tt:AddLine(db.locked and L.tipLocked or L.tipDrag, 0.6, 0.8, 1, true)
    tt:AddLine(testMode and L.tipTest or L.tipHide, 0.6, 0.8, 1, true)
    if n > 0 then tt:AddLine(L.tipForget, 0.6, 0.8, 1, true) end
  end
end

local function PrintList()
  if not db then return 0 end
  local lines = {}
  local n = Rows(function(name, text, ready)
    lines[#lines + 1] = "  " .. name .. ": " .. (ready and "|cff33ff33" or "|cffbbbbbb") .. text .. "|r"
  end)
  if n == 0 then
    Say(AnyForgotten() and L.tipEmpty or L.tipNone)
    return n
  end
  Say(L.listHead)
  for _, line in ipairs(lines) do print(line) end
  if Hidden() then print("  " .. L.listHidden) end
  return n
end

local function Screen()
  local w, h = Call(UIParent.GetWidth, UIParent), Call(UIParent.GetHeight, UIParent)
  if Num(w) and Num(h) and w > 0 and h > 0 then return w, h end
end

-- the saved place is the icon's centre on the screen, so a new size does not move it; with the size
-- the screen had then, so another interface scale or resolution does not move it either
local placedW, placedH -- the screen's size at the last placing
local function Place()
  local s, p = db.scale, db.pos
  icon:SetScale(s)
  icon:ClearAllPoints()
  local kx, ky = 1, 1
  local w, h = Screen()
  placedW, placedH = w, h
  if w and p and p.w then kx, ky = w / p.w, h / p.h end
  if not (p and pcall(icon.SetPoint, icon, "CENTER", UIParent, "BOTTOMLEFT", p.x * kx / s, p.y * ky / s)) then
    db.pos = nil
    icon:SetPoint("CENTER", UIParent, "CENTER", -280 / s, 120 / s)
  end
end

local function TestText() return db.locked and L.testLocked or L.testOn end

local function Snooze()
  if testMode then Say(TestText()) return end
  local now = Now()
  for _, e in ipairs(Sorted()) do
    -- one that got ready this second and is not told yet still brings the icon back
    if now and ReadyAt(e.c, now) <= now and (wasReady[e.key] or Fighting()) then e.c.hid = true end
  end
  remind = false -- just told
  Say(L.hidden)
  Update()
end

-- the icon's tooltip as one text: it is drawn again only when this changes
local sig = {}
local SIG = {
  AddLine = function(_, a) sig[#sig + 1] = tostring(a) end,
  AddDoubleLine = function(_, a, b) sig[#sig + 1] = tostring(a) .. "\t" .. tostring(b) end,
}
local tipText
local function TipText()
  sig = {}
  FillTooltip(SIG, true)
  return table.concat(sig, "\n")
end

local function ShowTip(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  FillTooltip(GameTooltip, true)
  GameTooltip:Show()
  tipText = TipText()
end

local function TipIsMine()
  return icon and Call(GameTooltip.IsOwned, GameTooltip, icon) == true
end

local function CreateIcon()
  local f = CreateFrame("Button", "MoonclothForeverIcon", UIParent)
  f:Hide()
  f:SetSize(SIZE, SIZE)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local shadow = f:CreateTexture(nil, "BACKGROUND")
  shadow:SetPoint("TOPLEFT", -3, 3)
  shadow:SetPoint("BOTTOMRIGHT", 3, -3)
  shadow:SetColorTexture(0, 0, 0, 0.45)
  local tex = f:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints()
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local file = Call(C_Item and C_Item.GetItemIconByID, ITEM)
  tex:SetTexture((type(file) == "number" or type(file) == "string") and file or ICON)
  -- golden light around the icon, pulsing calmly while the icon is shown: four thin rings just
  -- outside the icon, each fainter than the one inside it
  local GOLD, STEP, FADE = { 1, 0.72, 0.08 }, 2, { 0.95, 0.6, 0.32, 0.14 }
  local glows, pulses = {}, {}
  Safe(function()
    local function Strip(p1, r1, x1, y1, p2, r2, x2, y2, alpha)
      local t = f:CreateTexture(nil, "BORDER")
      t:SetPoint(p1, f, r1, x1, y1)
      t:SetPoint(p2, f, r2, x2, y2)
      t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], alpha)
      local g = t:CreateAnimationGroup()
      g:SetLooping("BOUNCE")
      local an = g:CreateAnimation("Alpha")
      an:SetFromAlpha(1)
      an:SetToAlpha(0.5)
      an:SetDuration(0.9)
      glows[#glows + 1], pulses[#pulses + 1] = t, g
    end
    for k, alpha in ipairs(FADE) do
      local i, o = (k - 1) * STEP, k * STEP -- inner and outer edge of this ring
      Strip("BOTTOMLEFT", "TOPLEFT", -o, i, "TOPRIGHT", "TOPRIGHT", o, o, alpha)               -- above
      Strip("TOPLEFT", "BOTTOMLEFT", -o, -i, "BOTTOMRIGHT", "BOTTOMRIGHT", o, -o, alpha)       -- below
      Strip("TOPRIGHT", "TOPLEFT", -i, i, "BOTTOMLEFT", "BOTTOMLEFT", -o, -i, alpha)           -- left
      Strip("TOPLEFT", "TOPRIGHT", i, i, "BOTTOMRIGHT", "BOTTOMRIGHT", o, -i, alpha)           -- right
    end
  end)
  f.glows = glows
  -- one white flash when a tailor becomes ready
  Safe(function()
    local flash = f:CreateTexture(nil, "OVERLAY", nil, 6)
    flash:SetAllPoints()
    flash:SetColorTexture(1, 1, 1, 1)
    flash:SetBlendMode("ADD")
    flash:SetAlpha(0)
    local fg = flash:CreateAnimationGroup()
    local fa = fg:CreateAnimation("Alpha")
    fa:SetFromAlpha(0.7)
    fa:SetToAlpha(0)
    fa:SetDuration(0.6)
    fg:SetScript("OnFinished", function() flash:SetAlpha(0) end)
    f.flashAnim = fg
  end)
  -- the game's outlined font object keeps every alphabet
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local outlined = _G.GameFontNormalOutline
  if outlined then f.label:SetFontObject(outlined) end
  f.label:SetPoint("TOP", f, "BOTTOM", 0, -4)
  f.label:SetWidth(SIZE * 4)
  f.label:SetWordWrap(false)

  local function Drop(self)
    if not self.dragging then return end
    self.dragging = nil
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    if Num(x) and Num(y) then
      local w, h = Screen()
      db.pos = { x = x * db.scale, y = y * db.scale, w = w, h = h }
      Place()
    end
  end
  -- moving and hiding need Ctrl, so a press meant for the camera does neither
  local function Ctrl() return Call(IsControlKeyDown) == true end
  f:SetScript("OnDragStart", function(self)
    if not db.locked and Ctrl() then self.dragging = true self:StartMoving() end
  end)
  f:SetScript("OnDragStop", Drop)
  f:SetScript("OnShow", function() for _, g in ipairs(pulses) do g:Play() end end)
  f:SetScript("OnHide", function(self)
    for _, g in ipairs(pulses) do g:Stop() end
    Drop(self) -- hidden while being dragged: it is put down where it is
    if TipIsMine() then GameTooltip:Hide() end
  end)
  f:SetScript("OnClick", function(_, button)
    if button ~= "RightButton" then PrintList()
    elseif Ctrl() or testMode then Snooze() -- in test mode it repeats the test text
    else Say(L.ctrlHint) end
  end)
  f:SetScript("OnEnter", ShowTip)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  icon = f
  ns.icon = f
  Place()
end

-- `arg` "on" / "off" sets the switch, none flips it
local function Flip(key, arg, onText, offText, help)
  arg = arg:lower()
  if arg == "on" or arg == "1" then db[key] = true
  elseif arg == "off" or arg == "0" then db[key] = false
  elseif arg == "" then db[key] = not db[key]
  else Say(help) return end
  Say(db[key] and onText or offText)
  Update()
end

local function Same(a, b)
  if a == b or a:lower() == b:lower() then return true end
  return Call(strcmputf8i, a, b) == 0
end

-- the one entry `text` names: by the name as listed, else by the bare character name; listed
-- characters first, then hidden ones. Second answer: the name fits several
local function Find(text)
  local typed = text:gsub("%s", "")
  for _, hidden in ipairs({ false, true }) do
    local full, bare, nFull, nBare = nil, nil, 0, 0
    for key, c in pairs(db.chars) do
      if (c.ignored or c.gone or false) == hidden then
        local shown = ShowName(c, key)
        if Same(shown, text) or Same(shown, typed) or Same(key, text) or Same(key, typed) then
          full, nFull = key, nFull + 1
        elseif c.name and (Same(c.name, text) or Same(c.name:match("^(%S+) ") or "", text)) then
          bare, nBare = key, nBare + 1
        end
      end
    end
    if nFull == 1 then return full end
    if nFull == 0 and nBare == 1 then return bare end
    if nFull > 1 or nBare > 1 then return nil, true end
  end
  return nil, false
end

local function Forget(text)
  if text == "" then
    print("  " .. L.helpForget)
    PrintList()
    return
  end
  -- the entry is kept and hidden: a character that makes Mooncloth again is tracked again
  local key, many = Find(text)
  local c = key and db.chars[key]
  if c then
    c.ignored = true
    wasReady[key] = nil
    Say(format(L.forgotMe, ((c.name or key):gsub("|", "||"))))
  else
    Say(format(many and L.forgetMany or L.forgetNone, (text:gsub("|", "||"))))
    PrintList()
  end
  Update()
end

-- this character back on the list: only when the game says it knows the recipe
local function Add(text)
  if not me or Fighting() then Say(L.addLater) return end -- the game names the recipe only then
  if text ~= "" then
    local typed = text:gsub("%s", "")
    local mine = Same(me.name, text) or Same(me.key, text) or Same(me.key, typed)
      or Same(me.name:gsub("%s", ""), typed) or Same(me.name:match("^(%S+)") or "", text)
    if not mine then
      -- another character: named as listed when it is known, else the name is not known here
      local key = Find(text)
      local c = key and db.chars[key]
      if c then Say(format(L.addOther, ShowName(c, key)))
      else Say(format(L.forgetNone, (text:gsub("|", "||")))) end
      return
    end
  end
  local c = db.chars[me.key]
  if c and not c.ignored and not c.gone then Say(format(L.addAlready, c.name or me.name)) return end
  local left = SpellLeft()
  local book = InBook()
  if not (book == true or (book == nil and Learned()) or (left and left > 0) or OwnWindow()) then Say(L.addNone) return end
  -- a wait can be read again only when the game answers, and just after login "none" may be too early
  if ((left or 0) == 0 and Early()) or (not left and (not c or c.readyAt > (Now() or 0))) then Say(L.addLater) return end
  Adopt()
  c = Track(true)
  c.hid, fresh = nil, nil -- asked for by hand: shown, and told below
  -- asked for by hand: the game's answer counts at once, unless the own window named a wait
  if left == 0 and not winWait then c.readyAt = 0 end
  wasReady[me.key] = true -- put back by hand: not announced
  if windowOpen then scanDue = true end -- the open window may name a wait
  Say(format(L.added, c.name))
  Refresh()
  Update()
end

local HELP = { "helpHead", "helpList", "helpTest", "helpScale", "helpLock", "helpCombat",
  "helpSound", "helpHide", "helpShow", "helpReset", "helpForget", "helpAdd" }
ns.HELP = HELP

-- after a change to the icon's place or size: how to see it while it is not shown
local function Unseen()
  if icon and not icon:IsShown() then print("  " .. L.seeTest) end
end

local function Slash(msg)
  if not db then return end
  local cmd, rest = (msg or ""):gsub("%s+", " "):match("^ ?(%S*) ?(.-) ?$")
  cmd = cmd:lower()
  if cmd == "" or cmd == "list" then
    PrintList()
  elseif cmd == "test" then
    if not icon then Say(L.noIcon) return end
    local arg, was = rest:lower(), testMode
    if arg == "on" or arg == "1" then testMode = true
    elseif arg == "off" or arg == "0" then testMode = false
    else testMode = not testMode end
    if testMode or was then other, wanted = false, nil end
    Say(testMode and TestText() or L.testOff)
    if testMode then Ring() end
    Update()
  elseif cmd == "show" then
    if not icon then Say(L.noIcon) return end
    local was = snoozed or other or (wanted == true and not icon:IsShown())
    Unhide()
    if (Update() or 0) == 0 then
      if PrintList() > 0 and not testMode then print("  " .. L.showNone) end
    elseif db.combat and Fighting() and not testMode then Say(L.shownFight)
    elseif was then Say(L.shown)
    else PrintList() end
  elseif cmd == "hide" then
    if not testMode and (Update() or 0) == 0 then
      if PrintList() > 0 then print("  " .. L.showNone) end
    else Snooze() end
  elseif cmd == "scale" then
    local n = tonumber((rest:gsub(",", "."):gsub("%%", "")))
    if n and n == n and n <= 5 then n = n * 100 end
    if not n or n ~= n or n < 50 or n > 200 then
      if rest == "" then Say(format(L.scaleSet, floor(db.scale * 100 + 0.5))) print("  " .. L.scaleUse)
      else Say(L.scaleUse) end
      return
    end
    db.scale = floor(n + 0.5) / 100
    if icon then Place() end
    Say(format(L.scaleSet, floor(n + 0.5)))
    Unseen()
  elseif cmd == "lock" then
    Flip("locked", rest, L.lockOn, L.lockOff, L.helpLock)
  elseif cmd == "combat" then
    Flip("combat", rest, L.combatOn, L.combatOff, L.helpCombat)
  elseif cmd == "sound" then
    local was = db.sound
    Flip("sound", rest, L.soundOn, L.soundOff, L.helpSound)
    -- switched on, or asked for "on" again: plays once, to hear how loud it is
    if db.sound and (not was or rest:lower() == "on" or rest == "1") then Ring() end
  elseif cmd == "reset" then
    db.pos, db.scale = nil, 1
    if icon then Place() end
    Say(L.resetDone)
    Unseen()
  elseif cmd == "forget" then
    Forget(rest)
  elseif cmd == "add" then
    Add(rest)
  else
    for _, k in ipairs(HELP) do
      if k == "helpHead" then Say(L[k]) else print("  " .. L[k]) end
    end
  end
end
SLASH_MOONCLOTHFOREVER1 = "/mcf"
SLASH_MOONCLOTHFOREVER2 = "/mooncloth"
SlashCmdList["MOONCLOTHFOREVER"] = function(msg) Safe(Slash, msg) end

function MoonclothForever_OnCompartmentClick()
  Safe(function()
    if not db then return end
    Unhide()
    Update()
    PrintList()
  end)
end
function MoonclothForever_OnCompartmentEnter(_, frame)
  if not db then return end
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  FillTooltip(GameTooltip, false)
  GameTooltip:AddDoubleLine(L.cmpClick, L.cmpList, 1, 0.82, 0, 1, 1, 1)
  GameTooltip:Show()
end
function MoonclothForever_OnCompartmentLeave() GameTooltip:Hide() end

-- once a second: catch up on what could not be read earlier, then show or hide
local hadNow = true
local function Tick()
  local now = Now()
  if now and not hadNow then dirty = true end -- the clock is back: read the cooldown again
  hadNow = now ~= nil
  if not me then
    ReadMe()
    if me then dirty = true end
  end
  if scanDue then Scan() end
  if emptyAt and GetTime() - emptyAt >= CALM then dirty = true end
  if bookNoAt and GetTime() - bookNoAt >= GRACE then dirty = true end
  if dirty then Refresh() end
  if icon and not icon.dragging then
    local w, h = Screen()
    if w and (w ~= placedW or h ~= placedH) then Place() end
    local p = db and db.pos
    if w and p and not p.w and not Early() then p.w, p.h = w, h end -- a place saved by an older version
  end
  Update()
  local c = fresh and db.chars[fresh]
  if c and now and not Fighting() then
    local name = ShowName(c, fresh)
    fresh = nil
    if not c.ignored and not c.gone then Say(format(L.listed, name, LeftText(ReadyAt(c, now) - now))) end
  end
  if remind and me and now and not testMode and not Fighting() then
    remind = false
    c = db.chars[me.key]
    if c and c.hid and not c.ignored and snoozed then Say(L.listHidden) end
  end
  if icon and icon:IsShown() and TipIsMine() and not Fighting() then
    local text = TipText()
    if text ~= tipText then
      tipText = text
      GameTooltip:ClearLines()
      FillTooltip(GameTooltip, true)
      GameTooltip:Show()
    end
  end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_DISABLED")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
do -- an event this client does not have is left out
  local ok, done = pcall(boot.RegisterUnitEvent, boot, "UNIT_SPELLCAST_SUCCEEDED", "player")
  if not (ok and done) then pcall(boot.RegisterEvent, boot, "UNIT_SPELLCAST_SUCCEEDED") end
  for _, e in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED", "TRADE_SKILL_SHOW",
      "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
      "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    pcall(boot.RegisterEvent, boot, e)
  end
end
local function OnEvent(_, event, a, _, c)
  if event == "ADDON_LOADED" then
    if a == ADDON then InitDB() end
  elseif event == "PLAYER_LOGIN" then
    if not db then InitDB() end
    ReadMe()
    inCombat = InCombatLockdown and InCombatLockdown() and true or false
    loginAt = GetTime()
    limit = math.max(BaseCooldown(), FALLBACK_CD) + DAY
    C_Timer.NewTicker(1, function() Safe(Tick) end)
    C_Timer.After(GRACE + 2, function() -- the game may answer only a moment after login
      dirty, remind = true, remind == nil
      if me and not db.chars[me.key] then scanDue = true end -- a new tailor in an open window
    end)
    Safe(CreateIcon)
    Safe(Refresh)
    Safe(Update)
    dirty = true
    if not db.seen then
      db.seen = true
      Say(L.welcome)
    end
  elseif not db then
    return
  elseif event == "PLAYER_REGEN_DISABLED" then
    inCombat = true
    emptyAt, emptyScans = nil, 0 -- nothing is read in a fight: the minute without a cooldown starts again after it
    Update()
  elseif event == "PLAYER_REGEN_ENABLED" then
    inCombat = false
    dirty = true
    Update()
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if not IsSecret(a) and a == "player" and Num(c) and c == SPELL then
      Crafted()
      Update()
    end
  elseif event == "TRADE_SKILL_CLOSE" then
    windowOpen, emptyScans = false, 0
  elseif event == "TRADE_SKILL_SHOW" then
    windowOpen, scanDue, emptyScans = true, true, 0
  elseif event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
    if windowOpen then scanDue = true end
  elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
    if icon and not icon.dragging then Place() end
  else
    dirty = true
  end
end
boot:SetScript("OnEvent", function(...) Safe(OnEvent, ...) end)
