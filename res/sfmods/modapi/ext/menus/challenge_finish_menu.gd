# Mod API's link on res://menus/challenge_finish_menu.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/challenge_finish_menu.gd"

func _ready():



	return_button.hide()
	return_button.disabled = true
	_arm_after_grace()
	SaveAndLoad.update_save_data()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	clear_leaderboard()
	GlobalSteam.connect("received_results", _on_recieved_results)
	GlobalSteam.download_leaderboard(0, 10000, str(GlobalSteam.level_id_board))
	new_time.text = global_timer.time_passed
	leaderboard_label.text = stats.current_challenge_level_name
	_le_add_button()

# CUSTOM BUILD: a level started from the level editor gets "Back to Editor"
# here, and a public level played from the Browse tab "Back to Public levels",
# at the top of the buttons (the pause menu has the same).
func _le_add_button() -> void:
	var level := str(stats.current_challenge_level)
	var playtest := str(Engine.get_meta("le_playtest")) if Engine.has_meta("le_playtest") else ""
	var b: Button = restart_button.duplicate(0)
	if playtest != "" and level == playtest:
		b.text = "Back to Editor"
		b.pressed.connect(_le_back_to_editor.bind(playtest))
	elif level.begins_with("user://le_cache/"):
		b.text = "Back to Public levels"
		b.pressed.connect(_le_back_to_public)
	else:
		b.free()
		return
	b.name = "le_back_button"
	$buttons.add_child(b)
	$buttons.move_child(b, 0)

func _le_back_to_editor(path: String) -> void:
	if not _armed:
		return
	# stay here rather than switch to a scene whose script failed to load
	var scr = load("res://level_editor/level_editor.gd")
	if scr == null or not scr.can_instantiate():
		push_error("Level editor script failed to load; see the errors above.")
		return
	Engine.set_meta("le_open", path)
	_le_leave("res://level_editor/level_editor.tscn")

func _le_back_to_public() -> void:
	if not _armed:
		return
	Engine.set_meta("le_select_tab", 2)
	_le_leave("res://level_editor/level_select.tscn")

func _le_leave(scene: String) -> void:
	@warning_ignore("narrowing_conversion")
	Sounds.play_sfx("click", randf_range(0.8, 1.2), -10)
	transition.fade_out()
	await get_tree().create_timer(stats.transition_time).timeout
	get_tree().change_scene_to_file(scene)

func _on_recieved_results(result):



	clear_leaderboard()
	list_index = 0
	_player_item = null
	for i in result:
		if list_index >= max_scores:
			return
		var unmodified_score = float(i.score) / 1000

		list_index += 1
		add_score_item(ModAPI.persona_name(i.steam_id), Utils.format_time(unmodified_score))

	if _player_item != null:
		_center_scroll_on(_player_item)
