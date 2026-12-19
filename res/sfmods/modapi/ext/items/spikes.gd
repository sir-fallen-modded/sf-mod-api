# Mod API's link on res://items/spikes.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/spikes.gd"

# CUSTOM BUILD (0.3): a spike skin from the level editor (le_art.gd sets it).
# It is what the artist drew, in colourblind mode too.
var le_skin: Texture2D = null:
	set(v):
		le_skin = v
		if is_node_ready():
			change_sprite()

func change_sprite():
	if le_skin != null:
		sprite_2d.texture = le_skin
		return
	if Utils.color_blind_mode:
		if type == 9:
			sprite_2d.texture = color_blind_tiny_sprite
		else:
			sprite_2d.texture = color_blind_sprite
	else:
		sprite_2d.texture = sprites[type]
