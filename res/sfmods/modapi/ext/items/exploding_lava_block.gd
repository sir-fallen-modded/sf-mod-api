# Mod API's link on res://items/exploding_lava_block.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/exploding_lava_block.gd"

# CUSTOM BUILD: set in the level editor: the time between standing on it and
# the explosion. It starts at the game's own fuse (0.5 s: its "play"
# animation, 8 frames at 16 per second); any other number is used instead,
# and 0 explodes the moment the knight touches it. (custom_fuse is only kept
# so levels from before still load; it used to switch the number on.)
@export var custom_fuse := false

@export var fuse_seconds := 0.5

var _le_busy := false

# the game's own fuse in seconds (the editor starts a custom one from this)
func game_fuse() -> float:
	var spr = get_node_or_null("AnimatedSprite2D")
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation("play"):
		return 1.0
	var sf = spr.sprite_frames
	var total := 0.0
	for i in sf.get_frame_count("play"):
		total += sf.get_frame_duration("play", i)
	return total / maxf(0.01, sf.get_animation_speed("play"))

# CUSTOM BUILD: the fuse differs from the game's own
func _le_custom() -> bool:
	return custom_fuse or not is_equal_approx(fuse_seconds, game_fuse())

@warning_ignore("unused_parameter")
func _on_player_sense_body_entered(body):
	if animated_sprite_2d.animation == "play" or _le_busy:
		return
	elif _le_custom() and fuse_seconds <= 0.0:
		# CUSTOM BUILD: no fuse at all
		_le_busy = true
		explode()
		await get_tree().create_timer(0.4).timeout
		_le_busy = false
	else:
		# CUSTOM BUILD: a set fuse speeds up or slows down the animation
		# whose end is the explosion
		if _le_custom() and fuse_seconds > 0.0:
			animated_sprite_2d.speed_scale = game_fuse() / fuse_seconds

		animated_sprite_2d.play("play")
		var tween = get_tree().create_tween()
		tween.tween_property(light, "energy", 1, 0.5)
		await animated_sprite_2d.animation_finished
		explode()

func explode():
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("explosion_sound", randf_range(0.8, 1), 0)
	var particle = explosion_particle.instantiate()
	self.add_child(particle)
	particle.global_position = global_position
	particle.emitting = true
	hit_box.call_deferred("set_monitoring", true)
	await get_tree().create_timer(0.3).timeout
	hit_box.call_deferred("set_monitoring", false)
	animated_sprite_2d.speed_scale = 1.0
	animated_sprite_2d.play("default")
	light.energy = 0
