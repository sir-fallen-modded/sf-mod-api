# Mod API's link on res://menus/neverknow_splash.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/neverknow_splash.gd"

func start():
	await SaveAndLoad.load_settings()
	utils.set_volume()
	if await SaveAndLoad.load_data():
		utils.set_keybindings()


		stats.check_basketball_skin()


		stats.validate_name_color()

		# Mod API: no auto-connect while modded (multiplayer is off). Hand-merged 2026-12-06:
		# the game's 3.000.009 start() without its GlobalSteam.auto_online_connect() call.
		stats["save_data"]["stats"]["Power On Count"] += 1
		await SaveAndLoad.save_all()
		await check_achievements()

		check_dlc()

# Mod API: the demo's save (for the demo achievement) is read from the real save
# folder when the launch plays on the real save (ModAPI.game_save_dir()).
func load_data_from_file():
	var real: String = ModAPI.game_save_dir()
	if real == "":
		return super()
	var path: = real.path_join(str(GlobalSteam.logged_in_id)).path_join("save_data.dat")
	if not FileAccess.file_exists(path):
		return false
	var file = FileAccess.open(path, FileAccess.READ)
	var demo_data = file.get_var()
	file.close()
	return demo_data if demo_data else false
