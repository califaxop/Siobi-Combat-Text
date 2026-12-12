-- Siobi Combat Text's offline tests: lua5.1 tests/run.lua (from the addon's folder). The addon's
-- files, in the toc's order, on a stand-in for the game (tests/mock.lua); then the checks. What the
-- real client draws is checked in game (docs/TESTING.md), never claimed from these.
dofile("tests/mock.lua")
-- the game's numbers' settings (test 1-4 builds hid damage and healing: "0", their values kept)
MOCK.cvars = { floatingCombatTextCombatDamage_v2 = "0", floatingCombatTextCombatHealing_v2 = "0",
  floatingCombatTextCombatLogPeriodicSpells_v2 = "1", floatingCombatTextPetMeleeDamage_v2 = "1",
  floatingCombatTextPetSpellDamage_v2 = "1", WorldTextScale_v2 = "1.000000", WorldTextGravity_v2 = "0.5",
  WorldTextScreenY_v2 = "0.015", classicStyleWorldText = "0" }
for k, v in pairs(MOCK.cvars) do MOCK.cvarDefaults[k] = v end
MOCK.cvarDefaults.floatingCombatTextCombatDamage_v2, MOCK.cvarDefaults.floatingCombatTextCombatHealing_v2 = "1", "1"
-- test 1's saved settings (nameplate numbers, the game's hidden; one path per kind, the crit size)
SiobiCombatTextDB = { anim = { hit = "static", crit = "fireworks", heal = "verticalDown", miss = "verticalUp", self = "fountain" },
  critScale = 2, enemyDamage = true, friendHeals = true, targetOnly = false, hideGameDamage = true, hideGameHealing = true,
  gameBefore = { floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextCombatHealing_v2 = "1" },
  gameFont = "Fonts\\MORPHEUS.TTF" }

-- the world before login: you; a mob you target with a nameplate; a friendly player with one
local plate1 = MOCK.Plate("nameplate1", "M1", true)
local plate4 = MOCK.Plate("nameplate4", "F1", false)
MOCK.units.target, MOCK.units.softenemy, MOCK.units.targettarget = "M1", "M1", "P"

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
MOCK.Fire("PLAYER_ENTERING_WORLD")
local D, Src, G, P = ns.Display, ns.Source, ns.Game, ns.Plates
local function Live()
  local list = {}
  for s in pairs(D.live) do list[#list + 1] = s end
  return list
end
local function LiveOn(anchor)
  local list = {}
  for s in pairs(D.live) do if s.anchor == anchor then list[#list + 1] = s end end
  return list
end
local function Clear() D.ClearAll() end
local function Anchor(s) return s.frame._points[1] and s.frame._points[1][2] end
local function TextAt(s) local p = s.text._points[#s.text._points]; return p[4], p[5] end
local HIDDEN = MOCK.Secret(261)
local function Fire(unit, event, flag) MOCK.Fire("UNIT_COMBAT", unit, event, flag or "", HIDDEN, 1) end
local function Ignored(why) return Src.stats.ignored[why] or 0 end
local function ModeA() ns.db.plates.mode = "all"; G.Apply() end
local function ModeB() ns.db.plates.mode = "native"; G.Apply(); D.ClearScreen("plates") end

---------------------------------------------------------------------------
-- settings
---------------------------------------------------------------------------
test("test 1's settings: the game's damage and healing numbers back on, as they were", function()
  assert(MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "1")
  assert(next(ns.db.gameBefore) == nil and ns.db.restoreGame == nil)
  assert(ns.db.version == 4 and next(ns.errors) == nil, next(ns.errors))
  assert(ns.db.look.self.heal.anim == "verticalDown" and ns.db.look.self.hit.anim == "fountain", "test 1's paths on you")
end)

test("test 2-6 settings (version 3) carried into each kind's look and the on-you settings", function()
  local keep = SiobiCombatTextDB
  SiobiCombatTextDB = { version = 3, selfHeals = true, selfDamage = true, selfMisses = false, selfAnchor = "playerframe",
    selfX = 12, selfY = 7, selfSplit = true, selfSplitGap = 90, font = "Fonts\\MORPHEUS.TTF", outline = "THICKOUTLINE",
    size = 20, shadow = 2, alpha = 0.8, duration = 2, travel = 1.5, scatter = 10, maxPerUnit = 4,
    critMarks = "stars", critPop = false, otherCritScale = 1.5, healColor = { 0, 0, 1 }, selfDamageColor = { 1, 0, 1 },
    missColor = { 0.5, 0.5, 0.5 }, gameBefore = {},
    style = { selfHeal = { anim = "fountain", scale = 2 }, selfHit = { anim = "static", scale = 1 }, selfMiss = { anim = "fireworks", scale = 0.9 } } }
  ns.LoadDB()
  local db = ns.db
  assert(db.version == 4 and db.selfHeals == nil and db.style == nil and db.font == nil)
  local c = db.self
  assert(c.heals and c.damage and not c.misses and c.anchor == "playerframe" and c.x == 12 and c.y == 7)
  assert(c.split and c.gap == 90 and c.max == 4 and c.spread == 10)
  local L = db.look.self
  assert(L.heal.anim == "fountain" and L.heal.size == 40 and L.heal.font == "Fonts\\MORPHEUS.TTF" and L.heal.color[3] == 1)
  assert(L.critHeal.size == 60 and L.critHeal.marks == "stars" and L.critHeal.pop == false)
  assert(L.hit.anim == "static" and L.hit.color[2] == 0 and L.crit.size == 30)
  assert(L.miss.anim == "fireworks" and L.miss.size == 18 and L.miss.color[1] == 0.5)
  assert(L.hit.outline == "THICKOUTLINE" and L.hit.shadow == 2 and L.hit.alpha == 0.8 and L.hit.duration == 2 and L.hit.travel == 1.5)
  assert(db.look.plates.hit.anim == "fountain" and db.plates.mode == "native", "nameplates: defaults, the game's own")
  SiobiCombatTextDB = keep; ns.LoadDB()
end)

test("0.2.0 tests 1-5: a look per miss word, dropped (one Misses look now)", function()
  ns.db.look.self.dodge = { size = 50 }; ns.db.look.plates.avoid = { size = 50 }
  ns.LoadDB()
  assert(ns.db.look.self.dodge == nil and ns.db.look.plates.avoid == nil and ns.db.look.self.miss)
end)

---------------------------------------------------------------------------
-- on you
---------------------------------------------------------------------------
test("a heal on you: by your character (the screen's middle), with a +, its hidden amount drawn", function()
  Clear()
  ns.db.look.self.heal.anim = "verticalUp"
  Fire("player", "HEAL")
  local l = Live()
  assert(#l == 1 and Anchor(l[1]) == UIParent)
  assert(issecretvalue(l[1].text._text) and l[1].text._text.v == "+%s")
  assert(l[1].text._color[2] == 1 and l[1].anim == "verticalUp" and l[1].cat == "heal")
end)

test("a crit heal on you: its own size, popping", function()
  Clear()
  Fire("player", "HEAL", "CRITICAL")
  local s = Live()[1]
  assert(s.cat == "critHeal" and s.pop and s.text._font[2] == ns.db.look.self.critHeal.size)
end)

test("damage and misses on you: off by default; on, every miss word one kind (Misses), each its own word", function()
  Clear()
  local before = Ignored("on you: off in settings")
  Fire("player", "WOUND"); Fire("player", "DODGE")
  assert(#Live() == 0 and Ignored("on you: off in settings") == before + 2)
  ns.db.self.damage, ns.db.self.misses = true, true
  Fire("player", "WOUND"); Fire("player", "DODGE"); Fire("player", "PARRY"); Fire("player", "WOUND", "CRUSHING")
  local cats, words = {}, {}
  for _, s in ipairs(Live()) do cats[s.cat] = (cats[s.cat] or 0) + 1; if s.cat == "miss" then words[s.text._text] = true end end
  assert(cats.hit == 1 and cats.crit == 1 and cats.miss == 2, "crushing is a crit")
  assert(words.Dodge and words.Parry)
  ns.db.self.damage, ns.db.self.misses = false, false
end)

test("events that aren't numbers, and hidden event names, show nothing", function()
  Clear()
  MOCK.Fire("UNIT_COMBAT", "player", "ENERGIZE", "", HIDDEN, 1)
  MOCK.Fire("UNIT_COMBAT", "player", MOCK.Secret("HEAL"), "", HIDDEN, 1)
  assert(#Live() == 0 and Ignored("not a number (ENERGIZE)") == 1 and Ignored("event or flag hidden") == 1)
end)

test("numbers move along their path (only the text moves; the frame's anchored once), then go", function()
  Clear()
  Fire("player", "HEAL")
  local s = Live()[1]
  local _, y0 = TextAt(s)
  MOCK.Tick(0.3)
  local _, y1 = TextAt(s)
  assert(y1 ~= y0, "moved")
  assert(#s.frame._points == 1, "anchored once")
  MOCK.Tick(ns.db.look.self.heal.duration)
  assert(#Live() == 0, "done after its time")
  assert(SiobiCombatTextFrame._scripts.OnUpdate == nil, "the update stops when nothing's left")
end)

test("every path runs without errors", function()
  Clear()
  for _, a in ipairs(D.ANIMS) do
    ns.db.look.self.heal.anim = a[1]
    Fire("player", "HEAL")
    MOCK.Tick(0.1); MOCK.Tick(0.5)
  end
  ns.db.look.self.heal.anim = "verticalUp"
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

test("on you: the player frame's top when chosen (the screen when it's hidden); heals and damage split apart", function()
  Clear()
  local c = ns.db.self
  c.damage, c.anchor, c.x, c.y = true, "playerframe", 0, 10
  ns.db.look.self.heal.anim, ns.db.look.self.hit.anim = "static", "static"
  Fire("player", "HEAL")
  local s = Live()[1]
  local pt = s.frame._points[1]
  local _, ty = TextAt(s)
  assert(pt[2] == PlayerFrame and pt[3] == "TOP" and ty == 10)
  Clear(); PlayerFrame:Hide()
  Fire("player", "HEAL")
  assert(Anchor(Live()[1]) == UIParent, "player frame hidden: by your character")
  PlayerFrame:Show()
  Clear()
  c.split, c.gap = true, 100
  Fire("player", "HEAL"); Fire("player", "WOUND")
  local heal, hit
  for _, x in ipairs(Live()) do if x.cat == "heal" then heal = x else hit = x end end
  assert(TextAt(heal) == 50 and TextAt(hit) == -50, "heals right, damage left")
  c.split, c.damage, c.anchor, c.x, c.y = false, false, "screen", 0, -60
  ns.db.look.self.heal.anim, ns.db.look.self.hit.anim = "verticalUp", "rainfall"
end)

test("each kind's look: marks, no + on heals, shadow, opacity, size, start offset", function()
  Clear()
  local L = ns.db.look.self
  ns.db.healPlus, L.critHeal.marks, L.critHeal.shadow, L.critHeal.alpha, L.critHeal.size = false, "stars", 2, 0.5, 44
  L.critHeal.x, L.critHeal.y, L.critHeal.anim = 15, 5, "static"
  Fire("player", "HEAL", "CRITICAL")
  local s = Live()[1]
  assert(s.text._text.v == "*%s*", tostring(s.text._text.v))
  assert(s.text._font[2] == 44 and s.alpha == 0.5)
  assert(s.x == 15 and s.y == -55, s.x .. " " .. s.y)
  Clear()
  L.critHeal.marks = "bang"
  Fire("player", "HEAL", "CRITICAL")
  assert(Live()[1].text._text.v == "%s!")
  ns.db.healPlus = true
  L.critHeal = ns.Looks("self").critHeal
end)

test("a font that's gone (a SharedMedia one, its addon removed): the game's font instead", function()
  Clear()
  local L = ns.db.look.self.heal
  L.font = "Interface\\AddOns\\Gone\\gone.ttf"
  MOCK.badFonts = { [L.font] = true }
  Fire("player", "HEAL")
  local f = Live()[1].text._font
  assert(f[1] == "Fonts\\FRIZQT__.TTF", tostring(f[1]))
  MOCK.badFonts = nil
  L.font = "Fonts\\FRIZQT__.TTF"
end)

test("most at once by you: the oldest goes", function()
  Clear()
  ns.db.self.max = 3
  for _ = 1, 5 do MOCK.now = MOCK.now + 0.01; Fire("player", "HEAL") end
  assert(#Live() == 3)
  ns.db.self.max = 0
end)

test("travel and scatter on you: how far numbers go, and where they start", function()
  Clear()
  ns.db.look.self.heal.travel, ns.db.self.spread = 2, 30
  for _ = 1, 20 do Fire("player", "HEAL") end
  local spread = false
  for _, s in ipairs(Live()) do
    assert(s.dist == 150, "twice as far")
    assert(math.abs(s.x) <= 30 and math.abs(s.y + 60) <= 15)
    if s.x ~= 0 then spread = true end
  end
  assert(spread)
  ns.db.look.self.heal.travel, ns.db.self.spread = 1, 0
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
  assert(ns.db.self.x == 120 and ns.db.self.y == -150, ns.db.self.x .. " " .. ns.db.self.y)
  assert(not Src.ToggleMover(), "hidden again")
  ns.db.self.x, ns.db.self.y = 0, -60
  Clear()
end)

---------------------------------------------------------------------------
-- over nameplates
---------------------------------------------------------------------------
test("nameplate manager: started, the plates already there found", function()
  assert(P.ready and P.Count() == 2 and P.api.GetNamePlateForUnit and P.api.GetNamePlates)
end)

test("mode B (the default): nothing drawn over nameplates; other tokens never drawn", function()
  Clear()
  assert(ns.db.plates.mode == "native")
  local b = Ignored("nameplates: Blizzard (Default) (mode B)")
  Fire("nameplate1", "WOUND"); Fire("nameplate4", "HEAL")
  Fire("target", "WOUND"); Fire("softenemy", "WOUND"); Fire("targettarget", "HEAL")
  assert(#Live() == 0)
  assert(Ignored("nameplates: Blizzard (Default) (mode B)") == b + 2)
  assert(Ignored("same hit under another token (target)") >= 1 and Ignored("same hit under another token (softenemy)") >= 1)
end)

test("mode A: a hit over its nameplate (top, anchored to the plate), drawn once though it came as target too", function()
  Clear(); ModeA()
  Fire("nameplate1", "WOUND"); Fire("target", "WOUND"); Fire("softenemy", "WOUND")
  local l = Live()
  assert(#l == 1, #l)
  local s = l[1]
  assert(Anchor(s) == plate1 and s.frame._points[1][3] == "TOP" and s.unit == "nameplate1" and s.gen)
  assert(s.cat == "hit" and issecretvalue(s.text._text) and s.text._text.v == "%s")
end)

test("mode A: crits, heals and misses their own kinds; friends off by default", function()
  Clear()
  Fire("nameplate1", "WOUND", "CRITICAL"); Fire("nameplate1", "DODGE"); Fire("nameplate1", "BLOCK", "BLOCK")
  local cats, n = {}, 0
  for _, s in ipairs(Live()) do cats[s.cat] = s; if s.cat == "miss" then n = n + 1 end end
  assert(cats.crit and cats.crit.pop and n == 2)
  local b = Ignored("nameplates: friends off")
  Fire("nameplate4", "HEAL")
  assert(Ignored("nameplates: friends off") == b + 1 and #LiveOn(plate4) == 0)
  ns.db.plates.friends = true
  Fire("nameplate4", "HEAL", "CRITICAL")
  local h = LiveOn(plate4)[1]
  assert(h and h.cat == "critHeal" and h.text._text.v == "+%s")
end)

test("a plate's removal releases its numbers at once", function()
  Clear()
  Fire("nameplate1", "WOUND"); Fire("nameplate1", "WOUND"); Fire("nameplate4", "HEAL")
  assert(#LiveOn(plate1) == 2)
  MOCK.Unplate("nameplate1")
  MOCK.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
  assert(#LiveOn(plate1) == 0 and #LiveOn(plate4) == 1)
  assert(D.groups["nameplate1"] == nil)
end)

test("a token reused by another unit (the game's frame reused too): the new unit never gets the old numbers", function()
  Clear()
  -- nameplate1 comes back for mob M2, on the same plate frame
  MOCK.Plate("nameplate1", "M2", true, plate1)
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  local _, g1 = P.Resolve("nameplate1")
  Fire("nameplate1", "WOUND")
  local s = LiveOn(plate1)[1]
  assert(s.gen == g1)
  -- removed and added again for M3 between frames: the old number goes before the next frame draws
  MOCK.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
  MOCK.Plate("nameplate1", "M3", true, plate1)
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(#LiveOn(plate1) == 0, "released")
  Fire("nameplate1", "WOUND")
  local _, g2 = P.Resolve("nameplate1")
  assert(g2 > g1 and LiveOn(plate1)[1].gen == g2)
end)

test("added again with no removal in between: the old mapping and its numbers released first", function()
  Clear()
  Fire("nameplate1", "WOUND")
  local before = P.stats.readded
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(#LiveOn(plate1) == 0 and P.stats.readded == before + 1)
end)

test("a token's plate changed without the events saying so: found on the next event, old numbers gone", function()
  Clear()
  Fire("nameplate1", "WOUND")
  local other = MOCK.obj("Plate_other")
  MOCK.Plate("nameplate1", "M4", true, other)
  local before = P.stats.recycled
  Fire("nameplate1", "WOUND")
  assert(#LiveOn(plate1) == 0 and #LiveOn(other) == 1 and P.stats.recycled == before + 1)
  -- back to plate1 for the tests after
  MOCK.Plate("nameplate1", "M1", true, plate1)
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  Clear()
end)

test("every frame: a number whose plate isn't its own any more, or is hidden, is released", function()
  Clear()
  Fire("nameplate1", "WOUND")
  local s = LiveOn(plate1)[1]
  s.gen = s.gen - 1 -- (as if made for the unit this token meant before)
  MOCK.Tick(0.05)
  assert(#LiveOn(plate1) == 0, "stale: released")
  Fire("nameplate1", "WOUND")
  plate1:Hide()
  MOCK.Tick(0.05)
  assert(#LiveOn(plate1) == 0 and D.stats.hidden >= 1, "hidden plate: released")
  plate1:Show()
end)

test("forbidden plates (friendly ones in instances) aren't drawn on", function()
  Clear()
  plate4._forbidden = true
  local b = Ignored("no nameplate to draw on")
  Fire("nameplate4", "HEAL")
  assert(#Live() == 0 and Ignored("no nameplate to draw on") == b + 1)
  plate4._forbidden = nil
end)

test("after a loading screen: plate numbers released, plates found again", function()
  Clear()
  Fire("nameplate1", "WOUND")
  MOCK.Fire("PLAYER_ENTERING_WORLD")
  assert(#LiveOn(plate1) == 0 and P.Count() == 2)
end)

test("which units: only your target; hidden answers show only when they wouldn't matter", function()
  Clear()
  local p = ns.db.plates
  MOCK.Plate("nameplate2", "M2", true)
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
  p.others = false
  Fire("nameplate1", "WOUND"); Fire("nameplate2", "WOUND")
  assert(#LiveOn(plate1) == 1 and #Live() == 1, "only the target's")
  p.others = true
  -- the game hides whether it's an enemy
  local real = UnitCanAttack
  UnitCanAttack = function() return MOCK.Secret(true) end
  Clear()
  local b = Ignored("nameplates: couldn't tell enemy or friend")
  p.friends = false
  Fire("nameplate2", "WOUND")
  assert(#Live() == 0 and Ignored("nameplates: couldn't tell enemy or friend") == b + 1, "unknown: not drawn")
  p.friends = true
  Fire("nameplate2", "WOUND")
  assert(#Live() == 1, "both on: the answer doesn't matter")
  UnitCanAttack = real
  p.friends = false
  MOCK.Unplate("nameplate2"); MOCK.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
end)

test("what shows: damage, healing, crits and misses each switch off", function()
  Clear()
  local p = ns.db.plates
  p.crits, p.misses = false, false
  Fire("nameplate1", "WOUND", "CRITICAL"); Fire("nameplate1", "PARRY")
  assert(#Live() == 0)
  p.crits, p.misses, p.damage = true, true, false
  Fire("nameplate1", "WOUND")
  assert(#Live() == 0)
  p.damage = true
end)

test("limits per plate: all, damage, heals; over a limit the oldest goes, or the new one's skipped", function()
  Clear()
  local p = ns.db.plates
  ns.db.look.plates.hit.anim = "static"
  p.perPlate = 3
  for _ = 1, 5 do MOCK.now = MOCK.now + 0.01; Fire("nameplate1", "WOUND") end
  assert(#LiveOn(plate1) == 3)
  Clear()
  p.perPlate, p.perPlateDamage = 0, 2
  Fire("nameplate1", "DODGE")
  for _ = 1, 4 do MOCK.now = MOCK.now + 0.01; Fire("nameplate1", "WOUND") end
  assert(#LiveOn(plate1) == 3, "2 damage + the dodge")
  Clear()
  p.perPlateDamage, p.overflow = 2, "skip"
  local first
  for i = 1, 4 do MOCK.now = MOCK.now + 0.01; Fire("nameplate1", "WOUND"); if i == 1 then first = LiveOn(plate1)[1] end end
  assert(#LiveOn(plate1) == 2 and D.live[first], "the first ones kept, the new ones skipped")
  p.perPlateDamage, p.overflow, p.perPlate = 0, "oldest", 6
  ns.db.look.plates.hit.anim = "fountain"
end)

test("the global limit counts every number, on you and over nameplates", function()
  Clear()
  ns.db.maxTotal = 10
  ns.db.plates.perPlate = 0
  for _ = 1, 8 do MOCK.now = MOCK.now + 0.01; Fire("nameplate1", "WOUND") end
  for _ = 1, 8 do MOCK.now = MOCK.now + 0.01; Fire("player", "HEAL") end
  assert(#Live() == 10)
  ns.db.maxTotal, ns.db.plates.perPlate = 60, 6
end)

test("merge rapid hits: one number with a count (only the count is ever added, never the amounts)", function()
  Clear()
  local p = ns.db.plates
  p.merge, p.mergeWindow = true, 0.4
  Fire("nameplate1", "WOUND"); MOCK.now = MOCK.now + 0.1; Fire("nameplate1", "WOUND"); MOCK.now = MOCK.now + 0.1
  Fire("nameplate1", "WOUND")
  local l = LiveOn(plate1)
  assert(#l == 1 and l[1].count == 3 and l[1].text._text.v == "%s x%d", tostring(l[1].text._text.v))
  MOCK.now = MOCK.now + 1
  Fire("nameplate1", "WOUND")
  assert(#LiveOn(plate1) == 2, "too late to merge: its own number")
  p.merge = false
end)

test("lanes: each new number on a plate takes the next lane", function()
  Clear()
  local p = ns.db.plates
  p.spread, p.spreadPx = "lanes", 20
  for _ = 1, 3 do Fire("nameplate1", "WOUND") end
  local xs = {}
  for _, s in ipairs(LiveOn(plate1)) do xs[#xs + 1] = s.x end
  table.sort(xs)
  assert(xs[1] == -20 and xs[2] == 0 and xs[3] == 20, table.concat(xs, ","))
  p.spread = "scatter"
end)

test("placement on the plate: its point and offsets; heals apart", function()
  Clear()
  local p = ns.db.plates
  p.point, p.x, p.y, p.spreadPx, p.friends, p.separate, p.healX, p.healY = "BOTTOM", 5, -4, 0, true, true, 30, 10
  Fire("nameplate1", "WOUND"); Fire("nameplate4", "HEAL")
  local hit, heal = LiveOn(plate1)[1], LiveOn(plate4)[1]
  assert(hit.frame._points[1][3] == "BOTTOM" and hit.x == 5 and hit.y == -4)
  assert(heal.x == 35 and heal.y == 6)
  p.point, p.x, p.y, p.spreadPx, p.friends, p.separate = "TOP", 0, 8, 20, false, false
end)

test("preview (mode A): samples over your target's nameplate, out of combat", function()
  Clear()
  local r = Src.Test()
  assert(r == true and #LiveOn(plate1) == 4 and #LiveOn(UIParent) == 4, tostring(r) .. " " .. #LiveOn(plate1) .. " " .. #LiveOn(UIParent) .. " " .. tostring(P.TargetToken()))
  Clear()
end)

---------------------------------------------------------------------------
-- the game's own numbers
---------------------------------------------------------------------------
test("mode A switches the game's damage and healing numbers off, keeping what they were", function()
  assert(G.IsHidden(), "on since ModeA()")
  for _, n in ipairs(G.HIDE) do assert(MOCK.cvars[n] == "0", n) end
  assert(ns.db.gameBefore.floatingCombatTextCombatDamage_v2 == "1")
end)

test("back to mode B: given back as they were", function()
  ns.db.gameBefore.floatingCombatTextCombatLogPeriodicSpells_v2 = "0" -- (as if the user had it off before)
  ModeB()
  assert(not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "1")
  assert(MOCK.cvars.floatingCombatTextCombatLogPeriodicSpells_v2 == "0" and next(ns.db.gameBefore) == nil)
  MOCK.cvars.floatingCombatTextCombatLogPeriodicSpells_v2 = "1"
end)

test("never switched off in combat: it waits for combat to end", function()
  MOCK.combat = true
  ModeA()
  assert(not G.IsHidden() and G.pending and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  MOCK.combat = false
  MOCK.Fire("PLAYER_REGEN_ENABLED")
  assert(G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "0")
end)

test("not switched off with 'Hide the game's numbers' off, nor before the plates and drawing are checked", function()
  ns.db.plates.hideNative = false; G.Apply()
  assert(not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  ns.db.plates.hideNative = true
  P.ready = false; G.Apply()
  assert(not G.IsHidden(), "plates not ready")
  P.ready = true; D.selfTest = false; G.Apply()
  assert(not G.IsHidden(), "test draw failed")
  D.selfTest = true; G.Apply()
  assert(G.IsHidden())
end)

test("while held off, the game's switches set what they'll get back", function()
  local w = G.UserOn("floatingCombatTextCombatHealing_v2")
  assert(w == true and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0")
  G.UserSet("floatingCombatTextCombatHealing_v2", "0")
  assert(MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0" and ns.db.gameBefore.floatingCombatTextCombatHealing_v2 == "0")
  G.ResetAll()
  assert(ns.db.gameBefore.floatingCombatTextCombatHealing_v2 == "1" and MOCK.cvars.floatingCombatTextCombatHealing_v2 == "0", "defaults: kept for later")
end)

test("logging out gives them back (so they're on if SCT is disabled); logging in switches them off again", function()
  MOCK.Fire("PLAYER_LOGOUT")
  assert(not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  G.Apply()
  assert(G.IsHidden())
end)

test("/sct off: none of Siobi's numbers, and the game's own back", function()
  Clear()
  SlashCmdList.SIOBICOMBATTEXT("off")
  Fire("player", "HEAL"); Fire("nameplate1", "WOUND")
  assert(#Live() == 0 and not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  SlashCmdList.SIOBICOMBATTEXT("on")
  assert(G.IsHidden())
end)

test("Reset everything while they're held off: still given back (the note that they were is kept)", function()
  ns.ResetDB()
  assert(ns.db.nativeHidden and ns.db.plates.mode == "native")
  G.Apply()
  assert(not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  ModeA()
end)

test("5 failed draws over nameplates: the game's numbers come back, and stay until /reload", function()
  Clear()
  local real = MOCK.methods.SetFormattedText
  MOCK.methods.SetFormattedText = function() error("can't") end
  for _ = 1, 5 do Fire("nameplate1", "WOUND") end
  MOCK.methods.SetFormattedText = real
  assert(G.gaveUp and not G.IsHidden() and MOCK.cvars.floatingCombatTextCombatDamage_v2 == "1")
  G.Apply()
  assert(not G.IsHidden(), "stays given back")
  G.gaveUp = nil; D.stats.plateFailed = 0
  G.Apply()
end)

test("the game's numbers' font: set at load, again after loading; left to EllesmereUI's; the game's kept if it can't load it", function()
  assert(DAMAGE_TEXT_FONT == "Fonts\\MORPHEUS.TTF" and G.font.state == "set", "test 1's choice, set at load")
  assert(G.fontDefault == "Fonts\\FRIZQT__.TTF")
  ns.db.gameFont = "Fonts\\MORPHEUS.TTF"
  DAMAGE_TEXT_FONT = "x"
  MOCK.Fire("PLAYER_ENTERING_WORLD")
  assert(DAMAGE_TEXT_FONT == "Fonts\\MORPHEUS.TTF", "after the loading screen, again")
  -- EllesmereUI has a Combat Text Font: Siobi leaves it alone
  EllesmereUIDB = { fctFont = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Exo.otf" }
  DAMAGE_TEXT_FONT = "EUI's"
  G.ApplyFont()
  assert(DAMAGE_TEXT_FONT == "EUI's" and G.font.state == "ellesmere")
  EllesmereUIDB = nil
  -- a font the game can't load (checked on its own CombatTextFont): the game's own instead
  CombatTextFont = MOCK.obj()
  CombatTextFont.SetFont = function(_, path) if path:find("Gone") then error("RequiresValidFontAsset") end end
  ns.db.gameFont = "Interface\\AddOns\\Gone\\gone.ttf"
  G.ApplyFont()
  assert(DAMAGE_TEXT_FONT == "Fonts\\FRIZQT__.TTF" and G.font.state == "rejected")
  CombatTextFont = nil
  ns.db.gameFont = "Fonts\\ARIALN.TTF"; G.ApplyFont(); assert(DAMAGE_TEXT_FONT == "Fonts\\ARIALN.TTF")
  ns.db.gameFont = nil; G.ApplyFont()
  assert(G.font.state == "none" and DAMAGE_TEXT_FONT == "Fonts\\FRIZQT__.TTF", "back to the game's own")
  DAMAGE_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
end)

test("the game's numbers back to its defaults: its tuning settings, and the font", function()
  MOCK.cvars.WorldTextGravity_v2, MOCK.cvars.WorldTextScale_v2 = "2", "1.80"
  ns.db.gameFont = "Fonts\\ARIALN.TTF"
  G.ResetAll()
  assert(MOCK.cvars.WorldTextGravity_v2 == "0.5" and MOCK.cvars.WorldTextScale_v2 == "1.000000" and ns.db.gameFont == nil)
end)

---------------------------------------------------------------------------
-- the window, status, the files
---------------------------------------------------------------------------
-- every row the window builds, and whether it has a tooltip
local noTip, labels, tips, sections = {}, {}, {}, {}
do
  local Rows = ns.UI.Rows
  ns.UI.Rows = function(...)
    local R = Rows(...)
    local Row, Section = R.Row, R.Section
    R.Section = function(self, title) sections[title] = (sections[title] or 0) + 1; return Section(self, title) end
    R.Row = function(self, label, tip, ...)
      if label ~= "" then labels[label] = (labels[label] or 0) + 1; tips[label] = tip end
      if label ~= "" and (tip == nil or tip == "") then noTip[#noTip + 1] = label end
      return Row(self, label, tip, ...)
    end
    return R
  end
end

test("a slider's box shows its value exactly (0.040 isn't 0), and leaving it changes nothing", function()
  local UI, lastEdit = ns.UI, nil
  local cf = CreateFrame
  CreateFrame = function(kind, ...) local f = cf(kind, ...); if kind == "EditBox" then lastEdit = f end; return f end
  local v = 0.04
  UI.Slider(MOCK.obj(), 250, 0, 0.1, 0.001, { function() return v end, function(x) v = x end }, tostring, nil, 1).Refresh()
  assert(lastEdit and lastEdit._text == "0.04", tostring(lastEdit and lastEdit._text))
  lastEdit._scripts.OnEditFocusLost(lastEdit)
  assert(math.abs(v - 0.04) < 1e-9, "unchanged: " .. v)
  local p = 0.5
  UI.Slider(MOCK.obj(), 250, 0.2, 1, 0.05, { function() return p end, function(x) p = x end }, tostring, nil, 100).Refresh()
  assert(lastEdit._text == "50", lastEdit._text)
  CreateFrame = cf
end)

test("Fine tuning: start heights below 0, gravity past 3; a value the game won't take is said in chat", function()
  local by = {}
  for _, t in ipairs(ns.Game.TUNE) do by[t[1]] = t end
  assert(by.WorldTextScreenY_v2[3] < 0 and by.WorldTextCritScreenY_v2[3] < 0 and by.WorldTextGravity_v2[4] > 3)
  -- the sliders' setters, caught as the page is built (the game here refuses below 0)
  local setters, cb = {}, nil
  local cf = CreateFrame
  CreateFrame = function(kind, name, parent, tmpl, ...)
    local f = cf(kind, name, parent, tmpl, ...)
    if tmpl == "MinimalSliderWithSteppersTemplate" then
      f.RegisterCallback = function(_, _, fn) setters[#setters + 1] = fn end
    end
    return f
  end
  tuneSetters = setters
  _G.__restoreCF = function() CreateFrame = cf end
end)

local strings = {} -- (the settings window's text, as it's made)
test("the settings window builds, every page; every row has a tooltip", function()
  ns.db.gameFont = "Fonts\\MORPHEUS.TTF" -- (a font chosen for the game's numbers: test 1's error)
  MOCK.methods.CreateFontString = function() local fs = MOCK.obj(); strings[#strings + 1] = fs; return fs end
  local w = ns.OpenOptions()
  MOCK.methods.CreateFontString = nil
  if __restoreCF then __restoreCF() end
  assert(w and SiobiCombatTextOptionsWindow, "built")
  w.Refresh()
  for i = 1, 10 do w.Select(i) end
  assert(next(ns.errors) == nil, next(ns.errors))
  for _, line in ipairs(MOCK.printed) do assert(not line:find("failed"), line) end
  assert(#noTip == 0, "no tooltip: " .. table.concat(noTip, ", "))
  for _, l in ipairs({ "Numbers over nameplates", "Hide Blizzard's numbers meanwhile", "Merge rapid hits",
    "Most damage", "Heals start apart from damage", "Gravity" }) do assert(labels[l], l) end
  assert(tips["Numbers over nameplates"]:find("other players", 1, true), "Everyone's: says others' show")
  -- the Styles pages: every kind, on you and over nameplates, all its settings in view at once
  assert(#ns.CATS == 5)
  for _, c in ipairs(ns.CATS) do assert(sections[c[2]] == 2, c[2]) end
  for _, l in ipairs({ "Font", "Size", "Colour", "Outline", "Shadow", "Opacity", "Path", "Time on screen", "Travel",
    "Start across", "Start up", "Copy this look to every kind", "Back to its default", "Preview" }) do
    assert(labels[l] == ((l == "Size" or l == "Font" or l == "Preview") and 11 or 10), l .. " " .. tostring(labels[l])) -- (5 kinds x 2 pages; Size, Font, Preview: Blizzard's page has one too)
  end
  assert(labels["Pop"] == 4 and labels["Marks"] == 4, "crits only")
end)

test("the previews: each kind's look, and the game's numbers' font; changes show at once", function()
  local function find(text) for _, fs in ipairs(strings) do if fs._text == text then return fs end end end
  local crit = find("*2,468*") or find("2,468!") or find("2,468")
  assert(crit and crit._font and crit._color, "a crit sample, styled")
  local game = find("1,234  5,678  Dodge")
  assert(game and game._font[1] == "Fonts\\MORPHEUS.TTF", "the game's numbers' font chosen")
  -- a change on the page shows in its preview straight away
  ns.db.look.self.miss.font, ns.db.look.self.miss.size = "Fonts\\ARIALN.TTF", 60
  SiobiCombatTextOptionsWindow.Refresh()
  local n = 0
  for _, fs in ipairs(strings) do
    if fs._text == "Dodge" and fs._font[1] == "Fonts\\ARIALN.TTF" then n = n + 1; assert(fs._font[2] == 36, "capped at 36 here") end
  end
  assert(n == 1, "on you only, not over nameplates")
  -- EllesmereUI's Combat Text Font, when it's set
  EllesmereUIDB = { fctFont = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Exo.otf" }
  SiobiCombatTextOptionsWindow.Refresh()
  assert(game._font[1]:find("Exo", 1, true))
  EllesmereUIDB = nil
  ns.db.gameFont = nil; SiobiCombatTextOptionsWindow.Refresh()
  assert(game._font[1] == "Fonts\\FRIZQT__.TTF", "the game's own")
  ns.db.look.self.miss = ns.Looks("self").miss
end)

test("Fine tuning: the game refusing a value is said in chat, once", function()
  local sv = SetCVar
  SetCVar = function(n, v) if tonumber(v) and tonumber(v) < 0 then return end; sv(n, v) end
  MOCK.cvars.WorldTextScreenY_v2 = "0.015"
  local n, hit = #MOCK.printed, 0
  for _, fn in ipairs(tuneSetters) do fn(nil, -0.02) end -- (every Fine tuning slider, and the rest)
  for _, fn in ipairs(tuneSetters) do fn(nil, -0.02) end -- (again: not said twice)
  for i = n + 1, #MOCK.printed do if MOCK.printed[i]:find("didn't take -0.020 for Start height:", 1, true) then hit = hit + 1 end end
  assert(hit == 1, "said once: " .. hit .. "\n" .. table.concat(MOCK.printed, "\n", n + 1))
  SetCVar = sv
  MOCK.cvars.WorldTextScreenY_v2 = "0.015"
end)

test("Numbers over nameplates: Blizzard (Default) or Siobi; Siobi's warning (ALL numbers) or Blizzard's tuning note, one at a time", function()
  local function find(part) for _, fs in ipairs(strings) do if type(fs._text) == "string" and fs._text:find(part, 1, true) then return fs end end end
  local warn, tune = find("Siobi shows ALL numbers"), find("Blizzard Combat Text Tuning page")
  assert(warn and tune, "both notes made")
  local was = ns.db.plates.mode
  ns.db.plates.mode = "native"; SiobiCombatTextOptionsWindow.Refresh()
  assert(tune._shown ~= false and warn._shown == false, "Blizzard: the tuning note")
  ns.db.plates.mode = "all"; SiobiCombatTextOptionsWindow.Refresh()
  assert(warn._shown ~= false and tune._shown == false, "Siobi: the warning")
  ns.db.plates.mode = was; SiobiCombatTextOptionsWindow.Refresh()
  local src = io.open("Options.lua"):read("*a")
  assert(src:find('{ "native", "Blizzard (Default)" }, { "all", "Siobi" }', 1, true))
end)

test("/sct cvars: the client's own list of combat-text settings, new ones marked; says so when there's no list", function()
  local n = #MOCK.printed
  SlashCmdList.SIOBICOMBATTEXT("cvars")
  assert(MOCK.printed[#MOCK.printed]:find("doesn't list", 1, true))
  MOCK.cvars.WorldTextLifetimeTest_v2 = "2"
  C_Console = { GetAllCommands = function() return { { command = "WorldTextScreenY_v2" }, { command = "WorldTextLifetimeTest_v2" },
    { command = "nameplateMaxDistance" }, { command = "WorldTextGone" } } end }
  n = #MOCK.printed
  SlashCmdList.SIOBICOMBATTEXT("cvars")
  local said = table.concat(MOCK.printed, "\n", n + 1)
  assert(said:find("(2;", 1, true) and said:find("* WorldTextLifetimeTest_v2 = 2", 1, true) and said:find("  WorldTextScreenY_v2 = ", 1, true), said)
  assert(not said:find("nameplateMaxDistance", 1, true))
  C_Console, MOCK.cvars.WorldTextLifetimeTest_v2 = nil, nil
end)

test("its tab in the settings windows: its own logo (the toc's), a file that's there", function()
  local e
  for _, x in ipairs(CalifaxOPAddons) do if x.key == "Siobi Combat Text" then e = x end end
  local toc = io.open("SiobiCombatText.toc"):read("*a")
  assert(e and e.icon == toc:match("## IconTexture: ([^\r\n]+)"), tostring(e and e.icon))
  assert(io.open((e.icon:gsub("^Interface\\AddOns\\SiobiCombatText\\", ""):gsub("\\", "/")) .. ".tga"), "the file")
end)

test("/sct status: every diagnostic, and never a hidden value", function()
  local n = #MOCK.printed
  SlashCmdList.SIOBICOMBATTEXT("status")
  local said = table.concat(MOCK.printed, "\n", n + 1)
  for _, want in ipairs({ "events received", "not drawn:", "nameplates: tracked", "numbers: on screen", "in the pool",
    "drawing failures", "client has:", "GetNamePlateForUnit yes", "Blizzard's numbers:", "School field" }) do
    assert(said:find(want, 1, true), want .. "\n" .. said)
  end
  assert(not said:find("table:", 1, true), "a hidden value was printed")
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

test("the pool: numbers are reused, not made per event", function()
  Clear()
  local _, _, made = D.Counts()
  for _ = 1, 30 do Fire("player", "HEAL"); MOCK.Tick(2) end
  local _, pooled, made2 = D.Counts()
  assert(made2 - made <= 1 and pooled >= 1, made .. " " .. made2)
end)

test("0.2.2: Bugs & Feedback: the button, /sct report, the report line and its counters", function()
  local shown
  local real = ns.UI.ShowBugReport
  ns.UI.ShowBugReport = function(cfg, kind) shown = cfg; return true end
  SlashCmdList.SIOBICOMBATTEXT("report")
  assert(shown and shown.repo:find("siobi%-combat%-text/issues/new") and shown.title == "Siobi Combat Text Bugs & Feedback", "the report window")
  local line, stats = shown.build()
  assert(line:find("^Siobi Combat Text; client ") and line:find("Nameplates:", 1, true), line)
  assert(#stats == 6 and stats[1][2] == "Numbers", "six counters")
  ns.UI.ShowBugReport = real
  local src = io.open("Options.lua"):read("*a")
  assert(src:find("bug = function() ns.ShowBugReport() end", 1, true), "the settings window's Bugs & Feedback button")
  assert(io.open(".github/ISSUE_TEMPLATE/bug_report.yml") and io.open(".github/ISSUE_TEMPLATE/feature_request.yml"), "the forms it links to")
end)

test("the toc lists every addon file, and the licence notices are there", function()
  local listed = {}
  for line in io.lines("SiobiCombatText.toc") do if line:match("%.lua$") then listed[line] = true end end
  for _, f in ipairs({ "Core.lua", "UI.lua", "Suite.lua", "Changes.lua", "Settings.lua", "Display.lua", "Plates.lua",
    "Source.lua", "Game.lua", "Options.lua" }) do
    assert(listed[f], f)
  end
  assert(io.open("LICENSE-NameplateSCT.txt"), "NameplateSCT's MIT notice")
end)

for where, e in pairs(ns.errors) do io.write("error kept in " .. where .. ": " .. e.msg .. "\n") end
io.write(string.format("\n%d/%d passed\n", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
