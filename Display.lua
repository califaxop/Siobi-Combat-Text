-- The numbers: a pool of font strings, each on its own small frame, anchored to a nameplate, your
-- target's unit frame or the screen's middle (you), and moved every frame along its path.
-- The paths and the crit "pop" follow NameplateSCT's (MIT: Copyright (c) 2020 Justwait; see
-- LICENSE-NameplateSCT.txt): vertical, fountain (an arc to either side), rainfall, fireworks.
-- A hidden amount is only ever handed to the game's own functions (AbbreviateNumbers /
-- BreakUpLargeNumbers, SetFormattedText): never compared, measured or added.
local _, ns = ...
local D = {}
ns.Display = D

local VERTICAL = 75
local ARC_X_MIN, ARC_X_MAX, ARC_TOP_MIN, ARC_TOP_MAX, ARC_BOTTOM_MIN, ARC_BOTTOM_MAX = 50, 150, 10, 50, 10, 50
local RAIN_X_MAX, RAIN_Y_MIN, RAIN_Y_MAX, RAIN_START_MIN, RAIN_START_MAX = 75, 50, 100, 5, 15
local FIREWORKS_RADIUS = 30

D.ANIMS = { { "verticalUp", "Up" }, { "verticalDown", "Down" }, { "fountain", "Fountain" }, { "rainfall", "Rainfall" },
  { "fireworks", "Fireworks" }, { "static", "Still" } }

-- colours by spell school (NameplateSCT's); a mix of schools takes its lowest one's
local SCHOOL = { [1] = { 1, 1, 0 }, [2] = { 1, 0.9, 0.5 }, [4] = { 1, 0.5, 0 }, [8] = { 0.3, 1, 0.3 },
  [16] = { 0.5, 1, 1 }, [32] = { 0.5, 0.5, 1 }, [64] = { 1, 0.5, 1 } }
function D.SchoolColor(mask)
  if type(mask) ~= "number" or ns.isSecret(mask) then return nil end
  local bit = 1
  while bit <= 64 do
    if mask % (bit * 2) >= bit then return SCHOOL[bit] end
    bit = bit * 2
  end
end

-- easing
local function InQuad(t, b, c, d) t = t / d; return c * t * t + b end
local function InExpo(t, b, c, d) if t == 0 then return b end; return c * 2 ^ (10 * (t / d - 1)) + b - c * 0.001 end
local function OutQuint(t, b, c, d) t = t / d - 1; return c * (t ^ 5 + 1) + b end
local function InQuint(t, b, c, d) t = t / d; return c * t ^ 5 + b end
-- fireworks: CSS linear() points (an overshoot, then settle)
local LINEAR = { { 0, 0 }, { 0.036, 0.21 }, { 0.074, 0.402 }, { 0.113, 0.568 }, { 0.153, 0.711 }, { 0.194, 0.83 },
  { 0.237, 0.929 }, { 0.282, 1.008 }, { 0.33, 1.067 }, { 0.389, 1.111 }, { 0.454, 1.13 }, { 0.501, 1.13 },
  { 0.585, 1.111 }, { 0.755, 1.044 }, { 0.873, 1.01 }, { 1, 1 } }
local function Linear(p)
  if p <= 0 then return 0 end
  if p >= 1 then return 1 end
  for i = 1, #LINEAR - 1 do
    local a, b = LINEAR[i], LINEAR[i + 1]
    if p < b[1] then return a[2] + (b[2] - a[2]) * (p - a[1]) / (b[1] - a[1]) end
  end
  return 1
end
-- an arc: y at progress 0 = start, 0.5 = top, 1 = bottom
local function Arc(p, xDist, yTop, yBottom)
  local a = 4 * yTop - 2 * yBottom
  local b = 4 * yTop - yBottom
  return p * xDist, -a * p * p + b * p
end
-- the crit pop: half size, up to double in the first sixth, back to normal
local function Pop(e, d)
  if e >= d then return 1 end
  if e / d < 0.5 then return OutQuint(e, 0.5, 1.5, d / 2) end
  return InQuint(e - d / 2, 2, -1, d / 2)
end

-- the pool
local holder = CreateFrame("Frame", "SiobiCombatTextFrame", UIParent)
holder:SetAllPoints(UIParent)
holder:SetFrameStrata("HIGH")
local free, live = {}, {}
D.live = live
local level = 0
local function New()
  local s = table.remove(free)
  if not s then
    level = level + 1
    s = {}
    s.frame = CreateFrame("Frame", nil, holder)
    s.frame:SetSize(1, 1)
    s.frame:SetFrameLevel(level % 100 + 1)
    s.text = s.frame:CreateFontString(nil, "OVERLAY")
    s.text:SetPoint("CENTER")
  end
  s.frame:Show(); s.frame:SetAlpha(1); s.frame:SetScale(1)
  return s
end
local function Free(s)
  live[s] = nil
  s.frame:Hide(); s.frame:ClearAllPoints()
  s.anchor, s.unit, s.plateUnit = nil, nil, nil
  free[#free + 1] = s
end
D.Free = Free

-- a nameplate's unit is gone (or its token now means another unit): its numbers go
function D.ClearUnit(unit)
  for s in pairs(live) do if s.plateUnit == unit then Free(s) end end
end
function D.ClearAll() for s in pairs(live) do Free(s) end end

local arcSide = 1
local function Path(s)
  local a = s.anim
  if a == "verticalUp" or a == "verticalDown" then
    s.dist = VERTICAL
  elseif a == "fountain" then
    s.arcTop = math.random(ARC_TOP_MIN, ARC_TOP_MAX)
    s.arcBottom = -math.random(ARC_BOTTOM_MIN, ARC_BOTTOM_MAX)
    s.arcX = arcSide * math.random(ARC_X_MIN, ARC_X_MAX)
    arcSide = -arcSide
  elseif a == "rainfall" then
    s.dist = math.random(RAIN_Y_MIN, RAIN_Y_MAX)
    s.rainX = math.random(-RAIN_X_MAX, RAIN_X_MAX)
    s.rainY = -math.random(RAIN_START_MIN, RAIN_START_MAX)
  elseif a == "fireworks" then
    s.angle = math.random() * 2 * math.pi
    s.dist = math.random(80, 150)
  end
end
local function Offset(s, e, d)
  local a = s.anim
  if a == "verticalUp" then return 0, InQuad(e, 0, s.dist, d)
  elseif a == "verticalDown" then return 0, InQuad(e, 0, -s.dist, d)
  elseif a == "fountain" then return Arc(e / d, s.arcX, s.arcTop, s.arcBottom)
  elseif a == "rainfall" then return s.rainX, s.rainY + InQuad(e, 0, -s.dist, d)
  elseif a == "fireworks" then
    local r = FIREWORKS_RADIUS + s.dist * Linear(e / d)
    return r * math.cos(s.angle), r * math.sin(s.angle)
  end
  return 0, 0
end

local function Step()
  local now = GetTime()
  for s in pairs(live) do
    local e, d = now - s.start, s.duration
    local anchor = s.anchor
    if e >= d or not anchor or not anchor:IsShown() then
      Free(s)
    else
      local scale = s.scale
      if s.pop then scale = scale * Pop(e, d / 6) end
      local alpha = s.alpha
      -- nameplates that aren't your target: smaller and fainter (followed as your target changes)
      if s.plateUnit and ns.db.offTarget and not UnitIsUnit(s.plateUnit, "target") then
        scale, alpha = scale * ns.db.offTargetScale, alpha * ns.db.offTargetAlpha
      end
      alpha = InExpo(e, alpha, -alpha, d)
      s.frame:SetAlpha(math.max(0, math.min(1, alpha)))
      s.frame:SetScale(math.max(0.05, scale))
      local x, y = Offset(s, e, d)
      x, y = (s.x + x) / scale, (s.y + y) / scale -- (a frame's offsets are in its own scale)
      s.frame:ClearAllPoints()
      local ok = pcall(s.frame.SetPoint, s.frame, "CENTER", anchor, s.point or "CENTER", x, y)
      if not ok then Free(s) end
    end
  end
  if not next(live) then holder:SetScript("OnUpdate", nil) end
end

local function Num(amount)
  local fn = ns.db.numbers == "full" and BreakUpLargeNumbers or AbbreviateNumbers
  if fn then
    local ok, s = pcall(fn, amount)
    if ok and s ~= nil then return s end
  end
  return amount
end

-- one number: o = { anchor, point, x, y, plateUnit, kind ("hit", "crit", "heal", "miss", "self"),
-- crit, heal, amount (maybe hidden), text (a word instead), color }
function D.Show(o)
  local db = ns.db
  local s = New()
  s.text:SetFont(db.font, db.size, db.outline or "")
  local ok
  if o.text then ok = pcall(s.text.SetText, s.text, o.text)
  else ok = pcall(s.text.SetFormattedText, s.text, o.heal and "+%s" or "%s", Num(o.amount)) end
  if not ok then Free(s); return false end
  local c = o.color or { 1, 1, 1 }
  s.text:SetTextColor(c[1], c[2], c[3])
  s.anchor, s.point, s.plateUnit = o.anchor, o.point, o.plateUnit
  s.x, s.y = o.x or 0, o.y or 0
  s.anim = db.anim[o.kind] or "verticalUp"
  s.duration = math.max(0.3, db.duration or 1.2)
  s.scale = o.crit and db.critScale or 1
  s.pop = o.crit and db.critPop
  s.alpha = 1
  s.start = GetTime()
  Path(s)
  live[s] = true
  if not holder:GetScript("OnUpdate") then holder:SetScript("OnUpdate", function() ns.Try("animation", Step) end) end
  Step()
  return true
end
