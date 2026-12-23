extends Area2D
# CUSTOM BUILD: the top of a jumpable cannonball (see cannon_ball.gd). The
# knight's feet bounce off it the way they bounce off a spring
# (player._on_hit_box_area_entered reads bounce / max_health / health and
# calls hit()); the ball itself is not used up.

# CUSTOM BUILD (2026-12-22): a spring's 200, so the knight plays the
# spring's sound (below 200 he plays the toilets' glass sound); hit(), which
# he calls right after setting his speed from it, then lowers him to his
# double jump (a spring's height was about twice that).
var bounce = 200
var max_health = 1
var health = 1


# The knight's double jump speed: jump_force x partial_jump_multiplier,
# 0.9 x 150 = 135 (less in the legless armour).
func _jump_speed(p: Node) -> float:
	if p != null and p.get("jump_force") != null:
		var mult = p.get("partial_jump_multiplier")
		return float(p.jump_force) * (float(mult) if mult != null else 0.9)
	return 135.0


func hit(_damage) -> void:
	var p = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p is CharacterBody2D:
		p.velocity.y = -_jump_speed(p)
