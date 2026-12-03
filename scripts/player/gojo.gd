class_name GojoPlayer
extends CharacterBody2D

signal dash_cooldown_changed(remaining: float, max_cooldown: float)
signal facing_changed(dir_name: String, aim_vector: Vector2)
signal dashed(dash_dir: Vector2)
signal attack_landed(combo_step: int, is_heavy: bool)
signal hp_changed(current_hp: int, max_hp: int)
signal skill_cooldown_changed(skill_index: int, remaining: float, max_cooldown: float)
signal camera_shake_requested(amount: float)
signal died(player: GojoPlayer)

const DIR_NAMES: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const CELL_SIZE := 64
# Local palm offsets for frame 1 of hook2 (Blue) and straight (Red) per facing_index
const BLUE_CAST_HAND_OFFSETS: Array[Vector2] = [
	Vector2(4.0, -15.0),
	Vector2(7.0, -18.0),
	Vector2(17.0, -27.0),
	Vector2(11.0, -39.0),
	Vector2(-7.0, -45.0),
	Vector2(-17.0, -42.0),
	Vector2(-22.0, -33.0),
	Vector2(-20.0, -21.0),
]
const RED_CAST_HAND_OFFSETS: Array[Vector2] = [
	Vector2(-7.0, -10.0),
	Vector2(22.0, -16.0),
	Vector2(27.0, -30.0),
	Vector2(22.0, -44.0),
	Vector2(8.0, -52.0),
	Vector2(-23.0, -44.0),
	Vector2(-28.0, -30.0),
	Vector2(-23.0, -16.0),
]

const DASH_GHOST_SCRIPT := preload("res://scripts/vfx/dash_ghost.gd")
const DASH_BURST_SCRIPT := preload("res://scripts/vfx/dash_burst.gd")
const ATTACK_VFX_SCRIPT := preload("res://scripts/vfx/attack_vfx.gd")
const SKILL_BLUE_SCRIPT := preload("res://scripts/skills/gojo_blue.gd")
const SKILL_RED_SCRIPT := preload("res://scripts/skills/gojo_red.gd")
const SKILL_PURPLE_SCRIPT := preload("res://scripts/skills/gojo_purple.gd")
const HIT_EFFECT_SCRIPT := preload("res://scripts/vfx/hit_effect.gd")
const DAMAGE_INDICATOR_SCRIPT := preload("res://scripts/vfx/damage_indicator.gd")
const TEX_STUNNED := preload("res://assets/sprites/vfx/vfx_stunned.png")

# 4-hit basic attack combo:
# 0: Hook Punch (Right), 1: Hook Punch (Left), 2: Straight Punch, 3: Strong Back Kick (Knockback)
const COMBO_STEPS: Array[Dictionary] = [
	{
		"name": "hook1",
		"damage": 12,
		"duration": 0.21,
		"active_time": 0.06,
		"range": 44.0,
		"arc_deg": 125.0,
		"lunge_speed": 115.0,
		"stun": 0.36,
		"knockback": 0.0,
		"vfx_style": 0,
		"is_heavy": false,
		"frames": 3,
	},
	{
		"name": "hook2",
		"damage": 14,
		"duration": 0.21,
		"active_time": 0.06,
		"range": 44.0,
		"arc_deg": 125.0,
		"lunge_speed": 120.0,
		"stun": 0.36,
		"knockback": 0.0,
		"vfx_style": 1,
		"is_heavy": false,
		"frames": 3,
	},
	{
		"name": "straight",
		"damage": 18,
		"duration": 0.22,
		"active_time": 0.065,
		"range": 54.0,
		"arc_deg": 75.0,
		"lunge_speed": 170.0,
		"stun": 0.42,
		"knockback": 0.0,
		"vfx_style": 2,
		"is_heavy": false,
		"frames": 3,
	},
	{
		"name": "kick",
		"damage": 30,
		"duration": 0.32,
		"active_time": 0.085,
		"range": 56.0,
		"arc_deg": 165.0,
		"lunge_speed": 190.0,
		"stun": 0.65,
		"knockback": 390.0,
		"vfx_style": 3,
		"is_heavy": true,
		"frames": 4,
	},
]

@export_group("Movement")
@export var move_speed: float = 152.0
@export var acceleration: float = 1650.0
@export var friction: float = 1450.0

@export_group("Limitless Dash")
@export var dash_speed: float = 470.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.65
@export var ghost_interval: float = 0.026

@export_group("Combat Stats")
@export var max_hp: int = 500

@export_group("Limitless Skills")
@export var blue_cooldown: float = 8.0
@export var red_cooldown: float = 10.0
@export var purple_cooldown: float = 20.0

@export_group("Basic Combo")
@export var combo_reset_window: float = 0.55
@export var finisher_recovery: float = 0.18

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow_sprite: Sprite2D = $Shadow
@onready var dash_glow: Sprite2D = $DashGlow
@onready var aim_indicator: Node2D = $AimIndicator

var facing_index: int = 0
var aim_direction: Vector2 = Vector2.DOWN
var current_hp: int = 500

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.DOWN
var _ghost_timer: float = 0.0
var _last_dir_reported: int = -1
var _rmb_was_down: bool = false
var _lmb_was_down: bool = false

var _is_attacking: bool = false
var _combo_step: int = 0
var _attack_elapsed: float = 0.0
var _attack_duration: float = 0.0
var _attack_hit_applied: bool = false
var _attack_dir: Vector2 = Vector2.DOWN
var _attack_buffered: bool = false
var _combo_reset_timer: float = 0.0
var _finisher_cooldown: float = 0.0
var _sprite_base_pos: Vector2 = Vector2(0.0, -26.0)

# Limitless Skills state: "" | "blue" | "red" | "purple"
var _casting_skill: String = ""
var _skill_cooldowns: Array[float] = [0.0, 0.0, 0.0]
var _hit_flash_timer: float = 0.0
var _stun_timer: float = 0.0
var _stun_anim_time: float = 0.0
var _stun_sprite: Sprite2D

# Mobile virtual joystick & PvP multiplayer state
var is_local_controlled: bool = true
var player_slot: int = 1
var combat_locked: bool = false
var _virtual_move_vec: Vector2 = Vector2.ZERO
var _virtual_aim_active: bool = false
var _virtual_aim_dir: Vector2 = Vector2.DOWN
var _virtual_aim_strength: float = 0.65
var _virtual_attack_held: bool = false
var _net_sync_timer: float = 0.0
var _net_target_pos: Vector2 = Vector2.ZERO
var _pvp_tag_label: Label


func get_fighter_id() -> String:
	return "gojo"


func get_combo_steps() -> Array[Dictionary]:
	return COMBO_STEPS


func _ready() -> void:
	add_to_group("players")
	current_hp = max_hp
	_net_target_pos = global_position
	_ensure_input_actions()
	_build_sprite_frames()
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim_sprite.animation = "run_S"
	anim_sprite.frame = 0
	anim_sprite.stop()
	_sprite_base_pos = anim_sprite.position
	if dash_glow:
		dash_glow.modulate.a = 0.0
	_stun_sprite = Sprite2D.new()
	_stun_sprite.texture = TEX_STUNNED
	_stun_sprite.hframes = 16
	_stun_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stun_sprite.position = Vector2(0.0, -34.0)
	_stun_sprite.z_index = 25
	_stun_sprite.visible = false
	add_child(_stun_sprite)

	if GameState.selected_mode == GameState.GameMode.PVP:
		_build_pvp_tag()
		if not is_local_controlled and aim_indicator:
			aim_indicator.visible = false

	dash_cooldown_changed.emit(0.0, dash_cooldown)
	hp_changed.emit(current_hp, max_hp)
	skill_cooldown_changed.emit(0, 0.0, blue_cooldown)
	skill_cooldown_changed.emit(1, 0.0, red_cooldown)
	skill_cooldown_changed.emit(2, 0.0, purple_cooldown)


func _build_pvp_tag() -> void:
	_pvp_tag_label = Label.new()
	_pvp_tag_label.text = "P1" if player_slot == 1 else "P2"
	_pvp_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_tag_label.position = Vector2(-14.0, -64.0)
	_pvp_tag_label.custom_minimum_size = Vector2(28.0, 12.0)
	_pvp_tag_label.add_theme_font_size_override("font_size", 8)
	var col := Color(0.38, 0.92, 1.0, 1.0) if player_slot == 1 else Color(1.0, 0.35, 0.52, 1.0)
	_pvp_tag_label.add_theme_color_override("font_color", col)
	_pvp_tag_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.12, 1.0))
	_pvp_tag_label.add_theme_constant_override("outline_size", 2)
	_pvp_tag_label.z_index = 30
	add_child(_pvp_tag_label)


func reset_for_round(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	_net_target_pos = spawn_pos
	velocity = Vector2.ZERO
	current_hp = max_hp
	_is_dashing = false
	_dash_timer = 0.0
	_dash_cooldown_timer = 0.0
	_cancel_attack()
	_combo_step = 0
	_combo_reset_timer = 0.0
	_finisher_cooldown = 0.0
	_casting_skill = ""
	_skill_cooldowns = [0.0, 0.0, 0.0]
	_hit_flash_timer = 0.0
	_stun_timer = 0.0
	if anim_sprite:
		anim_sprite.modulate = Color.WHITE
	if _stun_sprite:
		_stun_sprite.visible = false
	hp_changed.emit(current_hp, max_hp)
	dash_cooldown_changed.emit(0.0, dash_cooldown)
	skill_cooldown_changed.emit(0, 0.0, blue_cooldown)
	skill_cooldown_changed.emit(1, 0.0, red_cooldown)
	skill_cooldown_changed.emit(2, 0.0, purple_cooldown)
	queue_redraw()


func set_virtual_move(vec: Vector2) -> void:
	_virtual_move_vec = vec


func set_virtual_aim(dir: Vector2, strength: float = 0.65) -> void:
	if dir.length_squared() > 0.001:
		_virtual_aim_active = true
		_virtual_aim_dir = dir.normalized()
		_virtual_aim_strength = clampf(strength, 0.2, 1.0)
		aim_direction = _virtual_aim_dir


func get_aim_direction() -> Vector2:
	return aim_direction if aim_direction.length_squared() > 0.001 else Vector2.DOWN


func get_aim_world_position(max_range: float) -> Vector2:
	if is_local_controlled and not _virtual_aim_active and not GameState.is_touch_controls_active():
		var target_pos := get_global_mouse_position()
		var offset := target_pos - global_position
		if offset.length() > max_range:
			target_pos = global_position + offset.normalized() * max_range
		return target_pos
	return global_position + get_aim_direction() * (max_range * _virtual_aim_strength)


func set_virtual_attack_held(held: bool) -> void:
	_virtual_attack_held = held


func trigger_virtual_attack(dir: Vector2) -> void:
	if not is_local_controlled or combat_locked or _stun_timer > 0.0:
		return
	if dir.length_squared() > 0.001:
		set_virtual_aim(dir, _virtual_aim_strength)
	if not _is_dashing and _casting_skill.is_empty():
		if _is_attacking:
			if _attack_elapsed >= _attack_duration * 0.35 and _combo_step < get_combo_steps().size() - 1:
				_attack_buffered = true
		elif _finisher_cooldown <= 0.0:
			_start_attack()


func trigger_virtual_dash(dir: Vector2 = Vector2.ZERO) -> void:
	if not is_local_controlled or combat_locked or _stun_timer > 0.0:
		return
	var dash_dir := dir if dir.length_squared() > 0.001 else aim_direction
	if not _is_dashing and _casting_skill.is_empty() and _dash_cooldown_timer <= 0.0:
		_cancel_attack()
		_start_dash(dash_dir)


func trigger_virtual_skill(skill_index: int, dir: Vector2, strength: float = 0.65) -> void:
	if not is_local_controlled or combat_locked or _stun_timer > 0.0:
		return
	if dir.length_squared() > 0.001:
		set_virtual_aim(dir, strength)
	if not _casting_skill.is_empty() or _is_dashing:
		return
	if skill_index == 0 and _skill_cooldowns[0] <= 0.0:
		_cast_blue()
	elif skill_index == 1 and _skill_cooldowns[1] <= 0.0:
		_cast_red()
	elif skill_index == 2 and _skill_cooldowns[2] <= 0.0:
		_cast_purple()


func get_valid_targets() -> Array[Node2D]:
	var targets: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and node != self:
			targets.append(node as Node2D)
	if GameState.selected_mode == GameState.GameMode.PVP:
		for node in get_tree().get_nodes_in_group("players"):
			if node is Node2D and node != self:
				targets.append(node as Node2D)
	return targets


func _ensure_input_actions() -> void:
	var fallback := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"dash": [KEY_SPACE, KEY_SHIFT],
		"attack": [KEY_J],
		"skill_blue": [KEY_1, KEY_Q],
		"skill_red": [KEY_2, KEY_E],
		"skill_purple": [KEY_3, KEY_R],
	}
	for action_name in fallback:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			for keycode in fallback[action_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = keycode
				InputMap.action_add_event(action_name, ev)


func _build_sprite_frames() -> void:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var fighter_id := get_fighter_id()
	var prefix := "res://assets/sprites/%s/%s_" % [fighter_id, fighter_id]
	var run_tex := load(prefix + "run.png") as Texture2D
	var dash_tex := load(prefix + "dash.png") as Texture2D
	var hook1_tex := load(prefix + "attack_hook1.png") as Texture2D
	var hook2_tex := load(prefix + "attack_hook2.png") as Texture2D
	var straight_tex := load(prefix + "attack_straight.png") as Texture2D
	var kick_tex := load(prefix + "attack_kick.png") as Texture2D

	for row in range(DIR_NAMES.size()):
		var dname := DIR_NAMES[row]
		_add_sheet_anim(sf, "run_" + dname, run_tex, row, 6, 12.0, true)
		_add_sheet_anim(sf, "dash_" + dname, dash_tex, row, 2, 16.0, true)
		_add_sheet_anim(sf, "hook1_" + dname, hook1_tex, row, 3, 14.0, false)
		_add_sheet_anim(sf, "hook2_" + dname, hook2_tex, row, 3, 14.0, false)
		_add_sheet_anim(sf, "straight_" + dname, straight_tex, row, 3, 14.0, false)
		_add_sheet_anim(sf, "kick_" + dname, kick_tex, row, 4, 14.0, false)

	anim_sprite.sprite_frames = sf


func _add_sheet_anim(sf: SpriteFrames, anim_name: String, sheet: Texture2D, row: int, cols: int, fps: float, loop: bool) -> void:
	if sheet == null:
		return
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for col in range(cols):
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * CELL_SIZE, row * CELL_SIZE, CELL_SIZE, CELL_SIZE)
		sf.add_frame(anim_name, atlas)


func _physics_process(delta: float) -> void:
	# Dash cooldown tick
	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
		dash_cooldown_changed.emit(_dash_cooldown_timer, dash_cooldown)

	# Skill cooldown ticks
	var max_cds: Array[float] = [blue_cooldown, red_cooldown, purple_cooldown]
	for i in range(3):
		if _skill_cooldowns[i] > 0.0:
			_skill_cooldowns[i] = maxf(0.0, _skill_cooldowns[i] - delta)
			skill_cooldown_changed.emit(i, _skill_cooldowns[i], max_cds[i])

	# Hit flash & stun tick
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		anim_sprite.modulate = Color(2.2, 0.35, 0.35, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_stun_anim_time += delta
		if _stun_sprite:
			_stun_sprite.visible = true
			_stun_sprite.frame = int(floor(_stun_anim_time * 12.0)) % 16
	elif _stun_sprite and _stun_sprite.visible:
		_stun_sprite.visible = false
		_stun_anim_time = 0.0

	# Combo timers
	if _finisher_cooldown > 0.0:
		_finisher_cooldown = maxf(0.0, _finisher_cooldown - delta)
	if not _is_attacking and _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	# Remote PvP player: interpolate position & process local attack/dash timers
	if not is_local_controlled:
		if _is_dashing:
			_process_dash(delta)
		elif _is_attacking:
			_process_attack(delta)
		global_position = global_position.lerp(_net_target_pos, minf(1.0, delta * 18.0))
		_update_facing_from_aim()
		_update_animation(Vector2.ZERO)
		_update_visual_polish(delta)
		if not _casting_skill.is_empty():
			queue_redraw()
		return

	_update_mouse_facing()

	if combat_locked or _stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		move_and_slide()
		_update_animation(Vector2.ZERO)
		_update_visual_polish(delta)
		_maybe_send_net_sync(delta)
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _virtual_move_vec.length_squared() > 0.01:
		input_vec = _virtual_move_vec

	var touch_mode := GameState.is_touch_controls_active()

	# Trigger Limitless Skills (1/Q: Blue, 2/E: Red, 3/R: Purple)
	if _casting_skill.is_empty() and not _is_dashing:
		if Input.is_action_just_pressed("skill_blue") and _skill_cooldowns[0] <= 0.0:
			_cast_blue()
		elif Input.is_action_just_pressed("skill_red") and _skill_cooldowns[1] <= 0.0:
			_cast_red()
		elif Input.is_action_just_pressed("skill_purple") and _skill_cooldowns[2] <= 0.0:
			_cast_purple()

	# Trigger Limitless Dash (Space / Shift / Right Mouse Button edge-triggered)
	var rmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not touch_mode
	var rmb_just_pressed := rmb_down and not _rmb_was_down
	_rmb_was_down = rmb_down
	var dash_pressed := Input.is_action_just_pressed("dash") or rmb_just_pressed
	if dash_pressed and not _is_dashing and _casting_skill.is_empty() and _dash_cooldown_timer <= 0.0:
		_cancel_attack()
		_start_dash(input_vec)

	# Desktop attacks are press-based: one mouse click starts or buffers one combo step.
	# The phone ATK stick keeps its hold-to-auto-chain behavior.
	var lmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not touch_mode
	var lmb_just_pressed := lmb_down and not _lmb_was_down
	_lmb_was_down = lmb_down
	var attack_requested := Input.is_action_just_pressed("attack") or lmb_just_pressed or _virtual_attack_held
	if attack_requested and not _is_dashing and _casting_skill.is_empty():
		if _is_attacking:
			if _attack_elapsed >= _attack_duration * 0.35 and _combo_step < get_combo_steps().size() - 1:
				_attack_buffered = true
		elif _finisher_cooldown <= 0.0:
			_start_attack()

	if _is_dashing:
		_process_dash(delta)
	elif not _casting_skill.is_empty():
		velocity = Vector2.ZERO
	elif _is_attacking:
		_process_attack(delta)
	else:
		_process_normal_movement(input_vec, delta)

	move_and_slide()
	_update_animation(input_vec)
	_update_visual_polish(delta)
	if not _casting_skill.is_empty():
		queue_redraw()
	_maybe_send_net_sync(delta)


func _update_mouse_facing() -> void:
	if not GameState.is_touch_controls_active():
		_virtual_aim_active = false
		var mouse_world := get_global_mouse_position()
		var to_mouse := mouse_world - global_position
		if to_mouse.length_squared() > 4.0:
			aim_direction = to_mouse.normalized()
	_update_facing_from_aim()


func _update_facing_from_aim() -> void:
	var facing_vec := _attack_dir if _is_attacking else aim_direction
	# Map angle to 8 directions matching rows:
	# 0=S (90 deg), 1=SE (45), 2=E (0), 3=NE (-45), 4=N (-90), 5=NW (-135), 6=W (180), 7=SW (135)
	var angle_deg := rad_to_deg(facing_vec.angle())  # 0 = E, +90 = S, -90 = N
	# Shift so S (+90 deg) = 0 and goes counter-clockwise: S, SE, E, NE, N, NW, W, SW
	var shifted := fposmod(90.0 - angle_deg + 22.5, 360.0)
	facing_index = int(floor(shifted / 45.0)) % 8

	if aim_indicator:
		aim_indicator.rotation = aim_direction.angle()

	if facing_index != _last_dir_reported:
		_last_dir_reported = facing_index
		facing_changed.emit(DIR_NAMES[facing_index], aim_direction)


func get_move_speed() -> float:
	return move_speed


func _process_normal_movement(input_vec: Vector2, delta: float) -> void:
	if input_vec.length_squared() > 0.01:
		var target_vel := input_vec.normalized() * get_move_speed()
		velocity = velocity.move_toward(target_vel, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


func _start_attack(from_remote: bool = false) -> void:
	var step_data: Dictionary = get_combo_steps()[_combo_step]
	_is_attacking = true
	_attack_elapsed = 0.0
	_attack_duration = float(step_data["duration"])
	_attack_hit_applied = false
	_attack_buffered = false
	_attack_dir = aim_direction.normalized() if aim_direction.length_squared() > 0.001 else Vector2.DOWN

	var lunge_speed: float = float(step_data["lunge_speed"])
	velocity = _attack_dir * lunge_speed
	SoundManager.play("attack_heavy" if bool(step_data["is_heavy"]) else "attack_light", -2.0)

	if not from_remote and NetworkManager.is_online and is_local_controlled:
		_rpc_remote_action.rpc("attack", _attack_dir, _combo_step)


func _process_attack(delta: float) -> void:
	_attack_elapsed += delta
	var step_data: Dictionary = get_combo_steps()[_combo_step]

	# Smoothly decelerate lunge
	velocity = velocity.move_toward(Vector2.ZERO, friction * 1.15 * delta)

	if not _attack_hit_applied and _attack_elapsed >= float(step_data["active_time"]):
		_attack_hit_applied = true
		_spawn_attack_vfx(int(step_data["vfx_style"]), _attack_dir)
		if bool(step_data["is_heavy"]):
			_spawn_dash_ghost()
		_perform_attack_hit(step_data)

	if _attack_elapsed >= _attack_duration:
		_is_attacking = false
		if _combo_step >= get_combo_steps().size() - 1:
			_combo_step = 0
			_combo_reset_timer = 0.0
			_finisher_cooldown = finisher_recovery
			_attack_buffered = false
		else:
			_combo_step += 1
			_combo_reset_timer = combo_reset_window
			if _attack_buffered:
				_start_attack()


func _cancel_attack() -> void:
	_is_attacking = false
	_attack_buffered = false
	_attack_hit_applied = false


func _perform_attack_hit(step_data: Dictionary) -> void:
	# In PvP, only the attacker's local instance computes & dispatches hit damage to avoid double-hits
	if NetworkManager.is_online and not is_local_controlled:
		return

	var atk_range: float = float(step_data["range"])
	var half_arc_cos: float = cos(deg_to_rad(float(step_data["arc_deg"]) * 0.5))
	var dmg: int = int(step_data["damage"])
	var stun_dur: float = float(step_data["stun"])
	var kb_force: float = float(step_data["knockback"])
	var is_heavy: bool = bool(step_data["is_heavy"])

	var landed := false
	for enemy in get_valid_targets():
		var to_enemy := enemy.global_position - global_position
		var dist := to_enemy.length()
		if dist > atk_range:
			continue

		var dir_to_enemy := to_enemy.normalized() if dist > 0.001 else _attack_dir
		if dist > 18.0 and dir_to_enemy.dot(_attack_dir) < half_arc_cos:
			continue

		var kb_vec := dir_to_enemy * kb_force if kb_force > 0.0 else Vector2.ZERO
		var hit_pos := enemy.global_position + Vector2(0.0, -22.0) - dir_to_enemy * 6.0
		if enemy.has_method("try_counter_contact") and enemy.try_counter_contact(self):
			continue
		if enemy.has_method("apply_hit"):
			enemy.apply_hit(dmg, kb_vec, stun_dur, hit_pos, is_heavy)
			landed = true
		elif enemy.has_method("take_hit"):
			enemy.take_hit(dmg, global_position)
			landed = true

	if landed:
		attack_landed.emit(_combo_step + 1, is_heavy)


func _spawn_attack_vfx(vfx_style: int, dir: Vector2) -> void:
	var vfx := Node2D.new()
	vfx.set_script(ATTACK_VFX_SCRIPT)
	var height_offset := -20.0 if vfx_style == 3 else -24.0
	var anchor_offset := Vector2(0.0, height_offset) + dir * 4.0
	vfx.global_position = global_position + anchor_offset
	get_parent().add_child(vfx)
	vfx.setup(vfx_style, dir, self, anchor_offset)


func _start_dash(input_vec: Vector2, from_remote: bool = false) -> void:
	_is_dashing = true
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	_ghost_timer = 0.0

	if input_vec.length_squared() > 0.01:
		_dash_direction = input_vec.normalized()
	else:
		_dash_direction = aim_direction

	velocity = _dash_direction * dash_speed
	dash_cooldown_changed.emit(_dash_cooldown_timer, dash_cooldown)
	dashed.emit(_dash_direction)
	SoundManager.play("dash", -1.5)

	_spawn_dash_burst()
	_spawn_dash_ghost()

	if not from_remote and NetworkManager.is_online and is_local_controlled:
		_rpc_remote_action.rpc("dash", _dash_direction, 0)


func _process_dash(delta: float) -> void:
	_dash_timer -= delta
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = ghost_interval
		_spawn_dash_ghost()

	# Smooth high-speed burst easing slightly near end
	var progress := 1.0 - clampf(_dash_timer / dash_duration, 0.0, 1.0)
	velocity = _dash_direction * lerpf(dash_speed, move_speed * 1.15, progress * progress)

	if _dash_timer <= 0.0:
		_is_dashing = false


func _update_animation(_input_vec: Vector2) -> void:
	var dname := DIR_NAMES[facing_index]

	if _is_dashing:
		var target_anim := "dash_" + dname
		anim_sprite.speed_scale = 1.0
		if anim_sprite.animation != target_anim or not anim_sprite.is_playing():
			var prev_frame := anim_sprite.frame
			anim_sprite.play(target_anim)
			var max_f := anim_sprite.sprite_frames.get_frame_count(target_anim)
			if max_f > 0:
				anim_sprite.frame = prev_frame % max_f
	elif not _casting_skill.is_empty():
		# Pose for skills: Blue (both hands raised), Red (one arm raised), Purple (channeling stance)
		var pose_prefix := "straight_" if _casting_skill == "red" else "hook2_"
		var target_anim := pose_prefix + dname
		if anim_sprite.animation != target_anim:
			anim_sprite.animation = target_anim
		anim_sprite.stop()
		anim_sprite.frame = 1
	elif _is_attacking:
		var step_data: Dictionary = get_combo_steps()[_combo_step]
		var target_anim := String(step_data["name"]) + "_" + dname
		if anim_sprite.animation != target_anim:
			anim_sprite.animation = target_anim
		anim_sprite.stop()
		var active_t: float = float(step_data["active_time"])
		var total_frames: int = int(step_data["frames"])
		var frame_idx := 0
		if _attack_elapsed < active_t:
			frame_idx = 0
		elif total_frames == 4:
			var post_t := (_attack_elapsed - active_t) / maxf(0.001, _attack_duration - active_t)
			if post_t < 0.42:
				frame_idx = 1
			elif post_t < 0.76:
				frame_idx = 2
			else:
				frame_idx = 3
		else:
			var post_t := (_attack_elapsed - active_t) / maxf(0.001, _attack_duration - active_t)
			frame_idx = 1 if post_t < 0.55 else 2
		anim_sprite.frame = clampi(frame_idx, 0, total_frames - 1)
	elif velocity.length() > 14.0:
		var target_anim := "run_" + dname
		# Reverse run cycle slightly when backpedaling away from cursor!
		var dot_val := velocity.normalized().dot(aim_direction)
		anim_sprite.speed_scale = -0.95 if dot_val < -0.35 else 1.0
		if anim_sprite.animation != target_anim or not anim_sprite.is_playing():
			var prev_frame := anim_sprite.frame
			anim_sprite.play(target_anim)
			var max_f := anim_sprite.sprite_frames.get_frame_count(target_anim)
			if max_f > 0:
				anim_sprite.frame = prev_frame % max_f
	else:
		# No idle animation: hold static frame 0 facing cursor
		var stand_anim := "run_" + dname
		if anim_sprite.animation != stand_anim:
			anim_sprite.animation = stand_anim
		anim_sprite.stop()
		anim_sprite.frame = 0


func _update_visual_polish(delta: float) -> void:
	if dash_glow:
		var target_alpha := 0.78 if _is_dashing else (0.35 if _is_attacking and _combo_step == 3 else 0.0)
		dash_glow.modulate.a = move_toward(dash_glow.modulate.a, target_alpha, delta * 6.5)

	# Subtle shadow squash while dashing
	if shadow_sprite:
		var target_sx := 1.25 if _is_dashing else 1.0
		shadow_sprite.scale.x = lerpf(shadow_sprite.scale.x, target_sx, delta * 14.0)

	# Keep pixel-art sprite crisp and un-distorted (attack poses are animated per-frame)
	anim_sprite.position = _sprite_base_pos
	anim_sprite.rotation = 0.0
	anim_sprite.scale = Vector2.ONE


func _spawn_dash_ghost() -> void:
	if anim_sprite.sprite_frames == null:
		return
	var tex := anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
	if tex == null:
		return
	var ghost := Sprite2D.new()
	ghost.set_script(DASH_GHOST_SCRIPT)
	get_parent().add_child(ghost)
	ghost.setup(tex, anim_sprite.global_position, anim_sprite.offset, Color(0.28, 0.88, 1.0, 0.72))


func _spawn_dash_burst() -> void:
	var burst := Node2D.new()
	burst.set_script(DASH_BURST_SCRIPT)
	burst.global_position = global_position + Vector2(0, -10)
	get_parent().add_child(burst)


# --- Limitless Skills ---

func _cast_blue(from_remote: bool = false) -> void:
	_cancel_attack()
	velocity = Vector2.ZERO
	_casting_skill = "blue"
	_skill_cooldowns[0] = blue_cooldown
	skill_cooldown_changed.emit(0, blue_cooldown, blue_cooldown)
	camera_shake_requested.emit(3.5)
	SoundManager.play("blue_cast", -1.0)

	var orb := Node2D.new()
	orb.set_script(SKILL_BLUE_SCRIPT)
	orb.add_to_group("active_skills")
	get_parent().add_child(orb)
	var start_pos := global_position + get_cast_hand_offset("blue") + aim_direction * 32.0
	orb.setup(self, start_pos)
	orb.finished.connect(_on_skill_cast_ended)
	queue_redraw()

	if not from_remote and NetworkManager.is_online and is_local_controlled:
		_rpc_remote_action.rpc("blue", aim_direction, 0)


func _cast_red(from_remote: bool = false) -> void:
	_cancel_attack()
	velocity = Vector2.ZERO
	_casting_skill = "red"
	_skill_cooldowns[1] = red_cooldown
	skill_cooldown_changed.emit(1, red_cooldown, red_cooldown)
	camera_shake_requested.emit(2.5)
	SoundManager.play("red_charge", -1.0)

	var orb := Node2D.new()
	orb.set_script(SKILL_RED_SCRIPT)
	orb.add_to_group("active_skills")
	get_parent().add_child(orb)
	orb.setup(self)
	orb.charge_finished.connect(_on_skill_cast_ended)
	queue_redraw()

	if not from_remote and NetworkManager.is_online and is_local_controlled:
		_rpc_remote_action.rpc("red", aim_direction, 0)


func _cast_purple(from_remote: bool = false) -> void:
	_cancel_attack()
	velocity = Vector2.ZERO
	_casting_skill = "purple"
	_skill_cooldowns[2] = purple_cooldown
	skill_cooldown_changed.emit(2, purple_cooldown, purple_cooldown)
	camera_shake_requested.emit(4.0)
	SoundManager.play("purple_charge", -1.0)

	var orb := Node2D.new()
	orb.set_script(SKILL_PURPLE_SCRIPT)
	orb.add_to_group("active_skills")
	get_parent().add_child(orb)
	orb.setup(self)
	orb.launch_started.connect(_on_skill_cast_ended)
	queue_redraw()

	if not from_remote and NetworkManager.is_online and is_local_controlled:
		_rpc_remote_action.rpc("purple", aim_direction, 0)


func _on_skill_cast_ended() -> void:
	_casting_skill = ""
	queue_redraw()


func notify_skill_hit(is_heavy: bool) -> void:
	attack_landed.emit(4 if is_heavy else 1, is_heavy)


func notify_camera_shake(amount: float) -> void:
	camera_shake_requested.emit(amount)


# --- Basic Combat HP ---

func apply_pull(pull_vel: Vector2, delta: float) -> void:
	if _is_dashing or combat_locked:
		return
	global_position += pull_vel * delta
	_stun_timer = maxf(_stun_timer, 0.12)


func apply_hit(damage: int, knockback: Vector2 = Vector2.ZERO, stun_duration: float = 0.25, hit_pos: Vector2 = Vector2.ZERO, is_heavy: bool = false, from_remote: bool = false) -> void:
	if _is_dashing or combat_locked or current_hp <= 0:
		return
	if NetworkManager.is_online and not from_remote:
		_rpc_apply_hit.rpc(damage, knockback, stun_duration, hit_pos, is_heavy)
	_apply_hit_local(damage, knockback, stun_duration, hit_pos, is_heavy)


func _apply_hit_local(damage: int, knockback: Vector2, stun_duration: float, hit_pos: Vector2, is_heavy: bool) -> void:
	current_hp = maxi(0, current_hp - damage)
	_hit_flash_timer = 0.14
	if stun_duration > 0.0:
		_stun_timer = maxf(_stun_timer, stun_duration)
	if knockback.length_squared() > 0.01:
		velocity = knockback

	SoundManager.play("hit_heavy" if is_heavy else "hit_light", -1.0)

	var fx_pos := hit_pos if hit_pos != Vector2.ZERO else global_position + Vector2(0.0, -24.0)
	var fx := Node2D.new()
	fx.set_script(HIT_EFFECT_SCRIPT)
	get_parent().add_child(fx)
	fx.setup(fx_pos, is_heavy)

	var dmg := Node2D.new()
	dmg.set_script(DAMAGE_INDICATOR_SCRIPT)
	get_parent().add_child(dmg)
	dmg.setup(global_position + Vector2(0.0, -48.0), damage, is_heavy)

	hp_changed.emit(current_hp, max_hp)
	camera_shake_requested.emit(6.0 if is_heavy else 3.0)

	if current_hp <= 0:
		if GameState.selected_mode == GameState.GameMode.PVP:
			died.emit(self)
		else:
			# Reset HP in arena/training mode
			current_hp = max_hp
			hp_changed.emit(current_hp, max_hp)


# --- PvP Network Sync ---

func _maybe_send_net_sync(delta: float) -> void:
	if not NetworkManager.is_online or not is_local_controlled:
		return
	_net_sync_timer += delta
	if _net_sync_timer >= 0.04:
		_net_sync_timer = 0.0
		_rpc_sync_state.rpc(global_position, velocity, aim_direction, _virtual_aim_strength)


@rpc("any_peer", "unreliable_ordered")
func _rpc_sync_state(pos: Vector2, vel: Vector2, aim: Vector2, aim_str: float) -> void:
	if is_local_controlled:
		return
	_net_target_pos = pos
	velocity = vel
	aim_direction = aim
	_virtual_aim_strength = aim_str


@rpc("any_peer", "reliable")
func _rpc_remote_action(action_name: String, dir: Vector2, combo_idx: int) -> void:
	if is_local_controlled:
		return
	aim_direction = dir
	match action_name:
		"attack":
			_combo_step = clampi(combo_idx, 0, get_combo_steps().size() - 1)
			_start_attack(true)
		"dash":
			_cancel_attack()
			_start_dash(dir, true)
		"blue":
			_cast_blue(true)
		"red":
			_cast_red(true)
		"purple":
			_cast_purple(true)


@rpc("any_peer", "reliable")
func _rpc_apply_hit(damage: int, knockback: Vector2, stun_duration: float, hit_pos: Vector2, is_heavy: bool) -> void:
	if current_hp <= 0 or combat_locked:
		return
	_apply_hit_local(damage, knockback, stun_duration, hit_pos, is_heavy)


func get_cast_hand_offset(skill_name: String) -> Vector2:
	var idx := clampi(facing_index, 0, DIR_NAMES.size() - 1)
	if skill_name == "red":
		return RED_CAST_HAND_OFFSETS[idx]
	return BLUE_CAST_HAND_OFFSETS[idx]


func _draw() -> void:
	if _casting_skill.is_empty():
		return
	var pulse := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.018)
	if _casting_skill == "blue":
		var hand_pos := get_cast_hand_offset("blue")
		draw_circle(hand_pos, 6.0 * pulse, Color(0.28, 0.88, 1.0, 0.72))
		draw_circle(hand_pos, 2.8 * pulse, Color(0.85, 0.98, 1.0, 0.9))
		draw_arc(Vector2(0.0, -24.0), 20.0 * pulse, 0.0, TAU, 24, Color(0.25, 0.85, 1.0, 0.35), 1.5)
	elif _casting_skill == "red":
		var hand_pos := get_cast_hand_offset("red")
		draw_circle(hand_pos, 6.5 * pulse, Color(1.0, 0.2, 0.28, 0.75))
		draw_arc(Vector2(0.0, -24.0), 22.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.22, 0.28, 0.4), 1.5)
	elif _casting_skill == "purple":
		draw_arc(Vector2(0.0, -24.0), 26.0 * pulse, 0.0, TAU, 28, Color(0.76, 0.26, 1.0, 0.55), 2.0)
