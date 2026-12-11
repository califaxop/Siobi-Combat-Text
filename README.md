# Siobi Combat Text

Your combat numbers, for WoW: Forever: only yours, never other players'.

- **On you:** heals you get (and, if you like, damage you take and attacks you dodge) by your
  character, with paths (up, down, fountain, rainfall, fireworks, still), crits that pop, and
  your choice of font (SharedMedia fonts too), size, outline, shadow, colours, crit marks, time on
  screen, travel and scatter. They start by your character or your player frame: drag them
  anywhere with `/sct move`. Samples keep coming while the settings are open.
- **On others:** your damage and heals on enemies and friends are the game's own numbers, the
  only ones that show just yours. Siobi Combat Text switches them on and off (damage, periodic
  damage, healing, absorbs, effects), sets their size and font, and gives you the game's own
  fine-tuning settings for them, with a button back to the game's defaults.

`/sct` opens the settings; `/sct test` shows sample numbers; `/sct move` drags where your numbers start.

## What WoW: Forever allows

The combat log is closed to addons on Forever, so this isn't a port of NameplateSCT's engine
(which reads the combat log to show only your hits, and turns itself off on clients like this).
The only combat event addons get, `UNIT_COMBAT`, hides the amount (the game still draws it) and
never says whose hit it was: on an enemy, your hits and another player's look the same. So:

- Your numbers on others are the game's own: it knows whose hit each one is. It draws them
  itself, so they can be tuned but not moved, recoloured or given paths.
- Heals on you include other players' heals on you (the game doesn't say who healed).
- No spell names or icons, and no hiding small hits or sizing by amount.

## Recent changes

- **0.1.0:** First version: heals and damage on you by your character, styled your way, and the game's own numbers (only yours) on others, tuned.

## Credits

The number paths and crit "pop" follow [NameplateSCT](https://github.com/Justw8/NameplateSCT)'s
(MIT, Copyright (c) 2020 Justwait).
