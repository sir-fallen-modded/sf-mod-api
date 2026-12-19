# Mod API's link on res://singletons/utils.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://singletons/utils.gd"

# CUSTOM BUILD -- keys reserved for the TAS / practice-mode hotkeys.
#   O   TAS play/pause      collided with ghost_online
#   C   practice checkpoint collided with countdown (a multiplayer feature)
#   1-9 TAS save states     collided with the sticker loadout slots
# These are erased after every bind pass so a settings.cfg carried over from the
# retail build cannot reintroduce the conflict.
const TAS_RESERVED_ACTIONS: = [
	"ghost_online", "controller_ghost_online",
	"countdown", "controller_countdown",
]

# True while a mode owns the keyboard and vanilla shortcuts must stand down.
func tas_or_practice_active() -> bool:
	return ModAPI.modes_own_keyboard()

func set_keybindings() -> void :
	_migrate_bindings()
	for entry in remappable_actions:
		var action: String = entry["action"]

		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for slot in bindings[action]:
			var ev = _event_from_dict(slot)
			if ev != null:
				InputMap.action_add_event(action, ev)

	# CUSTOM BUILD: strip the actions whose keys the TAS / practice hotkeys own.
	# The action itself is kept (created if missing) because call sites still do
	# is_action_pressed("countdown") and Godot errors on an unknown action --
	# it just ends up with no events bound, so it can never fire.
	# Mod API: the actions every active mod reserved (manifest reserved_actions).
	for reserved in ModAPI.reserved_actions():
		if not InputMap.has_action(reserved):
			InputMap.add_action(reserved)
		InputMap.action_erase_events(reserved)
