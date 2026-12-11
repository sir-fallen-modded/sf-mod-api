extends RefCounted
## Core, hand-written: the bridge for mods made for sf_api 1 (the friends test).
##
## Those mods don't register with the SF API; Core's old code read their
## autoloads (TASManager, PracticeMode, SFUncappedFps) directly. SFCore loads
## this file only when a v1 code mod is on, and registers each known v1 mod's
## autoload through the same API a v2 mod uses. That keeps them working until
## each mod is moved to the SF API (Wave 2), and tests the API on the way.
##
## Delete this file (and SFCore.V1_BRIDGE) once no v1 mod is in use.

const SUBTICK := "res://sfmods/core/subtick.gd"


## core: SFCore. Keep this object alive (SFCore holds it): the pause button's
## callable points at it.
func install(core) -> void:
	for m in core.active_mods():
		if int(m.get("manifest", 1)) >= 2 or str(m.get("type", "code")) != "code":
			continue
		match str(m.get("id", "")):
			"tas":
				var tas = core.get_node_or_null("/root/TASManager")
				if tas != null and "enabled" in tas:
					var t := V1Tas.new()
					t.tas = tas
					core.register_input_provider("tas", t)
					core.register_mode("tas", t)
					if tas.has_method("open_tas_menu"):
						core.add_pause_button("tas", "TAS", t.open_menu, 0)
			"practice":
				var pm = core.get_node_or_null("/root/PracticeMode")
				if pm != null and "enabled" in pm:
					var p := V1Practice.new()
					p.pm = pm
					core.register_mode("practice", p)
					if pm.has_method("apply_to_respawn"):
						core.register_respawn_handler("practice", p)
			"uncapped_fps":
				var uf = core.get_node_or_null("/root/SFUncappedFps")
				var engine = load(SUBTICK) if ResourceLoader.exists(SUBTICK) else null
				if uf != null and uf.has_method("active") and engine != null:
					var o := V1TickOwner.new()
					o.ufps = uf
					o.engine_script = engine
					core._set_tick_owner("uncapped_fps", o)
			"level_editor":
				# Core's pause menu link has the level editor's entry point itself.
				core.add_pause_button("level_editor", "Level Editor", _open_level_editor, 1)


func _open_level_editor(menu) -> void:
	if menu != null and menu.has_method("_on_level_editor_button_pressed"):
		menu._on_level_editor_button_pressed()


## TAS Tools 1.x: TASManager is both the input provider and the mode.
class V1Tas extends RefCounted:
	const A = preload("res://sfmods/core/tas_actions.gd")
	const NAMES := {
		"left": A.Actions.LEFT, "right": A.Actions.RIGHT,
		"down": A.Actions.DOWN, "jump": A.Actions.JUMP,
		"pause": A.Actions.PAUSE, "action": A.Actions.ACTION,
		"reset_level": A.Actions.RESET_LEVEL, "reset_platforms": A.Actions.RESET_PLATFORMS,
	}
	const PLAYBACK := 1
	const RECORD := 2
	var tas

	func input_active() -> bool:
		return bool(tas.enabled)

	func input_locks_keyboard() -> bool:
		return bool(tas.enabled) and int(tas.mode) == PLAYBACK

	func action_down(action: String):
		return tas.get_action(NAMES[action]) if NAMES.has(action) else null

	func action_just_pressed(action: String):
		return tas.get_pressed(NAMES[action]) if NAMES.has(action) else null

	func action_just_released(action: String):
		return tas.get_released(NAMES[action]) if NAMES.has(action) else null

	func axis(neg: String, pos: String):
		if NAMES.has(neg) and NAMES.has(pos):
			return tas.get_axis(NAMES[neg], NAMES[pos])
		return null

	func suppress_visual_tweens() -> bool:
		return bool(tas.enabled) and int(tas.mode) == RECORD

	func mode_active() -> bool:
		return bool(tas.enabled)

	func stop_mode() -> void:
		if bool(tas.enabled) and tas.has_method("_disable"):
			tas._disable()

	func hud_forced_on() -> bool:
		return int(tas.mode) == RECORD

	func hud_key_blocked() -> bool:
		return tas.get("_picker_active") == true or tas.get("_naming_active") == true

	# The pause menu's TAS button: close the pause menu first, since
	# open_tas_menu() drives its own pause state.
	func open_menu(menu) -> void:
		var sounds = tas.get_node_or_null("/root/Sounds")
		if sounds != null:
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("click", randf_range(0.8, 1.2), -10)
		if menu != null and menu.has_method("change_pause"):
			menu.change_pause()
		tas.open_tas_menu()


## Practice 1.x: PracticeMode is a mode and places the knight on a respawn.
class V1Practice extends RefCounted:
	var pm

	func mode_active() -> bool:
		return bool(pm.enabled)

	func place_on_respawn(_level, player, camera) -> bool:
		return bool(pm.apply_to_respawn(player, camera))


## Uncapped FPS 1.x: Core's sub-tick engine (subtick.gd) runs the player's tick
## while SFUncappedFps.active(), one engine per player, made the first time.
class V1TickOwner extends RefCounted:
	var ufps
	var engine_script
	var _engines := {}      # player instance id -> engine

	func _engine(p, make: bool):
		var id: int = p.get_instance_id()
		if not _engines.has(id) and make:
			for k in _engines.keys():
				if not is_instance_valid(_engines[k].p):
					_engines.erase(k)
			_engines[id] = engine_script.new(p)
		return _engines.get(id)

	func tick_active(_p) -> bool:
		return bool(ufps.active())

	func player_tick(p, delta: float) -> void:
		_engine(p, true).step(delta)

	func player_tick_leave(p) -> void:
		var e = _engine(p, false)
		if e != null:
			e.leave()

	func start_timer(p, t: Timer) -> bool:
		var e = _engine(p, false)
		if e == null:
			return false
		e.start_timer(t)
		return true

	func bonus_left(p, t: Timer):
		var e = _engine(p, false)
		if e != null and e.on:
			return e.bonus_left(t)
		return null

	func action_just_pressed(p, action: String):
		var e = _engine(p, false)
		if e != null and e.on:
			return e.just_pressed(action)
		return null

	func action_just_released(p, action: String):
		var e = _engine(p, false)
		if e != null and e.on:
			return e.just_released(action)
		return null

	func tick_mult() -> int:
		return int(ufps.tick_mult())

	func render_save_threshold() -> int:
		return int(ufps.render_save_threshold())
