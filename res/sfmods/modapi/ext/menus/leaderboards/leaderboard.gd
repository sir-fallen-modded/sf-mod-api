# Mod API's link on res://menus/leaderboards/leaderboard.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/leaderboards/leaderboard.gd"

# CUSTOM BUILD: see _ready. The next results replace the list, not add to it.
var _le_refresh := false

func _ready():
	GlobalSteam.connect("leaderboard_found", set_up_leaderboard)
	GlobalSteam.connect("received_results", _on_recieved_results)


	visibility_changed.connect(_on_visibility_changed)
	tab_normal.pressed.connect( func(): _switch_mode("normal"))
	tab_slopeless.pressed.connect( func(): _switch_mode("slopeless"))
	tab_blind.pressed.connect( func(): _switch_mode("blind"))
	tab_chained.pressed.connect(_switch_chained)
	tab_slopeless_chained.pressed.connect(_switch_slopeless_chained)
	count_2.pressed.connect( func(): _set_chained_count(2))
	count_3.pressed.connect( func(): _set_chained_count(3))
	count_4.pressed.connect( func(): _set_chained_count(4))
	# CUSTOM BUILD: a public level's leaderboard lives on the level server;
	# while this is open, fetch it again every few seconds so new times show.
	var poll := Timer.new()
	poll.wait_time = 6.0
	poll.timeout.connect(_le_poll_board)
	add_child(poll)
	poll.start()

func _le_poll_board() -> void:
	var board := str(GlobalSteam.level_id_board)
	if not visible or _chained or not board.begins_with("custom_dl_"):
		return
	_le_refresh = true
	GlobalSteam.download_leaderboard(0, 10000, board)

func _on_recieved_results(result):
	if _le_refresh:
		_le_refresh = false
		clear_leaderboard()
	for i in result:
		if list_index >= max_scores:
			return
		var unmodified_score = float(i.score) / 1000


		var display_name: String = _chained_names(i.get("details", [])) if _chained else str(ModAPI.persona_name(i.steam_id))


		if _chained:
			var key: String = "%s@%d" % [display_name, int(i.score)]
			if _seen_chained.has(key):
				continue
			_seen_chained[key] = true
		list_index += 1
		var is_me: bool = int(i.steam_id) == int(GlobalSteam.logged_in_id)




		var ugc: int = int(i.get("ugc_handle", 0))
		if ugc == -1:
			ugc = 0
		add_score_item(display_name, Utils.format_time(unmodified_score), is_me, ugc, int(i.steam_id))



	if _player_item != null and visible:
		_center_scroll_on(_player_item)

func _modes_available() -> bool:
	var cur = get_tree().current_scene
	var p: String = cur.scene_file_path if cur != null else ""
	# CUSTOM BUILD: levels made with the level editor (yours, downloaded, or
	# being played from the editor) show one leaderboard, no mode tabs.
	if p.begins_with("user://le_levels/") or p.begins_with("user://le_cache/") or p.begins_with("res://level_editor/"):
		return false
	return not ("sir_procedural" in p or "april_fools" in p or "sir_downwell" in p)
