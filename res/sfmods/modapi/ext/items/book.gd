# Mod API's link on res://items/book.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/book.gd"

@warning_ignore("unused_parameter")
func _physics_process(delta):
	# Mod API: the same spin at any tick rate (it turns once per tick; ModAPI.tick_mult).
	sprite.rotate(rotation_amount / ModAPI.tick_mult())
