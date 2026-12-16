-- lua5.1 tests/run.lua   (from the repository root; must end with "0 failed")
local root = arg and arg[0] and arg[0]:match("^(.*)/tests/run%.lua$") or "."
package.path = root .. "/tests/?.lua;" .. package.path
local M = require("mock_wow")

local passed, failed = 0, 0
local function test(name, f)
  M.reset()
  MoonclothForeverDB = nil
  local ok, err = pcall(f)
  -- an error the addon catches and tells in chat fails every test that does not expect one
  if ok and M.errors > 0 and not (name:find("error") or name:find("without its light") or name:find("without an icon")) then
    ok, err = false, M.errors .. " error(s) told in chat"
  end
  if ok then passed = passed + 1 else
    failed = failed + 1
    io.write("FAIL  ", name, "\n      ", tostring(err), "\n")
  end
end
local function eq(a, b, what)
  if a ~= b then error((what or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end
local function ok(v, what) if not v then error(what or "not true", 2) end end
local function near(a, b, tol, what)
  if math.abs(a - b) > tol then error((what or "value") .. ": expected about " .. b .. ", got " .. a, 2) end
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
local function tailor(left)   -- a tailor whose Mooncloth has `left` seconds of cooldown
  M.name, M.book = "Tailor", true
  M.cd = left and { M.uptime - (4 * DAY - left), 4 * DAY } or nil
end
local function alt() M.name, M.book, M.cd = "Alt", false, nil end
local function craft(cd)      -- the character makes Mooncloth; the game starts `cd` seconds or says nothing
  M.cd = cd and { M.uptime, cd } or nil
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
end
local function icon() return M.ns.icon end
local function entry(name) return MoonclothForeverDB.chars[(name or "Tailor") .. "-Realm"] end
local function stored(name, at, realm)
  MoonclothForeverDB = MoonclothForeverDB or {}
  MoonclothForeverDB.seen = true
  MoonclothForeverDB.chars = MoonclothForeverDB.chars or {}
  MoonclothForeverDB.chars[name .. "-" .. (realm or "Realm")] = { readyAt = at, name = name, realm = realm or "Realm" }
end
local function prove(left)    -- the own Tailoring window names the wait once, then closes
  M.open({ learned = true, cd = left })
  M.pass(2)
  M.close()
end
local function tip() icon().scripts.OnEnter(icon()) return table.concat(M.tooltip, "\n") end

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
  ok(toc:find("## Interface: 16001", 1, true), "interface")
  ok(toc:find("## SavedVariables: MoonclothForeverDB", 1, true), "saved variables")
  ok(toc:sub(1, 3) ~= "\239\187\191" and not toc:find("\r"), "plain UTF-8 with Unix line ends")
  for file in toc:gmatch("\n([%w]+%.lua)") do read(file) end
  ok(toc:find("## Notes: ", 1, true), "Notes")
  for _, loc in ipairs(LOCALES) do ok(toc:find("## Notes-" .. loc .. ": ", 1, true), "Notes-" .. loc) end
  ok(read("CHANGELOG.md"):find("**Mooncloth Forever " .. ns.VERSION .. "**", 1, true), "changelog heading")
  for f in toc:gmatch("AddonCompartmentFunc%w*: (%S+)") do ok(type(_G[f]) == "function", f) end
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
test("a tailor on cooldown is tracked and the icon stays dark", function()
  tailor(3 * DAY)
  M.login(root)
  ok(entry(), "not tracked")
  near(entry().readyAt, M.server + 3 * DAY, 1)
  eq(icon().shown, false, "icon")
  eq(M.asked, 18560, "spell asked")
end)

test("the icon lights up when the cooldown ends, with the tailor's name", function()
  tailor(100)
  MoonclothForeverDB = { seen = true }
  M.login(root)
  M.pass(98)
  eq(icon().shown, false, "too early")
  M.pass(3)
  eq(icon().shown, true, "icon")
  eq(icon().label.text, "Tailor")
  ok(M.said("Mooncloth is ready: Tailor"), "chat line")
  eq(#M.sounds, 0, "sound is off by default")
  M.pass(30)
  eq(#M.chat, 1, "said once")
end)

test("a ready tailor lights the icon at login without a chat line or sound", function()
  tailor(nil)
  MoonclothForeverDB = { sound = true, seen = true }
  M.login(root)
  eq(icon().shown, true)
  M.pass(20)
  eq(#M.chat, 0, "chat")
  eq(#M.sounds, 0, "sound")
end)

test("a tailor the game reports a moment after login is not announced either", function()
  M.name = "Tailor"
  MoonclothForeverDB = { sound = true, seen = true }
  M.login(root)
  M.pass(3)
  ok(not entry(), "known too early")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(2)
  eq(icon().shown, true)
  eq(#M.chat + #M.sounds, 0, "announced")
end)

test("the sound plays once when a tailor becomes ready, and it is not the ready check", function()
  tailor(50)
  stored("Second", M.server + 51) -- the tailor's wait is saved a second late, never early
  MoonclothForeverDB.sound = true
  M.login(root)
  M.pass(120)
  eq(#M.sounds, 1, "one sound for two tailors")
  ok(M.sounds[1] ~= SOUNDKIT.READY_CHECK, "ready check sound")
  ok(M.said("Mooncloth is ready: Tailor, Second"), table.concat(M.chat, "\n"))
  eq(icon().flashAnim.played, 1, "flash")
end)

test("a tailor that becomes ready in a fight is announced after it", function()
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

test("an alt sees the tailor's icon, also after days and a computer restart", function()
  tailor(2 * DAY)
  M.login(root)
  alt()
  M.server, M.uptime = M.server + DAY, 60     -- next day, computer restarted
  M.login(root)
  eq(icon().shown, false, "one day left")
  ok(not entry("Alt"), "the alt is no tailor")
  M.jump(DAY + 5)
  eq(icon().shown, true)
  eq(icon().label.text, "Tailor")
end)

test("a character without the recipe is never tracked", function()
  alt()
  M.login(root)
  M.pass(30)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  ok(not next(MoonclothForeverDB.chars), "tracked")
  eq(icon().shown, false)
end)

test("a short cooldown under the recipe's number does not make a tailor", function()
  alt()
  M.cd = { M.uptime, 30 }
  M.login(root)
  M.pass(40)
  ok(not next(MoonclothForeverDB.chars), "tracked")
  tailor(nil)
  M.login(root)
  M.cd = { M.uptime, 1.5 }      -- the global cooldown
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().readyAt, 0)
end)

test("making Mooncloth turns the icon off and starts the wait", function()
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

test("a game that never reports the cooldown: the craft starts the wait and relogs keep it", function()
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

test("a stored wait ends early only when the game named it in this session and then drops it", function()
  tailor(DAY)
  M.login(root)
  M.pass(15)
  M.cd = nil            -- the cooldown was reset while playing
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
  ok(entry().readyAt > 0, "empty answers in a row are not enough")
  M.pass(8)
  eq(entry().readyAt, 0)
  eq(icon().shown, true)
end)

test("a cooldown that drops out for a moment and comes back ends nothing", function()
  tailor(DAY)
  M.login(root)
  M.pass(15)
  local saved = M.cd
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  M.cd = saved
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(20)
  ok(entry().readyAt > M.server, "wait lost")
  M.cd = nil
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  ok(entry().readyAt > M.server, "the earlier gap counted")
  eq(icon().shown, false)
  eq(#M.sounds, 0)
end)

test("no answer after login never ends a stored wait, however long it lasts", function()
  tailor(nil)            -- the game has no cooldown data
  stored("Tailor", M.server + 2 * DAY)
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

test("right after a craft a missing cooldown is not believed, even if it was named before", function()
  tailor(DAY)
  M.login(root)
  M.pass(15)
  M.jump(DAY)
  eq(icon().shown, true)
  craft(nil)
  M.pass(30)
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + 3 * DAY)
end)

test("the last seconds of a cooldown do not make the icon come and go", function()
  tailor(9)
  stored("Tailor", M.server + 8)     -- another reading was a second short
  MoonclothForeverDB.sound = true
  M.login(root)
  for _ = 1, 20 do
    M.fire("SPELL_UPDATE_COOLDOWN")
    M.pass(1)
  end
  eq(#M.sounds, 1, "announced more than once")
  eq(icon().shown, true)
end)

test("a tailor counted as ready is not set back by a cooldown of a few seconds", function()
  tailor(3)
  stored("Tailor", M.server - 1)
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
  M.pass(10)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(5)
  eq(icon().shown, false, "an unreadable cooldown was taken for none")
  near(entry().readyAt, M.server + DAY, 40)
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

-- a tailor that stops being one ----------------------------------------------------------------
test("a character that gave up Tailoring leaves the list with a chat line and can come back", function()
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
  ok(M.said("Tailor no longer knows Mooncloth"), "chat line")
  eq(icon().shown, false)
  M.chat = {}
  M.slash("")
  ok(not M.said("Tailor: "), "still in the list")
  M.fire("SPELLS_CHANGED")
  M.pass(5)
  eq(#M.chat, 1, "said again")
  M.book = true
  M.fire("SPELLS_CHANGED")
  M.pass(3)
  ok(not entry().gone, "not back")
end)

test("a spell book that forgets the recipe for a moment loses no wait", function()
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

test("a spell book that never knew recipes removes nobody", function()
  M.name, M.book = "Tailor", false
  stored("Tailor", 0)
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
test("nothing is read in combat; it is read after the fight", function()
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
  M.pass(8)
  eq(icon().shown, true, "after the fight")
end)

test("the icon hides in combat and comes back, unless switched off", function()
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
test("the profession window names the cooldown of a tailor the game did not report", function()
  M.name = "Tailor"
  M.login(root)
  M.pass(15)
  ok(not entry(), "unknown before the window")
  M.open({ learned = true, cd = 7200 })
  M.pass(2)
  near(entry().readyAt, M.server + 7200, 2)
  eq(icon().shown, false)
end)

test("the profession window makes a new tailor without a cooldown ready, quietly", function()
  M.name = "Tailor"
  MoonclothForeverDB = { seen = true }
  M.login(root)
  M.pass(15)
  M.open({ learned = true })
  M.pass(1)
  eq(icon().shown, true)
  eq(#M.chat, 0, "announced")
end)

test("a window without a cooldown ends a stored wait only when it keeps saying so", function()
  M.name = "Tailor"
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(15)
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
  eq(icon().shown, true, "three looks in a row")
end)

test("a closed window or an unlearned recipe changes nothing", function()
  M.name = "Tailor"
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.pass(15)
  prove(DAY - 15)
  M.learnedAnywhere = true
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.close()
  M.pass(6)
  eq(icon().shown, false, "closed window")
  alt()
  MoonclothForeverDB.chars = {}
  M.learnedAnywhere = false
  M.login(root)
  M.open({ learned = false })
  M.pass(6)
  ok(not entry("Alt"), "unlearned recipe")
end)

test("after a craft, a window without a cooldown does not light the icon", function()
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

test("somebody else's profession window does not make this character a tailor", function()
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

test("learning the recipe while playing is picked up without a relog", function()
  M.name = "Tailor"
  M.login(root)
  M.pass(60)
  M.book = true
  M.fire("NEW_RECIPE_LEARNED")
  M.pass(2)
  eq(icon().shown, true)
end)

-- the icon -------------------------------------------------------------------------------------
test("right-click hides until the next login; /mcf show brings it back", function()
  tailor(nil)
  M.login(root)
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, false)
  ok(M.said("Hidden until the next login or reload"), "what happened")
  M.pass(5)
  eq(icon().shown, false, "stays hidden")
  M.slash("show")
  eq(icon().shown, true)
  ok(M.said("no longer hidden"))
  M.slash("hide")
  eq(icon().shown, false, "/mcf hide")
  M.login(root)
  eq(icon().shown, true, "a new login shows it again")
end)

test("/mcf show with nothing ready lists the tailors instead", function()
  alt()
  stored("Tailor", M.server + DAY)
  M.login(root)
  M.slash("show")
  ok(not M.said("no longer hidden"), "claims an icon")
  ok(M.said("Tailor: "), "list")
end)

test("a click lists the tailors in chat", function()
  tailor(nil)
  M.login(root)
  M.chat = {}
  icon().scripts.OnClick(icon(), "LeftButton")
  eq(icon().shown, true)
  ok(M.said("Tailor: "), "list")
  eq(table.concat(icon().clicks, " "), "LeftButtonUp RightButtonUp")
end)

test("a tailor that becomes ready ends the hiding; the label counts the others", function()
  tailor(nil)
  stored("Second", M.server + 30)
  M.login(root)
  icon().scripts.OnClick(icon(), "RightButton")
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
  ok(text:find("Drag to move", 1, true) and text:find("Right-click", 1, true) and text:find("Click: list", 1, true)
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
  icon().scripts.OnClick(icon(), "RightButton")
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
  icon().scripts.OnDragStart(icon())
  ok(icon().moving, "moves")
  icon().center = { 300, 200 }
  icon().scripts.OnDragStop(icon())
  ok(not icon().moving)
  eq(MoonclothForeverDB.pos.x, 300) eq(MoonclothForeverDB.pos.y, 200)
  M.slash("scale 200")
  eq(icon().point[4], 150, "same place on screen at twice the size")
  eq(icon().point[3], "BOTTOMLEFT")
  icon().center = { 150, 100 }
  icon().scripts.OnDragStart(icon())
  icon().scripts.OnDragStop(icon())
  eq(MoonclothForeverDB.pos.x, 300, "saved in screen units")
  M.login(root)
  eq(icon().point[4], 150, "kept over a login")
  M.slash("lock")
  icon().scripts.OnDragStart(icon())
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
  icon().scripts.OnDragStart(icon())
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
  icon().scripts.OnClick(icon(), "RightButton")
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

test("forget needs a name; this character stays away until it makes Mooncloth again", function()
  tailor(nil)
  M.login(root)
  M.chat = {}
  M.slash("forget")
  ok(entry() and not entry().ignored, "forgotten without a name")
  ok(M.said("/mcf forget <name surname>") and M.said("Tailor: "), "usage and list")
  M.slash("forget tailor")
  eq(icon().shown, false)
  ok(M.said("Tailor is no longer tracked"))
  M.chat = {}
  M.slash("forget Tailor")
  ok(M.said("Tailor is no longer tracked") and not M.said("No character"), "forgetting twice")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(15)
  M.login(root)
  M.pass(15)
  M.open({ learned = true })
  M.pass(5)
  eq(icon().shown, false, "came back by itself")
  M.slash("")
  ok(M.said("Forgotten characters come back"), "listed")
  craft(7200)
  M.pass(3)
  M.jump(7300)
  eq(icon().shown, true, "tracked again after a craft")
end)

test("a forgotten character on cooldown stays away too, also when forgotten on an alt", function()
  tailor(7200)
  M.login(root)
  M.slash("forget Tailor")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(3)
  ok(entry().ignored, "tracked again by its running cooldown")
  M.jump(7300)
  eq(icon().shown, false)
  -- forgotten on an alt: the tailor's next login does not bring it back
  MoonclothForeverDB.chars["Tailor-Realm"] = nil
  stored("Tailor", M.server + 600)
  alt()
  M.login(root)
  M.chat = {}
  M.slash("forget Tailor")
  ok(entry() and entry().ignored, "not hidden from the alt")
  ok(M.said("Tailor is no longer tracked"), table.concat(M.chat, "\n"))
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
  M.pass(15)
  M.open({ learned = true, cd = DAY - 15 })   -- the Tailoring window names the wait
  M.pass(2)
  M.close()
  M.open({ learned = true, profession = 333 })
  M.pass(10)
  eq(icon().shown, false, "another profession believed")
  M.close()
  M.open({ learned = true, profession = 0, name = "Cooking" })   -- this game: no number, only the name
  M.pass(10)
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
  M.pass(5)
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
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, true)
end)

test("a login without a realm name waits for it; an empty realm name is a name", function()
  tailor(nil)
  M.realm = nil
  M.login(root)
  M.pass(3)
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
  local toc = read(root .. "/MoonclothForever.toc")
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
end)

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
end)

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
end)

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
end)

test("an empty list says when forgotten characters come back", function()
  tailor(nil)
  M.login(root)
  M.slash("forget Tailor")
  M.chat = {}
  M.slash("")
  ok(M.said("Forgotten characters come back") and M.said("/mcf add") and M.said("log in on it"), table.concat(M.chat, "\n"))
  ok(not M.said("No tailor with Mooncloth seen yet"), "says no tailor was seen while one was")
  stored("Other", M.server + DAY)
  M.chat = {}
  M.slash("")
  ok(not M.said("Forgotten characters"), "said beside a list")
  MoonclothForeverDB.chars["Other-Realm"] = nil
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  ok(table.concat(M.tooltip, "\n"):find("Forgotten characters come back", 1, true), "tooltip")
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
end)

test("an error is counted in every language", function()
  for _, loc in ipairs(LOCALES) do
    M.reset()
    M.locale = loc
    local ns = M.login(root)
    ok(M.toldError("x " .. ns.LOCALES[loc].failed:gsub("%%s", "boom")), loc)
  end
end)

-- 1.0.2 ------------------------------------------------------------------------------------------
test("add puts only a character that knows Mooncloth back, and says so", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("add")
  ok(M.said("Tailor is already on the list"), table.concat(M.chat, "\n"))
  M.slash("forget Tailor")
  ok(entry().ignored, "not forgotten")
  M.chat = {}
  M.slash("add")
  ok(not entry().ignored and M.said("Tailor is back on the list"), table.concat(M.chat, "\n"))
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
  eq(MoonclothForeverDB.chars["Alt-Realm"], nil, "an alt was added")
  M.chat = {}
  M.slash("add Tailor")
  ok(M.said("Log in on Tailor and type /mcf add there"), table.concat(M.chat, "\n"))
  M.chat = {}
  M.slash("add alt")
  ok(M.said("Only a character that has learned Mooncloth"), "own name not taken as this character")
end)

test("add takes the wait the game names", function()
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

test("add brings back a character hidden as no longer knowing Mooncloth once it knows it", function()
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

test("a tailor that learns Mooncloth again after being hidden is announced as ready", function()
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
  ok(M.said("It is locked: type /mcf lock") and not M.said("Drag it"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 1, "sound in test mode")
  ok(not tip():find("Right-click", 1, true), "tooltip offers a hide that only repeats the test text")
  M.slash("test")
  M.slash("lock off")
  M.chat = {}
  M.slash("test")
  ok(M.said("Drag it where you want it"), table.concat(M.chat, "\n"))
  eq(#M.sounds, 2, "sound in test mode, unlocked")
  M.slash("test")
  MoonclothForeverDB.sound = false
  M.slash("test")
  eq(#M.sounds, 2, "sound while switched off")
end)

test("switching the sound on plays it once; off and on again only when it was off", function()
  alt()
  M.login(root)
  M.slash("sound on")
  eq(#M.sounds, 1)
  M.slash("sound on")
  eq(#M.sounds, 1, "played again while already on")
  M.slash("sound off")
  eq(#M.sounds, 1)
  M.slash("sound")
  eq(#M.sounds, 2, "flipped on")
end)

test("a click in the addon list brings a hidden icon back and lists the tailors", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, false)
  M.chat = {}
  MoonclothForever_OnCompartmentClick()
  eq(icon().shown, true, "still hidden")
  ok(M.said("Tailor: "), "no list")
  eq(M.errors, 0)
end)

test("show says the icon is back only when it was hidden", function()
  tailor(0)
  M.login(root)
  M.pass(15)
  M.chat = {}
  M.slash("show")
  ok(not M.said("no longer hidden") and M.said("Tailor: "), table.concat(M.chat, "\n"))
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

test("a saved wait is never shorter than the game's", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
  craft(7200.4)
  M.pass(2)
  ok(entry().readyAt >= M.server - 2 + 7200.4, "early")
end)

test("an empty answer, then no answer, then another empty one ends no wait", function()
  tailor(nil)
  M.login(root)
  M.pass(15)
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
  M.pass(8)
  M.secretCd = false
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(1)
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

io.write(passed + failed, " tests, ", failed, " failed\n")
os.exit(failed == 0 and 0 or 1)
