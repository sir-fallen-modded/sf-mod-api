extends Node
## Core's stand-in for TASManager when TAS Tools is off. The game scripts Core
## extends (and the level editor) ask TASManager things; this answers "off".
## Keep the members in step with addons/tas/src/tas_manager.gd in TAS Tools.

enum TASMode { IDLE, PLAYBACK, RECORD }

var enabled := false
var mode: TASMode = TASMode.IDLE
var overlays_hidden := false


func get_action(_action: int) -> bool:
	return false


func get_pressed(_action: int) -> bool:
	return false


func get_released(_action: int) -> bool:
	return false


func get_axis(_left_action: int, _right_action: int) -> float:
	return 0.0


func open_tas_menu() -> void:
	pass


func _disable() -> void:
	pass
