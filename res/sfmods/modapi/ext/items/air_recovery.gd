# Mod API's link on res://items/air_recovery.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/air_recovery.gd"

# CUSTOM BUILD: how a used jump orb comes back, set in the level editor.
#   Ground:     when the knight touches the ground (the game's own orbs).
#   Death only: stays used, red and still, until the knight dies.
#   Timer:      comes back respawn_time seconds after it was used (faint
#               until then), and only then: not on landing, not when the
#               knight dies (0.3.2; it used to come back on a death too).
# The game's own levels never set these, so their orbs work as before.
@export_enum("Ground:0", "Death only:1", "Timer:2") var respawn_mode := 0

@export var respawn_time := 2.0

var _le_timer = null

func _ready():
	var rand = randi_range(0, 5)
	sprite.frame = rand
	# CUSTOM BUILD: LevelBase brings death-only orbs back on a respawn (timer
	# orbs only come back on their timer, 0.3.2)
	if respawn_mode == 1:
		add_to_group("le_orb_reset")

func used():
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("air_recovery", randf_range(0.8, 1), -10)
	self.call_deferred("set_monitorable", false)
	# CUSTOM BUILD: see respawn_mode
	match respawn_mode:
		1:
			sprite.stop()
			sprite.modulate = Color(1.0, 0.25, 0.25)
		2:
			sprite.modulate = Color(1, 1, 1, 0.25)
			var t := get_tree().create_timer(maxf(0.05, respawn_time), false)
			_le_timer = t
			t.timeout.connect(_le_timer_done.bind(t))
		_:
			sprite.hide()

func refresh():
	# CUSTOM BUILD: only ground orbs come back on landing
	if respawn_mode != 0:
		return
	self.call_deferred("set_monitorable", true)
	sprite.show()

# CUSTOM BUILD: a timer from before a respawn doesn't count
func _le_timer_done(t) -> void:
	if t == _le_timer:
		le_restore()

# CUSTOM BUILD: back to unused (death-only and timer orbs, on a respawn)
func le_restore() -> void:
	_le_timer = null
	self.call_deferred("set_monitorable", true)
	sprite.modulate = Color.WHITE
	sprite.show()
	sprite.play()
