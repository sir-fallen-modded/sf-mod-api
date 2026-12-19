# Mod API's FULL REPLACEMENT of res://levels/level_base.gd: the whole game script, with
# Mod API's changes. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk). Its .remap points that path at this file, at the same path. After a
# game update, `modapi-update` merges the game's changes in (functions it added or
# removed too).
#
# Replaced rather than extended because this script has a class_name: in the
# game's Godot build, taking over a class_name script's path breaks every script
# compiled later that inherits from it (mod-poc lab, 2026-12-06).

extends Node2D

class_name LevelBase

var stats = Stats

var steam = GlobalSteam

var sounds = Sounds

var global_timer = GlobalTimer

var rng = RandomNumberGenerator.new()

@export var level_id = "challenge_1"

@export var level_name = "Challenge Name"

@export var spawn_point = Vector2(0, 0)

@export var main_music = "challenge"

@export var player_blind = false

@export var space_gravity = false

@export var music_fade_db: = -10

@export var save_group: = "challenge_data"

@export var blind_hide_nodes: Array = ["TileMap", "background", "spikes"]

@export var player_path: NodePath

var player: CharacterBody2D

@onready var camera_2d = $Camera2D

@onready var camera_limits = $camera_limits

@onready var ui = $ui

@onready var level_label = get_node_or_null("ui/level_label")

@onready var pause_menu = $ui / pause_menu

var end_scene = "res://menus/challenge_finish_menu.tscn"

var pausable = true

var run_start = false

var level_id_board

var mode_string = ""

var _run_save_count: = 0

var _race_finished: = false

var _blind_orig: = {}

var _blind_orig_captured: = false

var _default_spawn: Vector2

var active_checkpoint = null

func _resolve_player() -> CharacterBody2D:


	if player_path != NodePath("") and has_node(player_path):
		return get_node(player_path)
	if has_node("player_and_start/player"):
		return get_node("player_and_start/player")
	if has_node("player_fools_2025"):
		return get_node("player_fools_2025")
	return get_node("player")

var in_minigame: = false

func set_minigame_active(on: bool) -> void :
	in_minigame = on

func _input(event):
	if in_minigame:
		return
	# CUSTOM BUILD: the editor owns Esc during quick Play.
	if le_embedded:
		return


	# TAS: swallow real input during playback so ESC can't open the pause menu
	# mid-movie (which would desync the frame count).
	if ModAPI.keyboard_locked():
		return


	if event.is_action_pressed("pause") and RaceManager.is_menu_open():
		RaceManager.leave_race_menu()
		return




	if event.is_action_pressed("pause") and !player.interacting and RaceManager.in_race_here():
		pause_menu.pause_overlay()
	elif event.is_action_pressed("pause") and !player.interacting:
		if pausable:
			pause_menu.pause()
		pausable = !pausable
	if event is InputEventMouseMotion:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _ready():



	var _si: int = stats.save_data["nav_stack"].find(scene_file_path)
	if _si != -1:
		stats.save_data["nav_stack"].resize(_si)
	player = _resolve_player()
	_default_spawn = spawn_point
	# CUSTOM BUILD: a background picture chosen in the level editor is saved as
	# compressed picture data (meta "le_bg_img"); turn it back into a texture.
	var _le_bg = get_node_or_null("background")
	if _le_bg is TextureRect and _le_bg.texture == null and _le_bg.has_meta("le_bg_img"):
		load("res://level_editor/le_thumbs.gd").restore_background(_le_bg)
	# CUSTOM BUILD: editor levels: repair links between objects of one kind
	# (see Thumbs.drop_cross_links), and register the level's own mp3, if any
	# (an mp3 that is missing falls back to the default track).
	if le_embedded or _le_custom_path():
		var _le_th = load("res://level_editor/le_thumbs.gd")
		_le_th.drop_cross_links(self)
		# CUSTOM BUILD (0.3): the level's own art (le_art.gd); a level played
		# for real (not quick Play) adds its art to your library
		var _le_art = load("res://level_editor/le_art.gd")
		_le_art.restore(self)
		if not le_embedded:
			_le_art.collect(self)
		# how fast the camera follows the knight (Settings; the game's is 5,
		# 0 locks it to the knight)
		if has_meta("le_cam_speed") and camera_2d is Camera2D:
			var _le_cs := float(get_meta("le_cam_speed"))
			camera_2d.position_smoothing_speed = _le_cs if _le_cs > 0.0 else 1000.0

		# the level's double jump switch (see player.le_no_double_jump)
		if player != null and is_instance_valid(player) and "le_no_double_jump" in player:
			player.le_no_double_jump = bool(get_meta("le_no_double_jump", false))
			if player.le_no_double_jump:
				player.double_jump = false
		_le_th.register_music(self)
		if str(main_music).begins_with("le_mp3_") and not sounds.music.has(main_music):
			main_music = "challenge"

	# CUSTOM BUILD: editor levels are started from the editor or its level
	# select, not through a teleporter, so nothing else records which level
	# this is; the finish screen's Restart (and its Back to Editor / Public
	# levels button) go by it.
	if _le_custom_path():
		stats.current_challenge_level = scene_file_path
	# CUSTOM BUILD: levels saved by the level editor use ids like "custom_foo"
	# that no save file has an entry for. update_stats()/update_score() index
	# save_data[save_group][level_id] directly and would error on finish, so
	# create the entry on first load (same shape as every other challenge).
	var _grp = stats.save_data.get(save_group, null)
	if _grp is Dictionary and not _grp.has(level_id):
		_grp[level_id] = stats.new_challenge_data.duplicate(true)
	# CUSTOM BUILD: editor levels have no scene connection for the player's
	# lever signal (the blank template has no lever). Hook it up here, only for
	# levels the editor saved, so game levels behave exactly as before.
	if (le_embedded or _le_custom_path()) and player.has_signal("lever") and not player.is_connected("lever", _on_player_lever):
		player.connect("lever", _on_player_lever)
	var _blind_obscure = player.get_node_or_null("blind_obscure")
	if _blind_obscure:
		_blind_obscure.visible = player_blind
	# CUSTOM BUILD (0.3): editor levels: camera rooms, darkness and room music
	# (level_editor/le_runtime.gd)
	if le_embedded or _le_custom_path():
		var _le_rt = load("res://level_editor/le_runtime.gd").new()
		_le_rt.setup(self)
		add_child(_le_rt)
		_le_rt.reapply()
	# CUSTOM BUILD: quick Play in the level editor runs without the level music.
	if not le_embedded:
		_load_music()
	set_up_label()
	set_up_mode()
	set_up_steam()

	GhostRecorder.refresh_online_ghosts(level_id_board)
	set_up_timer()



	# CUSTOM BUILD: quick Play always starts fresh and saves nothing.
	if not le_embedded:
		Stats.restore_level_run(self)
	_relight_active_checkpoint()
	set_up_run()
	set_camera_limits()
	set_up_space()
	get_tree().paused = false
	ui.enter_transition()
	if not le_embedded:
		SaveAndLoad.update_save_data()

	RaceManager.on_scene_ready()
	# Mod API: paid-DLC guard, then mods hear the level is ready (ModAPI.level_loaded).
	ModAPI.notify_level_loaded(self)

@warning_ignore("unused_parameter")
func _process(delta):
	fix_camera_smoothing()
	_le_check_fall()
	# CUSTOM BUILD: no run autosave and no Ctrl+R scene reload during quick Play.
	if le_embedded:
		return


	_run_save_count += 1
	# Mod API: counts drawn frames; once a second at any frame rate (60 normally; ModAPI.render_save_threshold).
	if _run_save_count >= ModAPI.render_save_threshold():
		_run_save_count = 0
		# CUSTOM BUILD: don't let a TAS overwrite the real run. Without this the
		# TAS player's position is written here once a second, so using TAS in a
		# level destroys whatever progress you had in it -- and it would also
		# fight the spawn reset in Stats.restore_level_run().
		if !RaceManager.is_racing_here() and ModAPI.run_save_allowed():
			stats.save_level_run(self)
			SaveAndLoad.update_save_data()
	# CUSTOM BUILD: Ctrl+R quick-reset stands down while the TAS or practice mode
	# owns the keyboard (they bind R and Ctrl for their own actions).
	if Utils.tas_or_practice_active():
		return
	if (Input.is_action_pressed("reset_level") and Input.is_action_pressed("reset_control")) || (Input.is_action_pressed("controller_reset_level") and Input.is_action_pressed("controller_reset_control")):

		prep_reset_time_keep()
		stats.clear_level_run(self)
		change_scene()

func _load_music():
	sounds.load_starting_music([main_music], 1, -80)
	sounds.fade_in_music(main_music, 1, music_fade_db)

func set_up_label():
	if level_label != null:
		level_label.text = level_name
	stats.current_challenge_level_name = level_name

func set_up_mode():


	mode_string = ""
	level_id_board = level_id
	if stats["save_data"]["hard_mode"]:
		mode_string += "_hard"
		$checkpoints.hide()
	else:
		mode_string += "_normal"
		$checkpoints.show()


	var blind: bool = stats["save_data"]["blind_mode"]
	if blind:
		mode_string += "_blind"





	if not _blind_orig_captured:
		_blind_orig_captured = true
		for _n in blind_hide_nodes:
			if has_node(_n): _blind_orig[_n] = get_node(_n).visible
	for _n in blind_hide_nodes:
		if has_node(_n): get_node(_n).visible = bool(_blind_orig.get(_n, true)) and not blind
	if stats["save_data"]["slopeless"]:
		mode_string += "_slopeless"
	level_id_board += mode_string

func set_up_steam():
	steam.level_id_board = level_id_board
	GlobalSteam.find_leaderboard(level_id_board)



	GhostRecorder.set_active_board(level_id_board)

func set_up_timer():


	if stats.keep_time_on_load:
		stats.keep_time_on_load = false
		global_timer.time = stats.kept_time
	else:
		global_timer.time = 0
	global_timer.timer_on = false

func _reunions_here() -> int:
	var cd = stats["save_data"].get(save_group, {}).get(level_id, null)
	if cd is Dictionary:
		return int(cd.get(mode_string + "_reunions", 0))
	return 0

func prep_reset_time_keep() -> void :
	stats.keep_time_on_load = (_reunions_here() == 0)
	# CUSTOM BUILD: the game keeps the clock running through Ctrl+R until you
	# have finished a level once. An editor level can choose to restart the
	# clock every time (Settings: root meta "le_reset_time").
	if _le_custom_path() and bool(get_meta("le_reset_time", false)):
		stats.keep_time_on_load = false
	stats.kept_time = global_timer.time

func set_up_run():
	ChaosManager.on_run_start()
	camera_2d.position_smoothing_enabled = false
	camera_2d.global_position = player.global_position

func set_camera_limits():
	camera_limits.hide()
	camera_2d.limit_left = camera_limits.global_position.x
	camera_2d.limit_right = camera_limits.global_position.x + camera_limits.size.x
	camera_2d.limit_top = camera_limits.global_position.y
	camera_2d.limit_bottom = camera_limits.global_position.y + camera_limits.size.y

func set_up_space():
	# CUSTOM BUILD: an editor level's default gravity may be one of its own
	if le_embedded or _le_custom_path():
		le_reset_gravity(player)
		return
	if space_gravity:
		player.apply_space(true)

func _on_start_zone_start_timer():
	run_start = true
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bark_twice", randf_range(0.9, 1.2), -25)
	start_timer()



	if not RaceManager.in_race_here():
		GhostRecorder.start_run(level_id_board, str(stats["save_data"].get("equiped_armor", "default")), str(stats["save_data"].get("equiped_aura", "default")), player)

func start_timer():
	global_timer.timer_on = true




	global_timer.start_crossed(player, get_node_or_null("start_zone"))

var fixed_camera_smoothing = false

func fix_camera_smoothing():
	if !fixed_camera_smoothing:
		fixed_camera_smoothing = true
		camera_2d.position_smoothing_enabled = true

func change_scene(new_scene = null):

	# CUSTOM BUILD: in-level teleport, see _teleport_within().
	if new_scene != null and str(new_scene).begins_with("pos:"):
		_teleport_within(str(new_scene))
		return
	# CUSTOM BUILD: see le_embedded. A restart or a teleporter to another level
	# is handed to the editor rather than changing the scene.
	if le_embedded:
		le_quick_exit.emit("restart" if new_scene == null else "leave")
		return



	if stats._skip_nav_push:
		stats._skip_nav_push = false
	elif new_scene != null and str(new_scene) != scene_file_path:
		var _ns: = str(new_scene)
		var _idx: int = stats.save_data["nav_stack"].find(_ns)
		if _idx != -1:


			stats.save_data["nav_stack"].resize(_idx)
		elif stats.save_data["nav_stack"].is_empty() or stats.save_data["nav_stack"].back() != scene_file_path:
			stats.save_data["nav_stack"].push_back(scene_file_path)
	ui.exit_transition()
	get_tree().paused = true
	await get_tree().create_timer(stats.transition_time).timeout
	# CUSTOM BUILD: a teleporter to the level editor's level select (the
	# default for new teleporters) leaves the game unpaused, as that screen
	# isn't a level that unpauses itself
	if str(new_scene) == "res://level_editor/level_select.tscn":
		get_tree().paused = false
	if new_scene:
		get_tree().call_deferred("change_scene_to_file", new_scene)

	else:
		get_tree().call_deferred("reload_current_scene")

func _on_player_campfire():
	if not stats["save_data"]["slopeless_unlocked"]:
		stats["save_data"]["slopeless_unlocked"] = true
		SaveAndLoad.update_save_data()
		ui.pop_up("Slopeless Mode Unlocked!")
	$ui / bonfire.show()
	$ui / bonfire.focus()

func _on_ui_reset_run():
	set_up_mode()
	set_up_steam()
	GhostRecorder.refresh_online_ghosts(level_id_board)
	var bo = player.get_node_or_null("blind_obscure")
	if bo != null:
		bo.visible = stats["save_data"]["blind_mode"]
	# CUSTOM BUILD (0.3): in editor levels the darkness is le_runtime's
	if has_node("le_runtime"):
		get_node("le_runtime").reapply()

	get_tree().call_group("campfire_display", "refresh_mode")


	_close_bonfire()
	reset_spawn_to_default()

func _close_bonfire() -> void :
	if has_node("ui/bonfire"):
		$ui / bonfire.hide()
	if is_instance_valid(player):
		player.interacting = false
		player.interacting_type = ""

func reset_spawn_to_default() -> void :
	spawn_point = _default_spawn
	active_checkpoint = null
	if has_node("checkpoints") or le_embedded or _le_custom_path():
		for point in _le_checkpoints():    # CUSTOM BUILD: was $checkpoints.get_children()
			if "active" in point:
				point.active = false
			if "animation_player" in point and point.animation_player != null:
				point.animation_player.play("RESET")
			if point.has_method("set_sparkle"):
				point.set_sparkle(true)

func _on_player_respawn():
	_le_fell = false
	ui.exit_transition()
	get_tree().paused = true
	await get_tree().create_timer(stats.transition_time).timeout
	player.velocity = Vector2.ZERO
	player.invincible = false
	player.sprite.modulate = Color.WHITE
	player.sprite.scale = Vector2.ONE
	# CUSTOM BUILD: in editor levels, gravity changers may have changed the
	# gravity; a respawn starts again from the level's own. A changer the
	# player respawns inside switches it again as soon as they are in it.
	if le_embedded or _le_custom_path():
		le_reset_gravity(player)
		# and death-only / timer jump orbs come back (see air_recovery.gd)

		get_tree().call_group("le_orb_reset", "le_restore")


	# CUSTOM BUILD: if a practice checkpoint is set, PracticeMode places the
	# player (and restores its saved speed) instead of the normal spawn point.
	# Mod API: a mod's respawn handler (ModAPI.register_respawn_handler) may place
	# the player instead; Practice does with its checkpoint.
	if not ModAPI.place_on_respawn(self, player, camera_2d):
		player.position = spawn_point
		camera_2d.position_smoothing_enabled = false
		camera_2d.position = spawn_point
	get_tree().paused = false
	# CUSTOM BUILD: respawning inside a gravity changer (say, a checkpoint in
	# one) gives that changer's gravity, not the level's own.
	if le_embedded or _le_custom_path():
		_le_regravity()
		# CUSTOM BUILD (0.3): the room and darkness where the knight is now
		var _le_rt = get_node_or_null("le_runtime")
		if _le_rt != null:
			_le_rt.on_respawn()
	await get_tree().create_timer(0.1).timeout
	ui.enter_transition()
	camera_2d.position_smoothing_enabled = true
	# Mod API: mods hear the player was placed (ModAPI.player_respawned).
	ModAPI.notify_player_respawned(self, player)

func _on_checkpoint_activate_checkpoint(respawn_position, checkpoint):
	if !stats["save_data"]["hard_mode"]:
		# CUSTOM BUILD: _le_checkpoints() instead of $checkpoints.get_children()
		for point in _le_checkpoints():
			if point == checkpoint:
				continue
			point.active = false
			if "animation_player" in point and point.animation_player != null:
				point.animation_player.play("RESET")
			if point.has_method("set_sparkle"):
				point.set_sparkle(true)
		checkpoint.active = true
		checkpoint.set_sparkle(false)
		spawn_point = respawn_position
		active_checkpoint = str(checkpoint.get_name())
		ChaosManager.on_checkpoint()

		if not le_embedded:
			stats.save_level_run(self)

func _relight_active_checkpoint() -> void :
	if active_checkpoint == null or not (has_node("checkpoints") or le_embedded or _le_custom_path()):
		return
	for point in _le_checkpoints():    # CUSTOM BUILD: was $checkpoints.get_children()
		if str(point.get_name()) != str(active_checkpoint):
			continue
		if "active" in point:
			point.active = true
		if point.has_method("set_sparkle"):
			point.set_sparkle(false)
		if "animation_player" in point and point.animation_player != null:
			var anim: = "animate"
			if point.get("halloween"): anim = "halloween"
			elif point.get("christmas"): anim = "christmas"
			point.animation_player.play(anim)
		return

func set_team_checkpoint(cp_name: String) -> bool:
	if cp_name == "" or stats["save_data"]["hard_mode"] or not has_node("checkpoints"):
		return false
	var cp = $checkpoints.get_node_or_null(str(cp_name))
	if cp == null:
		return false
	for point in $checkpoints.get_children():
		if "active" in point:
			point.active = false
		if "animation_player" in point and point.animation_player != null:
			point.animation_player.play("RESET")
		if point.has_method("set_sparkle"):
			point.set_sparkle(true)
	if "active" in cp:
		cp.active = true
	if cp.has_method("set_sparkle"):
		cp.set_sparkle(false)
	if "animation_player" in cp and cp.animation_player != null:
		var anim: = "animate"
		if cp.get("halloween"): anim = "halloween"
		elif cp.get("christmas"): anim = "christmas"
		cp.animation_player.play(anim)
	var moved: bool = spawn_point != cp.global_position
	spawn_point = cp.global_position
	active_checkpoint = str(cp.get_name())
	return moved

func _on_player_leaderboard():
	$ui / leaderboard.show()

func _on_player_close_interactables():
	$ui / leaderboard.hide()
	$ui / stats.hide()




	if has_node("ui/wardrobe"): $ui / wardrobe.hide()
	if has_node("ui/monument"): $ui / monument.hide()
	if has_node("ui/bonfire"): $ui / bonfire.hide()

@warning_ignore("unused_parameter")
func _on_challenge_finish_body_entered(body):
	# CUSTOM BUILD: quick Play just ends; no stats, score or finish menu.
	if le_embedded:
		global_timer.timer_on = false
		le_quick_exit.emit("finish")
		return


	if RaceManager.is_racing_here():
		_race_finish()
		return


	if RaceManager.finished_here():
		player.paused()
		return
	global_timer.timer_on = false


	global_timer.finish_crossed(body, get_node_or_null("challenge_finish"))


	stats.clear_level_run(self)
	check_demo()
	update_stats()
	@warning_ignore("unused_variable")
	var new_best = await update_score()
	player.paused()
	player.hide()
	get_tree().call_deferred("change_scene_to_file", end_scene)

func _race_finish():
	if _race_finished:
		return
	_race_finished = true
	global_timer.timer_on = false
	var run_time = global_timer.time


	update_stats()
	SaveAndLoad.update_save_data()
	_submit_race_score(run_time)
	RaceManager.report_finish(run_time)
	player.paused()

func prepare_race_timer():
	ChaosManager.on_run_start()
	_race_finished = false
	global_timer.time = 0
	global_timer.timer_on = false
	run_start = false
	if has_node("start_zone"):
		$start_zone.started = false

func resume_race_timer(elapsed):
	global_timer.time = elapsed
	global_timer.timer_on = true
	run_start = true
	if has_node("start_zone"):
		$start_zone.started = true

func _submit_race_score(run_time):
	if ChaosManager.chaos_locked:
		return



	if RaceManager.is_chained():
		return
	if run_time < 0.5:
		return



	var cd = stats["save_data"][save_group][level_id]
	var key = mode_string + "_time"
	if cd.has(key) and run_time < cd[key]:
		cd[key] = run_time
		SaveAndLoad.update_save_data()
	GlobalSteam.upload_leaderboard_score(run_time * 1000)

func update_stats():
	var cd = stats["save_data"][save_group][level_id]
	var key = mode_string + "_reunions"
	if cd.has(key):
		cd[key] += 1

func update_score():
	if ChaosManager.chaos_locked:
		GhostRecorder.discard()
		return false
	if run_start != true || GlobalTimer.time < 0.5:
		GhostRecorder.discard()
		return false
	else:
		var new_best = false
		var cd = stats["save_data"][save_group][level_id]
		var key = mode_string + "_time"
		if cd.has(key) and global_timer.time < cd[key]:
			cd[key] = global_timer.time
			new_best = true
		var modified_time = global_timer.time * 1000
		GlobalSteam.upload_leaderboard_score(modified_time)

		GhostRecorder.finish_run(new_best)
		SaveAndLoad.update_save_data()
		return new_best

func check_demo():
	if !stats["save_data"]["demo_complete"] and stats["current_challenge_level"] == "res://levels/sub_levels/legacy/challenge_19.tscn":
		stats["save_data"]["demo_complete"] = true
		GlobalSteam.setAchievement("ACH_DEMO")

func _on_toilet_unlock_toilet():
	stats["save_data"]["items"]["toilet"] = true
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
	ui.pop_up("Toilet Unlocked")
	SaveAndLoad.update_save_data()

func _on_pickups_popup(text):
	ui.pop_up(text)

func _on_player_lever():
	if _le_lever_pressed():
		return
	var tween = get_tree().create_tween()
	tween.tween_property($items / door, "global_position", Vector2($items / door.global_position.x, $items / door.global_position.y + 33), 2)
	$items / lever.unlocked = false
	$items / lever / Sprite2D.frame = 1
	player.interactable = null
	player.interacting = false
	player.interacting_type = ""
	player.interact_icon.hide()
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("stone_door", randf_range(0.9, 1.0), 0)

@warning_ignore("unused_parameter")
func _on_fireplace_unlock_body_entered(body):
	if !stats["save_data"]["items"]["fireplace"]:
		stats["save_data"]["items"]["fireplace"] = true
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
		ui.pop_up("Fireplace Unlocked")
		SaveAndLoad.update_save_data()

@warning_ignore("unused_parameter")
func _on_teleport_to_secret_level_body_entered(body):
	if !stats["save_data"]["items"]["spikes"]:
		stats["save_data"]["items"]["spikes"] = true
		SaveAndLoad.update_save_data()
	var rand = rng.randi_range(1, 18)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("hurt_%s" % [str(rand)], randf_range(0.9, 1), 0)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("chain_damage_1", randf_range(0.8, 1), 0)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("chain_damage_2", randf_range(0.9, 1.1), 0)
	sounds.play_sfx("tellyin")


	stats.clear_level_run(self)
	change_scene("res://levels/sub_levels/secret/challenge_12.tscn")

@warning_ignore("unused_parameter")
func _on_library_unlock_body_entered(body):
	if !stats["save_data"]["items"]["library"]:
		stats["save_data"]["items"]["library"] = true
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
		ui.pop_up("Library Unlocked")
		SaveAndLoad.update_save_data()

func _on_four_key_switch_door_open():
	var tween = get_tree().create_tween()
	tween.tween_property($items / door, "global_position", Vector2($items / door.global_position.x, $items / door.global_position.y + 33), 2)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("stone_door", randf_range(0.9, 1.0), 0)

func _on_key_body_entered(body):
	var tween = get_tree().create_tween()
	tween.tween_property($items / door, "global_position", Vector2($items / door.global_position.x, $items / door.global_position.y + 33), 2)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("stone_door", randf_range(0.9, 1.0), 0)

	if $items / key.has_method("collect"):
		$items / key.collect()
	else:
		$items / key.queue_free()

# --- added by the level editor fork / Mod API ---

# CUSTOM BUILD: quick Play in the level editor runs a level as a child of the
# editor scene instead of as the current scene. The editor sets le_embedded
# before adding it. An embedded level must never change or reload the scene
# tree's current scene (that would throw the editor away), opens no pause menu,
# and writes nothing to the save. It reports finish / restart / leaving through
# le_quick_exit instead. Nothing sets this outside the editor.
var le_embedded: = false

signal le_quick_exit(reason)

# CUSTOM BUILD: in editor levels, falling out of the bottom of the camera area
# kills the knight (a game level has its own floor or death pits). Once per
# fall: _on_player_respawn lets it happen again.
var _le_fell := false

# CUSTOM BUILD: the level's default gravity, [gravity, wall slide speed]:
# Normal, Low (space_gravity), or one of its own named gravities (root metas
# "le_default_gravity" = the name, "le_gravities" = name -> [gravity, wall
# slide], set in the level editor's Settings).
func le_default_values() -> Array:
	var nm := str(get_meta("le_default_gravity", ""))
	var all = get_meta("le_gravities", {})
	if nm != "" and all is Dictionary and all.has(nm) and all[nm] is Array and all[nm].size() >= 2:
		return [float(all[nm][0]), float(all[nm][1])]
	return [150.0, 75.0] if space_gravity else [300.0, 150.0]

func le_reset_gravity(p) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.apply_space(space_gravity)
	if str(get_meta("le_default_gravity", "")) != "":
		var v := le_default_values()
		p.gravity = v[0]
		p.wall_slide_speed = v[1]

# CUSTOM BUILD: a teleporter whose location is "pos:x,y" moves the player to
# that spot in the same level instead of loading a scene. The level editor
# writes these ("A spot in this level"). Modelled on _on_player_respawn().
func _teleport_within(spec: String) -> void:
	var parts: = spec.substr(4).split(",")
	if parts.size() < 2:
		return
	var dest: = Vector2(float(parts[0]), float(parts[1]))
	# open_teleporter() stored the "pos:" string here; retry / return need a scene.
	if scene_file_path != "":
		stats.current_challenge_level = scene_file_path
	ui.exit_transition()
	get_tree().paused = true
	await get_tree().create_timer(stats.transition_time).timeout
	player.velocity = Vector2.ZERO
	player.global_position = dest
	player.interacting = false
	player.interacting_type = ""
	# CUSTOM BUILD: arrive with the gravity of where you land: inside a gravity
	# changer, its gravity; anywhere else, the level's own (as on a respawn).
	if le_embedded or _le_custom_path():
		le_reset_gravity(player)
		_le_regravity()
	camera_2d.position_smoothing_enabled = false
	camera_2d.global_position = dest
	get_tree().paused = false
	await get_tree().create_timer(0.1).timeout
	ui.enter_transition()
	camera_2d.position_smoothing_enabled = true

# CUSTOM BUILD: a level made with the level editor: one of yours
# (user://le_levels/) or a public level played from the Browse tab, which is
# kept in a cache (user://le_cache/).
func _le_custom_path() -> bool:
	return scene_file_path.begins_with("user://le_levels/") or scene_file_path.begins_with("user://le_cache/")

func _le_check_fall() -> void:
	if _le_fell or not (le_embedded or _le_custom_path()):
		return
	if not is_instance_valid(player) or not is_instance_valid(camera_limits):
		return
	# CUSTOM BUILD (0.3): with camera rooms, the bottom of the knight's room,
	# unless there is a room further down (le_runtime.gd fell_out)
	var _le_rt = get_node_or_null("le_runtime")
	if _le_rt != null:
		if _le_rt.fell_out() and player.state != "pause_state":
			_le_fell = true
			player.check_death()
		return
	var bottom: float = camera_limits.global_position.y + camera_limits.size.y
	if player.global_position.y > bottom + 24.0 and player.state != "pause_state":
		_le_fell = true
		player.check_death()

# CUSTOM BUILD: see _on_player_respawn. Overlaps are only known after the
# physics step that follows the knight being moved, hence the waits.
func _le_regravity() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(player):
		return
	for z in get_tree().get_nodes_in_group("le_gravity_zone"):
		if is_instance_valid(z) and z.has_method("apply_to") and z.overlaps_body(player):
			z.apply_to(player)

# CUSTOM BUILD: every checkpoint of the level. In editor levels a checkpoint
# can end up outside the "checkpoints" folder (placed copies, pasted presets);
# one left lit there could never be taken again, since a lit checkpoint ignores
# the knight. Things in the folder that aren't checkpoints are skipped.
func _le_checkpoints() -> Array:
	var out := []
	if le_embedded or _le_custom_path():
		for a in find_children("*", "Area2D", true, false):
			if a.has_signal("activate_checkpoint") and "active" in a:
				out.append(a)
	elif has_node("checkpoints"):
		out = $checkpoints.get_children()
	return out

# CUSTOM BUILD: levers placed with the level editor.
#
# The editor stores, on the lever itself, which objects it works (meta
# "le_doors": paths from the level root) and whether it can be pressed again
# (meta "le_toggle", default true). A stock lever has neither, so in the game's
# own levels this returns false and the original code below runs unchanged.
# In a level from user://le_levels/ an unlinked lever simply does nothing,
# instead of running the original code that expects $items/door.
func _le_lever_pressed() -> bool:
	var lv = player.interactable
	var custom: bool = le_embedded or _le_custom_path()
	if lv == null or not is_instance_valid(lv):
		return custom
	if not lv.has_meta("le_doors"):
		if custom:
			player.interacting = false
			player.interacting_type = ""
		return custom
	var on: bool = not bool(lv.get_meta("le_on", false))
	lv.set_meta("le_on", on)
	for p in lv.get_meta("le_doors"):
		var d = get_node_or_null(NodePath(str(p)))
		if d != null:
			_le_set_door(d, on)
	var spr = lv.get_node_or_null("Sprite2D")
	if spr != null:
		spr.frame = 1 if on else 0
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	player.interacting = false
	player.interacting_type = ""
	if not bool(lv.get_meta("le_toggle", true)):
		# one press only, like a stock lever
		lv.unlocked = false
		player.interactable = null
		player.interact_icon.hide()
	return true

# Doors with open_door()/close_door() (items/door.tscn) use them. Anything else
# slides down 33 px to open and back up to close, like the stock lever's door.
func _le_set_door(d: Node, open: bool) -> void:
	if d.has_method("open_door") and d.has_method("close_door"):
		if open:
			d.open_door()
		else:
			d.close_door()
			if "door_opened" in d:
				d.door_opened = false
		return
	var shut = d.get_node_or_null("closed_collision")
	var pic = d.get_node_or_null("Sprite2D")
	if shut is CollisionShape2D and pic is Sprite2D:
		# lava door, crypt door: same two-frame picture, no methods of their own
		shut.set_deferred("disabled", open)
		pic.frame = 1 if open else 0
		return
	if not (d is Node2D):
		return
	if not d.has_meta("le_home"):
		d.set_meta("le_home", d.position)
	var home: Vector2 = d.get_meta("le_home")
	var tween = get_tree().create_tween()
	tween.tween_property(d, "position", home + (Vector2(0, 33) if open else Vector2.ZERO), 1.0)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("stone_door", randf_range(0.9, 1.0), 0)
