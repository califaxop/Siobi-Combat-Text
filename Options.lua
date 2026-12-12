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
local function Changed()
  if not ns.db.enabled then ns.Display.ClearAll() end
  if ns.db.plates.mode ~= "all" then ns.Display.ClearScreen("plates") end
  ns.Display.Apply(); ns.Game.Apply()
end
-- after a change: samples (unless the preview is already showing them)
local function Test() if ns.Source and not (ns.db.preview and ns.db.enabled) then ns.Source.Test() end end
local function TestLayer() ns.Display.Apply(); Test() end

local px = function(v) return v .. " px" end
local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end
local secs = function(v) return string.format("%.1f s", v) end
local count = function(v) return v == 0 and "No limit" or tostring(v) end
local BASE_FONTS = { { "Fonts\\FRIZQT__.TTF", "Friz Quadrata (Blizzard)" }, { "Fonts\\ARIALN.TTF", "Arial Narrow" },
  { "Fonts\\MORPHEUS.TTF", "Morpheus" }, { "Fonts\\skurri.ttf", "Skurri" } }
-- the game's fonts, then any from SharedMedia (when another addon brought it), then any chosen
-- before that isn't loaded now
local function Fonts(extra)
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
  for _, cur in ipairs(extra or {}) do
    if type(cur) == "string" and cur ~= "" and not seen[cur:lower()] then
      seen[cur:lower()] = true; list[#list + 1] = { cur, "(your font: not loaded now)" }
    end
  end
  return list
end
local function UsedFonts()
  local t = {}
  for _, screen in pairs(ns.db.look) do for _, l in pairs(screen) do t[#t + 1] = l.font end end
  return t
end
local OUTLINES = { { "", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" }, { "MONOCHROME,OUTLINE", "Outline, sharp" } }
local NUMBERS = { { "short", "Short (12.3K)" }, { "full", "Full (12,345)" } }
local MARKS = { { "none", "None (4321)" }, { "stars", "Stars (*4321*)" }, { "bang", "Bang (4321!)" } }
local SELF_SPOTS = { { "screen", "Your character" }, { "playerframe", "Your player frame" } }
local SELF_DEFAULT = { screen = { 0, -60 }, playerframe = { 0, 10 } }
local LAYERS = { { "BACKGROUND", "Behind the UI" }, { "MEDIUM", "With the UI" }, { "HIGH", "Over the UI" } }
local MODES = { { "native", "Blizzard (Default)" }, { "all", "Siobi" } }
local PLATE_POINTS = { { "TOP", "Above the plate" }, { "CENTER", "On the plate" }, { "BOTTOM", "Below the plate" } }
local OVERFLOW = { { "oldest", "The oldest goes" }, { "skip", "The new one's skipped" } }
local SPREADS = { { "scatter", "Scatter (random)" }, { "lanes", "Lanes (side by side)" } }
local function Copy(t) local c = {}; for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end; return c end

local window
local function Refresh() if window then window.Refresh() end end

-- a preview row: sample text in a look (font, size up to 36, colour, outline, shadow, opacity), kept up to date
local SAMPLE_MAX = 36
local function SampleRow(R, label, look, text, tip)
  local row = R:Row(label, tip, nil, 48)
  local fs = row:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("LEFT", R.ctrl, 0); fs:SetWordWrap(false); fs:SetJustifyH("LEFT")
  local s = { Refresh = function()
    local l = look()
    local cp = {}
    for k, v in pairs(l) do cp[k] = v end
    cp.size = math.min(SAMPLE_MAX, tonumber(l.size) or 22)
    ns.Display.Style(fs, cp)
    fs:SetAlpha(tonumber(l.alpha) or 1)
    fs:SetText(type(text) == "function" and text(l) or text)
  end }
  return R:Track(s), fs
end

-- the "Siobi" warning, said wherever mode A can be chosen
local EVERYONE = "UNIT_COMBAT, the only combat event addons get on WoW: Forever, doesn't say whose hit or heal it was: other players' numbers on the same unit show too. Blizzard's own numbers (Blizzard, the default) are the only ones that show only yours."

local function StatusLines()
  local st, ds, ps = ns.Source.stats, ns.Display.stats, ns.Plates.stats
  local ign = 0
  for _, n in pairs(st.ignored) do ign = ign + n end
  local liveN, pooled, made = ns.Display.Counts()
  local nerr = 0
  for _ in pairs(ns.errors) do nerr = nerr + 1 end
  return {
    { "Events received", tostring(st.events) },
    { "Drawn", tostring(st.shown) },
    { "Not drawn", tostring(ign) .. " (/sct status: why)" },
    { "Nameplates tracked", tostring(ns.Plates.Count()) .. " now, " .. ps.most .. " at most" },
    { "Numbers on screen", tostring(liveN) .. " (" .. pooled .. " waiting in the pool, " .. made .. " made)" },
    { "Drawing failures", tostring(ds.failed) },
    { "Blizzard's numbers", ns.Game.IsHidden() and "switched off by Siobi (mode A)" or "as you set them" },
    { "Errors", nerr == 0 and "none" or tostring(nerr) .. " (/sct status)" },
  }
end

local function StatusPage(_, R)
  R:Section("Since you logged in")
  local rows = {}
  for i = 1, #StatusLines() do rows[i] = R:Row("") end
  local function update()
    for i, v in ipairs(StatusLines()) do
      local row = rows[i]
      row.label:SetText(v[1])
      if not row.value then row.value = UI.Font(row, "GameFontHighlight"); row.value:SetPoint("LEFT", R.ctrl, 0) end
      row.value:SetText(v[2])
    end
  end
  R:Track({ Refresh = update })
  R:Note("/sct test: sample numbers.  /sct move: drag where your numbers start.  /sct on, /sct off.  /sct status: all of this and more in chat (why numbers weren't drawn, what the game has).")
  R:Section("Start afresh")
  R:Button("Reset everything", "Defaults", 96, function()
    ns.ResetDB(); Changed(); Refresh()
  end, "Every Siobi Combat Text setting back to its default (Blizzard's own numbers keep theirs: see Blizzard Combat Text Tuning).")
end

-- the game's numbers' font: the game's own, or one of ours (it reads it when you log in)
local function GameFonts()
  local list = { { "", "Blizzard (Default)" } }
  for _, f in ipairs(Fonts({ ns.db.gameFont })) do list[#list + 1] = f end
  return list
end

local function OnOthersPage(_, R)
  local G = ns.Game
  R:Note("Blizzard's own numbers over your targets (Nameplates: Blizzard (Default)). The game knows whose hit each one is, so other players' never show. It draws them itself: they can be switched on and off and tuned here, but not moved, recoloured or given paths (the game offers addons no way). Hit something to see a change.")
  R:Note("While Siobi has switched them off for Siobi's numbers, these switches set what they'll be when they're given back.")
  R:Section("What shows over your target")
  for _, row in ipairs(G.SHOW) do
    if G.Has(row[1]) then
      R:Check(G.Label(row), { function() return G.UserOn(row[1]) end, function(v) G.UserSet(row[1], v and "1" or "0") end }, nil, row[4])
    end
  end
  R:Section("Their look")
  if G.Has(G.SCALE) then
    R:Slider("Size", 0.5, 2.5, 0.05, { G.Scale, G.SetScale }, pct, nil, "How big Blizzard's numbers are (100%: Blizzard's own size).", 100)
  end
  if G.Has(G.CLASSIC) then
    R:Check("Classic style", { function() return G.On(G.CLASSIC) end, function(v) G.Set(G.CLASSIC, v and "1" or "0") end }, nil,
      "Blizzard's own setting classicStyleWorldText: its Classic-era style of numbers rather than the newer one.")
  end
  local sample
  local font = R:Selector("Font", 300, GameFonts(), { function() return ns.db.gameFont or "" end, function(v) ns.db.gameFont = (v ~= "" and v) or nil end },
    function()
      sample.Refresh()
      ns.Print("Blizzard's numbers' font changes when you next log in: log out to the character screen and back in (a /reload isn't enough).")
    end,
    "Blizzard's numbers' font, and Blizzard's combat text over you. The game reads it only when you log in: log out to the character screen and back in (a /reload isn't enough). A font the game can't load is skipped (Blizzard's own is kept). When EllesmereUI's Combat Text Font is set, EllesmereUI's is used and this is greyed out.")
  R:Track({ Refresh = function() font.SetActive(not G.EllesmereFont()) end })
  sample = SampleRow(R, "Preview", function()
    return { font = G.EllesmereFont() or ns.db.gameFont or G.fontDefault or ns.Display.DEFAULT_FONT, size = 30, color = { 1, 1, 1 }, outline = "OUTLINE" }
  end, "1,234  5,678  Dodge", "The font above (EllesmereUI's, when it's set). Only the font: the game picks the numbers' size and colour itself. They show in it once you've logged out to the character screen and back in.")
  R:Section("Fine tuning")
  R:Note("Blizzard's own settings for how its numbers move. The game doesn't describe them: each tooltip says what it looks like from its name, Blizzard's default and the slider's range. Type an exact value in the box. Hit something (a training dummy is ideal) to see.")
  local refused = {}
  for _, t in ipairs(G.TUNE) do
    local name, lo, hi, step = t[1], t[3], t[4], t[5]
    if G.Has(name) then
      local d = G.Default(name) or t[6]
      local decimals = step < 0.01 and 3 or 2
      local fmt = function(v) return string.format("%." .. decimals .. "f", v) end
      R:Slider(t[2], lo, hi, step, { function() return tonumber(G.Get(name)) or tonumber(d) or lo end, function(v)
        local want = string.format("%." .. decimals .. "f", v)
        G.Set(name, want)
        -- the game may not take every value (below 0, say): say what it kept, once per value
        local now = tonumber(G.Get(name))
        if now == nil or math.abs(now - v) > step / 2 then
          if refused[name] ~= want then
            refused[name] = want
            ns.Print(string.format("the game didn't take %s for %s: it's %s.", want, t[2], tostring(G.Get(name) or "unknown")))
          end
        else
          refused[name] = nil
        end
      end }, fmt, nil, t[7] .. "\n\nFrom its name: the game doesn't document " .. name .. ". Blizzard's default: " .. tostring(d)
        .. ". Slider: " .. fmt(lo) .. " to " .. fmt(hi) .. " (type a value in the box; it's kept in that range).", 1)
    end
  end
  R:Section("Start afresh")
  R:Button("Blizzard's numbers back to their defaults", "Defaults", 96, function()
    G.ResetAll(); Changed(); Refresh()
  end, "Every setting on this page back to Blizzard's defaults.")
end

-- the Styles pages: every kind of number on one screen, each with all its settings in view
local KIND_TIP = {
  hit = "Damage numbers.", crit = "Critical hits (and crushing blows).", heal = "Heals.", critHeal = "Critical heals.",
  miss = "Every miss word, one look for them all: Miss, Dodge, Parry, Block, Resist, Immune, Absorb, Evade, Deflect and Reflect. (Seen on WoW: Forever so far: Dodge, Parry, Block.)",
}
local SAMPLE = { hit = "1,234", crit = "2,468", heal = "1,234", critHeal = "2,468", miss = "Dodge" }
local function KindRows(R, screen, cat, fonts)
  local c = ns.CAT[cat]
  local function L() return ns.db.look[screen][cat] end
  local function F(field) return { function() return L()[field] end, function(v) L()[field] = v end } end
  local who = c[2] .. (screen == "self" and " on you" or " over nameplates")
  local function tip(t) return who .. ": " .. t end
  R:Section(c[2])
  R:Note(KIND_TIP[cat] .. (c[3] == "miss" and (screen == "self" and " Shows when Misses is on (Your Numbers)." or " Shows when Misses is on (Nameplates).") or ""))
  local sample = SampleRow(R, "Preview", L, function(l)
    local t = SAMPLE[cat]
    if c[4] then t = l.marks == "stars" and ("*" .. t .. "*") or l.marks == "bang" and (t .. "!") or t end
    if c[3] == "heal" and ns.db.healPlus then t = "+" .. t end
    return t
  end, tip("how it looks: its font, colour, outline, shadow and opacity, at its size (up to " .. SAMPLE_MAX .. " here). Its path shows in the preview while this window is open."))
  local Test = function() sample.Refresh(); Test() end
  R:Selector("Font", 300, fonts, F("font"), Test, tip("its font: Blizzard's own fonts, plus any SharedMedia fonts your other addons bring."))
  R:Slider("Size", 8, 72, 1, F("size"), px, Test, tip("its text size, in pixels. 8 to 72; type an exact size in the box."), 1)
  R:Swatch("Colour", function() return L().color end, Test, tip("its colour."))
  R:Toggle("Outline", 160, OUTLINES, F("outline"), Test, tip("a dark edge around the text, so it reads on any background. Sharp: no smoothing, crisp at small sizes."))
  R:Slider("Shadow", 0, 4, 1, F("shadow"), px, Test, tip("a drop shadow under the text, this many pixels down and right. 0 (none) to 4."), 1)
  R:Slider("Opacity", 0.2, 1, 0.05, F("alpha"), pct, Test, tip("how solid it is at its brightest (it fades out at the end either way). 20% to 100%."), 100)
  R:Toggle("Path", 160, ns.Display.ANIMS, F("anim"), Test, tip("how it moves: Up, Down, Fountain (an arc to either side), Rainfall (drops from a spread), Fireworks (bursts out), or Still."))
  R:Slider("Time on screen", 0.5, 4, 0.1, F("duration"), secs, Test, tip("how long it stays before it's gone; longer is also slower along its path. 0.5 to 4 seconds."))
  R:Slider("Travel", 0.3, 2.5, 0.05, F("travel"), pct, Test, tip("how far it moves along its path. 30% to 250% of the path's usual distance."), 100)
  local spot = screen == "self" and "your spot (Placement)" or "the nameplate's spot (Siobi Combat Text Placement)"
  R:Slider("Start across", -200, 200, 1, F("x"), px, Test, tip("where it starts: left (below 0) or right (above 0) of " .. spot .. ". -200 to 200."), 1)
  R:Slider("Start up", -200, 200, 1, F("y"), px, Test, tip("where it starts: up (above 0) or down (below 0) from " .. spot .. ". -200 to 200."), 1)
  if c[4] then
    R:Check("Pop", F("pop"), Test, tip("bursts out big, then settles (its size is the Size above)."))
    R:Toggle("Marks", 160, MARKS, F("marks"), Test, tip("marks around the number."))
  end
  R:Button("Copy this look to every kind", "Copy", 96, function()
    local src = L()
    for k, l in pairs(ns.db.look[screen]) do
      if k ~= cat then
        local cp = Copy(src)
        cp.pop, cp.marks, cp.color = l.pop, l.marks, l.color -- (each kind keeps its own colour; crits their pop and marks)
        ns.db.look[screen][k] = cp
      end
    end
    Refresh(); Test()
  end, tip("copies its font, size, outline, shadow, opacity, path, time, travel and start to every other kind on this page. Colours (and crits' pop and marks) stay each kind's own."))
  R:Button("Back to its default", "Defaults", 96, function()
    ns.db.look[screen][cat] = Copy(ns.Looks(screen)[cat])
    Refresh(); Test()
  end, tip("its look and motion back to the defaults."))
end
local function StylesPage(screen)
  return function(_, R)
    if screen == "self" then
      R:Note("Every kind of number on you, each with all its settings. Changes show in the preview while this window is open.")
    else
      R:Note("Every kind of number Siobi draws over nameplates (Nameplates: Siobi), each with all its settings. Target something with a nameplate to see the preview over it.")
    end
    local fonts = Fonts(UsedFonts())
    for _, c in ipairs(ns.CATS) do KindRows(R, screen, c[1], fonts) end
  end
end

local function NameplatesPage(_, R)
  local P = function(k) return S("plates." .. k) end
  R:Section("Which numbers")
  R:Toggle("Numbers over nameplates", 260, MODES, P("mode"), function()
    Changed(); Refresh(); Test()
    if ns.db.plates.mode == "all" then ns.Print("Siobi's nameplate numbers show ALL numbers: other players' hits and heals on the same unit too, not only yours.") end
  end,
    "Blizzard (Default): Blizzard's own numbers. It knows whose hit it was, so only your damage and heals show; it draws them itself, so their look is only what the Blizzard Combat Text Tuning page offers.\n\nSiobi: Siobi draws over each nameplate with every setting here, and shows ALL numbers. " .. EVERYONE)
  R:Note("Blizzard (Default): Blizzard's own numbers, only yours (the game knows who hit). Siobi: Siobi's numbers over every nameplate, styled your way.")
  local y0 = R.y   -- (the two notes share one place: only one shows)
  local warn = R:Note("Siobi shows ALL numbers: every hit and heal on a unit, other players' too, not only yours. WoW: Forever doesn't tell addons whose hit or heal it was.")
  warn:SetTextColor(1, 0.35, 0.25)
  local y1 = R.y
  R.y = y0
  local tune = R:Note("Blizzard's numbers can be fine-tuned on the Blizzard Combat Text Tuning page (under Nameplates): what shows, their size, font and how they move.")
  R.y = math.min(y1, R.y)
  tune:SetTextColor(1, 0.82, 0)
  R:Track({ Refresh = function()
    local siobi = ns.db.plates.mode == "all"
    warn:SetShown(siobi); tune:SetShown(not siobi)
  end })
  local function A() return ns.db.plates.mode == "all" end
  local rows = {}
  local function track(c) rows[#rows + 1] = c; return c end
  track(R:Check("Hide Blizzard's numbers meanwhile", P("hideNative"), Changed,
    "While Siobi is chosen, Blizzard's own damage and healing numbers are switched off, so your hits don't show twice. Switched off only once Siobi's nameplate numbers have started and drawn a test number, and never in combat (it waits). Given back as they were when you go back to Blizzard, /sct off, or log out (switched off again when you log in)."))
  R:Section("What shows (Siobi)")
  track(R:Check("Damage", P("damage"), nil, "Hits on the unit, from anyone. " .. EVERYONE))
  track(R:Check("Healing", P("heals"), nil, "Heals on the unit, from anyone. " .. EVERYONE))
  track(R:Check("Crits", P("crits"), nil, "Critical hits and heals (with their own look: Siobi Combat Text Nameplate Styles). Off: crits don't show at all."))
  track(R:Check("Misses", P("misses"), nil, "Miss, Dodge, Parry, Block and the other words, over the unit that avoided the attack."))
  R:Section("Which units (Siobi)")
  track(R:Check("Enemies", P("enemies"), nil, "Units you can attack."))
  track(R:Check("Friends", P("friends"), nil, "Units you can't attack: players, friendly NPCs. (In dungeons and raids the game doesn't let addons draw on friendly nameplates.)"))
  track(R:Check("Your target", P("target"), nil, "The unit you have targeted."))
  track(R:Check("Everything else", P("others"), nil, "Every other unit with a nameplate. Off: only your target's numbers show."))
  R:Note("If the game hides whether a unit is an enemy or your target, its numbers show only when both choices in that pair are on (then the answer doesn't matter).")
  R:Track({ Refresh = function() for _, c in ipairs(rows) do c.SetActive(A()) end end })
  R:Section("Try it")
  R:Button("Samples over your target's nameplate", "Test", 96, function()
    if not ns.Source.Test() then ns.Print(A() and "target something with a nameplate to see samples over it." or "samples over nameplates show with Siobi's numbers (Nameplates: Siobi).") end
  end, "Target something with a nameplate (out of combat is fine): samples show over it, as they would in a fight. Siobi's numbers only (Nameplates: Siobi).")
end

local function PlatePlacementPage(_, R)
  local P = function(k) return S("plates." .. k) end
  R:Note("Where Siobi's numbers start on each nameplate (Nameplates: Siobi). They follow the nameplate as the unit moves; each kind can be moved further on the Siobi Combat Text Nameplate Styles page.")
  R:Section("On the nameplate")
  R:Toggle("Start", 200, PLATE_POINTS, P("point"), Test, "Above the plate: its top edge. On the plate: its middle. Below: its bottom edge.")
  R:Slider("Across", -200, 200, 1, P("x"), px, Test, "Left (below 0) or right (above 0) of that point. -200 to 200.", 1)
  R:Slider("Up", -200, 200, 1, P("y"), px, Test, "Up (above 0) or down (below 0) from that point. -200 to 200.", 1)
  R:Section("Heals apart")
  R:Check("Heals start apart from damage", P("separate"), Test, "Heals start at their own spot: the one above, moved by the two below.")
  R:Slider("Heals across", -200, 200, 1, P("healX"), px, Test, "How far right (above 0) or left (below 0) of damage heals start. -200 to 200.", 1)
  R:Slider("Heals up", -200, 200, 1, P("healY"), px, Test, "How far up (above 0) or down (below 0) of damage heals start. -200 to 200.", 1)
end

local function CrowdingPage(_, R)
  local P = function(k) return S("plates." .. k) end
  R:Section("Over each nameplate (Siobi)")
  R:Slider("Most at once", 0, 20, 1, P("perPlate"), count, nil, "Numbers on one nameplate at once. 0 (no limit) to 20.", 1)
  R:Slider("Most damage", 0, 20, 1, P("perPlateDamage"), count, nil, "Damage numbers (crits included) on one nameplate at once. 0 (no limit) to 20.", 1)
  R:Slider("Most heals", 0, 20, 1, P("perPlateHeal"), count, nil, "Heal numbers on one nameplate at once. 0 (no limit) to 20.", 1)
  R:Toggle("Over a limit", 200, OVERFLOW, P("overflow"), nil, "The oldest goes: the new number shows and the oldest is removed. Skipped: the new number doesn't show.")
  R:Check("Merge rapid hits", P("merge"), nil, "Hits of one kind on one nameplate arriving close together show as one number, the newest, with a count (1234 x3). The amounts can't be added up: the game hides them from addons.")
  R:Slider("Merge within", 0.1, 1.5, 0.05, P("mergeWindow"), secs, nil, "How close together hits must be to merge. 0.1 to 1.5 seconds.")
  R:Toggle("Spread", 200, SPREADS, P("spread"), Test, "Scatter: each number starts a random distance from the spot. Lanes: each new number on a nameplate takes the next of 5 lanes side by side.")
  R:Slider("Spread distance", 0, 80, 1, P("spreadPx"), px, Test, "Scatter: up to this far from the spot. Lanes: this far apart. 0 to 80.", 1)
  R:Section("On you")
  R:Slider("Most at once by you", 0, 20, 1, S("self.max"), count, nil, "Numbers on you at once; the oldest goes. 0 (no limit) to 20.", 1)
  R:Slider("Scatter by you", 0, 80, 1, S("self.spread"), px, Test, "Each number on you starts up to this far from your spot, so fast hits don't stack. 0 to 80.", 1)
  R:Section("Everywhere")
  R:Slider("Most numbers at once", 10, 200, 5, S("maxTotal"), tostring, nil, "All numbers on screen at once, on you and over nameplates. 10 to 200. Over it, the oldest goes (or, over nameplates with Skipped, the new one).", 1)
end

local function BuildWindow()
  window = UI.Settings({ name = "SiobiCombatTextOptionsWindow", title = "Siobi Combat Text",
    bug = function() ns.ShowBugReport() end,
    pages = {
      { "Your Numbers", "Heals you get and damage you take, by your character.", function(_, R)
        R:Section("Siobi Combat Text")
        R:Check("Show numbers", S("enabled"), Changed, "Siobi's numbers: on you, and over nameplates with Nameplates: Siobi. Off: none (and Blizzard's own numbers are given back if Siobi switched them off).")
        R:Check("Preview while this window is open", S("preview"), nil,
          "Sample numbers keep coming (on you, and with Nameplates: Siobi over your target's nameplate) so you can see each change.")
        R:Button("Try it", "Test", 96, function() ns.Source.Test() end, "Sample numbers on you (and over your target's nameplate with Nameplates: Siobi).")
        R:Section("On you")
        R:Check("Heals", S("self.heals"), nil, "Heals you get, by your character: your own and other players' heals on you (the game doesn't say who healed).")
        R:Check("Damage", S("self.damage"), nil, "Damage you take, by your character.")
        R:Check("Misses (you dodged, parried...)", S("self.misses"), nil, "When you dodge, parry or block an attack, the word shows by your character.")
      end },
      { "Placement", "Where your numbers start.", function(_, R)
        R:Section("By you")
        R:Note("The game gives you no nameplate of your own, so your numbers start from a spot on screen: your character (the screen's middle) or your player frame.")
        R:Toggle("Start from", 200, SELF_SPOTS, S("self.anchor"), function()
          local d = SELF_DEFAULT[ns.db.self.anchor] or SELF_DEFAULT.screen
          ns.db.self.x, ns.db.self.y = d[1], d[2]
          Refresh(); Test()
        end, "Where your numbers start. Your character: the middle of the screen, where your character stands. Your player frame: its top edge (when it's hidden by another unit frame addon, your character is used). Changing this puts Across and Up back to that spot's defaults.")
        R:Button("Drag them there", "Move", 96, function() ns.Source.ToggleMover() end,
          "Shows a box where your numbers start: drag it, right-click when done.")
        R:Slider("Across", -600, 600, 1, S("self.x"), px, Test, "Moves where your numbers start: left (below 0) or right (above 0) of the spot above. -600 to 600.", 1)
        R:Slider("Up", -500, 500, 1, S("self.y"), px, Test, "Moves where your numbers start: up (above 0) or down (below 0) from the spot above. -500 to 500.", 1)
        R:Check("Heals one side, damage the other", S("self.split"), Test, "Your heals start to the right, damage and misses to the left.")
        R:Slider("Gap between them", 20, 400, 5, S("self.gap"), px, Test, "How far apart your heals and your damage start, when they're split. 20 to 400.", 1)
      end },
      { "Styles", "Every kind of number on you: font, size, colour, path and motion.", StylesPage("self") },
      { "Nameplates", "Numbers over nameplates: Blizzard's own (only yours) or Siobi's (all numbers).", NameplatesPage },
      { "Siobi Combat Text Placement", "Where Siobi's numbers start on each nameplate.", PlatePlacementPage },
      { "Siobi Combat Text Nameplate Styles", "Every kind of Siobi number over nameplates: font, size, colour, path and motion.", StylesPage("plates") },
      { "Blizzard Combat Text Tuning", "Blizzard's own combat text over your targets: what shows, size, tuning.", OnOthersPage },
      { "Text and Layer", "Number style, the + on heals, and the numbers' layer.", function(_, R)
        R:Section("Numbers")
        R:Toggle("Style", 160, NUMBERS, S("numbers"), Test, "Short: 12.3K. Full: 12,345.")
        R:Check("\"+\" before heals", S("healPlus"), Test, "Heals show as +567 rather than 567.")
        R:Section("Layer")
        R:Toggle("Numbers show", 160, LAYERS, S("strata"), TestLayer, "Over the UI: on top of everything. Behind: under your frames and bars.")
      end },
      { "Crowding", "Limits, merging and spread.", CrowdingPage },
      { "Status", "What it's seen, the commands, and starting afresh.", StatusPage },
    },
    categories = { { "On You", { 1, 2, 3 } }, { "Nameplates", { 4, 5, 6, 7 } }, { "All Numbers", { 8, 9 } }, { "Help", { 10 } } } })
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
UI.JoinSuite("Siobi Combat Text", "Combat numbers on you and over nameplates.",
  "Interface\\AddOns\\SiobiCombatText\\Media\\Logo", 8, GetWindow)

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

local function List(t)
  local l = {}
  for k, n in pairs(t) do l[#l + 1] = k .. " " .. tostring(n) end
  table.sort(l)
  return #l > 0 and table.concat(l, ", ") or "none"
end
-- (0.2.2) the status as lines: /sct status prints them, the bug report joins them
local function ReportLines()
  local out = {}
  local function add(m) out[#out + 1] = m end
  local db, G, P = ns.db, ns.Game, ns.Plates
  local st, ds, ps = ns.Source.stats, ns.Display.stats, P.stats
  local liveN, pooled, made = ns.Display.Counts()
  add(string.format("%s. Nameplates: %s.", db.enabled and "On" or "Off",
    db.plates.mode == "all" and "Siobi (ALL numbers: other players' show too)" or "Blizzard (Default) (only yours)"))
  add(string.format("events received %d, drawn %d. By token: %s.", st.events, st.shown, List(st.tokens)))
  add("not drawn: " .. List(st.ignored) .. ".")
  add("by kind: " .. List(st.kinds) .. ". School field: " .. List(st.school) .. ".")
  add(string.format("nameplates: tracked %d (most %d); added %d, removed %d, token reused before removal %d, plate changed under a token %d, plate moved to another token %d, forbidden %d, no plate %d, rescans %d.",
    P.Count(), ps.most, ps.added, ps.removed, ps.readded, ps.recycled, ps.moved, ps.forbidden, ps.missing, ps.scans))
  add(string.format("numbers: on screen %d, in the pool %d, made %d; drawn %d, merged %d, over a limit %d; released: plate gone %d, plate no longer theirs %d, anchor hidden %d; drawing failures %d (over nameplates %d).",
    liveN, pooled, made, ds.shown, ds.merged, ds.dropped, ds.released, ds.stale, ds.hidden, ds.failed, ds.plateFailed))
  local api = {}
  for k, v in pairs(P.api) do api[k] = v and "yes" or "NO" end
  add("client has: " .. List(api) .. "; nameplate manager ready " .. tostring(P.ready) .. "; test draw " .. tostring(ns.Display.selfTest) .. ".")
  local nat = {}
  for _, name in ipairs(G.HIDE) do
    if G.Has(name) then nat[(name:gsub("^floatingCombatText", ""):gsub("_v2$", ""))] = G.Get(name) end
  end
  add(string.format("Blizzard's numbers: %s; switched off by Siobi %s%s%s.", List(nat), G.IsHidden() and "yes" or "no",
    G.pending and " (waiting for combat to end)" or "", G.gaveUp and "; given back after drawing failures" or ""))
  local F = G.font
  local fs = (F.state == "set" and "set this session") or (F.state == "ellesmere" and "left to EllesmereUI's Combat Text Font")
    or (F.state == "rejected" and "the game couldn't load it: its own font kept") or "Blizzard's own"
  add(string.format("Blizzard's numbers' font: chosen %s; %s; now %s.", tostring(db.gameFont or "Blizzard (Default)"), fs, tostring(DAMAGE_TEXT_FONT)))
  for where, e in pairs(ns.errors) do add(string.format("error in %s (x%d): %s", where, e.n, e.msg)) end
  return out
end
local function Status() for _, l in ipairs(ReportLines()) do ns.Print(l) end end

-- (0.2.2) Bugs & Feedback (the settings window's button, /sct report): the report line to paste and
-- a few counters, as the other addons' (Settings.lua UI.ShowBugReport)
local function BugReport()
  local okB, build, number, _, toc = pcall(GetBuildInfo)
  local class = UnitClass and select(2, UnitClass("player"))
  local level = UnitLevel and UnitLevel("player")
  local line = string.format("Siobi Combat Text; client %s (%s), interface %s; %s %s // ", okB and tostring(build) or "?",
    okB and tostring(number) or "?", okB and tostring(toc) or "?", tostring(class), tostring(level))
    .. table.concat(ReportLines(), " // ")
  local st, nerr = ns.Source.stats, 0
  for _ in pairs(ns.errors) do nerr = nerr + 1 end
  return line, {
    { "Interface\\Icons\\Spell_Holy_FlashHeal", "Numbers", ns.db.enabled and "on" or "off" },
    { "Interface\\Icons\\Ability_Hunter_SniperShot", "Nameplates", ns.db.plates.mode == "all" and "Siobi" or "Blizzard (Default)" },
    { "Interface\\Icons\\INV_Misc_PocketWatch_01", "Events received", tostring(st.events) },
    { "Interface\\Icons\\INV_Misc_Note_01", "Drawn", tostring(st.shown) },
    { "Interface\\Icons\\Spell_Shadow_SacrificialShield", "Blizzard's numbers off", ns.Game.IsHidden() and "yes" or "no" },
    { "Interface\\Icons\\INV_Misc_QuestionMark", "Errors caught", tostring(nerr) },
  }
end
local BUG = { name = "SiobiCombatTextReportWindow", title = "Siobi Combat Text Bugs & Feedback",
  repo = "https://github.com/califaxop/siobi-combat-text/issues/new",
  included = "Included: Siobi Combat Text's version, the game client, your class and level, its settings and counters, and Blizzard's combat-text settings. Never: your name, realm, guild or other players.",
  build = BugReport }
function ns.ShowBugReport(kind)
  local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  BUG.version = get and get(ns.name or "SiobiCombatText", "Version") or nil
  return UI.ShowBugReport(BUG, kind)
end

-- /sct cvars: every combat-text setting the client has (its own list, when it gives one), so
-- settings this page doesn't know of can be found, not guessed
local function CVars()
  local G = ns.Game
  local list
  for _, get in ipairs({ function() return C_Console and C_Console.GetAllCommands and C_Console.GetAllCommands() end,
    function() return ConsoleGetAllCommands and ConsoleGetAllCommands() end }) do
    local ok, l = pcall(get)
    if ok and type(l) == "table" and #l > 0 then list = l; break end
  end
  if not list then
    ns.Print("the client doesn't list its settings to addons (no C_Console.GetAllCommands or ConsoleGetAllCommands).")
    return
  end
  local known, found = {}, {}
  for _, t in ipairs(G.TUNE) do known[t[1]] = t[2] end
  for _, c in ipairs(list) do
    local name = type(c) == "table" and c.command
    local low = type(name) == "string" and name:lower() or ""
    if (low:find("worldtext", 1, true) or low:find("combattext", 1, true)) and G.Get(name) ~= nil then found[#found + 1] = name end
  end
  table.sort(found)
  ns.Print(string.format("the client's combat-text settings (%d; * not on Blizzard Combat Text Tuning):", #found))
  for _, name in ipairs(found) do
    local shown = known[name]
    for _, row in ipairs(G.SHOW) do if row[1] == name then shown = true end end
    if name == G.SCALE or name == G.CLASSIC then shown = true end
    ns.Print(string.format("  %s%s = %s (default %s)", shown and "" or "* ", name, tostring((G.Get(name))), tostring((G.Default(name)))))
  end
end

SLASH_SIOBICOMBATTEXT1 = "/sct"
SLASH_SIOBICOMBATTEXT2 = "/siobict"
SlashCmdList.SIOBICOMBATTEXT = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "test" then
    ns.Source.Test()
  elseif cmd == "on" or cmd == "off" then
    ns.db.enabled = cmd == "on"
    Changed()
    ns.Print(ns.db.enabled and "on." or "off (Blizzard's own numbers are as you set them).")
    if window and window:IsShown() then window.Refresh() end
  elseif cmd == "status" then
    Status()
  elseif cmd == "report" then
    ns.ShowBugReport()
  elseif cmd == "cvars" then
    CVars()
  elseif cmd == "move" then
    ns.Source.ToggleMover()
  else
    local ok, e = pcall(ns.OpenOptions)
    if not ok then ns.Print("settings error: " .. tostring(e)) end
  end
end
