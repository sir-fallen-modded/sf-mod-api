# Mod API's link on res://items/time_medallion.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/time_medallion.gd"

func instantiate_scene_on_world(scene: PackedScene, position: Vector2):
	var world = get_tree().current_scene
	var instance = scene.instantiate()
	world.add_child(instance)
	instance["label"].text = str(int(medallion_freeze_time)) if is_equal_approx(medallion_freeze_time, roundf(medallion_freeze_time)) else str(snappedf(medallion_freeze_time, 0.1))

	instance.modulate = Color.AQUA
	instance.global_position = position
	return instance
