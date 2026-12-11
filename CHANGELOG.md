# Sir Fallen Core

## 1.0.0
- First release: the level editor build's game-script changes as extensions, the TAS/practice stand-ins, flags, the pause menu's Mods pages and leaderboard routing.
- Uncapped FPS support: the sub-tick engine (`sfmods/core/subtick.gd`), the player's movement states split at `move_and_slide()`, the `SFUncappedFps` stand-in, and once-a-second run saves and book spin at any tick rate.
- Settings rows from mods (`SFCore.add_settings`), drawn on the game's settings pages.
