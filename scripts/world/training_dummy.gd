class_name TrainingDummy
extends CharacterBody2D

signal hp_changed(current_hp: int, max_hp: int)
signal defeated

const HIT_EFFECT_SCRIPT := preload("res://scripts/vfx/hit_effect.gd")
const DAMAGE_INDICATOR_SCRIPT := preload("res://scripts/vfx/damage_indicator.gd")
const TEX_STUNNED := preload("res://assets/sprites/vfx/vfx_stunned.png")

@export var max_hp: int = 500
@export var knockback_friction: float = 1150.0
@export var respawn_delay: float = 1.6

@onready var body_visual: Node2D = $Visual
@onready var hit_label: Label = $HitLabel

var current_hp: int = 500
var hit_count: int = 0
var total_damage: int = 0
var _flash_timer: float = 0.0
var _stun_timer: float = 0.0
var _wobble_time: float = 0.0
var _wobble_strength: float = 0.0
var _is_defeated: bool = false
var _respawn_timer: float = 0.0
var _display_hp: float = 500.0
var _spawn_position: Vector2 = Vector2.ZERO
var _stun_sprite: Sprite2D
var _stun_anim_time: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	_display_hp = float(max_hp)
	_spawn_position = global_position
	_stun_sprite = Sprite2D.new()
	_stun_sprite.texture = TEX_STUNNED
	_stun_sprite.hframes = 16
	_stun_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stun_sprite.position = Vector2(0.0, -30.0)
	_stun_sprite.z_index = 25
	_stun_sprite.visible = false
	add_child(_stun_sprite)
	_update_label()
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_defeated:
		if _stun_sprite:
			_stun_sprite.visible = false
		_respawn_timer -= delta
		body_visual.modulate = Color(1.0, 0.35, 0.35, clampf(_respawn_timer / respawn_delay, 0.15, 0.75))
		if _respawn_timer <= 0.0:
			_respawn()
		queue_redraw()
		return

	if velocity.length_squared() > 1.0:
		move_and_slide()
		velocity = velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	else:
		velocity = Vector2.ZERO

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_stun_anim_time += delta
		if _stun_sprite:
			_stun_sprite.visible = true
			_stun_sprite.frame = int(floor(_stun_anim_time * 12.0)) % 16
		if _stun_timer <= 0.0:
			if _stun_sprite:
				_stun_sprite.visible = false
			_stun_anim_time = 0.0
			_update_label()
	elif _stun_sprite and _stun_sprite.visible:
		_stun_sprite.visible = false
		_stun_anim_time = 0.0

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer > 0.0:
			body_visual.modulate = Color(2.3, 0.32, 0.32, 1.0)
		else:
			body_visual.modulate = Color(1.0, 0.88, 0.72, 1.0) if _stun_timer > 0.0 else Color.WHITE
	elif _stun_timer > 0.0:
		body_visual.modulate = Color(1.0, 0.88, 0.72, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if _wobble_strength > 0.01:
		_wobble_time += delta * 30.0
		_wobble_strength = move_toward(_wobble_strength, 0.0, delta * 3.8)
		body_visual.rotation = sin(_wobble_time) * 0.24 * _wobble_strength
	elif _stun_timer > 0.0:
		body_visual.rotation = sin(Time.get_ticks_msec() * 0.045) * 0.05
	else:
		body_visual.rotation = 0.0

	if absf(_display_hp - float(current_hp)) > 0.5:
		_display_hp = move_toward(_display_hp, float(current_hp), 220.0 * delta)
		queue_redraw()


func _draw() -> void:
	# Pixel-art overhead HP bar
	var bar_w := 38.0
	var bar_h := 5.0
	var bar_pos := Vector2(-bar_w * 0.5, -51.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.05, 0.1, 0.92))
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.14, 0.12, 0.2, 0.95))

	var trail_ratio := clampf(_display_hp / float(max_hp), 0.0, 1.0)
	if trail_ratio > 0.0:
		draw_rect(Rect2(bar_pos, Vector2(bar_w * trail_ratio, bar_h)), Color(1.0, 0.82, 0.35, 0.9))

	var hp_ratio := clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	if hp_ratio > 0.0:
		var fill_col := Color(0.28, 0.92, 0.52, 1.0) if hp_ratio > 0.5 else (Color(0.98, 0.72, 0.2, 1.0) if hp_ratio > 0.25 else Color(0.96, 0.24, 0.3, 1.0))
		draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), fill_col)


func is_stunned() -> bool:
	return _stun_timer > 0.0


func apply_pull(pull_vel: Vector2, delta: float) -> void:
	if _is_defeated:
		return
	var was_stunned := _stun_timer > 0.0
	velocity = velocity.lerp(pull_vel, clampf(delta * 16.0, 0.0, 1.0))
	_stun_timer = maxf(_stun_timer, 0.25)
	if not was_stunned:
		_update_label()


func apply_hit(damage: int, knockback: Vector2 = Vector2.ZERO, stun_duration: float = 0.35, hit_pos: Vector2 = Vector2.ZERO, is_heavy: bool = false) -> void:
	if _is_defeated:
		return

	hit_count += 1
	total_damage += damage
	current_hp = maxi(0, current_hp - damage)
	_flash_timer = 0.14
	_stun_timer = maxf(_stun_timer, stun_duration)
	_wobble_strength = 1.35 if is_heavy else 0.95
	_wobble_time = 0.0

	if knockback.length_squared() > 0.01:
		velocity = knockback

	var fx_pos := hit_pos if hit_pos != Vector2.ZERO else global_position + Vector2(0.0, -24.0)
	_spawn_hit_effect(fx_pos, is_heavy)
	_spawn_damage_indicator(global_position + Vector2(0.0, -48.0), damage, is_heavy)

	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0:
		_is_defeated = true
		_respawn_timer = respawn_delay
		defeated.emit()

	_update_label()
	queue_redraw()


func take_hit(amount: int = 1, _from_pos: Vector2 = Vector2.ZERO) -> void:
	apply_hit(amount, Vector2.ZERO, 0.3, global_position + Vector2(0.0, -24.0), false)


func _respawn() -> void:
	_is_defeated = false
	current_hp = max_hp
	_display_hp = float(max_hp)
	velocity = Vector2.ZERO
	_stun_timer = 0.0
	_flash_timer = 0.0
	body_visual.modulate = Color.WHITE
	body_visual.rotation = 0.0
	global_position = _spawn_position
	hp_changed.emit(current_hp, max_hp)
	_update_label()
	queue_redraw()


func _spawn_hit_effect(world_pos: Vector2, is_heavy: bool) -> void:
	var fx := Node2D.new()
	fx.set_script(HIT_EFFECT_SCRIPT)
	get_parent().add_child(fx)
	fx.setup(world_pos, is_heavy)


func _spawn_damage_indicator(world_pos: Vector2, amount: int, is_heavy: bool) -> void:
	var dmg := Node2D.new()
	dmg.set_script(DAMAGE_INDICATOR_SCRIPT)
	get_parent().add_child(dmg)
	dmg.setup(world_pos, amount, is_heavy)


func _update_label() -> void:
	if hit_label == null:
		return
	if _is_defeated:
		hit_label.text = "K.O.  [0/%d]" % max_hp
		hit_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.35, 1.0))
	elif _stun_timer > 0.0:
		hit_label.text = "STUNNED  %d/%d" % [current_hp, max_hp]
		hit_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42, 1.0))
	else:
		hit_label.text = "DUMMY  %d/%d" % [current_hp, max_hp]
		hit_label.add_theme_color_override("font_color", Color(0.42, 0.94, 1.0, 1.0))
