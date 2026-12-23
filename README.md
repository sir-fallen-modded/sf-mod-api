# Sir Fallen Mod API

The part of Sir Fallen modding that every mod builds on. Always on and shipped inside the [mod manager](https://github.com/sir-fallen-modded/sf-mod-manager/blob/main/README.md).

## What it does

- **The SF API** (`ModAPI`, `res/sfmods/modapi/mod_api.gd`): events, input
  providers, the player tick owner, modes and assisted runs, pause-menu buttons,
  respawn handlers, settings rows, exclusive screens, leaderboard providers,
  claims and reserved actions. Mods use it instead of patching the same spots.
  Details: [sf-sdk/DESIGN.md](https://github.com/sir-fallen-modded/sf-sdk/blob/main/DESIGN.md) and [SPEC section 3](https://github.com/sir-fallen-modded/sf-sdk/blob/main/docs/SPEC.md#3-the-sf-api).
- **Shared game-script changes**, as links at the bottom of every chain
  (`res/sfmods/modapi/ext/`).
- **Bhop Fix, built in.** A quick tap of jump always gives a short jump, even
  when the press and release land in the same frame. This fixes a bug in the
  original game, so it is always on, with no toggle (the old `bhop_fix` mod is
  gone).
- **Paid-DLC guard.** On every scene change, Mod API puts the Phoenix DLC, its door
  and the gold armour back to what Steam says this account owns. No mod can
  unlock paid DLC.
- **Leaderboard routing.** Modded runs never reach the game's Steam boards.
  Mods with their own boards go through `ModAPI.register_board_provider`.
- **The pause menu's Mods pages** (each mod's `help`).
- **Old levels keep loading:** `.remap` files for game scripts that moved.

## Files

```
manifest.json                 Mod API's manifest (sf_api it provides, protected functions)
res/sfmods/modapi/mod_api.gd    the SF API
res/sfmods/modapi/ext/          links on game scripts
res/sfmods/modapi/hand/         hand-written links (steam.gd)
res/levels/level_base.gd      full replacements of two class_name scripts: GENERATED
res/levels/level.gd
res/items/le_ball_top.gd      the jumpable cannonball's top (level editor levels; Mod API's cannon_ball link loads it)
scan_allow.json               Frogorian's allow list for Mod API's own scan
```

## Build and test

From `../../sf-sdk` (see its README for setup):

```powershell
.\sfmod.ps1 modapi-update    # maintainers (needs the decompile): extension list, game updates
.\sfmod.ps1 check modapi
.\sfmod.ps1 build modapi       # dist\modapi-1.1.0.zip
```

Then, in `../../sf-mod-manager`: `npm run sync-sdk`. Mod API travels inside the
manager, so a Mod API change reaches players as a manager release.

Edit the files in `res/` directly. `game_version.txt` is the game version
they are built against; after a game update `modapi-update` merges the
update in ([sf-sdk docs/MAINTAINING.md](https://github.com/sir-fallen-modded/sf-sdk/blob/main/docs/MAINTAINING.md)).

Test in the game through the manager. Modded play uses your real save (see
"Testing in the game safely" in [sf-sdk/CONTRIBUTING.md](https://github.com/sir-fallen-modded/sf-sdk/blob/main/CONTRIBUTING.md)).

## Contributing and rules

[CONTRIBUTING.md](CONTRIBUTING.md). Changes to Mod API's safety parts (Steam
gate routing, paid-DLC guard) get the closest review. Mod rules:
[MOD_RULES.md](https://github.com/sir-fallen-modded/sf-mod-manager/blob/main/index/MOD_RULES.md).

## Licence

This project's own code is MIT. See [LICENSE](LICENSE).
