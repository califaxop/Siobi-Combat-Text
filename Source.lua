-- What happens to whom: UNIT_COMBAT (unit, event, flag, amount, school), the only combat event an
-- addon gets on Forever. The game sends it once per unit token, so one hit on your target arrives
-- as "target", as its "nameplateN" and as "softenemy" / "targettarget"... (probe: 18 of 18 hits on
-- a target with a nameplate came twice). Each is shown once: by its nameplate (nameplateN), by you
-- ("player"), and "target" only when your target has no nameplate (then by its unit frame).
-- Every other token is the same unit again and is skipped.
local _, ns = ...
local Src = {}
ns.Source = Src

-- the miss words: the game's own strings where it has them
local MISS = { MISS = "COMBAT_TEXT_MISS", DODGE = "COMBAT_TEXT_DODGE", PARRY = "COMBAT_TEXT_PARRY",
  BLOCK = "COMBAT_TEXT_BLOCK", RESIST = "COMBAT_TEXT_RESIST", IMMUNE = "COMBAT_TEXT_IMMUNE",
  EVADE = "COMBAT_TEXT_EVADE", DEFLECT = "COMBAT_TEXT_DEFLECT", REFLECT = "COMBAT_TEXT_REFLECT",
  ABSORB = "COMBAT_TEXT_ABSORB", MISFIRE = "COMBAT_TEXT_MISFIRE" }
local MISS_EN = { MISS = "Miss", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", RESIST = "Resist", IMMUNE = "Immune",
  EVADE = "Evade", DEFLECT = "Deflect", REFLECT = "Reflect", ABSORB = "Absorb", MISFIRE = "Misfire" }
function Src.MissText(event)
  local g = MISS[event] and _G[MISS[event]]
  return (type(g) == "string" and g ~= "") and g or MISS_EN[event]
end

-- what's been seen since login (the Status page, /sct status)
Src.stats = { events = 0, shown = 0, skipped = 0, noAnchor = 0, kinds = {} }

local function Anchor(unit)
  local db = ns.db
  if unit == "player" then
    return UIParent, "CENTER", db.selfX, db.selfY, nil, "self"
  end
  if unit:find("^nameplate%d") then
    if UnitIsUnit(unit, "player") then return nil end -- (your own nameplate: "player" covers it)
    if db.targetOnly and not UnitIsUnit(unit, "target") then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if ok and plate then return plate, "CENTER", db.plateX, db.plateY, unit, "plate" end
    return false
  end
  if unit == "target" then
    if UnitIsUnit("target", "player") then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    if ok and plate then return nil end -- (its nameplate's own event covers it)
    if db.noPlateFallback and TargetFrame and TargetFrame:IsShown() then
      return TargetFrame, "TOP", 0, 10, nil, "targetframe"
    end
    return false
  end
  return nil
end

-- which kinds show, by who it happens to ("self", "enemy", "friend")
local function Wanted(who, kind)
  local db = ns.db
  if who == "self" then
    if kind == "heal" then return db.selfHeals end
    if kind == "miss" then return db.selfMisses end
    return db.selfDamage
  elseif who == "enemy" then
    if kind == "heal" then return db.enemyHeals end
    if kind == "miss" then return db.enemyMisses end
    return db.enemyDamage
  end
  if kind == "heal" then return db.friendHeals end
  return db.friendDamage
end

function Src.OnUnitCombat(unit, event, flag, amount, school)
  local db = ns.db
  if not (db and db.enabled) or type(unit) ~= "string" then return end
  local kind
  if event == "WOUND" then kind = "damage"
  elseif event == "HEAL" then kind = "heal"
  elseif MISS_EN[event] then kind = "miss"
  else return end -- (ENERGIZE and the rest: not numbers on a character)
  local anchor, point, x, y, plateUnit, where = Anchor(unit)
  if anchor == nil then return end
  local st = Src.stats
  st.events = st.events + 1
  if anchor == false then st.noAnchor = st.noAnchor + 1; return end
  local who = unit == "player" and "self" or (UnitCanAttack("player", unit) and "enemy" or "friend")
  if not Wanted(who, kind) then st.skipped = st.skipped + 1; return end
  local crit = flag == "CRITICAL" or flag == "CRUSHING"
  local o = { anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, crit = crit, heal = kind == "heal" }
  if kind == "miss" then
    o.text, o.kind, o.color = Src.MissText(event), "miss", db.missColor
  elseif kind == "heal" then
    o.amount, o.kind, o.color = amount, "heal", db.healColor
  elseif who == "self" then
    o.amount, o.kind, o.color = amount, "self", db.selfDamageColor
  else
    o.amount, o.kind = amount, crit and "crit" or "hit"
    o.color = (db.schoolColors and ns.Display.SchoolColor(school)) or db.damageColor
  end
  if who == "self" and kind ~= "damage" then o.kind = (kind == "heal") and "heal" or "self" end
  o.where = where
  local k = who .. " " .. kind .. (crit and " crit" or "")
  st.kinds[k] = (st.kinds[k] or 0) + 1
  if ns.Display.Show(o) then st.shown = st.shown + 1 end
end

ns.On("PLAYER_LOGIN", function()
  ns.On("UNIT_COMBAT", Src.OnUnitCombat)
  ns.On("NAME_PLATE_UNIT_REMOVED", function(unit) ns.Display.ClearUnit(unit) end)
  ns.On("PLAYER_TARGET_CHANGED", function()
    -- numbers by the target's unit frame were your last target's
    for s in pairs(ns.Display.live) do if s.anchor == TargetFrame then ns.Display.Free(s) end end
  end)
end)

-- /sct test: a few numbers where they'd show (your target's nameplate, or you)
function Src.Test()
  local db = ns.db
  local anchor, point, x, y, plateUnit = UIParent, "CENTER", db.selfX, db.selfY, nil
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
  if UnitExists("target") and not UnitIsUnit("target", "player") and ok and plate then
    anchor, point, x, y, plateUnit = plate, "CENTER", db.plateX, db.plateY, nil
  end
  local D = ns.Display
  D.Show({ anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, kind = "hit", amount = 1234, color = D.SchoolColor(1) or db.damageColor })
  D.Show({ anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, kind = "crit", crit = true, amount = 4321, color = D.SchoolColor(4) or db.damageColor })
  D.Show({ anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, kind = "heal", heal = true, amount = 567, color = db.healColor })
  D.Show({ anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, kind = "miss", text = Src.MissText("DODGE"), color = db.missColor })
  return anchor ~= UIParent
end
