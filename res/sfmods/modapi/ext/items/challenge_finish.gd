# Mod API's link on res://items/challenge_finish.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://items/challenge_finish.gd"

# CUSTOM BUILD (0.3.1): the finish can be Akamaru instead of the flag (a switch
# in the level editor; the game's own challenge levels keep the flag). He
# wears the dog you have equipped, as at the end of the main levels, unless
# the finish has art of your own; touching him gets the same bark. Finishing
# works the same either way (the level's _on_challenge_finish_body_entered).
@export var akamaru := false

const DOG_COSMETICS := preload("res://cosmetic_resources/dog_cosmetics.gd")

func _ready():
	var flag = get_node_or_null("AnimatedSprite2D")
	var dog = _sf_dog_sprite()
	if flag is CanvasItem:
		flag.visible = not akamaru
	if dog is Sprite2D:
		dog.visible = akamaru
		if akamaru and not has_meta("le_art_id"):
			var e = Stats["save_data"].get("equiped_akamaru", "default")
			var tex = DOG_COSMETICS.new().texture_for(str(e) if str(e) != "" else "default")
			if tex is Texture2D:
				dog.texture = tex

@warning_ignore("unused_parameter")
func _on_body_entered(body):
	if akamaru:
		@warning_ignore("narrowing_conversion")
		Sounds.play_sfx("bark_twice", randf_range(0.7, 1.2), -25)

# Mod API: the game's challenge_finish.tscn has no Akamaru sprite (the fork added
# it to the scene); make one when a level asks for him.
func _sf_dog_sprite():
	var dog = get_node_or_null("akamaru_sprite")
	if dog == null and akamaru:
		dog = Sprite2D.new()
		dog.name = "akamaru_sprite"
		dog.texture = load("res://assets/art/characters/akamaru/akamaru.png")
		dog.hframes = 4
		dog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(dog)
	return dog
