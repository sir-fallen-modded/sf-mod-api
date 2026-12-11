extends Node
## Sir Fallen Core -- autoloaded as SFCore, right after SFBoot and before the
## game's own autoloads. The game scripts Core extends, and the feature mods,
## ask it what is on:
##
##   SFCore.flag("bhop_fix")            a feature flag some active mod set
##   SFCore.has_mod("tas")              is a mod on
##   SFCore.active_mods()               the manifests of the mods that are on (the pause menu's Mods pages list them)
##   SFCore.run_assisted()              TAS, practice or dev mode used since this level loaded
##   SFCore.register_board_provider(p)  take leaderboards away from Steam (p.claims(board))
##   SFCore.persona_name(id)            a name for a leaderboard row (other servers' rows too)
##   SFCore.add_settings(page, obj, specs)  rows a mod adds to a settings page (see below)
##
## Nothing in here writes to Steam. The bootstrap's gate stops Steam writes
## whatever any mod does above it.

const VERSION := "1.0.0"

var _boot: Object = null
var _flags := {}
var _mods := {}          # id -> manifest (Dictionary)
var _configs := {}       # id -> per-mod settings from the manager
var _names := {}         # int id -> display name
var _providers: Array = []
var _assisted := false
var _assist_scene := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_boot = Engine.get_meta("sfboot", null)
	if _boot != null:
		_flags = _boot.get("flags")
		for m in _boot.get("mods"):
			_mods[str(m.get("id", ""))] = m
		_configs = _boot.get("configs")


func _ready() -> void:
	_load_hud_choice()
	# the opening title: caught as its logo is made, before anything is drawn
	get_tree().node_added.connect(_on_node_added)
	# SFCore is an early autoload: when this runs, the game's own autoloads
	# aren't in the tree yet. Wait a frame for them.
	_after_autoloads.call_deferred()
	get_tree().create_timer(2.0, true).timeout.connect(_report_startup)


func _after_autoloads() -> void:
	# Multiplayer stays off while modded (the gate refuses lobbies as well).
	var utils = get_node_or_null("/root/Utils")
	if utils != null and "always_online" in utils:
		utils.always_online = false


# --- flags and mods -----------------------------------------------------------

func flag(flag_name: String) -> bool:
	return bool(_flags.get(flag_name, false))


func has_mod(mod_id: String) -> bool:
	return _mods.has(mod_id)


func active_mods() -> Array:
	return _mods.values()


func mod_config(mod_id: String) -> Dictionary:
	var c = _configs.get(mod_id, {})
	return c if c is Dictionary else {}


# --- settings rows from mods -------------------------------------------------
# A mod adds rows to one of the game's settings pages ("display", "gameplay"):
#   SFCore.add_settings("display", self, [
#       {"type": "option", "label": "Frame Rate", "key": "sf_frame_rate", "items": [...]},
#       {"type": "toggle", "label": "Show FPS", "key": "sf_show_fps"},
#   ])
# The rows read and write obj.<key> (not Utils), and call obj.settings_changed()
# after a change, so the mod saves its own settings. Keys must be unique.
# Core's settings_page.gd extension draws them after the game's rows.

var _settings_rows := {}     # page id -> Array of specs
var _settings_owners := {}   # key -> the object that holds it


func add_settings(page_id: String, obj: Object, specs: Array) -> void:
	var rows: Array = _settings_rows.get(page_id, [])
	for s in specs:
		var spec: Dictionary = (s as Dictionary).duplicate()
		spec["owner"] = obj
		rows.append(spec)
		_settings_owners[str(spec["key"])] = obj
	_settings_rows[page_id] = rows


func settings_rows(page_id: String) -> Array:
	return (_settings_rows.get(page_id, []) as Array).duplicate()


func settings_owner(key: String) -> Object:
	return _settings_owners.get(key)


# --- leaderboards -------------------------------------------------------------

func register_board_provider(provider: Object) -> void:
	if provider != null and not _providers.has(provider):
		_providers.append(provider)


## For levels a mod adds: their boards are kept on this PC (never on Steam,
## whose find_leaderboard would create them). Prefixes match the board name or
## name_<suffix>.
func claim_local_boards(prefixes: Array) -> void:
	if _local_boards == null:
		_local_boards = preload("res://sfmods/core/local_boards.gd").new()
		_local_boards.name = "LocalBoards"
		add_child(_local_boards)
		register_board_provider(_local_boards)
	for p in prefixes:
		if not _local_boards.prefixes.has(str(p)):
			_local_boards.prefixes.append(str(p))


var _local_boards = null   # untyped: GDScript checks members against the declared type


func board_provider(board: String) -> Object:
	for p in _providers:
		if is_instance_valid(p) and p.claims(board):
			return p
	return null


func register_name(id: int, display_name: String) -> void:
	_names[id] = display_name


func persona_name(id) -> String:
	var i := int(id)
	if _names.has(i):
		return str(_names[i])
	return str(Steam.getFriendPersonaName(i))


func my_steam_id() -> int:
	return int(Steam.getSteamID())


# --- assisted runs ------------------------------------------------------------
# A run counts as assisted when the TAS, practice mode or dev mode was on at any
# point since the level was loaded -- not only at the finish. Shared level
# boards (level editor) skip assisted runs.

func run_assisted() -> bool:
	return _assisted or _assist_now()


func _assist_now() -> bool:
	var tas = get_node_or_null("/root/TASManager")
	if tas != null and bool(tas.get("enabled")):
		return true
	var pm = get_node_or_null("/root/PracticeMode")
	if pm != null and bool(pm.get("enabled")):
		return true
	var st = get_node_or_null("/root/Stats")
	if st != null and bool(st.get("dev_mode")):
		return true
	return false


# --- the modded HUD and the H key ---------------------------------------------
# One flag for every mod's on-screen readouts (TAS panel, Practice's speed
# readouts, practice/dev labels); the level editor hides them while editing.
# H toggles it, only with a mod that asks for it (flag "hud_toggle"). Same rules
# as the TAS had: while recording, the HUD stays on (a movie can't be recorded
# with the frame counter hidden); H does nothing while the movie picker or a
# text field has the keyboard. Polled from _physics_process on an always-on
# node, so it also works while TAS playback has the game paused.

#
# Shown by default. H's choice is remembered in user://sf_hud.cfg (the modded
# save folder) and comes back the next time the game starts. Only H saves it:
# the level editor hiding the HUD while editing, or a TAS recording showing it,
# are temporary and don't change what was chosen.

const HUD_CFG := "user://sf_hud.cfg"
var hud_hidden := false
var _h_was_down := false


func _load_hud_choice() -> void:
	var cf := ConfigFile.new()
	if cf.load(HUD_CFG) == OK:
		hud_hidden = bool(cf.get_value("hud", "hidden", false))


func _save_hud_choice() -> void:
	var cf := ConfigFile.new()
	cf.set_value("hud", "hidden", hud_hidden)
	cf.save(HUD_CFG)


func _poll_hud_key() -> void:
	var down := Input.is_key_pressed(KEY_H)
	var pressed := down and not _h_was_down
	_h_was_down = down
	var tas = get_node_or_null("/root/TASManager")
	if tas != null and int(tas.get("mode")) == 2:   # TASMode.RECORD
		hud_hidden = false
		return
	if tas != null and (tas.get("_picker_active") == true or tas.get("_naming_active") == true):
		return
	var focused = get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	if pressed:
		hud_hidden = not hud_hidden
		_save_hud_choice()


func _physics_process(_delta: float) -> void:
	if flag("hud_toggle"):
		_poll_hud_key()
	var cs = get_tree().current_scene
	var id: int = cs.get_instance_id() if cs != null else 0
	if id != _assist_scene:
		_assist_scene = id
		_assisted = false
		_mark_modded_title(cs)
	if not _assisted and _assist_now():
		_assisted = true


# --- startup report -----------------------------------------------------------

func _report_startup() -> void:
	if _boot == null or not _boot.has_method("mod_ready"):
		return
	var info := {"core": VERSION}
	info["steam_running"] = bool(Steam.isSteamRunning())
	info["steam_id"] = str(Steam.getSteamID())
	var gs = get_node_or_null("/root/GlobalSteam")
	if gs != null:
		info["global_steam_uses_gate"] = _script_chain_has(gs.get_script(), _boot.get("gate_script"))
		info["logged_in_id"] = str(gs.get("logged_in_id"))
	info["user_dir"] = OS.get_user_data_dir()
	_boot.mod_ready(info)


func _script_chain_has(s: Script, target: Script) -> bool:
	while s != null:
		if s == target:
			return true
		s = s.get_base_script()
	return false


# --- the opening title ------------------------------------------------------------
# After Neverknow's card, the game's opening scene shows the "Sir Fallen" logo
# (CanvasLayer/title: a 1280x720 TextureRect, centred, that fades out). While
# modded it reads "Sir Modded" (Frogorian's friends test, 2026-12-10): the logo's
# own picture is hidden (self_modulate) and the words are drawn in its font,
# KnightsQuest, which is what the logo is lettered in. Sized and placed to the
# logo's lettering (rows 253-466 of 1280x720: letter height 214 px = font 342,
# baseline at 455). A child of the logo, so it fades out with it.

const OPENING_SCENE := "res://levels/opening_scene.tscn"
const TITLE_FONT := "res://assets/fonts/KnightsQuest.ttf"


# The logo as it enters the tree, before its first frame: its picture goes
# invisible at once (so the original never flashes), and "Sir Modded" is
# added at the end of this same frame (the scene is still being built now).
# _physics_process calls _mark_modded_title too, in case this missed it.
func _on_node_added(n: Node) -> void:
	if n.name != "title" or not (n is Control) or n.owner == null:
		return
	if n.owner.scene_file_path != OPENING_SCENE or not ResourceLoader.exists(TITLE_FONT):
		return
	n.self_modulate = Color(1, 1, 1, 0)
	_mark_modded_title.call_deferred(n.owner)


func _mark_modded_title(scene: Node) -> void:
	if scene == null or scene.scene_file_path != OPENING_SCENE:
		return
	var title = scene.get_node_or_null("CanvasLayer/title")
	if not (title is Control) or title.has_node("sf_modded") or not ResourceLoader.exists(TITLE_FONT):
		return
	var l := Label.new()
	l.name = "sf_modded"
	l.text = "Sir Modded"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	# a bit wider than the logo (M and D are wide letters): room on both sides
	l.offset_left = -200
	l.offset_right = 200
	l.offset_top = 151
	l.offset_bottom = 151 + 420
	l.add_theme_font_override("font", load(TITLE_FONT))
	l.add_theme_font_size_override("font_size", 342)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(l)
	title.self_modulate = Color(1, 1, 1, 0)    # the logo's picture off; its fade (modulate) still runs
