-- The game's own numbers over targets: your damage and heals on others. Addons on Forever can't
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
  { "WorldTextScreenY_v2", "Start height", 0, 0.1, 0.001, "0.015",
    "How high above the target numbers start, as a share of the screen's height (0.015: 1.5%)." },
  { "WorldTextCritScreenY_v2", "Start height (crits)", 0, 0.1, 0.001, "0.0275", "The same, for crits." },
  { "WorldTextRandomZMin_v2", "Rise (least)", 0, 5, 0.05, "0.8",
    "How hard each number is thrown upward: a random amount between this and Rise (most)." },
  { "WorldTextRandomZMax_v2", "Rise (most)", 0, 5, 0.05, "1.5", "The most a number is thrown upward (see Rise (least))." },
  { "WorldTextGravity_v2", "Gravity", 0, 3, 0.05, "0.5",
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

-- every setting of the game's numbers back to the game's default
function G.ResetAll()
  local names = { G.SCALE, G.CLASSIC }
  for _, r in ipairs(G.SHOW) do names[#names + 1] = r[1] end
  for _, r in ipairs(G.TUNE) do names[#names + 1] = r[1] end
  for _, n in ipairs(names) do
    local d = G.Has(n) and G.Default(n)
    if d then Set(n, d) end
  end
  ns.db.gameFont = nil
end

-- the game's numbers' size (WorldTextScale_v2; 1 = the game's default)
function G.Scale() return tonumber(Get(G.SCALE)) or 1 end
function G.SetScale(v) Set(G.SCALE, string.format("%.2f", v)) end

-- their font: DAMAGE_TEXT_FONT, which the game is said to read when you log in (not on a
-- /reload). Not yet seen to work on Forever: what was set, and what it read, are kept for /sct status.
G.fontAtLoad = DAMAGE_TEXT_FONT
function G.ApplyFont()
  local f = ns.db and ns.db.gameFont
  if type(f) == "string" and f ~= "" then DAMAGE_TEXT_FONT = f; G.fontSet = f end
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
function G.Apply() end -- (nothing to keep up: the game keeps its own settings)

ns.On("ADDON_LOADED", function(name) if name == ns.name then G.ApplyFont() end end)
ns.On("PLAYER_LOGIN", function() G.Restore() end)
