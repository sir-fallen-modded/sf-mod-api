# Mod API's link on res://singletons/stats.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://singletons/stats.gd"

# CUSTOM BUILD: toggled with Alt by PracticeMode. Gates the checkpoint-cycling
# hotkeys and the [DEV MODE] overlay. Deliberately not persisted to the save.
var dev_mode = false

# CUSTOM BUILD: transient player states must never survive a save/load round trip.
#
# "open_state" and "pause_state" are both one-shot states that only something
# external can exit -- open_state waits on the "get_up" animation's method track
# at t=4.2 to call change_to_move_state(), and that track only fires because
# set_up_current_run() also set player.opening_state = true on the same frame.
# opening_state is NOT persisted, so a save restored straight into "open_state"
# leaves player.open_state() as a permanent no-op: no animation, no exit, no
# input. That is a hard softlock, and because the level autosaves once a second
# it rewrites itself every second and survives every relaunch.
#
# It latches if the game is closed during the ~4.3s intro, which is easy to hit
# on this build: a fresh save here has every unlock flag true but
# opening_complete false, so the intro plays for a player who has no reason to
# sit through it.
#
# Applied on both write and read: write so it can't be stored again, read so an
# already-poisoned save heals itself on the next launch.
func safe_player_state(st) -> String:
	var s: = str(st)
	if s == "" or s == "open_state" or s == "pause_state":
		return "move_state"
	return s

func save_level_run(level) -> void :
	var key: = level_run_key(level)
	if key == "":
		return



	if RaceManager.in_race():
		return
	var p = level.get("player")
	if p == null or not is_instance_valid(p):
		return

	remember_level(level)

	var st: = safe_player_state(p.state)
	save_data["level_runs"][key] = {
		"run_start": bool(level.get("run_start")), 
		"time": float(GlobalTimer.time), 
		"position": p.global_position, 
		"velocity": p.velocity, 
		"state": st, 
		"double_jump": bool(p.double_jump), 
		"in_space": bool(p.in_space), 
		"spike_count": int(p.spike_count), 
		"spawn_point": level.get("spawn_point"), 
		"active_checkpoint": level.get("active_checkpoint"), 

		"meta_data": _collect_level_meta(level), 
	}

func restore_level_run(level) -> bool:





	remember_level(level)
	var key: = level_run_key(level)
	if key == "":
		return false

	# CUSTOM BUILD: TAS must always start from the level's authored spawn.
	#
	# Stats.reset_run() (which TASManager calls before reloading) only clears
	# current_run_data -- the main tower's state. Challenge levels restore
	# through here instead, so Shift+O reset the frame counter to 0 but dropped
	# the player back at their saved mid-level position, which is both wrong and
	# non-deterministic for a movie.
	#
	# Returning false leaves the player wherever the scene file placed them,
	# which is exactly the fresh-load state a movie is recorded against. The
	# saved entry is left untouched rather than erased, so the real run is still
	# there when TAS is switched off (LevelBase also stops writing it while TAS
	# is enabled).
	if ModAPI.input_active():
		return false

	var d = save_data.get("level_runs", {}).get(key, null)
	if d == null or not (d is Dictionary):
		return false
	var p = level.get("player")
	if p == null or not is_instance_valid(p):
		return false
	p.global_position = d.get("position", p.global_position)
	p.velocity = d.get("velocity", Vector2.ZERO)
	p.state = safe_player_state(d.get("state", "move_state"))
	p.double_jump = bool(d.get("double_jump", true))
	p.spike_count = int(d.get("spike_count", 0))
	if bool(d.get("in_space", false)) and p.has_method("apply_space"):
		p.apply_space(true)

	var sp = d.get("spawn_point")
	if sp is Vector2:
		level.set("spawn_point", sp)


	level.set("active_checkpoint", d.get("active_checkpoint", null))

	if bool(d.get("run_start", false)):
		GlobalTimer.time = float(d.get("time", 0.0))
		GlobalTimer.timer_on = true
		level.set("run_start", true)
		var sz = level.get_node_or_null("start_zone")
		if sz != null and "started" in sz:
			sz.started = true

	_apply_level_meta(level, d.get("meta_data", {}))
	return true

# Mod API: the custom armour picture is the player's, in the real save folder
# (ModAPI.game_save_dir()) when the launch plays on the real save.
func check_custom_texture():
	var real: String = ModAPI.game_save_dir()
	if real == "":
		return super()
	save_data["armors"]["custom"] = false
	var folder: = real.path_join("custom_player_texture")
	var path: = folder.path_join("custom_player_texture.png")
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
		return false
	if not FileAccess.file_exists(path):
		return false
	var custom_image = Image.load_from_file(path)
	var custom_texture = ImageTexture.create_from_image(custom_image)
	var custom_armor = preload("res://cosmetic_resources/armor/custom_armor.tres")
	custom_armor.armor_texture = custom_texture
	save_data["armors"]["custom"] = true
	return true
