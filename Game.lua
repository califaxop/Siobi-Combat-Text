-- The game's own numbers over targets (drawn by the game, not the UI: they can be switched off or
-- sized, never moved). While ours show they're hidden, so nothing shows twice; each is put back
-- as it was when ours are turned off. Names from the probe (client 1.60.1.71346: the "_v2" ones
-- are this client's).
local _, ns = ...
local G = {}
ns.Game = G

G.DAMAGE = "floatingCombatTextCombatDamage_v2"
G.HEALING = "floatingCombatTextCombatHealing_v2"
G.SCALE = "WorldTextScale_v2"

local function Get(name)
  local ok, v = pcall(GetCVar, name)
  if ok then return v end
end
local function Set(name, v)
  return (pcall(SetCVar, name, v))
end
G.Get, G.Set = Get, Set

local function One(name, hide)
  local before = ns.db.gameBefore
  local now = Get(name)
  if now == nil then return end -- (not on this client)
  if hide then
    if before[name] == nil then before[name] = now end
    if now ~= "0" then Set(name, "0") end
  elseif before[name] ~= nil then
    Set(name, before[name])
    before[name] = nil
  end
end

function G.Apply()
  local db = ns.db
  One(G.DAMAGE, db.enabled and db.hideGameDamage)
  One(G.HEALING, db.enabled and db.hideGameHealing)
end

-- the game's numbers' size (WorldTextScale_v2; 1 = the game's default)
function G.Scale() return tonumber(Get(G.SCALE)) or 1 end
function G.SetScale(v) Set(G.SCALE, string.format("%.2f", v)) end

ns.On("PLAYER_LOGIN", function() G.Apply() end)
