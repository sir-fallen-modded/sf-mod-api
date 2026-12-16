extends Control
## Mod API: the pause menu's Mods pages. Mod API's pause menu extension adds a "Mods"
## button, makes one of these as a child of the pause menu and calls setup().
##
##   list page    one button per active mod (hidden ones, such as Mod API, left out)
##   mod page     what the mod does and its keys
##
## The text comes from each mod's own manifest.json:
##
##   "help": {
##     "about": "One paragraph." | ["One paragraph.", "Another."],
##     "keys": [ { "title": "Optional heading", "rows": [ ["T", "What T does"], ... ] } ]
##   }
##
## A mod with no "help" gets its "description". Same background, font and button
## colours as the game's Settings menu. Built in code: Mod API ships no scenes.

signal closed

const MENU_THEME := "res://menus/menu_theme.tres"
const MENU_BACKGROUND := "res://menus/menu_background.tscn"
const HOVER := Color(0.082353, 0.494118, 0.831373)       # the menus' hover blue
const SOFT := Color(0.75, 0.82, 0.95)
const HEADING := Color(1.0, 0.83, 0.45)                  # group headings on a mod's page (Practice mode, Dev mode, HUD)
const STEAM_NOTE := "Steam achievements and leaderboard uploads are off while you play with mods."
const NO_MODS := "No mods are on. Turn mods on in the Sir Fallen Mod Manager."
const SCROLL_STEP := 80

## false while the pause menu is fading this page in or out
var active := false
## pause menu nodes that would draw over this page (its Helpful Guide panel)
var hide_while_open: Array = []

var _mods: Array = []
var _title: Label
var _note: Label
var _list_page: VBoxContainer
var _mod_page: VBoxContainer
var _mod_scroll: ScrollContainer
var _mod_box: VBoxContainer
var _mod_back: Button
var _focus_after_back: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP      # no clicks through to the pause buttons
	if ResourceLoader.exists(MENU_THEME):
		theme = load(MENU_THEME)
	if ResourceLoader.exists(MENU_BACKGROUND):
		var bg = load(MENU_BACKGROUND).instantiate()
		if bg is Control:
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	else:
		var flat := ColorRect.new()
		flat.color = Color(0.31, 0.353, 0.392)
		flat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(flat)

	_title = _label("Mods", 96, Color.WHITE, 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 30
	_title.offset_bottom = 150
	add_child(_title)

	_note = _label(STEAM_NOTE, 24, SOFT, 8)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_note.offset_left = 200
	_note.offset_right = -200
	_note.offset_top = 150
	_note.offset_bottom = 200
	add_child(_note)

	# the mod buttons: centred on the screen (same space above and below)
	_list_page = _column()
	_list_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_list_page.offset_top = 220
	_list_page.offset_bottom = -220
	add_child(_list_page)

	_mod_page = _column()
	_mod_page.visible = false
	add_child(_mod_page)
	_mod_scroll = ScrollContainer.new()
	_mod_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mod_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mod_page.add_child(_mod_scroll)
	_mod_box = VBoxContainer.new()
	_mod_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mod_box.add_theme_constant_override("separation", 10)
	_mod_scroll.add_child(_mod_box)
	_mod_back = _button("Back", 40)
	_mod_back.pressed.connect(_back)
	_mod_page.add_child(_mod_back)
	_chain_focus([_mod_back])

	# The pause menu can close under this page (a level restart, the TAS menu):
	# don't still be open the next time it is shown.
	var parent = get_parent()
	if parent is CanvasItem:
		parent.visibility_changed.connect(_on_parent_visibility_changed)


## mods: the active mods' manifests, in load order.
func setup(mods: Array) -> void:
	_mods = []
	for m in mods:
		if m is Dictionary and not bool(m.get("hidden", false)):
			_mods.append(m)
	for c in _list_page.get_children():
		_list_page.remove_child(c)
		c.queue_free()
	# Kept in the order given: code mods in load order, then resource packs
	# (highest priority first). A pack has no help, so its page shows its description.
	var buttons: Array = []
	for m in _mods:
		var label := _mod_name(m)
		if str(m.get("type", "code")) == "pack":
			label += " (pack)"
		var b := _button(label, 48)
		b.pressed.connect(_show_mod.bind(m, b))
		_list_page.add_child(b)
		buttons.append(b)
	if _mods.is_empty():
		var none := _label(NO_MODS, 30, Color.WHITE, 8)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list_page.add_child(none)
	_list_page.add_child(_gap(64))   # Back sits apart from the mod buttons
	var back := _button("Back", 40)
	back.pressed.connect(_back)
	_list_page.add_child(back)
	buttons.append(back)
	_chain_focus(buttons)


func open() -> void:
	_show_list(null)
	show()
	active = true


func _process(_delta: float) -> void:
	if not visible:
		return
	for n in hide_while_open:
		if is_instance_valid(n) and n is CanvasItem:
			n.visible = false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var is_b: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B
	if event.is_action("pause") or is_b:
		# Swallowed, press and release, for as long as this page is on screen:
		# otherwise the pause menu underneath takes it and unpauses.
		get_viewport().set_input_as_handled()
		if active and event.is_pressed() and not event.is_echo():
			_back()
		return
	if active and _mod_page.visible:
		if event.is_action_pressed("ui_down", true):
			_mod_scroll.scroll_vertical += SCROLL_STEP
		elif event.is_action_pressed("ui_up", true):
			_mod_scroll.scroll_vertical -= SCROLL_STEP


func _back() -> void:
	_click()
	if _mod_page.visible:
		_show_list(_focus_after_back)
		return
	active = false
	closed.emit()


func _on_parent_visibility_changed() -> void:
	var parent = get_parent()
	if parent is CanvasItem and not parent.visible:
		active = false
		hide()


# --- pages --------------------------------------------------------------------

func _show_list(focus: Control) -> void:
	_title.text = "Mods"
	_mod_page.hide()
	_list_page.show()
	_note.show()
	if focus == null or not is_instance_valid(focus):
		focus = _first_button(_list_page)
	if focus != null:
		focus.grab_focus.call_deferred()


func _show_mod(m: Dictionary, from: Control) -> void:
	_click()
	_focus_after_back = from
	for c in _mod_box.get_children():
		_mod_box.remove_child(c)
		c.queue_free()
	_title.text = _mod_name(m)

	var help = m.get("help", {})
	if not (help is Dictionary):
		help = {}
	var about = help.get("about", m.get("description", ""))
	if not (about is Array):
		about = [about]
	for para in about:
		if str(para).strip_edges() != "":
			_mod_box.add_child(_wrapped(str(para), 28, Color.WHITE))

	var groups = help.get("keys", [])
	if groups is Array:
		for g in groups:
			if not (g is Dictionary):
				continue
			_mod_box.add_child(_gap(22))
			var heading := str(g.get("title", "")).strip_edges()
			_mod_box.add_child(_label(heading if heading != "" else "Keys", 40, HEADING, 10))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override("h_separation", 36)
			grid.add_theme_constant_override("v_separation", 6)
			var rows = g.get("rows", [])
			if rows is Array:
				for row in rows:
					if not (row is Array) or row.size() < 2:
						continue
					var key := _label(str(row[0]), 28, SOFT, 8)
					key.custom_minimum_size = Vector2(250, 0)
					key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
					grid.add_child(key)
					grid.add_child(_wrapped(str(row[1]), 28, Color.WHITE))
			_mod_box.add_child(grid)

	var version := str(m.get("version", ""))
	if version != "":
		_mod_box.add_child(_gap(14))
		_mod_box.add_child(_label("Version " + version, 22, SOFT, 6))

	_list_page.hide()
	_note.hide()
	_mod_page.show()
	_mod_scroll.set_deferred("scroll_vertical", 0)
	_mod_back.grab_focus.call_deferred()


# --- pieces -------------------------------------------------------------------

func _mod_name(m: Dictionary) -> String:
	return str(m.get("name", m.get("id", "")))


## A centred column under the title, 1200 wide.
func _column() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.anchor_left = 0.5
	v.anchor_right = 0.5
	v.anchor_top = 0.0
	v.anchor_bottom = 1.0
	v.offset_left = -600
	v.offset_right = 600
	v.offset_top = 180
	v.offset_bottom = -50
	v.add_theme_constant_override("separation", 12)
	return v


func _gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _label(text: String, font_size: int, colour: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _wrapped(text: String, font_size: int, colour: Color) -> Label:
	var l := _label(text, font_size, colour, 8)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Text-only, like the pause and settings buttons: white, blue on hover or focus.
func _button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", HOVER)
	b.add_theme_color_override("font_hover_color", HOVER)
	b.add_theme_color_override("font_pressed_color", Color(0.87451, 0.87451, 0.87451))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.698039, 0.698039, 0.698039))
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 12)
	for state in ["normal", "pressed", "hover", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return b


## Up and down walk the given buttons and wrap; left and right stay put. Without
## this, focus can jump to a pause menu button underneath this page.
func _chain_focus(buttons: Array) -> void:
	var n := buttons.size()
	for i in n:
		var b: Control = buttons[i]
		var prev: Control = buttons[(i - 1 + n) % n]
		var next: Control = buttons[(i + 1) % n]
		b.focus_neighbor_left = NodePath(".")
		b.focus_neighbor_right = NodePath(".")
		b.focus_neighbor_top = b.get_path_to(prev)
		b.focus_neighbor_bottom = b.get_path_to(next)
		b.focus_previous = b.get_path_to(prev)
		b.focus_next = b.get_path_to(next)


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button:
			return c as Button
	return null


func _click() -> void:
	var sounds = get_node_or_null("/root/Sounds")
	if sounds != null and sounds.has_method("play_sfx"):
		sounds.play_sfx("click", randf_range(0.8, 1.2), -10)
