# Notice: Sir Fallen's own code in Mod API

Mod API contains two kinds of code.

**Code written for this project.** Sir Fallen Mod API's own scripts (for example
`res/sfmods/modapi/mod_api.gd`, `mods_menu.gd`, `local_boards.gd`,
`tas_actions.gd`), and the changes this project made to the game's scripts.
That code is under the MIT licence in [LICENSE](LICENSE).

**Code from Sir Fallen itself.** Some scripts are copies, or edited copies,
of Sir Fallen's own scripts, because Mod API has to change how the game works:

- `res/levels/` (full replacements of the game's `level.gd` and `level_base.gd`)
- `res/sfmods/modapi/ext/` (Mod API's links on the game's scripts; the bodies of the
  functions they override are the game's, with this project's changes)
- `res/sfmods/modapi/hand/` (Mod API's link on the game's Steam script)

The game's code in those files is the work of Sir Fallen's developer and
belongs to them. It is published here with the developer's permission, so
that the mod works. **It is not relicensed under MIT**, and the MIT licence
gives no rights to it. Using it outside Sir Fallen modding needs the
developer's own permission.

This repository gives no rights to Sir Fallen's art, sounds, music, levels or
any other part of the game. Mods only run on a copy of the game you own.
