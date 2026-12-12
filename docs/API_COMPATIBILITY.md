# Siobi Combat Text: API compatibility on WoW: Forever

**Client:** 1.60.1.71346, Interface 16001.

**Sources:**
- **Probe:** the SiobiCombatTextProbe in-game probe, test 2, run 2026-12-12.
- **Builds 1–4:** in-game reports from the 0.1.0 test builds 1–4.
- **Holdfast:** in-game use by Holdfast 5.x.
- **Forever UI source:** the game's own UI files (`ext/wowui`, 1.60.1 (71346)).

**Status labels:**
- **Confirmed:** seen in game on this client.
- **Source:** read in the game's own UI code. Not tested by us.
- **Awaiting:** not yet seen in game. 0.2.0 test 1 records these: `/sct status` reports them.

## Combat events

| What | Finding | Status |
|---|---|---|
| `COMBAT_LOG_EVENT_UNFILTERED` | Registering it is `ADDON_ACTION_FORBIDDEN`. `RegisterEventCallback` returns false. No events arrive. | Confirmed (Probe) |
| `UNIT_COMBAT` reaches addons | `(unit, event, flag, amount, school)` | Confirmed (Probe) |
| Fires for nameplate tokens | `nameplateN` 21, `target` 20, `player` 19, `targettarget` 13, `softenemy` 2, `softfriend` 1 | Confirmed (Probe) |
| One hit arrives under several tokens | 18 of 18 hits on a target with a nameplate came as both `target` and `nameplateN`. SCT draws only `nameplateN` and `player`, and drops every other token. | Confirmed (Probe) |
| Fires for units you aren't fighting | The user saw numbers on a mob they never engaged (builds 1–4, Lesser Rock Elemental). | Confirmed |
| Event kinds seen | `WOUND`, `WOUND/CRITICAL`, `HEAL`, `HEAL/CRITICAL`, `DODGE`, `PARRY`, `BLOCK/BLOCK` | Confirmed (Probe) |
| Event kinds not yet seen | `MISS`, `RESIST`, `IMMUNE`, `ABSORB`, `EVADE`, `DEFLECT`, `REFLECT`, `CRUSHING`, `GLANCING`. They're handled in case they come. | Awaiting |
| `event` and `flag` readable | They were plain strings in every probe event: they were counted by name. SCT still checks `issecretvalue` and ignores the event if either is hidden. | Confirmed (Probe) |
| `school` readable | Not recorded by the probe. SCT doesn't use it. `/sct status` counts whether it's plain, hidden or missing. | Awaiting |
| `amount` hidden | 76 of 76 amounts were hidden, both in and out of combat. | Confirmed (Probe) |
| Hidden amount drawn by the game | `AbbreviateNumbers`, `SetText` and `SetFormattedText` worked 66 of 66 times. The drawn 261 matched the game's own number. | Confirmed (Probe) |
| `SetFormattedText("%s ×%d", hidden, n)` (a hidden value next to a plain count) | Used by "Merge rapid hits". If it fails, SCT draws the number without the count. | Awaiting |
| Source of a hit | `UNIT_COMBAT` has no source field. | Confirmed (Probe) |

## Attribution: can anything tell whose hit it was?

| API | Result | Status |
|---|---|---|
| Combat log | Closed (see above). | Confirmed |
| `UnitThreatSituation` | Readable in a party in combat. It only says who's fighting the enemy, not whose hit a number is, and shared enemies still mixed numbers. Rejected in test 4. | Confirmed (Holdfast, builds 1–4) |
| `COMBAT_TEXT_UPDATE` with `C_CombatText.GetCurrentEventInfo` | Covers only the middle-of-screen text about you. The first event's info was `nothing`/hidden. | Confirmed (Probe) |
| Damage meter API | Locked to addons (earlier investigation, Windfury procs). | Confirmed |
| The game's own floating numbers | The game knows the source and shows only yours. Addons can only switch them on or off and tune them through CVars. | Source; user's builds 5–6 |

**Conclusion:** no supported API attributes a `UNIT_COMBAT` number to a source. Mode A ("Everyone's numbers") says so wherever it appears.

## Nameplates

| What | Finding | Status |
|---|---|---|
| `C_NamePlate.GetNamePlateForUnit(unit, includeForbidden)` | Returned the plate for 21 of 21 `nameplateN` events. SCT passes `false` and skips forbidden plates. | Confirmed (Probe, Holdfast) |
| `C_NamePlate.GetNamePlates()` | No arguments on Forever. Used to rebuild the plate list after a loading screen or `/reload`. | Confirmed (Holdfast) |
| `plate.namePlateUnitToken`, `plate.UnitFrame.unit` | The token of a plate found by `GetNamePlates()`. | Confirmed (Holdfast) |
| `NAME_PLATE_UNIT_ADDED` / `_REMOVED` | Fire with the token. | Confirmed (Holdfast) |
| `FORBIDDEN_NAME_PLATE_UNIT_ADDED` / `_REMOVED` | Forbidden plates (for example, friendly plates in instances) have their own events. Addons can't draw on them. | Source (Blizzard_NamePlates.lua) |
| Plate frames are reused | The plate base is the game's own frame. On removal the game calls `ClearUnit()` and releases the unit frame; the same base frame returns later for another unit. So anything anchored to it must be released when its unit is removed. | Source (Blizzard_NamePlates.lua) |
| Tokens are reused | A `nameplateN` token is handed to the next unit that gets a plate. | Source; this is why SCT keeps a generation number per token |
| Anchoring addon frames to a plate in combat | Builds 1–4 anchored their numbers to plates in combat, and no errors were reported. | Confirmed (builds 1–4) |
| Measuring plate regions | `Texture:GetPoint()` on a plate part fails with "Can't measure restricted regions" (AggroGlow). SCT never measures a plate: it only uses `SetPoint` relative to it and `IsShown()`. | Confirmed |
| `UnitIsUnit`, `UnitCanAttack` on a nameplate token | Used for the filters. If an answer is hidden, SCT treats it as unknown and draws only when the answer wouldn't matter. | Awaiting (counted as "couldn't tell") |

## The game's own numbers (CVars)

| CVar | Value seen | Status |
|---|---|---|
| `floatingCombatTextCombatDamage_v2` | 1 | Confirmed present (Probe) |
| `floatingCombatTextCombatLogPeriodicSpells_v2` | 1 | Confirmed present |
| `floatingCombatTextCombatHealing_v2` | 1 | Confirmed present |
| `floatingCombatTextPetMeleeDamage_v2`, `floatingCombatTextPetSpellDamage_v2` | 1 | Confirmed present |
| `WorldTextScale_v2` and the `WorldText*_v2` tuning | Defaults from warcraft.wiki.gg; the game gives no description | Present. What each does is read from its name |
| `SetCVar` on these, out of combat | Builds 1–4 hid damage and healing this way, and the user saw them go. | Confirmed |
| `SetCVar` in combat | Not tested. SCT waits until combat ends. | Awaiting |
| `SetCVar` during `PLAYER_LOGOUT` (kept in the saved config) | Used to give the game its numbers back if SCT is later disabled. | Awaiting |
| `DAMAGE_TEXT_FONT` | Read by the game at login. Set only at Siobi's own ADDON_LOADED (0.2.0 test 2), the numbers didn't change. EllesmereUI's Combat Text Font (Cinzel Decorative) does change them: it sets it at its ADDON_LOADED, Blizzard_CombatText's ADDON_LOADED, PLAYER_LOGIN and PLAYER_ENTERING_WORLD, checks the file on `CombatTextFont:SetFont` (pcall) first, and needs a logout to the character screen. Siobi now does the same (0.2.0 test 7), and leaves it to EllesmereUI when `EllesmereUIDB.fctFont` is set. | EllesmereUI's: confirmed in game. Siobi's: awaiting test 7 |
| `classicStyleWorldText` | Changes the game's numbers' look visibly. | Confirmed (0.2.0 test 2) |
| `WorldTextScreenY_v2`, `WorldTextCritScreenY_v2` below 0 | Taken by the game (read back -0.015, -0.020) and numbers start lower, under the nameplate. | Confirmed (0.2.0 test 9) |
| `WorldTextNonRandomZ_v2` | Found with `/sct cvars` (default 2.0): every number's upward throw before the random rise. Below 0 taken (read back -0.20). | Present, confirmed taken (0.2.0 test 11) |
| `WorldTextStartPosRandomness_v2` | With a top-down camera, its spread reads as up and down on screen too (numbers at 1.0 started in the nameplate). | Seen (0.2.0 test 9) |
| A lifetime or count limit for the game's numbers | None in the client's list (`/sct cvars`, 48 settings). | Confirmed absent |
| `C_Console.GetAllCommands` / `ConsoleGetAllCommands` | One of them lists the client's settings (`/sct cvars` worked). | Confirmed (0.2.0 test 10) |
