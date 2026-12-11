-- What happens to you: UNIT_COMBAT (unit, event, flag, amount, school), the only combat event an
-- addon gets on Forever, for "player": heals you get, damage you take, attacks you dodged. The
-- amount is hidden from addons but drawn by the game (Display.lua). Numbers on other units aren't
-- drawn: UNIT_COMBAT doesn't say whose hit it was (another player's on the same enemy look the
-- same), so your damage and heals on others are the game's own numbers (Game.lua), which do.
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
Src.stats = { events = 0, shown = 0, skipped = 0, kinds = {} }

-- your numbers' spot: the screen's middle (your character), or your player frame's top if it's shown
function Src.SelfSpot()
  local db = ns.db
  if db.selfAnchor == "playerframe" and PlayerFrame and PlayerFrame:IsShown() then
    return PlayerFrame, "TOP", db.selfX, db.selfY
  end
  return UIParent, "CENTER", db.selfX, db.selfY
end

function Src.OnUnitCombat(unit, event, flag, amount, school)
  local db = ns.db
  if not (db and db.enabled) or unit ~= "player" then return end
  local kind
  if event == "WOUND" then kind = "damage"
  elseif event == "HEAL" then kind = "heal"
  elseif MISS_EN[event] then kind = "miss"
  else return end -- (ENERGIZE and the rest: not numbers on a character)
  local st = Src.stats
  st.events = st.events + 1
  local on = (kind == "heal" and db.selfHeals) or (kind == "damage" and db.selfDamage) or (kind == "miss" and db.selfMisses)
  if not on then st.skipped = st.skipped + 1; return end
  local crit = flag == "CRITICAL" or flag == "CRUSHING"
  local anchor, point, x, y = Src.SelfSpot()
  -- your heals one side, damage the other ("Split")
  if db.selfSplit then x = x + (kind == "heal" and 1 or -1) * (db.selfSplitGap or 140) / 2 end
  local o = { anchor = anchor, point = point, x = x, y = y, crit = crit, heal = kind == "heal" }
  if kind == "miss" then
    o.text, o.kind, o.color = Src.MissText(event), "selfMiss", db.missColor
  elseif kind == "heal" then
    o.amount, o.kind, o.color = amount, "selfHeal", db.healColor
  else
    o.amount, o.kind, o.color = amount, "selfHit", db.selfDamageColor
  end
  local k = kind .. (crit and " crit" or "")
  st.kinds[k] = (st.kinds[k] or 0) + 1
  if ns.Display.Show(o) then st.shown = st.shown + 1 end
end

ns.On("PLAYER_LOGIN", function()
  ns.Display.Apply()
  ns.On("UNIT_COMBAT", Src.OnUnitCombat)
end)

-- /sct test (and the settings' preview): samples by you, as they'd show
function Src.Test()
  local db, D = ns.db, ns.Display
  local a, pt, x, y = Src.SelfSpot()
  local gap = db.selfSplit and (db.selfSplitGap or 140) / 2 or 0
  D.Show({ anchor = a, point = pt, x = x + gap, y = y, kind = "selfHeal", heal = true, amount = 890, color = db.healColor })
  D.Show({ anchor = a, point = pt, x = x + gap, y = y, kind = "selfHeal", heal = true, crit = true, amount = 1780, color = db.healColor })
  D.Show({ anchor = a, point = pt, x = x - gap, y = y, kind = "selfHit", amount = 321, color = db.selfDamageColor })
  D.Show({ anchor = a, point = pt, x = x - gap, y = y, kind = "selfMiss", text = Src.MissText("DODGE"), color = db.missColor })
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
