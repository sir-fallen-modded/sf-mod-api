# Mod API's link on res://items/spring.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/spring.gd"

# CUSTOM BUILD (0.3.2): a moving spring (level editor), on a path like a
# moving platform's (moving_platform.gd), in place of the game's separate
# pumpkin spring. Turning the spring turns it, not its path. Off (all of
# the game's own springs) it stays where it is, as before.
@export var moving := false

@export var distance: Vector2

@export var phase_time: float = 6.0

@export_range(0.0, 1.0) var phase_offset: float

var _le_pivot := Vector2.ZERO

var _le_time := 0.0

var _le_reverse := false

var le_body_mode := false

func _ready():
	add_to_group("springs")
	# CUSTOM BUILD (0.3.2): see moving. Placed with the editor ("le_on_path")
	# it sits on its path where it starts, as a moving platform does.
	set_physics_process(moving)
	if moving:
		_le_pivot = global_position
		if has_meta("le_on_path"):
			_le_pivot -= Vector2(cos(TAU * phase_offset) * distance.x, 0.0)
		_le_reverse = bool(get_meta("le_reverse", false))
	if halloween:
		sprite_2d.hide()
		halloween_sprite.show()
		infinite = true
		max_health = 1
		health = 1
	else:
		sprite_2d.texture = sprites[min(health - 1, 2)]
	# CUSTOM BUILD: a turned spring (level editor) launches the knight the way
	# it faces, as soon as any part of the knight touches it. The knight's
	# stomp hit box only covers its feet, so a spring on a ceiling or wall
	# would only fire once the knight was already inside it. Upright springs,
	# i.e. all of the game's own, are untouched, in editor levels too
	# (0.2.6): they bounce only a knight landing on them, as in the game; one
	# walked into from the side lets the knight stand in it.
	if absf(wrapf(global_rotation, -PI, PI)) > 0.05:
		le_body_mode = true
		collision_mask |= 2    # the knight's layer
		body_entered.connect(_le_on_body_entered)

# CUSTOM BUILD (0.3.2): a moving spring's path (moving_platform.gd's get_pos).
func _physics_process(delta):
	if not moving or phase_time <= 0.0:
		return
	_le_time = fposmod(_le_time + (-1.0 if _le_reverse else 1.0) * delta / phase_time, 1.0)
	global_position = Vector2(_le_pivot.x + cos(TAU * (_le_time + phase_offset)) * distance.x,
		_le_pivot.y + sin(TAU * _le_time) * distance.y)

# CUSTOM BUILD: see _ready.
func _le_on_body_entered(body) -> void:

	if visible and body.has_method("_le_aimed_spring"):
		body._le_aimed_spring(self)

# CUSTOM BUILD: called by PracticeMode's instant respawn so a spring you already
# broke is available again immediately instead of after its refill timer.
func reset_spring():
	timer.stop()
	_on_timer_timeout()
