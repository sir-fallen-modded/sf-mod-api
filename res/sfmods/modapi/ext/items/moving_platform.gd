# Mod API's link on res://items/moving_platform.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/moving_platform.gd"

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
	# CUSTOM BUILD: turned on its side (level editor), a moving platform is a
	# solid wall the knight can slide on, not a one-way ledge.
	if has_meta("le_on_path") and absf(sin(rotation)) > 0.5:
		var cs = get_node_or_null("CollisionShape2D")
		if cs is CollisionShape2D:
			cs.one_way_collision = false
	# CUSTOM BUILD: turned upside down (level editor), it stays a ledge you
	# jump up through and stand on, as when upright: the one-way side follows
	# the shape's rotation, so the shape is turned back the right way up.
	elif has_meta("le_on_path") and cos(rotation) < -0.5:
		var cs2 = get_node_or_null("CollisionShape2D")
		if cs2 is CollisionShape2D:
			cs2.rotation = PI
	set_texture()
	# Mod API: the game's rule (unlocked after a reunion).
	reset_unlocked = stats.calc_total_reunions() > 0
	add_to_group("tas_moving_platform")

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
