extends Node
## Sir Fallen Mod API -- autoloaded as ModAPI, right after SFBoot and before the
## game's own autoloads. This is the SF API (sf_api 2, SPEC.md section 3): the
## one place mods and Mod API's own game-script changes talk to each other.
##
## How a mod uses it: from its own autoload's _ready(), register what it does.
## Every registration takes the mod's id first, so the loader report can say
## who registered what. Providers are asked highest priority first; ties go by
## load order. Signals fire in connection order (= load order).
##
##   mods      has_mod, active_mods, mod_config, server_url, edition, flag,
##             claim_owner, reserved_actions
##   events    scene_changed, save_ready, level_loaded, player_respawned,
##             before_player_tick, after_player_tick, pause_menu_opened,
##             hud_visibility_changed, exclusive_changed, stop_modes_requested
##   input     register_input_provider (TAS); input_active, keyboard_locked,
##             action_down, action_just_pressed, action_just_released, axis,
##             suppress_visual_tweens, run_save_allowed
##   tick      set_player_tick_owner (Uncapped FPS); tick_mult, render_save_threshold
##   modes     register_mode (TAS, Practice); run_assisted, modes_own_keyboard, stop_modes
##   UI        add_settings, add_pause_button, register_respawn_handler, hud_hidden,
##             pause_menu_open,
##             begin_exclusive / end_exclusive / exclusive_owner
##   boards    register_board_provider, claim_local_boards, register_name,
##             persona_name, my_steam_id
##
## Always on, whatever mods do: the paid-DLC guard (guard_paid_dlc). Nothing in
## here writes to Steam; the loader's gate stops Steam writes anyway.

const VERSION := "1.1.0"
## The SF API level. Matches sf_api in Mod API's manifest; a mod needing more is refused.
const API := 2
## Paid DLC (SPEC 3.7). The gold armour is the Supporter DLC's (the game's
## neverknow_splash.check_dlc). Whether to guard it is still a question for
## Frogorian: set this to false to leave it alone.
const GUARD_GOLD_ARMOUR := true

signal scene_changed(scene: Node)
signal save_ready()
signal level_loaded(level: Node)
signal player_respawned(level: Node, player: Node)
signal before_player_tick(player: Node, delta: float)
signal after_player_tick(player: Node, delta: float)
signal pause_menu_opened(menu: Node)
signal hud_visibility_changed(hidden: bool)
signal exclusive_changed(mod_id: String)
signal stop_modes_requested()

var _boot: Object = null
var _flags := {}
var _mods := {}          # id -> manifest (Dictionary)
var _mod_list: Array = []    # manifests in load order: code mods, then packs
var _order := {}         # id -> place in the load order
var _configs := {}       # id -> per-mod settings from the manager
var _claims := {}        # claim name -> mod id
var _reserved: Array = []
var _edition := "next"
var _server := ""
var _names := {}         # int id -> display name
var _providers: Array = []
var _assisted := false
var _save_loaded := false       # the game has loaded the save (SaveAndLoad.save_loaded)
var _scene_didnt_count := false  # progress stopped counting in this scene (after the save loaded)
var _refused_shown := false
var _assist_scene := 0
var _save_ready_sent := false
var _registrations := {}     # mod id -> [hook names]
var _warnings: Array = []
var _reported := false
var _report_queued := false
var _seq := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_boot = Engine.get_meta("sfboot", null)
	if _boot != null:
		_flags = _boot.get("flags")
		for m in _boot.get("mods"):
			var mid := str(m.get("id", ""))
			_order[mid] = _mod_list.size()
			_mods[mid] = m
			_mod_list.append(m)
		_configs = _boot.get("configs")
		var c = _boot.get("claims")
		if c is Dictionary:
			_claims = c
		var r = _boot.get("reserved_actions")
		if r is Array:
			_reserved = r
		var e = _boot.get("edition")
		if e != null:
			_edition = str(e)
		var su = _boot.get("server_url")
		if su != null:
			_server = str(su)


func _ready() -> void:
	_load_hud_choice()
	# the opening title: caught as its logo is made, before anything is drawn
	get_tree().node_added.connect(_on_node_added)
	# ModAPI is an early autoload: when this runs, the game's own autoloads
	# aren't in the tree yet. Wait a frame for them.
	_after_autoloads.call_deferred()
	get_tree().create_timer(2.0, true).timeout.connect(_report_startup)


func _after_autoloads() -> void:
	# Multiplayer stays off while modded (the gate refuses lobbies as well).
	var utils = get_node_or_null("/root/Utils")
	if utils != null and "always_online" in utils:
		utils.always_online = false
	# Mods made for sf_api 1 (the friends test) don't register with the SF API,
	# and the stubs and bridge they needed are gone: they load, but Mod API's
	# hooks don't reach them.
	for m in _mod_list:
		if int(m.get("manifest", 1)) < 2 and str(m.get("type", "code")) == "code" and str(m.get("id", "")) != "modapi":
			_warn("%s is made for the old Core (before Mod API) (sf_api 1): it registers nothing with the SF API" % str(m.get("id", "")))


# --- mods and config (3.1) ------------------------------------------------------

## Only "hud_toggle" can be true (the manifest's flags are a closed set).
func flag(flag_name: String) -> bool:
	return bool(_flags.get(flag_name, false))


func has_mod(mod_id: String) -> bool:
	return _mods.has(mod_id)


## Manifests in load order: code mods, then resource packs (highest first).
func active_mods() -> Array:
	return _mod_list.duplicate()


func mod_config(mod_id: String) -> Dictionary:
	var c = _configs.get(mod_id, {})
	return c if c is Dictionary else {}


## The level/mod server the manager uses ("" = offline).
func server_url() -> String:
	return _server


## "next" (the workspace build) or "live".
func edition() -> String:
	return _edition


## The mod that claimed an exclusive thing ("player_tick", "dev_console_key"), or "".
func claim_owner(claim: String) -> String:
	return str(_claims.get(claim, ""))


## Game actions whose keys mods freed for their own hotkeys (Mod API's Utils link
## erases their key events after every bind pass).
func reserved_actions() -> Array:
	return _reserved.duplicate()


# --- registrations: bookkeeping ---------------------------------------------------

func _load_index(mod_id: String) -> int:
	return int(_order.get(mod_id, 1000000))


func _add_sorted(list: Array, entry: Dictionary) -> void:
	entry["load"] = _load_index(str(entry["mod"]))
	entry["seq"] = _seq
	_seq += 1
	list.append(entry)
	list.sort_custom(_by_priority)


func _by_priority(a: Dictionary, b: Dictionary) -> bool:
	if a["priority"] != b["priority"]:
		return a["priority"] > b["priority"]
	if a["load"] != b["load"]:
		return a["load"] < b["load"]
	return a["seq"] < b["seq"]


## Records that a mod registered a hook (for sf_report.json "registrations").
## A v2 mod that registers a hook its manifest's "hooks" doesn't list gets a warning.
func note_hook(mod_id: String, hook: String) -> void:
	var list: Array = _registrations.get(mod_id, [])
	if not list.has(hook):
		list.append(hook)
	_registrations[mod_id] = list
	var man = _mods.get(mod_id)
	if man == null:
		_warn("%s registered %s but isn't an active mod" % [mod_id, hook])
	elif int(man.get("manifest", 1)) >= 2:
		var hooks = man.get("hooks", [])
		if not (hooks is Array) or not hooks.has(hook):
			_warn("%s registered %s, which its manifest's hooks don't list" % [mod_id, hook])
	_queue_report()


## Truthiness of a mod's answer (null and false are no).
func _yes(v) -> bool:
	if v:
		return true
	return false


func _warn(text: String) -> void:
	if not _warnings.has(text):
		_warnings.append(text)
		push_warning("[ModAPI] " + text)
	_queue_report()


# --- player input (3.3): the TAS --------------------------------------------------
# Provider methods: input_active(), input_locks_keyboard(), action_down(a),
# action_just_pressed(a), action_just_released(a), axis(neg, pos), and optional
# suppress_visual_tweens(). An answer of null means "ask the next one".

var _input_providers: Array = []


func register_input_provider(mod_id: String, provider: Object, priority: int = 0) -> void:
	if provider == null:
		return
	_add_sorted(_input_providers, {"mod": mod_id, "obj": provider, "priority": priority})
	note_hook(mod_id, "input_provider")


## Providers driving the player now, in the order they are asked.
func _active_providers() -> Array:
	var out := []
	for e in _input_providers:
		var p = e["obj"]
		if is_instance_valid(p) and _yes(p.input_active()):
			out.append(p)
	return out


## A provider drives the player now (TAS on).
func input_active() -> bool:
	return not _active_providers().is_empty()


## Real keys must not pause or reset (TAS playback).
func keyboard_locked() -> bool:
	for p in _active_providers():
		if _yes(p.input_locks_keyboard()):
			return true
	return false


## The first non-null answer of the active providers to method(args), or null.
## Mod API's player link uses this to put the tick owner between providers and Input.
func provider_answer(method: String, args: Array):
	for p in _active_providers():
		var r = p.callv(method, args)
		if r != null:
			return r
	return null


func _input_has(action: String) -> bool:
	return InputMap.has_action(action)


func action_down(action: String) -> bool:
	var r = provider_answer("action_down", [action])
	if r != null:
		return bool(r)
	return Input.is_action_pressed(action) or (_input_has("controller_" + action) and Input.is_action_pressed("controller_" + action))


func action_just_pressed(action: String) -> bool:
	var r = provider_answer("action_just_pressed", [action])
	if r != null:
		return bool(r)
	return Input.is_action_just_pressed(action) or (_input_has("controller_" + action) and Input.is_action_just_pressed("controller_" + action))


func action_just_released(action: String) -> bool:
	var r = provider_answer("action_just_released", [action])
	if r != null:
		return bool(r)
	return Input.is_action_just_released(action) or (_input_has("controller_" + action) and Input.is_action_just_released("controller_" + action))


## As the player reads it: the controller's axis, then the keyboard's if it is not 0.
func axis(neg: String, pos: String) -> float:
	var r = provider_answer("axis", [neg, pos])
	if r != null:
		return float(r)
	var v := 0.0
	if _input_has("controller_" + neg) and _input_has("controller_" + pos):
		v = Input.get_axis("controller_" + neg, "controller_" + pos)
	var k := Input.get_axis(neg, pos)
	if k != 0.0:
		v = k
	return v


## No squash/stretch or death tweens now (TAS recording: what you frame-step is what you get).
func suppress_visual_tweens() -> bool:
	for p in _active_providers():
		if p.has_method("suppress_visual_tweens") and _yes(p.suppress_visual_tweens()):
			return true
	return false


## The level's once-a-second run save may run (not while a provider drives the player).
func run_save_allowed() -> bool:
	return not input_active()


# --- the player's physics tick (3.4): Uncapped FPS --------------------------------

var _tick_owner = null
var _tick_owner_mod := ""


## Hands the player's physics tick to owner (see SPEC 3.4 for its methods).
## Needs claims: ["player_tick"] in the mod's manifest.
func set_player_tick_owner(mod_id: String, tick_owner: Object) -> bool:
	if claim_owner("player_tick") != mod_id:
		_warn("%s tried to own the player tick without claiming \"player_tick\"" % mod_id)
		return false
	_set_tick_owner(mod_id, tick_owner)
	return true


func _set_tick_owner(mod_id: String, tick_owner: Object) -> void:
	_tick_owner = tick_owner
	_tick_owner_mod = mod_id
	note_hook(mod_id, "player_tick")


func player_tick_owner():
	return _tick_owner if is_instance_valid(_tick_owner) else null


## Engine ticks per 60 Hz tick (1 = the game's own 60 a second).
func tick_mult() -> int:
	var o = player_tick_owner()
	return maxi(1, int(o.tick_mult())) if o != null else 1


## How many drawn frames level_base waits between run saves (60 at the game's 60 FPS).
func render_save_threshold() -> int:
	var o = player_tick_owner()
	return maxi(1, int(o.render_save_threshold())) if o != null else 60


# --- modes and assisted runs (3.5): TAS, Practice, dev mode ------------------------
# Mode methods: mode_active() (required), stop_mode(), hud_forced_on(),
# hud_key_blocked() (optional).

var _modes: Array = []


func register_mode(mod_id: String, obj: Object, opts: Dictionary = {}) -> void:
	if obj == null:
		return
	_add_sorted(_modes, {
		"mod": mod_id, "obj": obj, "priority": 0,
		"assisted": bool(opts.get("assisted", true)),
		"owns_keyboard": bool(opts.get("owns_keyboard", true)),
	})
	note_hook(mod_id, "mode")


func _mode_on(m: Dictionary) -> bool:
	var o = m["obj"]
	return is_instance_valid(o) and _yes(o.mode_active())


func _mode_says(method: String) -> bool:
	for m in _modes:
		var o = m["obj"]
		if is_instance_valid(o) and o.has_method(method) and _yes(o.call(method)):
			return true
	return false


## A run counts as assisted when an assisted mode (TAS, practice) or dev mode
## was on at any point since the level was loaded -- not only at the finish.
## Shared level boards (level editor) skip assisted runs.
func run_assisted() -> bool:
	return _assisted or _assist_now()


func _assist_now() -> bool:
	for m in _modes:
		if m["assisted"] and _mode_on(m):
			return true
	var st = get_node_or_null("/root/Stats")
	return st != null and _yes(st.get("dev_mode"))


# --- the real save -----------------------------------------------------------------
# Modded play uses the player's real save (%APPDATA%\SirFallen): progress and
# unlocks count, achievements and stats reach Steam (the loader's gate), and
# leaderboards stay blocked. user:// is the mods' own data folder; the save and
# settings paths are moved to the real folder by Mod API's SaveAndLoad link.

## The real save folder (absolute), or "" when the game's save stays in user://
## (an agent's test launch).
func game_save_dir() -> String:
	if _boot != null and _boot.has_method("game_save_dir"):
		return str(_boot.call("game_save_dir"))
	return ""


## Progress counts (saved, and achievements and stats reach Steam), except in an
## assisted run (TAS, practice, teleport, dev mode: run_assisted) and in a level
## loaded from the player's own files (Level Editor levels, made or downloaded:
## anyone can build one) or the editor itself. Nothing is saved meanwhile, and
## when such a scene is left the progress is read back from the save file (which
## only ever holds counted progress). Level Editor ids ("custom_...") are never
## written to the save, and a save with fewer finished levels than the one on
## disk is refused (Mod API's SaveAndLoad link). Level Editor leaderboards don't
## depend on this: their uploads go to the board provider (local, level server)
## as before; only assisted runs are kept off the server (run_assisted).
func progress_counts() -> bool:
	return not run_assisted() and not _user_level()


func progress_saves_allowed() -> bool:
	return progress_counts()


func _user_level() -> bool:
	var cs = get_tree().current_scene if is_inside_tree() else null
	if cs == null:
		return false
	var path := str(cs.scene_file_path)
	return path.begins_with("user://") or path.begins_with("res://level_editor/") or cs.get("le_embedded") == true


func _on_save_loaded() -> void:
	_save_loaded = true


# Leaving a scene where progress didn't count: what it changed in memory is
# replaced by the save file's progress. Never before the game has loaded the
# save, and never with an empty or unreadable file: then memory is left alone
# (the save link refuses to write anything that has lost progress anyway).
# 2026-12-15: this replaces a snapshot taken when progress stopped counting,
# which could be taken before the save loaded (Practice switched on during the
# splash) and then wrote a new game over the real save.
func _reload_uncounted_progress() -> void:
	if not _scene_didnt_count:
		return
	_scene_didnt_count = false
	var sl = get_node_or_null("/root/SaveAndLoad")
	var st = get_node_or_null("/root/Stats")
	if not _save_loaded or sl == null or st == null:
		return
	var path := str(sl.get("SAVE_DATA_PATH"))
	if path == "" or not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var data = f.get_var()
	f.close()
	var sd = st.get("save_data")
	if not (data is Dictionary) or data.is_empty() or not (sd is Dictionary):
		return
	for k in data:
		sd[k] = data[k]


## Mod API's SaveAndLoad link calls this when it refuses to write a save that
## has fewer finished levels than the one on disk (kept = on disk, now = in memory).
func note_save_refused(kept: int, now: int) -> void:
	_warn("A save with fewer finished levels (%d) than your save file (%d) was not written." % [now, kept])
	if _refused_shown or not is_inside_tree():
		return
	_refused_shown = true
	var layer := CanvasLayer.new()
	layer.layer = 128
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var l := Label.new()
	l.text = "Mod API: your progress isn't being saved this session (the game lost track of it).\nYour save file is unchanged. Quit and start again."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	l.position.y = 40
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color(1, 0.6, 0.6))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	layer.add_child(l)
	get_tree().root.add_child(layer)
	get_tree().create_timer(15.0, true).timeout.connect(layer.queue_free)


## A mode owns the keyboard now: the game's shortcuts (Ctrl+R) stand down.
func modes_own_keyboard() -> bool:
	for m in _modes:
		if m["owns_keyboard"] and _mode_on(m):
			return true
	return false


## Turns every mode off (before the level editor opens).
func stop_modes() -> void:
	stop_modes_requested.emit()
	for m in _modes:
		var o = m["obj"]
		if is_instance_valid(o) and o.has_method("stop_mode") and _mode_on(m):
			o.stop_mode()


# --- settings rows from mods (3.6, unchanged) ---------------------------------------
# A mod adds rows to one of the game's settings pages ("display", "gameplay"):
#   ModAPI.add_settings("display", self, [
#       {"type": "option", "label": "Frame Rate", "key": "sf_frame_rate", "items": [...]},
#       {"type": "toggle", "label": "Show FPS", "key": "sf_show_fps"},
#   ])
# The rows read and write obj.<key> (not Utils), and call obj.settings_changed()
# after a change, so the mod saves its own settings. Keys must be unique.
# Mod API's settings_page.gd extension draws them after the game's rows.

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


# --- pause menu buttons, respawns, exclusive screens (3.6) --------------------------

var _pause_buttons: Array = []
## True while the pause menu is open (Mod API's pause menu link sets it). Overlays
## that mods draw in the screen corners hide while it is, so they don't cover
## its buttons or the Gold counter.
var pause_menu_open := false
var _respawn_handlers: Array = []
var _exclusive := ""


## A button in the pause menu, after Customization (sorted by order, then load
## order; Mod API's "Mods" button comes last). Pressing it calls callable; a
## callable that takes one argument gets the pause menu (to close it:
## menu.change_pause()). shown (optional, no arguments, returns a bool) is
## asked each time the menu opens: false hides the button there.
func add_pause_button(mod_id: String, label: String, callable: Callable, order = 0, shown := Callable()) -> void:
	_add_sorted(_pause_buttons, {"mod": mod_id, "label": label, "callable": callable, "shown": shown, "priority": -float(order)})
	note_hook(mod_id, "pause_button")


func pause_buttons() -> Array:
	return _pause_buttons.duplicate()


## obj.place_on_respawn(level, player, camera) -> bool places the player on a
## respawn; the first that returns true wins; none = the game's spawn point.
func register_respawn_handler(mod_id: String, obj: Object, priority: int = 0) -> void:
	if obj == null:
		return
	_add_sorted(_respawn_handlers, {"mod": mod_id, "obj": obj, "priority": priority})
	note_hook(mod_id, "respawn_handler")


## Mod API's level_base replacement asks this on every respawn.
func place_on_respawn(level: Node, player: Node, camera) -> bool:
	for h in _respawn_handlers:
		var o = h["obj"]
		if is_instance_valid(o) and _yes(o.place_on_respawn(level, player, camera)):
			return true
	return false


## A full-screen mod UI (the level editor) is open: modes should stand down their hotkeys.
func begin_exclusive(mod_id: String) -> void:
	note_hook(mod_id, "exclusive")
	if _exclusive != mod_id:
		_exclusive = mod_id
		exclusive_changed.emit(mod_id)


func end_exclusive(mod_id: String) -> void:
	if _exclusive == mod_id:
		_exclusive = ""
		exclusive_changed.emit("")


func exclusive_owner() -> String:
	return _exclusive


# --- leaderboards (unchanged) -----------------------------------------------------

func register_board_provider(provider: Object) -> void:
	if provider != null and not _providers.has(provider):
		_providers.append(provider)


## For levels a mod adds: their boards are kept on this PC (never on Steam,
## whose find_leaderboard would create them). Prefixes match the board name or
## name_<suffix>.
func claim_local_boards(prefixes: Array) -> void:
	if _local_boards == null:
		_local_boards = preload("res://sfmods/modapi/local_boards.gd").new()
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


# --- events Mod API's own game-script changes send (3.2) -------------------------------

## Mod API's level_base.gd / level.gd replacements, at the end of _ready.
func notify_level_loaded(level: Node) -> void:
	guard_paid_dlc()
	level_loaded.emit(level)


## Mod API's level_base.gd replacement, at the end of _on_player_respawn.
func notify_player_respawned(level: Node, player: Node) -> void:
	player_respawned.emit(level, player)


func _on_scene_changed(cs: Node) -> void:
	pause_menu_open = false  # a new scene's pause menu starts closed
	scene_changed.emit(cs)
	if not _save_ready_sent and cs != null and not cs.scene_file_path.contains("splash"):
		var st = get_node_or_null("/root/Stats")
		var sd = st.get("save_data") if st != null else null
		if sd is Dictionary and not sd.is_empty():
			_save_ready_sent = true
			save_ready.emit()
	# after the signals, so nothing a handler did can keep a paid DLC unlocked
	guard_paid_dlc()


# --- the paid-DLC guard (3.7) --------------------------------------------------------
# Mods must not unlock paid DLC. Mod API puts the real ownership back on every
# scene change and right before level_loaded. Ownership is read once Steam is
# up, through the game's own GlobalSteam checks (Steam reads, never gated).
# Mods can't extend steam.gd, so they can't fake the answer.

var _dlc_owned := {}


func _dlc_ownership() -> Dictionary:
	if not _dlc_owned.is_empty():
		return _dlc_owned
	var gs = get_node_or_null("/root/GlobalSteam")
	if gs == null:
		return {}
	var got := {
		"phoenix": bool(gs.check_phoenix_dlc_install()),
		"supporter": bool(gs.check_supporter_dlc_install()),
	}
	# Cache only once Steam answers for real (the game's own check_dlc reads it the same way).
	if bool(Steam.isSteamRunning()):
		_dlc_owned = got
	return got


func _is_on(v) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	return false


## Puts paid-DLC unlocks back to what Steam says this account owns.
func guard_paid_dlc() -> void:
	var st = get_node_or_null("/root/Stats")
	if st == null:
		return
	var sd = st.get("save_data")
	if not (sd is Dictionary) or sd.is_empty():
		return
	var owned := _dlc_ownership()
	var fixed := []
	if not bool(owned.get("phoenix", false)):
		if _is_on(sd.get("phoenix_dlc", false)):
			sd["phoenix_dlc"] = false
			fixed.append("phoenix_dlc")
		var items = sd.get("items")
		if items is Dictionary and _is_on(items.get("dlc_door", false)):
			items["dlc_door"] = false
			fixed.append("items.dlc_door")
	if GUARD_GOLD_ARMOUR and not bool(owned.get("supporter", false)):
		var armors = sd.get("armors")
		if armors is Dictionary and _is_on(armors.get("gold", false)):
			armors["gold"] = false
			fixed.append("armors.gold")
	if not fixed.is_empty():
		_warn("Paid DLC this account doesn't own was locked again: " + ", ".join(PackedStringArray(fixed)))


# --- the modded HUD and the H key ---------------------------------------------
# One flag for every mod's on-screen readouts (TAS panel, Practice's speed
# readouts, practice/dev labels); the level editor hides them while editing.
# H toggles it, only with a mod that asks for it (flag "hud_toggle"). A mode can
# force it on (TAS recording: a movie can't be recorded with the frame counter
# hidden) or block H (the TAS movie picker); H also does nothing while a text
# field has the keyboard. Polled from _physics_process on an always-on node, so
# it also works while TAS playback has the game paused.
#
# Shown by default. H's choice is remembered in user://sf_hud.cfg (the modded
# save folder) and comes back the next time the game starts. Only H saves it:
# the level editor hiding the HUD while editing, or a TAS recording showing it,
# are temporary and don't change what was chosen.

const HUD_CFG := "user://sf_hud.cfg"
var hud_hidden := false:
	set(value):
		var changed: bool = value != hud_hidden
		hud_hidden = value
		if changed:
			hud_visibility_changed.emit(value)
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
	if _mode_says("hud_forced_on"):
		hud_hidden = false
		return
	if _mode_says("hud_key_blocked"):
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
		_reload_uncounted_progress()
		_assisted = false
		_mark_modded_title(cs)
		_on_scene_changed(cs)
	if not _save_loaded:
		var sl = get_node_or_null("/root/SaveAndLoad")
		if sl != null and sl.has_signal("save_loaded") and not sl.save_loaded.is_connected(_on_save_loaded):
			sl.save_loaded.connect(_on_save_loaded)
	if not _assisted and _assist_now():
		_assisted = true
	if _save_loaded and not _scene_didnt_count and not progress_counts():
		_scene_didnt_count = true


# --- report -----------------------------------------------------------------------

func _report_startup() -> void:
	if _boot == null or not _boot.has_method("mod_ready"):
		return
	_reported = true
	_boot.mod_ready(_report_info())


func _queue_report() -> void:
	if not _reported or _report_queued:
		return
	_report_queued = true
	_send_report.call_deferred()


func _send_report() -> void:
	_report_queued = false
	if _boot != null and _boot.has_method("mod_ready"):
		_boot.mod_ready(_report_info())


func _report_info() -> Dictionary:
	var info := {"modapi": VERSION, "api": API}
	info["steam_running"] = bool(Steam.isSteamRunning())
	info["steam_id"] = str(Steam.getSteamID())
	var gs = get_node_or_null("/root/GlobalSteam")
	if gs != null:
		info["global_steam_uses_gate"] = _script_chain_has(gs.get_script(), _boot.get("gate_script"))
		info["logged_in_id"] = str(gs.get("logged_in_id"))
	info["user_dir"] = OS.get_user_data_dir()
	info["registrations"] = _registrations.duplicate(true)
	info["warnings"] = _warnings.duplicate()
	info["tick_owner"] = _tick_owner_mod
	return info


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
