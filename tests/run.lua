-- lua5.1 tests/run.lua   (from the repository root; must end with "0 failed")
local root = arg and arg[0] and arg[0]:match("^(.*)/tests/run%.lua$") or "."
package.path = root .. "/tests/?.lua;" .. package.path
local M = require("mock_wow")

local passed, failed = 0, 0
-- the world a test runs in: by default realm "Realm" and no surname; the Forever world at the end
-- repeats the main flows with the key shape the game really gives ("Name Surname-")
local W = { realm = "Realm" }
-- `errors`: how many errors the addon must tell in chat (default none); any other number fails
local function test(name, f, errors)
  M.reset()
  M.realm, M.surname = W.realm, W.surname
  MoonclothForeverDB = nil
  local ok, err = pcall(f)
  if ok and M.errors ~= (errors or 0) then
    ok, err = false, M.errors .. " error(s) told in chat, expected " .. (errors or 0)
  end
  if ok then passed = passed + 1 else
    failed = failed + 1
    io.write("FAIL  ", name, "\n      ", tostring(err), "\n")
  end
end
local FOREVER = {}
local function both(name, f) -- runs now, and again in the Forever world
  test(name, f)
  FOREVER[#FOREVER + 1] = { name, f }
end
local function eq(a, b, what)
  if a ~= b then error((what or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end
local function ok(v, what) if not v then error(what or "not true", 2) end end
local function near(a, b, tol, what)
  if not (math.abs(a - b) <= tol) then error((what or "value") .. ": expected about " .. b .. ", got " .. a, 2) end
end
local function read(path)
  local f = assert(io.open(root .. "/" .. path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end
local DAY = 86400
local LOCALES = { "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }
local COMMANDS = { test = 1, show = 1, hide = 1, scale = 1, lock = 1, combat = 1, sound = 1, reset = 1, forget = 1 }
-- a tailor whose Mooncloth has `left` seconds of cooldown. A ready one (nil) is on the list already
-- unless a test saved its own data: a new one is listed only some seconds after its first login
local function tailor(left)
  M.name, M.book = "Tailor", true
  M.cd = left and { M.uptime - (4 * DAY - left), 4 * DAY } or nil
  if not left and not MoonclothForeverDB then
    local name = "Tailor" .. (W.surname and " " .. W.surname or "")
    MoonclothForeverDB = { chars = { [name .. "-" .. W.realm] = { readyAt = 0, name = name, realm = W.realm } } }
  end
end
local function alt() M.name, M.book, M.cd = "Alt", false, nil end
local function craft(cd)      -- the character makes Mooncloth; the game starts `cd` seconds or says nothing
  M.cd = cd and { M.uptime, cd } or nil
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
end
local function icon() return M.ns.icon end
-- the logged-in character as the addon names it, and its key
local function ME(name) return (name or "Tailor") .. (W.surname and " " .. W.surname or "") end
local function KEY(name) return ME(name) .. "-" .. W.realm end
local function entry(name) return MoonclothForeverDB.chars[KEY(name)] end
local function stored(name, at, realm)
  realm = realm or W.realm
  MoonclothForeverDB = MoonclothForeverDB or {}
  MoonclothForeverDB.seen = true
  MoonclothForeverDB.chars = MoonclothForeverDB.chars or {}
  MoonclothForeverDB.chars[name .. "-" .. realm] = { readyAt = at, name = name, realm = realm }
end
local function prove(left)    -- the own Tailoring window names the wait once, then closes
  M.open({ learned = true, cd = left })
  M.pass(2)
  M.close()
end
local function tip() icon().scripts.OnEnter(icon()) return table.concat(M.tooltip, "\n") end
local function ctrlClick() M.ctrl = true icon().scripts.OnClick(icon(), "RightButton") M.ctrl = false end
local function ctrlDrag() M.ctrl = true icon().scripts.OnDragStart(icon()) M.ctrl = false end

-- texts ----------------------------------------------------------------------------------------
test("every language has every text with the same placeholders and commands", function()
  local ns = M.login(root)
  local en = ns.LOCALES.enUS
  local n = 0
  for _ in pairs(en) do n = n + 1 end
  ok(n > 35, "texts missing")
  for _, loc in ipairs(LOCALES) do
    local t = ns.LOCALES[loc]
    ok(t, loc .. " missing")
    for k, v in pairs(en) do
      ok(type(t[k]) == "string" and t[k] ~= "", loc .. "." .. k .. " missing")
      local a, b = {}, {}
      for p in v:gmatch("%%[%-%d%.]*[a-zA-Z%%]") do a[#a + 1] = p end
      for p in t[k]:gmatch("%%[%-%d%.]*[a-zA-Z%%]") do b[#b + 1] = p end
      eq(table.concat(b, " "), table.concat(a, " "), loc .. "." .. k .. " placeholders")
      if k:find("^help") and k ~= "helpHead" then
        eq((t[k]:match("^(/mcf[%w ]*)"):gsub("%s+$", "")), (v:match("^(/mcf[%w ]*)"):gsub("%s+$", "")), loc .. "." .. k .. " command")
      end
      local cmds, theirs = {}, {}
      for c in v:gmatch("/mcf (%a+)") do if COMMANDS[c] then cmds[#cmds + 1] = c end end
      for c in t[k]:gmatch("/mcf (%a+)") do if COMMANDS[c] then theirs[#theirs + 1] = c end end
      eq(table.concat(theirs, " "), table.concat(cmds, " "), loc .. "." .. k .. " commands named")
    end
    for k in pairs(t) do ok(en[k], loc .. "." .. k .. " is not an English key") end
  end
  eq(ns.LOCALES.esMX, ns.LOCALES.esES, "esMX")
  eq(ns.LOCALES.ptPT, ns.LOCALES.ptBR, "ptPT")
end)

test("every text the code asks for exists, every text is used", function()
  local ns = M.login(root)
  local core = read("Core.lua")
  local used = {}
  for k in core:gmatch("%f[%w_]L%.([%a%d]+)") do
    used[k] = true
    ok(ns.LOCALES.enUS[k], "L." .. k .. " has no text")
  end
  for _, k in ipairs(ns.HELP) do used[k] = true ok(ns.LOCALES.enUS[k], k) end
  for k in pairs(ns.LOCALES.enUS) do ok(used[k], k .. " is never used") end
end)

test("each language is really shown; one without a table gets English", function()
  local want = { deDE = "Bereit", ruRU = "Готово", esES = "Listo", esMX = "Listo", frFR = "Disponible",
    ptBR = "Pronto", ptPT = "Pronto", koKR = "준비됨", zhCN = "就绪", zhTW = "就緒", itIT = "Ready", enGB = "Ready" }
  for loc, word in pairs(want) do
    M.reset()
    MoonclothForeverDB = nil
    M.locale = loc
    tailor(nil)
    M.login(root)
    ok(tip():find("Tailor | " .. word, 1, true), loc .. ": " .. table.concat(M.tooltip, " / "))
    M.slash("help")
    ok(#M.chat >= 11, loc .. " help")
  end
end)

test("the toc matches the code and the files", function()
  local ns = M.login(root)
  local toc = read("MoonclothForever.toc")
  eq(toc:match("## Version: ([%d%.]+)"), ns.VERSION, "version")
  eq(toc:match("## Interface: ([^\n]*)"), "16001, 16002", "interface: the live client and the 1.60.2 test server")
  eq(toc:match("## Title: ([^\n]*)"), "|cffe6cc80Mooncloth Forever|r", "title in the chat prefix's colour")
  ok(not toc:find("## Title%-"), "a localized title would need the colour too")
  ok(read("Core.lua"):find('local COLOR = "e6cc80"', 1, true), "chat prefix and title share the colour")
  ok(toc:find("## SavedVariables: MoonclothForeverDB", 1, true), "saved variables")
  ok(toc:sub(1, 3) ~= "\239\187\191" and not toc:find("\r"), "plain UTF-8 with Unix line ends")
  for file in toc:gmatch("\n([%w]+%.lua)") do read(file) end
  ok(toc:find("## Notes: ", 1, true), "Notes")
  for _, loc in ipairs(LOCALES) do ok(toc:find("## Notes-" .. loc .. ": ", 1, true), "Notes-" .. loc) end
  ok(read("CHANGELOG.md"):find("**Mooncloth Forever " .. ns.VERSION .. "**", 1, true), "changelog heading")
  local entries = 0
  for f in toc:gmatch("AddonCompartmentFunc%w*: (%S+)") do entries = entries + 1 ok(type(_G[f]) == "function", f) end
  eq(entries, 3, "the addon list's click, hover and leave")
  eq(SLASH_MOONCLOTHFOREVER1, "/mcf") eq(SLASH_MOONCLOTHFOREVER2, "/mooncloth")
end)

test("time left is rounded up and never shows zero while waiting", function()
  local ns = M.login(root)
  eq(ns.LeftText(0), "Ready") eq(ns.LeftText(-5), "Ready")
  eq(ns.LeftText(1), "1m") eq(ns.LeftText(60), "1m") eq(ns.LeftText(61), "2m")
  eq(ns.LeftText(3600), "1h 0m")
  eq(ns.LeftText(DAY - 1), "23h 59m")
  eq(ns.LeftText(3599), "59m") eq(ns.LeftText(3 * 3600 + 59 * 60 + 59), "3h 59m")
  -- just made: the game says "3 Days 22 Hours"
  eq(ns.LeftText(342000 - 1), "3d 22h")
  eq(ns.LeftText(3 * DAY + 2 * 3600 + 5), "3d 2h")
end)

test("texts for players name no game calls and make no promise the addon does not keep", function()
  for _, file in ipairs({ "README.md", "CHANGELOG.md", "CURSEFORGE.md", "Locale.lua", "MoonclothForever.toc" }) do
    local s = read(file)
    for _, word in ipairs({ "C_Spell", "C_TradeSkill", "GetSpellCooldown", "SavedVariables: x", "GetServerTime",
        "issecret", "UNIT_", "TRADE_SKILL", "stays until", "Never lose", "never forget", "Never forget" }) do
      ok(not s:find(word, 1, true), file .. " says " .. word)
    end
  end
end)

-- first login ----------------------------------------------------------------------------------
test("the first login says once what the addon does", function()
  alt()
  M.login(root)
  ok(M.said("An icon appears when Mooncloth is ready"), "welcome")
  M.login(root)
  eq(#M.chat, 0, "said again")
end)

-- the cooldown ---------------------------------------------------------------------------------
both("a tailor on cooldown is tracked and the icon stays dark", function()
  tailor(3 * DAY)
  M.login(root)
  ok(entry(), "not tracked")
  near(entry().readyAt, M.server + 3 * DAY, 1)
  eq(icon().shown, false, "icon")
  eq(M.asked, 18560, "spell asked")
end)

both("the icon lights up when the cooldown ends, with the tailor's name", function()
  tailor(100)
  MoonclothForeverDB = { seen = true }
  M.login(root)
  M.pass(98)
  eq(icon().shown, false, "too early")
  M.pass(3)
  eq(icon().shown, true, "icon")
  eq(icon().label.text, ME())
  ok(M.said("Mooncloth is ready: Tailor"), "chat line")
  eq(#M.sounds, 0, "sound is off by default")
  M.pass(30)
  eq(#M.chat, 2, "listed and ready, each said once")
end)

both("a ready tailor lights the icon at login without a chat line or sound", function()
  tailor(nil)
  MoonclothForeverDB.sound, MoonclothForeverDB.seen = true, true
  M.login(root)
  eq(icon().shown, true)
  M.pass(20)
  eq(#M.chat, 0, "chat")
  eq(#M.sounds, 0, "sound")
end)

both("a tailor the game reports a moment after login is not announced either", function()
  M.name = "Tailor"
  MoonclothForeverDB = { sound = true, seen = true }
  M.login(root)
  M.pass(3)
  ok(not entry(), "known too early")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(12)
  eq(icon().shown, true)
  ok(#M.sounds == 0 and not M.said("Mooncloth is ready"), "announced")
end)

both("the sound plays once when a tailor becomes ready, and it is not the ready check", function()
  tailor(50)
  stored("Second", M.server + 51) -- the tailor's wait is saved a second late, never early
  MoonclothForeverDB.sound = true
  M.login(root)
  M.pass(120)
  eq(#M.sounds, 1, "one sound for two tailors")
  ok(M.sounds[1] ~= SOUNDKIT.READY_CHECK, "ready check sound")
  ok(M.said("Mooncloth is ready: " .. ME() .. ", Second"), table.concat(M.chat, "\n"))
  eq(icon().flashAnim.played, 1, "flash")
end)

both("a tailor that becomes ready in a fight is announced after it", function()
  tailor(20)
  MoonclothForeverDB = { sound = true, seen = true }
  M.login(root)
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(60)
  eq(#M.chat + #M.sounds, 0, "announced in the fight")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(1)
  eq(#M.sounds, 1)
  eq(icon().shown, true)
end)

both("an alt sees the tailor's icon, also after days and a computer restart", function()
  tailor(2 * DAY)
  M.login(root)
  alt()
  M.server, M.uptime = M.server + DAY, 60     -- next day, computer restarted
  M.login(root)
  eq(icon().shown, false, "one day left")
  ok(not entry("Alt"), "the alt is no tailor")
  M.jump(DAY + 5)
  eq(icon().shown, true)
  eq(icon().label.text, ME())
end)

both("a character without the recipe is never tracked", function()
  alt()
  M.login(root)
  M.pass(30)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  ok(not next(MoonclothForeverDB.chars), "tracked")
  eq(icon().shown, false)
end)

both("a short cooldown under the recipe's number does not make a tailor", function()
  alt()
  M.cd = { M.uptime, 30 }
  M.login(root)
  M.pass(40)
  ok(not next(MoonclothForeverDB.chars), "tracked")
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.cd = { M.uptime, 1.5 }      -- the global cooldown
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().readyAt, 0)
end)

both("making Mooncloth turns the icon off and starts the wait", function()
  tailor(nil)
  M.login(root)
  eq(icon().shown, true)
  craft(4 * DAY)
  eq(icon().shown, false, "at once")
  M.pass(3)
  eq(icon().shown, false)
  near(entry().readyAt, M.server + 4 * DAY, 5, "four days")
end)

test("another spell, another unit or an unreadable spell is not making Mooncloth", function()
  tailor(nil)
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 133)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-2", 18560)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", M.secret(18560))
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-4", "18560")
  eq(icon().shown, true)
end)

test("the game's own cooldown length wins over four days", function()
  tailor(nil)
  M.login(root)
  craft(2 * DAY)
  M.pass(3)
  near(entry().readyAt, M.server + 2 * DAY, 5, "two days")
end)

both("a game that never reports the cooldown: the craft starts the wait and relogs keep it", function()
  tailor(nil)
  M.baseCd = 3 * DAY * 1000
  M.login(root)
  craft(nil)
  M.pass(60)
  eq(icon().shown, false, "after the craft")
  local at = entry().readyAt
  near(at, M.server + 3 * DAY, 61, "the game's base cooldown")
  M.login(root)
  M.pass(60)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(60)
  eq(entry().readyAt, at, "a relog must not end the wait")
  eq(icon().shown, false)
  M.jump(3 * DAY)
  eq(icon().shown, true, "ready after the wait")
end)

test("without any cooldown length the wait is the game's 95 hours; a tiny base cooldown is not believed", function()
  tailor(nil)
  M.baseCd = 1500
  M.login(root)
  craft(nil)
  M.pass(15)
  near(entry().readyAt, M.server + 342000, 16)
end)

both("a stored wait ends early only when the game named it in this session and then drops it", function()
  tailor(DAY)
  M.login(root)
  M.pass(65)
  M.cd = nil            -- the cooldown was reset while playing
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
  ok(entry().readyAt > 0, "empty answers in a row are not enough")
  M.pass(50)
  ok(entry().readyAt > 0, "less than a minute of empty answers is enough")
  M.pass(10)
  eq(entry().readyAt, 0)
  eq(icon().shown, true)
end)

both("at login the game names the wait, then none for a while, then the wait again: nothing is announced", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(1)
  local at, saved = entry().readyAt, M.cd
  M.cd = nil
  for _ = 1, 3 do M.fire("SPELL_UPDATE_COOLDOWN") M.pass(3) end
  M.cd = saved
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(15)
  ok(not M.said(string.format(M.ns.L.nowReady, ME())), "false ready: " .. table.concat(M.chat, " / "))
  near(entry().readyAt, at, 2, "wait ended")
  eq(icon().shown, false)
end)

both("in the first minute after login the window and the spell saying none end no wait", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(1)
  prove(2 * DAY - 3)
  M.cd = nil
  M.open({ learned = true, cd = 0 })
  for _ = 1, 5 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  M.close()
  ok(entry().readyAt > M.server, "wait ended at login")
  eq(icon().shown, false)
end)

both("a minute without a cooldown is not counted across a fight", function()
  tailor(DAY)
  M.login(root)
  M.pass(65)
  local saved = M.cd
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.cd = saved
  M.pass(70)
  M.cd = nil
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(10)
  ok(entry().readyAt > M.server, "the minute ran through the fight")
end)

both("after the first minute the window ends a wait only when the spell has said none for a minute", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(65)
  prove(2 * DAY - 70)
  M.cd = nil
  M.open({ learned = true, cd = 0 })
  for _ = 1, 5 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  ok(entry().readyAt > M.server, "the window alone ended the wait")
  M.pass(60)
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(2)
  eq(entry().readyAt, 0, "a real end of the cooldown is never taken")
  M.close()
end)

both("the window's minute starts again while the spell still names the wait", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(65)
  prove(2 * DAY - 70)
  M.open({ learned = true, cd = 0 })
  M.pass(50)
  M.cd = nil
  M.pass(15)
  ok(entry().readyAt > M.server, "the window's minute ran while the spell named the wait")
  M.close()
end)

both("a wait named by the spell while the window shows none starts the window's minute again", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(65)
  prove(2 * DAY - 70)
  local saved = M.cd
  M.cd = nil
  M.open({ learned = true, cd = 0 })
  for _ = 1, 30 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  M.cd = saved
  for _ = 1, 2 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  M.cd = nil
  for _ = 1, 35 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  ok(entry().readyAt > M.server, "the minute ran through the spell's wait")
  M.close()
end)

both("a cooldown that drops out for a moment and comes back ends nothing", function()
  tailor(DAY)
  M.login(root)
  M.pass(65)
  local saved = M.cd
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  M.cd = saved
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(40)
  ok(entry().readyAt > M.server, "wait lost")
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(25)
  ok(entry().readyAt > M.server, "the earlier gap counted")
  eq(icon().shown, false)
  eq(#M.sounds, 0)
end)

both("no answer after login never ends a stored wait, however long it lasts", function()
  tailor(nil)            -- the game has no cooldown data
  stored(ME(), M.server + 2 * DAY)
  M.login(root)
  M.pass(120)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(120)
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + DAY, "wait dropped")
  tailor(2 * DAY - 240)  -- the data arrives
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(icon().shown, false)
end)

both("right after a craft a missing cooldown is not believed, even if it was named before", function()
  tailor(DAY)
  M.login(root)
  M.pass(15)
  M.jump(DAY)
  eq(icon().shown, true)
  craft(nil)
  M.pass(130)                    -- longer than the minute after which an empty answer may count
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + 3 * DAY)
end)

both("the last seconds of a cooldown do not make the icon come and go", function()
  tailor(9)
  stored(ME(), M.server + 8)     -- another reading was a second short
  MoonclothForeverDB.sound = true
  M.login(root)
  for _ = 1, 20 do
    M.fire("SPELL_UPDATE_COOLDOWN")
    M.pass(1)
  end
  eq(#M.sounds, 1, "announced more than once")
  eq(icon().shown, true)
end)

both("a tailor counted as ready is not set back by a cooldown of a few seconds", function()
  tailor(3)
  stored(ME(), M.server - 1)
  M.login(root)
  M.pass(1)
  eq(icon().shown, true)
end)

test("a start time from before the computer's restart is read right", function()
  tailor(nil)
  M.uptime = 600
  M.cd = { 2 ^ 32 / 1000 - 1000, 4 * DAY }   -- started 1000 s before the restart
  M.login(root)
  near(entry().readyAt, M.server + 4 * DAY - 1600, 2)
end)

test("a computer that has been on for more than 49 days reads the cooldown right", function()
  M.uptime = 2 ^ 32 / 1000 + 5000
  M.name, M.book = "Tailor", true
  M.cd = { 4000, 4 * DAY }       -- started 1000 s ago, in the clock that started over
  M.login(root)
  near(entry().readyAt, M.server + 4 * DAY - 1000, 2)
end)

test("a cooldown longer than its own length is cut to it", function()
  tailor(nil)
  M.cd = { M.uptime + 500, 4 * DAY }
  M.login(root)
  near(entry().readyAt, M.server + 4 * DAY, 2)
end)

test("a wait far in the future is cut to the longest possible one", function()
  alt()
  stored("Tailor", 4e9)
  M.login(root)
  M.pass(2)
  ok(entry().readyAt - M.server <= 5 * DAY, "still " .. (entry().readyAt - M.server))
  local at = entry().readyAt
  M.pass(50)
  eq(entry().readyAt, at, "it does not slide")
end)

test("a game without the cooldown call raises nothing; the craft is still seen", function()
  M.noSpell, M.oldClient = true, true
  tailor(DAY)
  M.login(root)
  M.pass(15)
  ok(not entry(), "nothing to track")
  craft(nil)
  ok(entry(), "the craft is seen")
  eq(icon().shown, false)
  M.slash("forget tailor")
  M.slash("")
end)

test("a character whose name the game tells late is still tracked", function()
  tailor(DAY)
  local name = M.name
  M.name = nil
  M.login(root)
  M.slash("")
  M.slash("forget x")
  craft(DAY)
  M.pass(3)
  ok(not next(MoonclothForeverDB.chars), "tracked without a name")
  M.name = name
  M.pass(3)
  ok(entry(), "not tracked once the name is there")
end)

test("a realm with spaces gives one name for the character", function()
  tailor(DAY)
  M.realm = "Argent Dawn"
  M.login(root)
  ok(MoonclothForeverDB.chars["Tailor-ArgentDawn"], "key")
end)

-- answers the game keeps to itself ------------------------------------------------------------
test("cooldowns the game keeps to itself outside a fight change nothing and raise nothing", function()
  tailor(nil)
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(15)
  prove(DAY - 15)
  M.secretCd = true
  M.open({ learned = true })
  M.pass(130)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(5)
  eq(icon().shown, false, "an unreadable cooldown was taken for none")
  near(entry().readyAt, M.server + DAY - 152, 40)
  M.secretCd = false
  tailor(7200)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  near(entry().readyAt, M.server + 7200, 2, "read once it is readable")
end)

test("a character name the game keeps to itself is not used", function()
  tailor(DAY)
  M.secretName = true
  M.login(root)
  M.pass(5)
  ok(not next(MoonclothForeverDB.chars))
  M.secretName = false
  M.pass(3)
  ok(entry())
end)

test("game calls that fail raise nothing and change nothing", function()
  tailor(nil)
  stored("Tailor", M.server + DAY)
  M.raising = true
  M.login(root)
  M.open({ learned = true })
  M.pass(20)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(5)
  near(entry().readyAt, M.server + DAY, 40)
  craft(nil)
  M.pass(5)
  ok(entry().readyAt > M.server + 3 * DAY, "the craft still counts")
end)

test("on a client without the newer extras, another unit's cast is still not this character's", function()
  M.oldClient = true
  tailor(nil)
  M.login(root)
  eq(M.boot.events.UNIT_SPELLCAST_SUCCEEDED, true, "registered for all units")
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-2", 18560)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", M.secret("player"), "cast-3", 18560)
  eq(icon().shown, true)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-4", 18560)
  eq(icon().shown, false)
end)

test("the list is ordered by readiness, not by name", function()
  alt()
  stored("Zed", 0)
  stored("Amy", M.server + DAY)
  stored("Bob", M.server + 60)
  M.login(root)
  local text = tip()
  ok(text:find("Zed") < text:find("Bob") and text:find("Bob") < text:find("Amy"), text)
  eq(icon().label.text, "Zed")
end)

test("the open tooltip is drawn again only when its text changes", function()
  alt()
  stored("Zed", 0)
  stored("Bob", M.server + 2 * 3600 + 30)
  M.login(root)
  M.pass(2)
  tip()
  M.cleared = 0
  M.pass(10)
  eq(M.cleared, 0, "drawn again with the same text")
  M.pass(60)
  ok(M.cleared >= 1, "not drawn again when the time changed")
  ok(table.concat(M.tooltip, "\n"):find("Bob | 2h 0m", 1, true) or table.concat(M.tooltip, "\n"):find("Bob | 1h 59m", 1, true),
    table.concat(M.tooltip, " / "))
end)

-- a tailor that stops being one ----------------------------------------------------------------
both("a character that gave up Tailoring leaves the list with a chat line and can come back", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  ok(entry().book, "the spell book knew it")
  M.book = false
  M.login(root)
  M.pass(16)
  ok(not entry().gone, "gone before the spell book can be believed")
  M.pass(12)
  ok(entry().gone, "still listed")
  ok(M.said(ME() .. " no longer knows Mooncloth"), "chat line")
  eq(icon().shown, false)
  M.chat = {}
  M.slash("")
  ok(not M.said(ME() .. ": "), "still in the list")
  M.fire("SPELLS_CHANGED")
  M.pass(5)
  eq(#M.chat, 1, "said again")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(3)
  ok(not entry().gone, "not back")
end)

both("a spell book that forgets the recipe for a moment loses no wait", function()
  tailor(nil)
  M.login(root)
  craft(nil)
  M.pass(15)
  local at = entry().readyAt
  M.book = false
  M.fire("SPELLS_CHANGED")
  M.pass(1)
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(10)
  for _ = 1, 3 do
    M.book = false
    M.fire("SPELLS_CHANGED")
    M.pass(1)
    M.book = true
    M.fire("SPELLS_CHANGED")
    M.pass(2)
  end
  eq(entry().readyAt, at)
  ok(not entry().gone and not M.said("no longer knows"), "left the list")
  M.book = false
  M.fire("SPELLS_CHANGED")
  M.pass(15)
  ok(entry().gone, "not hidden")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(3)
  eq(entry().readyAt, at, "wait lost after leaving and coming back")
  ok(not entry().gone, "did not come back while waiting")
  eq(icon().shown, false)
end)

both("a spell book that never knew recipes removes nobody", function()
  M.name, M.book = "Tailor", false
  stored(ME(), 0)
  M.login(root)
  M.pass(60)
  ok(entry(), "removed")
  M.book = nil
  entry().book = true
  M.login(root)
  M.pass(60)
  ok(entry(), "removed on no answer")
end)

-- combat ---------------------------------------------------------------------------------------
both("nothing is read in combat; it is read after the fight", function()
  tailor(DAY)
  M.combat = true
  M.login(root)
  M.pass(30)
  ok(not entry(), "read in combat")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  ok(entry(), "not read after the fight")
end)

test("events long after login are still read", function()
  tailor(nil)
  M.login(root)
  M.pass(30)
  craft(DAY)
  M.pass(30)
  tailor(DAY - 30)
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(5)
  M.cd = nil
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(70)
  eq(icon().shown, true, "after the fight")
end)

both("the icon hides in combat and comes back, unless switched off", function()
  tailor(nil)
  M.login(root)
  eq(icon().shown, true)
  M.fire("PLAYER_REGEN_DISABLED")
  eq(icon().shown, false, "at the first blow")
  M.combat = true
  M.pass(3)
  eq(icon().shown, false, "in combat")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  eq(icon().shown, true, "after combat")
  M.slash("combat off")
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(3)
  eq(icon().shown, true, "switched off")
  eq(MoonclothForeverDB.combat, false)
end)

-- the profession window ------------------------------------------------------------------------
both("the profession window names the cooldown of a tailor the game did not report", function()
  M.name = "Tailor"
  M.login(root)
  M.pass(15)
  ok(not entry(), "unknown before the window")
  M.open({ learned = true, cd = 7200 })
  M.pass(2)
  near(entry().readyAt, M.server + 7200, 2)
  eq(icon().shown, false)
end)

both("the profession window makes a new tailor without a cooldown ready, quietly", function()
  M.name = "Tailor"
  MoonclothForeverDB = { seen = true }
  M.login(root)
  M.pass(15)
  M.open({ learned = true })
  M.pass(1)
  eq(icon().shown, true)
  ok(#M.sounds == 0 and not M.said("Mooncloth is ready"), "announced")
end)

both("a window without a cooldown ends a stored wait only when it keeps saying so", function()
  M.name = "Tailor"
  stored(ME(), M.server + DAY)
  M.login(root)
  M.pass(65)
  M.open({ learned = true })          -- the cooldown is not there yet
  M.pass(1)
  eq(icon().shown, false, "believed at the first look")
  for _ = 1, 5 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(2) end
  eq(icon().shown, false, "believed before the window ever named a wait")
  M.window.cd = DAY - 20              -- now it is
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(5)
  eq(icon().shown, false, "believed although the cooldown came")
  M.window.cd = nil
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(1)
  eq(icon().shown, false, "one look is not enough")
  M.pass(3)
  eq(icon().shown, false, "a few seconds of looks are enough")
  M.pass(60)
  eq(icon().shown, true, "a minute of looks in a row")
end)

both("a closed window or an unlearned recipe changes nothing", function()
  M.name = "Tailor"
  stored(ME(), M.server + DAY)
  M.login(root)
  M.pass(15)
  prove(DAY - 15)
  M.learnedAnywhere = true
  for _ = 1, 130 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(1) end
  eq(icon().shown, false, "closed window")
  alt()
  MoonclothForeverDB.chars = {}
  M.learnedAnywhere = false
  M.login(root)
  M.open({ learned = false })
  M.pass(6)
  ok(not entry("Alt"), "unlearned recipe")
end)

both("after a craft, a window without a cooldown does not light the icon", function()
  tailor(nil)
  M.noSpell = true
  M.login(root)
  M.open({ learned = true, cd = 30 * 60 })   -- the window names the last minutes of a wait
  M.pass(5)
  M.jump(3600)
  eq(icon().shown, true)
  craft(nil)
  M.window.cd = nil
  M.pass(90)
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(10)
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + 3 * DAY)
end)

both("somebody else's profession window does not make this character a tailor", function()
  alt()
  M.login(root)
  M.open({ learned = true, linked = true })
  M.pass(5)
  ok(not entry("Alt"), "linked window")
  M.open({ learned = true, guild = true })
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(5)
  ok(not entry("Alt"), "guild window")
  eq(icon().shown, false)
end)

both("learning the recipe while playing is picked up without a relog", function()
  M.name = "Tailor"
  M.login(root)
  M.pass(60)
  M.book = true
  M.fire("NEW_RECIPE_LEARNED")
  M.pass(2)
  eq(icon().shown, true)
end)

-- the icon -------------------------------------------------------------------------------------
both("Ctrl+right-click hides, also across logins; /mcf show brings it back", function()
  tailor(nil)
  M.login(root)
  ctrlClick()
  eq(icon().shown, false)
  ok(M.said(M.ns.L.hidden), "what happened")
  M.pass(5)
  eq(icon().shown, false, "stays hidden")
  M.slash("show")
  eq(icon().shown, true)
  ok(M.said("no longer hidden"))
  M.slash("hide")
  eq(icon().shown, false, "/mcf hide")
  M.login(root)
  M.pass(20)
  eq(icon().shown, false, "back after a login")
  M.name, M.book, M.cd = "Alt", false, nil
  M.login(root)
  M.pass(20)
  eq(icon().shown, false, "back on another character")
  M.slash("show")
  M.login(root)
  eq(icon().shown, true, "/mcf show did not last")
end)

both("a hidden tailor shows again for its next Mooncloth", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.slash("hide")
  craft(4 * DAY)
  M.pass(5)
  alt()
  M.login(root)
  M.jump(4 * DAY)
  M.pass(3)
  eq(icon().shown, true)
  M.slash("hide")
  M.name, M.book, M.cd = "Tailor", true, { M.uptime, 4 * DAY } -- made elsewhere: the login reads the wait
  M.login(root)
  M.pass(15)
  M.jump(4 * DAY)
  M.cd = nil
  M.pass(3)
  eq(icon().shown, true, "after a wait read at login")
end)

both("a hidden icon comes back when another tailor became ready while nobody played", function()
  alt()
  stored("First", M.server - 10)
  stored("Second", M.server + 1000)
  M.login(root)
  M.pass(2)
  M.slash("hide")
  M.pass(2)
  eq(icon().shown, false)
  M.jump(2000)
  M.login(root)
  M.pass(2)
  eq(icon().shown, true)
  M.slash("hide")
  M.pass(30)
  eq(icon().shown, false, "both hidden")
  M.slash("forget First")
  M.pass(2)
  eq(icon().shown, false, "forgetting one brings the other back")
end)

both("a tailor that became ready in a fight is told after it, but stays hidden when hidden in the fight", function()
  alt()
  stored("First", M.server - 10)
  stored("Second", M.server + 20)
  M.login(root)
  M.pass(2)
  M.slash("hide")
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.slash("combat off")
  M.pass(30)
  eq(icon().shown, false, "shown in the fight")
  M.slash("hide")
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.chat = {}
  M.pass(3)
  eq(icon().shown, false, "back after the fight")
  M.slash("show")
  eq(icon().shown, true)
  M.slash("hide")
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  stored("Third", M.server + 5)
  M.pass(10)
  eq(icon().shown, false, "shown in the second fight")
  M.combat = false M.chat = {} M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  eq(icon().shown, true, "Third brings it back after the fight")
  ok(M.said("Third"), "not told")
end)

both("the list and the minimap tooltip say that the icon is hidden", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  local L = M.ns.L
  M.chat = {}
  M.slash("")
  ok(not M.said(L.listHidden), "said while shown")
  M.slash("hide")
  M.slash("")
  ok(M.said(L.listHidden), "hidden by hand")
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  ok(table.concat(M.tooltip, "\n"):find(L.listHidden, 1, true), "minimap tooltip")
  M.slash("show")
  icon():Hide()
  M.pass(2)
  M.chat = {}
  M.slash("")
  ok(M.said(L.listHidden), "hidden by another addon")
  M.slash("test")
  M.chat = {}
  M.slash("")
  ok(not M.said(L.listHidden), "said in test mode")
  M.slash("test")
  M.slash("show")
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.chat = {}
  M.slash("")
  ok(not M.said(L.listHidden), "said for a fight")
  M.chat = {}
  M.slash("show")
  ok(M.said(L.shownFight), "show in a fight: " .. table.concat(M.chat, " / "))
end)

both("a tailor written down for the first time is told in chat, once", function()
  tailor(DAY)
  M.login(root)
  M.pass(20)
  local line = string.format(M.ns.L.listed, ME(), "1d 0h"):sub(1, -7)
  local n = 0
  for _, l in ipairs(M.chat) do if l:find(line, 1, true) then n = n + 1 end end
  eq(n, 1, table.concat(M.chat, " / "))
  M.chat = {}
  M.login(root)
  M.pass(20)
  M.slash("forget " .. ME())
  M.slash("add")
  M.pass(3)
  ok(not M.said(line), "told again: " .. table.concat(M.chat, " / "))
  M.reset()
  M.realm, M.surname = W.realm, W.surname
  MoonclothForeverDB = { chars = {} }
  tailor(nil)
  M.login(root)
  M.pass(20)
  ok(M.said(string.format(M.ns.L.listed, ME(), M.ns.L.ready)), "ready one: " .. table.concat(M.chat, " / "))
end)

test("a tailor added by hand before it was listed is told only as added", function()
  M.name, M.book = "Tailor", nil
  M.login(root)
  M.pass(20)
  M.book = true
  M.chat = {}
  M.slash("add")
  M.pass(3)
  ok(M.said(string.format(M.ns.L.added, "Tailor")) and not M.said("on the list now"), table.concat(M.chat, " / "))
end)

test("the icon keeps its place on the screen at another interface scale or resolution", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  ctrlDrag()
  icon().center = { 1000, 192 }
  icon().scripts.OnDragStop(icon())
  eq(MoonclothForeverDB.pos.w, 1365) eq(MoonclothForeverDB.pos.h, 768)
  M.screen = { 2730, 1536 }
  M.fire("UI_SCALE_CHANGED")
  eq(icon().point[4], 2000) eq(icon().point[5], 384)
  M.screen = { 1365, 768 }
  M.fire("DISPLAY_SIZE_CHANGED")
  eq(icon().point[4], 1000)
  M.screen = { 2730, 768 }
  M.login(root)
  eq(icon().point[4], 2000) eq(icon().point[5], 192)
  MoonclothForeverDB.pos = { x = 300, y = 200 } -- saved by an earlier version, without the screen's size
  M.login(root)
  eq(icon().point[4], 300)
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 0, h = "x" }
  M.login(root)
  eq(icon().point[4], 300)
  M.screen = { 0, 0 }
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 1365, h = 768 }
  M.login(root)
  eq(icon().point[4], 300, "no screen size yet")
end)

both("test mode during a hiding: no hidden line, own answers of /mcf show, the hiding stays", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  local L = M.ns.L
  M.slash("hide")
  M.slash("test")
  M.chat = {}
  M.slash("")
  ok(not M.said(L.listHidden), "said in test mode")
  M.slash("test")
  eq(icon().shown, false, "the test ended the hiding")
  M.slash("test")
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.chat = {}
  M.slash("show")
  ok(not M.said(L.shownFight), "the icon is on the screen already")
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.slash("test")
  M.slash("forget " .. ME())
  stored("Waiting", M.server + DAY)
  M.slash("test")
  M.chat = {}
  M.slash("show")
  ok(M.said("Waiting: ") and not M.said(L.showNone), "says no icon although the test shows it")
end)

both("add shows a tailor that was hidden before it was forgotten", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.slash("hide")
  M.slash("forget " .. ME())
  M.slash("add")
  eq(icon().shown, true)
end)

test("broken saved hidden marks and screen sizes are dropped", function()
  stored("Tailor", M.server - 10)
  entry().hid = "x"
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 1365, h = "x" }
  alt()
  M.login(root)
  eq(icon().shown, true, "hidden by a broken mark")
  eq(icon().point[4], 300)
end)

test("a new screen size does not take the icon off the cursor", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  ctrlDrag()
  icon():ClearAllPoints()
  M.screen = { 2730, 1536 }
  M.fire("UI_SCALE_CHANGED")
  eq(icon().point, nil, "placed while on the cursor")
  icon().center = { 1000, 192 }
  icon().scripts.OnDragStop(icon())
  eq(MoonclothForeverDB.pos.w, 2730) eq(icon().point[4], 1000)
end)

test("without an icon, show says so and a new screen size does no harm", function()
  tailor(nil)
  local make = CreateFrame
  CreateFrame = function(kind, name) if kind == "Button" then error("no button") end return make(kind, name) end
  local fine, err = pcall(function()
    M.login(root)
    M.fire("UI_SCALE_CHANGED")
    M.chat = {}
    M.slash("show")
    ok(M.said(M.ns.L.noIcon), table.concat(M.chat, " / "))
  end)
  CreateFrame = make
  if not fine then error(err, 0) end
end, 1)

both("a hiding that ends at a tailor's ready moment shows the icon and its flash at once", function()
  tailor(nil)
  stored("Second", M.server + 30)
  M.login(root)
  M.pass(2)
  M.slash("hide")
  M.pass(40)
  eq(icon().shown, true)
  ok(icon().flashAnim.played and not icon().flashAnim.playedHidden, "flash played while hidden")
end)

both("a tailor that got ready in a fight and was hidden in it is still told after it", function()
  alt()
  stored("First", M.server - 10)
  stored("Second", M.server + 20)
  M.login(root)
  M.pass(2)
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.slash("combat off")
  M.pass(30)
  M.slash("hide")
  M.chat = {}
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  ok(M.said("Second"), "not told")
  eq(icon().shown, false)
end)

both("show right after another addon hid the icon says it is back", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  icon():Hide()
  M.chat = {}
  M.slash("show")
  eq(icon().shown, true)
  ok(M.said(M.ns.L.shown), table.concat(M.chat, " / "))
end)

both("a new tailor forgotten in the fight it was found in is not told as listed", function()
  M.name = "Tailor"
  M.login(root)
  M.pass(2)
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  craft(4 * DAY)
  M.pass(2)
  ok(entry(), "not written down")
  M.slash("forget " .. ME())
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.chat = {}
  M.pass(3)
  ok(not M.said("on the list now"), table.concat(M.chat, " / "))
end)

test("the icon keeps its place also when the new screen size comes after the event", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 1365, h = 768 }
  M.login(root)
  M.fire("UI_SCALE_CHANGED")
  M.screen = { 2730, 1536 }
  M.pass(3)
  eq(icon().point[4], 600)
end)

test("a wrong computer clock at login does not end a hiding", function()
  alt()
  stored("Tailor", M.server - 600)
  M.login(root) M.pass(3) M.slash("hide")
  M.serverTime, M.clock = 0, M.server - 3600
  M.login(root)
  M.serverTime, M.clock = nil, nil
  M.pass(5)
  eq(icon().shown, false)
end)

test("a place saved by an earlier version keeps too once the interface scale changes", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200 }
  M.login(root)
  M.pass(15)
  eq(icon().point[4], 300)
  M.screen = { 2730, 1536 }
  M.fire("UI_SCALE_CHANGED")
  eq(icon().point[4], 600) eq(icon().point[5], 400)
end)

both("an icon hidden by another addon is not called hidden once no tailor is ready", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  icon():Hide()
  M.pass(2)
  craft(4 * DAY)
  M.pass(3)
  M.chat = {}
  M.slash("")
  ok(not M.said(M.ns.L.listHidden), "called hidden")
  M.chat = {}
  M.slash("hide")
  ok(M.said(M.ns.L.showNone), "/mcf hide gives no reason")
end)

both("a tailor that gets ready in the second of the hiding still brings the icon back", function()
  tailor(nil)
  stored("Second", M.server + 30)
  M.login(root)
  M.pass(28)
  local b = MoonclothForeverDB.chars["Second-" .. W.realm]
  b.readyAt = M.server
  ctrlClick()
  M.pass(2)
  ok(M.said("Second"), "not told")
  eq(icon().shown, true)
end)

test("a hidden tailor that loses and learns the recipe again shows", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.slash("hide")
  M.book = false M.fire("SPELLS_CHANGED")
  M.pass(25)
  ok(entry().gone, "still listed")
  M.book = true M.fire("SPELLS_CHANGED")
  M.pass(25)
  eq(icon().shown, true)
end)

test("the once-a-second look leaves the icon on the cursor", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  ctrlDrag()
  icon():ClearAllPoints()
  M.screen = { 2730, 1536 }
  M.pass(2)
  eq(icon().point, nil, "placed while on the cursor")
end)

test("a screen size that is not final yet at login is not taken for an older place", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200 }
  M.screen = { 2730, 1536 }
  M.login(root)
  M.pass(3)
  M.screen = { 1365, 768 }
  M.pass(20)
  eq(icon().point[4], 300) eq(MoonclothForeverDB.pos.w, 1365)
end)

test("a second change of the screen, and a login after it, keep the relative place", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 1365, h = 768 }
  M.login(root)
  M.pass(15)
  M.screen = { 2730, 1536 }
  M.pass(15)
  M.login(root)
  eq(icon().point[4], 600)
  M.screen = { 1365, 768 }
  M.pass(2)
  eq(icon().point[4], 300) eq(icon().point[5], 200)
end)

test("a new width or a new height alone moves the icon too, and it is placed only then", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 1365, h = 768 }
  M.login(root)
  M.screen = { 2730, 768 } M.pass(1)
  eq(icon().point[4], 600)
  M.screen = { 2730, 1536 } M.pass(1)
  eq(icon().point[5], 400)
  local at = icon().point
  M.pass(3)
  ok(icon().point == at, "placed again each second")
end)

both("without the server's time a new Mooncloth still ends the hiding", function()
  tailor(nil)
  M.serverTime = 0
  M.login(root)
  M.pass(15)
  M.slash("hide")
  ok(entry().hid)
  craft(nil)
  eq(entry().hid, nil, "still marked after the craft")
  M.reset() M.surname = W.surname M.realm = W.realm MoonclothForeverDB = nil
  tailor(nil)
  M.serverTime = 0
  M.login(root)
  M.pass(15)
  M.slash("hide")
  ok(entry().hid)
  M.cd = { M.uptime, 4 * DAY } M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().hid, nil, "still marked although the game names a wait")
end)

both("test mode with nobody ready: an icon hidden by another addon is left alone", function()
  tailor(DAY)
  M.login(root)
  M.pass(2)
  M.slash("test")
  icon():Hide()
  M.pass(3)
  eq(icon().shown, false, "shown against the other addon")
end)

test("a screen size of zero is dropped; an empty list gives one answer to hide", function()
  tailor(nil)
  MoonclothForeverDB.pos = { x = 300, y = 200, w = 0, h = 768 }
  M.login(root)
  eq(icon().point[4], 300)
  M.pass(2)
  M.slash("forget " .. ME())
  M.chat = {}
  M.slash("hide")
  ok(not M.said(M.ns.L.showNone))
end)

test("a computer clock that is ahead does not end a hiding for good", function()
  alt()
  stored("Alice", M.server - 600)
  stored("Cora", M.server + 1800)
  M.login(root)
  M.pass(3)
  M.slash("hide")
  M.serverTime, M.clock = 0, M.server + 3600
  M.login(root)
  M.serverTime, M.clock = nil, nil
  M.pass(5)
  eq(icon().shown, false)
end)

both("a hiding ended by another tailor does not come back for the first one", function()
  alt()
  stored("Alice", M.server - 10)
  stored("Bob", M.server + 20)
  M.login(root)
  M.pass(2)
  M.slash("hide")
  M.pass(25)
  eq(icon().shown, true)
  local c = MoonclothForeverDB.chars
  eq(c["Alice-" .. W.realm].hid, nil, "still marked")
  c["Bob-" .. W.realm].readyAt = M.server + DAY
  M.pass(3)
  eq(icon().shown, true, "Alice hidden again")
end)

both("a login on a hidden tailor says once that its icon is hidden; other characters and shown ones do not", function()
  local function count()
    local n = 0
    for _, l in ipairs(M.chat) do if l:find(M.ns.L.listHidden, 1, true) then n = n + 1 end end
    return n
  end
  local function login(secs) M.chat = {} M.login(root) M.pass(secs or 40) return count() end
  tailor(nil)
  eq(login(), 0, "not hidden")
  M.slash("hide")
  M.pass(20)
  eq(count(), 0, "said right after the hiding")
  eq(login(5), 0, "too early")
  M.pass(40)
  eq(count(), 1, "hidden tailor")
  alt()
  eq(login(), 0, "another character")
  M.name, M.book = "Tailor", true
  M.combat = true
  eq(login(), 0, "in a fight")
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.pass(5)
  eq(count(), 1, "after the fight")
  M.chat = {}
  M.login(root)
  M.slash("test")
  M.pass(20)
  eq(count(), 0, "in test mode")
  M.slash("test")
  M.pass(2)
  eq(count(), 1, "after the test")
  M.slash("show")
  eq(login(3), 0, "shown again")
  M.slash("hide")
  M.pass(40)
  eq(count(), 0, "said again although hidden a moment ago")
  M.cd = { M.uptime, 4 * DAY }
  eq(login(), 0, "made meanwhile")
  stored("Second", M.server - 10)
  alt()
  M.login(root)
  M.pass(2)
  M.slash("hide")
  ok(MoonclothForeverDB.chars["Second-" .. W.realm].hid, "not hidden")
  tailor(DAY)
  eq(login(), 0, "a waiting tailor while another one is hidden")
end)

both("a forgotten tailor is not reminded of another one's hidden icon", function()
  tailor(nil)
  stored("Second", M.server - 10)
  M.login(root)
  M.pass(15)
  M.slash("hide")
  M.slash("forget " .. ME())
  M.chat = {}
  M.login(root)
  M.pass(30)
  eq(icon().shown, false)
  ok(not M.said(M.ns.L.listHidden), table.concat(M.chat, " / "))
end)

test("two spaces between the names are one", function()
  alt()
  stored("Tailor Needle", M.server + DAY)
  M.login(root)
  M.slash("  forget   tailor   needle  ")
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"].ignored, table.concat(M.chat, " / "))
end)

both("/mcf test off ends a hiding by another addon that began in the test", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  M.slash("test on")
  icon():Hide()
  M.pass(2)
  M.slash("test off")
  M.pass(2)
  eq(icon().shown, true)
end)

both("/mcf show in a fight says the icon comes after it, when it hides in combat", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  M.slash("hide")
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.chat = {}
  M.slash("show")
  ok(M.said(M.ns.L.shownFight), "fight: " .. table.concat(M.chat, " / "))
  eq(icon().shown, false, "shown in the fight")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(1)
  eq(icon().shown, true, "not back after the fight")
  M.slash("hide")
  M.slash("combat off")
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.chat = {}
  M.slash("show")
  ok(M.said(M.ns.L.shown) and not M.said(M.ns.L.shownFight), "combat off: " .. table.concat(M.chat, " / "))
  eq(icon().shown, true)
end)

both("an older entry of this tailor beside its own is folded in and never turns ready by itself", function()
  stored("Tailor", M.server - 10, "")     -- left by a login without the surname, long ready
  stored(ME(), M.server + DAY)
  tailor(DAY)
  M.login(root)
  M.pass(70)
  eq(MoonclothForeverDB.chars["Tailor-"], nil, "older entry kept")
  ok(entry().readyAt > M.server, "own wait lost")
  ok(not M.said(string.format(M.ns.L.nowReady, "Tailor")), "false ready: " .. table.concat(M.chat, " / "))
  eq(icon().shown, false)
end)

both("an older entry with a later wait does not give it to the tailor's own entry", function()
  stored("Tailor", M.server + 2 * DAY, "")
  stored(ME(), M.server - 10)
  tailor(nil)
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-"], nil, "older entry kept")
  ok(entry().readyAt <= M.server, "took the older entry's wait")
  eq(icon().shown, true, "ready tailor")
end)

both("an icon hidden by another addon stays hidden until a new tailor is ready or /mcf show", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  eq(icon().shown, true)
  icon():Hide()                          -- another addon hides it
  M.pass(5)
  eq(icon().shown, false, "shown again by itself")
  M.chat = {}
  M.slash("show")
  eq(icon().shown, true, "/mcf show")
  ok(M.said(M.ns.L.shown), "reply: " .. table.concat(M.chat, " / "))
  icon():Hide()
  M.pass(2)
  MoonclothForever_OnCompartmentClick()
  eq(icon().shown, true, "compartment click")
  icon():Hide()
  stored("Second", M.server + 3)
  M.pass(5)
  eq(icon().shown, true, "a newly ready tailor")
end)

both("an icon hidden by another addon stays hidden after a fight; /mcf show in the fight brings it after it", function()
  tailor(nil)
  M.login(root)
  M.pass(2)
  icon():Hide()
  M.pass(2)
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.pass(2)
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  eq(icon().shown, false, "shown again after a fight")
  M.combat = true M.fire("PLAYER_REGEN_DISABLED")
  M.chat = {}
  M.slash("show")
  ok(M.said(M.ns.L.shownFight), "reply in the fight: " .. table.concat(M.chat, " / "))
  M.combat = false M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  eq(icon().shown, true, "not back after the fight")
end)

both("/mcf show with nothing ready lists the tailors instead", function()
  alt()
  stored(ME(), M.server + DAY)
  M.login(root)
  M.slash("show")
  ok(not M.said("no longer hidden"), "claims an icon")
  ok(M.said(ME() .. ": ") and M.said(M.ns.L.showNone), "list")
  M.slash("forget " .. ME())
  M.chat = {}
  M.slash("show")
  ok(M.said(M.ns.L.tipEmpty) and not M.said(M.ns.L.showNone), "empty list")
end)

both("a click lists the tailors in chat", function()
  tailor(nil)
  M.login(root)
  M.chat = {}
  icon().scripts.OnClick(icon(), "LeftButton")
  eq(icon().shown, true)
  ok(M.said(ME() .. ": "), "list")
  eq(table.concat(icon().clicks, " "), "LeftButtonUp RightButtonUp")
end)

both("a tailor that becomes ready ends the hiding; the label counts the others", function()
  tailor(nil)
  stored("Second", M.server + 30)
  M.login(root)
  ctrlClick()
  M.pass(40)
  eq(icon().shown, true)
  eq(icon().label.text, "Tailor +1")
end)

test("the label shows the bare name of a tailor on another realm", function()
  alt()
  stored("Far", 0, "Elsewhere")
  M.login(root)
  eq(icon().label.text, "Far")
  ok(tip():find("Far-Elsewhere | Ready", 1, true), "the tooltip keeps the realm")
end)

test("the icon has a tooltip with every tailor and its hints, all wrapped", function()
  tailor(nil)
  stored("Other", M.server + 2 * DAY)
  stored("Far", M.server + DAY, "Elsewhere")
  MoonclothForeverDB.chars["Gone-Realm"] = { readyAt = 0, ignored = true }
  M.login(root)
  ok(icon().scripts.OnEnter and icon().scripts.OnLeave, "no tooltip")
  M.unwrapped = nil
  local text = tip()
  ok(text:find("Tailor | Ready", 1, true), text)
  ok(text:find("Far-Elsewhere | 1d 0h", 1, true), text)
  ok(text:find("Other | 2d 0h", 1, true), text)
  ok(not text:find("Gone", 1, true), "ignored character listed")
  ok(text:find("Ctrl+drag: move", 1, true) and text:find("Ctrl+right-click", 1, true) and text:find("Click: list", 1, true)
    and text:find("/mcf forget", 1, true), "hints")
  ok(text:find("Tailor") < text:find("Far") and text:find("Far") < text:find("Other"), "order")
  ok(not M.unwrapped, "a long line without wrap: " .. tostring(M.unwrapped))
  entry().readyAt = M.server + 3 * DAY
  M.slash("test")
  ok(tip():find("Tailor |", 1, true) < tip():find("Far", 1, true), "this character stays first")
  M.slash("lock on")
  ok(not tip():find("Drag to move", 1, true), "locked: no drag hint")
end)

test("the open tooltip follows the time and goes away with the icon", function()
  tailor(nil)
  stored("Other", M.server + 90)
  M.login(root)
  ok(tip():find("Other | 2m", 1, true))
  local lines = #M.tooltip
  M.pass(40)
  ok(table.concat(M.tooltip, "\n"):find("Other | 1m", 1, true), "stale tooltip")
  eq(#M.tooltip, lines, "lines pile up")
  ctrlClick()
  eq(M.tipOwner, nil, "tooltip left behind")
end)

test("the golden light is gold, brightest at the icon's edge and fainter outward", function()
  tailor(nil)
  M.login(root)
  local g = icon().glows
  eq(#g, 16, "four rings of four strips")
  local last = 2
  for k = 1, 4 do
    local a = g[k * 4].color[4]
    for j = k * 4 - 3, k * 4 do
      local c = g[j].color
      ok(c[1] == 1 and c[2] > 0.6 and c[3] < 0.3, "strip " .. j .. " not gold")
      eq(c[4], a, "ring " .. k .. " uneven")
      ok(g[j].point and g[j].point[2] == icon(), "strip " .. j .. " not tied to the icon")
    end
    ok(a < last and a > 0, "ring " .. k .. " not fainter than the one inside")
    last = a
  end
end)

test("the light pulses only while the icon is shown", function()
  tailor(nil)
  M.login(root)
  local pulse
  for _, t in ipairs(icon().children) do
    for _, g in ipairs(t.children) do if g ~= icon().flashAnim then pulse = g end end
  end
  ok(pulse and pulse.playing, "not pulsing while shown")
  M.slash("hide")
  ok(not pulse.playing, "pulsing while hidden")
  M.slash("show")
  ok(pulse.playing, "not pulsing after it came back")
end)

test("dragging saves the place; a new size keeps it; locked icons do not move; reset", function()
  tailor(nil)
  M.login(root)
  eq(icon().point[1], "CENTER") eq(icon().point[3], "CENTER")
  ctrlDrag()
  ok(icon().moving, "moves")
  icon().center = { 300, 200 }
  icon().scripts.OnDragStop(icon())
  ok(not icon().moving)
  eq(MoonclothForeverDB.pos.x, 300) eq(MoonclothForeverDB.pos.y, 200)
  M.slash("scale 200")
  eq(icon().point[4], 150, "same place on screen at twice the size")
  eq(icon().point[3], "BOTTOMLEFT")
  icon().center = { 150, 100 }
  ctrlDrag()
  icon().scripts.OnDragStop(icon())
  eq(MoonclothForeverDB.pos.x, 300, "saved in screen units")
  M.login(root)
  eq(icon().point[4], 150, "kept over a login")
  M.slash("lock")
  ctrlDrag()
  ok(not icon().moving, "locked")
  icon().scripts.OnDragStop(icon())
  M.slash("reset")
  eq(MoonclothForeverDB.pos, nil)
  eq(icon().point[3], "CENTER")
  eq(icon().scale, 1)
end)

test("an icon hidden while being dragged is put down and its place saved", function()
  tailor(nil)
  M.login(root)
  ctrlDrag()
  icon().center = { 50, 60 }
  M.fire("PLAYER_REGEN_DISABLED")
  eq(icon().shown, false)
  ok(not icon().moving, "still on the cursor")
  eq(MoonclothForeverDB.pos.x, 50)
end)

test("size: percent or factor, only from 50 to 200; without a number it says the size", function()
  tailor(nil)
  M.login(root)
  M.slash("scale 120")
  eq(icon().scale, 1.2)
  M.slash("scale 0.5")
  eq(icon().scale, 0.5)
  M.slash("scale 1,5")
  eq(icon().scale, 1.5)
  M.slash("scale 200%")
  eq(icon().scale, 2)
  for _, bad in ipairs({ "scale", "scale 20", "scale 300", "scale abc", "scale nan", "scale -1", "scale 5.5", "scale 49", "scale 201" }) do
    M.chat = {}
    M.slash(bad)
    eq(icon().scale, 2, bad)
    ok(M.said("50 to 200"), bad .. ": no hint")
    -- the size is named only when asked for it, so a wrong number does not read as done
    eq(M.said("Icon size: 200%") and true or false, bad == "scale", bad .. ": size named")
  end
  M.slash("scale 50")
  eq(icon().scale, 0.5)
end)

test("test mode shows the icon on any character, also in combat, labelled as a test", function()
  tailor(nil)
  M.login(root)
  M.slash("test")
  eq(icon().shown, true)
  eq(icon().label.text, "Test")
  M.fire("PLAYER_REGEN_DISABLED")
  eq(icon().shown, true)
  ctrlClick()
  eq(icon().shown, true, "right-click does not end the test")
  M.fire("PLAYER_REGEN_ENABLED")
  M.slash("TEST")
  eq(icon().shown, true, "the right-click during the test did not hide it")
  eq(icon().label.text, "Tailor")
  alt()
  MoonclothForeverDB.chars = {}
  M.login(root)
  M.slash("  test  ")
  eq(icon().label.text, "Test")
  M.slash("test")
  eq(icon().shown, false)
end)

-- commands -------------------------------------------------------------------------------------
test("/mcf lists the tailors; without any it says what to do", function()
  alt()
  MoonclothForeverDB = { seen = true }
  M.login(root)
  M.slash("")
  ok(M.said("No tailor with Mooncloth seen yet"), "hint")
  stored("Tailor", M.server + 90)
  M.chat = {}
  M.slash("list")
  ok(M.said("Tailor: ") and M.said("2m"), table.concat(M.chat, "\n"))
  M.chat = {}
  MoonclothForever_OnCompartmentClick()
  ok(M.said("Tailor: "), "compartment click")
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  local text = table.concat(M.tooltip, "\n")
  ok(text:find("Tailor | 2m", 1, true) and text:find("Click | List your tailors", 1, true), text)
  MoonclothForever_OnCompartmentLeave()
  eq(M.tipOwner, nil)
end)

both("forget needs a name; this character stays away until it makes Mooncloth again", function()
  tailor(nil)
  M.login(root)
  M.chat = {}
  M.slash("forget")
  ok(entry() and not entry().ignored, "forgotten without a name")
  ok(M.said("/mcf forget <name surname>") and M.said(ME() .. ": "), "usage and list")
  M.slash("forget tailor")
  eq(icon().shown, false)
  ok(M.said(ME() .. " is no longer tracked"))
  M.chat = {}
  M.slash("forget Tailor")
  ok(M.said(ME() .. " is no longer tracked") and not M.said("No character"), "forgetting twice")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(15)
  M.login(root)
  M.pass(15)
  M.open({ learned = true })
  M.pass(5)
  eq(icon().shown, false, "came back by itself")
  M.slash("")
  ok(M.said("taken off the list come back"), "listed")
  craft(7200)
  M.pass(3)
  M.jump(7300)
  eq(icon().shown, true, "tracked again after a craft")
end)

both("a forgotten character on cooldown stays away too, also when forgotten on an alt", function()
  tailor(7200)
  M.login(root)
  M.slash("forget Tailor")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(3)
  ok(entry().ignored, "tracked again by its running cooldown")
  M.jump(7300)
  eq(icon().shown, false)
  -- forgotten on an alt: the tailor's next login does not bring it back
  MoonclothForeverDB.chars[KEY()] = nil
  stored(ME(), M.server + 600)
  alt()
  M.login(root)
  M.chat = {}
  M.slash("forget Tailor")
  ok(entry() and entry().ignored, "not hidden from the alt")
  ok(M.said(ME() .. " is no longer tracked"), table.concat(M.chat, "\n"))
  tailor(nil)
  M.login(root)
  M.pass(20)
  M.open({ learned = true })
  M.pass(5)
  M.close()
  M.jump(700)
  ok(entry().ignored, "back after its own login")
  eq(icon().shown, false, "shown after its own login")
  craft(7200)
  M.pass(3)
  ok(not entry().ignored, "a craft brings it back")
end)

test("forget finds names whatever the case, also in other alphabets, and by realm", function()
  alt()
  stored("Old", 0)
  stored("Портной", 0)
  stored("Far", 0, "BloodFurnace")
  stored("Twin", 0)
  stored("Twin", 0, "Elsewhere")
  M.login(root)
  M.slash("forget old")
  ok(MoonclothForeverDB.chars["Old-Realm"].ignored, "Old stays")
  M.slash("forget портной")
  ok(MoonclothForeverDB.chars["Портной-Realm"].ignored, "Cyrillic name stays")
  M.slash("forget far-blood furnace")
  ok(MoonclothForeverDB.chars["Far-BloodFurnace"].ignored, "realm with a space")
  M.slash("forget Twin-Elsewhere")
  ok(not MoonclothForeverDB.chars["Twin-Realm"].ignored and MoonclothForeverDB.chars["Twin-Elsewhere"].ignored, "the wrong twin")
  M.slash("forget twin")
  ok(MoonclothForeverDB.chars["Twin-Realm"].ignored)
  eq(icon().shown, false)
end)

test("an unknown or unclear name removes nobody, shows the list and prints no chat codes", function()
  alt()
  stored("Twin", 0, "One")
  stored("Twin", 0, "Two")
  M.login(root)
  M.chat = {}
  M.slash("forget twin")
  ok(not MoonclothForeverDB.chars["Twin-One"].ignored and not MoonclothForeverDB.chars["Twin-Two"].ignored, "one of two removed")
  ok(M.said("Several characters are named twin") and M.said("Twin-One: "), "list")
  M.chat = {}
  M.slash("forget nobody")
  ok(M.said("No character named nobody"), "unknown name")
  M.slash("forget |Hitem:1|h[x]|h")
  ok(M.said("||Hitem:1||h[x]||h"), "chat codes not made harmless")
  M.slash("forget")
  M.slash("forget Alt")
  ok(not entry("Alt"), "a character that was never listed")
end)

test("switches flip, take on and off, and are saved; help lists every command", function()
  tailor(nil)
  M.login(root)
  M.slash("sound")
  eq(MoonclothForeverDB.sound, true)
  M.slash("sound on")
  eq(MoonclothForeverDB.sound, true, "on must not switch it off")
  ok(M.said("A sound plays"))
  M.slash("sound OFF")
  eq(MoonclothForeverDB.sound, false)
  M.slash("combat on")
  eq(MoonclothForeverDB.combat, true)
  M.slash("combat")
  eq(MoonclothForeverDB.combat, false)
  M.slash("lock 1")
  eq(MoonclothForeverDB.locked, true)
  M.slash("lock 0")
  eq(MoonclothForeverDB.locked, false)
  M.chat = {}
  M.slash("help")
  local help = table.concat(M.chat, "\n")
  local core = read("Core.lua")
  local n = 0
  for cmd in core:gmatch('cmd == "(%a+)"') do
    n = n + 1
    if cmd ~= "list" then ok(help:find("/mcf " .. cmd, 1, true), "help lacks " .. cmd) end
  end
  ok(n >= 10, "commands not found in the code")
  M.chat = {}
  M.slash("nonsense")
  ok(M.said("/mcf test"), "unknown command shows the help")
end)

-- saved data -----------------------------------------------------------------------------------
test("broken saved data is repaired, not fatal", function()
  tailor(DAY)
  MoonclothForeverDB = { chars = { 5, ["A-B"] = "x", ["C-D"] = { readyAt = "soon" }, ["E-F"] = { readyAt = 0 / 0, name = {}, realm = 7 } },
    scale = 40, locked = "yes", pos = { x = "left" }, combat = 1, sound = {} }
  M.login(root)
  local d = MoonclothForeverDB
  eq(d.scale, 1) eq(d.locked, false) eq(d.pos, nil) eq(d.combat, true) eq(d.sound, false) eq(d.v, 1)
  eq(d.chars[1], nil) eq(d.chars["A-B"], nil) eq(d.chars["C-D"].readyAt, 0)
  eq(d.chars["E-F"].readyAt, 0) eq(d.chars["E-F"].name, nil) eq(d.chars["E-F"].realm, nil)
  M.pass(3)
  tip()
  M.slash("")
  for _, pos in ipairs({ { x = 0 / 0, y = 5 }, { x = 1e9, y = 5 }, { x = -5, y = 5 }, { p = "FOO", x = 5 }, "text" }) do
    MoonclothForeverDB = { pos = pos, scale = 0 / 0 }
    M.login(root)
    eq(MoonclothForeverDB.pos, nil, "bad place kept")
    eq(icon().scale, 1)
    eq(#M.tickers, 1, "the addon stopped")
  end
  MoonclothForeverDB = "text"
  M.login(root)
  ok(entry(), "fresh data")
end)

test("commands and events before the login do nothing and raise nothing", function()
  tailor(nil)
  M.login(root)
  local boot = M.boot
  MoonclothForeverDB = nil
  M.chat, M.frames = {}, {}
  local ns = {}
  for _, file in ipairs({ "Locale.lua", "Core.lua" }) do assert(loadfile(root .. "/" .. file))("MoonclothForever", ns) end
  M.boot = M.frames[1]
  M.slash("test")
  MoonclothForever_OnCompartmentClick()
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  M.fire("PLAYER_REGEN_DISABLED")
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c", 18560)
  M.fire("TRADE_SKILL_SHOW")
  eq(#M.chat, 0)
  ok(boot ~= M.boot)
end)

test("another profession's window, or news without a window, ends no wait", function()
  M.name = "Tailor"
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(65)
  M.open({ learned = true, cd = DAY - 65 })   -- the Tailoring window names the wait
  M.pass(2)
  M.close()
  M.open({ learned = true, profession = 333 })
  M.pass(130)
  eq(icon().shown, false, "another profession believed")
  M.close()
  M.open({ learned = true, profession = 0, name = "Cooking" })   -- this game: no number, only the name
  M.pass(130)
  eq(icon().shown, false, "another profession believed by its name")
  M.close()
  M.learnedAnywhere = true
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
  M.pass(10)
  eq(icon().shown, false, "news without a window believed")
  M.learnedAnywhere = false
  M.open({ learned = true })
  M.pass(1)
  M.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
  M.pass(65)
  eq(icon().shown, true, "the own window is believed after it named the wait")
end)

test("a switch command with a wrong word changes nothing and shows how it is used", function()
  alt()
  M.login(root)
  M.chat = {}
  M.slash("lock maybe")
  eq(MoonclothForeverDB.locked, false)
  ok(M.said("/mcf lock"), "usage")
  M.slash("lock")
  eq(MoonclothForeverDB.locked, true)
end)

test("forget finds a character of another realm by its bare name, unless two share it", function()
  alt()
  stored("Far", M.server + DAY, "Elsewhere")
  M.login(root)
  M.slash("forget far")
  ok(MoonclothForeverDB.chars["Far-Elsewhere"].ignored, "not removed")
  stored("Far", M.server + DAY, "Elsewhere")
  stored("Far", M.server + DAY, "Third")
  M.slash("forget far")
  ok(not MoonclothForeverDB.chars["Far-Elsewhere"].ignored and not MoonclothForeverDB.chars["Far-Third"].ignored, "one of two removed")
  M.slash("forget far-third")
  ok(not MoonclothForeverDB.chars["Far-Elsewhere"].ignored and MoonclothForeverDB.chars["Far-Third"].ignored)
end)

test("hide answers in test mode and when nothing is ready", function()
  alt()
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.chat = {}
  M.slash("hide")
  ok(M.said("Tailor: ") and not M.said("Hidden"), "list instead of a hiding")
  M.slash("test")
  M.chat = {}
  M.slash("hide")
  ok(M.said("Test:"), "test hint")
  eq(icon().shown, true)
  ctrlClick()
  eq(icon().shown, true)
end)

test("a login without a realm name waits for it; an empty realm name is a name", function()
  tailor(nil)
  MoonclothForeverDB = nil
  M.realm = nil
  M.login(root)
  M.pass(15)
  eq(next(MoonclothForeverDB.chars), nil, "tracked before the realm was read")
  M.realm = ""
  M.pass(3)
  ok(MoonclothForeverDB.chars["Tailor-"], "not tracked with this game's empty realm name")
end)

-- no realm name, profession ids 0, "not ready" for an open window, the cooldown by spell number
test("a tailor on cooldown is found at login and in the window", function()
  M.name, M.realm, M.book = "Stitch", "", true
  M.uptime = 4348227
  M.cd = { 4225913.408, 342000 }
  M.baseCd = 342000000
  M.login(root)
  M.pass(15)
  local c = MoonclothForeverDB.chars["Stitch-"]
  ok(c, "tailor not found at login")
  near(c.readyAt, M.server + 219686, 20, "time left")
  M.chat = {}
  M.slash("")
  ok(M.said("Stitch: ") and M.said("2d 13h"), table.concat(M.chat, " / "))
  MoonclothForeverDB.chars = {}
  M.noSpell = true
  M.open({ learned = true, cd = 219686.265625, ready = false, profession = 0, name = "Tailoring" })
  M.pass(3)
  c = MoonclothForeverDB.chars["Stitch-"]
  ok(c, "tailor not found in the window")
  near(c.readyAt, M.server + 219686, 5, "time left from the window")
end)

test("a saved place the game refuses is dropped", function()
  alt()
  MoonclothForeverDB = { pos = { x = 100, y = 100 } }
  M.badPoint = true
  M.login(root)
  M.badPoint = false
  eq(MoonclothForeverDB.pos, nil)
  ok(M.tickers[1], "login stopped")
end)

test("the addon list shows the addon's own icon, which ships with it", function()
  local toc = read("MoonclothForever.toc")
  eq(toc:match("## IconTexture: ([^\r\n]+)"), "Interface\\AddOns\\MoonclothForever\\icon")
  local f = io.open(root .. "/icon.tga", "rb")
  ok(f, "icon.tga missing")
  local head = f:read(18)
  f:close()
  eq(head:byte(3), 2, "not an uncompressed true-colour tga")
  eq(head:byte(13) + 256 * head:byte(14), 64, "width")
  eq(head:byte(15) + 256 * head:byte(16), 64, "height")
end)

-- Forever characters have a surname ---------------------------------------------------------------
test("a character is kept and shown by first name and surname", function()
  tailor(0)
  M.surname = "Needle"
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not kept with the surname")
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "kept by the first name too")
  eq(icon().label.text, "Tailor Needle")
  ok(tip():find("Tailor Needle", 1, true), "tooltip without the surname")
end)

test("two characters with the same first name stay apart and are told apart", function()
  stored("Tailor Needle", 0)
  stored("Tailor Lumen", 0)
  alt()
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"] and MoonclothForeverDB.chars["Tailor Lumen-Realm"], "merged")
  local label = icon().label.text
  ok(label:find("Tailor Lumen", 1, true) or label:find("Tailor Needle", 1, true), "label without the surname: " .. label)
  M.slash("forget Tailor")
  ok(not MoonclothForeverDB.chars["Tailor Needle-Realm"].ignored and not MoonclothForeverDB.chars["Tailor Lumen-Realm"].ignored,
    "the first name alone removed one of two")
  M.slash("forget Tailor Lumen")
  ok(MoonclothForeverDB.chars["Tailor Lumen-Realm"].ignored, "full name not removed")
  ok(not MoonclothForeverDB.chars["Tailor Needle-Realm"].ignored, "the other one removed")
  M.chat = {}
  M.slash("forget tailor")
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"].ignored, "the one name still listed not enough")
  ok(M.said("Tailor Needle is no longer tracked"), table.concat(M.chat, "\n"))
end)

test("a tailor kept by the first name alone moves to the name with surname at its login", function()
  local at = M.server + 3 * DAY
  stored("Tailor", at)
  tailor(nil)
  M.book, M.cd = true, nil
  M.surname = "Needle"
  M.cd = { M.uptime - (4 * DAY - 3 * DAY), 4 * DAY }
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  local c = MoonclothForeverDB.chars["Tailor Needle-Realm"]
  ok(c and c.name == "Tailor Needle", "not moved")
end)

test("a name the game does not know yet is not kept", function()
  tailor(0)
  M.name = UNKNOWNOBJECT
  M.login(root)
  M.pass(3)
  eq(MoonclothForeverDB.chars["Unknown-Realm"], nil)
  M.name = "Tailor"
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor-Realm"], "not kept once the name is known")
end)

-- 1.0.1 ------------------------------------------------------------------------------------------
test("the toc loads the texts before the code, and nothing else", function()
  eq(table.concat(M.tocFiles(root), " "), "Locale.lua Core.lua")
end)

test("a server clock that answers nothing believable cuts no wait and makes nobody ready", function()
  for _, bad in ipairs({ 0, false, -1, 5000, 0 / 0 }) do
    M.reset()
    MoonclothForeverDB = nil
    tailor(200000)
    M.login(root)
    M.pass(15)
    local at = entry().readyAt
    alt()
    M.serverTime = bad
    M.clock = bad == false and 0 or nil -- the computer's clock is wrong too
    M.login(root)
    M.chat = {}
    M.pass(5)
    eq(entry().readyAt, at, tostring(bad) .. ": wait changed")
    eq(icon().shown, false, tostring(bad) .. ": shown as ready")
    ok(not M.said("is ready"), tostring(bad) .. ": announced")
    M.slash("")
    ok(not M.said("Ready"), tostring(bad) .. ": listed as ready")
  end
  M.serverTime, M.clock = M.secret(0), 0
  M.pass(3)
  eq(icon().shown, false, "secret clock")
end)

test("a wait cut by the computer's own clock is shown cut but not saved so", function()
  stored("Tailor", M.server + 4 * DAY)
  alt()
  M.serverTime = false
  M.clock = M.server - 30 * DAY -- the computer's clock is a month behind
  M.login(root)
  M.pass(2)
  eq(entry().readyAt, M.server + 4 * DAY - 2, "saved by the computer's clock")
  M.serverTime, M.clock = nil, nil
  M.pass(2)
  ok(entry().readyAt > M.server + 3 * DAY, "wait lost")
end)

test("an icon without its light still tells in chat, plays the sound and shows", function()
  stored("Tailor", M.server + 30)
  alt()
  MoonclothForeverDB.sound = true
  M.noAnimations = true
  M.login(root)
  ok(M.said("Something went wrong"), "not told")
  eq(M.errors, 1, "more than the light went wrong")
  M.chat = {}
  M.pass(40)
  ok(M.said("Mooncloth is ready: Tailor"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 1, "sound")
  eq(icon().shown, true, "icon")
end, 1)

test("without an icon at all the chat line and the sound still come", function()
  stored("Tailor", M.server + 30)
  alt()
  MoonclothForeverDB.sound = true
  MoonclothForeverDB.seen = nil
  local made = CreateFrame
  CreateFrame = function(kind, name)
    if name == "MoonclothForeverIcon" then error("no frame") end
    return made(kind, name)
  end
  M.login(root)
  CreateFrame = made
  eq(M.ns.icon, nil)
  ok(M.said("An icon appears when Mooncloth is ready"), "login stopped at the icon")
  eq(M.errors, 1, "more than the missing frame went wrong")
  M.chat = {}
  M.pass(40)
  ok(M.said("Mooncloth is ready: Tailor"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 1, "sound")
  M.slash("")
  M.slash("scale 150")
  M.slash("reset")
  M.slash("test")
  M.slash("hide")
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
end, 1)

test("an error once a second is told once and the addon keeps going", function()
  stored("Tailor", M.server + 30)
  alt()
  M.login(root)
  MoonclothForeverDB.chars["Broken-Realm"] = { readyAt = "soon", name = "Broken" }
  M.chat = {}
  M.pass(5)
  local n = 0
  for _, line in ipairs(M.chat) do if line:find("Something went wrong", 1, true) then n = n + 1 end end
  eq(n, 1, "told")
  MoonclothForeverDB.chars["Broken-Realm"] = nil
  M.pass(40)
  ok(M.said("Mooncloth is ready: Tailor"), "stopped")
end, 1)

test("a window opened again without the cooldown filled in ends no wait the spell still names", function()
  tailor(200000)
  M.login(root)
  M.pass(13)
  prove(200000 - 13)
  M.pass(600)
  M.chat = {}
  M.open({ learned = true, cd = nil })
  M.pass(6)
  ok(entry().readyAt > M.server + DAY, "wait ended")
  eq(icon().shown, false)
  ok(not M.said("is ready"), "announced")
end)

test("a newer version mark in the saved data is kept", function()
  MoonclothForeverDB = { v = 2, seen = true }
  alt()
  M.login(root)
  eq(MoonclothForeverDB.v, 2)
  MoonclothForeverDB = { v = "x", seen = true }
  M.login(root)
  eq(MoonclothForeverDB.v, 1)
end)

test("help names the switch words that work, in every language", function()
  for _, loc in ipairs(LOCALES) do
    M.reset()
    MoonclothForeverDB = nil
    M.locale = loc
    alt()
    local ns = M.login(root)
    for _, k in ipairs({ "helpCombat", "helpSound" }) do
      ok(ns.LOCALES[loc][k]:find("on/off", 1, true), loc .. "." .. k)
    end
    M.slash("sound on")
    eq(MoonclothForeverDB.sound, true, loc)
    M.slash("sound off")
    eq(MoonclothForeverDB.sound, false, loc)
  end
end)

test("a hidden character says hidden, not removed, and comes back when it knows the recipe", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  M.book, M.cd = false, nil
  M.fire("SPELLS_CHANGED")
  M.chat = {}
  M.pass(30)
  ok(M.said("is hidden from the list"), table.concat(M.chat, "\n"))
  ok(entry() and entry().gone, "kept")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(3)
  ok(not entry().gone, "not back")
end)

test("a short cooldown in the open window's last seconds ends no wait", function()
  tailor(200000)
  M.login(root)
  M.pass(13)
  prove(200000 - 13)
  M.pass(600)
  M.chat = {}
  M.cd = { M.uptime, 1.5 }   -- only a short cooldown is named, the recipe's own is hidden behind it
  M.open({ learned = true, cd = nil })
  M.pass(1)
  M.cd = { M.uptime, 1.5 }
  M.pass(1)
  M.cd = { M.uptime, 1.5 }
  M.pass(1)
  ok(entry().readyAt > M.server + DAY, "wait ended")
  ok(not M.said("is ready"), "announced")
end)

test("a server reading far ahead is not believed", function()
  tailor(36000)
  M.login(root)
  M.pass(15)
  local at = entry().readyAt
  M.serverTime = M.server + 400 * DAY
  M.clock = M.server
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  M.serverTime, M.clock = nil, nil
  M.pass(2)
  near(entry().readyAt, at, 2, "wait moved")
  alt()
  M.login(root)
  M.chat = {}
  M.serverTime = M.server + 400 * DAY
  M.clock = M.server + 400 * DAY
  M.pass(2)
  ok(not M.said("is ready"), "announced")
  eq(icon().shown, false)
end)

test("a craft while no clock answers is timed once the clock is back", function()
  tailor(0)
  M.serverTime, M.clock = 0, 0   -- no believable clock since login
  M.login(root)
  M.pass(15)
  craft(342000)
  M.pass(3)
  local c = entry()
  ok(c.readyAt == 0 or c.readyAt > 1.6e9, "saved as " .. tostring(c.readyAt))
  M.pass(3)
  M.serverTime, M.clock = nil, nil
  M.pass(3)
  ok(entry().readyAt > M.server + 3 * DAY, "not timed")
  eq(icon().shown, false)
end)

test("each different error is told once; errors in events and commands stop nothing", function()
  stored("Tailor", M.server + 30)
  alt()
  M.login(root)
  M.chat = {}
  MoonclothForeverDB.chars["Broken-Realm"] = { readyAt = "soon", name = "Broken" }
  M.fire("PLAYER_REGEN_DISABLED")
  M.fire("PLAYER_REGEN_ENABLED")
  M.slash("")
  M.pass(3)
  MoonclothForeverDB.chars["Broken-Realm"] = { readyAt = {}, name = "Broken" }
  M.pass(3)
  local n = 0
  for _, line in ipairs(M.chat) do if line:find("Something went wrong", 1, true) then n = n + 1 end end
  ok(n >= 2 and n <= 4, "told " .. n .. " times")
  MoonclothForeverDB.chars["Broken-Realm"] = nil
  M.pass(40)
  ok(M.said("Mooncloth is ready: Tailor"), "stopped")
end, 2)

test("an error line names where in the addon it came from", function()
  stored("Tailor", M.server + 30)
  alt()
  M.login(root)
  M.chat = {}
  MoonclothForeverDB.chars["Broken-Realm"] = { readyAt = "soon", name = "Broken" }
  M.pass(2)
  local line
  for _, l in ipairs(M.chat) do if l:find("Something went wrong", 1, true) then line = l end end
  ok(line and line:find(" < Core%.lua:%d+"), "no call chain: " .. tostring(line))
  MoonclothForeverDB.chars["Broken-Realm"] = nil
  M.errors = 0 -- the broken entry is told once or twice, by the order the list is sorted in
end)

test("an error straight in a command names only the places that called it", function()
  stored("Tailor", M.server + 30)
  M.login(root)
  M.chat = {}
  SlashCmdList["MOONCLOTHFOREVER"](true)  -- once without a stack, to learn the line the command fails on
  local first
  for _, l in ipairs(M.chat) do if l:find("Something went wrong", 1, true) then first = l end end
  local at = first and first:match("Core%.lua:(%d+):")
  ok(at, "no error line: " .. tostring(first))
  M.login(root)
  M.chat = {}
  local P = '[string "@Interface\\AddOns\\MoonclothForever\\Core.lua"]'
  debugstack = function()
    return P .. ":" .. at .. ": in function <" .. P .. ":773>\n" .. P .. ":77: in function 'Outer'\n"
      .. "[C]: in function `xpcall'\n" .. P .. ":106: in function 'Safe'\n" .. P .. ":833: in function <" .. P .. ":830>\n"
  end
  SlashCmdList["MOONCLOTHFOREVER"](true)
  debugstack = nil
  local line
  for _, l in ipairs(M.chat) do if l:find("Something went wrong", 1, true) then line = l end end
  ok(line, "no error line")
  ok(line:find(" < Core.lua:77)", 1, true), "the caller at 77 dropped: " .. line)
  ok(not line:find("< Core.lua:" .. at, 1, true), "the error's own line in the chain: " .. line)
  ok(not line:find("Core.lua:773", 1, true) and not line:find("Core.lua:106", 1, true) and not line:find("Core.lua:833", 1, true),
    "a place that is not a caller: " .. line)
  M.errors = 0
end)

test("an empty list says when forgotten characters come back", function()
  tailor(nil)
  M.login(root)
  M.slash("forget Tailor")
  M.chat = {}
  M.slash("")
  ok(M.said("taken off the list come back") and M.said("/mcf add") and M.said("log in on it"), table.concat(M.chat, "\n"))
  ok(not M.said("No tailor with Mooncloth seen yet"), "says no tailor was seen while one was")
  stored("Other", M.server + DAY)
  M.chat = {}
  M.slash("")
  ok(not M.said("taken off the list come back"), "said beside a list")
  MoonclothForeverDB.chars["Other-Realm"] = nil
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  ok(table.concat(M.tooltip, "\n"):find("taken off the list come back", 1, true), "tooltip")
end)

test("a tailor on cooldown keeps its wait when no clock answers since login", function()
  tailor(200000)
  M.login(root)
  M.pass(15)
  local at = entry().readyAt
  M.serverTime, M.clock = false, 0
  M.login(root)
  M.pass(15)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().readyAt, at, "wait changed")
end)

test("with the server clock at 0 the computer's clock is used", function()
  stored("Tailor", M.server + 30)
  alt()
  M.serverTime = 0
  M.login(root)
  M.pass(40)
  eq(icon().shown, true, "not shown on time")
end)

test("a clock that goes bad mid-session keeps the last good time", function()
  stored("Tailor", M.server + DAY)
  alt()
  M.login(root)
  M.pass(2)
  M.serverTime, M.clock = false, 0
  M.chat = {}
  M.slash("")
  ok(M.said("23h"), table.concat(M.chat, "\n"))
end)

test("a tailor seen first while no clock answers is not listed as ready", function()
  tailor(200000)
  M.serverTime, M.clock = false, 0
  M.login(root)
  M.pass(15)
  ok(not entry() or entry().readyAt > 1.6e9, "listed as ready")
  ok(not M.said("Something went wrong"), table.concat(M.chat, "\n"))
  M.serverTime, M.clock = nil, nil
  M.pass(3)
  ok(entry() and entry().readyAt > M.server + DAY, "not timed once the clock is back")
end)

test("the computer's uptime counter wrapping in play does not stop the clock", function()
  stored("Tailor", M.server + 60)
  alt()
  M.login(root)
  M.pass(5)
  M.uptime = M.uptime - 2 ^ 32 / 1000
  M.pass(70)
  eq(icon().shown, true, "not shown after the wrap")
  ok(M.said("Mooncloth is ready: Tailor"), "not announced")
end)

test("a computer clock far behind at login gives way to the server clock once it answers", function()
  tailor(0)
  M.serverTime = false
  M.clock = M.server - 365 * DAY
  M.login(root)
  M.pass(15)
  M.serverTime, M.clock = nil, nil
  M.pass(2)
  craft(342000)
  M.pass(3)
  near(entry().readyAt, M.server + 342000, 5, "saved by the wrong clock")
end)

test("an open tooltip is not rebuilt in a fight", function()
  tailor(nil)
  MoonclothForeverDB = { seen = true, combat = false }
  M.login(root)
  M.pass(2)
  tip()
  M.combat = true
  M.fire("PLAYER_REGEN_DISABLED")
  M.tooltip = { "frozen" }
  M.pass(3)
  eq(M.tooltip[1], "frozen")
end)

test("errors with ever new texts are told at most five times", function()
  alt()
  M.login(root)
  local fight, n = InCombatLockdown, 0
  InCombatLockdown = function() n = n + 1 error("broken " .. n) end
  M.pass(10)
  InCombatLockdown = fight
  eq(M.errors, 5)
end, 5)

test("an error is counted in every language", function()
  for _, loc in ipairs(LOCALES) do
    M.reset()
    M.locale = loc
    local ns = M.login(root)
    ok(M.toldError("x " .. ns.LOCALES[loc].failed:gsub("%%s", "boom")), loc)
  end
end)

-- 1.0.2 ------------------------------------------------------------------------------------------
both("add puts only a character that knows Mooncloth back, and says so", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("add")
  ok(M.said(ME() .. " is already on the list"), table.concat(M.chat, "\n"))
  M.slash("forget Tailor")
  ok(entry().ignored, "not forgotten")
  M.chat = {}
  M.slash("add")
  ok(not entry().ignored and M.said(ME() .. " is back on the list"), table.concat(M.chat, "\n"))
  M.pass(3)
  eq(icon().shown, true)
  eq(#M.sounds, 0, "announced")
  ok(not M.said("Mooncloth is ready"), "alert for a character put back by hand")
  -- a character without the recipe cannot add itself
  alt()
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("add")
  ok(M.said("Only a character that has learned Mooncloth"), table.concat(M.chat, "\n"))
  eq(entry("Alt"), nil, "an alt was added")
  M.chat = {}
  M.slash("add Tailor")
  ok(M.said("Log in on Tailor") and M.said("type /mcf add there"), table.concat(M.chat, "\n"))
  M.chat = {}
  M.slash("add alt")
  ok(M.said("Only a character that has learned Mooncloth"), "own name not taken as this character")
  M.chat = {}
  M.slash("add " .. KEY("Alt"))
  ok(M.said("Only a character that has learned Mooncloth"), "own name with the realm")
  M.chat = {}
  M.slash("add help")
  ok(M.said("No character named help") and not M.said("Log in on help"), table.concat(M.chat, "\n"))
end)

both("add takes the wait the game names", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(15)
  M.slash("forget Tailor")
  M.book = nil -- the spell book gives no answer; the running cooldown still shows the recipe
  M.slash("add")
  ok(not entry().ignored, "not added")
  ok(entry().readyAt > M.server + 2 * DAY - 30, "wait lost")
  M.pass(2)
  eq(icon().shown, false, "shown as ready")
end)

both("add brings back a character hidden as no longer knowing Mooncloth once it knows it", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.book = false
  M.fire("SPELLS_CHANGED")
  M.pass(25)
  ok(entry().gone, "not hidden")
  M.slash("add")
  ok(entry().gone, "added without the recipe")
  M.book = true
  M.chat = {}
  M.slash("add")
  ok(not entry().gone and M.said("back on the list"), table.concat(M.chat, "\n"))
end)

both("a tailor that learns Mooncloth again after being hidden is announced as ready", function()
  tailor(nil)
  M.login(root)
  MoonclothForeverDB.sound = true
  M.pass(15)
  M.book = false
  M.fire("SPELLS_CHANGED")
  M.pass(25)
  ok(entry().gone, "not hidden")
  M.sounds, M.chat = {}, {}
  M.book = true
  M.fire("NEW_RECIPE_LEARNED")
  M.pass(3)
  eq(icon().shown, true)
  ok(M.said("Mooncloth is ready: Tailor"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 1, "sound")
end)

test("test mode on a locked icon says how to move it, and plays the sound once", function()
  alt()
  MoonclothForeverDB = { seen = true, sound = true, locked = true }
  M.login(root)
  M.chat = {}
  M.slash("test")
  ok(M.said("It is locked: type /mcf lock") and not M.said("drag it where you want it"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 1, "sound in test mode")
  ok(not tip():find("right-click", 1, true), "tooltip offers a hide that only repeats the test text")
  M.chat = {}
  icon().scripts.OnClick(icon(), "RightButton")
  ok(M.said("It is locked") and not M.said("Hold Ctrl and right-click"), "a hint the test mode does not keep")
  M.slash("test")
  M.slash("lock off")
  ok(M.said("hold Ctrl and drag it"), "unlock does not say how to move")
  M.chat = {}
  M.slash("test")
  ok(M.said("drag it where you want it"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 2, "sound in test mode, unlocked")
  M.slash("test")
  MoonclothForeverDB.sound = false
  M.slash("test")
  eq(#M.sounds, 2, "sound while switched off")
end)

test("sound on plays it once each time, also when it was on; off and a flip to off play nothing", function()
  alt()
  M.login(root)
  M.slash("sound on")
  eq(#M.sounds, 1)
  M.slash("sound on")
  eq(#M.sounds, 2, "on again: played again to hear it")
  M.slash("sound off")
  eq(#M.sounds, 2, "played when switched off")
  M.slash("sound")
  eq(#M.sounds, 3, "flipped on")
  M.slash("sound")
  eq(#M.sounds, 3, "flipped off")
end)

test("the tooltip of a locked icon says it is locked and how to unlock", function()
  tailor(0)
  MoonclothForeverDB = { seen = true, locked = true }
  M.login(root)
  M.pass(15)
  local t = tip()
  ok(t:find("Locked: /mcf lock unlocks it", 1, true) and not t:find("Ctrl+drag", 1, true), t)
  M.slash("lock off")
  t = tip()
  ok(t:find("Ctrl+drag", 1, true) and not t:find("Locked:", 1, true), t)
end)

both("a click in the addon list brings a hidden icon back and lists the tailors", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  ctrlClick()
  eq(icon().shown, false)
  M.chat = {}
  MoonclothForever_OnCompartmentClick()
  eq(icon().shown, true, "still hidden")
  ok(M.said(ME() .. ": "), "no list")
  eq(M.errors, 0)
end)

both("show says the icon is back only when it was hidden", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("show")
  ok(not M.said("no longer hidden") and M.said(ME() .. ": "), table.concat(M.chat, "\n"))
  M.slash("hide")
  M.chat = {}
  M.slash("show")
  ok(M.said("no longer hidden"), table.concat(M.chat, "\n"))
end)

test("size and reset say how to see an icon that is not shown", function()
  alt()
  M.login(root)
  M.chat = {}
  M.slash("scale 120")
  ok(M.said("/mcf test shows the icon"), table.concat(M.chat, "\n"))
  M.chat = {}
  M.slash("reset")
  ok(M.said("/mcf test shows the icon"), table.concat(M.chat, "\n"))
  M.slash("test")
  M.chat = {}
  M.slash("scale 110")
  ok(not M.said("/mcf test shows the icon"), "hint while the icon is shown")
end)

test("several ready tailors: the label names the first name, or the full name when shared", function()
  stored("Anna Longsurnameofthefamily", 0)
  stored("Bert Other", 0)
  alt()
  M.login(root)
  M.pass(3)
  eq(icon().label.text, "Anna +1")
  stored("Anna Second", 0)
  M.pass(2)
  eq(icon().label.text, "Anna Longsurnameofthefamily +2")
end)

test("an entry under the first name alone moves only to a character that knows the recipe", function()
  stored("Tailor", M.server + 3 * DAY)
  alt()
  M.name, M.surname = "Tailor", "Other" -- same first name, no recipe
  M.login(root)
  M.pass(30)
  local old = MoonclothForeverDB.chars["Tailor-Realm"]
  ok(old and not old.gone, "taken over by a character without the recipe")
  eq(MoonclothForeverDB.chars["Tailor Other-Realm"], nil)
  M.surname = "Needle"
  tailor(3 * DAY)
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not moved")
end)

test("an entry without a realm moves once the game names a realm", function()
  stored("Tailor Needle", M.server + 3 * DAY, "")
  tailor(3 * DAY)
  M.surname = "Needle"
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor Needle-"], nil, "old entry left behind")
  local c = MoonclothForeverDB.chars["Tailor Needle-Realm"]
  ok(c and c.realm == "Realm", "not moved")
  local n = 0
  for _ in pairs(MoonclothForeverDB.chars) do n = n + 1 end
  eq(n, 1, "two entries for one tailor")
end)

both("a saved wait is never shorter than the game's", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  craft(7200.4)
  M.pass(2)
  ok(entry().readyAt >= M.server - 2 + 7200.4, "early")
end)

both("an empty answer, then no answer, then another empty one ends no wait", function()
  tailor(nil)
  M.login(root)
  M.pass(65)
  craft(4 * DAY)
  M.pass(3)
  prove(4 * DAY - 3)
  M.pass(2)
  local at = entry().readyAt
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
  M.secretCd = true
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(50)
  M.secretCd = false
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(15)
  eq(entry().readyAt, at, "wait ended")
end)

test("broken saved entries: odd flags, an empty key and chat codes in a name", function()
  MoonclothForeverDB = { seen = true, chars = {
    [""] = { readyAt = 0, name = "" },
    ["Odd-Realm"] = { readyAt = 0, name = "Odd", ignored = "no", gone = 0 },
    ["Link-Realm"] = { readyAt = 0, name = "|Hitem:1|hLink|h" },
  } }
  alt()
  M.login(root)
  M.pass(3)
  eq(MoonclothForeverDB.chars[""], nil, "empty key kept")
  eq(MoonclothForeverDB.chars["Odd-Realm"].ignored, nil)
  eq(MoonclothForeverDB.chars["Odd-Realm"].gone, nil)
  M.chat = {}
  M.slash("")
  ok(M.said("Odd: "), "odd flags hide")
  ok(M.said("||Hitem"), "chat codes printed raw")
  ok(not tip():find("|Hitem", 1, true) or tip():find("||Hitem", 1, true), "chat codes in the tooltip")
end)

test("help lists add and names both commands", function()
  alt()
  M.login(root)
  M.chat = {}
  M.slash("help")
  ok(M.said("/mcf or /mooncloth") and M.said("/mcf add"), table.concat(M.chat, "\n"))
end)

test("an old entry moves also when only the recipe list confirms the recipe", function()
  stored("Tailor", M.server + 3 * DAY)
  tailor(nil)
  M.surname, M.book, M.learnedAnywhere = "Needle", nil, true
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not moved")
end)

test("add in a fight or before the character is known says to try again", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(15)
  M.slash("forget Tailor")
  M.combat, M.book = true, nil
  M.fire("PLAYER_REGEN_DISABLED")
  M.chat = {}
  M.slash("add")
  ok(M.said("type /mcf add again") and entry().ignored, table.concat(M.chat, "\n"))
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.slash("add")
  ok(not entry().ignored, "not added after the fight")
  M.reset()
  MoonclothForeverDB = nil
  tailor(0)
  M.name = UNKNOWNOBJECT
  M.login(root)
  M.chat = {}
  M.slash("add")
  ok(M.said("type /mcf add again"), "silent before the name is known")
end)

-- test audit additions (M16, N1, N16, N17, I) -----------------------------------------------------
both("the test world is the one asked for", function()
  tailor(nil)
  M.login(root)
  M.pass(3)
  ok(entry(), "no entry under " .. KEY())
  local n = 0
  for key in pairs(MoonclothForeverDB.chars) do n = n + 1 eq(key, KEY(), "key") end
  eq(n, 1, "entries")
  eq(icon().label.text, ME())
end)

test("the addon makes no globals beyond its own and replaces none", function()
  local before = {}
  for k, v in pairs(_G) do before[k] = v end
  tailor(nil)
  stored("Other", M.server + 30)
  M.login(root)
  M.pass(40)
  for _, c in ipairs({ "", "test", "test", "scale 120", "reset", "lock", "lock", "combat", "combat", "sound",
      "sound", "hide", "show", "forget x", "forget Other", "add", "help" }) do M.slash(c) end
  tip()
  MoonclothForever_OnCompartmentClick()
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  MoonclothForever_OnCompartmentLeave()
  craft(4 * DAY)
  M.pass(3)
  -- the mock puts the game calls in place before every step; the rest is the addon's
  local allowed = { MoonclothForeverDB = 1, SLASH_MOONCLOTHFOREVER1 = 1, SLASH_MOONCLOTHFOREVER2 = 1,
    MoonclothForever_OnCompartmentClick = 1, MoonclothForever_OnCompartmentEnter = 1,
    MoonclothForever_OnCompartmentLeave = 1, SlashCmdList = 1,
    C_Spell = 1, C_SpellBook = 1, C_TradeSkillUI = 1, strcmputf8i = 1, GetSpellBaseCooldown = 1 }
  for k, v in pairs(_G) do
    ok(allowed[k] or before[k] ~= nil, "new global " .. tostring(k))
    ok(allowed[k] or before[k] == v, "global replaced: " .. tostring(k))
  end
end)

test("the version is exact and the build mark is a commit or nothing", function()
  local ns = M.login(root)
  local toc = read("MoonclothForever.toc")
  eq(toc:match("\n## Version: (%S+)"), ns.VERSION, "version")
  ok(ns.VERSION:match("^%d+%.%d+%.%d+$"), "version form " .. ns.VERSION)
  ok(ns.BUILD == nil or ns.BUILD:match("^%x+$"), "build " .. tostring(ns.BUILD))
  ok(not ns.VERSION_TEXT:find("$", 1, true) and not ns.VERSION_TEXT:find("Format", 1, true), "placeholder shown: " .. ns.VERSION_TEXT)
  local line = read("Core.lua"):match("\nns%.BUILD = (%b())")
  ok(line == '("$Format:%h$")' or (line and line:match('^%("%x+"%)$')), "build line " .. tostring(line))
  if line == '("$Format:%h$")' then -- a checkout: the zip gets the commit only through export-subst
    ok(read(".gitattributes"):find("Core.lua export-subst", 1, true), "the zip would carry no build mark")
  end
end)

test("a reset world carries nothing over from the test before", function()
  M.badPoint, M.unwrapped, M.surname, M.serverTime, M.clock = true, "x", "S", 0, 5
  M.tipColor.x, M.channels[1], M.tickEvery[1] = {}, "SFX", 9
  M.reset()
  eq(M.badPoint, nil, "badPoint") eq(M.unwrapped, nil, "unwrapped") eq(M.surname, nil, "surname")
  eq(M.serverTime, nil, "serverTime") eq(M.clock, nil, "clock")
  eq(next(M.tipColor), nil, "tipColor") eq(#M.channels, 0, "channels") eq(#M.tickEvery, 0, "tickEvery")
end)

test("the addon checks once a second", function()
  alt()
  M.login(root)
  eq(#M.tickers, 1, "tickers")
  eq(M.tickEvery[1], 1, "interval")
end)

test("the sound plays on the main channel, so muted effects do not swallow it", function()
  tailor(20)
  MoonclothForeverDB = { seen = true, sound = true }
  M.login(root)
  M.pass(30)
  eq(#M.sounds, 1)
  eq(M.channels[1], "Master", "alert")
  M.slash("sound off")
  M.slash("sound on")
  eq(M.channels[2], "Master", "switched on")
  M.slash("test")
  eq(M.channels[3], "Master", "test")
end)

test("ready names are green and waits grey, in the tooltip and the list", function()
  tailor(nil)
  stored("Other", M.server + DAY)
  M.login(root)
  tip()
  local g, w = M.tipColor["Tailor"], M.tipColor["Other"]
  ok(g[1] < 0.5 and g[2] == 1 and g[3] < 0.5, "ready not green")
  ok(w[1] == w[2] and w[2] == w[3] and w[1] < 1, "wait not grey")
  M.chat = {}
  M.slash("")
  ok(M.said("Tailor: |cff33ff33Ready|r") and M.said("Other: |cffbbbbbb1d 0h|r"), table.concat(M.chat, " / "))
end)

test("the white flash is invisible until a tailor becomes ready, and after it", function()
  tailor(30)
  MoonclothForeverDB = { seen = true }
  M.login(root)
  local flash
  for _, t in ipairs(icon().children) do
    for _, g in ipairs(t.children) do if g == icon().flashAnim then flash = t end end
  end
  ok(flash, "no flash texture")
  eq(flash.alpha, 0, "a white square over the icon")
  eq(flash.blend, "ADD", "flash blend")
  local a = icon().flashAnim.children[1]
  ok(a.from > 0 and a.to == 0 and a.duration > 0 and a.duration <= 1, "flash fades out")
  M.pass(40)
  eq(icon().flashAnim.played, 1)
  ok(icon().flashAnim.scripts.OnFinished, "no end")
  flash.alpha = 0.7
  icon().flashAnim.scripts.OnFinished(icon().flashAnim)
  eq(flash.alpha, 0, "white after the flash")
end)

test("the gold rings lie outside the icon, side by side, and pulse back and forth", function()
  tailor(nil)
  M.login(root)
  local S = 44
  local function pos(p, x, y)   -- an anchor of the icon in icon coordinates (0,0 bottom left)
    local px = p:find("LEFT") and 0 or p:find("RIGHT") and S or S / 2
    local py = p:find("TOP") and S or p:find("BOTTOM") and 0 or S / 2
    return px + x, py + y
  end
  for k = 1, 4 do
    local seen = {}
    for j = k * 4 - 3, k * 4 do
      local t = icon().glows[j]
      local xs, ys = {}, {}
      for _, a in pairs(t.points) do
        eq(a[1], icon(), "tied to the icon")
        local x, y = pos(a[2], a[3], a[4])
        xs[#xs + 1], ys[#ys + 1] = x, y
      end
      eq(#xs, 2, "two corners")
      local x1, x2 = math.min(xs[1], xs[2]), math.max(xs[1], xs[2])
      local y1, y2 = math.min(ys[1], ys[2]), math.max(ys[1], ys[2])
      ok(x2 > x1 and y2 > y1, "strip " .. j .. " has no area")
      ok(x2 <= 0 or x1 >= S or y2 <= 0 or y1 >= S, "strip " .. j .. " covers the icon")
      eq(math.max(-x1, x2 - S, -y1, y2 - S), k * 2, "strip " .. j .. " outer edge not in ring " .. k)
      eq(math.max(-x2, x1 - S, -y2, y1 - S), (k - 1) * 2, "strip " .. j .. " inner edge not in ring " .. k)
      local side = y1 >= S and "above" or y2 <= 0 and "below" or x2 <= 0 and "left" or "right"
      ok(not seen[side], "ring " .. k .. " has two strips " .. side)
      seen[side] = true
      local g = t.children[1]
      eq(g.looping, "BOUNCE", "pulse")
      local an = g.children[1]
      ok(an.to < an.from and an.to > 0 and an.duration > 0, "no pulse")
    end
  end
end)

test("the icon shows Mooncloth's own picture, above the world, kept on screen; the default place keeps at any size", function()
  tailor(nil)
  MoonclothForeverDB = { scale = 2 }
  M.login(root)
  local found
  for _, t in ipairs(icon().children) do if t.texture == 132895 then found = true end end
  ok(found, "not the item's picture")
  eq(icon().strata, "MEDIUM") eq(icon().clamped, true)
  eq(icon().point[4], -140) eq(icon().point[5], 60)
  eq(icon().scale, 2)
  C_Item.GetItemIconByID, found = function() return nil end, false
  M.login(root)
  for _, t in ipairs(icon().children) do if t.texture == "Interface\\Icons\\INV_Fabric_MoonRag_01" then found = true end end
  C_Item.GetItemIconByID = function(id) return id == 14342 and 132895 or nil end
  ok(found, "no picture without the game's answer")
end)

test("a name the game tells late moves a first-name entry without an announcement", function()
  stored("Tailor", 0)
  M.name, M.book, M.surname = UNKNOWNOBJECT, true, "Needle"
  MoonclothForeverDB.sound = true
  M.login(root)
  M.pass(3)
  eq(icon().shown, true)
  M.name = "Tailor"
  M.pass(20)
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not moved")
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  eq(MoonclothForeverDB.chars["Tailor Needle-Realm"].name, "Tailor Needle", "name")
  eq(#M.sounds + #M.chat, 0, "announced as new: " .. table.concat(M.chat, " / "))
  eq(icon().label.text, "Tailor Needle")
end)

test("a waiting entry moved to the full name is not announced when it gets ready", function()
  stored("Tailor", M.server + 3 * DAY)
  M.name, M.surname = "Tailor", "Needle"
  tailor(3 * DAY)
  MoonclothForeverDB.sound = true
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not moved")
  M.jump(3 * DAY)
  M.cd = nil
  M.pass(3)
  eq(#M.sounds, 1, "a wait that ends in play is announced once")
end)

test("a short base cooldown from the game does not cut a stored four-day wait", function()
  alt()
  M.baseCd = 2 * DAY * 1000
  stored("Tailor", M.server + 3 * DAY + 20 * 3600)
  M.login(root)
  M.pass(2)
  eq(entry("Tailor").readyAt, M.server - 2 + 3 * DAY + 20 * 3600, "wait cut")
end)

test("a wait that ends this second counts as ready", function()
  alt()
  stored("Tailor", M.server + 1)
  M.login(root)
  M.pass(1)
  eq(icon().shown, true)
end)

test("the profession window is not read in a fight", function()
  M.name = "Tailor"
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(15)
  prove(DAY - 15)
  M.combat = true
  M.fire("PLAYER_REGEN_DISABLED")
  M.open({ learned = true })
  for _ = 1, 5 do M.fire("TRADE_SKILL_LIST_UPDATE") M.pass(2) end
  M.combat = false
  M.window.cd = DAY - 40
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(3)
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + DAY - 60, "wait ended in the fight")
end)

test("forget ignores case also on a client without the letter-folding call", function()
  M.oldClient = true
  alt()
  stored("Old Timer", 0)
  M.login(root)
  M.slash("forget old timer")
  ok(MoonclothForeverDB.chars["Old Timer-Realm"].ignored, "case decided")
end)

test("a size is kept whole and said as set", function()
  tailor(nil)
  M.login(root)
  M.chat = {}
  M.slash("scale 120.4")
  eq(icon().scale, 1.2)
  ok(M.said("Icon size: 120%"), table.concat(M.chat, " / "))
  M.chat = {}
  M.slash("scale 1.257")
  eq(icon().scale, 1.26)
end)

test("hide while hidden says hidden; once nothing is ready any more it lists the tailors", function()
  tailor(nil)
  M.login(root)
  M.pass(3)
  M.slash("hide")
  M.chat = {}
  M.slash("hide")
  ok(M.said("Hidden until"), "second hide " .. table.concat(M.chat, " / "))
  craft(4 * DAY)
  M.pass(2)
  M.chat = {}
  M.slash("hide")
  ok(not M.said("Hidden until") and M.said("Tailor: "), "hide after the craft " .. table.concat(M.chat, " / "))
  eq(icon().shown, false)
end)

test("add believes the recipe list too, but not a spell book without an answer", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.slash("forget Tailor")
  M.book, M.learnedAnywhere = nil, true -- only the recipe list knows it
  M.chat = {}
  M.slash("add")
  ok(not entry().ignored and M.said("Tailor is back on the list"), table.concat(M.chat, "\n"))
  M.slash("forget Tailor")
  M.learnedAnywhere = false           -- nothing answers
  M.chat = {}
  M.slash("add")
  ok(entry().ignored and M.said("Only a character that has learned Mooncloth"), table.concat(M.chat, "\n"))
end)

test("add reads the wait and shows the icon at once", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.slash("forget Tailor")
  eq(icon().shown, false, "forgotten but shown")
  M.slash("add")
  eq(icon().shown, true, "not shown at once")
  M.slash("forget Tailor")
  entry().readyAt = 0               -- what was saved before forget is old
  tailor(2 * DAY)
  M.slash("add")
  near(entry().readyAt, M.server + 2 * DAY, 2, "wait not read at once")
  eq(icon().shown, false, "shown as ready")
end)

test("an old entry moves on a running cooldown, also when the spell book does not answer", function()
  stored("Tailor", M.server + 2 * DAY)
  M.name, M.surname, M.book = "Tailor", "Needle", nil
  M.cd = { M.uptime - 100, 2 * DAY }
  M.login(root)
  M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"], "not moved")
end)

test("an old entry moves when the own Tailoring window shows the recipe, and is kept once", function()
  stored("Tailor", M.server + DAY)
  M.name, M.surname, M.book = "Tailor", "Needle", false
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor-Realm"], "moved without the recipe")
  M.open({ learned = true })
  M.pass(3)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  local c = MoonclothForeverDB.chars["Tailor Needle-Realm"]
  ok(c and c.readyAt > M.server + DAY - 60, "wait lost on the move")
end)

test("an old entry moves when the character makes Mooncloth", function()
  stored("Tailor", 0)
  M.name, M.surname, M.book = "Tailor", "Needle", nil
  M.login(root)
  M.pass(3)
  craft(nil)
  M.pass(20)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  local n = 0
  for _ in pairs(MoonclothForeverDB.chars) do n = n + 1 end
  eq(n, 1, "entries")
end)

test("a moved entry is listed under the full name at once; an entry under the full name is not overwritten", function()
  stored("Tailor", M.server + DAY)
  M.name, M.surname, M.book = "Tailor", "Needle", true
  M.login(root)
  M.chat = {}
  M.slash("")
  ok(M.said("Tailor Needle: "), table.concat(M.chat, "\n"))
  eq(MoonclothForeverDB.chars["Tailor Needle-Realm"].name, "Tailor Needle")
  M.reset()
  stored("Tailor", 0)
  stored("Tailor Needle", M.server + DAY)
  M.name, M.surname, M.book = "Tailor", "Needle", true
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor Needle-Realm"].readyAt > M.server, "the own wait was overwritten")
end)

test("the label counts a first name also when the other tailor has no surname", function()
  stored("Anna Long", 0)
  stored("Anna", 0, "Far")
  alt()
  M.login(root)
  M.pass(3)
  eq(icon().label.text, "Anna Long +1")
end)

test("the addon-list tooltip shows the tailors without the icon's hints", function()
  tailor(nil)
  M.login(root)
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  local t = table.concat(M.tooltip, "\n")
  ok(t:find("Tailor | Ready", 1, true), t)
  ok(not t:find("Ctrl+drag", 1, true) and not t:find("Ctrl+right-click", 1, true) and not t:find("Click: list", 1, true), t)
  MoonclothForever_OnCompartmentLeave()
  eq(M.tipOwner, nil, "tooltip left open")
end)

test("a broken spell-book mark does not hide a tailor; chat codes stay off the label", function()
  MoonclothForeverDB = { seen = true, chars = {
    ["Tailor-Realm"] = { readyAt = 0, name = "Tailor", realm = "Realm", book = "no" },
    ["A-Realm"] = { readyAt = 0, name = "|Hitem:1|hA|h" },
  } }
  M.name, M.book = "Tailor", false
  M.login(root)
  M.pass(40)
  ok(not entry().gone, "hidden on a broken mark")
  alt()
  M.login(root)
  M.pass(2)
  ok(icon().label.text:find("||Hitem", 1, true), "label " .. tostring(icon().label.text))
end)

test("a hidden tailor comes back on a running cooldown when the spell book does not answer", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.book = false
  M.fire("SPELLS_CHANGED")
  M.pass(25)
  ok(entry().gone, "not hidden")
  M.book = nil
  M.cd = { M.uptime, 4 * DAY }
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  ok(not entry().gone, "not back")
  ok(entry().readyAt > M.server + 3 * DAY, "wait")
end)

test("add after a fight moves a forgotten old entry instead of making a second one", function()
  stored("Tailor", M.server + DAY)
  MoonclothForeverDB.chars["Tailor-Realm"].ignored = true
  M.name, M.surname, M.book, M.combat = "Tailor", "Needle", true, true
  M.login(root)
  M.slash("add")
  ok(MoonclothForeverDB.chars["Tailor-Realm"].ignored, "added in a fight")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.cd = { M.uptime - 3 * DAY, 4 * DAY }
  M.slash("add")
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "old entry left behind")
  local c = MoonclothForeverDB.chars["Tailor Needle-Realm"]
  ok(c and not c.ignored and c.readyAt > M.server, "not moved with its wait")
end)

test("an old entry stays when the spell book says no, and the tailor is not listed twice", function()
  stored("Tailor", M.server + DAY)
  M.name, M.surname, M.book, M.learnedAnywhere = "Tailor", "Other", false, true
  M.login(root)
  M.pass(15)
  ok(MoonclothForeverDB.chars["Tailor-Realm"], "taken over against the spell book")
  eq(MoonclothForeverDB.chars["Tailor Other-Realm"], nil, "listed twice")
end)

test("forget prints a saved name with chat codes as plain text", function()
  MoonclothForeverDB = { seen = true, chars = { ["L-Realm"] = { readyAt = 0, name = "|Hitem:1|hLink|h" } } }
  alt()
  M.login(root)
  M.chat = {}
  M.slash("forget L-Realm")
  ok(M.said("no longer tracked") and not M.said(": |Hitem"), table.concat(M.chat, "\n"))
end)

test("an entry with an empty name is shown by its key, never as a nameless row", function()
  MoonclothForeverDB = { seen = true, chars = { ["X-Realm"] = { readyAt = 0, name = "" }, ["-Realm"] = { readyAt = 0 } } }
  alt()
  M.login(root)
  M.pass(2)
  M.chat = {}
  M.slash("")
  for _, line in ipairs(M.chat) do ok(not line:find("^  : "), "nameless row: " .. line) end
  ok(not icon().label.text:find("^ "), "label " .. icon().label.text)
end)

test("add on a character whose spell book says no takes over nothing", function()
  stored("Tailor", M.server + DAY)
  M.name, M.surname, M.book, M.learnedAnywhere = "Tailor", "Alt", false, true
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("add")
  ok(M.said("Only a character that has learned Mooncloth"), table.concat(M.chat, "\n"))
  ok(MoonclothForeverDB.chars["Tailor-Realm"] and not MoonclothForeverDB.chars["Tailor Alt-Realm"], "taken over")
end)

test("only Ctrl with the right button hides, only Ctrl with a drag moves", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  M.chat = {}
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, true, "hidden by a plain right-click")
  ok(M.said("Hold Ctrl and right-click"), table.concat(M.chat, "\n"))
  icon().scripts.OnDragStart(icon())
  ok(not icon().moving, "moved by a plain drag")
  icon().scripts.OnDragStop(icon())
  ctrlDrag()
  ok(icon().moving, "not moved with Ctrl")
  icon().scripts.OnDragStop(icon())
  ctrlClick()
  eq(icon().shown, false, "not hidden with Ctrl")
  ok(tip and true)
end)

test("the tooltip and the test text name the Ctrl key", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  local t = tip()
  ok(t:find("Ctrl+right-click", 1, true) and t:find("Ctrl+drag", 1, true), t)
  M.chat = {}
  M.slash("test")
  ok(M.said("Hold Ctrl and drag"), table.concat(M.chat, "\n"))
end)

-- I: every chat text in every language, without errors or broken placeholders
test("every command says its own text in every language, with nothing left unformatted", function()
  for _, loc in ipairs({ "enUS", "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    M.reset()
    MoonclothForeverDB = nil
    M.locale = loc
    alt()
    local ns = M.login(root)
    local L = ns.LOCALES[loc] or ns.LOCALES.enUS
    local bad = L.failed:match("^(.-)%%s") or L.failed
    local function says(cmd, ...)
      M.chat = {}
      if cmd then M.slash(cmd) end
      for i = 1, select("#", ...) do
        local want = (select(i, ...))
        ok(M.said(want), loc .. " /mcf " .. tostring(cmd) .. ": wanted '" .. want .. "', got: " .. table.concat(M.chat, " / "))
      end
      for _, line in ipairs(M.chat) do
        ok(not line:find("%%[%-%d%.]*[sdif]"), loc .. ": unformatted " .. line)
        ok(not line:find(bad, 1, true), loc .. ": error " .. line)
        ok(not line:find("nil", 1, true), loc .. ": nil in " .. line)
      end
    end
    ok(M.said(L.welcome), loc .. " welcome")
    says("", L.tipNone)
    says("add", L.addNone)
    says("scale 120", string.format(L.scaleSet, 120), L.seeTest)
    says("scale", string.format(L.scaleSet, 120), L.scaleUse)
    says("scale abc", L.scaleUse)
    says("reset", L.resetDone, L.seeTest)
    says("test", L.testOn)
    says("test", L.testOff)
    says("lock on", L.lockOn)
    says("test", L.testLocked)
    says("hide", L.testLocked)
    says("test", L.testOff)
    says("lock off", L.lockOff)
    says("lock maybe", L.helpLock)
    says("combat off", L.combatOff)
    says("combat on", L.combatOn)
    says("combat maybe", L.helpCombat)
    says("sound on", L.soundOn)
    says("sound off", L.soundOff)
    says("sound maybe", L.helpSound)
    local help = {}
    for _, k in ipairs(ns.HELP) do help[#help + 1] = L[k] end
    says("help", unpack(help))
    ok(M.chat[1]:find("Mooncloth Forever", 1, true) and M.chat[1]:find(L.helpHead, 1, true), loc .. " help head")
    -- a tailor: list, ready, hide, show, forget, add, gone
    stored("Second", M.server + 30)
    stored("Twin", M.server + DAY, "Far")
    stored("Twin", M.server + DAY, "Elsewhere")
    tailor(nil)
    M.login(root)
    M.pass(15)
    says(nil)
    M.pass(20)
    says(nil)
    M.chat = {}
    M.pass(1)
    M.chat = {}
    craft(4 * DAY) -- nothing to say
    says(nil)
    M.jump(4 * DAY)
    M.cd = nil
    M.pass(3)
    local readyLine = string.format(L.nowReady, "Tailor")
    ok(M.said(readyLine), loc .. " ready: " .. table.concat(M.chat, " / "))
    says("", L.listHead, "Tailor: |cff33ff33" .. L.ready, "Second: |cff33ff33" .. L.ready)
    says("hide", L.hidden)
    says("", L.listHidden)
    says("show", L.shown)
    says("show", L.listHead)
    says("add", string.format(L.addAlready, "Tailor"))
    says("forget", L.helpForget, L.listHead)
    says("forget Nobody", string.format(L.forgetNone, "Nobody"))
    says("forget Twin", string.format(L.forgetMany, "Twin"))
    says("forget Twin-Elsewhere", string.format(L.forgotMe, "Twin"))
    says("forget Twin", string.format(L.forgotMe, "Twin"))
    says("forget Second", string.format(L.forgotMe, "Second"))
    says("forget Tailor", string.format(L.forgotMe, "Tailor"))
    says("", L.tipEmpty)
    says("add", string.format(L.added, "Tailor"))
    local t = tip()
    for _, k in ipairs({ "tipClick", "tipDrag", "tipHide", "tipForget" }) do ok(t:find(L[k], 1, true), loc .. " tooltip " .. k) end
    MoonclothForever_OnCompartmentEnter(nil, UIParent)
    ok(table.concat(M.tooltip, "\n"):find(L.cmpClick .. " | " .. L.cmpList, 1, true), loc .. " compartment")
    local c = M.tipLeft["Mooncloth Forever"]
    ok(c and math.abs(c[1] - 0xe6 / 255) < 1e-6 and math.abs(c[2] - 0xcc / 255) < 1e-6 and math.abs(c[3] - 0x80 / 255) < 1e-6,
      loc .. " tooltip title in the addon's gold")
    M.book = false
    M.fire("SPELLS_CHANGED")
    M.chat = {}
    M.pass(25)
    ok(M.said(string.format(L.gone, "Tailor")), loc .. " gone: " .. table.concat(M.chat, " / "))
    eq(M.errors, 0, loc .. " errors")
  end
end)

test("the release zip holds only the addon's own files", function()
  local p = io.popen("cd '" .. root .. "' && git archive --format=tar HEAD 2>/dev/null | tar -t 2>/dev/null")
  local list = p and p:read("*a") or ""
  if p then p:close() end
  if list == "" then return end -- no git here: nothing to check
  local want = { "CHANGELOG.md", "Core.lua", "LICENSE", "Locale.lua", "MoonclothForever.toc", "README.md", "icon.tga" }
  local got = {}
  for f in list:gmatch("[^\n]+") do if not f:match("/$") then got[#got + 1] = f end end
  table.sort(got)
  eq(table.concat(got, " "), table.concat(want, " "), "zip contents")
end)

test("two Forever tailors with one first name: the older entry of one never gives its wait to the other", function()
  W.realm, M.realm = "", ""
  stored("Tailor", M.server + 3 * DAY, "")        -- left by an early version of Tailor Needle
  stored("Tailor Needle", M.server + 3 * DAY, "")
  stored("Tailor Lumen", 0, "")
  tailor(nil)                                      -- Lumen logs in, really ready
  M.surname = "Lumen"
  M.login(root)
  M.pass(15)
  W.realm = "Realm"
  ok(MoonclothForeverDB.chars["Tailor Lumen-"].readyAt <= M.server, "Lumen took a wait not its own")
  eq(icon().shown, true, "ready Lumen")
  ok(MoonclothForeverDB.chars["Tailor-"], "the older entry of a namesake removed")
end)

test("two Forever tailors with one first name: one without an entry of its own does not take the older one", function()
  W.realm, M.realm = "", ""
  stored("Tailor", M.server + 3 * DAY, "")        -- Tailor Needle's, from an early version
  stored("Tailor Needle", M.server + 3 * DAY, "")
  tailor(nil)                                      -- Tailor Lumen, new to the addon, ready
  M.surname = "Lumen"
  M.login(root)
  M.pass(15)
  W.realm = "Realm"
  local own = MoonclothForeverDB.chars["Tailor Lumen-"]
  ok(not own or own.readyAt <= M.server, "Lumen took a wait not its own")
  ok(MoonclothForeverDB.chars["Tailor-"], "the older entry of a namesake moved")
end)

test("two Forever tailors with one first name: a namesake saved without its realm still counts", function()
  W.realm = "" M.realm = ""
  stored("Tailor", M.server + 3 * DAY, "")
  stored("Tailor Needle", M.server + 3 * DAY, "")
  MoonclothForeverDB.chars["Tailor Needle-"].realm = nil
  stored("Tailor Lumen", 0, "")
  tailor(nil) M.surname = "Lumen"
  M.login(root) M.pass(15)
  W.realm = "Realm"
  ok(icon().shown, "ready Lumen not shown")
end)
test("a forgotten namesake does not keep an older entry of this tailor listed as ready by itself", function()
  W.realm = "" M.realm = ""
  stored("Tailor", M.server - 10, "")
  stored("Tailor Needle", M.server + DAY, "")
  stored("Tailor Other", 0, "") MoonclothForeverDB.chars["Tailor Other-"].ignored = true
  tailor(DAY) M.surname = "Needle"
  M.login(root) M.pass(15)
  W.realm = "Realm"
  eq(MoonclothForeverDB.chars["Tailor-"], nil, "leftover kept; icon shown=" .. tostring(icon().shown))
end)
test("a longer first name that starts the same is no namesake: the older entry is folded in", function()
  W.realm = "" M.realm = ""
  stored("Tailor", M.server - 10, "")
  stored("Tailor Needle", M.server + DAY, "")
  stored("Tailorson Lumen", 0, "")
  tailor(DAY) M.surname = "Needle"
  M.login(root) M.pass(15)
  W.realm = "Realm"
  eq(MoonclothForeverDB.chars["Tailor-"], nil, "leftover kept")
end)

test("the older entry of a forgotten namesake does not give its wait to a ready tailor", function()
  W.realm = "" M.realm = ""
  stored("Tailor", M.server + 3 * DAY, "")
  stored("Tailor Needle", M.server + 3 * DAY, "") MoonclothForeverDB.chars["Tailor Needle-"].ignored = true
  stored("Tailor Lumen", 0, "")
  tailor(nil) M.surname = "Lumen"
  M.login(root) M.pass(15)
  W.realm = "Realm"
  ok(icon().shown, "ready Lumen not shown")
end)
test("a namesake on another realm does not keep the older entry from being folded in", function()
  stored("Tailor", M.server - 10)
  stored("Tailor Needle", M.server + DAY)
  stored("Tailor Lumen", 0, "FarRealm")
  tailor(DAY) M.surname = "Needle"
  M.login(root) M.pass(15)
  eq(MoonclothForeverDB.chars["Tailor-Realm"], nil, "leftover kept")
end)
test("a namesake saved without name and realm still counts", function()
  W.realm = "" M.realm = ""
  stored("Tailor", M.server + 3 * DAY, "")
  stored("Tailor Needle", M.server + 3 * DAY, "")
  MoonclothForeverDB.chars["Tailor Needle-"].name = nil
  MoonclothForeverDB.chars["Tailor Needle-"].realm = nil
  stored("Tailor Lumen", 0, "")
  tailor(nil) M.surname = "Lumen"
  M.login(root) M.pass(15)
  W.realm = "Realm"
  ok(icon().shown, "ready Lumen not shown")
end)

-- a stricter look at what the addon asks of the game --------------------------------------------
test("an unreadable cooldown in the window alone ends no wait", function()
  tailor(nil)
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(15)
  prove(DAY - 15)
  M.windowFails = true
  M.open({ learned = true })
  M.pass(130)
  eq(icon().shown, false)
end)

test("a failed question about a linked window does not make the own window somebody else's", function()
  M.name, M.book, M.foreignFails = "Tailor", nil, true
  M.login(root)
  M.pass(15)
  M.open({ learned = true, cd = DAY })
  M.pass(3)
  ok(entry(), "own window left out")
end)

test("an NPC's or a guild member's window lists nobody", function()
  alt()
  M.login(root)
  M.pass(15)
  M.npc = true
  M.open({ learned = true })
  M.pass(3)
  ok(not entry("Alt"), "npc")
  M.npc, M.member = false, true
  M.open({ learned = true })
  M.pass(3)
  ok(not entry("Alt"), "guild member")
end)

test("the icon can be seen, clicked and dragged, and its name hangs under it", function()
  tailor(nil)
  M.login(root)
  local f = icon()
  eq(f.size and f.size[1], 44) eq(f.size[2], 44)
  ok(f.mouse == true, "mouse") ok(f.movable == true, "movable") eq(f.drag, "LeftButton")
  local picture
  for _, t in ipairs(f.children) do if t.texture == 132895 then picture = t end end
  ok(picture and picture.fills, "the picture has no size")
  local p = f.label.points and f.label.points.TOP
  ok(p and p[1] == f and p[2] == "BOTTOM" and p[3] == 0 and p[4] == -4, "label place")
  M.tipShown = nil
  tip()
  ok(M.tipShown, "tooltip not shown")
  M.tipShown = nil
  MoonclothForever_OnCompartmentEnter("MoonclothForever", {})
  ok(M.tipShown, "tooltip of the addon list not shown")
end)

test("another tooltip is neither redrawn nor closed", function()
  tailor(nil)
  stored("Bob", M.server + 7230)
  M.login(root)
  M.pass(15)
  tip()
  local theirs = {}
  M.tipOwner, M.tooltip, M.cleared = theirs, { "theirs" }, 0
  M.pass(65)
  eq(M.cleared, 0, "redrawn") eq(M.tooltip[1], "theirs")
  ctrlClick()
  eq(icon().shown, false)
  eq(M.tipOwner, theirs, "closed")
end)

test("with nothing going on the cooldown is not asked for again", function()
  tailor(DAY)
  M.login(root)
  M.pass(30)
  M.asked = nil
  M.pass(20)
  eq(M.asked, nil)
end)

test("a cut wait does not show as ready, and a longer cooldown of the game is kept", function()
  alt()
  stored("Tailor", M.server + 4 * DAY)
  M.serverTime, M.clock = false, M.server - 30 * DAY
  M.login(root)
  M.pass(2)
  eq(icon().shown, false, "cut wait")
  M.reset()
  MoonclothForeverDB = nil
  tailor(nil)
  M.baseCd = 10 * DAY * 1000
  M.login(root)
  craft(nil)
  M.pass(5)
  near(entry().readyAt, M.server + 10 * DAY, 10)
end)

-- 1.0.7: what an audit of the whole addon found ------------------------------------------------
both("an icon another addon hid and showed again comes back after the next fight", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  icon():Hide()
  M.pass(3)
  eq(icon().shown, false, "left hidden while the other addon hides it")
  icon():Show()
  M.pass(3)
  M.combat = true
  M.fire("PLAYER_REGEN_DISABLED")
  M.pass(5)
  eq(icon().shown, false, "fight")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(3)
  eq(icon().shown, true, "after the fight")
end)

both("/mcf forget and /mcf add read a wait again that the game no longer names", function()
  tailor(nil)
  stored(ME(), M.server + 3 * DAY)
  M.login(root)
  M.pass(30)
  eq(icon().shown, false, "a stored wait is not dropped by itself")
  M.slash("forget " .. ME())
  M.slash("add")
  eq(icon().shown, true)
  eq(entry().readyAt, 0)
  M.pass(130)
  eq(icon().shown, true)
end)

both("/mcf add right after login asks to try again: the game may name no wait yet", function()
  tailor(nil)
  stored(ME(), M.server + 3 * DAY)
  M.login(root)
  M.pass(3)
  M.slash("forget " .. ME())
  M.chat = {}
  M.slash("add")
  ok(M.said("in a moment"), table.concat(M.chat, " / "))
  ok(entry().ignored and entry().readyAt > M.server + 2 * DAY)
  M.pass(10)
  M.slash("add")
  eq(icon().shown, true)
  M.reset()
  MoonclothForeverDB = nil
  tailor(nil)
  MoonclothForeverDB = nil
  M.login(root)
  M.pass(3)
  M.slash("add")
  eq(entry(), nil, "a new tailor called ready too early")
  M.cd = { M.uptime, 1.5 }
  M.slash("add")
  eq(entry(), nil, "called ready while another spell's short cooldown hid the answer")
end)

both("a short cooldown at the first reading does not leave a new tailor out", function()
  tailor(nil)
  MoonclothForeverDB = nil
  M.login(root)
  M.pass(10)
  M.cd = { M.uptime, 6 }          -- another spell's short cooldown hides the recipe's own
  M.pass(6)
  M.cd = nil                      -- it ends without an event
  M.pass(3)
  ok(entry(), "never listed")
end)

both("/mcf add keeps a wait the game still names or does not answer for", function()
  tailor(2 * DAY)
  M.login(root)
  M.pass(30)
  M.slash("forget " .. ME())
  M.slash("add")
  near(entry().readyAt, M.server + 2 * DAY - 30, 5)
  M.slash("forget " .. ME())
  M.secretCd = true
  M.chat = {}
  M.slash("add")
  ok(M.said("in a moment") and entry().ignored, "taken without an answer")
  near(entry().readyAt, M.server + 2 * DAY - 30, 5)
  M.secretCd = false
  M.slash("add")
  ok(not entry().ignored)
end)

both("a tailor seen for the first time is not called ready before the game has had time to answer", function()
  tailor(nil)
  MoonclothForeverDB = nil
  M.login(root)
  M.pass(6)
  eq(entry(), nil, "written down as ready")
  eq(icon().shown, false)
  tailor(2 * DAY)                 -- the game names the wait late, without an event
  M.pass(10)
  eq(icon().shown, false)
  near(entry().readyAt, M.server + 2 * DAY, 15)
end)

both("a new tailor that is ready shows some seconds after its first login", function()
  tailor(nil)
  MoonclothForeverDB = nil
  M.login(root)
  M.pass(14)
  eq(icon().shown, true)
  ok(not M.said("Mooncloth is ready: "), "announced")
end)

both("a new tailor known only by its open window is listed too, also when opened right after login", function()
  M.name, M.book = "Tailor", false
  MoonclothForeverDB = nil
  M.login(root)
  M.open({ learned = true })
  M.pass(3)
  eq(entry(), nil, "believed at once")
  M.pass(12)
  ok(entry(), "never listed")
end)

both("the own open window is believed over a spell book that says no", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.book = false
  M.open({ learned = true })
  M.fire("SPELLS_CHANGED")
  M.pass(100)
  ok(not entry().gone, "hidden")
  ok(not M.said("no longer knows"), table.concat(M.chat, " / "))
  M.close()
  M.fire("SPELLS_CHANGED")
  M.pass(100)
  ok(not entry().gone, "hidden after the window closed")
  eq(icon().shown, true)
end)

both("/mcf add takes a tailor whose own open window shows the recipe", function()
  M.name, M.book = "Tailor", false
  M.login(root)
  M.pass(15)
  M.open({ learned = true })
  M.pass(3)
  M.slash("forget " .. ME())
  M.slash("add")
  ok(entry() and not entry().ignored, table.concat(M.chat, " / "))
  M.slash("forget " .. ME())
  M.close()
  M.chat = {}
  M.slash("add")
  ok(M.said("Only a character that has learned"), "taken without the window")
  M.open({ learned = true, linked = true })
  M.slash("add")
  ok(entry().ignored, "taken from a linked window")
  M.open({ learned = true, profession = 333 })
  M.slash("add")
  ok(entry().ignored, "taken from another profession's window")
end)

both("the flash plays on an icon that is already shown", function()
  tailor(30)
  M.login(root)
  M.pass(15)
  eq(icon().shown, false)
  M.pass(25)
  eq(icon().shown, true)
  ok((icon().flashAnim.played or 0) == 1, "no flash")
  ok(not icon().flashAnim.playedHidden, "played while the icon was hidden")
end)

test("/mcf test takes on and off", function()
  tailor(DAY)
  M.login(root)
  M.slash("test off")
  eq(icon().shown, false) ok(M.said("Test"), "answered")
  M.slash("test on")
  eq(icon().shown, true)
  M.slash("test ON")
  eq(icon().shown, true)
  M.slash("test off")
  eq(icon().shown, false)
  M.slash("test")
  eq(icon().shown, true)
  M.slash("test")
  eq(icon().shown, false)
end)

test("/mcf test off without a test leaves an icon hidden that another addon hid", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  icon():Hide()
  M.pass(2)
  M.slash("test off")
  M.pass(2)
  eq(icon().shown, false)
  M.slash("test on")
  icon():Hide()
  M.pass(2)
  M.slash("test on")
  eq(icon().shown, true, "test on during a test says it is shown")
end)

both("/mcf add on a new tailor asks to try again while the game gives no answer", function()
  tailor(nil)
  MoonclothForeverDB = nil
  M.secretCd = true
  M.login(root)
  M.pass(20)
  M.chat = {}
  M.slash("add")
  eq(entry(), nil)
  ok(M.said("in a moment"), table.concat(M.chat, " / "))
  M.secretCd = false
  M.pass(2)
  ok(entry(), "listed by itself once the game answers")
end)

both("/mcf add takes the wait the open window names when the spell names none", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.open({ learned = true, cd = 3 * DAY })
  M.pass(2)
  M.slash("forget " .. ME())
  M.slash("add")
  M.pass(2)
  eq(icon().shown, false)
  near(entry().readyAt, M.server + 3 * DAY, 5)
  M.close()
  M.slash("forget " .. ME())
  M.slash("add")
  M.pass(2)
  eq(icon().shown, false, "lost once the window was closed")
end)

both("a spell book proved wrong by the own window is not asked about each second", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.book = false
  M.open({ learned = true })
  M.fire("SPELLS_CHANGED")
  M.pass(30)
  M.close()
  M.asked = nil
  M.pass(20)
  eq(M.asked, nil)
end)

test("the name under the icon stays on the screen too", function()
  M.name, M.surname, M.book = "Bartholomew", "Winterbottom-Longname", true
  M.login(root)
  M.pass(15)
  local i = icon().insets
  ok(i, "no room kept for the name")
  local over = (44 * 4 - 44) / 2 -- the name is cut at four icon widths
  near(i[1], -over, 1) near(i[2], over, 1) eq(i[3], 0)
  ok(i[4] <= -16, "room below")
  M.reset()
  MoonclothForeverDB = nil
  M.name, M.book = "Al", true
  M.login(root)
  M.pass(15)
  i = icon().insets
  eq(i[1], 0) eq(i[2], 0)
end)

-- the Forever world: no realm name, a surname (N1) ------------------------------------------------
W.realm, W.surname = "", "Needle"
for _, t in ipairs(FOREVER) do test("[Forever] " .. t[1], t[2]) end
W.realm, W.surname = "Realm", nil

io.write(passed + failed, " tests, ", failed, " failed\n")
os.exit(failed == 0 and 0 or 1)
