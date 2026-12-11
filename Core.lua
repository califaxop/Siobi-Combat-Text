-- Siobi Combat Text: combat numbers for WoW: Forever: on you, and over nameplates.
-- Core: saved settings (and their migration), events, errors kept rather than thrown.
--
-- Where the numbers come from (probe, client 1.60.1.71346): the combat log is closed to addons on
-- Forever (registering COMBAT_LOG_EVENT_UNFILTERED is ADDON_ACTION_FORBIDDEN), so NameplateSCT's
-- engine can't run. UNIT_COMBAT (unit, event, flag, amount, school) does reach addons: for every
-- nameplate, your target and you. The amount is hidden ("secret") from addons, in and out of
-- combat, but the game still draws it: AbbreviateNumbers, BreakUpLargeNumbers, SetText and
-- SetFormattedText all take it (66 of 66 in the probe; the hidden 261 drawn matched the game's own).
-- So: no source (a mob's numbers are all the damage it takes, not only yours), no spell, and no
-- comparing amounts (no hiding small hits, no sizing by amount). Event and flag (crits, heals,
-- misses) are plain. See docs/API_COMPATIBILITY.md.
local ADDON, ns = ...
ns.name = ADDON
ns.isSecret = issecretvalue or function() return false end

function ns.Print(msg) print("|cff66bbffSiobi Combat Text:|r " .. tostring(msg)) end

-- What each number is (Source.lua sorts UNIT_COMBAT into these); each screen styles each one
-- on its own. { key, name, channel, crit }
ns.CATS = {
  { "hit", "Damage", "damage" }, { "crit", "Critical damage", "damage", true },
  { "heal", "Healing", "heal" }, { "critHeal", "Critical healing", "heal", true },
  { "miss", "Miss", "miss" }, { "dodge", "Dodge", "miss" }, { "parry", "Parry", "miss" },
  { "block", "Block", "miss" }, { "resist", "Resist", "miss" }, { "immune", "Immune", "miss" },
  { "absorb", "Absorb", "miss" }, { "avoid", "Evade, deflect, reflect", "miss" },
}
ns.CAT = {}
for _, c in ipairs(ns.CATS) do ns.CAT[c[1]] = c end

-- one category's look and motion on one screen
local FRIZ = "Fonts\\FRIZQT__.TTF"
local function Look(size, color, anim, crit)
  return { font = FRIZ, size = size, color = color, outline = "OUTLINE", shadow = 0, alpha = 1,
    anim = anim, duration = 1.2, travel = 1, x = 0, y = 0, pop = crit or nil, marks = crit and "none" or nil }
end
local WHITE, GOLD, GREEN, RED, GREY = { 1, 1, 1 }, { 1, 0.82, 0.1 }, { 0.2, 1, 0.2 }, { 1, 0.2, 0.2 }, { 0.85, 0.85, 0.85 }
local function Looks(screen)
  local t, onYou = {}, screen == "self"
  t.hit = Look(22, onYou and RED or WHITE, onYou and "rainfall" or "fountain")
  t.crit = Look(28, onYou and RED or GOLD, onYou and "rainfall" or "verticalUp", true)
  t.heal = Look(22, GREEN, "verticalUp")
  t.critHeal = Look(28, GREEN, "verticalUp", true)
  for _, k in ipairs({ "miss", "dodge", "parry", "block", "resist", "immune", "absorb", "avoid" }) do
    t[k] = Look(20, onYou and WHITE or GREY, "verticalUp")
  end
  return t
end
ns.Looks = Looks

ns.DEFAULTS = {
  enabled = true,
  preview = true,            -- sample numbers keep coming while the settings window is open
  strata = "HIGH",           -- the numbers' layer: under or over the UI
  numbers = "short",         -- "short" (12.3K) or "full" (12,345)
  healPlus = true,           -- "+" before heals
  -- on you: SCT draws these (the game gives you no nameplate: a spot on screen)
  self = {
    heals = true, damage = false, misses = false,
    anchor = "screen",       -- "screen" (the middle: your character) or "playerframe"
    x = 0, y = -60,          -- from that
    split = false, gap = 140, -- heals to the right, damage to the left
    max = 0,                 -- most at once by you (0: no limit)
    spread = 0,              -- each starts up to this far from the spot
  },
  -- over nameplates
  plates = {
    mode = "native",         -- "native" (B: the game's own, only yours) or "all" (A: SCT's, everyone's)
    hideNative = true,       -- in mode A: the game's damage and healing numbers off (given back after)
    damage = true, heals = true, crits = true, misses = true,
    enemies = true, friends = false, target = true, others = true,
    point = "TOP", x = 0, y = 8,   -- where on the plate numbers start
    separate = false, healX = 60, healY = 0, -- heals start apart from damage (from the spot above)
    perPlate = 6, perPlateDamage = 0, perPlateHeal = 0, -- most at once on one plate (0: no limit)
    overflow = "oldest",     -- over a limit: "oldest" goes, or "skip" the new one
    merge = false, mergeWindow = 0.4, -- rapid hits of one kind on one plate: one number, with a count
    spread = "scatter", spreadPx = 20, -- "scatter" (random) or "lanes" (each takes the next lane)
  },
  maxTotal = 60,             -- most numbers at once, everywhere
  look = { self = Looks("self"), plates = Looks("plates") },
  -- the game's numbers over targets: their font (DAMAGE_TEXT_FONT, read at login; nil: the game's)
  gameFont = nil,
  gameBefore = {},           -- the game's numbers' values before SCT switched them off
}

-- settings from the 0.1.0 test builds
local function Migrate(db)
  -- test 1: one path per kind ("anim") and the crit size
  if type(db.anim) == "table" then
    local a, st = db.anim, {}
    local function put(kind, anim) if anim then st[kind] = { anim = anim } end end
    put("selfHit", a.self); put("selfMiss", a.self); put("selfHeal", a.heal)
    db.style = db.style or st
    db.anim, db.critScale = nil, nil
  end
  -- test 4 and before: drew numbers on nameplates (anyone's) and hid the game's numbers; the
  -- game's are back (Game.lua puts back what was hidden)
  if next(db) ~= nil and (db.version or 1) < 3 then
    for _, k in ipairs({ "enemyDamage", "enemyMisses", "enemyHeals", "onlyMine", "friendHeals", "friendDamage",
      "targetOnly", "plateAnchor", "plateX", "plateY", "offTarget", "offTargetScale", "offTargetAlpha",
      "noPlateFallback", "targetFramePoint", "targetFrameX", "targetFrameY", "schoolColors", "schoolColor",
      "damageColor", "critOwnColor", "critColor", "hideGameDamage", "hideGameHealing" }) do db[k] = nil end
    db.restoreGame = true
  end
  -- tests 1-6: one look for every kind (font, size...), a path and size per kind on you
  if next(db) ~= nil and (db.version or 1) < 4 then
    local L = Looks("self")
    local size, st = tonumber(db.size) or 22, type(db.style) == "table" and db.style or {}
    local function from(kind) return type(st[kind]) == "table" and st[kind] or {} end
    local map = { hit = "selfHit", crit = "selfHit", heal = "selfHeal", critHeal = "selfHeal" }
    for _, c in ipairs(ns.CATS) do
      local l, old = L[c[1]], from(map[c[1]] or "selfMiss")
      if type(db.font) == "string" then l.font = db.font end
      if type(db.outline) == "string" then l.outline = db.outline end
      l.shadow = tonumber(db.shadow) or l.shadow
      l.alpha = tonumber(db.alpha) or l.alpha
      l.duration = tonumber(db.duration) or l.duration
      l.travel = tonumber(db.travel) or l.travel
      if type(old.anim) == "string" then l.anim = old.anim end
      l.size = math.floor(size * (tonumber(old.scale) or 1) * (c[4] and (tonumber(db.otherCritScale) or 1.25) or 1) + 0.5)
      if c[4] then
        if db.critPop ~= nil then l.pop = db.critPop and true or false end
        if type(db.critMarks) == "string" then l.marks = db.critMarks end
      end
      local col = (c[3] == "heal" and db.healColor) or (c[3] == "damage" and db.selfDamageColor) or (c[3] == "miss" and db.missColor)
      if type(col) == "table" then l.color = { col[1], col[2], col[3] } end
    end
    db.look = { self = L }
    db.self = { heals = db.selfHeals, damage = db.selfDamage, misses = db.selfMisses, anchor = db.selfAnchor,
      x = db.selfX, y = db.selfY, split = db.selfSplit, gap = db.selfSplitGap, max = db.maxPerUnit, spread = db.scatter }
    for _, k in ipairs({ "selfHeals", "selfDamage", "selfMisses", "selfAnchor", "selfX", "selfY", "selfSplit",
      "selfSplitGap", "maxPerUnit", "scatter", "font", "outline", "size", "shadow", "alpha", "duration", "travel",
      "style", "otherCritScale", "critPop", "critMarks", "healColor", "selfDamageColor", "missColor" }) do db[k] = nil end
  end
  db.version = 4
end

local function Fill(t, d)
  for k, v in pairs(d) do
    if t[k] == nil then
      if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
    elseif type(v) == "table" and type(t[k]) == "table" and k ~= "gameBefore" then
      Fill(t[k], v)
    end
  end
end
function ns.LoadDB()
  SiobiCombatTextDB = type(SiobiCombatTextDB) == "table" and SiobiCombatTextDB or {}
  Migrate(SiobiCombatTextDB)
  Fill(SiobiCombatTextDB, ns.DEFAULTS)
  ns.db = SiobiCombatTextDB
end
function ns.ResetDB()
  local before, hidden = ns.db and ns.db.gameBefore or {}, ns.db and ns.db.nativeHidden
  wipe(SiobiCombatTextDB)
  ns.LoadDB()
  -- (so the game's numbers can still be put back as they were)
  ns.db.gameBefore, ns.db.nativeHidden = before, hidden
end

-- errors in our code are kept and reported (/sct status), never left to break the game's
ns.errors = {}
function ns.Try(where, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    local e = ns.errors[where]
    if e then e.n = e.n + 1 else ns.errors[where] = { n = 1, msg = tostring(err) }; ns.Print(where .. ": " .. tostring(err)) end
  end
  return ok
end

local ev = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    ev:RegisterEvent(event)
  end
  table.insert(handlers[event], fn)
end
ev:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event] or {}) do ns.Try(event, fn, ...) end
end)

ns.On("ADDON_LOADED", function(name)
  if name == ADDON then ns.LoadDB() end
end)
