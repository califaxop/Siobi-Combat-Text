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
  -- what shows, by whom it happens to
  enemyDamage = true, enemyMisses = true, enemyHeals = false,
  friendHeals = true, friendDamage = false,
  selfHeals = true, selfDamage = false, selfMisses = false,
  -- where
  targetOnly = false,        -- nameplates: only your target's (you still get yours)
  noPlateFallback = true,    -- your target has no nameplate: by its unit frame instead
  plateX = 0, plateY = 20,   -- from the nameplate's middle
  selfX = 0, selfY = -60,    -- yours: from the screen's middle (your character)
  -- look
  font = "Fonts\\FRIZQT__.TTF", outline = "OUTLINE", size = 22,
  critScale = 1.5, critPop = true,
  offTarget = true, offTargetScale = 0.75, offTargetAlpha = 0.6, -- nameplates that aren't your target
  numbers = "short",         -- "short" (12.3K) or "full" (12,345)
  schoolColors = true,
  damageColor = { 1, 1, 0 }, healColor = { 0.2, 1, 0.2 }, selfDamageColor = { 1, 0.2, 0.2 }, missColor = { 1, 1, 1 },
  -- motion: verticalUp, verticalDown, fountain, rainfall, fireworks, static
  anim = { hit = "fountain", crit = "verticalUp", heal = "verticalUp", miss = "verticalUp", self = "rainfall" },
  duration = 1.2,
  -- the game's own numbers over targets (hidden while ours show; put back when ours are off)
  hideGameDamage = true, hideGameHealing = true,
  gameBefore = {},           -- their values before we hid them
}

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
