# Run with Godot --headless --path . --script res://tools/check_killua.gd
extends SceneTree

var failures := 0

func _initialize() -> void:
	verify.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func verify() -> void:
	var state := root.get_node("GameState")
	state.control_mode = 2 # In-memory touch mode; do not overwrite user settings.
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await scene_changed
	current_scene.btn_killua.pressed.emit()
	check(state.selected_character == "killua", "Roster selection")
	current_scene._on_training_pressed()
	await scene_changed
	var p = current_scene.p1_node
	var dummy = get_first_node_in_group("enemies")
	if p == null or dummy == null:
		push_error("Training setup failed")
		quit(1)
		return
	check(p.get_fighter_id() == "killua" and p.current_hp == 460, "Training fighter")
	var hud = current_scene.hud
	var mobile = hud._mobile_controls
	check(hud._player == p and mobile._player == p and mobile.visible, "Local touch/HUD binding")
	var screenshot_path := OS.get_environment("KILLUA_TRAINING_SCREENSHOT")
	if not screenshot_path.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(screenshot_path) == OK, "Save Training screenshot")
	p.set_physics_process(false)
	dummy.set_physics_process(false)
	var dirs := [Vector2.DOWN, Vector2(1,1), Vector2.RIGHT, Vector2(1,-1), Vector2.UP, Vector2(-1,-1), Vector2.LEFT, Vector2(-1,1)]
	for i in range(8):
		var dir: Vector2 = dirs[i].normalized()
		p.set_virtual_aim(dir)
		p._update_facing_from_aim()
		p.velocity = Vector2.ZERO
		p._update_animation(dir)
		check(p.facing_index == i and p.anim_sprite.frame == 0 and not p.anim_sprite.is_playing(), "Static facing %d" % i)
		p._process_normal_movement(dir, 1.0)
		p._update_animation(dir)
		check(p.anim_sprite.is_playing() and is_equal_approx(p.velocity.length(), 165.0), "Run speed and animation %d" % i)
	var start: Vector2 = p.global_position
	dummy.global_position = start + Vector2.RIGHT * 25
	p.set_virtual_aim(Vector2.RIGHT)
	p.trigger_virtual_attack(Vector2.RIGHT)
	for step in range(4):
		p._process_attack(p._attack_duration * 0.5)
		check(p._combo_step == step and p._attack_hit_applied, "Combo hit %d" % step)
		if step != 3:
			p.trigger_virtual_attack(Vector2.RIGHT)
		p._process_attack(p._attack_duration * 0.51)
	check(dummy.total_damage == 62 and dummy.velocity.x > 300, "Combo damage and finisher push")
	mobile._on_skill_released(0, Vector2.RIGHT, 1.0)
	p._physics_process(0.1)
	check(dummy.total_damage == 92 and p._skill_cooldowns[0] > 4, "Thunder Palm damage and cooldown")
	p._physics_process(0.14)
	mobile._on_skill_released(1, Vector2.RIGHT, 1.0)
	check(p.get_move_speed() > 250, "Godspeed active")
	p._physics_process(2.5)
	check(p.get_move_speed() == p.move_speed, "Godspeed expires")
	mobile._on_dash_button_pressed()
	check(p._is_dashing and p._dash_cooldown_timer > 0.0, "Touch dash")
	p._process_dash(0.12)
	var gojo = load("res://scenes/player/gojo.tscn").instantiate()
	current_scene.add_child(gojo)
	gojo.set_physics_process(false)
	state.selected_mode = state.GameMode.PVP
	gojo.global_position = p.global_position + Vector2.LEFT * 20
	gojo.aim_direction = Vector2.RIGHT
	mobile._on_skill_released(2, Vector2.LEFT, 1.0)
	gojo._start_attack()
	gojo._process_attack(0.08)
	check(p.current_hp == 460 and gojo.current_hp == 470 and p._guard_time == 0.0, "Whirlwind cancels and retaliates once")
	gojo._perform_attack_hit(gojo.get_combo_steps()[0])
	check(p.current_hp == 448 and gojo.current_hp == 470, "Consumed counter allows next hit")
	p.reset_for_round(start)
	check(p.current_hp == 460 and p._skill_cooldowns == [0.0,0.0,0.0] and p.get_move_speed() == 165.0, "Round reset")
	state.selected_mode = state.GameMode.TRAINING
	var sparring = current_scene.get_node("SparringDummy")
	sparring.set_physics_process(false)
	p.global_position = sparring.global_position + Vector2.DOWN * 30
	sparring._physics_process(0.016)
	sparring._physics_process(0.6)
	check(sparring.hit_label.text == "COUNTER NOW!", "Sparring dummy telegraph")
	mobile._on_skill_released(2, Vector2.UP, 1.0)
	sparring._physics_process(0.21)
	check(p.current_hp == 460 and sparring.current_hp == 470 and sparring.is_stunned(), "Training dummy strike countered")
	sparring.velocity = Vector2.ZERO
	for frame in range(210):
		sparring._physics_process(1.0 / 60.0)
	check(p.current_hp == 450, "Unblocked dummy strike deals ten damage")
	p.global_position = start
	for frame in range(180):
		sparring._physics_process(1.0 / 60.0)
	check(p.current_hp == 450, "Dummy cannot hit outside reach")
	unload_current_scene()
	await process_frame
	await create_timer(1.5).timeout
	print("Killua Training checks: %d failures" % failures)
	quit(1 if failures else 0)
