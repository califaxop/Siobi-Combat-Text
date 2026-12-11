-- Siobi Combat Text's offline tests: lua5.1 tests/run.lua (from the addon's folder). The addon's
-- files, in the toc's order, on a stand-in for the game (tests/mock.lua); then the checks. What the
-- real client draws is checked in game, never claimed from these.
dofile("tests/mock.lua")
-- test 1's saved settings (one path per kind, the crit size): carried over
SiobiCombatTextDB = { anim = { hit = "static", crit = "fireworks", heal = "verticalDown", miss = "verticalUp", self = "fountain" }, critScale = 2 }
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
MOCK.threat.player.M1, MOCK.threat.player.M2 = 0, 3 -- (both mobs are fighting you)

test("login: settings filled in; the game's damage and healing numbers hidden, their values kept", function()
  assert(ns.db.enabled and ns.db.size == 22 and ns.db.style.selfHeal.scale == 1)
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "0" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0")
  assert(ns.db.gameBefore.floatingCombatTextCombatDamage_v2 == "1")
  assert(next(ns.errors) == nil)
  assert(ns.db.onlyMine == true and ns.db.friendHeals == false, "test 1's heals on friends: off now (anyone's heals)")
  assert(ns.db.version == 2)
  ns.db.friendHeals = true -- (on, for the tests of friends' numbers below)
end)

test("test 1's paths and crit size carried over to each kind's style", function()
  local st = ns.db.style
  assert(st.hit.anim == "static" and st.crit.anim == "fireworks" and st.crit.scale == 2)
  assert(st.heal.anim == "verticalDown" and st.selfHeal.anim == "verticalDown")
  assert(st.selfHit.anim == "fountain" and st.selfMiss.anim == "fountain")
  assert(ns.db.anim == nil and ns.db.critScale == nil)
  for k, v in pairs(ns.DEFAULTS.style) do st[k].anim, st[k].scale = v.anim, v.scale end -- (the defaults, for the rest)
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
  assert(s.text._font[2] == 22 * 1.5 and s.scale == 1 and s.pop and s.anim == "verticalUp", "crit kind: its own size")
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
  assert(#l == 1 and Anchor(l[1]) == plate4 and l[1].anim == "verticalUp" and l[1].scale == ns.db.otherCritScale)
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
    ns.db.style.hit.anim = a[1]
    MOCK.Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", HIDDEN, 1)
    MOCK.Tick(0.1); MOCK.Tick(0.5)
  end
  ns.db.style.hit.anim = "fountain"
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

test("/sct test: samples on your target's nameplate and by you; with no target, just by you", function()
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("test")
  local onPlate, byYou = 0, 0
  for _, s in ipairs(Live()) do
    if Anchor(s) == plate1 then onPlate = onPlate + 1 elseif Anchor(s) == UIParent then byYou = byYou + 1 end
  end
  assert(onPlate == 4 and byYou == 2, onPlate .. " " .. byYou)
  Clear()
  local t = MOCK.units.target; MOCK.units.target = nil
  SlashCmdList.SIOBICOMBATTEXT("test")
  assert(#Live() == 2 and Anchor(Live()[1]) == UIParent)
  MOCK.units.target = t
  Clear()
end)

local function Fire(unit, event, flag, school) MOCK.Fire("UNIT_COMBAT", unit, event, flag or "", HIDDEN, school or 1) end

test("nameplates: numbers start from the chosen part of the plate, at its offsets", function()
  Clear()
  ns.db.plateAnchor, ns.db.plateX, ns.db.plateY = "TOP", 12, 5
  ns.db.style.hit.anim = "static"
  Fire("nameplate1", "WOUND")
  local pt = Live()[1].frame._points[1]
  assert(pt[2] == plate1 and pt[3] == "TOP" and pt[4] == 12 and pt[5] == 5)
  ns.db.plateAnchor, ns.db.plateX, ns.db.plateY = "CENTER", 0, 20
  ns.db.style.hit.anim = "fountain"
end)

test("by you: the player frame's top when chosen (the screen when it's hidden); heals and damage split apart", function()
  Clear()
  ns.db.selfDamage, ns.db.selfAnchor, ns.db.selfX, ns.db.selfY = true, "playerframe", 0, 10
  ns.db.style.selfHeal.anim, ns.db.style.selfHit.anim = "static", "static"
  Fire("player", "HEAL")
  local pt = Live()[1].frame._points[1]
  assert(pt[2] == PlayerFrame and pt[3] == "TOP" and pt[5] == 10)
  Clear(); PlayerFrame:Hide()
  Fire("player", "HEAL")
  assert(Anchor(Live()[1]) == UIParent, "player frame hidden: by your character")
  PlayerFrame:Show()
  Clear()
  ns.db.selfSplit, ns.db.selfSplitGap = true, 100
  Fire("player", "HEAL"); Fire("player", "WOUND")
  local heal, hit
  for _, s in ipairs(Live()) do if s.anim and s.text._text.v == "+%s" then heal = s else hit = s end end
  assert(heal.frame._points[1][4] == 50 and hit.frame._points[1][4] == -50, "heals right, damage left")
  ns.db.selfSplit, ns.db.selfDamage, ns.db.selfAnchor, ns.db.selfX, ns.db.selfY = false, false, "screen", 0, -60
  ns.db.style.selfHeal.anim, ns.db.style.selfHit.anim = "verticalUp", "rainfall"
end)

test("by your target's frame: the chosen side and offsets", function()
  Clear()
  MOCK.units.target = "F2"
  ns.db.targetFramePoint, ns.db.targetFrameX, ns.db.targetFrameY = "RIGHT", 7, -3
  ns.db.style.heal.anim = "static"
  Fire("target", "HEAL")
  local pt = Live()[1].frame._points[1]
  assert(pt[2] == TargetFrame and pt[3] == "RIGHT" and pt[4] == 7 and pt[5] == -3)
  ns.db.targetFramePoint, ns.db.targetFrameX, ns.db.targetFrameY = "TOP", 0, 10
  ns.db.style.heal.anim = "verticalUp"
  MOCK.units.target = "M1"
end)

test("text: crit marks, no + on heals, shadow, opacity, each kind's size", function()
  Clear()
  ns.db.critMarks, ns.db.healPlus, ns.db.shadow, ns.db.alpha = "stars", false, 2, 0.5
  ns.db.style.heal.scale = 2
  Fire("nameplate1", "WOUND", "CRITICAL")
  Fire("nameplate4", "HEAL")
  local crit, heal
  for _, s in ipairs(Live()) do if s.plateUnit == "nameplate1" then crit = s else heal = s end end
  assert(crit.text._text.v == "*%s*", tostring(crit.text._text.v))
  assert(heal.text._text.v == "%s", "no +")
  assert(heal.text._font[2] == 44, "heal size 200%")
  assert(crit.alpha == 0.5)
  ns.db.critMarks = "bang"
  Fire("nameplate4", "HEAL", "CRITICAL")
  local found
  for _, s in ipairs(Live()) do if s.text._text.v == "%s!" then found = true end end
  assert(found, "bang, and no + (off)")
  ns.db.critMarks, ns.db.healPlus, ns.db.shadow, ns.db.alpha, ns.db.style.heal.scale = "none", true, 0, 1, 1
end)

test("a font that's gone (a SharedMedia one, its addon removed): the game's font instead", function()
  Clear()
  ns.db.font = "Interface\\AddOns\\Gone\\gone.ttf"
  MOCK.badFonts = { [ns.db.font] = true }
  Fire("nameplate1", "WOUND")
  local f = Live()[1].text._font
  assert(f[1] == "Fonts\\FRIZQT__.TTF", tostring(f[1]))
  MOCK.badFonts = nil
  ns.db.font = "Fonts\\FRIZQT__.TTF"
end)

test("colours: your school colours; crits in their own colour", function()
  Clear()
  ns.db.schoolColor["16"] = { 0, 0, 1 }
  Fire("nameplate1", "WOUND", "", 16)
  assert(Live()[1].text._color[3] == 1 and Live()[1].text._color[1] == 0)
  Clear()
  ns.db.critOwnColor = true
  Fire("nameplate1", "WOUND", "CRITICAL", 16)
  local c = Live()[1].text._color
  assert(c[1] == ns.db.critColor[1] and c[2] == ns.db.critColor[2])
  ns.db.critOwnColor = false
  ns.db.schoolColor["16"] = { 0.5, 1, 1 }
end)

test("most at once per character: the oldest goes", function()
  Clear()
  ns.db.maxPerUnit = 3
  for i = 1, 5 do MOCK.now = MOCK.now + 0.01; Fire("nameplate1", "WOUND") end
  Fire("nameplate2", "WOUND")
  local n1 = 0
  for _, s in ipairs(Live()) do if s.plateUnit == "nameplate1" then n1 = n1 + 1 end end
  assert(n1 == 3 and #Live() == 4, n1 .. " " .. #Live())
  ns.db.maxPerUnit = 0
end)

test("travel and scatter: how far numbers go, and where they start", function()
  Clear()
  ns.db.style.hit.anim, ns.db.travel, ns.db.scatter = "verticalUp", 2, 30
  for _ = 1, 20 do Fire("nameplate1", "WOUND") end
  local spread = false
  for _, s in ipairs(Live()) do
    assert(s.dist == 150, "twice as far")
    assert(math.abs(s.x) <= 30 and math.abs(s.y - 20) <= 15)
    if s.x ~= 0 then spread = true end
  end
  assert(spread)
  ns.db.style.hit.anim, ns.db.travel, ns.db.scatter = "fountain", 1, 0
  Clear()
end)

test("layer: the numbers' frame strata follows the setting", function()
  ns.db.strata = "BACKGROUND"; D.Apply()
  assert(SiobiCombatTextFrame._strata == "BACKGROUND")
  ns.db.strata = "HIGH"; D.Apply()
end)

test("Move: dragging the box sets where your numbers start", function()
  assert(Src.ToggleMover(), "shown")
  local m = SiobiCombatTextMover
  UIParent._cx, UIParent._cy = 500, 400
  m._cx, m._cy = 620, 250
  m._scripts.OnDragStop(m)
  assert(ns.db.selfX == 120 and ns.db.selfY == -150, ns.db.selfX .. " " .. ns.db.selfY)
  assert(not Src.ToggleMover(), "hidden again")
  ns.db.selfX, ns.db.selfY = 0, -60
  Clear()
end)

-- every row the window builds, and whether it has a tooltip
local noTip = {}
do
  local Rows = ns.UI.Rows
  ns.UI.Rows = function(...)
    local R = Rows(...)
    local Row = R.Row
    R.Row = function(self, label, tip, ...)
      if label ~= "" and (tip == nil or tip == "") then noTip[#noTip + 1] = label end
      return Row(self, label, tip, ...)
    end
    return R
  end
end

local function Fire2(unit, event, flag, school) MOCK.Fire("UNIT_COMBAT", unit, event, flag or "", HIDDEN, school or 1) end

test("an enemy fighting someone else (not you): its numbers don't show", function()
  Clear()
  local plate5 = MOCK.Plate("nameplate5", "M5", true)
  local n = Src.stats.notYours
  Fire2("nameplate5", "WOUND")
  assert(#Live() == 0, "held, not shown")
  MOCK.Tick(0.2); MOCK.Tick(0.3)
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 0.1) end
  assert(#Live() == 0 and Src.stats.notYours == n + 1 and #Src.held == 0, "dropped as not yours")
end)

test("your opening hit, before the game puts you on its threat list: shown once you are", function()
  Clear()
  Fire2("nameplate5", "WOUND", "CRITICAL")
  assert(#Live() == 0)
  MOCK.threat.player.M5 = 0
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 0.05) end
  assert(#Live() == 1 and Live()[1].plateUnit == "nameplate5" and Live()[1].pop, "shown, as the crit it was")
  MOCK.threat.player.M5 = nil
end)

test("an enemy fighting your pet: shown", function()
  Clear()
  MOCK.units.pet = "PET"; MOCK.threat.pet.M5 = 1
  Fire2("nameplate5", "WOUND")
  assert(#Live() == 1)
  MOCK.units.pet = nil; MOCK.threat.pet.M5 = nil
end)

test("threat hidden by the game: shown, and counted as couldn't tell", function()
  Clear()
  local n = Src.stats.hidden
  MOCK.threatHidden = true
  Fire2("nameplate5", "WOUND")
  MOCK.threatHidden = nil
  assert(#Live() == 1 and Src.stats.hidden == n + 1)
end)

test("Only enemies fighting you off: every enemy's numbers", function()
  Clear()
  ns.db.onlyMine = false
  Fire2("nameplate5", "WOUND")
  assert(#Live() == 1)
  ns.db.onlyMine = true
  MOCK.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate5")
  Clear()
end)

test("the settings window builds, every page", function()
  local w = ns.OpenOptions()
  assert(w and SiobiCombatTextOptionsWindow, "built")
  w.Refresh()
  for i = 1, 8 do w.Select(i) end
  assert(#noTip == 0, "no tooltip: " .. table.concat(noTip, ", "))
  assert(next(ns.errors) == nil)
  for _, line in ipairs(MOCK.printed) do assert(not line:find("failed"), line) end
end)

test("the preview: samples keep coming while the window's open, and stop when it closes", function()
  Clear()
  local w = SiobiCombatTextOptionsWindow
  w._shown = true
  local n = #Live()
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 2) end
  assert(#Live() > n, "samples shown")
  Clear()
  w:Hide()
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 2) end
  assert(#Live() == 0, "none once closed")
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
