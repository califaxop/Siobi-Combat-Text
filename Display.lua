-- The numbers: one engine for both screens (on you, over nameplates). A pool of font strings,
-- each on its own small frame anchored once to its spot (the screen's middle, your player frame,
-- or a nameplate), the text moved every frame along its path. Numbers over a nameplate keep their
-- (token, generation, plate) and are released the moment those stop matching (Plates.lua).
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
function D.Apply() pcall(holder.SetFrameStrata, holder, ns.db.strata or "HIGH") end
local free, live = {}, {}
D.live = live
local liveN = 0
local groups = {}   -- "self" or a nameplate token -> its live numbers, oldest first
D.groups = groups
D.stats = { created = 0, shown = 0, failed = 0, plateFailed = 0, dropped = 0, merged = 0, stale = 0, hidden = 0, released = 0 }
local level = 0
local function New()
  local s = table.remove(free)
  if not s then
    level = level + 1
    D.stats.created = D.stats.created + 1
    s = {}
    s.frame = CreateFrame("Frame", nil, holder)
    s.frame:SetSize(1, 1)
    s.frame:SetFrameLevel(level % 100 + 1)
    s.text = s.frame:CreateFontString(nil, "OVERLAY")
  end
  s.frame:Show(); s.frame:SetAlpha(1); s.frame:SetScale(1)
  return s
end
local function Free(s)
  if not live[s] then return end
  live[s] = nil
  liveN = liveN - 1
  local g = groups[s.key]
  if g then
    for i = #g, 1, -1 do if g[i] == s then table.remove(g, i); break end end
    if #g == 0 then groups[s.key] = nil end
  end
  s.frame:Hide(); s.frame:ClearAllPoints()
  s.anchor, s.unit, s.gen, s.key, s.look = nil, nil, nil, nil, nil
  free[#free + 1] = s
end
D.Free = Free
function D.Counts() return liveN, #free, D.stats.created end

-- a nameplate token's plate is gone, or the token now means another unit: its numbers go
function D.ReleaseUnit(unit)
  local g = groups[unit]
  if not g then return end
  for i = #g, 1, -1 do D.stats.released = D.stats.released + 1; Free(g[i]) end
end
function D.ClearAll() for s in pairs(live) do Free(s) end end
-- every number on one screen ("self" or "plates")
function D.ClearScreen(screen) for s in pairs(live) do if s.screen == screen then Free(s) end end end

local arcSide = 1
-- each path's distances, times its travel
local function Path(s)
  local a, t = s.anim, s.travel or 1
  if a == "verticalUp" or a == "verticalDown" then
    s.dist = VERTICAL * t
  elseif a == "fountain" then
    s.arcTop = math.random(ARC_TOP_MIN, ARC_TOP_MAX) * t
    s.arcBottom = -math.random(ARC_BOTTOM_MIN, ARC_BOTTOM_MAX) * t
    s.arcX = arcSide * math.random(ARC_X_MIN, ARC_X_MAX) * t
    arcSide = -arcSide
  elseif a == "rainfall" then
    s.dist = math.random(RAIN_Y_MIN, RAIN_Y_MAX) * t
    s.rainX = math.random(-RAIN_X_MAX, RAIN_X_MAX) * t
    s.rainY = -math.random(RAIN_START_MIN, RAIN_START_MAX)
  elseif a == "fireworks" then
    s.angle = math.random() * 2 * math.pi
    s.dist = math.random(80, 150) * t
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
  local P = ns.Plates
  for s in pairs(live) do
    local e, d = now - s.start, s.duration
    local anchor = s.anchor
    if e >= d then
      Free(s)
    elseif s.unit and not P.Valid(s.unit, s.gen, anchor) then
      D.stats.stale = D.stats.stale + 1; Free(s)    -- (its plate went, or its token's another unit's now)
    elseif not anchor:IsShown() then
      D.stats.hidden = D.stats.hidden + 1; Free(s)
    else
      local scale = s.scale
      if s.pop then scale = scale * Pop(e, d / 6) end
      local alpha = InExpo(e, s.alpha, -s.alpha, d)
      s.frame:SetAlpha(math.max(0, math.min(1, alpha)))
      s.frame:SetScale(math.max(0.05, scale))
      local x, y = Offset(s, e, d)
      -- (the frame sits on its anchor's point; only the text moves, in the frame's own scale)
      s.text:SetPoint("CENTER", s.frame, "CENTER", (s.x + x) / scale, (s.y + y) / scale)
    end
  end
  if liveN <= 0 then holder:SetScript("OnUpdate", nil) end
end
local function OnUpdate()
  if not ns.Try("animation", Step) then D.stats.failed = D.stats.failed + 1; D.ClearAll(); holder:SetScript("OnUpdate", nil) end
end

local function Num(amount)
  local fn = ns.db.numbers == "full" and BreakUpLargeNumbers or AbbreviateNumbers
  if fn then
    local ok, s = pcall(fn, amount)
    if ok and s ~= nil then return s end
  end
  return amount
end

-- the text's look: font (back to the game's if a font is gone, e.g. a SharedMedia one), outline, shadow
D.DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"
local function Style(fs, look)
  local size = math.max(6, math.min(120, tonumber(look.size) or 22))
  local outline = look.outline or ""
  local ok, set = pcall(fs.SetFont, fs, look.font or D.DEFAULT_FONT, size, outline)
  if not ok or set == false then pcall(fs.SetFont, fs, D.DEFAULT_FONT, size, outline) end
  local sh = look.shadow or 0
  fs:SetShadowColor(0, 0, 0, sh > 0 and 1 or 0)
  fs:SetShadowOffset(sh, -sh)
  local c = look.color or { 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3])
end
D.Style = Style -- (the settings' previews)

-- the format a number's drawn with: "+" on heals, crit marks, a merged count
local function Format(o, look, count)
  local f = "%s"
  if look.marks == "stars" then f = "*%s*" elseif look.marks == "bang" then f = "%s!" end
  if o.heal and ns.db.healPlus then f = "+" .. f end
  if count then f = f .. " x%d" end
  return f
end
D.Format = Format

-- draw o's text into s (the amount only ever handed to the game's own functions)
local function Draw(s, o, look, count)
  if o.text then return pcall(s.text.SetText, s.text, o.text) end
  local n = Num(o.amount)
  if count then
    if pcall(s.text.SetFormattedText, s.text, Format(o, look, count), n, count) then return true end
  end
  return pcall(s.text.SetFormattedText, s.text, Format(o, look), n)
end

-- the oldest in a list (filtered by channel), or in everything
local function Oldest(list, channel)
  if list then
    for _, x in ipairs(list) do if not channel or x.channel == channel then return x end end
    return nil
  end
  local oldest
  for x in pairs(live) do if not oldest or x.start < oldest.start then oldest = x end end
  return oldest
end
-- room for one more? Over a limit: the oldest goes (or, "skip", the new one does)
local function Room(o, key)
  local db, g = ns.db, groups[key]
  local skip = o.screen == "plates" and db.plates.overflow == "skip"
  local function limit(max, n, list, channel)
    if (max or 0) <= 0 or n < max then return true end
    if skip then return false end
    local x = Oldest(list, channel)
    if x then Free(x) end
    return true
  end
  local function count(channel)
    local n = 0
    for _, x in ipairs(g or {}) do if x.channel == channel then n = n + 1 end end
    return n
  end
  if o.screen == "plates" then
    local p = db.plates
    if g and (p.perPlateDamage or 0) > 0 and o.channel == "damage" and not limit(p.perPlateDamage, count("damage"), g, "damage") then return false end
    if g and (p.perPlateHeal or 0) > 0 and o.channel == "heal" and not limit(p.perPlateHeal, count("heal"), g, "heal") then return false end
    g = groups[key]
    if g and not limit(p.perPlate, #g, g) then return false end
  else
    if g and not limit(db.self.max, #g, g) then return false end
  end
  return limit(db.maxTotal, liveN, nil)
end

-- rapid hits of one kind on one plate: the newest number takes the live one's place, with a count
local function Merge(o, key, look)
  local g = groups[key]
  if not g then return false end
  local now = GetTime()
  for i = #g, 1, -1 do
    local x = g[i]
    if x.cat == o.cat and now - x.start <= (ns.db.plates.mergeWindow or 0.4) then
      x.count = (x.count or 1) + 1
      if not Draw(x, o, look, x.count) then return false end
      x.start = now
      Path(x)
      D.stats.merged = D.stats.merged + 1
      return true
    end
  end
  return false
end

local LANES = { 0, 1, -1, 2, -2 }
-- one number: o = { screen ("self" / "plates"), cat (Core's CATS), channel, heal, anchor, point,
-- x, y, unit and gen (a nameplate's), amount (maybe hidden) or text (a word) }
function D.Show(o)
  local db = ns.db
  local look = db.look[o.screen] and db.look[o.screen][o.cat]
  if not look then return false end
  local key = o.unit or "self"
  if o.screen == "plates" and db.plates.merge and o.amount ~= nil and Merge(o, key, look) then return true end
  if not Room(o, key) then D.stats.dropped = D.stats.dropped + 1; return false end
  local s = New()
  Style(s.text, look)
  if not Draw(s, o, look) then
    s.frame:Hide(); free[#free + 1] = s
    D.stats.failed = D.stats.failed + 1
    if o.screen == "plates" then D.stats.plateFailed = D.stats.plateFailed + 1; if D.OnPlateFailure then D.OnPlateFailure() end end
    return false
  end
  s.screen, s.cat, s.channel, s.key, s.count = o.screen, o.cat, o.channel, key, nil
  s.anchor, s.point, s.unit, s.gen = o.anchor, o.point or "CENTER", o.unit, o.gen
  s.frame:ClearAllPoints()
  if not pcall(s.frame.SetPoint, s.frame, "CENTER", o.anchor, s.point, 0, 0) then
    s.frame:Hide(); free[#free + 1] = s; D.stats.failed = D.stats.failed + 1
    return false
  end
  -- where it starts: the screen's spot, the category's own offset, then spread
  local x, y = (o.x or 0) + (look.x or 0), (o.y or 0) + (look.y or 0)
  local g = groups[key]
  if not g then g = { lane = 0 }; groups[key] = g end
  if o.screen == "plates" and db.plates.spread == "lanes" then
    x = x + LANES[g.lane % #LANES + 1] * (db.plates.spreadPx or 20)
    g.lane = g.lane + 1
  else
    local sc = (o.screen == "plates" and db.plates.spreadPx) or (db.self.spread or 0)
    if sc > 0 then x, y = x + (math.random() * 2 - 1) * sc, y + (math.random() * 2 - 1) * sc / 2 end
  end
  s.x, s.y = x, y
  s.anim = look.anim or "verticalUp"
  s.travel = look.travel or 1
  s.duration = math.max(0.3, look.duration or 1.2)
  s.scale = 1
  s.pop = ns.CAT[o.cat] and ns.CAT[o.cat][4] and look.pop
  s.alpha = look.alpha or 1
  s.start = GetTime()
  Path(s)
  live[s] = true
  liveN = liveN + 1
  g[#g + 1] = s
  D.stats.shown = D.stats.shown + 1
  if not holder:GetScript("OnUpdate") then holder:SetScript("OnUpdate", OnUpdate) end
  Step()
  return true
end

-- can this client draw a number at all? (Game.lua checks before switching the game's numbers off)
function D.SelfTest()
  local s = New()
  Style(s.text, ns.db.look.plates.hit)
  local ok = Draw(s, { amount = 1234 }, ns.db.look.plates.hit)
  s.frame:Hide(); free[#free + 1] = s
  D.selfTest = ok and true or false
  return D.selfTest
end
