extends Node2D

signal launch_started
signal finished

const TEX_BLUE_ORB := preload("res://assets/sprites/vfx/vfx_blue_orb.png")
const TEX_RED_ORB := preload("res://assets/sprites/vfx/vfx_red_orb.png")
const TEX_PURPLE_ORB := preload("res://assets/sprites/vfx/vfx_purple_orb.png")
const TEX_PURPLE_EXPLOSION := preload("res://assets/sprites/vfx/vfx_purple_explosion.png")
const GROUND_SCAR_SCRIPT := preload("res://scripts/vfx/ground_scar.gd")

const SUMMON_DURATION := 0.55
const MERGE_DURATION := 1.05
const HOLD_DURATION := 0.22
const FLIGHT_SPEED := 460.0
const MAX_FLIGHT_TIME := 2.4
const PURPLE_RADIUS := 54.0
const DAMAGE := 200
const KNOCKBACK_FORCE := 720.0
const SCAR_STEP_DIST := 28.0

enum Phase { SUMMON, MERGE, HOLD, FLYING }

var _caster: Node2D
var _phase: Phase = Phase.SUMMON
var _elapsed: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT
var _hit_enemies: Dictionary = {}
var _dist_since_scar: float = 0.0
var _trail_points: PackedVector2Array = PackedVector2Array()

var _blue_sprite: Sprite2D
var _red_sprite: Sprite2D
var _purple_sprite: Sprite2D
var _flash_sprite: Sprite2D


func setup(caster: Node2D) -> void:
	_caster = caster
	z_index = 26
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_blue_sprite = Sprite2D.new()
	_blue_sprite.texture = TEX_BLUE_ORB
	_blue_sprite.hframes = 12
	_blue_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_blue_sprite.offset = Vector2(0.0, 4.0)
	_blue_sprite.scale = Vector2(1.05, 1.05)
	_blue_sprite.modulate = Color(0.45, 0.9, 1.0, 1.0)
	_blue_sprite.material = add_mat
	add_child(_blue_sprite)

	_red_sprite = Sprite2D.new()
	_red_sprite.texture = TEX_RED_ORB
	_red_sprite.hframes = 10
	_red_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_red_sprite.offset = Vector2(0.0, 4.0)
	_red_sprite.scale = Vector2(1.05, 1.05)
	_red_sprite.modulate = Color(1.25, 0.25, 0.3, 1.0)
	_red_sprite.material = add_mat
	add_child(_red_sprite)

	_purple_sprite = Sprite2D.new()
	_purple_sprite.texture = TEX_PURPLE_ORB
	_purple_sprite.hframes = 12
	_purple_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_purple_sprite.scale = Vector2(2.6, 2.6)
	_purple_sprite.modulate = Color(0.92, 0.38, 1.35, 1.0)
	_purple_sprite.material = add_mat
	_purple_sprite.visible = false
	add_child(_purple_sprite)

	_flash_sprite = Sprite2D.new()
	_flash_sprite.texture = TEX_PURPLE_EXPLOSION
	_flash_sprite.hframes = 12
	_flash_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flash_sprite.scale = Vector2(2.4, 2.4)
	_flash_sprite.modulate = Color(1.1, 0.55, 1.4, 0.95)
	_flash_sprite.material = add_mat
	_flash_sprite.visible = false
	add_child(_flash_sprite)

	_update_anchor()


func _update_anchor() -> void:
	if not is_instance_valid(_caster):
		return
	if _caster.has_method("get_aim_direction"):
		_aim_dir = _caster.get_aim_direction()
	else:
		var to_mouse := get_global_mouse_position() - _caster.global_position
		if to_mouse.length_squared() > 4.0:
			_aim_dir = to_mouse.normalized()
	global_position = _caster.global_position + Vector2(0.0, -24.0)


func _physics_process(delta: float) -> void:
	_elapsed += delta

	match _phase:
		Phase.SUMMON:
			_process_summon()
		Phase.MERGE:
			_process_merge()
		Phase.HOLD:
			_process_hold()
		Phase.FLYING:
			_process_flying(delta)

	queue_redraw()


func _process_summon() -> void:
	_update_anchor()
	var t := clampf(_elapsed / SUMMON_DURATION, 0.0, 1.0)
	var side := _aim_dir.orthogonal()
	var spread := lerpf(16.0, 52.0, t)
	_blue_sprite.position = -side * spread
	_red_sprite.position = side * spread
	_blue_sprite.frame = int(floor(_elapsed * 18.0)) % 12
	_red_sprite.frame = int(floor(_elapsed * 18.0)) % 10

	if _elapsed >= SUMMON_DURATION:
		_phase = Phase.MERGE
		_elapsed = 0.0


func _process_merge() -> void:
	_update_anchor()
	var t := clampf(_elapsed / MERGE_DURATION, 0.0, 1.0)
	var ease_t := t * t
	var side := _aim_dir.orthogonal()
	var spread := lerpf(52.0, 0.0, ease_t)
	var forward_shift := _aim_dir * lerpf(0.0, 26.0, ease_t)

	_blue_sprite.position = forward_shift - side * spread
	_red_sprite.position = forward_shift + side * spread
	_blue_sprite.frame = int(floor(_elapsed * 20.0)) % 12
	_red_sprite.frame = int(floor(_elapsed * 20.0)) % 10

	if _elapsed >= MERGE_DURATION:
		_phase = Phase.HOLD
		_elapsed = 0.0
		_blue_sprite.visible = false
		_red_sprite.visible = false
		_purple_sprite.visible = true
		_purple_sprite.position = _aim_dir * 26.0
		_flash_sprite.visible = true
		_flash_sprite.position = _aim_dir * 26.0
		SoundManager.play("purple_merge", 0.0)
		if is_instance_valid(_caster) and _caster.has_method("notify_camera_shake"):
			_caster.notify_camera_shake(10.0)


func _process_hold() -> void:
	_update_anchor()
	var t := clampf(_elapsed / HOLD_DURATION, 0.0, 1.0)
	_purple_sprite.position = _aim_dir * 26.0
	_purple_sprite.frame = int(floor(_elapsed * 20.0)) % 12
	var s := lerpf(1.6, 2.75, t)
	_purple_sprite.scale = Vector2(s, s)
	if _flash_sprite.visible:
		_flash_sprite.position = _aim_dir * 26.0
		_flash_sprite.frame = clampi(int(floor(t * 12.0)), 0, 11)

	if _elapsed >= HOLD_DURATION:
		_phase = Phase.FLYING
		_elapsed = 0.0
		global_position = global_position + _aim_dir * 26.0
		_purple_sprite.position = Vector2.ZERO
		_flash_sprite.visible = false
		_trail_points.clear()
		_trail_points.append(global_position)
		_spawn_ground_scar(global_position)
		SoundManager.play("purple_launch", 0.5)
		launch_started.emit()
		if is_instance_valid(_caster) and _caster.has_method("notify_camera_shake"):
			_caster.notify_camera_shake(15.0)


func _process_flying(delta: float) -> void:
	var step := _aim_dir * FLIGHT_SPEED * delta
	global_position += step
	_dist_since_scar += step.length()
	_trail_points.append(global_position)
	if _trail_points.size() > 14:
		_trail_points.remove_at(0)

	_purple_sprite.frame = int(floor(_elapsed * 22.0)) % 12
	_purple_sprite.rotation += delta * 6.0

	# Destroy ground along the path
	if _dist_since_scar >= SCAR_STEP_DIST:
		_dist_since_scar = 0.0
		_spawn_ground_scar(global_position)

	# Massive 200 damage to enemies / PvP opponent in path (once per target)
	var can_deal_dmg: bool = not NetworkManager.is_online or (is_instance_valid(_caster) and bool(_caster.get("is_local_controlled")))
	var targets: Array[Node2D] = _caster.get_valid_targets() if (is_instance_valid(_caster) and _caster.has_method("get_valid_targets")) else []
	if can_deal_dmg:
		for enemy in targets:
			var id := enemy.get_instance_id()
			if _hit_enemies.has(id):
				continue
			if enemy.global_position.distance_to(global_position) <= PURPLE_RADIUS + 16.0:
				_hit_enemies[id] = true
				var hit_pos := enemy.global_position + Vector2(0.0, -24.0)
				if enemy.has_method("apply_hit"):
					enemy.apply_hit(DAMAGE, _aim_dir * KNOCKBACK_FORCE, 1.1, hit_pos, true)
				if is_instance_valid(_caster):
					if _caster.has_method("notify_skill_hit"):
						_caster.notify_skill_hit(true)
					if _caster.has_method("notify_camera_shake"):
						_caster.notify_camera_shake(14.0)

	# Blast away pullable arena objects along the path
	for node in get_tree().get_nodes_in_group("pullable_objects"):
		if not (node is Node2D):
			continue
		var obj := node as Node2D
		var to_obj := obj.global_position - global_position
		if to_obj.length() <= PURPLE_RADIUS + 14.0:
			var push_dir := (to_obj.normalized() + _aim_dir * 0.6).normalized() if to_obj.length() > 4.0 else _aim_dir
			obj.global_position += push_dir * 42.0

	if _elapsed >= MAX_FLIGHT_TIME or global_position.x < -60.0 or global_position.x > 2940.0 or global_position.y < -60.0 or global_position.y > 1980.0:
		finished.emit()
		queue_free()


func _spawn_ground_scar(pos: Vector2) -> void:
	var scar := Node2D.new()
	scar.set_script(GROUND_SCAR_SCRIPT)
	get_parent().add_child(scar)
	scar.setup(pos + Vector2(0.0, 12.0), 30.0)


func _draw() -> void:
	if _phase == Phase.MERGE:
		# Energy arc connecting red and blue orbs as they converge
		draw_line(_blue_sprite.position, _red_sprite.position, Color(0.85, 0.35, 1.0, 0.72), 2.5)
	elif _phase == Phase.FLYING:
		# Massive purple energy wake
		if _trail_points.size() >= 2:
			for i in range(1, _trail_points.size()):
				var ratio := float(i) / float(_trail_points.size())
				var p0 := to_local(_trail_points[i - 1])
				var p1 := to_local(_trail_points[i])
				draw_line(p0, p1, Color(0.62, 0.14, 0.95, ratio * 0.55), lerpf(12.0, 56.0, ratio))
				draw_line(p0, p1, Color(0.95, 0.72, 1.0, ratio * 0.75), lerpf(4.0, 20.0, ratio))
		draw_circle(Vector2.ZERO, 28.0, Color(0.72, 0.22, 1.0, 0.42))
		draw_circle(Vector2.ZERO, 13.0, Color(1.0, 0.92, 1.0, 0.9))
