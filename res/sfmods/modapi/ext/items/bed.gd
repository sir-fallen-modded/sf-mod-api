# Mod API's link on res://items/bed.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/bed.gd"

# CUSTOM BUILD (0.2.6): in a level made with the level editor the bed is only
# a bed to bounce on: each bounce in a row is stronger, as in the game, but it
# never opens the portal or sends the knight to another level.
var le_bounce_only := false

func _ready():
	sprite_2d.texture = bed_texture
	teleporter.hide()
	var lv = get_parent()
	while lv != null and not lv.has_method("_le_custom_path"):
		lv = lv.get_parent()
	if lv != null and (lv.get("le_embedded") or lv._le_custom_path()):
		le_bounce_only = true

func hit(damage):
	reset_timer.start()
	if le_bounce_only:
		# stays at the game's strongest bounce (the third) instead of going on
		health = maxi(1, health - damage)
		return
	health -= damage
	if health <= 0:
		teleporter.show()
		timer.start()
