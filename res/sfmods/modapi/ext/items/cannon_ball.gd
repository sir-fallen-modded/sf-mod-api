# Mod API's link on res://items/cannon_ball.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/cannon_ball.gd"

# CUSTOM BUILD: in editor levels a ball is freed once it is well outside the
# level's camera area (it has no on-screen check of its own, so it flew on
# forever, even after quick Play stopped).
var le_bounds = null    # Rect2, world space

func _physics_process(delta: float) -> void:
	super(delta)
	if le_bounds is Rect2 and not le_bounds.grow(64.0).has_point(global_position):
		queue_free()

# CUSTOM BUILD: a "jumpable" ball (cannon setting) is blue, doesn't hurt, and
# the knight can bounce off its top like a spring (le_ball_top.gd).
func le_make_jumpable() -> void:
	sprite_2d.modulate = Color(0.35, 0.6, 1.0)
	var hb = get_node_or_null("hit_box")
	if hb is Area2D:
		hb.collision_mask &= ~4    # not the knight's hurt box any more
	var top := Area2D.new()
	top.set_script(load("res://items/le_ball_top.gd"))
	top.collision_layer = 16       # what the knight's feet look for
	top.collision_mask = 0
	top.monitoring = false
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 5.0
	cs.shape = sh
	top.add_child(cs)
	add_child(top)
