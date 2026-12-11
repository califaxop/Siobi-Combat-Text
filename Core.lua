-- Siobi Combat Text: damage and healing numbers by the character they happen to, for WoW: Forever.
-- Core: saved settings, events, errors kept rather than thrown, slash commands.
--
-- Where the numbers come from (probe, client 1.60.1.71346): the combat log is closed to addons on
-- Forever (registering COMBAT_LOG_EVENT_UNFILTERED is ADDON_ACTION_FORBIDDEN), so NameplateSCT's
-- engine can't run. UNIT_COMBAT (unit, event, flag, amount, school) does reach addons: for every
-- nameplate, your target and you. The amount is hidden ("secret") from addons, in and out of
-- combat, but the game still draws it: AbbreviateNumbers, BreakUpLargeNumbers, SetText and
-- SetFormattedText all take it (66 of 66 in the probe; the hidden 261 drawn matched the game's own).
-- So: no source (a mob's numbers are all the damage it takes, not only yours), no spell, and no
-- comparing amounts (no hiding small hits, no sizing by amount). Crits, heals, misses and the
-- school are plain.
local ADDON, ns = ...
ns.name = ADDON
ns.isSecret = issecretvalue or function() return false end

function ns.Print(msg) print("|cff66bbffSiobi Combat Text:|r " .. tostring(msg)) end

ns.DEFAULTS = {
  enabled = true,
  preview = true,            -- sample numbers keep coming while the settings window is open
  -- what shows, by whom it happens to
  enemyDamage = true, enemyMisses = true, enemyHeals = false,
  onlyMine = true,           -- enemies: only those fighting you or your pet (on its threat list)
  friendHeals = false, friendDamage = false, -- (anyone's: the game doesn't say who healed)
  selfHeals = true, selfDamage = false, selfMisses = false,
  -- where: nameplates
  targetOnly = false,        -- only your target's nameplate (you still get yours)
  plateAnchor = "CENTER",    -- TOP, CENTER or BOTTOM of the nameplate
  plateX = 0, plateY = 20,
  offTarget = true, offTargetScale = 0.75, offTargetAlpha = 0.6, -- nameplates that aren't your target
  -- where: you (no nameplate of your own on Forever)
  selfAnchor = "screen",     -- "screen" (the middle: your character) or "playerframe"
  selfX = 0, selfY = -60,    -- from that
  selfSplit = false, selfSplitGap = 140, -- heals to the right, damage to the left
  -- where: your target when it has no nameplate
  noPlateFallback = true, targetFramePoint = "TOP", targetFrameX = 0, targetFrameY = 10,
  strata = "HIGH",           -- the numbers' layer: under or over the UI
  -- text
  font = "Fonts\\FRIZQT__.TTF", outline = "OUTLINE", size = 22, shadow = 0, alpha = 1,
  numbers = "short",         -- "short" (12.3K) or "full" (12,345)
  healPlus = true,           -- "+" before heals
  critMarks = "none",        -- "none", "stars" (*1234*) or "bang" (1234!)
  -- each kind: its path and size (verticalUp, verticalDown, fountain, rainfall, fireworks, static)
  style = {
    hit = { anim = "fountain", scale = 1 }, crit = { anim = "verticalUp", scale = 1.5 },
    heal = { anim = "verticalUp", scale = 1 }, miss = { anim = "verticalUp", scale = 0.9 },
    selfHit = { anim = "rainfall", scale = 1 }, selfHeal = { anim = "verticalUp", scale = 1 },
    selfMiss = { anim = "verticalUp", scale = 0.9 },
  },
  otherCritScale = 1.25,     -- crit heals and crits on you: this much bigger
  critPop = true,
  -- motion
  duration = 1.2, travel = 1, scatter = 0, maxPerUnit = 0, -- (0: no limit)
  -- colours
  schoolColors = true,
  damageColor = { 1, 1, 0 }, healColor = { 0.2, 1, 0.2 }, selfDamageColor = { 1, 0.2, 0.2 }, missColor = { 1, 1, 1 },
  critOwnColor = false, critColor = { 1, 0.45, 0.1 },
  schoolColor = { ["1"] = { 1, 1, 0 }, ["2"] = { 1, 0.9, 0.5 }, ["4"] = { 1, 0.5, 0 }, ["8"] = { 0.3, 1, 0.3 },
    ["16"] = { 0.5, 1, 1 }, ["32"] = { 0.5, 0.5, 1 }, ["64"] = { 1, 0.5, 1 } },
  -- the game's own numbers over targets (hidden while ours show; put back when ours are off)
  hideGameDamage = true, hideGameHealing = true,
  gameBefore = {},           -- their values before we hid them
}

-- 0.1.0 test 1's settings: one path per kind ("anim") and the crit size
local function Migrate(db)
  -- test 3 and before: heals on friends were on (anyone's heals, not only yours)
  if next(db) ~= nil and (db.version or 1) < 2 then db.friendHeals = false end
  db.version = 2
  if type(db.anim) == "table" then
    local a, st = db.anim, {}
    local function put(kind, anim) if anim then st[kind] = { anim = anim } end end
    put("hit", a.hit); put("crit", a.crit); put("heal", a.heal); put("miss", a.miss)
    put("selfHit", a.self); put("selfMiss", a.self); put("selfHeal", a.heal)
    if type(db.critScale) == "number" then st.crit = st.crit or {}; st.crit.scale = db.critScale end
    db.style = db.style or st
    db.anim, db.critScale = nil, nil
  end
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
  local before = ns.db and ns.db.gameBefore or {}
  wipe(SiobiCombatTextDB)
  ns.LoadDB()
  ns.db.gameBefore = before -- (so the game's numbers can still be put back as they were)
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
