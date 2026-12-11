-- A stand-in for the game client, just enough for Siobi Combat Text's files to load and run
-- (tests/run.lua). Hidden ("secret") values are tables marked secret: the real client is stricter
-- (it errors on comparing or measuring one), so these tests can't prove a hidden value is never
-- compared; Display.lua only ever hands one to the game's functions.
MOCK = { now = 100, updaters = {}, events = {}, cvars = {}, plates = {},
  -- unit tokens -> the unit they mean ("P" is you)
  units = { player = "P" }, hostile = {} }

function MOCK.Secret(v) return { secret = true, v = v } end
issecretvalue = function(v) return type(v) == "table" and v.secret == true end

local function obj(name)
  local o = { _scripts = {}, _shown = true, _alpha = 1, _scale = 1, _name = name, _points = {} }
  if name then _G[name] = o end
  return setmetatable(o, { __index = function(_, k)
    local m = MOCK.methods[k]
    if m then return m end
    if not k:find("^%u") or k:find("_") then return nil end -- (fields: unset; methods: CamelCase)
    if k:find("^Create") then return function() return obj() end end
    if k:find("^Get") then return function() return nil end end
    return function() end
  end })
end
MOCK.obj = obj
MOCK.methods = {
  Show = function(s) s._shown = true end,
  Hide = function(s) local was = s._shown; s._shown = false; if was and s._scripts.OnHide then s._scripts.OnHide(s) end end,
  SetShown = function(s, v) s._shown = v and true or false end,
  IsShown = function(s) return s._shown end, IsVisible = function(s) return s._shown end,
  SetAlpha = function(s, a) s._alpha = a end, GetAlpha = function(s) return s._alpha end,
  SetScale = function(s, a) s._scale = a end, GetScale = function(s) return s._scale end,
  GetEffectiveScale = function(s) return s._scale end,
  SetScript = function(s, n, f)
    s._scripts[n] = f
    if n == "OnUpdate" and f and s._name ~= "SiobiCombatTextFrame" then table.insert(MOCK.updaters, function(...) return f(s, select(2, ...)) end) end
  end,
  HookScript = function(s, n, f)
    local prev = s._scripts[n]
    s._scripts[n] = prev and function(...) prev(...); f(...) end or f
  end,
  GetScript = function(s, n) return s._scripts[n] end,
  RegisterEvent = function(s, e) MOCK.events[e] = MOCK.events[e] or {}; table.insert(MOCK.events[e], s) end,
  RegisterUnitEvent = function(s, e) MOCK.events[e] = MOCK.events[e] or {}; table.insert(MOCK.events[e], s) end,
  ClearAllPoints = function(s) s._points = {} end,
  SetPoint = function(s, p, rel, rp, x, y) s._points[#s._points + 1] = { p, rel, rp, x, y } end,
  SetAllPoints = function() end,
  GetSize = function() return 45, 45 end, GetWidth = function() return 600 end, GetHeight = function() return 800 end,
  GetFrameLevel = function() return 5 end, GetName = function(s) return s._name end,
  SetText = function(s, t) s._text = t end, GetText = function(s) return s._text or "" end,
  -- (the game draws a hidden value it's given: here the text is marked hidden too)
  SetFormattedText = function(s, f, ...)
    for _, v in ipairs({ ... }) do if issecretvalue(v) then s._text = MOCK.Secret(f); return end end
    s._text = string.format(f, ...)
  end,
  SetFont = function(s, path, size, flags)
    if MOCK.badFonts and MOCK.badFonts[path] then return false end
    s._font = { path, size, flags }; return true
  end,
  SetFrameStrata = function(s, v) s._strata = v end, GetFrameStrata = function(s) return s._strata or "MEDIUM" end,
  GetCenter = function(s) return s._cx or 500, s._cy or 400 end, GetTop = function(s) return s._top or 800 end,
  SetTextColor = function(s, r, g, b) s._color = { r, g, b } end,
  GetStringHeight = function() return 40 end, GetStringWidth = function() return 40 end,
  HasFocus = function() return false end, GetChecked = function() return false end, GetValue = function() return 1 end,
  GetParent = function(s) return s._parent end, IsForbidden = function() return false end,
  GetChildren = function() end, GetRegions = function() end,
}
CreateFrame = function(kind, name, parent)
  local o = obj(name)
  o._parent = parent
  return o
end
UIParent = obj("UIParent"); GameTooltip = obj("GameTooltip"); TargetFrame = obj("TargetFrame"); PlayerFrame = obj("PlayerFrame")
MinimalSliderWithSteppersMixin = { Label = { Right = 2 }, Event = { OnValueChanged = "OnValueChanged" } }

-- events: every frame that registered it, as the game would
function MOCK.Fire(e, ...)
  for _, f in ipairs(MOCK.events[e] or {}) do
    if f._scripts.OnEvent then f._scripts.OnEvent(f, e, ...) end
  end
end
-- one frame of time passing (the numbers' OnUpdate)
function MOCK.Tick(dt)
  MOCK.now = MOCK.now + (dt or 0.1)
  local h = SiobiCombatTextFrame
  if h._scripts.OnUpdate then h._scripts.OnUpdate(h, dt or 0.1) end
end

-- units and nameplates: MOCK.units[token] = unit id; MOCK.plates[token] = its plate frame
local function id(u) return MOCK.units[u] end
UnitIsUnit = function(a, b) return id(a) ~= nil and id(a) == id(b) end
UnitExists = function(u) return id(u) ~= nil end
UnitCanAttack = function(_, u) return MOCK.hostile[id(u)] == true end
-- threat lists: MOCK.threat[who][enemy id] = status (0-3) or nil (not on its list); hidden: secret
MOCK.threat = { player = {}, pet = {} }
UnitThreatSituation = function(who, u)
  if MOCK.threatHidden then return MOCK.Secret(0) end
  local t = MOCK.threat[who]
  return t and t[id(u)]
end
-- nameplates: MOCK.plates[token] = its plate frame (forbidden: plate._forbidden)
C_NamePlate = {
  GetNamePlateForUnit = function(u, includeForbidden)
    local p = MOCK.plates[u]
    if not p then
      local want = id(u)
      if not want then return nil end
      for tok, plate in pairs(MOCK.plates) do if id(tok) == want then p = plate end end
    end
    if p and p._forbidden and not includeForbidden then return nil end
    return p
  end,
  GetNamePlates = function()
    local t = {}
    for tok, p in pairs(MOCK.plates) do p.namePlateUnitToken = tok; t[#t + 1] = p end
    return t
  end,
}
-- a plate for a token (a new frame unless one is given: the game reuses its frames)
function MOCK.Plate(token, unitId, hostile, frame)
  MOCK.units[token] = unitId
  MOCK.hostile[unitId] = hostile and true or nil
  local p = frame or obj("Plate_" .. token)
  p._shown = true
  MOCK.plates[token] = p
  return p
end
function MOCK.Unplate(token)
  MOCK.plates[token] = nil
  MOCK.units[token] = nil
end
MOCK.methods.IsForbidden = function(s) return s._forbidden == true end
InCombatLockdown = function() return MOCK.combat == true end

-- the game's number functions (a hidden value stays hidden)
AbbreviateNumbers = function(v) if issecretvalue(v) then return MOCK.Secret("abbr") end; return tostring(v) end
BreakUpLargeNumbers = function(v) if issecretvalue(v) then return MOCK.Secret("full") end; return tostring(v) end
COMBAT_TEXT_DODGE = "Dodge"; COMBAT_TEXT_PARRY = "Parry"

GetCVar = function(n) return MOCK.cvars[n] end
SetCVar = function(n, v) MOCK.cvars[n] = tostring(v) end
GetTime = function() return MOCK.now end
GetCursorInfo = function() end
SlashCmdList = {}
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
format = string.format
MOCK.printed = {}
print = function(...) local t = {}; for i, v in ipairs({ ... }) do t[i] = tostring(v) end; MOCK.printed[#MOCK.printed + 1] = table.concat(t, " ") end
tinsert = table.insert; tremove = table.remove
Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = function() end, OpenToCategory = function() end }
UISpecialFrames = {}
PlaySound = function() end; SOUNDKIT = {}
ClearCursor = function() end
-- the game's defaults for its settings (MOCK.cvarDefaults), and its numbers' font
MOCK.cvarDefaults = {}
GetCVarDefault = function(n) return MOCK.cvarDefaults[n] end
DAMAGE_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
SHOW_DAMAGE_TEXT = "Damage"; SHOW_COMBAT_HEALING = "Healing"
