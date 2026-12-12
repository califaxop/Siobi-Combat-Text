-- What's new (the Changelogs tab in the settings window, Suite.lua): the latest versions, newest
-- first, in players' words ("We've fixed...", "We've added..."). Updated with each release.
local _, ns = ...
ns.Suite.Changes("Siobi Combat Text", {
  { "0.2.2", {
    "We've added Bugs & Feedback to the settings window (or /sct report): a bug report line to paste and links to report a bug or suggest a feature, as in our other addons.",
    "We've fixed the addon's description at the top of the settings window running under the search box when several of our addons are installed: it now stops short of it, in a smaller font on two lines when it's long.",
  } },
  { "0.2.1", {
    "We've renamed the nameplate choices to Blizzard (Default) and Siobi: Siobi warns that it shows ALL numbers, and Blizzard points you to Blizzard Combat Text Tuning.",
    "We've given Siobi Combat Text's tab in the settings windows its own logo.",
    "We've renamed the pages for Siobi's numbers over nameplates: Siobi Combat Text Placement and Siobi Combat Text Nameplate Styles (they only apply with Nameplates: Siobi).",
    "We've replaced \"the game's\" with Blizzard in the settings and chat (Blizzard (Default) where it's the choice).",
  } },
  { "0.2.0", {
    "We've added numbers over nameplates, as a choice: Blizzard (Default) (only yours), or Siobi's over every nameplate, styled your way (other players' hits and heals on the same unit show too: WoW: Forever doesn't tell addons whose hit it was).",
    "We've made numbers stay with their own nameplate: they follow it as the unit moves, and go the moment it does or the game hands it to another unit.",
    "We've given every kind of number its own look and motion, on you and over nameplates: damage, crits, heals, crit heals and misses (dodge, parry, block and the rest).",
    "We've added limits per nameplate and for the whole screen, merging of rapid hits, lanes, and filters for enemies, friends and your target.",
    "We've made Siobi's nameplate numbers switch Blizzard's own off while they're on (never in combat), and give them back as they were.",
    "We've added a font for Blizzard's own numbers, with a preview (Blizzard Combat Text Tuning; it shows after you log out and back in), and a preview of every kind of number's look.",
    "We've fixed the boxes beside the Fine tuning sliders showing (and, when clicked, setting) rounded values.",
    "We've let Fine tuning's start heights go below 0 and Gravity up to 10 (Siobi says in chat when the game won't take a value).",
    "We've added /sct cvars: every combat-text setting your game client has.",
    "We've added Rise (always) to Fine tuning: the upward throw every number gets, which Rise (least) and (most) only add to.",
    "We've made /sct status say what Siobi has seen, drawn and skipped, and why.",
  } },
  { "0.1.0", {
    "We've added your combat numbers: heals you get (and, if you like, damage you take and attacks you dodge) by your character, styled your way, with a live preview.",
  } },
})
