class_name ArenaJoystick
extends Control

signal stick_pressed()
signal stick_moved(direction: Vector2, strength: float)
signal stick_released(direction: Vector2, strength: float)

@export var base_radius: float = 24.0
@export var knob_radius: float = 11.0
@export var accent_color: Color = Color(0.38, 0.92, 1.0, 0.9)
@export var label_text: String = ""
@export var is_action_stick: bool = false

var _touch_index: int = -1
var _mouse_active: bool = false
var _direction: Vector2 = Vector2.ZERO
var _strength: float = 0.0
var _knob_offset: Vector2 = Vector2.ZERO
var _cooldown_ratio: float = 0.0
var _cooldown_text: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(base_radius * 2.4, base_radius * 2.4)
	size = custom_minimum_size


func set_cooldown(remaining: float, max_cd: float) -> void:
	if max_cd <= 0.0 or remaining <= 0.01:
		_cooldown_ratio = 0.0
		_cooldown_text = ""
	else:
		_cooldown_ratio = clampf(remaining / max_cd, 0.0, 1.0)
		_cooldown_text = "%.1f" % remaining
	queue_redraw()


func is_pressed() -> bool:
	return _touch_index != -1 or _mouse_active


func get_direction() -> Vector2:
	return _direction


func get_strength() -> float:
	return _strength


func _center_local() -> Vector2:
	return size * 0.5


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var local_pos := get_global_transform_with_canvas().affine_inverse() * ev.position
		if ev.pressed:
			if _touch_index == -1 and local_pos.distance_to(_center_local()) <= base_radius * 1.25:
				_touch_index = ev.index
				_update_stick(local_pos)
				stick_pressed.emit()
				get_viewport().set_input_as_handled()
		elif ev.index == _touch_index:
			var rel_dir := _direction
			var rel_str := _strength
			_reset_stick()
			stick_released.emit(rel_dir, rel_str)
			get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		if ev.index == _touch_index:
			var local_pos := get_global_transform_with_canvas().affine_inverse() * ev.position
			_update_stick(local_pos)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton:
		var ev := event as InputEventMouseButton
		if ev.button_index == MOUSE_BUTTON_LEFT:
			var local_pos := get_global_transform_with_canvas().affine_inverse() * ev.position
			if ev.pressed:
				if not _mouse_active and _touch_index == -1 and local_pos.distance_to(_center_local()) <= base_radius * 1.15:
					_mouse_active = true
					_update_stick(local_pos)
					stick_pressed.emit()
					get_viewport().set_input_as_handled()
			elif _mouse_active:
				var rel_dir := _direction
				var rel_str := _strength
				_reset_stick()
				stick_released.emit(rel_dir, rel_str)
				get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion:
		if _mouse_active:
			var ev := event as InputEventMouseMotion
			var local_pos := get_global_transform_with_canvas().affine_inverse() * ev.position
			_update_stick(local_pos)
			get_viewport().set_input_as_handled()


func _update_stick(local_pos: Vector2) -> void:
	var delta := local_pos - _center_local()
	var dist := delta.length()
	var clamped_dist := minf(dist, base_radius)
	if dist > 2.0:
		_direction = delta / dist
		_strength = clamped_dist / base_radius
		_knob_offset = _direction * clamped_dist
	else:
		_direction = Vector2.ZERO
		_strength = 0.0
		_knob_offset = Vector2.ZERO
	stick_moved.emit(_direction, _strength)
	queue_redraw()


func _reset_stick() -> void:
	_touch_index = -1
	_mouse_active = false
	_direction = Vector2.ZERO
	_strength = 0.0
	_knob_offset = Vector2.ZERO
	stick_moved.emit(Vector2.ZERO, 0.0)
	queue_redraw()


func _draw() -> void:
	var c := _center_local()
	var active := is_pressed()

	# Base circle
	var bg_col := Color(0.05, 0.06, 0.14, 0.65 if not active else 0.82)
	draw_circle(c, base_radius, bg_col)
	var border_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.95 if active else 0.58)
	draw_arc(c, base_radius, 0.0, TAU, 32, border_col, 1.8 if active else 1.3)

	# Aim direction line when dragging an action joystick
	if is_action_stick and active and _strength > 0.12:
		draw_line(c, c + _knob_offset, Color(accent_color.r, accent_color.g, accent_color.b, 0.85), 2.0)

	# Knob
	var knob_pos := c + _knob_offset
	var knob_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.92 if active else 0.52)
	draw_circle(knob_pos, knob_radius, knob_col)
	draw_arc(knob_pos, knob_radius, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.65), 1.0)

	# Cooldown dim overlay
	if _cooldown_ratio > 0.0:
		draw_circle(c, base_radius, Color(0.02, 0.02, 0.06, 0.58))
		var start_angle := -PI * 0.5
		var end_angle := start_angle + TAU * _cooldown_ratio
		draw_arc(c, base_radius - 1.5, start_angle, end_angle, 28, Color(1.0, 1.0, 1.0, 0.75), 2.2)

	# Label
	var font := ThemeDB.fallback_font
	if font:
		var txt := _cooldown_text if not _cooldown_text.is_empty() else label_text
		if not txt.is_empty():
			var font_size := 8 if base_radius >= 20.0 else 7
			var txt_size := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var txt_pos := c + Vector2(-txt_size.x * 0.5, txt_size.y * 0.3)
			draw_string(font, txt_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.98, 0.99, 1.0, 0.95))
