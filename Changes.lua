-- What's new (the Changelogs tab in the settings window, Suite.lua): the latest versions, newest
-- first, in players' words ("We've fixed...", "We've added..."). Updated with each release.
local _, ns = ...
ns.Suite.Changes("Siobi Combat Text", {
  { "0.1.0", {
    "We've added damage and healing numbers by the character they happen to: on enemies' nameplates, on a friend's nameplate when they're healed, and by you when you're healed.",
    "We've added settings for where numbers start (part of the nameplate, your character or player frame with a box to drag, beside your target's frame), each kind's path and size, the font (SharedMedia fonts too), outline, shadow, crit marks, spell school colours, travel, scatter and a limit per character, with a live preview while the settings are open.",
    "We've made Siobi Combat Text show only enemies fighting you or your pet, so other players' fights don't fill your screen; heals on other players are now off by default (the game doesn't say who healed).",
  } },
})
