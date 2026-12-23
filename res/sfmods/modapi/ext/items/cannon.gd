# Mod API's link on res://items/cannon.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk docs/MAINTAINING.md).
extends "res://items/cannon.gd"

# CUSTOM BUILD: set in the level editor. 0 = random, between the two numbers
# below (the game's own: 5 to 10 s, speed 40 to 60, picked once per cannon).
@export var shoot_every := 0.0    # seconds between shots

@export var ball_speed := 0.0     # cannonball speed

@export var shoot_min := 5.0      # random seconds between shots: from
@export var shoot_max := 10.0     #   to
@export var speed_min := 40       # random ball speed: from
@export var speed_max := 60       #   to

@export var jumpable_balls := false    # blue balls you can bounce off (cannon_ball.gd)

func _ready() -> void :
	sprite.frame = cannon_type
	sprite.flip_h = reversed_direction
	rng.seed = global_position.x + global_position.y
	# the game's draws, in its order: with the game's numbers, the same values
	cannon_timer.wait_time = rng.randf_range(shoot_min, shoot_max)
	cannon_speed = rng.randi_range(speed_min, speed_max)
	if shoot_every > 0.0:
		cannon_timer.wait_time = shoot_every
	if ball_speed > 0.0:
		cannon_speed = ball_speed
	cannon_timer.start()
	if reversed_direction:
		muzzle.position.x = -6

func fire_cannon():
	var new_cannon_ball = null
	# CUSTOM BUILD: in editor levels the ball goes into the level itself (so
	# it goes away with a quick Play level) and is freed once it leaves the
	# camera room it was fired in; it can be a jumpable one
	var lv = get_parent()
	while lv != null and not lv.has_method("_le_custom_path"):
		lv = lv.get_parent()
	if lv != null and (bool(lv.get("le_embedded")) or lv._le_custom_path()):
		new_cannon_ball = CANNON_BALL.instantiate()
		# CUSTOM BUILD: the game's cannon.gd preloads this scene, and the
		# loader installs cannon.gd's chain first, so the scene keeps the
		# game's cannonball script, without Mod API's (le_bounds,
		# le_make_jumpable): setting le_bounds then stopped this function
		# without a word in release builds. Mod API's script goes on here,
		# before the ball enters the tree.
		if not new_cannon_ball.has_method("le_make_jumpable"):
			new_cannon_ball.set_script(load("res://items/cannon_ball.gd"))
		lv.add_child(new_cannon_ball)
		new_cannon_ball.global_position = muzzle.global_position
		var box = _le_room_box(lv, muzzle.global_position)
		if box is Rect2:
			new_cannon_ball.le_bounds = box
		if jumpable_balls:
			new_cannon_ball.le_make_jumpable()
	else:
		new_cannon_ball = utils.instantiate_scene_on_world(CANNON_BALL, muzzle.global_position)
	# CUSTOM BUILD: the level editor frees these when quick Play stops
	new_cannon_ball.add_to_group("le_cannon_ball")


	new_cannon_ball.rotation = rotation
	new_cannon_ball.set_cannon_ball_type(cannon_type)
	new_cannon_ball.speed = cannon_speed
	if reversed_direction:
		new_cannon_ball.speed *= -1
		new_cannon_ball.scale.x = -1
	# CUSTOM BUILD: a bigger cannon fires bigger balls (its hit box scales too)
	var gs := global_scale.abs()
	if not is_equal_approx(gs.x, 1.0) or not is_equal_approx(gs.y, 1.0):
		new_cannon_ball.scale = Vector2(gs.x * new_cannon_ball.scale.x, gs.y)

# CUSTOM BUILD: the box (world space) of the camera room at pos in an editor
# level: the one it's in, else the nearest (the level editor's le_runtime
# knows the rooms); with no rooms, the level's camera area.
func _le_room_box(lv: Node, pos: Vector2) -> Variant:
	var rt = lv.get_node_or_null("le_runtime")
	if rt != null and rt.has_method("room_at"):
		var r = rt.room_at(pos)
		if r == null and rt.has_method("nearest_room"):
			r = rt.nearest_room(pos)
		if r is Control:
			return Rect2(r.global_position, r.size)
	var cl = lv.get("camera_limits")
	if cl is Control:
		return Rect2(cl.global_position, cl.size)
	return null
