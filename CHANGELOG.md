# Changelog

## 0.2.2

- We've added Bugs & Feedback to the settings window (or /sct report): a bug report line to paste and links to report a bug or suggest a feature, as in our other addons.
- We've fixed the addon's description at the top of the settings window running under the search box when several of our addons are installed: it now stops short of it, in a smaller font on two lines when it's long.

## 0.2.1

- We've renamed the choices for numbers over nameplates: Blizzard (Default) and Siobi (were Only yours and Everyone's). Choosing Siobi now warns, on the page and in chat, that it shows ALL numbers; with Blizzard chosen, the page points to Blizzard Combat Text Tuning.
- We've given Siobi Combat Text's tab in the settings windows its own logo.
- We've renamed the pages for Siobi's numbers over nameplates: Siobi Combat Text Placement and Siobi Combat Text Nameplate Styles (they only apply with Nameplates: Siobi).
- We've replaced "the game's" with Blizzard in the settings and chat (Blizzard (Default) where it's the choice).

## 0.2.0

- We've added numbers over nameplates, as a choice:
  - **Only yours (the default):** Blizzard's own numbers. The game knows whose hit each one is, so other players' never show.
  - **Everyone's:** Siobi draws over each nameplate, styled your way. WoW: Forever doesn't tell addons whose hit it was, so other players' hits and heals on the same unit show too. The settings say so wherever this can be chosen.
- We've made numbers stay with their own nameplate:
  - They follow the nameplate as the unit moves.
  - They're gone the moment its nameplate is, after a loading screen, or when the game hands that nameplate to another unit.
- We've given every kind of number its own look and motion, on you and over nameplates:
  - Damage, crits, heals and crit heals.
  - Misses: one look for every miss word (miss, dodge, parry, block, resist, immune, absorb, evade, deflect, reflect).
  - Each sets its font, size, colour, outline, shadow, opacity, path, time, travel and start. Crits also set their pop and marks.
  - Each shows a preview of its look on the settings page.
- We've added a font for Blizzard's own numbers (Blizzard Combat Text Tuning), with a preview:
  - It shows after you log out to the character screen and back in.
  - A font the game can't load is skipped, and Blizzard's own is kept.
  - When EllesmereUI's Combat Text Font is set, EllesmereUI's is used.
- We've added crowd control for Everyone's mode:
  - Limits per nameplate (all numbers, damage, heals) and for the whole screen.
  - Over a limit, the oldest goes or the new one's skipped.
  - Optionally, rapid hits merge into one number with a count.
  - Spread as scatter or side-by-side lanes.
- We've added nameplate filters for Everyone's mode: enemies, friends, your target, everything else.
- We've made Everyone's mode switch Blizzard's own damage and healing numbers off, so your hits don't show twice:
  - It only does so once Siobi's numbers are working, and never in combat.
  - They come back as they were when you go back to Only yours, type `/sct off`, or log out.
- We've let Fine tuning's start heights go below 0 and Gravity up to 10. When the game won't take a value, Siobi says so in chat.
- We've fixed the boxes beside the Fine tuning sliders: they showed values rounded to whole numbers (0.040 as 0), and clicking into one and out again set it to that.
- We've added Rise (always) to Fine tuning: Blizzard's own upward throw for every number (WorldTextNonRandomZ_v2, found with `/sct cvars`).
- We've added `/sct cvars`: every combat-text setting your game client has, marking the ones Blizzard Combat Text Tuning doesn't offer.
- We've made `/sct status` say what Siobi has seen:
  - Events received and drawn, and why the rest weren't.
  - Nameplates tracked, numbers on screen and in the pool, and drawing failures.
  - What your game client has, and how Blizzard's own numbers are set.

## 0.1.0 (test builds, not released)

- We've added your combat numbers: heals you get (and, if you like, damage you take and attacks you dodge) by your character, with paths, crits that pop, your choice of where they start, and a live preview.
- We've added settings for Blizzard's own numbers over your targets: what shows, their size, and Blizzard's fine-tuning settings.
