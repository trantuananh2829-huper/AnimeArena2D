extends TrainingDummy

const REACH := 48.0
const WINDUP := 0.8
const RECOVERY := 1.4

var target: GojoPlayer
var _windup_left := 0.0
var _recovery_left := 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_defeated or is_stunned() or not is_instance_valid(target) or target.combat_locked or global_position.distance_to(target.global_position) > REACH:
		if _windup_left > 0.0:
			_windup_left = 0.0
			_update_label()
		_recovery_left = 0.0
		return
	if _recovery_left > 0.0:
		_recovery_left -= delta
		return
	if _windup_left <= 0.0:
		_windup_left = WINDUP
		_update_label()
		return
	var previous := _windup_left
	_windup_left = maxf(0.0, _windup_left - delta)
	if previous > 0.28 and _windup_left <= 0.28:
		_update_label()
	if _windup_left > 0.0:
		return
	_recovery_left = RECOVERY
	SoundManager.play("attack_light", -3.0)
	if not (target.has_method("try_counter_contact") and target.try_counter_contact(self)):
		target.apply_hit(10, Vector2.ZERO, 0.12, target.global_position + Vector2(0, -20))
	_update_label()


func _update_label() -> void:
	super._update_label()
	if not hit_label or _is_defeated or is_stunned():
		return
	if _windup_left > 0.28:
		hit_label.text = "WINDING UP"
	elif _windup_left > 0.0:
		hit_label.text = "COUNTER NOW!"
	else:
		hit_label.text = "SPARRING DUMMY"
	hit_label.add_theme_color_override("font_color", Color.ORANGE_RED if _windup_left > 0.0 and _windup_left <= 0.28 else Color.GOLD)
