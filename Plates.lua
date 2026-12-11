-- The nameplate manager: which plate each nameplate token means right now.
--
-- The game reuses both plates (a plate frame returns later for another unit) and tokens
-- ("nameplate3" goes to the next unit that gets a plate), so neither identifies a unit for good.
-- Each time a token gets a plate it gets a new generation number; a number on screen remembers
-- (token, generation, plate) and is released when they no longer match: when the plate is
-- removed, when the token comes back for another unit, or when the token's plate changes.
-- Plates are never measured (the game forbids measuring their parts: "Can't measure restricted
-- regions"); numbers are only anchored to them. Forbidden plates (friendly ones in instances)
-- can't be drawn on and are skipped. See docs/API_COMPATIBILITY.md.
local _, ns = ...
local P = {}
ns.Plates = P

local byUnit, genOf = {}, {}   -- token -> plate frame, token -> its generation
local plateUnit = {}           -- plate frame -> the token it's under now
local gen = 0
P.stats = { added = 0, removed = 0, readded = 0, recycled = 0, moved = 0, forbidden = 0, missing = 0, scans = 0, most = 0 }
P.api = {}                     -- what this client has (/sct status)

local function Release(unit)
  if ns.Display then ns.Display.ReleaseUnit(unit) end
end

-- the plate for a token, if it can be drawn on
function P.Lookup(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit, false)
  if not ok or not plate then return nil end
  local fok, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
  if not fok or forbidden then P.stats.forbidden = P.stats.forbidden + 1; return nil end
  return plate
end

local function Count()
  local n = 0
  for _ in pairs(byUnit) do n = n + 1 end
  if n > P.stats.most then P.stats.most = n end
  return n
end
P.Count = Count

function P.Remove(unit)
  local plate = byUnit[unit]
  if plate and plateUnit[plate] == unit then plateUnit[plate] = nil end
  byUnit[unit], genOf[unit] = nil, nil
  Release(unit) -- (always: numbers under this token are never carried to the next unit)
end

-- a token got a plate (NAME_PLATE_UNIT_ADDED, or found on a rescan / on an event)
function P.Add(unit, plate)
  if byUnit[unit] then P.stats.readded = P.stats.readded + 1 end
  P.Remove(unit)
  plate = plate or P.Lookup(unit)
  if not plate then P.stats.missing = P.stats.missing + 1; return nil end
  local other = plateUnit[plate]
  if other and other ~= unit then P.stats.moved = P.stats.moved + 1; P.Remove(other) end
  gen = gen + 1
  byUnit[unit], genOf[unit], plateUnit[plate] = plate, gen, unit
  Count()
  return plate, gen
end

-- the plate and generation for a token, checked against the game now; nil when it has none
function P.Resolve(unit)
  local plate = P.Lookup(unit)
  if not plate then
    if byUnit[unit] then P.Remove(unit) end
    return nil
  end
  if byUnit[unit] ~= plate then
    -- the token's plate changed without the events saying so (or before them): start afresh
    if byUnit[unit] then P.stats.recycled = P.stats.recycled + 1 end
    return P.Add(unit, plate)
  end
  return plate, genOf[unit]
end

-- does a number made for (token, generation, plate) still belong to what's on screen?
function P.Valid(unit, g, plate)
  return byUnit[unit] == plate and genOf[unit] == g
end

-- the token of the plate your target has (the preview), if it has one
function P.TargetToken()
  for unit in pairs(byUnit) do
    local ok, same = pcall(UnitIsUnit, unit, "target")
    if ok and same == true then return unit end
  end
end

-- after a loading screen or /reload: everything again from the game's own list
function P.Scan()
  P.stats.scans = P.stats.scans + 1
  for unit in pairs(byUnit) do P.Remove(unit) end
  local ok, list = false, nil
  if C_NamePlate and C_NamePlate.GetNamePlates then ok, list = pcall(C_NamePlate.GetNamePlates) end
  if not ok or type(list) ~= "table" then return end
  for _, plate in ipairs(list) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if type(unit) == "string" and P.Lookup(unit) == plate then P.Add(unit, plate) end
  end
end

function P.Each() return pairs(byUnit) end

-- start: what the client has, the events, a first scan. P.ready only once all of that worked
-- (Game.lua won't switch the game's numbers off before).
function P.Start()
  local api = P.api
  api.GetNamePlateForUnit = C_NamePlate and type(C_NamePlate.GetNamePlateForUnit) == "function" or false
  api.GetNamePlates = C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" or false
  api.issecretvalue = type(issecretvalue) == "function"
  api.AbbreviateNumbers = type(AbbreviateNumbers) == "function"
  api.BreakUpLargeNumbers = type(BreakUpLargeNumbers) == "function"
  ns.On("NAME_PLATE_UNIT_ADDED", function(unit) P.stats.added = P.stats.added + 1; P.Add(unit) end)
  ns.On("NAME_PLATE_UNIT_REMOVED", function(unit) P.stats.removed = P.stats.removed + 1; P.Remove(unit) end)
  ns.On("PLAYER_ENTERING_WORLD", function() P.Scan() end)
  P.ready = ns.Try("nameplates", P.Scan) and api.GetNamePlateForUnit and true or false
end
