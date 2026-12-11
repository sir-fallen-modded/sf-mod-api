extends Node
## Core's stand-in for PracticeMode when TAS Tools is off.

var enabled := false


func apply_to_respawn(_player: Node, _camera: Camera2D) -> bool:
	return false
