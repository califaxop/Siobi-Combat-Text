# Siobi Combat Text

Combat numbers for WoW: Forever: on you, and over nameplates.

- **On you:**
  - Heals you get, and optionally damage you take and attacks you dodge, by your character.
  - They start by your character or your player frame. Drag them anywhere with `/sct move`.
- **Over nameplates: you choose.**
  - **Blizzard (Default):** Blizzard's own numbers. The game knows whose hit each one is, so other players' never show. Siobi switches them on and off and tunes them (Blizzard Combat Text Tuning), but the game draws them.
  - **Siobi:** Siobi draws over every nameplate, styled your way, and shows ALL numbers. The numbers follow the nameplate and go the moment it does. Other players' hits and heals on the same unit show too (see below).
- **Every kind of number has its own look:**
  - Damage, crits, heals and crit heals.
  - Misses: one look for every miss word (miss, dodge, parry, block, resist, immune, absorb, evade, deflect, reflect).
  - Each sets its font (SharedMedia fonts too), size, colour, outline, shadow, opacity, path (up, down, fountain, rainfall, fireworks, still), time, travel and start. Crits also pop and can carry marks.
  - A preview of each look sits on its settings page.
- **Blizzard's own numbers' font** (Blizzard Combat Text Tuning), with a preview. It shows after you log out to the character screen and back in. When EllesmereUI's Combat Text Font is set, EllesmereUI's is used.
- **Crowding:**
  - Limits per nameplate and for the whole screen.
  - Merging of rapid hits.
  - Scatter or lanes.
  - Filters for enemies, friends and your target.

`/sct` opens the settings; `/sct test` shows sample numbers; `/sct move` drags where your numbers start; `/sct status` reports what it has seen; `/sct report` opens Bugs & Feedback.

## What WoW: Forever allows

The combat log is closed to addons on Forever, so this isn't a port of NameplateSCT's engine
(which reads the combat log to show only your hits, and turns itself off on clients like this).
The only combat event addons get, `UNIT_COMBAT`, hides the amount (the game still draws it) and
never says whose hit it was: on an enemy, your hits and another player's look the same. So:

- Only Blizzard's own numbers can show only yours: it knows whose hit each one is. It draws them itself, so they can be tuned but not moved, recoloured or given paths.
- Siobi's numbers over nameplates (Siobi) show every hit and heal on that unit, other players' too.
- Heals on you include other players' heals on you (the game doesn't say who healed).
- No spell names or icons. No hiding small hits, adding amounts or sizing by amount: the amounts are hidden from addons.
- Friendly nameplates in dungeons and raids can't be drawn on (the game forbids it).

## Recent changes

- **0.2.2:** We've added Bugs & Feedback to the settings window (or /sct report): a bug report line to paste and links to report a bug or suggest a feature, as in our other addons. We've fixed the addon's description at the top of the settings window running under the search box when several of our addons are installed: it now stops short of it, in a smaller font on two lines when it's long.
- **0.2.1:** the nameplate choices are now Blizzard (Default) and Siobi, with a warning that Siobi shows ALL numbers and a pointer to Blizzard Combat Text Tuning; Siobi Combat Text's tab in the settings windows shows its own logo; the nameplate pages are Siobi Combat Text Placement and Siobi Combat Text Nameplate Styles; Blizzard's own settings are called Blizzard (Default), not "the game's".
- **0.2.0:** numbers over nameplates (Blizzard's own, or Siobi's everyone's), each kind's own look, crowd limits, merging, lanes, filters and fuller diagnostics; a font for Blizzard's own numbers, with previews; more Fine tuning (start heights below 0, Rise (always)) and `/sct cvars`. See CHANGELOG.md.

## Credits

The number paths and crit "pop" follow [NameplateSCT](https://github.com/Justw8/NameplateSCT)'s
(MIT, Copyright (c) 2020 Justwait).
