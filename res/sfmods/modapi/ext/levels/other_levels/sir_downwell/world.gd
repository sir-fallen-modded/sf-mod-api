# Mod API's link on res://levels/other_levels/sir_downwell/world.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://levels/other_levels/sir_downwell/world.gd"

@warning_ignore("unused_parameter")
func _process(delta):
	# CUSTOM BUILD: Ctrl+R quick-reset stands down while the TAS or practice mode
	# owns the keyboard (they bind R and Ctrl for their own actions).
	if Utils.tas_or_practice_active():
		return
	if (Input.is_action_pressed("reset_level") and Input.is_action_pressed("reset_control")) || (Input.is_action_pressed("controller_reset_level") and Input.is_action_pressed("controller_reset_control")):
		SirDownwellStats.reset_sir_downwell()
		change_scene()
