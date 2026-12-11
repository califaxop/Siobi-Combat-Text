-- Siobi Combat Text: settings window (/sct, or Esc > Options > AddOns > Siobi Combat Text), in the
-- game's own Settings design (Settings.lua, shared with CalifaxOP's other addons); start-up and
-- slash commands.
local _, ns = ...
local UI = ns.UI

-- a { get, set } pair for a setting by path, e.g. "anim.hit"
local function S(path)
  local parts = {}
  for p in path:gmatch("[^.]+") do parts[#parts + 1] = p end
  return { function()
    local t = ns.db
    for _, p in ipairs(parts) do t = t[p] end
    return t
  end, function(v)
    local t = ns.db
    for i = 1, #parts - 1 do t = t[parts[i]] end
    t[parts[#parts]] = v
  end }
end
local function Color(key) return function() return ns.db[key] end end
local function Changed() ns.Game.Apply(); ns.Display.Apply(); if not ns.db.enabled then ns.Display.ClearAll() end end
-- after a change: samples (unless the preview is already showing them)
local function Test() if ns.Source and not (ns.db.preview and ns.db.enabled) then ns.Source.Test() end end
local function TestLayer() ns.Display.Apply(); Test() end

local px = function(v) return v .. " px" end
local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end
local secs = function(v) return string.format("%.1f s", v) end
local count = function(v) return v == 0 and "No limit" or tostring(v) end
local BASE_FONTS = { { "Fonts\\FRIZQT__.TTF", "Friz Quadrata (the game's)" }, { "Fonts\\ARIALN.TTF", "Arial Narrow" },
  { "Fonts\\MORPHEUS.TTF", "Morpheus" }, { "Fonts\\skurri.ttf", "Skurri" } }
-- the game's fonts, then any from SharedMedia (when another addon brought it)
local function Fonts(cur)
  local list, seen = {}, {}
  for _, f in ipairs(BASE_FONTS) do list[#list + 1] = f; seen[f[1]:lower()] = true end
  local ok, LSM = pcall(function() return LibStub and LibStub("LibSharedMedia-3.0", true) end)
  if ok and LSM then
    pcall(function()
      for _, name in ipairs(LSM:List("font")) do
        local path = LSM:Fetch("font", name)
        if type(path) == "string" and not seen[path:lower()] then seen[path:lower()] = true; list[#list + 1] = { path, name } end
      end
    end)
  end
  if cur and cur ~= "" and not seen[cur:lower()] then list[#list + 1] = { cur, "(your font: not loaded now)" } end
  return list
end
local OUTLINES = { { "", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" }, { "MONOCHROME,OUTLINE", "Outline, sharp" } }
local NUMBERS = { { "short", "Short (12.3K)" }, { "full", "Full (12,345)" } }
local MARKS = { { "none", "None (4321)" }, { "stars", "Stars (*4321*)" }, { "bang", "Bang (4321!)" } }
local SELF_SPOTS = { { "screen", "Your character" }, { "playerframe", "Your player frame" } }
local SELF_DEFAULT = { screen = { 0, -60 }, playerframe = { 0, 10 } }
local LAYERS = { { "BACKGROUND", "Behind the UI" }, { "MEDIUM", "With the UI" }, { "HIGH", "Over the UI" } }
local KINDS = {
  { "selfHeal", "Heals on you", "Heals you get, by your character, crits included." },
  { "selfHit", "Damage on you", "Damage you take, by your character, crits included (when Damage on the Your Numbers page is on)." },
  { "selfMiss", "Misses on you", "Attacks you dodged, parried or blocked, by your character (when Misses is on)." },
}
local function Copy(t) local c = {}; for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end; return c end

local window
local function StatusPage(_, R)
  R:Section("Since you logged in")
  local rows = {}
  for i = 1, 4 do rows[i] = R:Row("") end
  local function update()
    local st = ns.Source.stats
    local nerr = 0
    for _ in pairs(ns.errors) do nerr = nerr + 1 end
    local vals = {
      { "Hits and heals on you", tostring(st.events) },
      { "Shown", tostring(st.shown) },
      { "Turned off in settings", tostring(st.skipped) },
      { "Errors", nerr == 0 and "none" or tostring(nerr) .. " (/sct status)" },
    }
    for i, row in ipairs(rows) do
      row.label:SetText(vals[i][1])
      if not row.value then row.value = UI.Font(row, "GameFontHighlight"); row.value:SetPoint("LEFT", R.ctrl, 0) end
      row.value:SetText(vals[i][2])
    end
  end
  R:Track({ Refresh = update })
  R:Note("/sct test: sample numbers.  /sct move: drag where your numbers start.  /sct on, /sct off.  /sct status: these counts and any errors in chat.")
  R:Section("Start afresh")
  R:Button("Reset everything", "Defaults", 96, function()
    ns.ResetDB(); ns.Display.Apply(); window.Refresh()
  end, "Every Siobi Combat Text setting back to its default (the game's numbers over targets keep theirs: see On Others).")
end

-- the game's numbers' font: the game's own, or one of ours (it reads it when you log in)
local function GameFonts()
  local list = { { "", "The game's own" } }
  for _, f in ipairs(Fonts(ns.db.gameFont)) do list[#list + 1] = f end
  return list
end

local function OnOthersPage(_, R)
  local G = ns.Game
  R:Note("Your damage and heals on others are the game's own numbers: the game knows whose hit each one is, so other players' never show. (Addons on WoW: Forever aren't told whose hit it was.) The game draws them itself: they can be switched on and off and tuned here, but not moved or recoloured. Hit something to see a change.")
  R:Section("What shows over your target")
  for _, row in ipairs(G.SHOW) do
    if G.Has(row[1]) then
      R:Check(G.Label(row), { function() return G.On(row[1]) end, function(v) G.Set(row[1], v and "1" or "0") end }, nil, row[4])
    end
  end
  R:Section("Their look")
  if G.Has(G.SCALE) then
    R:Slider("Size", 0.5, 2.5, 0.05, { G.Scale, G.SetScale }, pct, nil, "How big the game's numbers are (100%: the game's default size).", 100)
  end
  R:Selector("Font", 300, GameFonts(), { function() return ns.db.gameFont or "" end, function(v) ns.db.gameFont = (v ~= "" and v) or nil end }, nil,
    "The game's numbers' font. The game reads it only when you log in: log out to the character screen and back in (a /reload isn't enough). Not yet confirmed to work on WoW: Forever: /sct status shows what was set and what the game has.")
  if G.Has(G.CLASSIC) then
    R:Check("Classic style", { function() return G.On(G.CLASSIC) end, function(v) G.Set(G.CLASSIC, v and "1" or "0") end }, nil,
      "The game's own setting classicStyleWorldText: its older style of numbers. May need a /reload to change.")
  end
  R:Section("Fine tuning")
  R:Note("The game's own settings for how its numbers move. The game doesn't describe them: each tooltip says what it looks like from its name, the game's default and the slider's range. Type an exact value in the box. Hit something (a training dummy is ideal) to see.")
  for _, t in ipairs(G.TUNE) do
    local name, lo, hi, step = t[1], t[3], t[4], t[5]
    if G.Has(name) then
      local d = G.Default(name) or t[6]
      local decimals = step < 0.01 and 3 or 2
      local fmt = function(v) return string.format("%." .. decimals .. "f", v) end
      R:Slider(t[2], lo, hi, step, { function() return tonumber(G.Get(name)) or tonumber(d) or lo end, function(v)
        G.Set(name, string.format("%." .. decimals .. "f", v))
      end }, fmt, nil, t[7] .. "\n\nFrom its name: the game doesn't document " .. name .. ". Game default: " .. tostring(d)
        .. ". Slider: " .. fmt(lo) .. " to " .. fmt(hi) .. " (type a value in the box; it's kept in that range).", 1)
    end
  end
  R:Section("Start afresh")
  R:Button("The game's numbers back to its defaults", "Defaults", 96, function()
    G.ResetAll(); window.Refresh()
  end, "Every setting on this page back to the game's own default (the font after you next log in).")
end

local function BuildWindow()
  window = UI.Settings({ name = "SiobiCombatTextOptionsWindow", title = "Siobi Combat Text",
    pages = {
      { "Your Numbers", "Heals you get and damage you take, by your character.", function(_, R)
        R:Section("Siobi Combat Text")
        R:Check("Show numbers", S("enabled"), Changed, "Heals you get and damage you take, by your character. (Your damage and heals on others: the On Others page.)")
        R:Check("Preview while this window is open", S("preview"), nil,
          "Sample numbers keep coming by you so you can see each change.")
        R:Button("Try it", "Test", 96, function() ns.Source.Test() end, "Sample numbers by you.")
        R:Section("On you")
        R:Check("Heals", S("selfHeals"), nil, "Heals you get, by your character: your own and other players' heals on you (the game doesn't say who healed).")
        R:Check("Damage", S("selfDamage"), nil, "Damage you take, by your character.")
        R:Check("Misses (you dodged, parried...)", S("selfMisses"), nil, "When you dodge, parry or block an attack, the word shows by your character.")
      end },
      { "Placement", "Where your numbers start.", function(_, R)
        R:Section("By you")
        R:Note("The game gives you no nameplate of your own, so your numbers start from a spot on screen: your character (the screen's middle) or your player frame.")
        R:Toggle("Start from", 200, SELF_SPOTS, S("selfAnchor"), function()
          local d = SELF_DEFAULT[ns.db.selfAnchor] or SELF_DEFAULT.screen
          ns.db.selfX, ns.db.selfY = d[1], d[2]
          window.Refresh(); Test()
        end, "Where your numbers start. Your character: the middle of the screen, where your character stands. Your player frame: its top edge (when it's hidden by another unit frame addon, your character is used). Changing this puts Across and Up back to that spot's defaults.")
        R:Button("Drag them there", "Move", 96, function() ns.Source.ToggleMover() end,
          "Shows a box where your numbers start: drag it, right-click when done.")
        R:Slider("Across", -600, 600, 1, S("selfX"), px, Test, "Moves where your numbers start: left (below 0) or right (above 0) of the spot above.", 1)
        R:Slider("Up", -500, 500, 1, S("selfY"), px, Test, "Moves where your numbers start: up (above 0) or down (below 0) from the spot above.", 1)
        R:Check("Heals one side, damage the other", S("selfSplit"), Test, "Your heals start to the right, damage and misses to the left.")
        R:Slider("Gap between them", 20, 400, 5, S("selfSplitGap"), px, Test, "How far apart your heals and your damage start, when they're split.", 1)
        R:Section("Layer")
        R:Toggle("Numbers show", 160, LAYERS, S("strata"), TestLayer, "Over the UI: on top of everything. Behind: under your frames and bars.")
      end },
      { "Text", "Font, size, outline and number style.", function(_, R)
        R:Section("Font")
        R:Selector("Font", 300, Fonts(ns.db.font), S("font"), Test, "The numbers' font: the game's own fonts, plus any SharedMedia fonts your other addons bring.")
        R:Slider("Size", 8, 64, 1, S("size"), px, Test, "The base size: each kind's size (Styles) scales this. Type an exact size in the box.", 1)
        R:Toggle("Outline", 160, OUTLINES, S("outline"), Test, "A dark edge around the text, so it reads on any background. Sharp: no smoothing, crisp at small sizes.")
        R:Slider("Shadow", 0, 4, 1, S("shadow"), px, Test, "A drop shadow under the text (0: none).", 1)
        R:Slider("Opacity", 0.2, 1, 0.05, S("alpha"), pct, Test, "How solid numbers are at their brightest (they fade out at the end either way).", 100)
        R:Section("Numbers")
        R:Toggle("Style", 160, NUMBERS, S("numbers"), Test, "Short: 12.3K. Full: 12,345.")
        R:Check("\"+\" before heals", S("healPlus"), Test, "Heals show as +567 rather than 567.")
        R:Toggle("Crit marks", 160, MARKS, S("critMarks"), Test, "Marks around every crit's number.")
      end },
      { "Styles", "Each kind's path and size.", function(_, R)
        local A = ns.Display.ANIMS
        R:Note("Paths: Up, Down, Fountain (an arc to either side), Rainfall (drops from a spread), Fireworks (bursts out), Still.")
        for _, k in ipairs(KINDS) do
          R:Section(k[2])
          R:Toggle("Path", 160, A, S("style." .. k[1] .. ".anim"), Test, k[3] .. " How they move: Up, Down, Fountain (an arc to either side), Rainfall (drops from a spread), Fireworks (bursts out), or Still.")
          R:Slider("Size", 0.5, 3, 0.05, S("style." .. k[1] .. ".scale"), pct, Test, k[3] .. " Their size, times the base size on the Text page (100%: the base size).", 100)
        end
        R:Section("Crits")
        R:Check("Crits pop", S("critPop"), Test, "Crits burst out big, then settle.")
        R:Slider("Crit size", 1, 2.5, 0.05, S("otherCritScale"), pct, Test, "How much bigger crit heals and crits on you are.", 100)
      end },
      { "Motion", "How long numbers stay, how far they go.", function(_, R)
        R:Section("Motion")
        R:Slider("Time on screen", 0.5, 4, 0.1, S("duration"), secs, Test, "How long each number stays before it's gone. Longer also means slower along its path.")
        R:Slider("Travel", 0.3, 2.5, 0.05, S("travel"), pct, Test, "How far numbers move along their path.", 100)
        R:Slider("Scatter", 0, 80, 1, S("scatter"), px, Test, "Each number starts up to this far from the spot, so fast hits don't stack.", 1)
        R:Slider("Most at once", 0, 20, 1, S("maxPerUnit"), count, nil, "When there are more by you at once, the oldest goes (0: no limit).", 1)
      end },
      { "Colours", "Your numbers' colours.", function(_, R)
        R:Section("By kind")
        R:Swatch("Heals", Color("healColor"), Test, "Heals you get.")
        R:Swatch("Damage", Color("selfDamageColor"), Test, "Damage you take.")
        R:Swatch("Misses", Color("missColor"), Test, "Dodge, parry, block and the other words.")
        R:Section("Start afresh")
        R:Button("Colours back to defaults", "Defaults", 96, function()
          local D = ns.DEFAULTS
          for _, k in ipairs({ "healColor", "selfDamageColor", "missColor" }) do
            local c = ns.db[k]; c[1], c[2], c[3] = D[k][1], D[k][2], D[k][3]
          end
          window.Refresh(); Test()
        end, "Every colour on this page back to its default.")
      end },
      { "On Others", "Your damage and heals on others: the game's own numbers.", OnOthersPage },
      { "Status", "What it's seen, the commands, and starting afresh.", StatusPage },
    },
    categories = { { "Your Numbers", { 1, 2, 3, 4, 5, 6 } }, { "On Others", { 7 } }, { "Help", { 8 } } } })
  window:HookScript("OnHide", function() ns.Source.HideMover() end)
end

-- the preview: samples every 1.5 s while the window's open
local preview, since = CreateFrame("Frame"), 0
preview:SetScript("OnUpdate", function(_, elapsed)
  if not (window and window:IsShown() and ns.db and ns.db.preview and ns.db.enabled) then since = 1.5; return end
  since = since + elapsed
  if since >= 1.5 then since = 0; ns.Try("preview", ns.Source.Test) end
end)
ns.OnSettingMoved = function() if window and window:IsShown() then window.Refresh() end end

local function GetWindow()
  if not window then
    local ok, e = pcall(BuildWindow)
    if not ok then if window then window:Hide() end; window = nil; ns.Print("settings failed: " .. tostring(e)); return end
  end
  return window
end
function ns.OpenOptions()
  local w = GetWindow()
  if w then UI.ToggleWindow(w) end
  return w
end
UI.JoinSuite("Siobi Combat Text", "Combat numbers by your character, and the game's own on others.",
  "Interface\\Icons\\Ability_Warrior_Riposte", 8, GetWindow)

-- Esc > Options > AddOns: a short page with a button that opens the window
local function CreateOptions()
  local p = CreateFrame("Frame"); p.name = "Siobi Combat Text"
  pcall(function()
    local t = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16); t:SetText("Siobi Combat Text")
    local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    b:SetSize(240, 24); b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -12); b:SetText("Open Siobi Combat Text settings")
    b:SetScript("OnClick", function()
      if SettingsPanel and SettingsPanel.Close then pcall(SettingsPanel.Close, SettingsPanel, true) end
      if not (window and window:IsShown()) then ns.OpenOptions() end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
      Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(p, p.name))
    end
  end)
end
ns.On("PLAYER_LOGIN", function()
  CreateOptions()
  ns.Print("loaded. |cffffff00/sct|r for settings, |cffffff00/sct test|r for sample numbers.")
end)

local function Status()
  local st = ns.Source.stats
  ns.Print(string.format("%s. On you: seen %d, shown %d, turned off %d. The game's numbers over targets: damage %s, healing %s.",
    ns.db.enabled and "On" or "Off", st.events, st.shown, st.skipped,
    ns.Game.On(ns.Game.DAMAGE) and "on" or "off", ns.Game.On(ns.Game.HEALING) and "on" or "off"))
  ns.Print(string.format("the game's numbers' font: chosen %s; set at login %s; the game had %s; now %s.",
    tostring(ns.db.gameFont or "the game's own"), tostring(ns.Game.fontSet or "no"), tostring(ns.Game.fontAtLoad), tostring(DAMAGE_TEXT_FONT)))
  local kinds = {}
  for k, n in pairs(st.kinds) do kinds[#kinds + 1] = k .. " " .. n end
  table.sort(kinds)
  if #kinds > 0 then ns.Print("by kind: " .. table.concat(kinds, ", ")) end
  for where, e in pairs(ns.errors) do ns.Print(string.format("error in %s (x%d): %s", where, e.n, e.msg)) end
end

SLASH_SIOBICOMBATTEXT1 = "/sct"
SLASH_SIOBICOMBATTEXT2 = "/siobict"
SlashCmdList.SIOBICOMBATTEXT = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "test" then
    ns.Source.Test()
  elseif cmd == "on" or cmd == "off" then
    ns.db.enabled = cmd == "on"
    if not ns.db.enabled then ns.Display.ClearAll() end
    ns.Print(ns.db.enabled and "on." or "off (the game's own numbers over targets are unchanged).")
    if window and window:IsShown() then window.Refresh() end
  elseif cmd == "status" then
    Status()
  elseif cmd == "move" then
    ns.Source.ToggleMover()
  else
    local ok, e = pcall(ns.OpenOptions)
    if not ok then ns.Print("settings error: " .. tostring(e)) end
  end
end
