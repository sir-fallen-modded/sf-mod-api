# Mod API's FULL REPLACEMENT of res://levels/level.gd: the whole game script, with
# Mod API's changes. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk). Its .remap points that path at this file, at the same path. After a
# game update, `modapi-update` merges the game's changes in (functions it added or
# removed too).
#
# Replaced rather than extended because this script has a class_name: in the
# game's Godot build, taking over a class_name script's path breaks every script
# compiled later that inherits from it (mod-poc lab, 2026-12-06).

extends LevelBase

class_name Level

@export var color = Color("#f5ad67")

@export var slow_beat = "music_original"

@export var slow_lead = "music_original"

@export var fast_beat = "music_original"

@export var fast_lead = "music_original"

@export var space_music = "music_original"

@export var credits_music = "music_original"

@export var dlc_main = "dlc_main_music"

@export var dlc_dark = "dlc_dark"

@export var dlc_sand = "dlc_sand"

@export var dlc_lava = "dlc_lava"

@export var dlc_b = "dlc_bell_bronze"

@export var dlc_s = "dlc_bell_silver"

@export var dlc_g = "dlc_bell_gold"

@export var dlc_credits_music = "dlc_credits"

@export var dlc_id = "level_2"

var record_time

var credits_rolling = false

var dlc_id_board

var flag_array = []

var music_section = 0

var lodge_music_active = false

var upper_bell_active = false

var lower_bell_active = false

var hidden_bell_active = false

var dlc_door_open = false

var hidden_bells_rung = 0

@onready var tile_map = $TileMap

@onready var spikes_1 = $castle_1 / spikes

@onready var spikes_2 = $castle_2 / spikes

@onready var lava = $castle_2 / lava

@onready var exploding_blocks = $castle_2 / exploding_blocks

@onready var second_camera_limits = $second_camera_limits

@onready var bonus_camera_limits = $bonus_camera_limits

@onready var cameras = {
	"camera_main": $camera_limits, 
	"camera_second": $second_camera_limits, 
	"camera_bonus": $bonus_camera_limits, 
}

@onready var credits = $credits

@onready var dlc_credits = $dlc_credits

@onready var finish = $finish

@onready var dog_house = $castle_1 / items / dog_house

@onready var upper_bell = $castle_2 / items / upper_bell

@onready var lower_bell = $castle_2 / items / lower_bell

@onready var hidden_bell = $castle_2 / items / hidden_bell

@onready var lever_upper_bell = $castle_2 / items / lever_upper_bell

@onready var lever_lower_bell = $castle_2 / items / lever_lower_bell

@onready var lever_hidden_bell = $castle_2 / items / lever_hidden_bell

@onready var lava_door = $castle_2 / items / lava_door

@onready var dlc_door_lever = $castle_2 / items / dlc_door_section / dlc_door_lever

@onready var dlc_door = $castle_2 / items / dlc_door_section / dlc_door

@onready var training_dlc_entrance = $castle_2 / items / dlc_entrances / training_dlc_entrance

@onready var lower_dlc_entrance = $castle_2 / items / dlc_entrances / lower_dlc_entrance

@onready var upper_dlc_entrance = $castle_2 / items / dlc_entrances / upper_dlc_entrance

@onready var hidden_bell_door = $castle_2 / items / dlc_entrances / hidden_bell_door

var reset_unlocked = true

var resetting = false

func _input(event):
	if in_minigame:
		return


	# TAS: swallow real input during playback so ESC can't open the pause menu
	# mid-movie (which would desync the frame count).
	if ModAPI.keyboard_locked():
		return


	if event.is_action_pressed("pause") and RaceManager.is_menu_open():
		RaceManager.leave_race_menu()
		return
	if event.is_action_pressed("pause") and !player.interacting:
		if credits_rolling:
			get_tree().call_deferred("change_scene_to_file", end_scene)
		elif RaceManager.in_race_here():

			pause_menu.pause_overlay()
		else:
			if pausable:
				pause_menu.pause()
			pausable = !pausable
	if event is InputEventMouseMotion:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if event.is_action_pressed("cheat_key_1") and Utils.dev_mode():
		player.global_position = $dev_spawn_point.global_position

func _on_un_pause():
	pausable = true

func _ready():


	if scene_file_path == "res://levels/level_1.tscn":
		stats.save_data["nav_stack"].clear()
	player = _resolve_player()
	level_id = "level_1"
	spawn_point = Vector2(232, 1792)
	_default_spawn = spawn_point
	save_group = "level_data"
	end_scene = "res://menus/level_finish.tscn"
	set_up_daily_drop_sign()



	hidden_bells_rung = GlobalSteam.steam_get_global_stat_int("stat_hidden_bell")
	randomize()
	stats.changed_sprite.connect(_on_changed_sprites)
	set_up_mode()
	set_up_timer()
	set_up_current_run()
	set_up_steam()


	GhostRecorder.refresh_online_ghosts(level_id_board)
	set_up_bells()
	# Mod API: paid DLC back to what this account owns before the door is set up (SPEC 3.7).
	ModAPI.guard_paid_dlc()
	set_up_dlc_door()
	set_camera_limits()
	set_up_starting_music()
	apply_music()
	player.tile_map = tile_map
	stats.ground_color = color
	check_modes()
	get_tree().paused = false
	ui.enter_transition()
	SaveAndLoad.update_save_data()

	RaceManager.on_scene_ready()
	# Mod API: mods hear the level is ready (ModAPI.level_loaded).
	ModAPI.notify_level_loaded(self)

var count = 0

var _restoring: = false

@warning_ignore("unused_parameter")
func _physics_process(delta):
	count += 1
	# Mod API: once a second at any tick rate (60 ticks normally; ModAPI.tick_mult).
	if count >= 60 * ModAPI.tick_mult():
		count = 0
		save_current_run()

@warning_ignore("unused_parameter")
func _process(delta):
	update_daily_drop_sign()
	fix_camera_smoothing()
	# CUSTOM BUILD: Ctrl+R quick-reset stands down while the TAS or practice mode
	# owns the keyboard (they bind R and Ctrl for their own actions).
	if Utils.tas_or_practice_active():
		return
	if (Input.is_action_pressed("reset_level") and Input.is_action_pressed("reset_control") and Utils.quick_reset) || (Input.is_action_pressed("controller_reset_level") and Input.is_action_pressed("controller_reset_control") and Utils.quick_reset):


		if !credits_rolling:
			prep_reset_time_keep()
			reset_run()

@onready var daily_drop_timer: Timer = $castle_1 / teleporters / daily_drop / sign / daily_drop_timer

var daily_drop_timer_stop = false

func set_up_daily_drop_sign():
	var steam_time = Steam.getServerRealTime()
	var date_dict = Time.get_datetime_dict_from_unix_time(steam_time)

	var seconds_left = 59 - date_dict["second"]
	var minutes_left = 59 - date_dict["minute"]
	var hours_left = 23 - date_dict["hour"]
	var timer_time = seconds_left + (minutes_left * 60) + ((hours_left * 60) * 60)
	daily_drop_timer.set_wait_time(timer_time)
	daily_drop_timer.start()

func update_daily_drop_sign():
	if daily_drop_timer_stop:
		return
	var time_left = daily_drop_timer.time_left
	var secs = fmod(time_left, 60)
	var mins = fmod(time_left, 60 * 60) / 60
	var hours = fmod(fmod(time_left, 3600 * 60) / 3600, 24)
	var time_left_string = ""







	time_left_string = "%02d:%02d:%02d" % [hours, mins, secs]
	$castle_1 / teleporters / daily_drop / sign / daily_drop_sign.text = "Daily\nDetour\n%s" % [
		time_left_string
	]

func _on_daily_drop_timer_timeout():
	daily_drop_timer_stop = true
	$castle_1 / teleporters / daily_drop / sign / daily_drop_sign.text = "Daily\nDetour\nNEW!!!"

func _on_changed_sprites():
	ui.check_crt_filter()
	player.set_texture()
	finish.set_texture()

func reset_run():
	ui.exit_transition()
	stats.reset_run()
	SaveAndLoad.update_save_data()
	get_tree().paused = true
	await get_tree().create_timer(stats.transition_time).timeout
	get_tree().reload_current_scene()

func set_up_mode():

	mode_string = ""
	stats.current_challenge_level_name = ""
	level_id_board = level_id
	dlc_id_board = dlc_id
	if stats["save_data"]["hard_mode"]:
		mode_string += "_hard"
		$checkpoints.hide()
	else:
		mode_string += "_normal"
		$checkpoints.show()
	if stats["save_data"]["blind_mode"]:
		mode_string += "_blind"
		tile_map.hide()
		spikes_1.hide()
		spikes_2.hide()
		$background.hide()
		lava.hide()

	else:
		tile_map.show()
		spikes_1.show()
		spikes_2.show()
		$background.show()
		lava.show()

	if stats["save_data"]["slopeless"]:
		mode_string += "_slopeless"
	level_id_board += mode_string
	dlc_id_board += mode_string

func set_up_steam():
	steam.main_level_id = level_id_board
	steam.dlc_level_id = dlc_id_board
	if music_section <= 6:
		steam.level_id_board = level_id_board
		GlobalSteam.find_leaderboard(level_id_board)
	else:
		steam.level_id_board = dlc_id_board
		GlobalSteam.find_leaderboard(dlc_id_board)

func set_up_current_run():
	if !stats["save_data"]["opening_complete"]:
		player.global_position = Vector2(680, 1792)
		player.state = "open_state"
		player.opening_state = true
		player.spike_count = stats["save_data"]["current_run_data"]["spike_count"]
		stats["save_data"]["opening_complete"] = true
		return
	run_start = stats["save_data"]["current_run_data"]["run_start"]
	if run_start:
		global_timer.time = stats["save_data"]["current_run_data"]["time"]
		global_timer.timer_on = true
		$start_zone.started = true
	player.global_position = stats["save_data"]["current_run_data"]["player_position"]
	if player.global_position.y > 1792 and player.global_position.x < 592 and player.global_position.x > 560:
		player.global_position = Vector2(528, 1792)
	music_section = stats["save_data"]["current_run_data"]["music_section"]
	lodge_music_active = stats["save_data"]["current_run_data"].get("lodge_music_active", false)
	player.double_jump = stats["save_data"]["current_run_data"]["player_double_jump"]
	if stats["save_data"]["current_run_data"]["in_space"]:
		_restoring = true
		apply_space(stats["save_data"]["current_run_data"]["in_space"])
		_restoring = false
	# CUSTOM BUILD: was `== "pause_state"`, which missed "open_state" and let a
	# save taken during the intro softlock the game on every relaunch.
	# See Stats.safe_player_state().
	player.state = stats.safe_player_state(stats["save_data"]["current_run_data"]["player_state"])
	player.velocity = stats["save_data"]["current_run_data"]["player_velocity"]
	camera_2d.position_smoothing_enabled = false
	camera_2d.global_position = player.global_position
	flag_array = stats["save_data"]["current_run_data"]["flag_array"]
	if !stats["save_data"]["hard_mode"]:
		for point in $checkpoints.get_children():
			if str(point.get_name()) == stats["save_data"]["current_run_data"]["active_checkpoint"]:
				active_checkpoint = str(point.get_name())
				point.active = true
				if point.halloween:
					point.animation_player.play("halloween")
				elif point.christmas:
					point.animation_player.play("christmas")
				else:
					point.animation_player.play("animate")
				point.set_sparkle(false)
				spawn_point = point.global_position
	upper_bell_active = stats["save_data"]["current_run_data"]["upper_bell"]
	lower_bell_active = stats["save_data"]["current_run_data"]["lower_bell"]
	hidden_bell_active = stats["save_data"]["items"]["hidden_bell"]
	dlc_door_open = stats["save_data"]["items"]["dlc_door"]

func set_up_bells():
	if upper_bell_active:
		on_lever(lever_upper_bell, upper_bell)
	if lower_bell_active:
		on_lever(lever_lower_bell, lower_bell)
	if hidden_bell_active:
		on_lever(lever_hidden_bell, hidden_bell)

func set_up_dlc_door():
	if stats["save_data"]["phoenix_dlc"]:
		training_dlc_entrance.queue_free()
		lower_dlc_entrance.queue_free()
		upper_dlc_entrance.queue_free()
	if dlc_door_open:
		var tween = get_tree().create_tween()
		tween.tween_property(dlc_door, "global_position", Vector2(dlc_door.global_position.x, dlc_door.global_position.y + 33), 2)
		dlc_door_lever.unlocked = false
		dlc_door_lever.sprite_2d.frame = 1
	if hidden_bells_rung >= 1000:
		var tween = get_tree().create_tween()
		tween.tween_property(hidden_bell_door, "global_position", Vector2(hidden_bell_door.global_position.x, hidden_bell_door.global_position.y + 33), 2)

func set_up_starting_music():
	if music_section <= 6:
		sounds.load_starting_music([main_music, slow_beat, slow_lead, fast_beat, fast_lead], 1, -80)
	else:
		sounds.load_starting_music([dlc_main, dlc_dark, dlc_sand, dlc_lava, dlc_b, dlc_s, dlc_g], 1, -80)


	if has_node(MEGA_MANHATTAN_NODE):
		sounds.start_album("mega_manhattan", MEGA_MANHATTAN_ALBUM, -10)

const MEGA_MANHATTAN_NODE: = "castle_1/music_sections/music_section_mega_manhattan"

const MEGA_MANHATTAN_ALBUM: = [
	"main_character_syndrome", "please_dont_drink_my_water", 
	"the_fear_of_letting_go", "snow_plow", "midnight_stars"]

@warning_ignore("unused_parameter")
func _on_music_section_mega_manhattan_body_entered(body):
	lodge_music_active = true
	sounds.enter_album("mega_manhattan", MEGA_MANHATTAN_ALBUM, -10)

func apply_music():
	if lodge_music_active:
		sounds.enter_album("mega_manhattan", MEGA_MANHATTAN_ALBUM, -10)
	else:
		change_music()

func change_music():



	lodge_music_active = false
	sounds.exit_album()
	match music_section:
		0:

			sounds.fade_in_music(main_music, 1, -10)
			sounds.fade_out_music(slow_beat)
			sounds.fade_out_music(slow_lead)
			sounds.fade_out_music(fast_beat)
			sounds.fade_out_music(fast_lead)
			sounds.fade_out_music(space_music)
		1:

			sounds.fade_in_music(main_music, 1, -10)
			sounds.fade_in_music(slow_beat, 1, -10)
			sounds.fade_out_music(slow_lead)
			sounds.fade_out_music(fast_beat)
			sounds.fade_out_music(fast_lead)
			sounds.fade_out_music(space_music)
		2:

			sounds.fade_in_music(main_music, 1, -10)
			sounds.fade_in_music(slow_beat, 1, -10)
			sounds.fade_in_music(slow_lead, 1, -10)
			sounds.fade_out_music(fast_beat)
			sounds.fade_out_music(fast_lead)
			sounds.fade_out_music(space_music)
		3:
			sounds.fade_in_music(main_music, 1, -10)
			sounds.fade_out_music(slow_beat)
			sounds.fade_out_music(slow_lead)
			sounds.fade_in_music(fast_beat, 1, -10)
			sounds.fade_out_music(fast_lead)
			sounds.fade_out_music(space_music)
		4:
			sounds.fade_in_music(main_music, 1, -10)
			sounds.fade_out_music(slow_beat)
			sounds.fade_out_music(slow_lead)
			sounds.fade_in_music(fast_beat, 1, -10)
			sounds.fade_in_music(fast_lead, 1, -10)
			sounds.fade_out_music(space_music)
		5:
			sounds.fade_out_music(main_music)
			sounds.fade_out_music(slow_beat)
			sounds.fade_out_music(slow_lead)
			sounds.fade_out_music(fast_beat)
			sounds.fade_out_music(fast_lead)
			sounds.fade_in_music(space_music, 1, -10)
		6:
			sounds.fade_out_music(main_music)
			sounds.fade_out_music(slow_beat)
			sounds.fade_out_music(slow_lead)
			sounds.fade_out_music(fast_beat)
			sounds.fade_out_music(fast_lead)
			sounds.fade_out_music(space_music)
			sounds.fade_in_music(credits_music, 1, -10, 0)

		7:
			sounds.fade_in_music(dlc_main, 1, -10)
			sounds.fade_in_music(dlc_dark, 1, -10)
			sounds.fade_out_music(dlc_sand)
			sounds.fade_out_music(dlc_lava)
			if hidden_bell_active:
				sounds.fade_in_music(dlc_b, 1, -10)
			if lower_bell_active:
				sounds.fade_in_music(dlc_s, 1, -10)
			if upper_bell_active:
				sounds.fade_in_music(dlc_g, 1, -10)

		8:
			sounds.fade_in_music(dlc_main, 1, -10)
			sounds.fade_out_music(dlc_dark)
			sounds.fade_in_music(dlc_sand, 1, -10)
			sounds.fade_out_music(dlc_lava)
			if hidden_bell_active:
				sounds.fade_in_music(dlc_b, 1, -10)
			if lower_bell_active:
				sounds.fade_in_music(dlc_s, 1, -10)
			if upper_bell_active:
				sounds.fade_in_music(dlc_g, 1, -10)

		9:
			sounds.fade_in_music(dlc_main, 1, -10)
			sounds.fade_out_music(dlc_dark)
			sounds.fade_out_music(dlc_sand)
			sounds.fade_in_music(dlc_lava, 1, -10)
			if hidden_bell_active:
				sounds.fade_in_music(dlc_b, 1, -10)
			if lower_bell_active:
				sounds.fade_in_music(dlc_s, 1, -10)
			if upper_bell_active:
				sounds.fade_in_music(dlc_g, 1, -10)

		10:
			sounds.fade_out_music(dlc_main)
			sounds.fade_out_music(dlc_dark)
			sounds.fade_out_music(dlc_sand)
			sounds.fade_out_music(dlc_lava)
			sounds.fade_out_music(dlc_b)
			sounds.fade_out_music(dlc_s)
			sounds.fade_out_music(dlc_g)
			sounds.fade_in_music(dlc_credits_music, 1, -10, 0)

func save_current_run():


	if _restoring:
		return


	if RaceManager.in_race():
		return
	if !credits_rolling:

		stats.remember_level(self)
		stats["save_data"]["current_run_data"]["run_start"] = run_start
		stats["save_data"]["current_run_data"]["time"] = global_timer.time
		stats["save_data"]["current_run_data"]["player_position"] = player.global_position
		stats["save_data"]["current_run_data"]["music_section"] = music_section
		stats["save_data"]["current_run_data"]["lodge_music_active"] = lodge_music_active
		stats["save_data"]["current_run_data"]["player_double_jump"] = player.double_jump
		stats["save_data"]["current_run_data"]["in_space"] = player.in_space
		# CUSTOM BUILD: the level autosaves once a second, so without this the
		# ~4.3s intro gets captured as "open_state". See Stats.safe_player_state().
		stats["save_data"]["current_run_data"]["player_state"] = stats.safe_player_state(player.state)
		stats["save_data"]["current_run_data"]["player_velocity"] = player.velocity
		stats["save_data"]["current_run_data"]["active_checkpoint"] = active_checkpoint
		stats["save_data"]["current_run_data"]["flag_array"] = flag_array
		stats["save_data"]["current_run_data"]["upper_bell"] = upper_bell_active
		stats["save_data"]["current_run_data"]["lower_bell"] = lower_bell_active
		SaveAndLoad.update_save_data()

func set_camera_limits():
	camera_limits.hide()
	second_camera_limits.hide()
	bonus_camera_limits.hide()

func change_camera_limits(chosen_camera):
	camera_2d.limit_left = cameras[chosen_camera].global_position.x
	camera_2d.limit_right = cameras[chosen_camera].global_position.x + camera_limits.size.x
	camera_2d.limit_top = cameras[chosen_camera].global_position.y
	camera_2d.limit_bottom = cameras[chosen_camera].global_position.y + camera_limits.size.y
	var darkness_on = chosen_camera == "camera_second"
	set_darkness(darkness_on)

func set_darkness(darkness_on):
	$player / blind_obscure.visible = darkness_on

func disable_go():
	resetting = true

func _on_start_zone_start_timer():
	run_start = true
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bark_twice", randf_range(0.9, 1.2), -25)
	start_timer()
	stats["save_data"]["stats"]["Towers Attempted"] += 1
	SaveAndLoad.update_save_data()
	check_modes()



	if not RaceManager.in_race_here():
		GhostRecorder.start_run(level_id_board, str(stats["save_data"].get("equiped_armor", "default")), str(stats["save_data"].get("equiped_aura", "default")), player)

func check_modes():


	var hard: bool = stats["save_data"]["hard_mode"]
	var slopeless: bool = stats["save_data"]["slopeless"]
	for cp in $checkpoints.get_children():
		var off: bool = hard or (slopeless and cp.slopeless)
		cp.visible = not off
		if "monitoring" in cp:
			cp.set_deferred("monitoring", not off)

func _on_checkpoint_activate_checkpoint(respawn_position, checkpoint):
	if !stats["save_data"]["hard_mode"]:
		for point in $checkpoints.get_children():
			point.active = false
			point.animation_player.play("RESET")
			point.set_sparkle(true)
		checkpoint.active = true
		checkpoint.set_sparkle(false)
		spawn_point = respawn_position
		ChaosManager.on_checkpoint()
		active_checkpoint = str(checkpoint.get_name())
		if !flag_array.has(str(checkpoint.get_name())):
			flag_array.append(str(checkpoint.get_name()))
		if flag_array.size() >= 34:
			GlobalSteam.setAchievement("ACH_ALL_FLAGS")
		save_current_run()

@warning_ignore("unused_parameter")
func _on_finish_body_entered(body):


	if RaceManager.is_racing_here():
		_race_finish()
		return



	if RaceManager.in_race_here() or RaceManager.finished_here():
		player.paused()
		return
	global_timer.timer_on = false
	music_section = 6
	change_music()
	update_stats()
	check_blind_unlocks("main_tower")
	$finish.play_ending()
	print("cut scene")
	@warning_ignore("unused_variable")
	var new_best = await update_score()
	stats["current_level_name"] = level_id
	stats.reset_run()
	SaveAndLoad.update_save_data()
	if stats.calc_total_reunions() > 0:
		player.paused()
		player.animation_player.stop()
		player.hide()
	else:
		player.global_position = (finish.global_position - Vector2(11, 0))
		player.sprite.flip_h = false
		player.set_physics_process(false)
		player.animation_player.play("pet")
	player.credits_roll()
	await get_tree().create_timer(2).timeout
	player.paused()
	player.hide()
	credits_rolling = true
	var cam_tween = get_tree().create_tween()
	cam_tween.tween_property(camera_2d, "zoom", Vector2(1.1, 1.1), 20)
	cam_tween.tween_property(credits, "modulate:a", 1, 10)
	var player_tween = get_tree().create_tween()
	player_tween.tween_property(player, "global_position:x", 0, 5)
	player_tween.tween_property(player, "global_position:y", 1350, 160)
	await get_tree().create_timer(175).timeout
	get_tree().call_deferred("change_scene_to_file", end_scene)

@warning_ignore("unused_parameter")
func _on_dlc_finish_body_entered(body):


	if RaceManager.is_racing_here():
		_race_finish()
		return
	if RaceManager.in_race_here() or RaceManager.finished_here():
		player.paused()
		return
	global_timer.timer_on = false
	music_section = 10
	change_music()
	update_dlc_stats()
	check_blind_unlocks("dlc_1_tower")
	$dlc_finish.play_ending()
	@warning_ignore("unused_variable")
	var new_best = await update_dlc_score()
	stats["current_level_name"] = dlc_id
	stats.reset_run()
	SaveAndLoad.update_save_data()
	player.paused()
	player.animation_player.stop()
	player.credits_roll()
	player.hide()
	credits_rolling = true
	var cam_tween = get_tree().create_tween()
	cam_tween.tween_property(camera_2d, "zoom", Vector2(1.1, 1.1), 20)
	cam_tween.tween_property(dlc_credits, "modulate:a", 1, 10)
	var player_tween = get_tree().create_tween()
	player_tween.tween_property(player, "global_position:x", 1896, 5)
	player_tween.tween_property(player, "global_position:y", 1350, 160)
	await get_tree().create_timer(163).timeout
	get_tree().call_deferred("change_scene_to_file", end_scene)

func check_blind_unlocks(tower):
	if stats["save_data"]["blind_mode"]:
		if tower == "main_tower" and !stats["save_data"]["armors"]["blind"]:
			stats["save_data"]["armors"]["blind"] = true
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
			ui.pop_up("Blind Armor Unlocked!")
		elif tower == "dlc_1_tower" and !stats["save_data"]["armors"]["full_blind"]:
			stats["save_data"]["armors"]["full_blind"] = true
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
			ui.pop_up("Full Blind Armor Unlocked!")
	else:
		return

func update_stats():
	stats["save_data"]["level_data"][level_id][mode_string + "_reunions"] += 1
	GlobalSteam.setAchievement("ACH_FINISH")

func update_dlc_stats():
	stats["save_data"]["level_data"][dlc_id][mode_string + "_reunions"] += 1
	GlobalSteam.setAchievement("ACH_FINISH_PH")

func update_score():
	if run_start != true || GlobalTimer.time < 20:
		GhostRecorder.discard()
		return false
	else:
		check_achievements()
		var new_best = false
		if global_timer.time < stats["save_data"]["level_data"][level_id][mode_string + "_time"]:
			stats["save_data"]["level_data"][level_id][mode_string + "_time"] = global_timer.time
			new_best = true
		var modified_time = global_timer.time * 1000
		GlobalSteam.upload_leaderboard_score(modified_time)

		GhostRecorder.finish_run(new_best)
		SaveAndLoad.update_save_data()
		return new_best

func update_dlc_score():
	if ChaosManager.chaos_locked:
		GhostRecorder.discard()
		return false
	if run_start != true || GlobalTimer.time < 20:
		GhostRecorder.discard()
		return false
	else:
		check_dlc_achievements()
		var new_best = false
		if global_timer.time < stats["save_data"]["level_data"][dlc_id][mode_string + "_time"]:
			stats["save_data"]["level_data"][dlc_id][mode_string + "_time"] = global_timer.time
			new_best = true
		var modified_time = global_timer.time * 1000
		GlobalSteam.upload_leaderboard_score(modified_time)


		GhostRecorder.finish_run(new_best, dlc_id_board)
		SaveAndLoad.update_save_data()
		return new_best

func check_achievements():
	if player.spike_count == 0:
		GlobalSteam.setAchievement("ACH_NO_DEATH")
	if GlobalTimer.time <= 900.0:
		GlobalSteam.setAchievement("ACH_15")
	if GlobalTimer.time <= 1800.0:
		GlobalSteam.setAchievement("ACH_30")
	if GlobalTimer.time <= 3600.0:
		GlobalSteam.setAchievement("ACH_HOUR")

func check_dlc_achievements():
	if GlobalTimer.time <= 900.0:
		GlobalSteam.setAchievement("ACH_15_PH")
	if GlobalTimer.time <= 1800.0:
		GlobalSteam.setAchievement("ACH_30_PH")

func _on_player_close_interactables():
	$ui / leaderboard.hide()
	$ui / monument.hide()
	$ui / stats.hide()
	$ui / wardrobe.hide()
	$ui / stats.hide()
	$ui / bonfire.hide()

func _on_player_leaderboard():
	$ui / leaderboard.override_base = str(GlobalSteam.pending_view_board)
	$ui / leaderboard.show()

func _on_player_picnic():
	$castle_1 / items / picnic_area.setup()

func _on_player_bart_area():
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("chain_damage_1", randf_range(0.8, 1), 0)
	ui.pop_up("Masked, Belted, and Caped! Señor Fallen, the ultimate wrestler, let the real fiesta begin!")
	$castle_1 / items / bart_area.setup()

func _on_player_dog_house():
	player.global_position = (dog_house.global_position - Vector2(3, 0))
	player.sprite.flip_h = false
	player.set_physics_process(false)

	$castle_1 / items / dog_house.animation_player.play("pet")
	player.animation_player.play("pet")

	pass

func apply_space(enter):

	if enter:
		_on_enter_space_body_entered(player)
	else:
		_on_exit_space_body_entered(player)

func _on_enter_space_body_entered(body):
	camera_2d.enter_space()
	body.apply_space(true)
	music_section = 5
	save_current_run()
	change_music()

func _on_exit_space_body_entered(body):
	camera_2d.exit_space()
	body.apply_space(false)
	music_section = 4
	save_current_run()
	change_music()

func _on_dog_house_finish_pet():
	await get_tree().create_timer(0.01).timeout
	player.set_physics_process(true)

	player.interacting = false

@warning_ignore("unused_parameter")
func _on_music_section_0_body_entered(body):
	music_section = 0
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_1_body_entered(body):
	music_section = 1
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_2_body_entered(body):
	music_section = 2
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_3_body_entered(body):
	music_section = 3
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_4_body_entered(body):
	music_section = 4
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_5_body_entered(body):
	if music_section >= 7:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([main_music, slow_beat, slow_lead, fast_beat, fast_lead], 1, -80)
		music_section = 3
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_7_body_entered(body):
	if music_section >= 7:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([main_music, slow_beat, slow_lead, fast_beat, fast_lead], 1, -80)
		music_section = 3
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_9_body_entered(body):
	if music_section >= 7:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([main_music, slow_beat, slow_lead, fast_beat, fast_lead], 1, -80)
		music_section = 1
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_10_body_entered(body):
	if music_section >= 7:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([main_music, slow_beat, slow_lead, fast_beat, fast_lead], 1, -80)
		music_section = 1
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_8_body_entered(body):
	if music_section <= 6:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([dlc_main, dlc_dark, dlc_sand, dlc_lava, dlc_b, dlc_s, dlc_g], 1, -80)
		music_section = 7
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_11_body_entered(body):
	if music_section <= 6:
		sounds.play_sfx("tellyout")
		sounds.load_starting_music([dlc_main, dlc_dark, dlc_sand, dlc_lava, dlc_b, dlc_s, dlc_g], 1, -80)
		music_section = 7
		save_current_run()
		change_music()
		set_up_steam()

@warning_ignore("unused_parameter")
func _on_music_section_12_body_entered(body):
	music_section = 7
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_15_body_entered(body):
	music_section = 7
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_17_body_entered(body):
	music_section = 7
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_13_body_entered(body):
	music_section = 8
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_14_body_entered(body):
	music_section = 8
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_16_body_entered(body):
	music_section = 8
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_18_body_entered(body):
	music_section = 8
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_19_body_entered(body):
	music_section = 8
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_music_section_20_body_entered(body):
	music_section = 9
	save_current_run()
	change_music()

@warning_ignore("unused_parameter")
func _on_wolf_tower_body_entered(body):
	GlobalSteam.setAchievement("ACH_WOLF_TOWER")

@warning_ignore("unused_parameter")
func _on_sword_in_the_stone_body_entered(body):
	GlobalSteam.setAchievement("ACH_SWORD")

@warning_ignore("unused_parameter")
func _on_observatory_body_entered(body):
	GlobalSteam.setAchievement("ACH_OBSERVE")

@warning_ignore("unused_parameter")
func _on_bananas_body_entered(body):
	GlobalSteam.setAchievement("ACH_BANANA")

@warning_ignore("unused_parameter")
func _on_up_and_over_body_entered(body):
	GlobalSteam.setAchievement("ACH_UP_AND_OVER")

@warning_ignore("unused_parameter")
func _on_space_ach_body_entered(body):
	GlobalSteam.setAchievement("ACH_SPACE")

@warning_ignore("unused_parameter")
func _on_hell_castle_body_entered(body):
	GlobalSteam.setAchievement("ACH_HELL")

@warning_ignore("unused_parameter")
func _on_training_body_entered(body):
	GlobalSteam.setAchievement("ACH_TRAINING")

func unlock_campfire():
	stats["save_data"]["slopeless_unlocked"] = true
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("pickup", randf_range(0.6, 1.4), -10)
	ui.pop_up("Campfire Unlocked")
	$castle_1 / items / campfire.check_unlock()
	SaveAndLoad.update_save_data()

func _on_pickups_check_picnic():
	$castle_1 / items / picnic_area.check_unlocked()

func _on_pickups_check_bart():
	$castle_1 / items / bart_area.check_unlocked()

func _on_player_knights_monument():
	$ui / monument.show()

func _on_player_wardrobe():
	$ui / wardrobe.show()
	$ui / wardrobe.focus()

func _on_player_lecturn():
	$ui / stats.show()

func get_race_spawn() -> Vector2:
	if has_node("start_zone"):
		return $start_zone.global_position
	return spawn_point

func _submit_race_score(run_time):



	if RaceManager.is_chained():
		return


	if run_time < 20:
		return
	if run_time < stats["save_data"]["level_data"][level_id][mode_string + "_time"]:
		stats["save_data"]["level_data"][level_id][mode_string + "_time"] = run_time
		SaveAndLoad.update_save_data()
	GlobalSteam.upload_leaderboard_score(run_time * 1000)

func _on_player_lever():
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

func on_lever(lever, bell):
	lever.unlocked = false
	lever.sprite_2d.frame = 1
	bell.play("default")

func player_uninteract():
	player.interactable = null
	player.interacting = false
	player.interacting_type = ""
	player.interact_icon.hide()

func _on_player_upper_lever():
	GlobalSteam.setAchievement("ACH_GOLD_PH")
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bell_gold_ring", randf_range(0.6, 1.4), -10)
	upper_bell_active = true
	on_lever(lever_upper_bell, upper_bell)
	player_uninteract()
	change_music()
	lava_door.check_bells(upper_bell_active, lower_bell_active)

func _on_player_lower_lever():
	GlobalSteam.setAchievement("ACH_SILVER_PH")
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bell_silver_ring", randf_range(0.6, 1.4), -10)
	lower_bell_active = true
	on_lever(lever_lower_bell, lower_bell)
	player_uninteract()
	change_music()
	lava_door.check_bells(upper_bell_active, lower_bell_active)

func _on_player_hidden_lever():
	hidden_bells_rung = GlobalSteam.steam_get_global_stat_int("stat_hidden_bell")
	GlobalSteam.setAchievement("ACH_BRONZE_PH")
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bell_bronze_ring", randf_range(0.6, 1.4), -10)
	hidden_bell_active = true
	stats["save_data"]["items"]["hidden_bell"] = true
	var stat_hidden_bell = GlobalSteam.steam_get_stat_int("stat_hidden_bell")
	ui.pop_up("The bell rings throughout the universe\n%s/100" % [str(hidden_bells_rung + 1)])
	GlobalSteam.steam_set_stat_int("stat_hidden_bell", stat_hidden_bell + 1)
	on_lever(lever_hidden_bell, hidden_bell)
	player_uninteract()
	change_music()

func _on_player_dlc_lever():
	GlobalSteam.setAchievement("ACH_DOOR_PH")
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("click", randf_range(0.6, 1.4), -10)
	dlc_door_open = true
	stats["save_data"]["items"]["dlc_door"] = true
	var tween = get_tree().create_tween()
	tween.tween_property(dlc_door, "global_position", Vector2(dlc_door.global_position.x, dlc_door.global_position.y + 33), 2)
	dlc_door_lever.unlocked = false
	dlc_door_lever.sprite_2d.frame = 1
	player_uninteract()

func _on_npc_speech(text, character = "default"):
	ui.npc_speech(text, character)

func _on_end_speech():
	ui.end_speech()

@warning_ignore("unused_parameter")
func _on_steam_sense_main_body_entered(body):
	if steam.level_id_board != level_id_board:
		steam.level_id_board = level_id_board
		GlobalSteam.find_leaderboard(level_id_board)

@warning_ignore("unused_parameter")
func _on_steam_sense_dlc_body_entered(body):
	if steam.level_id_board != dlc_id_board:
		steam.level_id_board = dlc_id_board
		GlobalSteam.find_leaderboard(dlc_id_board)

@warning_ignore("unused_parameter")
func _on_lava_castle_body_entered(body):
	GlobalSteam.setAchievement("ACH_LAVA_PH")

@warning_ignore("unused_parameter")
func _on_sand_castle_body_entered(body):
	GlobalSteam.setAchievement("ACH_SAND_PH")

@warning_ignore("unused_parameter")
func _on_why_is_here_body_entered(body):
	GlobalSteam.setAchievement("ACH_WHY_PH")

@warning_ignore("unused_parameter")
func _on_well_body_entered(body):
	SirDownwellStats.reset_sir_downwell()
	sounds.play_sfx("tellyin")
	stats.current_challenge_level = "res://levels/other_levels/sir_downwell/sir_downwell.tscn"
	change_scene("res://levels/other_levels/sir_downwell/sir_downwell.tscn")

func _on_ui_reset_run():


	set_up_mode()
	set_up_steam()
	GhostRecorder.refresh_online_ghosts(level_id_board)
	check_modes()


	get_tree().call_group("campfire_display", "refresh_mode")
	_close_bonfire()


	active_checkpoint = null
	reset_spawn_to_default()

func _on_april_fools_unlock_body_entered(body):
	if !stats["save_data"]["items"]["april_fools_2025"]:
		stats["save_data"]["items"]["april_fools_2025"] = true
		@warning_ignore("narrowing_conversion")
		sounds.play_voice("april_fools", randf_range(0.6, 1.4), -10)
		ui.pop_up("Fools Folly Unlocked!")

func _on_right_heart_check_body_entered(body):
	stats["save_data"]["heart"] = "right"

func _on_left_heart_check_body_entered(body):
	stats["save_data"]["heart"] = "left"
