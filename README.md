# Siobi Combat Text

Damage and healing numbers by the character they happen to, for WoW: Forever.

- **On enemies:** numbers on every mob's nameplate, not only your target's. Crits are bigger and
  pop; damage is coloured by spell school; dodge, parry, block and the rest show as words.
- **On friends:** when a friendly player you can see is healed, the heal shows on their nameplate
  (turn on Friendly Player Nameplates). If your target has no nameplate, its numbers show above
  your target frame instead.
- **On you:** heals you get show by your character (and, if you like, the damage you take).
- **The game's own numbers:** hidden while Siobi Combat Text shows its own, so nothing shows twice,
  and put back when it's off. Their size can be set too.

- **Yours to set:** where numbers start (top, middle or bottom of a nameplate; your character or
  your player frame, with a box to drag; beside your target's frame), each kind's path (up, down,
  fountain, rainfall, fireworks, still) and size, the font (SharedMedia fonts too), outline,
  shadow, opacity, crit marks, colours by kind and spell school, time on screen, travel, scatter,
  and how many at once per character. Samples keep coming while the settings are open.

`/sct` opens the settings; `/sct test` shows sample numbers; `/sct move` drags where your numbers start.

## What WoW: Forever allows

The combat log is closed to addons on Forever, so this isn't a port of NameplateSCT's engine: the
numbers come from the game's `UNIT_COMBAT` event, which hides the amount from addons but lets
them draw it. So:

- A mob shows all the damage it takes, not only yours (the game doesn't say who did it), and a
  friend all the heals they get.
- No spell names or icons.
- No hiding small hits or sizing numbers by amount.

## Recent changes

- **0.1.0:** First version: damage and healing numbers on nameplates and by you, with settings for where they start, how they move, and how they look.

## Credits

The number paths and crit "pop" follow [NameplateSCT](https://github.com/Justw8/NameplateSCT)'s
(MIT, Copyright (c) 2020 Justwait).
