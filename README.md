# Siobi Combat Text

Damage and healing numbers by the character they happen to, for WoW: Forever.

- **On enemies fighting you:** numbers on the nameplate of every enemy fighting you or your pet,
  not only your target's; other players' fights stay quiet. Crits are bigger and pop; damage is
  coloured by spell school; dodge, parry, block and the rest show as words.
- **On friends (off by default):** heals on friendly players' nameplates (turn on Friendly Player
  Nameplates). If your target has no nameplate, its numbers show by your target frame instead.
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

- The game doesn't say who dealt a hit. Numbers show only on enemies fighting you or your pet
  (you're on their threat list), so a stranger's fight stays quiet; but an enemy you and your group
  are all fighting shows everyone's damage. Heals on friends, when on, are every healer's.
- No spell names or icons.
- No hiding small hits or sizing numbers by amount.

## Recent changes

- **0.1.0:** First version: damage and healing numbers on nameplates and by you, with settings for where they start, how they move, and how they look.

## Credits

The number paths and crit "pop" follow [NameplateSCT](https://github.com/Justw8/NameplateSCT)'s
(MIT, Copyright (c) 2020 Justwait).
