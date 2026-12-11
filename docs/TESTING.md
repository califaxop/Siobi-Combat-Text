# Siobi Combat Text 0.2.0: in-game test checklist

**Offline:** `lua5.1 tests/run.lua` runs 51 checks against a stand-in for the client. They can't prove what the real client draws.

**In game:** every item below is still **awaiting in-game testing**.

**How to test:**
- After each scenario, type `/sct status` and keep the lines.
- **Setup:** Nameplates → Numbers over nameplates → **Everyone's**, unless a step says otherwise. Turn on "Friends" for the healing steps.

| # | Scenario | What to look for | `/sct status` |
|---|---|---|---|
| 0 | API check (out of combat, after `/reload`) | Nothing visible yet. | `client has:` all `yes`; `nameplate manager ready true`; `test draw true`; `switched off by Siobi yes` (Everyone's) or `no` (Only yours) |
| 1 | Solo, one creature | Numbers over its plate, following it as it moves. Crits are bigger and pop. Dodge, parry and block show as their words. | `drawn` goes up; `by token: nameplate …`; `same hit under another token (target)` counted, not drawn |
| 2 | Several creatures with plates | Each creature's numbers stay over its own plate. | `nameplates: tracked` = plates on screen |
| 3 | Switching targets fast | Numbers never jump to the new target's plate. With "Everything else" off, only the current target's numbers show. | `released: plate no longer theirs` may rise; no errors |
| 4 | Another player hitting your mob | Their hits show too in Everyone's mode (expected: the documented limit). In Only yours, only yours show. | |
| 5 | Healing friendly players (open world) | Heal numbers over their plates. In dungeons, friendly plates are forbidden. | dungeon: `forbidden` and `no nameplate to draw on` rise |
| 6 | A plate disappears mid-animation (mob dies, walk away, turn the camera) | Its numbers vanish at once, with no stray number left where the plate was. | `released: plate gone` rises |
| 7 | Token reuse (pull many mobs, kill some, more come into view) | A new mob never shows a dead mob's numbers. | `token reused before removal` and `plate changed under a token` (both should usually stay 0) |
| 8 | Entering and leaving combat in Everyone's mode | The game's own numbers stay off. Switching modes in combat waits until the fight ends. | `(waiting for combat to end)` while in combat |
| 9 | Death and resurrection | Numbers carry on after you're back. Nothing stuck on screen. | |
| 10 | `/reload` during and after a fight | No errors; numbers work straight after. | `rescans` rises |
| 11 | `/sct off`, then `/sct on`; disable SCT in the addon list and log in | Off: no Siobi numbers, and the game's own come back. Disabled at login: the game's own numbers are on. | `switched off by Siobi no` while off |
| 12 | High-frequency combat (AoE pack, many plates) | Frame rate steady. Limits hold. With Merge on, counts like `1234 x3`. | `over a limit`, `merged`; `in the pool` stays small |
| 13 | Nameplate addons (EllesmereUI, FlareUI) | Numbers follow those plates the same way. | |
| 14 | Different UI scales and resolutions | Numbers stay the same distance from plates. | |

## Questions this build answers (send the `/sct status` lines)

- **School field:** the `School field:` line says whether it's a number, hidden or missing.
- **Event kinds:** the `by kind:` line lists every kind seen, so absorb, resist and immune can be confirmed or ruled out.
- **Mixed format:** "merged" counts drawn as `1234 x3`. If a merged number shows without its count, mixing a hidden value with a plain count is refused.
- **Logout restore:** set Everyone's, log out, disable SCT at the character screen, log in. The game's own damage numbers should be on.
- **Font:** the game's numbers' font. See its `/sct status` line.
