-- Siobi Combat Text's offline tests: lua5.1 tests/run.lua (from the addon's folder). The addon's
-- files, in the toc's order, on a stand-in for the game (tests/mock.lua); then the checks. What the
-- real client draws is checked in game, never claimed from these.
dofile("tests/mock.lua")
-- the game's numbers' settings (test 1-4 builds hid damage and healing: "0", their values kept)
MOCK.cvars = { floatingCombatTextCombatDamage_v2 = "0", floatingCombatTextCombatHealing_v2 = "0",
  floatingCombatTextCombatLogPeriodicSpells_v2 = "1", WorldTextScale_v2 = "1.000000", WorldTextGravity_v2 = "0.5",
  WorldTextScreenY_v2 = "0.015", classicStyleWorldText = "0" }
for k, v in pairs(MOCK.cvars) do MOCK.cvarDefaults[k] = v end
MOCK.cvarDefaults.floatingCombatTextCombatDamage_v2, MOCK.cvarDefaults.floatingCombatTextCombatHealing_v2 = "1", "1"
-- test 1's saved settings (nameplate numbers, the game's hidden; one path per kind, the crit size)
SiobiCombatTextDB = { anim = { hit = "static", crit = "fireworks", heal = "verticalDown", miss = "verticalUp", self = "fountain" },
  critScale = 2, enemyDamage = true, friendHeals = true, targetOnly = false, hideGameDamage = true, hideGameHealing = true,
  gameBefore = { floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextCombatHealing_v2 = "1" } }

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
local D, Src, G = ns.Display, ns.Source, ns.Game
local function Live()
  local list = {}
  for s in pairs(D.live) do list[#list + 1] = s end
  return list
end
local function Clear() D.ClearAll() end
local function Anchor(s) return s.frame._points[1] and s.frame._points[1][2] end
local HIDDEN = MOCK.Secret(261)
local function Fire(unit, event, flag) MOCK.Fire("UNIT_COMBAT", unit, event, flag or "", HIDDEN, 1) end

-- the world: you; a mob you target with a nameplate; a friendly player with one
local plate1 = MOCK.Plate("nameplate1", "M1", true)
MOCK.Plate("nameplate4", "F1", false)
MOCK.units.target, MOCK.units.softenemy = "M1", "M1"

test("test builds' settings: the game's damage and healing numbers back on, as they were", function()
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "1")
  assert(next(ns.db.gameBefore) == nil and ns.db.restoreGame == nil)
  assert(ns.db.version == 3 and next(ns.errors) == nil)
end)

test("test builds' settings: nameplate settings gone, the paths for you carried over", function()
  for _, k in ipairs({ "enemyDamage", "friendHeals", "targetOnly", "hideGameDamage", "hideGameHealing", "anim", "critScale" }) do
    assert(ns.db[k] == nil, k)
  end
  assert(ns.db.style.hit == nil and ns.db.style.crit == nil)
  assert(ns.db.style.selfHeal.anim == "verticalDown" and ns.db.style.selfHit.anim == "fountain")
  for k, v in pairs(ns.DEFAULTS.style) do ns.db.style[k].anim, ns.db.style[k].scale = v.anim, v.scale end -- (defaults, for the rest)
end)

test("hits and heals on other units (nameplates, target, friends) are never drawn: only the game's own show there", function()
  Clear()
  for _, u in ipairs({ "target", "nameplate1", "softenemy", "targettarget", "nameplate4" }) do
    Fire(u, "WOUND"); Fire(u, "HEAL"); Fire(u, "DODGE")
  end
  assert(#Live() == 0)
  assert(Src.stats.events == 0, "not even counted")
end)

test("a heal on you: by your character (the screen's middle), with a +, its hidden amount drawn", function()
  Clear()
  Fire("player", "HEAL")
  local l = Live()
  assert(#l == 1 and Anchor(l[1]) == UIParent)
  assert(issecretvalue(l[1].text._text) and l[1].text._text.v == "+%s")
  assert(l[1].text._color[2] == 1 and l[1].anim == "verticalUp")
end)

test("a crit heal on you: bigger and popping", function()
  Clear()
  Fire("player", "HEAL", "CRITICAL")
  local s = Live()[1]
  assert(s.scale == ns.db.otherCritScale and s.pop)
end)

test("damage and misses on you: off by default; on, by you on their own paths", function()
  Clear()
  Fire("player", "WOUND"); Fire("player", "DODGE")
  assert(#Live() == 0 and Src.stats.skipped == 2)
  ns.db.selfDamage, ns.db.selfMisses = true, true
  Fire("player", "WOUND"); Fire("player", "DODGE")
  local hit, miss
  for _, s in ipairs(Live()) do if s.text._text == "Dodge" then miss = s else hit = s end end
  assert(hit.anim == "rainfall" and hit.text._color[1] == 1 and hit.text._color[2] == 0.2)
  assert(miss and miss.anim == "verticalUp")
  ns.db.selfDamage, ns.db.selfMisses = false, false
end)

test("other events (energize...) show nothing", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "player", "ENERGIZE", "", HIDDEN, 1)
  assert(#Live() == 0)
end)

test("numbers move along their path, then go", function()
  Clear()
  Fire("player", "HEAL")
  local s = Live()[1]
  local y0 = s.frame._points[1][5]
  MOCK.Tick(0.3)
  assert(s.frame._points[1][5] ~= y0, "moved")
  MOCK.Tick(ns.db.duration)
  assert(#Live() == 0, "done after its time")
  assert(SiobiCombatTextFrame._scripts.OnUpdate == nil, "the update stops when nothing's left")
end)

test("every path runs without errors", function()
  Clear()
  for _, a in ipairs(D.ANIMS) do
    ns.db.style.selfHeal.anim = a[1]
    Fire("player", "HEAL")
    MOCK.Tick(0.1); MOCK.Tick(0.5)
  end
  ns.db.style.selfHeal.anim = "verticalUp"
  MOCK.Tick(5)
  assert(#Live() == 0 and next(ns.errors) == nil, next(ns.errors) and ns.errors[next(ns.errors)].msg)
end)

test("full numbers: BreakUpLargeNumbers instead of AbbreviateNumbers", function()
  Clear()
  ns.db.numbers = "full"
  local seen
  local real = BreakUpLargeNumbers
  BreakUpLargeNumbers = function(v) seen = true; return real(v) end
  Fire("player", "HEAL")
  BreakUpLargeNumbers = real
  ns.db.numbers = "short"
  assert(seen)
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
  for _, s in ipairs(Live()) do if s.text._text.v == "+%s" then heal = s else hit = s end end
  assert(heal.frame._points[1][4] == 50 and hit.frame._points[1][4] == -50, "heals right, damage left")
  ns.db.selfSplit, ns.db.selfDamage, ns.db.selfAnchor, ns.db.selfX, ns.db.selfY = false, false, "screen", 0, -60
  ns.db.style.selfHeal.anim, ns.db.style.selfHit.anim = "verticalUp", "rainfall"
end)

test("text: crit marks, no + on heals, shadow, opacity, each kind's size", function()
  Clear()
  ns.db.critMarks, ns.db.healPlus, ns.db.shadow, ns.db.alpha = "stars", false, 2, 0.5
  ns.db.style.selfHeal.scale = 2
  Fire("player", "HEAL", "CRITICAL")
  local s = Live()[1]
  assert(s.text._text.v == "*%s*", tostring(s.text._text.v))
  assert(s.text._font[2] == 44, "heal size 200%")
  assert(s.alpha == 0.5)
  Clear()
  ns.db.critMarks = "bang"
  Fire("player", "HEAL", "CRITICAL")
  assert(Live()[1].text._text.v == "%s!")
  ns.db.critMarks, ns.db.healPlus, ns.db.shadow, ns.db.alpha, ns.db.style.selfHeal.scale = "none", true, 0, 1, 1
end)

test("a font that's gone (a SharedMedia one, its addon removed): the game's font instead", function()
  Clear()
  ns.db.font = "Interface\\AddOns\\Gone\\gone.ttf"
  MOCK.badFonts = { [ns.db.font] = true }
  Fire("player", "HEAL")
  local f = Live()[1].text._font
  assert(f[1] == "Fonts\\FRIZQT__.TTF", tostring(f[1]))
  MOCK.badFonts = nil
  ns.db.font = "Fonts\\FRIZQT__.TTF"
end)

test("most at once: the oldest goes", function()
  Clear()
  ns.db.maxPerUnit = 3
  for _ = 1, 5 do MOCK.now = MOCK.now + 0.01; Fire("player", "HEAL") end
  assert(#Live() == 3)
  ns.db.maxPerUnit = 0
end)

test("travel and scatter: how far numbers go, and where they start", function()
  Clear()
  ns.db.travel, ns.db.scatter = 2, 30
  for _ = 1, 20 do Fire("player", "HEAL") end
  local spread = false
  for _, s in ipairs(Live()) do
    assert(s.dist == 150, "twice as far")
    assert(math.abs(s.x) <= 30 and math.abs(s.y + 60) <= 15)
    if s.x ~= 0 then spread = true end
  end
  assert(spread)
  ns.db.travel, ns.db.scatter = 1, 0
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

test("/sct test: samples by you; /sct off: nothing, and the game's numbers left as they are", function()
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("test")
  assert(#Live() == 4 and Anchor(Live()[1]) == UIParent)
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("off")
  Fire("player", "HEAL")
  assert(#Live() == 0 and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  SlashCmdList.SIOBICOMBATTEXT("on")
end)

test("the game's numbers: their font set at load (read at login), the game's own when none chosen", function()
  assert(DAMAGE_TEXT_FONT == "Fonts\\FRIZQT__.TTF")
  ns.db.gameFont = "Fonts\\ARIALN.TTF"
  G.ApplyFont()
  assert(DAMAGE_TEXT_FONT == "Fonts\\ARIALN.TTF")
  DAMAGE_TEXT_FONT, ns.db.gameFont = "Fonts\\FRIZQT__.TTF", nil
end)

test("the game's numbers back to its defaults: every one of its settings, and the font", function()
  MOCK.cvars.WorldTextGravity_v2, MOCK.cvars.WorldTextScale_v2, MOCK.cvars.floatingCombatTextCombatLogPeriodicSpells_v2 = "2", "1.80", "0"
  ns.db.gameFont = "Fonts\\ARIALN.TTF"
  G.ResetAll()
  assert(MOCK.cvars.WorldTextGravity_v2 == "0.5" and MOCK.cvars.WorldTextScale_v2 == "1.000000")
  assert(MOCK.cvars.floatingCombatTextCombatLogPeriodicSpells_v2 == "1" and ns.db.gameFont == nil)
end)

-- every row the window builds, and whether it has a tooltip
local noTip, labels, tips = {}, {}, {}
do
  local Rows = ns.UI.Rows
  ns.UI.Rows = function(...)
    local R = Rows(...)
    local Row = R.Row
    R.Row = function(self, label, tip, ...)
      if label ~= "" then labels[label] = true; tips[label] = tip end
      if label ~= "" and (tip == nil or tip == "") then noTip[#noTip + 1] = label end
      return Row(self, label, tip, ...)
    end
    return R
  end
end

test("the settings window builds, every page; every row has a tooltip", function()
  local w = ns.OpenOptions()
  assert(w and SiobiCombatTextOptionsWindow, "built")
  w.Refresh()
  for i = 1, 8 do w.Select(i) end
  assert(next(ns.errors) == nil)
  for _, line in ipairs(MOCK.printed) do assert(not line:find("failed"), line) end
  assert(#noTip == 0, "no tooltip: " .. table.concat(noTip, ", "))
  assert(labels["Gravity"] and labels["Start height"], "the game's settings it has: shown")
  assert(not labels["Grow / fade time"], "ones it doesn't have: not shown")
  local t = tips["Gravity"]
  assert(t:find("Game default: 0.5", 1, true) and t:find("Slider: 0.00 to 3.00", 1, true) and t:find("doesn't document", 1, true), t)
  assert(tips["Start height"]:find("Slider: 0.000 to 0.100", 1, true), tips["Start height"])
end)

test("a fine-tuning slider writes the game's setting", function()
  -- (the slider's set: through the game's CVar, as G.TUNE describes)
  local before = MOCK.cvars.WorldTextGravity_v2
  G.Set("WorldTextGravity_v2", string.format("%.2f", 1.25))
  assert(MOCK.cvars.WorldTextGravity_v2 == "1.25" and before ~= "1.25")
  G.ResetAll()
  assert(MOCK.cvars.WorldTextGravity_v2 == "0.5")
end)

test("/sct status: says what the game's numbers' font was set to, and what the game has", function()
  ns.db.gameFont = "Fonts\\ARIALN.TTF"; G.ApplyFont()
  local n = #MOCK.printed
  SlashCmdList.SIOBICOMBATTEXT("status")
  local said = table.concat(MOCK.printed, "\n", n + 1)
  assert(said:find("chosen Fonts\\ARIALN.TTF; set at login Fonts\\ARIALN.TTF; the game had Fonts\\FRIZQT__.TTF", 1, true), said)
  DAMAGE_TEXT_FONT, ns.db.gameFont, G.fontSet = "Fonts\\FRIZQT__.TTF", nil, nil
end)

test("the preview: samples keep coming while the window's open, and stop when it closes", function()
  Clear()
  local w = SiobiCombatTextOptionsWindow
  w._shown = true
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 2) end
  assert(#Live() > 0, "samples shown")
  Clear()
  w:Hide()
  for _, fn in ipairs(MOCK.updaters) do fn(nil, 2) end
  assert(#Live() == 0, "none once closed")
end)

test("Reset everything: defaults back", function()
  ns.db.size = 40
  ns.ResetDB()
  assert(ns.db.size == 22 and ns.db.version == 3)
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
