class_name MobileControls
extends Control

const JOYSTICK_SCRIPT := preload("res://scripts/ui/virtual_joystick.gd")

var _player: GojoPlayer

var move_stick: Control
var attack_stick: Control
var dash_btn: Button
var blue_stick: Control
var red_stick: Control
var purple_stick: Control

var _last_aim_dir: Vector2 = Vector2.RIGHT


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_joysticks()


func bind_player(player: GojoPlayer, skills: Array[Dictionary]) -> void:
	if is_instance_valid(_player):
		_player.set_virtual_attack_held(false)
		_player.set_virtual_move(Vector2.ZERO)
	_player = null
	# Cancel old gestures without firing a release action on the next fighter.
	for stick: ArenaJoystick in [move_stick, attack_stick, blue_stick, red_stick, purple_stick]:
		if stick.is_pressed():
			stick._reset_stick()
	_player = player
	if not is_instance_valid(_player):
		return
	_last_aim_dir = _player.aim_direction
	var sticks: Array[ArenaJoystick] = [blue_stick, red_stick, purple_stick]
	for i in range(sticks.size()):
		sticks[i].label_text = skills[i]["touch"]
		sticks[i].accent_color = skills[i]["color"]
		sticks[i].queue_redraw()


func _build_joysticks() -> void:
	# Left: Movement Joystick (diameter = 82)
	move_stick = _make_stick("MOVE", 34.0, 14.0, Color(0.45, 0.92, 1.0, 0.9), false)
	_place_bottom_left(move_stick, 18.0, -98.0, 82.0)
	move_stick.stick_moved.connect(_on_move_stick_moved)
	move_stick.stick_released.connect(func(_d, _s): _on_move_stick_moved(Vector2.ZERO, 0.0))

	# Right: Attack & Skills are joysticks; hold ATK to auto-chain full combo!
	attack_stick = _make_stick("ATK", 24.0, 11.0, Color(1.0, 0.85, 0.35, 0.95), true)
	_place_bottom_right(attack_stick, -74.0, -72.0, 58.0)
	attack_stick.stick_pressed.connect(_on_attack_pressed)
	attack_stick.stick_moved.connect(_on_aim_stick_moved)
	attack_stick.stick_released.connect(_on_attack_released)

	# Dash is a tap button: immediately dashes in the direction the character is facing
	dash_btn = _make_dash_button()
	_place_bottom_right(dash_btn, -126.0, -54.0, 40.0)
	dash_btn.button_down.connect(_on_dash_button_pressed)

	blue_stick = _make_stick("", 17.0, 8.0, Color.WHITE, true)
	_place_bottom_right(blue_stick, -132.0, -108.0, 42.0)
	blue_stick.stick_moved.connect(_on_aim_stick_moved)
	blue_stick.stick_released.connect(func(d, s): _on_skill_released(0, d, s))

	red_stick = _make_stick("", 17.0, 8.0, Color.WHITE, true)
	_place_bottom_right(red_stick, -92.0, -134.0, 42.0)
	red_stick.stick_moved.connect(_on_aim_stick_moved)
	red_stick.stick_released.connect(func(d, s): _on_skill_released(1, d, s))

	purple_stick = _make_stick("", 17.0, 8.0, Color.WHITE, true)
	_place_bottom_right(purple_stick, -48.0, -126.0, 42.0)
	purple_stick.stick_moved.connect(_on_aim_stick_moved)
	purple_stick.stick_released.connect(func(d, s): _on_skill_released(2, d, s))


func _make_stick(lbl: String, base_r: float, knob_r: float, col: Color, is_action: bool) -> Control:
	var s: Control = JOYSTICK_SCRIPT.new()
	s.label_text = lbl
	s.base_radius = base_r
	s.knob_radius = knob_r
	s.accent_color = col
	s.is_action_stick = is_action
	add_child(s)
	return s


func _place_bottom_left(ctrl: Control, off_x: float, off_y: float, diam: float) -> void:
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 1.0
	ctrl.anchor_right = 0.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = off_x
	ctrl.offset_top = off_y
	ctrl.offset_right = off_x + diam
	ctrl.offset_bottom = off_y + diam
	ctrl.queue_redraw()


func _place_bottom_right(ctrl: Control, off_x: float, off_y: float, diam: float) -> void:
	ctrl.anchor_left = 1.0
	ctrl.anchor_top = 1.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = off_x
	ctrl.offset_top = off_y
	ctrl.offset_right = off_x + diam
	ctrl.offset_bottom = off_y + diam
	ctrl.queue_redraw()


func _on_move_stick_moved(dir: Vector2, strength: float) -> void:
	if not is_instance_valid(_player):
		return
	_player.set_virtual_move(dir * strength)
	if strength > 0.2 and not _any_action_stick_pressed():
		_last_aim_dir = dir
		_player.set_virtual_aim(dir, strength)


func _on_aim_stick_moved(dir: Vector2, strength: float) -> void:
	if not is_instance_valid(_player):
		return
	if strength > 0.12 and dir.length_squared() > 0.01:
		_last_aim_dir = dir
		_player.set_virtual_aim(dir, strength)


func _make_dash_button() -> Button:
	var btn := Button.new()
	btn.text = "DASH"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 0.98))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.08, 0.18, 0.72)
	normal.border_width_left = 2
	normal.border_width_top = 2
	normal.border_width_right = 2
	normal.border_width_bottom = 2
	normal.border_color = Color(0.35, 0.92, 1.0, 0.88)
	normal.corner_radius_top_left = 20
	normal.corner_radius_top_right = 20
	normal.corner_radius_bottom_left = 20
	normal.corner_radius_bottom_right = 20

	var pressed_style := normal.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color(0.18, 0.45, 0.65, 0.9)
	pressed_style.border_color = Color(0.65, 0.98, 1.0, 1.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	add_child(btn)
	return btn


func _on_attack_pressed() -> void:
	if not is_instance_valid(_player):
		return
	_player.set_virtual_attack_held(true)


func _on_attack_released(_dir: Vector2, _strength: float) -> void:
	if not is_instance_valid(_player):
		return
	_player.set_virtual_attack_held(false)


func _on_dash_button_pressed() -> void:
	if not is_instance_valid(_player):
		return
	_player.trigger_virtual_dash()


func _on_skill_released(skill_index: int, dir: Vector2, strength: float) -> void:
	if not is_instance_valid(_player):
		return
	var use_dir := dir if strength > 0.12 else _last_aim_dir
	_player.trigger_virtual_skill(skill_index, use_dir, maxf(strength, 0.5))


func _any_action_stick_pressed() -> bool:
	return (attack_stick and attack_stick.is_pressed()) \
		or (blue_stick and blue_stick.is_pressed()) \
		or (red_stick and red_stick.is_pressed()) \
		or (purple_stick and purple_stick.is_pressed())


func set_dash_cooldown(remaining: float) -> void:
	if dash_btn:
		if remaining <= 0.01:
			dash_btn.text = "DASH"
			dash_btn.modulate = Color.WHITE
		else:
			dash_btn.text = "%.1f" % remaining
			dash_btn.modulate = Color(0.65, 0.72, 0.85, 0.85)


func set_skill_cooldown(skill_index: int, remaining: float, max_cd: float) -> void:
	match skill_index:
		0:
			if blue_stick:
				blue_stick.set_cooldown(remaining, max_cd)
		1:
			if red_stick:
				red_stick.set_cooldown(remaining, max_cd)
		2:
			if purple_stick:
				purple_stick.set_cooldown(remaining, max_cd)
