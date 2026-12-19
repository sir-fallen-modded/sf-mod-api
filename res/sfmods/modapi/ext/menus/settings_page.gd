# Mod API's link on res://menus/settings_page.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/settings_page.gd"



# Mod API: rows a mod adds to this page with ModAPI.add_settings(page_id, owner, specs).
# The game's rows read and write Utils; a mod's rows read and write the mod's own
# object (spec["owner"]), which saves them itself.
func _specs() -> Array:
	var s: Array = super()
	s.append_array(ModAPI.settings_rows(page_id))
	return s

func _build_row(grid: GridContainer, spec: Dictionary) -> Control:
	var obj = spec.get("owner")
	if obj == null:
		return super(grid, spec)
	# The game's label, then the control with the owner's value.
	var label: = Label.new()
	label.text = str(spec["label"])
	label.custom_minimum_size = Vector2(LABEL_W, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_FILL
	label.add_theme_font_size_override("font_size", LABEL_FONT)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	grid.add_child(label)
	var key: String = str(spec["key"])
	match str(spec["type"]):
		"toggle":
			var cb: = CheckButton.new()
			cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cb.button_pressed = bool(obj.get(key))
			cb.toggled.connect(func(v): _apply(key, v))
			grid.add_child(cb)
			return cb
		"option":
			var ob: = OptionButton.new()
			ob.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ob.alignment = HORIZONTAL_ALIGNMENT_CENTER
			# The menu theme's 72 px is far bigger than the rows' labels: a mod's
			# dropdown (and its list) uses their size.
			ob.add_theme_font_size_override("font_size", LABEL_FONT)
			ob.get_popup().add_theme_font_size_override("font_size", LABEL_FONT)
			for it in spec["items"]:
				ob.add_item(str(it))
			ob.selected = int(obj.get(key))
			ob.item_selected.connect(func(idx): _apply(key, idx))
			grid.add_child(ob)
			return ob
	return null

func _apply(key: String, value) -> void :
	var obj = ModAPI.settings_owner(key)
	if obj == null:
		super(key, value)
		return
	obj.set(key, value)
	if obj.has_method("settings_changed"):
		obj.settings_changed()
