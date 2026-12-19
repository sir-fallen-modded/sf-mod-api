# Mod API's link on res://save_and_load/save_and_load.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://save_and_load/save_and_load.gd"



# Mod API: user:// is the mods' data folder (SirFallenMods). The game's own save
# and settings are the player's real ones in %APPDATA%\SirFallen when the launch
# plays on the real save (ModAPI.game_save_dir(); "" for an agent's test launch,
# which keeps them in user://).
func _ready():
	super()
	var real: String = ModAPI.game_save_dir()
	if real == "":
		return
	var id: = str(GlobalSteam.logged_in_id)
	var extra: = real.path_join(id).path_join("additional_resources")
	DirAccess.make_dir_recursive_absolute(extra)
	SAVE_SETTINGS_PATH = real.path_join("settings.cfg")
	SAVE_DATA_PATH = real.path_join(id).path_join("dev_game_save_data.dat" if dev_mode == true else "game_save_data.dat")
	BACKUP_SAVE_DATA_PATH = extra.path_join("dev_" if dev_mode == true else "save_")

# Mod API: no progress is saved while it doesn't count (an assisted run such as TAS
# or practice, or a Level Editor level: ModAPI.progress_counts); ModAPI reads the
# progress back from the save file when the level is left.
func update_save_data():
	if not ModAPI.progress_saves_allowed():
		return
	await super()

# Mod API: Level Editor levels' entries ("custom_..." ids) never go into the save,
# and a save that has lost finished levels is never written. A finished level's
# count only ever goes up in the game, so fewer than the file on disk means the
# progress in memory was lost (2026-12-15: a bug wrote a new game over a real
# save); the file and its backups are kept instead. (Deleting your save from the
# game's settings is therefore refused while modded: do that without mods.)
func save_data_to_file(save_data):
	var out = _sf_without_custom(save_data)
	if _sf_lost_progress(out):
		return
	super(out)

func save_data_to_backup(save_data):
	var out = _sf_without_custom(save_data)
	if _sf_lost_progress(out):
		return
	super(out)

func _sf_lost_progress(save_data) -> bool:
	if not (save_data is Dictionary) or not FileAccess.file_exists(SAVE_DATA_PATH):
		return false
	var f = FileAccess.open(SAVE_DATA_PATH, FileAccess.READ)
	if f == null:
		return false
	var on_disk = f.get_var()
	f.close()
	if not (on_disk is Dictionary):
		return false
	var kept: = _sf_finished(on_disk)
	var now: = _sf_finished(save_data)
	if now >= kept:
		return false
	push_error("[Mod API] not saving: %d finished levels in memory, %d in %s" % [now, kept, SAVE_DATA_PATH])
	ModAPI.note_save_refused(kept, now)
	return true

# How many times levels and challenges were finished ("..._reunions"), as the
# game's own stats.levels_completed() counts them.
func _sf_finished(save_data: Dictionary) -> int:
	var total: = 0
	for group in ["level_data", "challenge_data"]:
		var g = save_data.get(group)
		if not (g is Dictionary):
			continue
		for lid in g:
			if str(lid).begins_with("custom_") or not (g[lid] is Dictionary):
				continue
			for key in g[lid]:
				if str(key).ends_with("_reunions"):
					total += int(g[lid][key])
	return total

func _sf_without_custom(save_data):
	if not (save_data is Dictionary):
		return save_data
	var out: Dictionary = save_data.duplicate(false)
	# the save's parts keyed by level (stats.levels_completed() counts the first two;
	# level_runs holds where you were in a level)
	for group in ["challenge_data", "level_data", "level_runs"]:
		if out.get(group) is Dictionary:
			var g: Dictionary = out[group].duplicate(false)
			for k in g.keys():
				if str(k).begins_with("custom_"):
					g.erase(k)
			out[group] = g
	return out
