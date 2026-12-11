-- The event processor: UNIT_COMBAT (unit, event, flag, amount, school), the only combat event an
-- addon gets on WoW: Forever, sorted into a category (Core's CATS) and sent to the display.
--   "player"      -> on you (always SCT's: the game gives you no nameplate)
--   "nameplateN"  -> over that nameplate, in mode A only ("Everyone's": UNIT_COMBAT doesn't say
--                    whose hit it was, so other players' hits and heals on that unit show too)
--   anything else -> ignored: "target", "softenemy", "targettarget"... are the same hit again
--                    (probe: 18 of 18 hits on a target with a nameplate came as both)
-- In mode B ("Only yours", the default) your numbers over others are the game's own (Game.lua).
-- The amount is hidden from addons: it's only handed on, never compared, measured or logged.
local _, ns = ...
local Src = {}
ns.Source = Src

-- the miss words: the game's own strings where it has them; each its own category
local MISS = { MISS = "COMBAT_TEXT_MISS", DODGE = "COMBAT_TEXT_DODGE", PARRY = "COMBAT_TEXT_PARRY",
  BLOCK = "COMBAT_TEXT_BLOCK", RESIST = "COMBAT_TEXT_RESIST", IMMUNE = "COMBAT_TEXT_IMMUNE",
  EVADE = "COMBAT_TEXT_EVADE", DEFLECT = "COMBAT_TEXT_DEFLECT", REFLECT = "COMBAT_TEXT_REFLECT",
  ABSORB = "COMBAT_TEXT_ABSORB", MISFIRE = "COMBAT_TEXT_MISFIRE" }
local MISS_EN = { MISS = "Miss", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", RESIST = "Resist", IMMUNE = "Immune",
  EVADE = "Evade", DEFLECT = "Deflect", REFLECT = "Reflect", ABSORB = "Absorb", MISFIRE = "Misfire" }
local MISS_CAT = { MISS = "miss", DODGE = "dodge", PARRY = "parry", BLOCK = "block", RESIST = "resist", IMMUNE = "immune",
  ABSORB = "absorb", EVADE = "avoid", DEFLECT = "avoid", REFLECT = "avoid", MISFIRE = "avoid" }
function Src.MissText(event)
  local g = MISS[event] and _G[MISS[event]]
  return (type(g) == "string" and g ~= "") and g or MISS_EN[event]
end

-- an event's category: WOUND (CRITICAL / CRUSHING: crit), HEAL (CRITICAL), the miss words.
-- nil for the rest (ENERGIZE...: not a number on a character)
function Src.Classify(event, flag)
  if event == "WOUND" then
    if flag == "CRITICAL" or flag == "CRUSHING" then return "crit" end
    return "hit"
  elseif event == "HEAL" then
    if flag == "CRITICAL" then return "critHeal" end
    return "heal"
  end
  return MISS_CAT[event]
end

-- what's been seen since login (/sct status): received, drawn, and why the rest weren't
Src.stats = { events = 0, shown = 0, ignored = {}, tokens = {}, kinds = {}, school = {} }
local function Ignore(why) local t = Src.stats.ignored; t[why] = (t[why] or 0) + 1 end
Src.Ignore = Ignore
-- a token's kind ("player", "nameplate", "target", "party"...), and the reasons by kind: kept,
-- so an event costs no new strings
local kindOf = setmetatable({}, { __index = function(t, unit)
  local k = unit == "player" and "player" or (unit:find("^nameplate%d") and "nameplate") or (unit:gsub("%d+$", ""))
  t[unit] = k
  return k
end })
local otherToken = setmetatable({}, { __index = function(t, k)
  local v = "same hit under another token (" .. k .. ")"; t[k] = v; return v
end })
local notNumber = setmetatable({}, { __index = function(t, k) local v = "not a number (" .. k .. ")"; t[k] = v; return v end })
local platesWhy = setmetatable({}, { __index = function(t, k) local v = "nameplates: " .. k; t[k] = v; return v end })

-- your numbers' spot: the screen's middle (your character), or your player frame's top if it's shown
function Src.SelfSpot()
  local c = ns.db.self
  if c.anchor == "playerframe" and PlayerFrame and PlayerFrame:IsShown() then
    return PlayerFrame, "TOP", c.x, c.y
  end
  return UIParent, "CENTER", c.x, c.y
end

-- a reused event for the display (no table per event)
local ev = {}
local function Event(screen, cat, amount, text)
  for k in pairs(ev) do ev[k] = nil end
  local c = ns.CAT[cat]
  ev.screen, ev.cat, ev.channel, ev.heal = screen, cat, c[3], c[3] == "heal"
  if text then ev.text = text else ev.amount = amount end
  return ev
end

-- a yes/no about a unit the game may hide: true, false, or nil (hidden or failed)
local function Ask(fn, a, b)
  local ok, v = pcall(fn, a, b)
  if not ok or ns.isSecret(v) then return nil end
  return v and true or false
end

-- on you
local function OnYou(cat, event, amount)
  local c, channel = ns.db.self, ns.CAT[cat][3]
  local on = (channel == "heal" and c.heals) or (channel == "damage" and c.damage) or (channel == "miss" and c.misses)
  if not on then Ignore("on you: off in settings"); return end
  local o = Event("self", cat, amount, channel == "miss" and Src.MissText(event) or nil)
  local anchor, point, x, y = Src.SelfSpot()
  -- your heals one side, damage the other ("Split")
  if c.split then x = x + (channel == "heal" and 1 or -1) * (c.gap or 140) / 2 end
  o.anchor, o.point, o.x, o.y = anchor, point, x, y
  return ns.Display.Show(o)
end

-- which units a plate's numbers show for. Unknown (the game hid the answer): shown only when
-- the answer wouldn't matter (both choices on)
local function Wanted(unit)
  local p = ns.db.plates
  if not (p.enemies and p.friends) then
    local enemy = Ask(UnitCanAttack, "player", unit)
    if enemy == nil then return false, "couldn't tell enemy or friend" end
    if enemy and not p.enemies then return false, "enemies off" end
    if not enemy and not p.friends then return false, "friends off" end
  end
  if not (p.target and p.others) then
    local isTarget = Ask(UnitIsUnit, unit, "target")
    if isTarget == nil then return false, "couldn't tell if it's your target" end
    if isTarget and not p.target then return false, "your target off" end
    if not isTarget and not p.others then return false, "other units off" end
  end
  return true
end

-- over a nameplate (mode A)
local function OnPlate(unit, cat, event, amount)
  local p = ns.db.plates
  if p.mode ~= "all" then Ignore("nameplates: the game's own (mode B)"); return end
  local c = ns.CAT[cat]
  if (c[3] == "damage" and not p.damage) or (c[3] == "heal" and not p.heals) or (c[3] == "miss" and not p.misses)
    or (c[4] and not p.crits) then
    Ignore("nameplates: off in settings"); return
  end
  local me = Ask(UnitIsUnit, unit, "player")
  if me == nil then Ignore("couldn't tell if it's your own nameplate"); return end
  if me then Ignore("your own nameplate (on you covers it)"); return end
  local plate, gen = ns.Plates.Resolve(unit)
  if not plate then Ignore("no nameplate to draw on"); return end
  local ok, why = Wanted(unit)
  if not ok then Ignore(platesWhy[why]); return end
  local o = Event("plates", cat, amount, c[3] == "miss" and Src.MissText(event) or nil)
  o.anchor, o.point, o.x, o.y, o.unit, o.gen = plate, p.point or "TOP", p.x or 0, p.y or 0, unit, gen
  if c[3] == "heal" and p.separate then o.x, o.y = o.x + (p.healX or 0), o.y + (p.healY or 0) end
  return ns.Display.Show(o)
end

function Src.OnUnitCombat(unit, event, flag, amount, school)
  local db, st = ns.db, Src.stats
  if not db then return end
  st.events = st.events + 1
  if type(unit) ~= "string" or ns.isSecret(unit) then Ignore("no readable unit"); return end
  local tk = kindOf[unit]
  st.tokens[tk] = (st.tokens[tk] or 0) + 1
  if not db.enabled then Ignore("switched off"); return end
  if ns.isSecret(event) or ns.isSecret(flag) then Ignore("event or flag hidden"); return end
  local sk = school == nil and "missing" or (ns.isSecret(school) and "hidden" or type(school))
  st.school[sk] = (st.school[sk] or 0) + 1
  if tk ~= "player" and tk ~= "nameplate" then Ignore(otherToken[tk]); return end
  local cat = Src.Classify(event, flag)
  if not cat then Ignore(notNumber[tostring(event)]); return end
  local k = tk .. " " .. cat
  st.kinds[k] = (st.kinds[k] or 0) + 1
  local shown
  if tk == "player" then shown = OnYou(cat, event, amount) else shown = OnPlate(unit, cat, event, amount) end
  if shown then st.shown = st.shown + 1 elseif shown == false then Ignore("not drawn (limit or failure)") end
end

ns.On("PLAYER_LOGIN", function()
  ns.Display.Apply()
  ns.Plates.Start()
  ns.On("UNIT_COMBAT", Src.OnUnitCombat)
end)

-- /sct test (and the settings' preview): samples on you, and (mode A) over your target's
-- nameplate as they'd show there. Returns whether there was a target plate to show them on.
function Src.Test()
  local db, D = ns.db, ns.Display
  local c = db.self
  local a, pt, x, y = Src.SelfSpot()
  local gap = c.split and (c.gap or 140) / 2 or 0
  local function on(cat, dx, amount, text)
    local o = Event("self", cat, amount, text)
    o.anchor, o.point, o.x, o.y = a, pt, x + dx, y
    D.Show(o)
  end
  on("heal", gap, 890); on("critHeal", gap, 1780); on("hit", -gap, 321); on("dodge", -gap, nil, Src.MissText("DODGE"))
  local p = db.plates
  if p.mode ~= "all" then return false end
  local unit = ns.Plates.TargetToken()
  if not unit then return false end
  local plate, gen = ns.Plates.Resolve(unit)
  if not plate then return false end
  local function onPlate(cat, amount, text)
    local o = Event("plates", cat, amount, text)
    o.anchor, o.point, o.x, o.y, o.unit, o.gen = plate, p.point or "TOP", p.x or 0, p.y or 0, unit, gen
    if o.heal and p.separate then o.x, o.y = o.x + (p.healX or 0), o.y + (p.healY or 0) end
    D.Show(o)
  end
  onPlate("hit", 1234); onPlate("crit", 4321); onPlate("heal", 567); onPlate("parry", nil, Src.MissText("PARRY"))
  return true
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
      ns.db.self.x, ns.db.self.y = math.floor(mx - ax + 0.5), math.floor(my - ay + 0.5)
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
