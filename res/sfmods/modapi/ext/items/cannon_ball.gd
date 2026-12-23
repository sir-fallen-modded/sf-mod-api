# Mod API's link on res://items/cannon_ball.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk docs/MAINTAINING.md).
extends "res://items/cannon_ball.gd"

# CUSTOM BUILD: in editor levels a ball is freed once it is well outside the
# level's camera area (it has no on-screen check of its own, so it flew on
# forever, even after quick Play stopped).
var le_bounds = null    # Rect2, world space

# CUSTOM BUILD: a jumpable ball's picture, made once (le_jump_texture)
static var _le_jump_tex: Texture2D = null

func _physics_process(delta: float) -> void:
	super(delta)
	# (just past the edge: gone before it shows in the room next door)
	if le_bounds is Rect2 and not le_bounds.grow(8.0).has_point(global_position):
		queue_free()

# CUSTOM BUILD: a "jumpable" ball (cannon setting) is dark blue like a jump
# orb. Its top is safe: the knight's feet bounce off it, about as high as a
# double jump (le_ball_top.gd). Its sides and bottom still kill.
# The ball is about 10 px across (radius 5). The deadly part: 8 x 6, from
# 1 px above its middle to its bottom. The top: 12 x 5 above that, 2 px
# wider each side so landings near the edge count. Landing, the feet meet
# the top 5 px before the knight's hurt box (1.1 px above his feet) could
# reach the deadly part. Both stay upright however the ball is turned.
func le_make_jumpable() -> void:
	var tex := le_jump_texture(sprite_2d.texture)
	if tex != null:
		sprite_2d.texture = tex
	var hb = get_node_or_null("hit_box")
	if hb is Area2D:
		for c in hb.get_children():
			if c is CollisionShape2D:
				var hurt := RectangleShape2D.new()
				hurt.size = Vector2(8, 6)
				c.shape = hurt
				c.position = Vector2(0, 2)
	var top := Area2D.new()
	top.set_script(load("res://items/le_ball_top.gd"))
	top.collision_layer = 16       # what the knight's feet look for
	top.collision_mask = 0
	top.monitoring = false
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12, 5)
	cs.shape = sh
	cs.position = Vector2(0, -3.5)
	top.add_child(cs)
	add_child(top)
	_le_keep_upright.call_deferred([hb, top])


# The ball is turned with its cannon after le_make_jumpable: its top and
# deadly part stay the right way up. (The whole transform: a reversed
# cannon's ball has scale.x -1, and setting only global_rotation then
# turned the top upside down.)
func _le_keep_upright(areas: Array) -> void:
	for a in areas:
		if a is Node2D and is_instance_valid(a):
			a.global_transform = Transform2D(0.0, a.global_position)


# The normal ball recoloured shade for shade in the jump orb's blues
# (air_recovery.png), in both frames, so a normal or an ice cannon's
# jumpable balls look the same. null if the picture can't be read.
static func le_jump_texture(src: Texture2D) -> Texture2D:
	if _le_jump_tex != null:
		return _le_jump_tex
	if src == null:
		return null
	var img: Image = src.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var fw := img.get_width() / 2
	var dark := Color("0a3b66")
	var mid := Color("0c4b82")
	var light := Color("157ed4")
	for y in img.get_height():
		for x in fw:
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				for f in 2:
					img.set_pixel(x + f * fw, y, Color(0, 0, 0, 0))
				continue
			var l := c.get_luminance()
			var nc := dark if l < 0.25 else (mid if l < 0.42 else light)
			nc.a = c.a
			for f in 2:
				img.set_pixel(x + f * fw, y, nc)
	_le_jump_tex = ImageTexture.create_from_image(img)
	return _le_jump_tex
