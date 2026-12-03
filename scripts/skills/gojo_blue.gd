extends Node2D

signal finished

const TEX_BLUE_ORB := preload("res://assets/sprites/vfx/vfx_blue_orb.png")
const TEX_BLUE_PULL := preload("res://assets/sprites/vfx/vfx_blue_pull.png")

const DURATION := 3.0
const DAMAGE_TICK := 0.5
const DAMAGE_AMOUNT := 10
const PULL_RADIUS := 190.0
const DAMAGE_RADIUS := 58.0
const FOLLOW_SPEED := 360.0
const MAX_CONTROL_RANGE := 260.0

var _caster: Node2D
var _elapsed: float = 0.0
var _tick_timer: float = 0.0
var _orb_sprite: Sprite2D
var _pull_sprite: Sprite2D
var _anim_time: float = 0.0


func setup(caster: Node2D, start_pos: Vector2) -> void:
	_caster = caster
	global_position = start_pos
	z_index = 22
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_pull_sprite = Sprite2D.new()
	_pull_sprite.texture = TEX_BLUE_PULL
	_pull_sprite.hframes = 12
	_pull_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pull_sprite.scale = Vector2(2.1, 2.1)
	_pull_sprite.modulate = Color(0.45, 0.88, 1.0, 0.82)
	_pull_sprite.material = add_mat
	add_child(_pull_sprite)

	_orb_sprite = Sprite2D.new()
	_orb_sprite.texture = TEX_BLUE_ORB
	_orb_sprite.hframes = 12
	_orb_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# arcane-orb core sits 4 px above frame center (origin=[68,104], Y0=-52 in 136x112)
	_orb_sprite.offset = Vector2(0.0, 4.0)
	_orb_sprite.scale = Vector2(1.85, 1.85)
	_orb_sprite.modulate = Color(0.55, 0.94, 1.0, 1.0)
	_orb_sprite.material = add_mat
	add_child(_orb_sprite)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_anim_time += delta
	_tick_timer += delta

	if _elapsed >= DURATION:
		finished.emit()
		queue_free()
		return

	# Follow aim cursor / mobile joystick smoothly within control range of caster
	var target_pos := global_position
	if is_instance_valid(_caster):
		if _caster.has_method("get_aim_world_position"):
			target_pos = _caster.get_aim_world_position(MAX_CONTROL_RANGE)
		else:
			target_pos = get_global_mouse_position()
			var offset := target_pos - _caster.global_position
			if offset.length() > MAX_CONTROL_RANGE:
				target_pos = _caster.global_position + offset.normalized() * MAX_CONTROL_RANGE
	global_position = global_position.move_toward(target_pos, FOLLOW_SPEED * delta)

	# Animate pixelfx spritesheets
	var orb_f := int(floor(_anim_time * 18.0)) % 12
	var pull_f := int(floor(_anim_time * 16.0)) % 12
	if _orb_sprite:
		_orb_sprite.frame = orb_f
		var pulse := 1.85 + 0.14 * sin(_anim_time * 12.0)
		_orb_sprite.scale = Vector2(pulse, pulse)
	if _pull_sprite:
		_pull_sprite.frame = pull_f
		_pull_sprite.rotation -= delta * 3.5

	# Pull enemies strongly toward the orb center & continuously stun them
	var targets: Array[Node2D] = _caster.get_valid_targets() if (is_instance_valid(_caster) and _caster.has_method("get_valid_targets")) else []
	for enemy in targets:
		var to_center := global_position - enemy.global_position
		var dist := to_center.length()
		if dist <= PULL_RADIUS:
			var pull_vel := Vector2.ZERO
			if dist > 4.0:
				var strength := lerpf(520.0, 260.0, dist / PULL_RADIUS)
				pull_vel = to_center.normalized() * strength
			if enemy.has_method("apply_pull"):
				enemy.apply_pull(pull_vel, delta)
			elif dist > 4.0:
				enemy.global_position += pull_vel * delta

	# Pull arena objects toward the orb center
	for node in get_tree().get_nodes_in_group("pullable_objects"):
		if not (node is Node2D):
			continue
		var obj := node as Node2D
		var to_center := global_position - obj.global_position
		var dist := to_center.length()
		if dist <= PULL_RADIUS and dist > 14.0:
			var pull_step := lerpf(155.0, 55.0, dist / PULL_RADIUS) * delta
			obj.global_position += to_center.normalized() * pull_step

	# Deal 10 damage every 0.5 seconds
	if _tick_timer >= DAMAGE_TICK:
		_tick_timer -= DAMAGE_TICK
		_apply_damage_tick()

	queue_redraw()


func _apply_damage_tick() -> void:
	if NetworkManager.is_online and is_instance_valid(_caster) and not _caster.is_local_controlled:
		return
	var hit_any := false
	var targets: Array[Node2D] = _caster.get_valid_targets() if (is_instance_valid(_caster) and _caster.has_method("get_valid_targets")) else []
	for enemy in targets:
		var dist := enemy.global_position.distance_to(global_position)
		if dist <= DAMAGE_RADIUS:
			var hit_pos := enemy.global_position + Vector2(0.0, -20.0)
			if enemy.has_method("apply_hit"):
				enemy.apply_hit(DAMAGE_AMOUNT, Vector2.ZERO, 0.55, hit_pos, false)
				hit_any = true
	if hit_any:
		SoundManager.play("blue_tick", -3.0)
		if is_instance_valid(_caster) and _caster.has_method("notify_skill_hit"):
			_caster.notify_skill_hit(false)


func _draw() -> void:
	# Subtle gravity distortion rings
	var t := _anim_time * 3.0
	var r1 := fmod(1.0 - fmod(t, 1.0), 1.0) * PULL_RADIUS * 0.72
	var r2 := fmod(1.0 - fmod(t + 0.5, 1.0), 1.0) * PULL_RADIUS * 0.72
	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(0.25, 0.85, 1.0, 0.28 * (1.0 - r1 / PULL_RADIUS)), 1.5)
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(0.45, 0.95, 1.0, 0.22 * (1.0 - r2 / PULL_RADIUS)), 1.5)
	# Intense bright core
	draw_circle(Vector2.ZERO, 11.0, Color(0.18, 0.65, 1.0, 0.45))
	draw_circle(Vector2.ZERO, 5.5, Color(0.85, 0.98, 1.0, 0.85))
