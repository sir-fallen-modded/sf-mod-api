# Mod API's link on res://items/cannon.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/cannon.gd"

# CUSTOM BUILD: set in the level editor. 0 keeps the game's own random value.
@export var shoot_every := 0.0    # seconds between shots (game: 5 to 10, random)

@export var ball_speed := 0.0     # cannonball speed (game: 40 to 60, random)

@export var jumpable_balls := false    # blue balls you can bounce off (cannon_ball.gd)

func _ready() -> void :
	sprite.frame = cannon_type
	sprite.flip_h = reversed_direction
	rng.seed = global_position.x + global_position.y
	cannon_timer.wait_time = rng.randf_range(5, 10)
	cannon_speed = rng.randi_range(40, 60)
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
	# it goes away with a quick Play level) and is freed outside the camera
	# area; it can be a jumpable one
	var lv = get_parent()
	while lv != null and not lv.has_method("_le_custom_path"):
		lv = lv.get_parent()
	if lv != null and (bool(lv.get("le_embedded")) or lv._le_custom_path()):
		new_cannon_ball = CANNON_BALL.instantiate()
		lv.add_child(new_cannon_ball)
		new_cannon_ball.global_position = muzzle.global_position
		var cl = lv.get("camera_limits")
		if cl is Control:
			new_cannon_ball.le_bounds = Rect2(cl.global_position, cl.size)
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
