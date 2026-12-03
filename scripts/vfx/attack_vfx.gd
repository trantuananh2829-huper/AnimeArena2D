extends Node2D

enum AttackStyle {
	HOOK_1 = 0,
	HOOK_2 = 1,
	STRAIGHT = 2,
	BACK_KICK = 3,
}

# Baked from Patch block `patch/pixel-effects` (tools/bake_pixelfx.mjs)
const TEX_HOOK1 := preload("res://assets/sprites/vfx/vfx_hook1.png")
const TEX_HOOK2 := preload("res://assets/sprites/vfx/vfx_hook2.png")
const TEX_STRAIGHT := preload("res://assets/sprites/vfx/vfx_straight.png")
const TEX_BACK_KICK := preload("res://assets/sprites/vfx/vfx_back_kick.png")
const TEX_BACK_KICK_BURST := preload("res://assets/sprites/vfx/vfx_back_kick_burst.png")

var style: int = AttackStyle.HOOK_1
var aim_dir: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _duration: float = 0.16
var _anchor: Node2D = null
var _anchor_offset: Vector2 = Vector2.ZERO

var _main_sprite: Sprite2D
var _burst_sprite: Sprite2D
var _main_frames: int = 8
var _burst_frames: int = 10


func setup(attack_style: int, direction: Vector2, anchor_node: Node2D = null, anchor_offset: Vector2 = Vector2.ZERO) -> void:
	style = attack_style
	aim_dir = direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT
	_anchor = anchor_node
	_anchor_offset = anchor_offset
	if is_instance_valid(_anchor):
		global_position = _anchor.global_position + _anchor_offset
	rotation = aim_dir.angle()
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

	_main_sprite = Sprite2D.new()
	_main_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_main_sprite.material = mat
	add_child(_main_sprite)

	match style:
		AttackStyle.HOOK_1:
			_duration = 0.15
			_main_frames = 8
			_main_sprite.texture = TEX_HOOK1
			_main_sprite.hframes = _main_frames
			_main_sprite.position = Vector2(18.0, 0.0)
			_main_sprite.scale = Vector2(0.45, 0.45)
			_main_sprite.modulate = Color(0.80, 0.96, 1.0, 1.0)
		AttackStyle.HOOK_2:
			# Vertical flip sweeps from the opposite side while still facing +X forward
			_duration = 0.15
			_main_frames = 8
			_main_sprite.texture = TEX_HOOK2
			_main_sprite.hframes = _main_frames
			_main_sprite.position = Vector2(18.0, 0.0)
			_main_sprite.scale = Vector2(0.45, -0.45)
			_main_sprite.modulate = Color(0.70, 0.92, 1.0, 1.0)
		AttackStyle.STRAIGHT:
			_duration = 0.16
			_main_frames = 8
			_main_sprite.texture = TEX_STRAIGHT
			_main_sprite.hframes = _main_frames
			_main_sprite.position = Vector2(24.0, 0.0)
			_main_sprite.scale = Vector2(0.42, 0.42)
			_main_sprite.modulate = Color(0.86, 0.98, 1.0, 1.0)
		AttackStyle.BACK_KICK:
			# Straight explosive back-kick thrust + heel mana burst aligned with Gojo's leg
			_duration = 0.24
			_main_frames = 10
			_main_sprite.texture = TEX_BACK_KICK
			_main_sprite.hframes = _main_frames
			_main_sprite.position = Vector2(28.0, 0.0)
			_main_sprite.scale = Vector2(0.56, 0.56)
			_main_sprite.modulate = Color(0.88, 0.98, 1.0, 1.0)

			_burst_sprite = Sprite2D.new()
			_burst_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_burst_sprite.material = mat
			_burst_sprite.texture = TEX_BACK_KICK_BURST
			_burst_sprite.hframes = _burst_frames
			_burst_sprite.position = Vector2(22.0, 0.0)
			_burst_sprite.scale = Vector2(0.46, 0.46)
			_burst_sprite.modulate = Color(0.55, 0.94, 1.0, 0.92)
			add_child(_burst_sprite)

	_update_frames(0.0)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	if is_instance_valid(_anchor):
		global_position = _anchor.global_position + _anchor_offset
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	_update_frames(t)
	queue_redraw()


func _update_frames(t: float) -> void:
	if _main_sprite:
		_main_sprite.frame = clampi(int(floor(t * float(_main_frames))), 0, _main_frames - 1)
		_main_sprite.modulate.a = lerpf(1.0, 0.15, t * t)
	if _burst_sprite:
		_burst_sprite.frame = clampi(int(floor(t * float(_burst_frames))), 0, _burst_frames - 1)
		_burst_sprite.modulate.a = lerpf(0.95, 0.0, t * t)


func _draw() -> void:
	if style != AttackStyle.BACK_KICK:
		return
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := lerpf(0.95, 0.0, t * t)
	var wave_x := lerpf(16.0, 42.0, t)
	var ring_rx := lerpf(6.0, 15.0, t)
	var ring_ry := lerpf(12.0, 26.0, t)

	var pts := PackedVector2Array()
	var segs := 20
	for i in range(segs + 1):
		var a := (TAU / float(segs)) * float(i)
		pts.append(Vector2(wave_x + cos(a) * ring_rx * 0.45, sin(a) * ring_ry))
	draw_polyline(pts, Color(0.45, 0.94, 1.0, alpha * 0.85), lerpf(3.0, 1.0, t), false)

	var core_end := lerpf(22.0, 52.0, minf(1.0, t * 2.2))
	draw_line(Vector2(6.0, 0.0), Vector2(core_end, 0.0), Color(0.95, 1.0, 1.0, alpha), lerpf(4.0, 1.0, t))
