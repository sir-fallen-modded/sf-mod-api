# Mod API's link on res://items/checkpoint.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/checkpoint.gd"

func activate():
	set_sparkle(false)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("bowl_bury", randf_range(0.6, 1.4), -10)
	active = true
	activate_checkpoint.emit(respawn_point(), self)    # CUSTOM BUILD: was global_position
	if halloween:
		animation_player.play("halloween")
	elif christmas:
		animation_player.play("christmas")
	else:
		animation_player.play("animate")

# CUSTOM BUILD (0.2.7): where the knight comes back. An upright checkpoint
# (every one in the game's own levels) gives its base, on the floor, as
# before. A turned one (level editor: upside down under a block, sideways on
# a wall) has its base against the block, and the knight's position is its
# feet, so it came back inside the block. Instead the knight comes back
# upright with the middle of its body (6 px above its feet) at the middle of
# the checkpoint (8 px out from its base), clear of the block, and falls
# from there.
func respawn_point() -> Vector2:
	var r := wrapf(global_rotation, -PI, PI)
	if absf(r) < 0.05:
		return global_position
	return global_position + Vector2.UP.rotated(r) * 8.0 + Vector2(0, 6)
