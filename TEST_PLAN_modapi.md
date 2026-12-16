> **Merged into [sf-sdk/TEST_PLAN.md](https://github.com/sir-fallen-modded/sf-sdk/blob/main/TEST_PLAN.md) (Wave 3, 2026-12-12). Follow that one; this file is kept for reference.**

# Test plan: Mod API after Wave 2 (area B, 2026-12-11) — ALL UNTESTED

Nothing here has run in the game. The agent never starts the game or Godot.
Mod API's main steps are in `sf-sdk/TEST_PLAN.md` (area A); these are only what
area B changed in Mod API.

What changed: the stub autoloads (`TASManager`, `PracticeMode`,
`SFUncappedFps`), `v1_bridge.gd` and `subtick.gd` are gone (the sub-tick
engine is in the Uncapped FPS mod now). `items/le_ball_top.gd` ships in Mod API.

### C1. Mod API alone still starts (UNTESTED)
- [ ] Play with no mods on. The game reaches the title and a level, with no
      script errors in `godot.log` about `TASManager`, `PracticeMode`,
      `SFUncappedFps` or `SFSubTickEngine` (nothing names them any more).
- [ ] `sf_report.json` `planned_autoloads` has no `TASManager`,
      `PracticeMode` or `SFUncappedFps` with no mods on.
- [ ] Moving platforms, books and the once-a-second run save work at 60 FPS
      (they ask `ModAPI.tick_mult()`, 1 with no tick owner).

### C2. All of Frogorian's mods together (UNTESTED)
- [ ] All five on. Load order in the report:
      `modapi, level_editor, practice, tas, uncapped_fps`
      (by id now: the old `order` numbers are gone, SPEC 15.6). Each mod's own
      TEST_PLAN still passes with the others on.
- [ ] Pause menu: Customization, TAS, Level Editor, Mods.
- [ ] `sf_report.json` `warnings`: none about hooks a manifest doesn't list.

### C3. A mod made for the old Core (before Mod API) (UNTESTED, optional)
- [ ] Add a friends-test (v1) mod zip as a local mod. The game still starts;
      `warnings` says it "is made for the old Core (before Mod API) (sf_api 1)".

### C4. Jumpable cannonball (UNTESTED)
- [ ] In a level editor level, a cannon set to jumpable fires blue balls you
      can bounce on (Mod API now ships `items/le_ball_top.gd`).

Fails? Send `sf_report.json` and `%APPDATA%\SirFallenModdedNext\logs\godot.log`.
