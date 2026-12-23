# Sir Fallen Mod API

## 1.1.0
- Cannon (editor levels): `shoot_min`, `shoot_max`, `speed_min` and `speed_max` set the ranges of the random time between shots and ball speed. The defaults are the game's own.
- Jumpable cannonballs work: the ball gets Mod API's script even though the game's cannon preloads its scene. They are dark blue, the top bounces the knight about as high as a double jump, and the sides and bottom kill.
- Cannonballs in editor levels go away at the edge of the camera room they were fired in.
- Moving Slope Platform: a style the platform doesn't have shows its first picture instead of nothing.
- The full replacements (`level.gd`, `level_base.gd`) keep the marker text the loader checks for.

## 1.0.0
- Pause menu: mods' buttons can be hidden per level (`add_pause_button(..., shown)`); a long button list moves closer together, or the Helpful Guide box moves to the bottom right, so "Quit Game" is never under it. `ModAPI.pause_menu_open` lets overlays hide while the menu is open.
- First release: the level editor build's game-script changes as extensions, the TAS/practice stand-ins, flags, the pause menu's Mods pages and leaderboard routing.
- Uncapped FPS support: the sub-tick engine (`sfmods/modapi/subtick.gd`), the player's movement states split at `move_and_slide()`, the `SFUncappedFps` stand-in, and once-a-second run saves and book spin at any tick rate.
- Settings rows from mods (`ModAPI.add_settings`), drawn on the game's settings pages.
- Public version (still 1.0.0): the SF API 2 in `ModAPI` (events, input providers, the player tick owner, modes, pause buttons, respawn handlers, exclusive screens, claims, reserved actions). Mod API's own game-script changes call it instead of naming TAS, Practice or Uncapped FPS.
- The Bhop Fix is built in and always on; the Bhop Fix mod is retired.
- Paid-DLC guard: Phoenix DLC, its door and the gold armour go back to what Steam says this account owns.
- Wave 2 (Frogorian's mods on the SF API): the stub autoloads (`TASManager`,
  `PracticeMode`, `SFUncappedFps`), `v1_bridge.gd` and `subtick.gd` are gone.
  The sub-tick engine lives in the Uncapped FPS mod. A mod made for the old Core (before Mod API)
  still loads, with a report warning that it registers nothing.
- `items/le_ball_top.gd` (the jumpable cannonball's top) ships in Mod API now, next
  to the cannonball code that loads it (it was in the Level Editor mod).
- Manifest v2 (`protected`: the Bhop Fix functions); `scan_allow.json` for Mod API's own scan.
- NOTICE.md: which files hold Sir Fallen's own code (the developer's, used
  with permission, not relicensed under MIT).
