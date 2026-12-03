class_name KilluaPlayer
extends GojoPlayer

const ZAP := preload("res://assets/sprites/vfx/killua_zap.png")
const PALM_RANGE := 68.0
const PALM_WINDUP := 0.09
const SPEED_DURATION := 2.4
const SPEED_MULTIPLIER := 1.55
const GUARD_DURATION := 0.48
const CYAN := Color("72edff")
const VIOLET := Color("bdadff")

var _steps: Array[Dictionary] = []
var _palm_time := 0.0
var _palm_dir := Vector2.DOWN
var _speed_time := 0.0
var _guard_time := 0.0
var _spark_time := 0.0


func get_fighter_id() -> String:
	return "killua"


func _init() -> void:
	# Reuse the four animation slots, with shorter reach and quicker recovery.
	_steps = COMBO_STEPS.duplicate(true)
	var damage := [10, 10, 12, 30]
	var duration := [0.16, 0.16, 0.18, 0.26]
	var reach := [37.0, 38.0, 43.0, 48.0]
	for i in range(4):
		_steps[i].merge({"damage": damage[i], "duration": duration[i], "range": reach[i],
			"active_time": 0.05 if i < 3 else 0.075, "stun": 0.22 if i < 3 else 0.42}, true)
	_steps[3]["knockback"] = 360.0


func get_combo_steps() -> Array[Dictionary]:
	return _steps


func get_move_speed() -> float:
	return move_speed * SPEED_MULTIPLIER if _speed_time > 0.0 else move_speed


func reset_for_round(spawn_pos: Vector2) -> void:
	_clear_charge()
	super.reset_for_round(spawn_pos)


func _clear_charge() -> void:
	_palm_time = 0.0
	_speed_time = 0.0
	_guard_time = 0.0
	_casting_skill = ""
	queue_redraw()


func _physics_process(delta: float) -> void:
	if combat_locked or current_hp <= 0:
		_clear_charge()
	else:
		_speed_time = maxf(0.0, _speed_time - delta)
		_guard_time = maxf(0.0, _guard_time - delta)
		if _casting_skill == "guard" and _guard_time <= 0.0:
			_casting_skill = ""
		if _casting_skill == "palm":
			var prev := _palm_time
			_palm_time += delta
			if prev < PALM_WINDUP and _palm_time >= PALM_WINDUP:
				_release_palm()
			if _palm_time >= 0.23:
				_casting_skill = ""
		if _speed_time > 0.0 and velocity.length_squared() > 1600.0:
			_spark_time -= delta
			if _spark_time <= 0.0:
				_spark_time = 0.12
				_zap(global_position + Vector2(0, -6), velocity.normalized(), 0.25, 0.14)
	super._physics_process(delta)
	queue_redraw()


func _activate_slot(index: int, cd: float, action: String, remote: bool) -> void:
	_cancel_attack()
	_combo_step = 0
	_skill_cooldowns[index] = cd
	skill_cooldown_changed.emit(index, cd, cd)
	if not remote and is_local_controlled and NetworkManager.is_online:
		_rpc_remote_action.rpc(action, aim_direction, 0)


func _cast_blue(from_remote: bool = false) -> void:
	_activate_slot(0, blue_cooldown, "blue", from_remote)
	_casting_skill = "palm"
	_palm_time = 0.0
	_palm_dir = get_aim_direction()
	velocity = Vector2.ZERO
	SoundManager.play("blue_cast", -3.0)


func _release_palm() -> void:
	_zap(global_position + Vector2(0, -22) + _palm_dir * 40.0, _palm_dir, 0.8, 0.22)
	if not is_local_controlled:
		return
	for target in get_valid_targets():
		var offset := target.global_position - global_position
		if offset.length() > PALM_RANGE or (offset.length() > 12.0 and offset.normalized().dot(_palm_dir) < 0.6):
			continue
		if target.has_method("try_counter_contact") and target.try_counter_contact(self):
			continue
		if target.has_method("apply_hit"):
			target.apply_hit(30, _palm_dir * 100.0, 0.42, target.global_position + Vector2(0, -22), true)
			notify_skill_hit(false)


func _cast_red(from_remote: bool = false) -> void:
	_activate_slot(1, red_cooldown, "red", from_remote)
	_speed_time = SPEED_DURATION
	_spark_time = 0.0
	_zap(global_position + Vector2(0, -17), Vector2.UP, 0.55, 0.24)
	SoundManager.play("dash", -1.0)


func _cast_purple(from_remote: bool = false) -> void:
	_activate_slot(2, purple_cooldown, "purple", from_remote)
	_guard_time = GUARD_DURATION
	_casting_skill = "guard"
	velocity = Vector2.ZERO
	SoundManager.play("red_charge", -4.0)


# The peer resolving the incoming contact chooses the outcome once. The other
# replica receives the discharge visual and the normal reliable damage RPC.
func try_counter_contact(attacker: Node2D) -> bool:
	if _guard_time <= 0.0 or combat_locked or current_hp <= 0 or _stun_timer > 0.0:
		return false
	var dir := global_position.direction_to(attacker.global_position)
	if NetworkManager.is_online:
		_rpc_counter_spark.rpc(dir)
	_rpc_counter_spark(dir)
	attacker.apply_hit(30, dir * 230.0, 0.5, attacker.global_position + Vector2(0, -22), true)
	return true


@rpc("any_peer", "reliable")
func _rpc_counter_spark(dir: Vector2) -> void:
	_guard_time = 0.0
	if _casting_skill == "guard":
		_casting_skill = ""
	_zap(global_position + Vector2(0, -20) + dir * 20.0, dir, 1.0, 0.26)
	SoundManager.play("hit_heavy", -1.0)
	if is_local_controlled:
		notify_skill_hit(true)
	queue_redraw()


func _apply_hit_local(damage: int, knockback: Vector2, stun_duration: float, hit_pos: Vector2, is_heavy: bool) -> void:
	if stun_duration > 0.0:
		_casting_skill = ""
		_guard_time = 0.0
		_cancel_attack()
	super._apply_hit_local(damage, knockback, stun_duration, hit_pos, is_heavy)


func _spawn_dash_ghost() -> void:
	super._spawn_dash_ghost()
	if _is_dashing:
		_zap(global_position + Vector2(0, -8) - _dash_direction * 8.0, _dash_direction, 0.36, 0.16)


func _zap(at: Vector2, dir: Vector2, size: float, duration: float) -> void:
	var spark := Sprite2D.new()
	spark.texture = ZAP
	spark.hframes = 12
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark.scale = Vector2.ONE * size
	spark.rotation = dir.angle()
	spark.z_index = 4
	spark.add_to_group("active_skills")
	get_parent().add_child(spark)
	spark.global_position = at.round()
	var tween := spark.create_tween()
	tween.tween_property(spark, "frame", 11, duration)
	tween.tween_callback(spark.queue_free)


func _draw() -> void:
	if _guard_time > 0.0 or _speed_time > 0.0 or _casting_skill == "palm":
		var color := VIOLET if _guard_time > 0.0 else CYAN
		var tick := int(Time.get_ticks_msec() / 70.0) % 3
		for side in [-1, 1]:
			var s := float(side)
			var x := s * (12.0 + tick)
			var points := PackedVector2Array([Vector2(x, -39), Vector2(x + s * 5, -30), Vector2(x + s, -28), Vector2(x + s * 7, -19)])
			draw_polyline(points, color, 2.0)
			draw_polyline(points, Color.WHITE, 1.0)
