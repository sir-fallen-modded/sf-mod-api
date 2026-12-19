# Mod API's link on res://items/oneway_platform.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/oneway_platform.gd"

func _ready():
	sprite_2d.texture = textures[platform_type]
	# CUSTOM BUILD: a platform stretched in the level editor carries its length
	# in px as the meta "le_len" (the game's own are 32). Its collision gets
	# that width and the picture is drawn from the art's two ends, its middle
	# and one arrow per 32 px (le_draw_long).
	if has_meta("le_len") and float(get_meta("le_len")) != 32.0:
		var cs = get_node_or_null("CollisionShape2D")
		if cs is CollisionShape2D and cs.shape is RectangleShape2D:
			cs.shape = cs.shape.duplicate()
			cs.shape.size = Vector2(float(get_meta("le_len")), cs.shape.size.y)
		sprite_2d.hide()
		queue_redraw()

# CUSTOM BUILD: see _ready
func _draw():
	if has_meta("le_len") and not sprite_2d.visible:
		le_draw_long(self, textures[platform_type], float(get_meta("le_len")))

# CUSTOM BUILD: a platform `length` px long, centred on x = 0, y 0 to 8 (where
# the 32 x 8 sprite sits). The level editor draws its previews with this too.
static func le_draw_long(ci: CanvasItem, tex: Texture2D, length: float) -> void:
	var x0 := -length * 0.5
	var cap := minf(12.0, length * 0.5)
	ci.draw_texture_rect_region(tex, Rect2(x0, 0, cap, 8), Rect2(0, 0, cap, 8))
	ci.draw_texture_rect_region(tex, Rect2(x0 + length - cap, 0, cap, 8), Rect2(32.0 - cap, 0, cap, 8))
	var x := x0 + cap
	var stop := x0 + length - cap
	while x < stop - 0.01:
		var w := minf(8.0, stop - x)
		ci.draw_texture_rect_region(tex, Rect2(x, 0, w, 8), Rect2(4, 0, w, 8))
		x += 8.0
	var arrows := maxi(1, roundi(length / 32.0))
	for i in arrows:
		var cx := x0 + length * (float(i) + 0.5) / float(arrows)
		ci.draw_texture_rect_region(tex, Rect2(cx - 4.0, 0, 8, 8), Rect2(12, 0, 8, 8))
