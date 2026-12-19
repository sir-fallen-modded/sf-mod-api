# Mod API's link on res://singletons/dev_console.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://singletons/dev_console.gd"

func _input(event: InputEvent) -> void :
	# Mod API: a mod that claimed "dev_console_key" (Practice: the ` key) owns it;
	# otherwise the game's own console.
	if ModAPI.claim_owner("dev_console_key") == "":
		super(event)
		return
	# CUSTOM BUILD: the ` toggle is disabled -- that key belongs to PracticeMode
	# here, and this console's Steam-gated dev check can never pass offline
	# anyway. Practice/dev tooling lives in PracticeMode instead.
	return
