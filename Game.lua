-- The compatibility layer for the game's own numbers over targets (mode B, the default: your
-- damage and heals on others). Addons on Forever can't
-- tell whose hit a number is (UNIT_COMBAT has no source; the combat log is closed), but the game
-- can, and its numbers show only yours. It draws them itself: they can be switched on or off and
-- tuned through its settings (CVars), never moved, recoloured or given paths. Names from the
-- game's own options (Blizzard_SettingsDefinitions_Frame/Mainline/CombatOverrides.lua) and the
-- probe (client 1.60.1.71346: the "_v2" ones are this client's).
local _, ns = ...
local G = {}
ns.Game = G

G.DAMAGE = "floatingCombatTextCombatDamage_v2"
G.HEALING = "floatingCombatTextCombatHealing_v2"
G.SCALE = "WorldTextScale_v2"

local function Get(name)
  local ok, v = pcall(GetCVar, name)
  if ok then return v end
end
local function Set(name, v)
  return (pcall(SetCVar, name, v))
end
G.Get, G.Set = Get, Set
function G.Has(name) return Get(name) ~= nil end
function G.On(name) local v = Get(name); return v ~= nil and v ~= "0" end
function G.Default(name)
  local ok, v = pcall(GetCVarDefault, name)
  if ok and v ~= nil then return v end
  if C_CVar and C_CVar.GetCVarDefault then
    ok, v = pcall(C_CVar.GetCVarDefault, name)
    if ok and v ~= nil then return v end
  end
  for _, t in ipairs(G.TUNE or {}) do if t[1] == name then return t[6] end end -- (the wiki's)
end

-- what shows: the game's own options for numbers over your target, in its own words
local function Word(global, english) local g = _G[global]; return (type(g) == "string" and g ~= "") and g or english end
G.SHOW = {
  { G.DAMAGE, "SHOW_DAMAGE_TEXT", "Damage", "Your damage, over what you hit (only yours: the game knows who hit)." },
  { "floatingCombatTextCombatLogPeriodicSpells_v2", "LOG_PERIODIC_EFFECTS", "Periodic damage",
    "Your damage over time (DoTs, bleeds...), over what they hit." },
  { G.HEALING, "SHOW_COMBAT_HEALING", "Healing", "Your heals, over who you heal (only yours)." },
  { "floatingCombatTextCombatHealingAbsorbTarget_v2", "SHOW_COMBAT_HEALING_ABSORB_TARGET", "Absorbs on others",
    "Your absorb shields on others." },
  { "floatingCombatTextSpellMechanics_v2", "SHOW_TARGET_EFFECTS", "Effects on your target",
    "Effects of your spells on your target (stuns, roots...)." },
}
function G.Label(row) return Word(row[2], row[3]) end

-- the game's settings for how its numbers move. The game doesn't describe them (their help text
-- is empty; warcraft.wiki.gg lists only their defaults, from 12.0.0), so each "what" is read from
-- its name and says so. { name, label, slider min, max, step, the wiki's default, what }. The
-- slider's range is ours (the game sets none); a value typed in the box is kept to it.
G.TUNE = {
  { "WorldTextScreenY_v2", "Start height", -0.1, 0.1, 0.001, "0.015",
    "How high above the target numbers start, as a share of the screen's height (0.015: 1.5%). Below 0: lower down (if the game takes it: Siobi says in chat when it doesn't)." },
  { "WorldTextCritScreenY_v2", "Start height (crits)", -0.1, 0.1, 0.001, "0.0275", "The same, for crits." },
  { "WorldTextRandomZMin_v2", "Rise (least)", 0, 5, 0.05, "0.8",
    "How hard each number is thrown upward: a random amount between this and Rise (most)." },
  { "WorldTextRandomZMax_v2", "Rise (most)", 0, 5, 0.05, "1.5", "The most a number is thrown upward (see Rise (least))." },
  { "WorldTextNonRandomZ_v2", "Rise (always)", -5, 5, 0.05, "2.0",
    "How hard every number is thrown upward before the random Rise is added (found on WoW: Forever with /sct cvars; Blizzard's default: 2). 0: no throw; below 0: thrown downward (if the game takes it: Siobi says in chat when it doesn't)." },
  { "WorldTextGravity_v2", "Gravity", 0, 10, 0.05, "0.5",
    "How quickly numbers slow and fall back after being thrown upward. 0: they keep rising." },
  { "WorldTextRandomXY_v2", "Sideways drift", 0, 3, 0.05, "0.0", "How far numbers wander to the side, at random. 0: straight up." },
  { "WorldTextStartPosRandomness_v2", "Start spread", 0, 4, 0.05, "1.0",
    "How much each number's starting point varies, so fast hits don't stack. 0: all from one point." },
  { "WorldTextRampDuration_v2", "Grow / fade time", 0, 3, 0.05, "1.0",
    "How long numbers take to change size and fade (the \"ramp\")." },
  { "WorldTextRampPow_v2", "Grow / fade curve", 0, 10, 0.1, "1.9",
    "How sharply that change happens: higher is quicker at the start, gentler at the end (or the other way)." },
  { "WorldTextRampPowCrit_v2", "Grow / fade curve (crits)", 0, 20, 0.1, "8.0", "The same, for crits: why crits pop." },
  { "WorldTextMinAlpha_v2", "Faintest", 0, 1, 0.05, "0.5", "How faint numbers get before they vanish (0: fully see-through, 1: solid)." },
}
G.CLASSIC = "classicStyleWorldText"

-- the user's own value of a switch: while SCT holds it off (mode A), the value it'll get back
local function Held(name)
  if not (ns.db and ns.db.nativeHidden) then return false end
  for _, n in ipairs(G.HIDE) do if n == name then return ns.db.gameBefore[name] ~= nil end end
  return false
end
function G.UserOn(name)
  local v = Held(name) and ns.db.gameBefore[name] or Get(name)
  return v ~= nil and v ~= "0"
end
function G.UserSet(name, v)
  if Held(name) then ns.db.gameBefore[name] = v else Set(name, v) end
end

-- every setting of the game's numbers back to the game's default
function G.ResetAll() -- (and the font: the game's own from the next login)
  local names = { G.SCALE, G.CLASSIC }
  for _, r in ipairs(G.SHOW) do names[#names + 1] = r[1] end
  for _, r in ipairs(G.TUNE) do names[#names + 1] = r[1] end
  for _, n in ipairs(names) do
    local d = G.Has(n) and G.Default(n)
    if d then G.UserSet(n, d) end
  end
  ns.db.gameFont = nil
end

-- the game's numbers' size (WorldTextScale_v2; 1 = the game's default)
function G.Scale() return tonumber(Get(G.SCALE)) or 1 end
function G.SetScale(v) Set(G.SCALE, string.format("%.2f", v)) end

-- Their font: DAMAGE_TEXT_FONT, which the game reads when you log in (not on a /reload). Done
-- as EllesmereUI does it (seen working on WoW: Forever: its Combat Text Font, 0.2.0 test 6):
-- set when our settings load, again when Blizzard_CombatText loads, at login and after the
-- loading screen; also on CombatTextFont (Blizzard's text over you); and checked first on a
-- real font object, since a path the game can't load kills the game's numbers for the session
-- (then the game's own font is put back). When EllesmereUI has a Combat Text Font set, it's
-- left to EllesmereUI: two addons setting it would fight.
G.fontDefault = DAMAGE_TEXT_FONT -- (the game's, before anyone sets it this session... or EllesmereUI's, if it loaded first)
G.font = { state = "none" }      -- what happened this session (/sct status)
function G.EllesmereFont()
  local db = rawget(_G, "EllesmereUIDB")
  return type(db) == "table" and type(db.fctFont) == "string" and db.fctFont ~= "" and db.fctFont or nil
end
local probe
-- can the game load this font file? true / false (it refused: the file isn't there)
local function FontOK(path)
  local f = rawget(_G, "CombatTextFont")
  if f and f.SetFont then return (pcall(f.SetFont, f, path, 64, "")) end -- (also does the work for the text over you)
  if not probe and CreateFont then probe = CreateFont("SiobiCombatTextFontProbe") end
  if probe and probe.SetFont then return (pcall(probe.SetFont, probe, path, 64, "")) end
  return true -- (nothing to check with: as EllesmereUI, set it)
end
function G.ApplyFont()
  local f = ns.db and ns.db.gameFont
  if type(f) ~= "string" or f == "" then
    if G.font.state == "set" then DAMAGE_TEXT_FONT = G.fontDefault end -- (set this session, now the game's own again)
    G.font.state = "none"; return
  end
  if G.EllesmereFont() then G.font.state = "ellesmere"; return end
  if not FontOK(f) then
    DAMAGE_TEXT_FONT = G.fontDefault
    G.font.state, G.font.rejected = "rejected", f
    return
  end
  DAMAGE_TEXT_FONT = f
  G.font.state, G.font.set = "set", f
end

-- Mode A ("Everyone's", SCT's numbers over nameplates) would draw your own hits twice with the
-- game's on: while it runs, and only if "Hide the game's numbers" is on, these are switched off.
-- Never before SCT's plates and drawing have been checked (Plates.ready, Display.SelfTest), never
-- in combat (it waits), the values before kept in gameBefore and given back: on leaving mode A,
-- /sct off, at logout (so they're back if SCT is later disabled; switched off again at login),
-- and after 5 failed draws over nameplates.
G.HIDE = { G.DAMAGE, "floatingCombatTextCombatLogPeriodicSpells_v2", G.HEALING,
  "floatingCombatTextPetMeleeDamage_v2", "floatingCombatTextPetSpellDamage_v2" }
G.FAILURES = 5

function G.WantHidden()
  local db = ns.db
  return db.enabled and db.plates.mode == "all" and db.plates.hideNative and not G.gaveUp
    and ns.Plates.ready and ns.Display.selfTest and true or false
end
function G.IsHidden() return ns.db.nativeHidden and true or false end

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function HideNow()
  local db = ns.db
  for _, name in ipairs(G.HIDE) do
    if G.Has(name) then
      if db.gameBefore[name] == nil then db.gameBefore[name] = Get(name) end
      Set(name, "0")
    end
  end
  db.nativeHidden = true
end
local function GiveBack()
  local db = ns.db
  for _, name in ipairs(G.HIDE) do
    local was = db.gameBefore[name]
    if was ~= nil then Set(name, was) end
    db.gameBefore[name] = nil
  end
  db.nativeHidden = nil
end
G.GiveBack = GiveBack

-- bring the game's numbers in line with the settings (later, out of combat, if in combat now)
function G.Apply()
  local want = G.WantHidden()
  if want == G.IsHidden() then G.pending = nil; return end
  if InCombat() then G.pending = true; return end
  G.pending = nil
  if want then HideNow() else GiveBack() end
end

-- too many failed draws over nameplates: the game's numbers come back, and stay until /reload
function G.OnPlateFailure()
  if G.gaveUp or ns.Display.stats.plateFailed < G.FAILURES then return end
  G.gaveUp = true
  ns.Print("couldn't draw numbers over nameplates " .. G.FAILURES .. " times: Blizzard's own numbers are back on (until you /reload). /sct status for more.")
  G.Apply()
end

-- test builds (0.1.0 tests 1-4) hid the game's damage and healing numbers: put them back as they were
function G.Restore()
  local db = ns.db
  if not db.restoreGame then return end
  for _, name in ipairs({ G.DAMAGE, G.HEALING }) do
    local was = db.gameBefore[name]
    if was ~= nil then Set(name, was) elseif Get(name) == "0" then Set(name, "1") end
    db.gameBefore[name] = nil
  end
  db.restoreGame = nil
end

ns.On("ADDON_LOADED", function(name)
  if name == ns.name or name == "Blizzard_CombatText" then G.ApplyFont() end
end)
ns.On("PLAYER_ENTERING_WORLD", function() G.ApplyFont() end)
ns.On("PLAYER_LOGIN", function()
  G.ApplyFont()
  G.Restore()
  ns.Display.OnPlateFailure = G.OnPlateFailure
  ns.Display.SelfTest() -- (Plates.Start ran before: Source.lua's PLAYER_LOGIN)
  G.Apply()
end)
ns.On("PLAYER_REGEN_ENABLED", function() if G.pending then G.Apply() end end)
-- logging out (or /reload): the game's numbers back, so they stay on if SCT is disabled; a
-- note that they were hidden, to switch them off again at the next login
ns.On("PLAYER_LOGOUT", function()
  if G.IsHidden() then GiveBack() end
end)
