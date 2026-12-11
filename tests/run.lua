-- Siobi Combat Text's offline tests: lua5.1 tests/run.lua (from the addon's folder). The addon's
-- files, in the toc's order, on a stand-in for the game (tests/mock.lua); then the checks. What the
-- real client draws is checked in game, never claimed from these.
dofile("tests/mock.lua")
MOCK.cvars = { floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextCombatHealing_v2 = "1", WorldTextScale_v2 = "1.000000" }

local ns = {}
for line in io.lines("SiobiCombatText.toc") do
  line = line:gsub("%s+$", "")
  if line ~= "" and not line:match("^#") then assert(loadfile(line))("SiobiCombatText", ns) end
end

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then passed = passed + 1; io.write("ok    " .. name .. "\n")
  else failed = failed + 1; io.write("FAIL  " .. name .. "\n      " .. tostring(err) .. "\n") end
end

MOCK.Fire("ADDON_LOADED", "SiobiCombatText")
MOCK.Fire("PLAYER_LOGIN")
local D, Src = ns.Display, ns.Source
local function Live()
  local list = {}
  for s in pairs(D.live) do list[#list + 1] = s end
  return list
end
local function Clear() D.ClearAll(); for k in pairs(Src.stats.kinds) do Src.stats.kinds[k] = nil end end
local function Anchor(s) return s.frame._points[1] and s.frame._points[1][2] end

-- the world: you; a mob you target (nameplate1, also softenemy and targettarget); another mob
-- (nameplate2); a friendly player (nameplate4); your own personal nameplate (nameplate3)
local plate1 = MOCK.Plate("nameplate1", "M1", true)
local plate2 = MOCK.Plate("nameplate2", "M2", true)
local plate4 = MOCK.Plate("nameplate4", "F1", false)
MOCK.Plate("nameplate3", "P", false)
MOCK.units.target, MOCK.units.softenemy, MOCK.units.targettarget = "M1", "M1", "P"
local HIDDEN = MOCK.Secret(261)

test("login: settings filled in; the game's damage and healing numbers hidden, their values kept", function()
  assert(ns.db.enabled and ns.db.anim.hit == "fountain" and ns.db.size == 22)
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "0" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0")
  assert(ns.db.gameBefore.floatingCombatTextCombatDamage_v2 == "1")
  assert(next(ns.errors) == nil)
end)

test("one hit on your target arrives under four tokens: shown once, on its nameplate, its hidden amount drawn", function()
  Clear()
  for _, u in ipairs({ "target", "nameplate1", "softenemy", "targettarget" }) do
    MOCK.Fire("UNIT_COMBAT", u, "WOUND", "", HIDDEN, 1)
  end
  local l = Live()
  assert(#l == 1, "shown " .. #l .. " times")
  assert(Anchor(l[1]) == plate1, "on the mob's nameplate")
  assert(issecretvalue(l[1].text._text), "the game draws the hidden number")
  assert(l[1].anim == "fountain" and l[1].text._color[1] == 1 and l[1].text._color[3] == 0, "physical: yellow, fountain")
end)

test("a crit: bigger, popping, on the crit path; fire coloured by school", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "CRITICAL", HIDDEN, 4)
  local s = Live()[1]
  assert(s.scale == ns.db.critScale and s.pop and s.anim == "verticalUp")
  assert(s.text._color[1] == 1 and s.text._color[2] == 0.5, "fire orange")
end)

test("a heal on you: by your character (the screen's middle), with a +", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "player", "HEAL", "", HIDDEN, 2)
  local l = Live()
  assert(#l == 1 and Anchor(l[1]) == UIParent)
  assert(l[1].text._text.v == "+%s", "a + before it")
  assert(l[1].text._color[2] == 1, "heal green")
end)

test("your own personal nameplate (and you as targettarget) never shows a number twice", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate3", "HEAL", "", HIDDEN, 2)
  MOCK.Fire("UNIT_COMBAT", "targettarget", "HEAL", "", HIDDEN, 2)
  assert(#Live() == 0)
end)

test("a heal on a friendly player: on their nameplate; damage on them off by default", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate4", "HEAL", "CRITICAL", HIDDEN, 2)
  local l = Live()
  assert(#l == 1 and Anchor(l[1]) == plate4 and l[1].anim == "verticalUp" and l[1].scale == ns.db.critScale)
  local skipped = Src.stats.skipped
  MOCK.Fire("UNIT_COMBAT", "nameplate4", "WOUND", "", HIDDEN, 1)
  assert(#Live() == 1 and Src.stats.skipped == skipped + 1)
end)

test("your friendly target with no nameplate: by your target frame; with that off, nowhere", function()
  Clear()
  MOCK.units.target = "F2"
  MOCK.Fire("UNIT_COMBAT", "target", "HEAL", "", HIDDEN, 2)
  local l = Live()
  assert(#l == 1 and Anchor(l[1]) == TargetFrame, "above the target frame")
  MOCK.Fire("PLAYER_TARGET_CHANGED")
  assert(#Live() == 0, "gone with the target")
  ns.db.noPlateFallback = false
  local n = Src.stats.noAnchor
  MOCK.Fire("UNIT_COMBAT", "target", "HEAL", "", HIDDEN, 2)
  assert(#Live() == 0 and Src.stats.noAnchor == n + 1)
  ns.db.noPlateFallback = true
  MOCK.units.target = "M1"
end)

test("misses: the game's word (Dodge), not a number", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "DODGE", "", 0, 1)
  local s = Live()[1]
  assert(s.text._text == "Dodge" and s.anim == "verticalUp")
end)

test("Only on my target: another mob's nameplate shows nothing", function()
  Clear()
  ns.db.targetOnly = true
  MOCK.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", HIDDEN, 1)
  assert(#Live() == 0)
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
  assert(#Live() == 1)
  ns.db.targetOnly = false
end)

test("off-target nameplates: smaller and fainter than your target's", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
  MOCK.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", HIDDEN, 1)
  local on, off
  for _, s in ipairs(Live()) do if s.plateUnit == "nameplate1" then on = s else off = s end end
  assert(off.frame._scale < on.frame._scale and off.frame._alpha < on.frame._alpha)
end)

test("numbers move along their path, then go; a nameplate leaving takes its numbers", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
  MOCK.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", HIDDEN, 1)
  local s = Live()[1]
  local y0 = s.frame._points[1][5]
  MOCK.Tick(0.3)
  assert(s.frame._points[1][5] ~= y0, "moved")
  MOCK.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
  assert(#Live() == 1, "the removed plate's number went")
  MOCK.Tick(ns.db.duration)
  assert(#Live() == 0, "done after its time")
  assert(SiobiCombatTextFrame._scripts.OnUpdate == nil, "the update stops when nothing's left")
end)

test("every path runs without errors", function()
  Clear()
  for _, a in ipairs(D.ANIMS) do
    ns.db.anim.hit = a[1]
    MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
    MOCK.Tick(0.1); MOCK.Tick(0.5)
  end
  ns.db.anim.hit = "fountain"
  MOCK.Tick(5)
  assert(#Live() == 0 and next(ns.errors) == nil, next(ns.errors) and ns.errors[next(ns.errors)].msg)
end)

test("full numbers: BreakUpLargeNumbers instead of AbbreviateNumbers", function()
  Clear()
  ns.db.numbers = "full"
  local seen
  local real = BreakUpLargeNumbers
  BreakUpLargeNumbers = function(v) seen = true; return real(v) end
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
  BreakUpLargeNumbers = real
  ns.db.numbers = "short"
  assert(seen)
end)

test("other events (energize...) show nothing", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "player", "ENERGIZE", "", HIDDEN, 1)
  assert(#Live() == 0)
end)

test("off: nothing shows and the game's numbers come back as they were; on: hidden again", function()
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("off")
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "1")
  MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
  assert(#Live() == 0)
  SlashCmdList.SIOBICOMBATTEXT("on")
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "0")
end)

test("unticking Hide the game's healing numbers puts just those back", function()
  ns.db.hideGameHealing = false; ns.Game.Apply()
  assert(MOCK.cvars.floatingCombatTextCombatHealing_v2 == "1" and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "0")
  ns.db.hideGameHealing = true; ns.Game.Apply()
  assert(MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0")
end)

test("/sct test: samples on your target's nameplate; with no target, by you", function()
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("test")
  local l = Live()
  assert(#l == 4 and Anchor(l[1]) == plate1)
  Clear()
  local t = MOCK.units.target; MOCK.units.target = nil
  SlashCmdList.SIOBICOMBATTEXT("test")
  assert(Anchor(Live()[1]) == UIParent)
  MOCK.units.target = t
  Clear()
end)

test("the settings window builds, every page", function()
  local w = ns.OpenOptions()
  assert(w and SiobiCombatTextOptionsWindow, "built")
  w.Refresh()
  for i = 1, 5 do w.Select(i) end
  assert(next(ns.errors) == nil)
  for _, line in ipairs(MOCK.printed) do assert(not line:find("failed"), line) end
end)

test("Reset everything: defaults back, the game's numbers' old values still known", function()
  ns.db.size = 40
  ns.ResetDB()
  assert(ns.db.size == 22 and ns.db.gameBefore.floatingCombatTextCombatDamage_v2 == "1")
end)

test("the toc lists every addon file, and the zip's licence notices are there", function()
  local listed = {}
  for line in io.lines("SiobiCombatText.toc") do if line:match("%.lua$") then listed[line] = true end end
  for _, f in ipairs({ "Core.lua", "UI.lua", "Suite.lua", "Changes.lua", "Settings.lua", "Display.lua", "Source.lua", "Game.lua", "Options.lua" }) do
    assert(listed[f], f)
  end
  assert(io.open("LICENSE-NameplateSCT.txt"), "NameplateSCT's MIT notice")
end)

io.write(string.format("\n%d/%d passed\n", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
