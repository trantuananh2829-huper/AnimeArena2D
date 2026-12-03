extends Camera2D

@export var target_path: NodePath
@export var follow_speed: float = 10.0
@export var mouse_look_ahead: float = 28.0
@export var shake_decay: float = 18.0

var _target: Node2D
var _shake_amount: float = 0.0


func _ready() -> void:
	if not target_path.is_empty():
		set_target(get_node_or_null(target_path) as Node2D)


func set_target(node: Node2D) -> void:
	if _target != null:
		if _target.has_signal("dashed") and _target.is_connected("dashed", _on_player_dashed):
			_target.disconnect("dashed", _on_player_dashed)
		if _target.has_signal("attack_landed") and _target.is_connected("attack_landed", _on_player_attack_landed):
			_target.disconnect("attack_landed", _on_player_attack_landed)
		if _target.has_signal("camera_shake_requested") and _target.is_connected("camera_shake_requested", _on_camera_shake_requested):
			_target.disconnect("camera_shake_requested", _on_camera_shake_requested)
	_target = node
	if _target:
		global_position = _target.global_position
		if _target.has_signal("dashed"):
			_target.connect("dashed", _on_player_dashed)
		if _target.has_signal("attack_landed"):
			_target.connect("attack_landed", _on_player_attack_landed)
		if _target.has_signal("camera_shake_requested"):
			_target.connect("camera_shake_requested", _on_camera_shake_requested)


func _on_camera_shake_requested(amount: float) -> void:
	_shake_amount = maxf(_shake_amount, amount)


func _on_player_dashed(_dash_dir: Vector2) -> void:
	_shake_amount = maxf(_shake_amount, 3.2)


func _on_player_attack_landed(_combo_step: int, is_heavy: bool) -> void:
	_shake_amount = maxf(_shake_amount, 5.5 if is_heavy else 2.2)


func _process(delta: float) -> void:
	if _target == null:
		return

	var look_offset := Vector2.ZERO
	if not GameState.is_touch_controls_active():
		var mouse_pos := get_global_mouse_position()
		var look_vec := (mouse_pos - _target.global_position)
		look_offset = look_vec.limit_length(160.0) / 160.0 * mouse_look_ahead

	var desired := _target.global_position + look_offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))

	if _shake_amount > 0.05:
		offset = Vector2(
			randf_range(-_shake_amount, _shake_amount),
			randf_range(-_shake_amount, _shake_amount)
		)
		_shake_amount = move_toward(_shake_amount, 0.0, shake_decay * delta)
	else:
		offset = Vector2.ZERO
