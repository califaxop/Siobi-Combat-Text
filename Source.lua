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
Src.stats = { events = 0, shown = 0, skipped = 0, noAnchor = 0, notYours = 0, hidden = 0, kinds = {} }

-- Is this enemy fighting you or your pet? The game doesn't say who dealt a hit, but it does say
-- who's on an enemy's threat list (UnitThreatSituation: nil when not on it; readable in a party
-- in combat, verified with Holdfast 5.0.2). true, false, or nil when the game hides it.
function Src.Engaged(unit)
  local hidden = false
  for _, who in ipairs({ "player", "pet" }) do
    if who == "player" or UnitExists("pet") then
      local ok, v = pcall(UnitThreatSituation, who, unit)
      if ok then
        if ns.isSecret(v) then hidden = true elseif v ~= nil then return true end
      end
    end
  end
  if hidden then return nil end
  return false
end

-- Your first hit can arrive before the game puts you on the enemy's threat list: an enemy that
-- isn't fighting you yet is looked at again for a moment before its number is dropped.
local HOLD = 0.4
local held = {}
local holdFrame = CreateFrame("Frame")
local function CheckHeld()
  local now = GetTime()
  for i = #held, 1, -1 do
    local h = held[i]
    local e = Src.Engaged(h[1])
    if e ~= false then
      table.remove(held, i)
      Src.OnUnitCombat(h[1], h[2], h[3], h[4], h[5], true)
    elseif now - h.t >= HOLD then
      table.remove(held, i)
      Src.stats.notYours = Src.stats.notYours + 1
    end
  end
  if #held == 0 then holdFrame:SetScript("OnUpdate", nil) end
end
local function Hold(...)
  held[#held + 1] = { t = GetTime(), ... }
  if #held > 50 then table.remove(held, 1); Src.stats.notYours = Src.stats.notYours + 1 end
  if not holdFrame:GetScript("OnUpdate") then holdFrame:SetScript("OnUpdate", function() ns.Try("held", CheckHeld) end) end
end
Src.held = held

-- your numbers' spot: the screen's middle (your character), or your player frame's top if it's shown
function Src.SelfSpot()
  local db = ns.db
  if db.selfAnchor == "playerframe" and PlayerFrame and PlayerFrame:IsShown() then
    return PlayerFrame, "TOP", db.selfX, db.selfY
  end
  return UIParent, "CENTER", db.selfX, db.selfY
end

local function Anchor(unit)
  local db = ns.db
  if unit == "player" then
    local a, p, x, y = Src.SelfSpot()
    return a, p, x, y, nil, "self"
  end
  if unit:find("^nameplate%d") then
    if UnitIsUnit(unit, "player") then return nil end -- (your own nameplate: "player" covers it)
    if db.targetOnly and not UnitIsUnit(unit, "target") then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if ok and plate then return plate, db.plateAnchor or "CENTER", db.plateX, db.plateY, unit, "plate" end
    return false
  end
  if unit == "target" then
    if UnitIsUnit("target", "player") then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    if ok and plate then return nil end -- (its nameplate's own event covers it)
    if db.noPlateFallback and TargetFrame and TargetFrame:IsShown() then
      return TargetFrame, db.targetFramePoint or "TOP", db.targetFrameX or 0, db.targetFrameY or 10, nil, "targetframe"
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

-- again: a held hit looked at again (already counted)
function Src.OnUnitCombat(unit, event, flag, amount, school, again)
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
  if not again then st.events = st.events + 1 end
  if anchor == false then st.noAnchor = st.noAnchor + 1; return end
  local who = unit == "player" and "self" or (UnitCanAttack("player", unit) and "enemy" or "friend")
  if not Wanted(who, kind) then st.skipped = st.skipped + 1; return end
  -- enemies not fighting you: someone else's fight (their hits, not yours)
  if who == "enemy" and db.onlyMine and not again then
    local e = Src.Engaged(unit)
    if e == nil then st.hidden = st.hidden + 1
    elseif not e then Hold(unit, event, flag, amount, school); return end
  end
  local crit = flag == "CRITICAL" or flag == "CRUSHING"
  -- your heals one side, damage the other ("Split")
  if who == "self" and db.selfSplit then x = x + (kind == "heal" and 1 or -1) * (db.selfSplitGap or 140) / 2 end
  local o = { anchor = anchor, point = point, x = x, y = y, plateUnit = plateUnit, crit = crit, heal = kind == "heal" }
  if kind == "miss" then
    o.text, o.kind, o.color = Src.MissText(event), who == "self" and "selfMiss" or "miss", db.missColor
  elseif kind == "heal" then
    o.amount, o.kind, o.color = amount, who == "self" and "selfHeal" or "heal", db.healColor
  elseif who == "self" then
    o.amount, o.kind, o.color = amount, "selfHit", db.selfDamageColor
  else
    o.amount, o.kind = amount, crit and "crit" or "hit"
    o.color = (crit and db.critOwnColor and db.critColor) or (db.schoolColors and ns.Display.SchoolColor(school)) or db.damageColor
  end
  o.where = where
  local k = who .. " " .. kind .. (crit and " crit" or "")
  st.kinds[k] = (st.kinds[k] or 0) + 1
  if ns.Display.Show(o) then st.shown = st.shown + 1 end
end

ns.On("PLAYER_LOGIN", function()
  ns.Display.Apply()
  ns.On("UNIT_COMBAT", Src.OnUnitCombat)
  ns.On("NAME_PLATE_UNIT_REMOVED", function(unit) ns.Display.ClearUnit(unit) end)
  ns.On("PLAYER_TARGET_CHANGED", function()
    -- numbers by the target's unit frame were your last target's
    for s in pairs(ns.Display.live) do if s.anchor == TargetFrame then ns.Display.Free(s) end end
  end)
end)

-- /sct test (and the settings' preview): samples on your target's nameplate as they'd show there,
-- and by you. Returns whether your target had a nameplate.
function Src.Test()
  local db, D = ns.db, ns.Display
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
  local onPlate = UnitExists("target") and not UnitIsUnit("target", "player") and ok and plate
  if onPlate then
    local p = { anchor = plate, point = db.plateAnchor or "CENTER", x = db.plateX, y = db.plateY }
    local function on(t) for k, v in pairs(p) do t[k] = v end; return D.Show(t) end
    on({ kind = "hit", amount = 1234, color = (db.schoolColors and D.SchoolColor(1)) or db.damageColor })
    on({ kind = "crit", crit = true, amount = 4321, color = (db.critOwnColor and db.critColor) or (db.schoolColors and D.SchoolColor(4)) or db.damageColor })
    on({ kind = "heal", heal = true, amount = 567, color = db.healColor })
    on({ kind = "miss", text = Src.MissText("DODGE"), color = db.missColor })
  end
  local a, pt, x, y = Src.SelfSpot()
  local gap = db.selfSplit and (db.selfSplitGap or 140) / 2 or 0
  D.Show({ anchor = a, point = pt, x = x + gap, y = y, kind = "selfHeal", heal = true, amount = 890, color = db.healColor })
  D.Show({ anchor = a, point = pt, x = x - gap, y = y, kind = "selfHit", amount = 321, color = db.selfDamageColor })
  return onPlate and true or false
end

-- "Move": a box to drag where your numbers start (right-click or Move again: done)
local mover
local function PlaceMover()
  local a, p, x, y = Src.SelfSpot()
  mover:ClearAllPoints(); mover:SetPoint("CENTER", a, p, x, y)
end
function Src.ToggleMover()
  if not mover then
    mover = CreateFrame("Frame", "SiobiCombatTextMover", UIParent)
    mover:SetSize(170, 40); mover:SetFrameStrata("DIALOG")
    mover:SetMovable(true); mover:EnableMouse(true); mover:SetClampedToScreen(true)
    mover:RegisterForDrag("LeftButton")
    local bg = mover:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.15, 0.45, 0.9, 0.45)
    local t = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t:SetPoint("CENTER")
    t:SetText("Your numbers start here\nDrag; right-click when done")
    mover:SetScript("OnDragStart", function(self) self:StartMoving() end)
    mover:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      -- where it is now, from your spot's point, in the screen's units
      local a, p = Src.SelfSpot()
      local ui = UIParent:GetEffectiveScale()
      local mx, my = self:GetCenter()
      local ms = self:GetEffectiveScale() / ui
      mx, my = mx * ms, my * ms
      local as = a:GetEffectiveScale() / ui
      local ax, ay
      if p == "TOP" then ax, ay = a:GetCenter(); ay = a:GetTop() else ax, ay = a:GetCenter() end
      ax, ay = ax * as, ay * as
      ns.db.selfX, ns.db.selfY = math.floor(mx - ax + 0.5), math.floor(my - ay + 0.5)
      PlaceMover()
      if ns.OnSettingMoved then ns.OnSettingMoved() end
      Src.Test()
    end)
    mover:SetScript("OnMouseUp", function(self, b) if b == "RightButton" then self:Hide() end end)
    mover:Hide()
  end
  if mover:IsShown() then mover:Hide() else PlaceMover(); mover:Show() end
  return mover:IsShown()
end
function Src.HideMover() if mover then mover:Hide() end end
