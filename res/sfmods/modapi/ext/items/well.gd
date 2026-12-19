# Mod API's link on res://items/well.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/well.gd"

# CUSTOM BUILD (0.3.2): a well placed with the level editor ("le_well_only")
# is just the well: the patch of ground under it that fades when the knight
# drops in goes. The game's own wells keep it.
func _ready():
	if has_meta("le_well_only"):
		var wg = get_node_or_null("well_ground")
		if wg != null:
			wg.queue_free()
