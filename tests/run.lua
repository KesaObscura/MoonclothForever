-- lua5.1 tests/run.lua   (from the repository root; must end with "0 failed")
local root = arg and arg[0] and arg[0]:match("^(.*)/tests/run%.lua$") or "."
package.path = root .. "/tests/?.lua;" .. package.path
local M = require("mock_wow")

local passed, failed = 0, 0
local function test(name, f)
  M.reset()
  MoonclothForeverDB = nil
  local ok, err = pcall(f)
  if ok then passed = passed + 1 else
    failed = failed + 1
    io.write("FAIL  ", name, "\n      ", tostring(err), "\n")
  end
end
local function eq(a, b, what)
  if a ~= b then error((what or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end
local function ok(v, what) if not v then error(what or "not true", 2) end end
local function read(path)
  local f = assert(io.open(root .. "/" .. path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end
local DAY = 86400
local function tailor(left)   -- a tailor whose Mooncloth has `left` seconds of cooldown
  M.name, M.known = "Tailor", true
  M.cd = left and { M.uptime - (4 * DAY - left), 4 * DAY } or nil
end
local function alt()
  M.name, M.known, M.cd = "Alt", false, nil
end
local function icon() return M.ns.icon end
local function entry(name) return MoonclothForeverDB.chars[(name or "Tailor") .. "-Realm"] end

-- texts ----------------------------------------------------------------------------------------
test("every language has every text with the same placeholders", function()
  local ns = M.login(root)
  local en = ns.LOCALES.enUS
  local n = 0
  for _ in pairs(en) do n = n + 1 end
  ok(n > 30, "texts missing")
  for _, loc in ipairs({ "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    local t = ns.LOCALES[loc]
    ok(t, loc .. " missing")
    for k, v in pairs(en) do
      ok(type(t[k]) == "string" and t[k] ~= "", loc .. "." .. k .. " missing")
      local a, b = {}, {}
      for p in v:gmatch("%%[%-%d%.]*[a-zA-Z%%]") do a[#a + 1] = p end
      for p in t[k]:gmatch("%%[%-%d%.]*[a-zA-Z%%]") do b[#b + 1] = p end
      eq(table.concat(b, " "), table.concat(a, " "), loc .. "." .. k .. " placeholders")
      if k:find("^help") and k ~= "helpHead" then
        eq(t[k]:match("^(/mcf[%w ]*)"):gsub("%s+$", ""), (v:match("^(/mcf[%w ]*)"):gsub("%s+$", "")), loc .. "." .. k .. " command")
      end
    end
    for k in pairs(t) do ok(en[k], loc .. "." .. k .. " is not an English key") end
  end
end)

test("every text the code asks for exists, every text is used", function()
  local ns = M.login(root)
  local core = read("Core.lua")
  local used = {}
  for k in core:gmatch("L%.([%a%d]+)") do
    used[k] = true
    ok(ns.LOCALES.enUS[k], "L." .. k .. " has no text")
  end
  for _, k in ipairs(ns.HELP) do used[k] = true ok(ns.LOCALES.enUS[k], k) end
  for k in pairs(ns.LOCALES.enUS) do ok(used[k], k .. " is never used") end
end)

test("a language without a table falls back to English", function()
  M.locale = "itIT"
  local ns = M.login(root)
  M.locale = "enUS"
  eq(ns.L.ready, "Ready")
end)

test("the toc matches the code and the files", function()
  local ns = M.login(root)
  local toc = read("MoonclothForever.toc")
  eq(toc:match("## Version: ([%d%.]+)"), ns.VERSION, "version")
  ok(toc:find("## Interface: 16001", 1, true), "interface")
  ok(toc:find("## SavedVariables: MoonclothForeverDB", 1, true), "saved variables")
  for file in toc:gmatch("\n([%w]+%.lua)") do read(file) end
  for _, loc in ipairs({ "deDE", "ruRU", "esES", "esMX", "frFR", "ptBR", "koKR", "zhCN", "zhTW" }) do
    ok(toc:find("## Notes-" .. loc .. ": ", 1, true), "Notes-" .. loc)
  end
  ok(read("CHANGELOG.md"):find("**Mooncloth Forever " .. ns.VERSION .. "**", 1, true), "changelog heading")
  for f in toc:gmatch("AddonCompartmentFunc%w*: (%S+)") do ok(type(_G[f]) == "function", f) end
end)

test("time left is rounded up and never shows zero while waiting", function()
  local ns = M.login(root)
  eq(ns.LeftText(0), "Ready")
  eq(ns.LeftText(1), "1m")
  eq(ns.LeftText(3600), "1h 0m")
  eq(ns.LeftText(3 * DAY + 2 * 3600 + 5), "3d 2h")
  eq(ns.LeftText(4 * DAY), "4d 0h")
end)

-- the cooldown ---------------------------------------------------------------------------------
test("a tailor on cooldown is tracked and the icon stays dark", function()
  tailor(3 * DAY)
  M.login(root)
  ok(entry(), "not tracked")
  eq(entry().readyAt, M.server + 3 * DAY)
  eq(icon().shown, false, "icon")
  eq(M.asked, 18560, "spell asked")
end)

test("the icon lights up when the cooldown ends, with the tailor's name", function()
  tailor(100)
  M.login(root)
  M.pass(99)
  eq(icon().shown, false, "too early")
  M.pass(2)
  eq(icon().shown, true, "icon")
  eq(icon().label.text, "Tailor")
  ok(M.said("Mooncloth is ready: Tailor"), "chat line")
  eq(#M.sounds, 0, "sound is off by default")
end)

test("a ready tailor lights the icon at login without a chat line or sound", function()
  tailor(nil)
  MoonclothForeverDB = { sound = true }
  M.login(root)
  eq(icon().shown, true)
  eq(#M.chat, 0, "chat")
  eq(#M.sounds, 0, "sound")
end)

test("the sound plays once when a tailor becomes ready", function()
  tailor(50)
  MoonclothForeverDB = { sound = true }
  M.login(root)
  M.pass(120)
  eq(#M.sounds, 1)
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

test("making Mooncloth turns the icon off and starts the wait", function()
  tailor(nil)
  M.login(root)
  eq(icon().shown, true)
  M.cd = { M.uptime, 4 * DAY }
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  eq(icon().shown, false, "at once")
  M.pass(3)
  eq(icon().shown, false)
  ok(math.abs(entry().readyAt - (M.server + 4 * DAY)) <= 5, "four days")
end)

test("another spell or another unit does not count as making Mooncloth", function()
  tailor(nil)
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 133)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-2", 18560)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", M.secret(18560))
  eq(icon().shown, true)
end)

test("the game's own cooldown length wins over four days", function()
  tailor(nil)
  M.login(root)
  M.cd = { M.uptime, 2 * DAY }
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  M.pass(3)
  ok(math.abs(entry().readyAt - (M.server + 2 * DAY)) <= 5, "two days")
end)

test("a game that never reports the cooldown: the craft still starts the wait", function()
  tailor(nil)
  M.baseCd = 3 * DAY * 1000
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)   -- M.cd stays nil
  M.pass(60)
  eq(icon().shown, false, "after the craft")
  local at = entry().readyAt
  ok(math.abs(at - (M.server + 3 * DAY)) <= 61, "the game's base cooldown")
  M.login(root)
  M.pass(20)
  eq(entry().readyAt, at, "a relog must not end the wait")
  eq(icon().shown, false)
  M.jump(3 * DAY)
  eq(icon().shown, true, "ready after the wait")
end)

test("without any cooldown length the wait is four days", function()
  tailor(nil)
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  M.pass(15)
  ok(math.abs(entry().readyAt - (M.server + 4 * DAY)) <= 16)
end)

test("once the game has reported a cooldown, a missing one means ready", function()
  tailor(DAY)
  M.login(root)
  ok(MoonclothForeverDB.live, "live")
  M.pass(15)
  M.cd = nil            -- the cooldown was reset
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().readyAt, 0)
  eq(icon().shown, true)
end)

test("a global cooldown is not the recipe's cooldown", function()
  tailor(nil)
  M.login(root)
  M.cd = { M.uptime, 1.5 }
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(entry().readyAt, 0)
end)

test("a start time from before the computer's restart is read right", function()
  tailor(nil)
  M.uptime = 600
  M.cd = { 2 ^ 32 / 1000 - 1000, 4 * DAY }   -- started 1000 s before this restart... wrapped
  M.login(root)
  ok(math.abs(entry().readyAt - (M.server + 4 * DAY - 1600)) <= 2, "left " .. (entry().readyAt - M.server))
end)

test("the older cooldown call works too", function()
  M.spellApi = "old"
  tailor(DAY)
  M.login(root)
  eq(entry().readyAt, M.server + DAY)
end)

test("a game without any cooldown call raises nothing", function()
  M.spellApi = "none"
  tailor(DAY)
  M.oldEvents = true
  M.login(root)
  M.oldEvents = nil
  M.pass(15)
  ok(not entry(), "nothing to track")
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  ok(entry(), "the craft is seen")
  eq(icon().shown, false)
end)

test("no answer in the first seconds after login does not end a stored wait", function()
  tailor(nil)            -- the game has no cooldown data yet
  MoonclothForeverDB = { live = true, chars = { ["Tailor-Realm"] = { readyAt = M.server + 2 * DAY } } }
  M.login(root)
  M.pass(3)
  eq(icon().shown, false, "believed too early")
  ok(entry().readyAt > M.server + DAY, "wait dropped")
  tailor(2 * DAY)        -- the data arrives
  M.pass(20)
  eq(icon().shown, false)
  M.cd = nil             -- later it really is gone
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(icon().shown, true)
end)

test("right after a craft a missing cooldown is not believed", function()
  tailor(DAY)
  M.login(root)
  M.pass(15)
  M.cd = nil
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  M.pass(5)
  eq(icon().shown, false)
end)

test("a craft counts under the usual number even after another one was stored", function()
  tailor(nil)
  MoonclothForeverDB = { spell = 55555 }
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  eq(icon().shown, false)
end)

test("a computer that has been on for more than 49 days reads the cooldown right", function()
  M.uptime = 2 ^ 32 / 1000 + 5000
  M.name, M.known = "Tailor", true
  M.cd = { 4000, 4 * DAY }       -- started 1000 s ago, in the clock that started over
  M.login(root)
  ok(math.abs(entry().readyAt - (M.server + 4 * DAY - 1000)) <= 2, "left " .. (entry().readyAt - M.server))
end)

test("a realm with spaces gives one name for the character", function()
  tailor(DAY)
  M.realm = "Argent Dawn"
  M.login(root)
  ok(MoonclothForeverDB.chars["Tailor-ArgentDawn"], "key")
end)

test("events long after login are still read", function()
  tailor(nil)
  M.login(root)
  M.pass(30)
  tailor(DAY)
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(2)
  eq(icon().shown, false, "cooldown event")
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(5)
  M.cd = nil
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  eq(icon().shown, true, "after the fight")
end)

test("an icon hidden while being dragged is put down and its place saved", function()
  tailor(nil)
  M.login(root)
  icon().scripts.OnDragStart(icon())
  icon().point = { "LEFT", UIParent, "LEFT", 50, 60 }
  icon().scripts.OnHide(icon())
  ok(not icon().moving, "still on the cursor")
  eq(MoonclothForeverDB.pos.x, 50)
end)

-- combat ---------------------------------------------------------------------------------------
test("nothing is read in combat; it is read after the fight", function()
  tailor(DAY)
  M.combat = true
  M.login(root)
  M.pass(15)
  ok(not entry(), "read in combat")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  M.pass(2)
  ok(entry(), "not read after the fight")
end)

test("the icon hides in combat and comes back, unless switched off", function()
  tailor(nil)
  M.login(root)
  eq(icon().shown, true)
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(3)
  eq(icon().shown, false, "in combat")
  M.combat = false
  M.fire("PLAYER_REGEN_ENABLED")
  eq(icon().shown, true, "after combat")
  M.slash("combat")
  M.fire("PLAYER_REGEN_DISABLED")
  M.combat = true
  M.pass(3)
  eq(icon().shown, true, "switched off")
  eq(MoonclothForeverDB.combat, false)
end)

-- the profession window ------------------------------------------------------------------------
test("the profession window finds Mooncloth under another recipe number", function()
  M.name, M.known = "Tailor", false
  M.recipes = { [100] = { item = 2996, learned = true }, [77777] = { item = 14342, learned = true, cd = 7200 } }
  M.login(root)
  ok(not entry(), "unknown before the window")
  M.fire("TRADE_SKILL_SHOW")
  M.pass(2)
  eq(MoonclothForeverDB.spell, 77777)
  ok(math.abs(entry().readyAt - (M.server + 7200)) <= 2)
  M.pass(3)
  eq(M.asked, 77777, "the found recipe is asked from then on")
end)

test("the profession window: learned and no cooldown means ready", function()
  M.name = "Tailor"
  M.recipes = { [18560] = { item = 14342, learned = true } }
  MoonclothForeverDB = { chars = { ["Tailor-Realm"] = { readyAt = M.server + DAY } } }
  M.known = true
  M.login(root)
  M.pass(15)
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(2)
  eq(icon().shown, false, "a window that never named a cooldown does not end a wait")
  MoonclothForeverDB.liveWindow = true
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(2)
  eq(icon().shown, true, "a window that has named one does")
end)

test("the profession window makes a new tailor ready and learns to be trusted", function()
  M.name = "Tailor"
  M.recipes = { [18560] = { item = 14342, learned = true } }
  M.login(root)
  M.fire("TRADE_SKILL_SHOW")
  M.pass(2)
  eq(icon().shown, true, "new tailor, no cooldown")
  M.recipes[18560].cd = 500
  M.fire("TRADE_SKILL_UPDATE")
  M.pass(2)
  eq(icon().shown, false)
  ok(MoonclothForeverDB.liveWindow, "trusted from now on")
end)

test("after a craft, a window without a cooldown does not light the icon", function()
  tailor(nil)
  M.spellApi = "none"
  M.recipes = { [18560] = { item = 14342, learned = true } }
  M.login(root)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  M.pass(30)
  M.fire("TRADE_SKILL_LIST_UPDATE")
  M.pass(5)
  eq(icon().shown, false)
  ok(entry().readyAt > M.server + 3 * DAY)
end)

test("somebody else's profession window does not make this character a tailor", function()
  alt()
  M.linked = true
  M.recipes = { [18560] = { item = 14342, learned = true } }
  M.login(root)
  M.fire("TRADE_SKILL_SHOW")
  M.pass(3)
  ok(not entry("Alt"), "tracked")
  eq(icon().shown, false)
end)

test("another profession's window and an unlearned recipe change nothing", function()
  M.name = "Tailor"
  M.recipes = { [1] = { item = 5, learned = true }, [18560] = { item = 14342, learned = false } }
  M.login(root)
  M.fire("TRADE_SKILL_SHOW")
  M.pass(2)
  ok(not entry())
end)

test("the old profession window works too", function()
  M.name, M.spellApi = "Tailor", "none"
  M.skills = { { item = 2996, spell = 2963 }, { item = 14342, spell = 55555, cd = 3600 } }
  M.login(root)
  M.fire("TRADE_SKILL_UPDATE")
  M.pass(2)
  eq(MoonclothForeverDB.spell, 55555)
  ok(math.abs(entry().readyAt - (M.server + 3600)) <= 2)
end)

-- the icon -------------------------------------------------------------------------------------
test("right-click hides until the next login; /mcf show brings it back", function()
  tailor(nil)
  M.login(root)
  icon().scripts.OnClick(icon(), "LeftButton")
  eq(icon().shown, true, "left click")
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, false)
  M.pass(5)
  eq(icon().shown, false, "stays hidden")
  M.slash("show")
  eq(icon().shown, true)
  icon().scripts.OnClick(icon(), "RightButton")
  M.login(root)
  eq(icon().shown, true, "a new login shows it again")
end)

test("a tailor that becomes ready ends the hiding", function()
  tailor(nil)
  M.login(root)
  MoonclothForeverDB.chars["Second-Realm"] = { readyAt = M.server + 30, name = "Second", realm = "Realm" }
  icon().scripts.OnClick(icon(), "RightButton")
  M.pass(40)
  eq(icon().shown, true)
  eq(icon().label.text, "Tailor +1")
end)

test("the icon has a tooltip with every tailor and both hints", function()
  tailor(nil)
  MoonclothForeverDB = { chars = {
    ["Other-Realm"] = { readyAt = 1000000 + 2 * DAY, name = "Other", realm = "Realm" },
    ["Far-Elsewhere"] = { readyAt = 1000000 + DAY, name = "Far", realm = "Elsewhere" },
    ["Gone-Realm"] = { readyAt = 0, ignored = true },
  } }
  M.login(root)
  ok(icon().scripts.OnEnter and icon().scripts.OnLeave, "no tooltip")
  icon().scripts.OnEnter(icon())
  local text = table.concat(M.tooltip, "\n")
  ok(text:find("Tailor | Ready", 1, true), text)
  ok(text:find("Far-Elsewhere | 1d 0h", 1, true), text)
  ok(text:find("Other | 2d 0h", 1, true), text)
  ok(not text:find("Gone", 1, true), "ignored character listed")
  ok(text:find("Drag to move", 1, true) and text:find("Right-click", 1, true), "hints")
  ok(text:find("Tailor") < text:find("Far") and text:find("Far") < text:find("Other"), "order")
  entry().readyAt = M.server + 3 * DAY
  icon().scripts.OnEnter(icon())
  text = table.concat(M.tooltip, "\n")
  ok(text:find("Tailor |", 1, true) < text:find("Far", 1, true), "this character stays first")
  M.slash("lock")
  icon().scripts.OnEnter(icon())
  ok(not table.concat(M.tooltip, "\n"):find("Drag to move", 1, true), "locked: no drag hint")
end)

test("dragging saves the place; locked icons do not move; reset puts it back", function()
  tailor(nil)
  M.login(root)
  icon().scripts.OnDragStart(icon())
  ok(icon().moving, "moves")
  icon().point = { "TOPLEFT", UIParent, "TOPLEFT", 300, -200 }
  icon().scripts.OnDragStop(icon())
  eq(MoonclothForeverDB.pos.x, 300)
  M.login(root)
  eq(icon().point[4], 300, "kept over a login")
  M.slash("lock")
  icon().scripts.OnDragStart(icon())
  ok(not icon().moving, "locked")
  M.slash("scale 150")
  M.slash("reset")
  eq(MoonclothForeverDB.pos, nil)
  eq(icon().point[1], "CENTER")
  eq(icon().scale, 1)
end)

test("size: percent or factor, only from 50 to 200", function()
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
  for _, bad in ipairs({ "scale", "scale 20", "scale 300", "scale abc", "scale nan", "scale -1", "scale 3" }) do
    M.chat = {}
    M.slash(bad)
    eq(icon().scale, 2, bad)
    ok(M.said("50 to 200"), bad .. ": no hint")
  end
end)

test("test mode shows the icon on any character, also in combat", function()
  alt()
  M.login(root)
  M.slash("test")
  eq(icon().shown, true)
  eq(icon().label.text, "Test")
  M.fire("PLAYER_REGEN_DISABLED")
  eq(icon().shown, true)
  icon().scripts.OnClick(icon(), "RightButton")
  eq(icon().shown, true, "right-click does not end the test")
  M.slash("TEST")
  eq(icon().shown, false)
end)

-- commands -------------------------------------------------------------------------------------
test("/mcf lists the tailors; without any it says what to do", function()
  alt()
  M.login(root)
  M.slash("")
  ok(M.said("No tailor with Mooncloth seen yet"), "hint")
  MoonclothForeverDB.chars["Tailor-Realm"] = { readyAt = M.server + 90, name = "Tailor", realm = "Realm" }
  M.chat = {}
  M.slash("")
  ok(M.said("Tailor: ") and M.said("2m"), table.concat(M.chat, "\n"))
  MoonclothForever_OnCompartmentClick()
  MoonclothForever_OnCompartmentEnter(nil, UIParent)
  ok(table.concat(M.tooltip, "\n"):find("Tailor | 2m", 1, true), "compartment tooltip")
  MoonclothForever_OnCompartmentLeave()
end)

test("forget: this character stays away until it makes Mooncloth again", function()
  tailor(nil)
  M.login(root)
  M.slash("forget")
  eq(icon().shown, false)
  M.slash("forget Tailor")
  ok(M.said("No character named Tailor"), "forgetting twice")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(15)
  M.login(root)
  M.pass(15)
  eq(icon().shown, false, "came back by itself")
  M.fire("TRADE_SKILL_SHOW")
  M.pass(2)
  eq(icon().shown, false, "came back through the window")
  M.cd = { M.uptime, 100 }
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 18560)
  M.pass(120)
  eq(icon().shown, true, "tracked again after a craft")
end)

test("forget by name removes another character; unknown names are said", function()
  alt()
  MoonclothForeverDB = { chars = {
    ["Old-Realm"] = { readyAt = 0, name = "Old", realm = "Realm" },
    ["Far-Elsewhere"] = { readyAt = 0, name = "Far", realm = "Elsewhere" },
  } }
  M.login(root)
  eq(icon().shown, true)
  M.slash("forget")
  ok(M.said("No character named Alt") and not entry("Alt"), "a character that was never listed")
  M.slash("forget old")
  ok(not MoonclothForeverDB.chars["Old-Realm"], "Old stays")
  M.slash("forget Nobody")
  ok(M.said("No character named Nobody"), "unknown name")
  M.slash("forget Far-Elsewhere")
  ok(not next(MoonclothForeverDB.chars))
  eq(icon().shown, false)
end)

test("switches flip and are saved; help lists every command", function()
  tailor(nil)
  M.login(root)
  M.slash("sound")
  eq(MoonclothForeverDB.sound, true)
  M.slash("sound")
  eq(MoonclothForeverDB.sound, false)
  M.slash("lock")
  eq(MoonclothForeverDB.locked, true)
  M.chat = {}
  M.slash("help")
  local help = table.concat(M.chat, "\n")
  local core = read("Core.lua")
  for cmd in core:gmatch('cmd == "(%a+)"') do
    if cmd ~= "list" then ok(help:find("/mcf " .. cmd, 1, true), "help lacks " .. cmd) end
  end
  M.chat = {}
  M.slash("nonsense")
  ok(M.said("/mcf test"), "unknown command shows the help")
end)

test("forgetting this character by its name works like without a name", function()
  tailor(nil)
  M.login(root)
  M.slash("forget tailor")
  M.login(root)
  M.pass(15)
  eq(icon().shown, false, "came back")
  ok(entry().ignored, "kept as not tracked")
end)

test("a forgotten character on cooldown stays away too", function()
  tailor(100)
  M.login(root)
  M.slash("forget")
  M.fire("SPELL_UPDATE_COOLDOWN")
  M.pass(200)
  eq(icon().shown, false)
  M.slash("")
  ok(M.said("No tailor with Mooncloth seen yet"), "listed")
end)

test("a right-click during the test does not hide the icon afterwards", function()
  tailor(nil)
  M.login(root)
  M.slash("test")
  icon().scripts.OnClick(icon(), "RightButton")
  M.slash("test")
  eq(icon().shown, true)
end)

-- saved data -----------------------------------------------------------------------------------
test("broken saved data is repaired, not fatal", function()
  tailor(DAY)
  MoonclothForeverDB = { chars = { 5, ["A-B"] = "x", ["C-D"] = { readyAt = "soon" } }, scale = 40,
    locked = "yes", pos = { x = "left" }, spell = "moon", combat = 1, sound = {} }
  M.login(root)
  local d = MoonclothForeverDB
  eq(d.scale, 1) eq(d.locked, false) eq(d.pos, nil) eq(d.spell, 18560) eq(d.combat, true) eq(d.sound, false)
  eq(d.chars[1], nil) eq(d.chars["A-B"], nil) eq(d.chars["C-D"].readyAt, 0)
  d.chars["E-F"] = { readyAt = 0, name = {}, realm = 7 }
  M.login(root)
  M.pass(3)
  eq(MoonclothForeverDB.chars["E-F"].name, nil)
  M.slash("")
  MoonclothForeverDB = "text"
  M.login(root)
  ok(entry(), "fresh data")
end)

test("texts for players name no game calls", function()
  for _, file in ipairs({ "README.md", "CHANGELOG.md", "CURSEFORGE.md", "Locale.lua" }) do
    local s = read(file)
    for _, word in ipairs({ "C_Spell", "C_TradeSkill", "GetSpellCooldown", "SavedVariables", "GetServerTime", "issecret", "UNIT_", "TRADE_SKILL" }) do
      ok(not s:find(word, 1, true), file .. " names " .. word)
    end
  end
end)

io.write(passed + failed, " tests, ", failed, " failed\n")
os.exit(failed == 0 and 0 or 1)
