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
local function Fonts()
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
  local cur = ns.db and ns.db.font
  if cur and not seen[cur:lower()] then list[#list + 1] = { cur, "(your font: not loaded now)" } end
  return list
end
local OUTLINES = { { "", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" }, { "MONOCHROME,OUTLINE", "Outline, sharp" } }
local NUMBERS = { { "short", "Short (12.3K)" }, { "full", "Full (12,345)" } }
local MARKS = { { "none", "None (4321)" }, { "stars", "Stars (*4321*)" }, { "bang", "Bang (4321!)" } }
local PLATE_POINTS = { { "TOP", "Top" }, { "CENTER", "Middle" }, { "BOTTOM", "Bottom" } }
local SELF_SPOTS = { { "screen", "Your character" }, { "playerframe", "Your player frame" } }
local SELF_DEFAULT = { screen = { 0, -60 }, playerframe = { 0, 10 } }
local FRAME_POINTS = { { "TOP", "Above" }, { "BOTTOM", "Below" }, { "RIGHT", "Right" }, { "LEFT", "Left" } }
local LAYERS = { { "BACKGROUND", "Behind the UI" }, { "MEDIUM", "With the UI" }, { "HIGH", "Over the UI" } }
local KINDS = {
  { "hit", "Hits", "Damage on enemies' nameplates (and friends', if that's on), when it isn't a crit." },
  { "crit", "Crits", "Critical hits on enemies' nameplates (and friends', if that's on)." },
  { "heal", "Heals on others", "Heals on friends' nameplates (and enemies', if that's on), crits included." },
  { "miss", "Misses on others", "Dodge, parry, block, resist and the rest, on nameplates." },
  { "selfHeal", "Heals on you", "Heals you get, by your character, crits included." },
  { "selfHit", "Damage on you", "Damage you take, by your character, crits included (when Damage on you is on)." },
  { "selfMiss", "Misses on you", "Attacks you dodged, parried or blocked, by your character (when that's on)." },
}
local function Copy(t) local c = {}; for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end; return c end

local window
local function StatusPage(_, R)
  R:Section("Since you logged in")
  local rows = {}
  for i = 1, 7 do rows[i] = R:Row("") end
  local function update()
    local st = ns.Source.stats
    local kinds = {}
    for k, n in pairs(st.kinds) do kinds[#kinds + 1] = k .. " " .. n end
    table.sort(kinds)
    local nerr = 0
    for _ in pairs(ns.errors) do nerr = nerr + 1 end
    local vals = {
      { "Hits and heals seen", tostring(st.events) },
      { "Shown", tostring(st.shown) },
      { "Turned off in settings", tostring(st.skipped) },
      { "Nowhere to show (no nameplate)", tostring(st.noAnchor) },
      { "Not yours (enemy not fighting you)", tostring(st.notYours) },
      { "Couldn't tell (the game hid it)", tostring(st.hidden) },
      { "Errors", nerr == 0 and "none" or tostring(nerr) .. " (/sct status)" },
    }
    for i, row in ipairs(rows) do
      row.label:SetText(vals[i][1])
      if not row.value then row.value = UI.Font(row, "GameFontHighlight"); row.value:SetPoint("LEFT", R.ctrl, 0) end
      row.value:SetText(vals[i][2])
    end
  end
  R:Track({ Refresh = update })
  R:Note("A unit with no nameplate has nowhere to show its numbers: turn on Friendly Player Nameplates (Options > Nameplates) to see heals on other players.")
  R:Note("/sct test: sample numbers.  /sct move: drag where your numbers start.  /sct on, /sct off.  /sct status: these counts and any errors in chat.")
  R:Section("Start afresh")
  R:Button("Reset everything", "Defaults", 96, function()
    ns.ResetDB(); ns.Game.Apply(); ns.Display.Apply(); window.Refresh()
  end, "Every setting back to its default.")
end

local function BuildWindow()
  window = UI.Settings({ name = "SiobiCombatTextOptionsWindow", title = "Siobi Combat Text",
    pages = {
      { "Numbers", "What shows, on whom.", function(_, R)
        R:Section("Siobi Combat Text")
        R:Check("Show numbers", S("enabled"), Changed, "Damage and healing numbers by the character they happen to.")
        R:Check("Preview while this window is open", S("preview"), nil,
          "Sample numbers keep coming (on your target's nameplate, and by you) so you can see each change.")
        R:Button("Try it", "Test", 96, function() ns.Source.Test() end, "Sample numbers on your target's nameplate and by you.")
        R:Section("On enemies")
        R:Check("Only enemies fighting you", S("onlyMine"), nil,
          "Numbers only on enemies fighting you or your pet (you're on their threat list), so other players' fights stay quiet. The game doesn't tell addons who dealt a hit: in a group, an enemy you're all fighting shows everyone's damage.")
        R:Check("Damage", S("enemyDamage"), nil, "The damage they take (on enemies fighting you, with the setting above).")
        R:Check("Misses (dodge, parry, block...)", S("enemyMisses"), nil, "When an enemy dodges, parries, blocks, resists or is immune, the word shows on its nameplate.")
        R:Check("Heals", S("enemyHeals"), nil, "Heals they get (from their friends, or themselves).")
        R:Section("On friends")
        R:Check("Heals", S("friendHeals"), nil, "Heals friendly players get, on their nameplate. Off by default: the game doesn't tell addons who healed, so this shows every healer's heals, not only yours. Their nameplate is needed: turn on Friendly Player Nameplates.")
        R:Check("Damage and misses", S("friendDamage"), nil, "Damage friendly players take, and their dodges, parries and blocks, on their nameplate.")
        R:Section("On you")
        R:Check("Heals", S("selfHeals"), nil, "Heals you get, by your character.")
        R:Check("Damage", S("selfDamage"), nil, "Damage you take, by your character.")
        R:Check("Misses (you dodged, parried...)", S("selfMisses"), nil, "When you dodge, parry or block an attack, the word shows by your character.")
      end },
      { "Placement", "Where numbers start: on nameplates, by you, by your target's frame.", function(_, R)
        R:Section("On nameplates")
        R:Toggle("Start from", 160, PLATE_POINTS, S("plateAnchor"), Test, "Which part of the nameplate numbers start from.")
        R:Slider("Across", -150, 150, 1, S("plateX"), px, Test, "Moves where numbers start on nameplates: left (below 0) or right (above 0).", 1)
        R:Slider("Up", -150, 200, 1, S("plateY"), px, Test, "Moves where numbers start on nameplates: up (above 0) or down (below 0).", 1)
        R:Check("Only on my target", S("targetOnly"), nil, "Only your target's nameplate shows numbers (you still see yours).")
        R:Check("Smaller and fainter off-target", S("offTarget"), nil, "Nameplates that aren't your target: smaller, fainter numbers.")
        R:Slider("Off-target size", 0.4, 1, 0.05, S("offTargetScale"), pct, nil, "How big numbers are on nameplates that aren't your target, next to your target's (100%: the same).", 100)
        R:Slider("Off-target opacity", 0.2, 1, 0.05, S("offTargetAlpha"), pct, nil, "How solid numbers are on nameplates that aren't your target (100%: as solid as your target's).", 100)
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
        R:Section("Your target with no nameplate")
        R:Check("By its unit frame", S("noPlateFallback"), nil,
          "When your target has no nameplate (friendly nameplates off, or too far), its numbers show by its unit frame instead.")
        R:Toggle("Where", 160, FRAME_POINTS, S("targetFramePoint"), nil, "Which side of your target's unit frame the numbers start from.")
        R:Slider("Across", -200, 200, 1, S("targetFrameX"), px, nil, "Moves them left (below 0) or right (above 0) from that side.", 1)
        R:Slider("Up", -200, 200, 1, S("targetFrameY"), px, nil, "Moves them up (above 0) or down (below 0) from that side.", 1)
        R:Section("Layer")
        R:Toggle("Numbers show", 160, LAYERS, S("strata"), TestLayer, "Over the UI: on top of everything. Behind: under your frames and bars.")
      end },
      { "Text", "Font, size, outline and number style.", function(_, R)
        R:Section("Font")
        R:Selector("Font", 300, Fonts(), S("font"), Test, "The numbers' font: the game's own fonts, plus any SharedMedia fonts your other addons bring.")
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
        R:Section("All crits")
        R:Check("Crits pop", S("critPop"), Test, "Crits burst out big, then settle.")
        R:Slider("Crit heals and crits on you", 1, 2.5, 0.05, S("otherCritScale"), pct, Test,
          "How much bigger crit heals and crits on you are (crits on others have their own size above).", 100)
      end },
      { "Motion", "How long numbers stay, how far they go.", function(_, R)
        R:Section("Motion")
        R:Slider("Time on screen", 0.5, 4, 0.1, S("duration"), secs, Test, "How long each number stays before it's gone. Longer also means slower along its path.")
        R:Slider("Travel", 0.3, 2.5, 0.05, S("travel"), pct, Test, "How far numbers move along their path.", 100)
        R:Slider("Scatter", 0, 80, 1, S("scatter"), px, Test, "Each number starts up to this far from the spot, so fast hits don't stack.", 1)
        R:Slider("Most at once per character", 0, 20, 1, S("maxPerUnit"), count, nil, "When there are more, the oldest goes (0: no limit).", 1)
      end },
      { "Colours", "Colours by kind and spell school.", function(_, R)
        R:Section("By kind")
        R:Swatch("Damage", Color("damageColor"), Test, "Damage on others, when Damage by spell school is off.")
        R:Swatch("Heals", Color("healColor"), Test, "Every heal: on you and on others.")
        R:Swatch("Damage on you", Color("selfDamageColor"), Test, "Damage you take.")
        R:Swatch("Misses", Color("missColor"), Test, "Dodge, parry, block and the other words: on you and on others.")
        R:Check("Crits in their own colour", S("critOwnColor"), Test, "Crits on others in this colour, whatever their school.")
        R:Swatch("Crits", Color("critColor"), Test, "The colour of crits on others, when Crits in their own colour is on.")
        R:Section("By spell school")
        R:Check("Damage by spell school", S("schoolColors"), Test, "Damage on others coloured by its school (a mix takes its first).")
        for _, sc in ipairs(ns.Display.SCHOOLS) do
          local key = tostring(sc[1])
          R:Swatch(sc[2], function() return ns.db.schoolColor[key] end, Test,
            (sc[1] == 1 and "Physical damage: melee, ranged and physical abilities." or (sc[2] .. " damage.")) .. " Used when Damage by spell school is on.")
        end
        R:Section("Start afresh")
        R:Button("Colours back to defaults", "Defaults", 96, function()
          local D = ns.DEFAULTS
          for _, k in ipairs({ "damageColor", "healColor", "selfDamageColor", "missColor", "critColor" }) do
            local c = ns.db[k]; c[1], c[2], c[3] = D[k][1], D[k][2], D[k][3]
          end
          for key, c in pairs(D.schoolColor) do
            local own = ns.db.schoolColor[key]
            if own then own[1], own[2], own[3] = c[1], c[2], c[3] else ns.db.schoolColor[key] = Copy(c) end
          end
          window.Refresh(); Test()
        end, "Every colour on this page back to its default.")
      end },
      { "Game's Numbers", "The game's own numbers over targets.", function(_, R)
        R:Section("The game's own numbers")
        R:Check("Hide the game's damage numbers", S("hideGameDamage"), Changed,
          "The game's own numbers over what you hit (only yours). Hidden so nothing shows twice; put back when Siobi Combat Text is off.")
        R:Check("Hide the game's healing numbers", S("hideGameHealing"), Changed, "The game's own numbers over who you heal.")
        R:Slider("Their size", 0.5, 2.5, 0.05, { ns.Game.Scale, ns.Game.SetScale }, pct, nil, "The game's numbers' size, when they show (100% = the game's default).", 100)
        R:Note("The game draws its numbers itself: an addon can hide or size them, never move or restyle them. Turn these off before removing Siobi Combat Text to get the game's numbers back.")
      end },
      { "Status", "What it's seen, the commands, and starting afresh.", StatusPage },
    },
    categories = { { "Siobi Combat Text", { 1, 2, 3, 4, 5, 6, 7 } }, { "Help", { 8 } } } })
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
UI.JoinSuite("Siobi Combat Text", "Damage and healing numbers by the character.",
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
  ns.Print(string.format("%s. Seen %d, shown %d, turned off %d, nowhere to show %d, not yours %d, couldn't tell %d.",
    ns.db.enabled and "On" or "Off", st.events, st.shown, st.skipped, st.noAnchor, st.notYours, st.hidden))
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
    if not ns.Source.Test() then ns.Print("sample numbers by you (target something with a nameplate to see them there).") end
  elseif cmd == "on" or cmd == "off" then
    ns.db.enabled = cmd == "on"; ns.Game.Apply()
    if not ns.db.enabled then ns.Display.ClearAll() end
    ns.Print(ns.db.enabled and "on." or "off: the game's own numbers are back.")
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
