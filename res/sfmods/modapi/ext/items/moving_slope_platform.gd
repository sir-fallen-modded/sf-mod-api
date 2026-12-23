# Mod API's link on res://items/moving_slope_platform.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk docs/MAINTAINING.md).
extends "res://items/moving_slope_platform.gd"

const TASInputRecord = preload("res://sfmods/modapi/tas_actions.gd")

var _le_reverse := false    # CUSTOM BUILD: see _physics_process

func _ready():
	pivot = global_position
	_le_reverse = bool(get_meta("le_reverse", false))
	# CUSTOM BUILD: a platform placed with the level editor sits where it
	# starts (on its path), not in the middle of it, so the middle is worked
	# out from there. Only editor-placed platforms carry the meta; the game's
	# own levels are unchanged.
	if has_meta("le_on_path"):
		pivot -= Vector2(cos(TAU * phase_offset) * distance.x, 0.0)
	set_texture()
	# Mod API: the game's rule (unlocked after a reunion).
	reset_unlocked = stats.calc_total_reunions() > 0
	add_to_group("tas_moving_platform")

# CUSTOM BUILD: a style past the end of textures (the level editor used to
# offer all five moving platform styles; this platform has one picture) keeps
# the first picture instead of none, and doesn't stop _ready() half way.
func set_texture():
	sprite.texture = textures[clampi(int(texture_index), 0, textures.size() - 1)]

func _input(event):
	if ModAPI.input_active():
		return
	if (event.is_action("reset_platforms") || event.is_action("controller_reset_platforms")) and movable and reset_unlocked:
		time = 0.0

func _physics_process(delta):
	if ModAPI.input_active() and movable and ModAPI.action_just_pressed("reset_platforms"):
		time = 0.0
	# CUSTOM BUILD: le_reverse (level editor) runs the loop the other way.
	time = fposmod(time + (-1.0 if _le_reverse else 1.0) * delta / phase_time, 1.0)
	global_position = get_pos(time)
