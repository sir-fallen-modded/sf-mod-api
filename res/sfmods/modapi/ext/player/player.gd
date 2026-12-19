# Mod API's link on res://player/player.gd: it overrides some of the game's functions
# and adds its own. Ordinary source: edit it, then run `sfmod modapi-update`
# (sf-sdk) to update the manifest. Overridden functions hold the game's code from the
# version in game_version.txt; after a game update, `modapi-update` merges the
# game's changes in (sf-sdk README, "Maintaining Mod API").
extends "res://player/player.gd"

const TASInputRecord = preload("res://sfmods/modapi/tas_actions.gd")

# CUSTOM BUILD: an editor level can turn the double jump off (LevelBase sets
# this from the level's "le_no_double_jump" meta). Landing and wall sliding
# then don't give it back; only jump orbs do. The knight shows the "no double
# jump" colour while in the air without one.
var le_no_double_jump := false

# --- TAS contact-state override -------------------------------------------
# CUSTOM BUILD.
#
# CharacterBody2D derives is_on_floor() / is_on_wall() / is_on_ceiling() from
# the last move_and_slide(), and Godot exposes no setter. A TAS save-state load
# teleports the body without moving it, so those flags still describe the
# PRE-teleport frame -- and move_state() reads them in jump_check() and
# fall_bonus_check() before move_and_slide() ever refreshes them.
#
# That produced two bugs: loading a grounded state while airborne made the next
# jump burn the double jump, and loading an airborne state while grounded reset
# max_fall_velocity to default without the player ever touching the floor.
#
# The snapshot stores the real flags and installs them here for exactly one
# frame. tas_clear_contact_override() runs immediately after every
# move_and_slide(), so any read after the move sees the genuine engine value.
var _tas_contact_active: = false

var _tas_c_floor: = false

var _tas_c_wall: = false

var _tas_c_ceiling: = false

var _tas_c_wall_normal: = Vector2.ZERO

var _tas_c_on_ice: = false

var _tas_c_floor_angle: = 0.0

# --- TAS-aware sprite tweens ----------------------------------------------
# CUSTOM BUILD.
#
# These tweens run on the idle process and are scaled by Engine.time_scale, so
# they never line up with physics frames. Two consequences for TAS:
#   * suppressed while RECORDING, so what you frame-step is what you get;
#   * tracked, so a save-state load can kill any that are still running --
#     otherwise a tween started before the teleport keeps writing sprite.scale
#     / sprite.modulate and stomps the restored values for a few frames. That
#     is the "sprite looks broken then fixes itself" bug, and the one that left
#     the knight dark red after dying and reloading a state.
var _sprite_tweens: Array = []

func _tas_down(action_name: String, enum_val: int) -> bool:
	# Mod API: an input provider (TAS) answers first, then the keyboard (ModAPI.action_down).
	return ModAPI.action_down(action_name)

func _tas_just_pressed(action_name: String, enum_val: int) -> bool:
	# Mod API: an input provider (TAS) first, then the player tick owner
	# (Uncapped FPS's sub-tick engine), then the keyboard (SPEC 3.3).
	var r = ModAPI.provider_answer("action_just_pressed", [action_name])
	if r == null:
		r = _sf_owner_answer("action_just_pressed", [action_name])
	if r != null:
		return bool(r)
	return Input.is_action_just_pressed(action_name) or Input.is_action_just_pressed("controller_" + action_name)

func _tas_just_released(action_name: String, enum_val: int) -> bool:
	# Mod API: an input provider (TAS) first, then the player tick owner
	# (Uncapped FPS's sub-tick engine), then the keyboard (SPEC 3.3).
	var r = ModAPI.provider_answer("action_just_released", [action_name])
	if r == null:
		r = _sf_owner_answer("action_just_released", [action_name])
	if r != null:
		return bool(r)
	return Input.is_action_just_released(action_name) or Input.is_action_just_released("controller_" + action_name)

func _physics_process(delta):
	if minigame_active:
		velocity = Vector2.ZERO
		_sf_tick_leave()
		return
	# Mod API: mods hook every player tick (ModAPI.before_player_tick / after_player_tick).
	ModAPI.before_player_tick.emit(self, delta)
	# Mod API: a mod that owns the player tick (Uncapped FPS's sub-tick engine, SPEC 3.4)
	# runs it instead of the game's state function. Otherwise the game's own code below.
	var sf_owner = ModAPI.player_tick_owner()
	if sf_owner != null and sf_owner.tick_active(self):
		_sf_tick_on = true
		sf_owner.player_tick(self, delta)
		ModAPI.after_player_tick.emit(self, delta)
		return
	_sf_tick_leave()
	current_velocity = abs(velocity.x)
	var callable = Callable(self, state)
	callable.call(delta)
	_apply_chain_leash(delta)
	ModAPI.after_player_tick.emit(self, delta)

func tas_set_contact_override(f: bool, w: bool, c: bool, wall_n: Vector2, ice: bool, angle: float) -> void :
	_tas_contact_active = true
	_tas_c_floor = f
	_tas_c_wall = w
	_tas_c_ceiling = c
	_tas_c_wall_normal = wall_n
	_tas_c_on_ice = ice
	_tas_c_floor_angle = angle

func tas_clear_contact_override() -> void :
	_tas_contact_active = false

func tas_on_ice_now() -> bool:
	# Same test apply_acceleration()/apply_friction() use, exposed so the
	# snapshot can record it -- slide collisions are engine objects and cannot
	# be restored, so the answer is stored as a bool instead.
	if get_slide_collision_count() <= 0:
		return false
	var c = get_slide_collision(0)
	if c == null or c.get_collider() == null:
		return false
	return c.get_collider().is_in_group("ice")

func _on_floor() -> bool:
	return _tas_c_floor if _tas_contact_active else is_on_floor()

func _on_wall() -> bool:
	if _tas_contact_active:
		return _tas_c_wall
	# CUSTOM BUILD: a level-editor barrier is a wall you can't slide on or
	# jump off (like the edge of the screen); an "invisible block" (meta
	# le_block) is an ordinary wall.
	return is_on_wall() and not _le_only_barrier_walls()

# CUSTOM BUILD: true when every wall the knight is touching is a barrier.
func _le_only_barrier_walls() -> bool:
	var walls := 0
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().x) < 0.7:
			continue
		walls += 1
		var o = c.get_collider()
		if not (o is Node) or not o.has_meta("le_barrier") or bool(o.get_meta("le_block", false)):
			return false
	return walls > 0

func _on_ceiling() -> bool:
	return _tas_c_ceiling if _tas_contact_active else is_on_ceiling()

func _wall_normal() -> Vector2:
	return _tas_c_wall_normal if _tas_contact_active else get_wall_normal()

func _floor_angle() -> float:
	return _tas_c_floor_angle if _tas_contact_active else get_floor_angle()

func _floor_is_ice() -> bool:
	if _tas_contact_active:
		return _tas_c_on_ice
	return tas_on_ice_now()

func move_state(delta):
	# Mod API: split at move_and_slide() so Uncapped FPS can spread the move over
	# the tick (its sub-tick engine, SPEC 3.4). Back to back, the halves are this function.
	_move_pre(delta)
	if _mv_moves:
		move_and_slide()
		tas_clear_contact_override()  # CUSTOM BUILD: engine flags are live again
	_move_post()

func _move_pre(delta):
	_le_spring_drag(delta)  # Mod API: see _le_spring_drag
	apply_gravity(delta)
	var input_axis = get_input_axis()



	if Comms.menu_open or (interacting and interacting_type != leader_board_string):
		input_axis = 0
	if is_moving(input_axis):
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		apply_acceleration(delta, input_axis)
	else:
		apply_friction(delta)
	if !interacting or (interacting and interacting_type == leader_board_string):
		jump_check()
		drop_check()
	_mv_was_on_floor = _on_floor()
	_mv_was_on_wall = _on_wall()
	fall_bonus_check()
	if !interacting or (interacting and interacting_type == leader_board_string):
		update_animations(input_axis)




	_mv_wall = null
	if Utils.wall_frame_buffer:
		_mv_wall = false
	else:
		_mv_wall = wall_check()
	_mv_on_slope = slope_check()
	_mv_moves = !interacting or (interacting and interacting_type == leader_board_string)

func _move_post():
	var was_on_floor = _mv_was_on_floor
	var was_on_wall = _mv_was_on_wall
	var wall = _mv_wall
	var on_slope = _mv_on_slope
	if Utils.wall_frame_buffer:
		if was_on_wall and _on_wall():
			wall = wall_check()
	if !was_on_floor and _on_floor():
		_sf_start(b_hop_timer)
		apply_squash()
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("step", randf_range(0.7, 1), -23)
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("chain_step_2", randf_range(0.8, 0.9), -20)
	var just_left_edge = was_on_floor and not _on_floor() and velocity.y >= 0
	if just_left_edge:
		_sf_start(coyote_jump_timer)
	if on_slope and slope_check(): change_to_slope()
	var just_left_wall = was_on_wall and not _on_wall()
	if just_left_wall and wall != false:
		_sf_start(coyote_wall_timer)
	reset_velocity_check()

func sand_state(delta):
	_sand_pre(delta)
	move_and_slide()
	tas_clear_contact_override()  # CUSTOM BUILD: engine flags are live again

func _sand_pre(delta):
	apply_sand_gravity(delta)





	apply_friction(delta)
	jump_check()

func get_input_axis():
	# Mod API: an input provider (TAS) answers first (ModAPI.provider_answer).
	var r = ModAPI.provider_answer("axis", ["left", "right"])
	if r != null:
		return signi(r)
	var input_axis = 0
	if Input.get_axis("controller_left", "controller_right") != 0:
		input_axis = Input.get_axis("controller_left", "controller_right")
	if Input.get_axis("left", "right") != 0:
		input_axis = Input.get_axis("left", "right")
	return signi(input_axis)

func apply_acceleration(delta, input_axis):
	# CUSTOM BUILD: ice is resolved through _floor_is_ice() so a restored save
	# state answers from the snapshot -- slide collisions are engine objects and
	# are still the pre-teleport ones on the frame a state is loaded.
	# Mod API: exactly the game's test (see apply_friction).
	if _on_floor() and (get_slide_collision_count() > 0 or _tas_contact_active) and (force_ice or _floor_is_ice()):
		velocity.x = move_toward(velocity.x, input_axis * max(ice_max_velocity, max_velocity), ice_acceleration * delta)
		return


	if _chain_taut and not _on_floor():
		var swing_cap: float = max(max_velocity, absf(velocity.x))
		velocity.x = move_toward(velocity.x, input_axis * swing_cap, acceleration * delta)
		return

	velocity.x = move_toward(velocity.x, input_axis * max_velocity, acceleration * delta)

func apply_friction(delta):
	if _on_floor() || state == "sand_state":
		# CUSTOM BUILD: see apply_acceleration() -- same reason.
		# Mod API: exactly the game's test -- ice only with a floor collision to stand on
		# (or a TAS save state's recorded contact).
		if (get_slide_collision_count() > 0 or _tas_contact_active) and (force_ice or _floor_is_ice()):
			velocity.x = move_toward(velocity.x, max(ice_max_velocity, max_velocity) * sign(velocity.x + last_facing), ice_acceleration * delta)
		else:
			velocity.x = move_toward(velocity.x, 0, friction * delta)


	else:


		var af: float = CHAIN_SWING_AIR_FRICTION if _chain_taut else float(air_friction)
		velocity.x = move_toward(velocity.x, 0, af * delta)

func jump_check():



	if Utils.in_dialogue or Comms.menu_open:
		return
	if _on_floor():
		reset_air_recovery_orbs()
		if le_no_double_jump:
			# CUSTOM BUILD: see le_no_double_jump
			double_jump = false
			sprite.modulate = Color.WHITE
		else:
			double_jump = true
		if jump_buffer:
			jump(jump_force)
			_apply_jump_release_cut(true)
			if b_hop_timer.time_left > 0.0:
				max_velocity += (_sf_bonus_left(b_hop_timer) * b_hop_bonus_multiplier)
				b_hop_timer.stop()
			jump_buffer = false
			return
	if coyote_wall_timer.time_left > 0.0:
		if _tas_just_pressed("jump", TASInputRecord.Actions.JUMP):
			jump(jump_force)
	elif _on_floor() or coyote_jump_timer.time_left > 0.0 or in_sand:
		if _tas_just_pressed("jump", TASInputRecord.Actions.JUMP):
			max_velocity = max(default_max_velocity, current_velocity)
			if coyote_jump_timer.time_left > 0.0:
				max_velocity += ledge_bonus - (_sf_bonus_left(coyote_jump_timer) * 2)
			coyote_jump_timer.stop()
			jump(jump_force)
			_apply_jump_release_cut(true)
			if b_hop_timer.time_left > 0.0:
				max_velocity += (_sf_bonus_left(b_hop_timer) * b_hop_bonus_multiplier)
				b_hop_timer.stop()
	elif not _on_floor():
		# CUSTOM BUILD: see le_no_double_jump
		if le_no_double_jump and not double_jump:
			sprite.modulate = double_jump_color
		# Mod API: the game's short-hop cut first, in the game's order.
		_apply_jump_release_cut()
		if _tas_just_pressed("jump", TASInputRecord.Actions.JUMP) and double_jump:
			jump(jump_force * partial_jump_multiplier)
			double_jump = false
			_apply_jump_release_cut(true)
		elif _tas_just_pressed("jump", TASInputRecord.Actions.JUMP) and !double_jump:
			_sf_start(jump_buffer_timer)
			jump_buffer = true

# CUSTOM BUILD: bhop bug fix. A jump button tap fast enough to land its press
# AND release in the same physics frame still fires the grounded-jump branch
# (is_on_floor() hasn't updated yet), which only checked just_pressed -- the
# just_released half of that same frame was silently dropped, and by the next
# frame is_action_just_released was already back to false, so the short-hop
# cut below never got a chance to run and the tap became a full-height jump.
# Calling this right after every jump() (grounded or airborne) lets a
# same-frame release cut the jump short no matter which branch produced it.
func _apply_jump_release_cut(_after_jump := false) -> void:
	# Mod API: the Bhop Fix is built into Mod API (always on; the old Bhop Fix mod is
	# retired). jump_check calls this with true right after every jump, so a
	# release in the same frame as the press still cuts the jump short; the
	# game's own short-hop cut (no argument) runs where the game has it.
	if just_jumped and _tas_just_released("jump", TASInputRecord.Actions.JUMP) and velocity.y < - jump_force / 2:
		velocity.y = - jump_force / 2

func jump(force):
	apply_stretch()
	just_jumped = true
	_sf_start(jump_timer)
	velocity.y = - force
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("chain_step_1", randf_range(0.9, 1), -25)
	@warning_ignore("narrowing_conversion")
	sounds.play_sfx("chain_damage_2", randf_range(0.9, 1), -25)
	stats["save_data"]["stats"]["Jumped"] += 1
	if stats["save_data"]["stats"]["Jumped"] >= 1000 and !stats["save_data"]["achievements"]["jump_1"]:
		GlobalSteam.setAchievement("ACH_JUMP")
		stats["save_data"]["achievements"]["jump_1"] = true
	if stats["save_data"]["stats"]["Jumped"] >= 25000 and !stats["save_data"]["achievements"]["jump_2"]:
		GlobalSteam.setAchievement("ACH_JUMP_2")
		stats["save_data"]["achievements"]["jump_2"] = true
	if stats["save_data"]["stats"]["Jumped"] >= 100000 and !stats["save_data"]["achievements"]["jump_3"]:
		GlobalSteam.setAchievement("ACH_JUMP_3")
		stats["save_data"]["achievements"]["jump_3"] = true

func drop_check():
	if _tas_down("down", TASInputRecord.Actions.DOWN):
		set_collision_mask_value(8, false)
		_sf_start(drop_timer)

func _tas_suppress_visual_tweens() -> bool:
	return ModAPI.suppress_visual_tweens()

func _track_sprite_tween(t: Tween) -> void :
	_sprite_tweens.append(t)

func tas_kill_sprite_tweens() -> void :
	for t in _sprite_tweens:
		if t != null and is_instance_valid(t) and t.is_valid():
			t.kill()
	_sprite_tweens.clear()

func apply_stretch():
	if Utils.squash_and_stretch and not _tas_suppress_visual_tweens():
		var tween = get_tree().create_tween()
		_track_sprite_tween(tween)
		tween.tween_property(sprite, "scale", Vector2(0.8, 1.2), 0.1)
		tween.tween_property(sprite, "scale", Vector2(1, 1), 0.15)

func apply_squash():
	if Utils.squash_and_stretch and not _tas_suppress_visual_tweens():
		var tween = get_tree().create_tween()
		_track_sprite_tween(tween)
		tween.tween_property(sprite, "scale", Vector2(1.2, 0.8), 0.1)
		tween.tween_property(sprite, "scale", Vector2(1, 1), 0.1)

func fall_bonus_check():
	if _on_floor():
		max_fall_velocity = default_max_fall_velocity
	else:
		if _tas_down("down", TASInputRecord.Actions.DOWN):
			max_fall_velocity += fall_bonus * _sf_k

func update_animations(input_vector):
	var facing = input_vector
	if facing != 0:
		last_facing = facing
		sprite.flip_h = facing != 1

		jump_collision.scale.x = facing
		$hurt_box / collision2.scale.x = facing
	if not _on_floor():
		animation_player.stop()


		$sprite / hat.position = Vector2(0, 0)
		if velocity.y <= 0:
			sprite.frame = 12
		else:
			sprite.frame = 13
	elif input_vector != 0:


		animation_player.play("run")
	else:


		animation_player.play("idle")

func wall_check():
	if not _on_floor() and _on_wall():
		var tile_id
		for i in get_slide_collision_count():
			@warning_ignore("shadowed_variable")
			var _collision = get_slide_collision(i)
			if _collision.get_collider() is TileMap:
				var tilemap = _collision.get_collider()
				var contact_point = _collision.get_position()
				var cell_pos = tilemap.local_to_map(contact_point)
				if sign(_wall_normal().x) == 1:
					cell_pos = Vector2i(int(cell_pos.x) - 1, int(cell_pos.y))
				else:
					cell_pos = Vector2i(int(cell_pos.x), int(cell_pos.y))
				tile_id = tilemap.get_cell_atlas_coords(0, cell_pos)
		if tile_id == Vector2i(12, 15):
			return false

		else:
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("step", randf_range(0.7, 1), -20)
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("chain_step_2", randf_range(0.8, 0.9), -15)
			state = "wall_slide_state"
			max_velocity = max(max_velocity - wall_friction, default_max_velocity)
			if not le_no_double_jump:    # CUSTOM BUILD: see le_no_double_jump
				double_jump = true

func reset_velocity_check():
	if _on_floor():
		max_velocity = max(max_velocity - ground_friction * _sf_k, default_max_velocity)

func wall_slide_state(delta):
	_wall_pre(delta)
	move_and_slide()
	tas_clear_contact_override()  # CUSTOM BUILD: engine flags are live again
	wall_detach(delta)

func _wall_post():
	wall_detach(1.0 / 60.0)

func _wall_pre(delta):
	animation_player.stop()

	var wall_normal = sign(_wall_normal().x)
	if wall_normal != 0:
		sprite.flip_h = wall_normal != 1

	if velocity.y <= 0:
		sprite.frame = 18
	else:
		sprite.frame = 19
	velocity.y = clampf(velocity.y, - max_fall_velocity, max_fall_velocity)
	wall_jump_check(wall_normal)
	apply_wall_slide_gravity(delta)

func wall_jump_check(wall_axis):
	if jump_buffer:
		velocity.x = wall_axis * default_max_velocity
		state = "move_state"
		jump(jump_force * partial_jump_multiplier)
		jump_buffer = false
		return
	if _tas_just_pressed("jump", TASInputRecord.Actions.JUMP):

		velocity.x = wall_axis * default_max_velocity
		state = "move_state"

		jump(jump_force * partial_jump_multiplier)

func apply_wall_slide_gravity(delta):
	var slide_speed = wall_slide_speed
	if _tas_down("down", TASInputRecord.Actions.DOWN):
		slide_speed = max_fall_velocity
		max_fall_velocity += wall_slide_bonus * _sf_k
	else:
		slide_speed = wall_slide_speed
	velocity.y = move_toward(velocity.y, slide_speed, gravity * delta)

func wall_detach(delta):
	if _tas_just_pressed("right", TASInputRecord.Actions.RIGHT):
		velocity.x = acceleration * delta
		_sf_start(coyote_wall_timer)
		state = "move_state"
	if _tas_just_pressed("left", TASInputRecord.Actions.LEFT):
		velocity.x = - acceleration * delta
		_sf_start(coyote_wall_timer)
		state = "move_state"
	if not _on_wall() and not _on_ceiling() or _on_floor():
		state = "move_state"

func slope_check():
	if _floor_angle() < 0.9 and _floor_angle() > 0.7:
		return true

func slope_state(delta):
	_slope_pre(delta)
	move_and_slide()
	tas_clear_contact_override()  # CUSTOM BUILD: engine flags are live again
	_slope_post()

func _slope_post():
	slope_exit()

func _slope_pre(delta):

	if _on_floor() and _on_steep_slope():



		velocity.x = 0.0
		velocity.y = slope_speed
	else:


		apply_gravity(delta)

func _on_steep_slope() -> bool:
	var a: = _floor_angle()
	return a > 0.7 and a < 0.9

func slope_exit():



	if _on_floor() and not _on_steep_slope():
		state = "move_state"

func check_death():
	if stats.current_challenge_level_name == "":
		apply_space(false)

	state = "pause_state"
	var death_timer = get_tree().create_timer(0.3)
	# CUSTOM BUILD: tracked + suppressed while recording, same as squash/stretch.
	if not _tas_suppress_visual_tweens():
		var fade_tween = get_tree().create_tween()
		_track_sprite_tween(fade_tween)
		fade_tween.tween_property(sprite, "modulate", Color.DARK_RED, 0.2)
		var size_tween = get_tree().create_tween()
		_track_sprite_tween(size_tween)
		size_tween.tween_property(sprite, "scale", Vector2(2, 2), 0.2)
	await death_timer.timeout

	damages = []
	state = "move_state"
	if stats["save_data"]["hard_mode"]:
		stats.reset_run()
		change_scene.emit()
	else:

		RaceManager.chained_died()
		respawn.emit()

@warning_ignore("unused_parameter")
func _on_hit_box_area_entered(area):
	# CUSTOM BUILD: a spring that has been turned (level editor) launches the
	# knight the way it faces. Upright springs, which is every spring in the
	# game's own levels, take the original path below unchanged.
	# Those are set off by the knight's body touching them (spring.gd), not by
	# this feet-only hit box, which reached a ceiling spring only once the
	# knight was already inside it.
	if area.is_in_group("springs") and (area.get("le_body_mode") == true or absf(wrapf(area.global_rotation, -PI, PI)) > 0.05):
		return
	if velocity.y > 0:
		if not le_no_double_jump:    # CUSTOM BUILD: see le_no_double_jump
			double_jump = true
		var bounce = area.bounce * (((area.max_health - area.health) * 0.25) + 1)
		velocity = calculate_stomp_velocity(velocity, bounce)
		max_velocity += stomp_bonus
		@warning_ignore("narrowing_conversion")
		if bounce < 200:
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("glass", randf_range(0.8, 1.4), -5)
		else:
			@warning_ignore("narrowing_conversion")
			sounds.play_sfx("player_jump", randf_range(0.8, 1.4), -5)
		area.hit(1)
		stats["save_data"]["stats"]["Spring Bounced"] += 1

# CUSTOM BUILD: see _on_hit_box_area_entered. Fires when the knight moves into
# the spring's face; the speed along the face direction becomes the bounce,
# the speed across it is kept.
func _le_aimed_spring(area) -> void:
	var dir: Vector2 = Vector2.UP.rotated(area.global_rotation)
	# (moving away from the spring's face does nothing; standing or walking
	# against it counts)
	if velocity.dot(dir) > 8.0:
		return
	if not le_no_double_jump:
		double_jump = true

	var bounce = area.bounce * (((area.max_health - area.health) * 0.25) + 1)
	apply_stretch()
	velocity = velocity - dir * velocity.dot(dir) + dir * float(bounce)
	# a sideways launch would otherwise be capped at running speed at once
	var before: float = max_velocity
	max_velocity = maxf(max_velocity, absf(velocity.x))
	# Mod API: with the spring's "Sideways launch raises max speed" off (level editor,
	# meta le_no_speed) the lift fades in the air (_le_spring_drag)
	_le_drag_to = maxf(before, default_max_velocity) if area.get_meta("le_no_speed", false) else -1.0
	if bounce < 200:
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("glass", randf_range(0.8, 1.4), -5)
	else:
		@warning_ignore("narrowing_conversion")
		sounds.play_sfx("player_jump", randf_range(0.8, 1.4), -5)
	area.hit(1)
	stats["save_data"]["stats"]["Spring Bounced"] += 1

func _input(event):



	if minigame_active:
		return


	if Comms.menu_open:
		return


	# TAS: respond only to the synthetic InputEventAction events TASManager fires.
	# Polling get_pressed() here instead would re-fire for mouse motion, key
	# releases and every other event delivered in the same physics frame.
	# (Hand-merged 2026-12-06: the game's 3.000.009 version, which dropped the
	# PlayerMenu check, plus the fork's TAS branch.)
	if ModAPI.input_active():
		if not (event is InputEventAction and event.pressed):
			return
		var tas_act: bool = event.action == "action"
		var tas_pause: bool = event.action == "pause"
		if tas_act and interactable != null and interactable.type != "" and !interacting:
			interacting = true
			interacting_type = interactable.type
			self.call("open_" + interactable.type)
		elif (tas_act or tas_pause) and interactable != null and interactable.type == interacting_type and interacting:
			interacting_type = ""
			close_interactable()
			var tas_timer = get_tree().create_timer(0.1)
			await tas_timer.timeout
			interacting = false
		return


	if event.is_action_pressed("countdown") or event.is_action_pressed("controller_countdown"):
		start_countdown()
	if (event.is_action_pressed("action") or event.is_action_pressed("controller_action")) && interactable != null && interactable.type != "" && !interacting:
		interacting = true
		interacting_type = interactable.type

		self.call("open_" + interactable.type)


	elif ((event.is_action_pressed("action") and interacting_type != "wardrobe") or event.is_action_pressed("controller_action") or event.is_action_pressed("pause")) && interactable != null && interactable.type == interacting_type && interacting:
		interacting_type = ""
		close_interactable()
		var timer = get_tree().create_timer(0.1)
		await timer.timeout
		interacting = false

# --- Mod API: the player tick owner (ModAPI.set_player_tick_owner, SPEC 3.4) ---------
# Uncapped FPS's sub-tick engine owns the tick above 60 FPS. These are the
# player's side of it; the stable names the owner calls are _move_pre/_move_post,
# _sand_pre, _wall_pre/_wall_post, _slope_pre/_slope_post, _mv_moves, _sf_k,
# _apply_chain_leash, _sf_start and _sf_bonus_left.
# The owner ran this tick (until it lets go: player_tick_leave).
var _sf_tick_on: = false
# Scale for the amounts the game adds once per tick (an early 60 Hz tick is shorter).
var _sf_k: = 1.0
# move_state's locals, shared by its two halves.
var _mv_was_on_floor = false
var _mv_was_on_wall = false
var _mv_wall = null
var _mv_on_slope = null
var _mv_moves: = false

func _sf_tick_leave() -> void:
	if not _sf_tick_on:
		return
	_sf_tick_on = false
	var o = ModAPI.player_tick_owner()
	if o != null:
		o.player_tick_leave(self)

# The tick owner's answer to method(self, args...) while it runs the tick, or null.
func _sf_owner_answer(method: String, args: Array):
	if not _sf_tick_on:
		return null
	var o = ModAPI.player_tick_owner()
	if o == null:
		return null
	return o.callv(method, [self] + args)

func _sf_start(t: Timer) -> void:
	var o = ModAPI.player_tick_owner()
	if o != null and o.start_timer(self, t):
		return
	t.start()

func _sf_bonus_left(t: Timer) -> float:
	var r = _sf_owner_answer("bonus_left", [t])
	if r != null:
		return float(r)
	return t.time_left

# --- Mod API: sideways springs with "Sideways launch raises max speed" off ---------
# A spring the level editor turned sideways launches the knight along its face
# and lifts max speed to the launch speed (_le_aimed_spring). With the option off
# (meta le_no_speed) the lift fades instead: in the air, max speed slides back to
# what it was before the launch, like air resistance, so the launch is quick but
# doesn't last. Landing ends it (the game's ground friction takes over).
# Tuning: higher LE_SPRING_DRAG slows the knight down sooner. The extra speed
# left after t seconds is e^(-LE_SPRING_DRAG * t): at 2.5, 92% gone after 1 s.
const LE_SPRING_DRAG := 2.5
var _le_drag_to := -1.0      # max speed to come back to; -1 while no launch is fading

func _le_spring_drag(delta: float) -> void:
	if _le_drag_to < 0.0:
		return
	if _on_floor() or max_velocity <= _le_drag_to + 0.5:
		_le_drag_to = -1.0
		return
	max_velocity = _le_drag_to + (max_velocity - _le_drag_to) * exp(-LE_SPRING_DRAG * delta)
