# Sir Fallen Core

## 1.0.0
- First release: the level editor build's game-script changes as extensions, the TAS/practice stand-ins, flags, the pause menu's Mods pages and leaderboard routing.
- Uncapped FPS support: the sub-tick engine (`sfmods/core/subtick.gd`), the player's movement states split at `move_and_slide()`, the `SFUncappedFps` stand-in, and once-a-second run saves and book spin at any tick rate.
- Settings rows from mods (`SFCore.add_settings`), drawn on the game's settings pages.
- Public version (still 1.0.0): the SF API 2 in `SFCore` (events, input providers, the player tick owner, modes, pause buttons, respawn handlers, exclusive screens, claims, reserved actions). Core's own game-script changes call it instead of naming TAS, Practice or Uncapped FPS.
- The Bhop Fix is built in and always on; the Bhop Fix mod is retired.
- Paid-DLC guard: Phoenix DLC, its door and the gold armour go back to what Steam says this account owns.
- Mods made for the old Core keep working through `v1_bridge.gd` until they move to the SF API.
- Manifest v2 (`protected`: the Bhop Fix functions); `scan_allow.json` for Core's own scan.
