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
local function Changed() ns.Game.Apply(); if not ns.db.enabled then ns.Display.ClearAll() end end
local function Test() if ns.Source then ns.Source.Test() end end

local px = function(v) return v .. " px" end
local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end
local secs = function(v) return string.format("%.1f s", v) end
local FONTS = { { "Fonts\\FRIZQT__.TTF", "Friz Quadrata (the game's)" }, { "Fonts\\ARIALN.TTF", "Arial Narrow" },
  { "Fonts\\MORPHEUS.TTF", "Morpheus" }, { "Fonts\\skurri.ttf", "Skurri" } }
local OUTLINES = { { "", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" } }
local NUMBERS = { { "short", "Short (12.3K)" }, { "full", "Full (12,345)" } }

local window
local function StatusPage(_, R)
  R:Section("Since you logged in")
  local rows = {}
  for i = 1, 5 do rows[i] = R:Row("") end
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
  R:Note("/sct test: sample numbers.  /sct on, /sct off.  /sct status: these counts and any errors in chat.")
  R:Section("Start afresh")
  R:Button("Reset everything", "Defaults", 96, function()
    ns.ResetDB(); ns.Game.Apply(); window.Refresh()
  end, "Every setting back to its default.")
end

local function BuildWindow()
  window = UI.Settings({ name = "SiobiCombatTextOptionsWindow", title = "Siobi Combat Text",
    pages = {
      { "Numbers", "What shows, on whom.", function(_, R)
        R:Section("Siobi Combat Text")
        R:Check("Show numbers", S("enabled"), Changed, "Damage and healing numbers by the character they happen to.")
        R:Button("Try it", "Test", 96, Test, "Sample numbers on your target's nameplate (or by you, with no target).")
        R:Section("On enemies")
        R:Check("Damage", S("enemyDamage"), nil, "All the damage they take: the game doesn't tell addons who did it.")
        R:Check("Misses (dodge, parry, block...)", S("enemyMisses"))
        R:Check("Heals", S("enemyHeals"), nil, "Heals they get (from their friends, or themselves).")
        R:Section("On friends")
        R:Check("Heals", S("friendHeals"), nil, "Heals they get, from you or anyone. Their nameplate is needed: turn on Friendly Player Nameplates.")
        R:Check("Damage and misses", S("friendDamage"))
        R:Section("On you")
        R:Check("Heals", S("selfHeals"), nil, "Heals you get, by your character.")
        R:Check("Damage", S("selfDamage"))
        R:Check("Misses (you dodged, parried...)", S("selfMisses"))
        R:Section("Where")
        R:Check("Only on my target", S("targetOnly"), nil, "Only your target's nameplate shows numbers (you still see yours).")
        R:Check("By the target frame when there's no nameplate", S("noPlateFallback"), nil,
          "When your target has no nameplate (friendly nameplates off, or too far), its numbers show above its unit frame instead.")
        R:Check("Smaller and fainter off-target", S("offTarget"), nil, "Nameplates that aren't your target: smaller, fainter numbers.")
        R:Slider("Off-target size", 0.4, 1, 0.05, S("offTargetScale"), pct, nil, nil, 100)
        R:Slider("Off-target opacity", 0.2, 1, 0.05, S("offTargetAlpha"), pct, nil, nil, 100)
      end },
      { "Look", "Font, size and colours.", function(_, R)
        R:Section("Text")
        R:Toggle("Font", 220, FONTS, S("font"), Test)
        R:Toggle("Outline", 160, OUTLINES, S("outline"), Test)
        R:Slider("Size", 10, 48, 1, S("size"), px, Test, "Type an exact size in the box.", 1)
        R:Toggle("Numbers", 160, NUMBERS, S("numbers"), Test)
        R:Section("Crits")
        R:Slider("Crit size", 1, 2.5, 0.05, S("critScale"), pct, Test, "How much bigger crits are.", 100)
        R:Check("Crits pop", S("critPop"), Test, "Crits burst out big, then settle.")
        R:Section("Colours")
        R:Check("Damage by spell school", S("schoolColors"), Test, "Fire orange, frost blue, nature green... Physical is yellow.")
        R:Swatch("Damage", Color("damageColor"), Test, "Damage on enemies when not by school.")
        R:Swatch("Heals", Color("healColor"), Test)
        R:Swatch("Damage on you", Color("selfDamageColor"), Test)
        R:Swatch("Misses", Color("missColor"), Test)
      end },
      { "Motion", "How numbers move, for how long, and where they start.", function(_, R)
        local A = ns.Display.ANIMS
        R:Section("Paths")
        R:Toggle("Hits", 160, A, S("anim.hit"), Test)
        R:Toggle("Crits", 160, A, S("anim.crit"), Test)
        R:Toggle("Heals", 160, A, S("anim.heal"), Test)
        R:Toggle("Misses", 160, A, S("anim.miss"), Test)
        R:Toggle("Damage on you", 160, A, S("anim.self"), nil, "Damage and misses on you (your heals follow Heals).")
        R:Slider("Time on screen", 0.5, 3, 0.1, S("duration"), secs, Test)
        R:Section("Where they start")
        R:Slider("On nameplates: across", -100, 100, 1, S("plateX"), px, Test, nil, 1)
        R:Slider("On nameplates: up", -100, 150, 1, S("plateY"), px, Test, nil, 1)
        R:Slider("On you: across", -400, 400, 1, S("selfX"), px, nil, nil, 1)
        R:Slider("On you: up", -400, 400, 1, S("selfY"), px, nil, "Your character stands about at the middle of the screen; numbers start this far from it.", 1)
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
    categories = { { "Siobi Combat Text", { 1, 2, 3, 4 } }, { "Help", { 5 } } } })
end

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
  ns.Print(string.format("%s. Seen %d, shown %d, turned off %d, nowhere to show %d.", ns.db.enabled and "On" or "Off",
    st.events, st.shown, st.skipped, st.noAnchor))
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
  else
    local ok, e = pcall(ns.OpenOptions)
    if not ok then ns.Print("settings error: " .. tostring(e)) end
  end
end
