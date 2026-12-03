extends Node2D

signal charge_finished
signal exploded

const TEX_RED_CHARGE := preload("res://assets/sprites/vfx/vfx_red_charge.png")
const TEX_RED_ORB := preload("res://assets/sprites/vfx/vfx_red_orb.png")
const TEX_RED_EXPLOSION := preload("res://assets/sprites/vfx/vfx_red_explosion.png")

const CHARGE_DURATION := 1.5
const FLIGHT_SPEED := 880.0
const MAX_FLIGHT_TIME := 1.15
const HIT_RADIUS := 42.0
const EXPLOSION_RADIUS := 115.0
const DAMAGE := 100
const KNOCKBACK_FORCE := 640.0
const EXPLOSION_VFX_DURATION := 0.55

enum Phase { CHARGING, FLYING, EXPLODING }

var _caster: Node2D
var _phase: Phase = Phase.CHARGING
var _elapsed: float = 0.0
var _flight_dir: Vector2 = Vector2.RIGHT
var _trail_points: PackedVector2Array = PackedVector2Array()

var _charge_sprite: Sprite2D
var _orb_sprite: Sprite2D
var _explosion_sprite: Sprite2D


func setup(caster: Node2D) -> void:
	_caster = caster
	z_index = 24
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_charge_sprite = Sprite2D.new()
	_charge_sprite.texture = TEX_RED_CHARGE
	_charge_sprite.hframes = 12
	_charge_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# spell-charge core sits at (59,58) in 120x86 frame (center 60,43)
	_charge_sprite.offset = Vector2(1.0, -15.0)
	_charge_sprite.scale = Vector2(1.15, 1.15)
	_charge_sprite.modulate = Color(1.2, 0.25, 0.28, 0.95)
	_charge_sprite.material = add_mat
	add_child(_charge_sprite)

	_orb_sprite = Sprite2D.new()
	_orb_sprite.texture = TEX_RED_ORB
	_orb_sprite.hframes = 10
	_orb_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# arcane-orb core sits 4 px above frame center (origin=[68,104], Y0=-52 in 136x112)
	_orb_sprite.offset = Vector2(0.0, 4.0)
	_orb_sprite.scale = Vector2(0.35, 0.35)
	_orb_sprite.modulate = Color(1.3, 0.28, 0.3, 1.0)
	_orb_sprite.material = add_mat
	add_child(_orb_sprite)

	_update_charge_position()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	match _phase:
		Phase.CHARGING:
			_process_charging(delta)
		Phase.FLYING:
			_process_flying(delta)
		Phase.EXPLODING:
			_process_exploding(delta)

	queue_redraw()


func _update_charge_position() -> void:
	if not is_instance_valid(_caster):
		return
	if _caster.has_method("get_aim_direction"):
		_flight_dir = _caster.get_aim_direction()
	else:
		var to_mouse := get_global_mouse_position() - _caster.global_position
		if to_mouse.length_squared() > 4.0:
			_flight_dir = to_mouse.normalized()
	if _caster.has_method("get_cast_hand_offset"):
		global_position = _caster.global_position + _caster.get_cast_hand_offset("red") + _flight_dir * 4.0
	else:
		global_position = _caster.global_position + Vector2(0.0, -28.0) + _flight_dir * 24.0


func _process_charging(_delta: float) -> void:
	_update_charge_position()
	var t := clampf(_elapsed / CHARGE_DURATION, 0.0, 1.0)
	if _charge_sprite:
		_charge_sprite.frame = int(floor(_elapsed * 16.0)) % 12
		var c_scale := lerpf(1.15, 0.65, t)
		_charge_sprite.scale = Vector2(c_scale, c_scale)
	if _orb_sprite:
		_orb_sprite.frame = int(floor(_elapsed * 18.0)) % 10
		var o_scale := lerpf(0.35, 1.0, t)
		_orb_sprite.scale = Vector2(o_scale, o_scale)

	if _elapsed >= CHARGE_DURATION:
		_phase = Phase.FLYING
		_elapsed = 0.0
		if _charge_sprite:
			_charge_sprite.visible = false
		if _orb_sprite:
			_orb_sprite.scale = Vector2(1.15, 1.15)
		_trail_points.clear()
		_trail_points.append(global_position)
		SoundManager.play("red_launch", -1.0)
		charge_finished.emit()
		if is_instance_valid(_caster) and _caster.has_method("notify_camera_shake"):
			_caster.notify_camera_shake(6.0)


func _process_flying(delta: float) -> void:
	var step := _flight_dir * FLIGHT_SPEED * delta
	global_position += step
	_trail_points.append(global_position)
	if _trail_points.size() > 16:
		_trail_points.remove_at(0)

	if _orb_sprite:
		_orb_sprite.frame = int(floor(_elapsed * 24.0)) % 10

	# Check hit on enemies / PvP opponent (generous hitbox covering feet and torso)
	var targets: Array[Node2D] = _caster.get_valid_targets() if (is_instance_valid(_caster) and _caster.has_method("get_valid_targets")) else []
	for enemy in targets:
		var dist_feet := enemy.global_position.distance_to(global_position)
		var dist_body := (enemy.global_position + Vector2(0.0, -18.0)).distance_to(global_position)
		if minf(dist_feet, dist_body) <= HIT_RADIUS + 18.0:
			_trigger_explosion()
			return

	# Check hit on pullable objects
	for node in get_tree().get_nodes_in_group("pullable_objects"):
		if not (node is Node2D):
			continue
		var obj := node as Node2D
		if obj.global_position.distance_to(global_position) <= HIT_RADIUS + 10.0:
			_trigger_explosion()
			return

	# Check arena bounds or max flight time
	if _elapsed >= MAX_FLIGHT_TIME or global_position.x < 16.0 or global_position.x > 2864.0 or global_position.y < 36.0 or global_position.y > 1904.0:
		_trigger_explosion()


func _trigger_explosion() -> void:
	_phase = Phase.EXPLODING
	_elapsed = 0.0
	if _orb_sprite:
		_orb_sprite.visible = false

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_explosion_sprite = Sprite2D.new()
	_explosion_sprite.texture = TEX_RED_EXPLOSION
	_explosion_sprite.hframes = 12
	_explosion_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_explosion_sprite.scale = Vector2(2.4, 2.4)
	_explosion_sprite.modulate = Color(1.35, 0.35, 0.35, 1.0)
	_explosion_sprite.material = add_mat
	add_child(_explosion_sprite)

	SoundManager.play("red_explode", 0.0)

	# Deal 100 damage + heavy knockback to all enemies in blast radius
	var hit_any := false
	var can_deal_dmg: bool = not NetworkManager.is_online or (is_instance_valid(_caster) and bool(_caster.get("is_local_controlled")))
	var targets: Array[Node2D] = _caster.get_valid_targets() if (is_instance_valid(_caster) and _caster.has_method("get_valid_targets")) else []
	if can_deal_dmg:
		for enemy in targets:
			var to_enemy := enemy.global_position - global_position
			if to_enemy.length() <= EXPLOSION_RADIUS:
				var kb_dir := _flight_dir if to_enemy.length() < 12.0 else (to_enemy.normalized() * 0.55 + _flight_dir * 0.45).normalized()
				var hit_pos := enemy.global_position + Vector2(0.0, -22.0)
				if enemy.has_method("apply_hit"):
					enemy.apply_hit(DAMAGE, kb_dir * KNOCKBACK_FORCE, 0.85, hit_pos, true)
					hit_any = true

	# Blast pullable objects away
	for node in get_tree().get_nodes_in_group("pullable_objects"):
		if not (node is Node2D):
			continue
		var obj := node as Node2D
		var to_obj := obj.global_position - global_position
		if to_obj.length() <= EXPLOSION_RADIUS * 1.1:
			var push_dir := to_obj.normalized() if to_obj.length() > 4.0 else _flight_dir
			obj.global_position += push_dir * 68.0

	if is_instance_valid(_caster):
		if _caster.has_method("notify_camera_shake"):
			_caster.notify_camera_shake(12.0)
		if hit_any and _caster.has_method("notify_skill_hit"):
			_caster.notify_skill_hit(true)

	exploded.emit()


func _process_exploding(_delta: float) -> void:
	if _elapsed >= EXPLOSION_VFX_DURATION:
		queue_free()
		return
	var t := clampf(_elapsed / EXPLOSION_VFX_DURATION, 0.0, 1.0)
	if _explosion_sprite:
		_explosion_sprite.frame = clampi(int(floor(t * 12.0)), 0, 11)


func _draw() -> void:
	if _phase == Phase.CHARGING:
		var t := clampf(_elapsed / CHARGE_DURATION, 0.0, 1.0)
		var r := lerpf(32.0, 9.0, t)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(1.0, 0.22, 0.26, 0.55), 1.5)
		draw_circle(Vector2.ZERO, lerpf(3.0, 7.5, t), Color(1.0, 0.85, 0.85, 0.9))
	elif _phase == Phase.FLYING and _trail_points.size() >= 2:
		# Draw vivid red streak trail
		for i in range(1, _trail_points.size()):
			var ratio := float(i) / float(_trail_points.size())
			var p0 := to_local(_trail_points[i - 1])
			var p1 := to_local(_trail_points[i])
			draw_line(p0, p1, Color(1.0, 0.14, 0.2, ratio * 0.85), lerpf(3.0, 14.0, ratio))
			draw_line(p0, p1, Color(1.0, 0.82, 0.85, ratio * 0.9), lerpf(1.0, 5.0, ratio))
	elif _phase == Phase.EXPLODING:
		var t := clampf(_elapsed / EXPLOSION_VFX_DURATION, 0.0, 1.0)
		var ring_r := lerpf(16.0, EXPLOSION_RADIUS, t)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(1.0, 0.22, 0.28, (1.0 - t) * 0.85), 3.0)
