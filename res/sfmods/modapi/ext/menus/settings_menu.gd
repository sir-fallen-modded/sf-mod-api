# Mod API's link on res://menus/settings_menu.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://menus/settings_menu.gd"

func _ready():
	_tabs = [
		{"btn": general_button, "page": display_menu}, 
		{"btn": gameplay_button, "page": gameplay_menu}, 
	]

	# Mod API: multiplayer is off while modded, so the Online tab isn't registered.
	# (Hand-merged 2026-12-06 with the game's 3.000.009 _ready().)
	multiplayer_button.hide()
	_tabs.append_array([
		{"btn": sounds_button, "page": volume_menu}, 
		{"btn": keyboard_button, "page": keyboard_menu}, 
		{"btn": controller_button, "page": controller_menu}, 
	])



	for t in _tabs:
		var b = t["btn"]


		b.custom_minimum_size = Vector2(176, 84)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 28)
	tutorial_button.hide()
	credits_button.hide()
	back_button.hide()


	move_child($CenterContainer, get_child_count() - 1)


	$CenterContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$CenterContainer / VBoxContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wire_tab_focus()
