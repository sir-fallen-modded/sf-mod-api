# Mod API's link on res://items/start_zone.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/start_zone.gd"

# CUSTOM BUILD: in levels made with the level editor the timer starts only
# when the knight crosses the start line: the edge of this box facing where the
# knight spawns (the green "TIMER START" line the editor draws, which can be
# stretched and turned), between its two ends. The box's own enter / exit
# start it in the game's levels, as before.
var _le_line := false

var _le_ready := false

var _le_x := 0.0

var _le_rect := Rect2()

var _le_prev = null

var _le_level = null

func _ready() -> void:
	var lv = get_parent()
	while lv != null and not lv.has_method("_le_custom_path"):
		lv = lv.get_parent()
	if lv != null and (bool(lv.get("le_embedded")) or lv._le_custom_path()):
		var cs = get_node_or_null("CollisionShape2D")
		if cs is CollisionShape2D and cs.shape is RectangleShape2D:
			var sz: Vector2 = cs.shape.size
			_le_rect = cs.transform * Rect2(-sz * 0.5, sz)
			_le_line = true
			_le_level = lv

func _physics_process(_delta: float) -> void:
	if not _le_line or started or _le_level == null or not is_instance_valid(_le_level):
		return
	var p = _le_level.get("player")
	if p == null or not is_instance_valid(p) or not (p is Node2D):
		return
	var at: Vector2 = to_local(p.global_position)
	if not _le_ready:
		# the line is the box's own left edge (meta "le_side" = 1: its right
		# edge, kept for levels saved while that was chosen from the spawn),
		# the same edge the editor draws
		_le_ready = true
		_le_x = _le_rect.end.x if int(get_meta("le_side", -1)) > 0 else _le_rect.position.x


		_le_prev = at
		return
	var prev: Vector2 = _le_prev
	_le_prev = at
	if (prev.x - _le_x) * (at.x - _le_x) > 0.0 or is_equal_approx(prev.x, at.x):
		return
	# where the knight crossed x = _le_x: on the line, between its ends?
	var t := (_le_x - prev.x) / (at.x - prev.x)
	var y := lerpf(prev.y, at.y, t)
	if y < _le_rect.position.y or y > _le_rect.end.y:
		return
	started = true
	# crossing into the box is the game's "entering the start zone"
	if _le_rect.has_point(at) and p.has_method("set_start_velocity"):
		p.set_start_velocity()
	start_timer.emit()

func _on_body_exited(body):
	if _le_line:
		return
	if body.is_in_group("player") and !started:
		started = true
		start_timer.emit()

func _on_body_entered(body):
	if _le_line:
		return
	if body.is_in_group("player") and !started:
		body.set_start_velocity()
		started = true
		start_timer.emit()
