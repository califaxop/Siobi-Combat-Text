# Siobi Combat Text: architecture

## 1. Audit of 0.1.0 test 6 (before 0.2.0)

### Data flow in test 6

- `UNIT_COMBAT` goes to `Source.OnUnitCombat`.
  - Only `unit == "player"` is used: heals, damage and misses on you.
  - These go to `Display.Show`, anchored to `UIParent` CENTER or `PlayerFrame` TOP.
- Numbers on other units are the game's own. `Game.lua` switches and tunes them through CVars.
- `Options.lua` builds 8 pages with the shared settings kit (`Settings.lua`, `Suite.lua`).

### Bugs and debt found in test 6

| Where | Problem |
|---|---|
| `Display.lua` | `Step` calls `ClearAllPoints` and `SetPoint` on the anchor frame every frame for every number. It could anchor once and move only the text. |
| `Display.lua` | `Crowd()` walks every live number on every new number (O(n)). There's no global cap. |
| `Display.lua` | `D.ClearUnit` and `plateUnit` are left over from builds 1–4. Nothing calls them, and they have no generation check. So a recycled token would have kept another unit's numbers. |
| `Display.lua` | `Step` reads `ns.db.offTarget`, `offTargetScale` and `offTargetAlpha`. The v3 migration deleted those settings, so this is dead code. |
| `Display.lua` | `SchoolColor` and `SCHOOLS` are unused. |
| `Display.lua` | `s.scale = otherCritScale for crits whose kind ~= "crit"`. Kind `crit` no longer exists, so this test is meaningless. |
| `Core.lua` | Every look setting is global: one font, size, outline, shadow and opacity for every kind. Only the path and size are set per kind. |
| `Source.lua` | Every miss word shares one colour and one style. Dodge, Parry, Block and the others can't be styled separately. |
| `Game.lua` | `G.Apply()` is a no-op that's still called from Options. |
| `Options.lua` | Status counts only "on you". It reports nothing on the pool, nameplates or API availability. |

## 2. Confirmed capabilities and restrictions

See `API_COMPATIBILITY.md`. In short:

- **Confirmed:**
  - `UNIT_COMBAT` fires for `nameplateN` tokens, for units you aren't fighting too.
  - Its amount is hidden, but the game draws it.
  - Its event and flag are plain strings.
  - Plates can be found by token and anchored to.
  - No API says whose hit it was.
- **Restricted:**
  - The combat log is closed.
  - Plate regions can't be measured.
  - Forbidden plates can't be drawn on.
  - Amounts can't be compared, added or sized.

## 3. Architecture in 0.2.0

```
UNIT_COMBAT ──> Source.lua ──classify (event, flag)──> category
                 │  "player"      → personal path: Display.Show{screen="self", anchor=UIParent|PlayerFrame}
                 │  "nameplateN"  → Mode A only: Plates.Resolve(unit) → {plate, gen}
                 │                  filters (enemy/friend, target/others) → Display.Show{screen="plates", unit, gen, anchor=plate}
                 │  any other token (target, softenemy, targettarget…) → ignored: the same hit as above
NAME_PLATE_UNIT_ADDED/REMOVED, PLAYER_ENTERING_WORLD ──> Plates.lua (token → plate, generation)
                                                          └─ removal/recycle → Display.ReleaseUnit(unit)
Display.lua: one pool for both screens; groups per plate (unit) and "self"; limits; merge; lanes;
             one OnUpdate only while numbers are live; every frame each plate number is checked
             against Plates.Valid(unit, gen, plate)
Game.lua: the game's own numbers (Mode B), and hiding them while Mode A runs (validated first,
          originals kept, given back on leaving Mode A, /sct off, logout and render failures)
```

### Modes on nameplates (never swapped silently)

| Mode | What draws | Whose numbers | Styling |
|---|---|---|---|
| **B: Only yours (the game's)**, the default | The game | Only yours: the game knows the source | The game's switches and tuning only (no colours, paths or offsets) |
| **A: Everyone's (Siobi's)** | SCT, over each nameplate | Everyone's: other players' hits and heals on the same unit show too | Full SCT styling |

- **Default:** Mode B keeps the user's earlier rule: "other player numbers should never show".
- **Choosing Mode A:**
  - Mode A is opt-in, and its settings and tooltips state the attribution limit.
  - With "Hide the game's numbers" on, the game's damage and healing numbers are switched off while Mode A runs. That avoids drawing your own hits twice.
- **When the game's numbers are switched off:**
  - Only once the plate manager has started and a test draw has succeeded.
  - Never in combat: SCT waits until combat ends.
  - The originals are kept in `gameBefore`.
- **When the game's numbers come back:**
  - Leaving Mode A, `/sct off`, or logging out (`PLAYER_LOGOUT`, so disabling SCT doesn't leave them off).
  - After 5 drawing failures.

### Nameplate lifecycle (Plates.lua)

- `byUnit[token] = plate` and `genOf[token] = n`. `n` comes from a counter that only goes up.
- **Added:**
  - If the token was already mapped (a missed removal), the old mapping is released first.
  - If the same plate frame was mapped under another token, that mapping is released too.
- **Removed:** the mapping is dropped and that token's numbers are released.
- **Resolve, on each event:** looks the plate up again. If the frame differs from the mapped one, it's treated as recycled: release, then map again under a new generation.
- **Every frame:** each plate number's `(unit, gen, plate)` must still match, and the plate must be shown. Otherwise the number is released.
- **Loading screen or `/reload`:** all plate numbers are released and the list is rebuilt from `GetNamePlates()`.

### Rendering (Display.lua)

- **Frames:**
  - Each number is a pooled frame plus a font string, anchored once to its anchor's point.
  - Each frame only the text's offset, scale and alpha change.
  - Frames are never created per event once the pool is warm.
- **Categories:** each screen ("self", "plates") has its own style per category:
  - Damage, crit damage, healing, crit healing.
  - Misses: one look for every miss word (miss, dodge, parry, block, resist, immune, absorb, evade, deflect, reflect, misfire).
  - Each style sets font, size, colour, outline, shadow, opacity, path, time, travel and start offset. Crits also set pop and marks.
- **Crowding:**
  - Limits per plate: all numbers, damage, healing.
  - A per-screen limit for numbers on you.
  - A global cap.
  - Overflow either drops the oldest or skips the new number.
- **Merge (optional):** a new number in the same category on the same plate within the window replaces the live one and shows a hit count. This uses event counts only, never the amounts.
- **Spread:** random scatter, or lanes (each new number on a plate takes the next of 5 lanes).

## 4. Risks and compatibility

| Risk | Mitigation |
|---|---|
| A hidden value is compared by accident | Amounts are only passed to `AbbreviateNumbers`/`BreakUpLargeNumbers` and `SetFormattedText`, inside `pcall`. A failure counts as a drawing failure. |
| Plate measurement errors | SCT never calls `GetPoint`, `GetCenter` or `GetTop` on plates. |
| Forbidden plates | Lookup passes `includeForbidden=false` and checks `IsForbidden()`. These units are counted as "no plate". |
| Game's numbers left off if SCT is disabled | They're restored at `PLAYER_LOGOUT` and hidden again at the next login. Whether a CVar set during logout is saved is awaiting confirmation. If it isn't, the Status page gives the command to restore them. |
| Custom nameplate addons (EllesmereUI, FlareUI) | They keep the game's plate base and draw inside it. SCT anchors to the base, so its numbers follow either way. Addons that replace plates entirely (none known on Forever) would still be followed through the base. |
| UI scale | Offsets are in SCT's frame scale (`UIParent`'s), not the plate's, so changing the nameplate size doesn't move numbers away from the plate. |
