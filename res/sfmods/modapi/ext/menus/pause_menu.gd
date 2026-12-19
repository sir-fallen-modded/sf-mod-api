# Mod API's link on res://menus/pause_menu.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/pause_menu.gd"

# CUSTOM BUILD: level editor entry points (res://level_editor/).
#
# "Level Editor" opens the level select screen. "Back to Editor" is added at the
# top of the menu while you are playing a level the editor launched (it records
# that level's path in the "le_playtest" meta) and reopens it for editing.
#
# The editor scripts are loaded by path at press time, never preloaded, so a
# problem in them can't stop the pause menu (and with it every level) loading.
var _back_to_editor_button: Button = null

func _ready():


	restart_button.show()



	return_button.text = "Exit Level"
	_build_guide()
	_build_confirm_popup()
	_build_back_to_editor_button()
	_sf_add_mod_buttons()
	visible = false

func change_pause():
	self.paused = !paused
	# Mod API: overlays mods draw in the screen corners hide while this is open
	# (ModAPI.pause_menu_open).
	ModAPI.pause_menu_open = paused
	if paused:
		_update_multiplayer_buttons()
		_update_set_portal_button()
		_update_return_button()
		_update_back_to_editor_button()
		_update_currency_list()
		_update_player_list()
		_update_guide()
		_sf_update_mod_buttons()
		_sf_fit_buttons()
		# Mod API: mods hear the pause menu opened (ModAPI.pause_menu_opened).
		ModAPI.pause_menu_opened.emit(self)


		if _freeze:
			settings_button.grab_focus()
		else:
			release_focus()
	else:
		release_focus()
		_freeze = true

func _update_multiplayer_buttons():
	# Mod API: multiplayer is off while modded, so both entries stay hidden.
	multiplayer_button.hide()
	leave_multiplayer_button.hide()

func _build_back_to_editor_button() -> void:
	# Copy the look of an existing menu button (this script has no variable for
	# the resume button, so look it up; fall back to Settings).
	var like = get_node_or_null("buttons/resume_button")
	if not (like is Button):
		like = settings_button
	var b: Button = like.duplicate(0)
	b.name = "back_to_editor_button"
	b.text = "Back to Editor"
	b.visible = false
	b.pressed.connect(_on_back_to_editor_pressed)
	$buttons.add_child(b)
	$buttons.move_child(b, 0)
	_back_to_editor_button = b

func _update_back_to_editor_button() -> void:
	if _back_to_editor_button == null:
		return
	var lvl = get_tree().current_scene
	var here: String = str(lvl.scene_file_path) if lvl != null else ""
	# a public level played from the level select's Public levels tab goes back
	# there instead
	if here.begins_with("user://le_cache/"):
		_back_to_editor_button.text = "Back to Public levels"
		_back_to_editor_button.visible = true
		return
	_back_to_editor_button.text = "Back to Editor"
	_back_to_editor_button.visible = here != "" and str(Engine.get_meta("le_playtest", "")) == here

func _leave_for_editor(scene_path: String, script_path: String) -> void:
	@warning_ignore("narrowing_conversion")
	Sounds.play_sfx("click", randf_range(0.8, 1.2), -10)
	# If the script doesn't compile, stay in the game instead of switching to a
	# scene with no script (a black screen with no input).
	var scr = load(script_path)
	if scr == null or not scr.can_instantiate():
		push_error("Level editor script failed to load; see the errors above.")
		return
	# Mod API: TAS, practice and the other modes stand down (ModAPI.stop_modes).
	ModAPI.stop_modes()
	change_pause()
	get_tree().change_scene_to_file(scene_path)

func _on_level_editor_button_pressed():
	var lvl = get_tree().current_scene
	var here: String = str(lvl.scene_file_path) if lvl != null else ""
	# "Back to game" on the level select screen returns here, unless this is an
	# editor playtest (then it keeps wherever you originally came from).
	if here != str(Engine.get_meta("le_playtest", "")):
		Engine.set_meta("le_return", here)
	Engine.set_meta("le_open", "")
	_leave_for_editor("res://level_editor/level_select.tscn", "res://level_editor/level_select.gd")

func _on_back_to_editor_pressed():
	var lvl = get_tree().current_scene
	if lvl != null and str(lvl.scene_file_path).begins_with("user://le_cache/"):
		Engine.set_meta("le_select_tab", 2)
		Engine.set_meta("le_open", "")
		_leave_for_editor("res://level_editor/level_select.tscn", "res://level_editor/level_select.gd")
		return
	Engine.set_meta("le_open", str(lvl.scene_file_path) if lvl != null else "")
	_leave_for_editor("res://level_editor/level_editor.tscn", "res://level_editor/level_editor.gd")

# Mod API: the buttons mods add with ModAPI.add_pause_button(mod_id, label,
# callable, order, shown), made here next to Customization in their order, then
# Mod API's "Mods" button last. (The fork had TAS and Level Editor buttons in
# pause_menu.tscn; those mods now add theirs through the SF API.)
var _sf_mod_buttons: Array = []

func _sf_add_mod_buttons() -> void:
	var after = customization_button
	if after == null:
		return
	var i: = 0
	for e in ModAPI.pause_buttons():
		var bname: = "sf_pause_%s_%d" % [str(e["mod"]), i]
		i += 1
		if after.get_parent().get_node_or_null(bname) != null:
			continue
		var b = after.duplicate(14)
		b.name = bname
		b.text = str(e["label"])
		b.show()
		after.add_sibling(b)
		b.pressed.connect(_on_sf_pause_button_pressed.bind(e["callable"]))
		_sf_mod_buttons.append([b, e.get("shown", Callable())])
		after = b
	_sf_add_mods_menu(after)

# A callable that takes one argument gets this pause menu (to close it: change_pause()).
func _on_sf_pause_button_pressed(c: Callable) -> void:
	if not c.is_valid():
		return
	if c.get_argument_count() >= 1:
		c.call(self)
	else:
		c.call()

# Mod API: "Mods" opens the pages that say what each active mod does and its keys
# (res://sfmods/modapi/mods_menu.gd). The script is loaded by path here, never
# preloaded, so a problem in it can't stop the pause menu loading.
var _sf_mods_button = null
var _sf_mods_menu = null

func _sf_add_mods_menu(after) -> void:
	if after.get_parent().get_node_or_null("mods_button") != null:
		return
	var scr = load("res://sfmods/modapi/mods_menu.gd")
	if scr == null or not scr.can_instantiate():
		push_error("Mod API's Mods menu failed to load; see the errors above.")
		return
	var b = after.duplicate(14)
	b.name = "mods_button"
	b.text = "Mods"
	b.show()
	after.add_sibling(b)
	b.pressed.connect(_on_sf_mods_button_pressed)
	_sf_mods_button = b
	var menu = scr.new()
	menu.name = "sf_mods_menu"
	menu.visible = false
	add_child(menu)
	# Under the fade, like the Settings menu. The Helpful Guide panel is drawn
	# later than both, so the page hides it while it is open.
	move_child(menu, transition.get_index())
	menu.hide_while_open = [_guide_panel]
	menu.setup(ModAPI.active_mods())
	menu.closed.connect(_on_sf_mods_menu_closed)
	_sf_mods_menu = menu

func _on_sf_mods_button_pressed() -> void:
	if _sf_mods_menu == null or _sf_mods_menu.visible:
		return
	@warning_ignore("narrowing_conversion")
	Sounds.play_sfx("click", randf_range(0.8, 1.2), -10)
	transition.fade_out()
	await get_tree().create_timer(stats.transition_time).timeout
	if paused:
		_sf_mods_menu.open()
	transition.fade_in()

func _on_sf_mods_menu_closed() -> void:
	transition.fade_out()
	await get_tree().create_timer(stats.transition_time).timeout
	_sf_mods_menu.hide()
	if _sf_mods_button != null:
		_sf_mods_button.grab_focus()
	transition.fade_in()

# Mod API: a mod's button shows only while its "shown" callable (if it gave one)
# says so, checked each time the menu opens.
func _sf_update_mod_buttons() -> void:
	for pair in _sf_mod_buttons:
		var shown: Callable = pair[1]
		if is_instance_valid(pair[0]):
			pair[0].visible = not shown.is_valid() or bool(shown.call())

# Mod API: mods' buttons make the list longer. When it would reach the Helpful
# Guide box (bottom left), the buttons move closer together; if that is still
# not enough, the box moves to the bottom right corner. Measured a frame
# later, once both have their new sizes.
func _sf_fit_buttons() -> void:
	await get_tree().process_frame
	var box = get_node_or_null("buttons")
	if not paused or not (box is BoxContainer) or _guide_panel == null:
		return
	var n: = 0
	for c in box.get_children():
		if c is Control and c.visible:
			n += 1
	var gaps: float = maxf(n - 1, 0)
	var sep_now: float = box.get_theme_constant("separation")
	var base: float = box.get_combined_minimum_size().y - sep_now * gaps
	# the box sits 40 px above the bottom and is as tall as its contents
	var guide_top: float = get_global_rect().end.y - 40.0 - _guide_panel.get_combined_minimum_size().y
	var room: float = guide_top - 12.0 - box.global_position.y
	var sep: = 12 if base + 12.0 * gaps <= room else 0
	box.add_theme_constant_override("separation", sep)
	var right: bool = base > room
	_guide_panel.anchor_left = 1.0 if right else 0.0
	_guide_panel.anchor_right = _guide_panel.anchor_left
	_guide_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	_guide_panel.offset_left = -40.0 if right else 40.0
	_guide_panel.offset_right = _guide_panel.offset_left
