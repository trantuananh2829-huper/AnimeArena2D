extends Node2D

const TEX_CRATER_VFX := preload("res://assets/sprites/vfx/vfx_ground_crater.png")

var _vfx_sprite: Sprite2D
var _vfx_elapsed: float = 0.0
var _vfx_duration: float = 0.45
var _vfx_frames: int = 10
var _scar_life: float = 14.0
var _scar_elapsed: float = 0.0
var _radius: float = 28.0
var _cracks: Array[Dictionary] = []


func setup(world_pos: Vector2, radius: float = 28.0) -> void:
	global_position = world_pos
	_radius = radius
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Generate jagged pixel-art ground cracks
	var num_cracks := 7
	for i in range(num_cracks):
		var ang := (TAU / float(num_cracks)) * float(i) + randf_range(-0.3, 0.3)
		var seg_len := randf_range(radius * 0.65, radius * 1.35)
		_cracks.append({
			"mid": Vector2.RIGHT.rotated(ang + randf_range(-0.18, 0.18)) * (seg_len * 0.55),
			"end": Vector2.RIGHT.rotated(ang) * seg_len,
		})

	# Additive ground-slam impact burst
	_vfx_sprite = Sprite2D.new()
	_vfx_sprite.texture = TEX_CRATER_VFX
	_vfx_sprite.hframes = _vfx_frames
	_vfx_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vfx_sprite.scale = Vector2(1.15, 1.15)
	_vfx_sprite.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_vfx_sprite.material = mat
	add_child(_vfx_sprite)
	queue_redraw()


func _process(delta: float) -> void:
	_scar_elapsed += delta
	if _vfx_sprite != null:
		_vfx_elapsed += delta
		if _vfx_elapsed >= _vfx_duration:
			_vfx_sprite.queue_free()
			_vfx_sprite = null
		else:
			var t := clampf(_vfx_elapsed / _vfx_duration, 0.0, 1.0)
			_vfx_sprite.frame = clampi(int(floor(t * float(_vfx_frames))), 0, _vfx_frames - 1)

	if _scar_elapsed >= _scar_life:
		queue_free()
		return
	elif _scar_elapsed > _scar_life - 2.5:
		modulate.a = clampf((_scar_life - _scar_elapsed) / 2.5, 0.0, 1.0)


func _draw() -> void:
	# Outer rubble rim
	draw_circle(Vector2.ZERO, _radius * 1.08, Color(0.14, 0.08, 0.22, 0.55))
	# Deep scorched crater core
	draw_circle(Vector2.ZERO, _radius * 0.78, Color(0.04, 0.03, 0.08, 0.85))
	# Residual cursed purple ember glow
	draw_circle(Vector2.ZERO, _radius * 0.38, Color(0.55, 0.16, 0.88, 0.28))

	for c in _cracks:
		var mid: Vector2 = c["mid"]
		var end_pt: Vector2 = c["end"]
		draw_line(Vector2.ZERO, mid, Color(0.03, 0.02, 0.06, 0.92), 2.0)
		draw_line(mid, end_pt, Color(0.03, 0.02, 0.06, 0.78), 1.5)
		draw_line(Vector2.ZERO, mid * 0.8, Color(0.68, 0.28, 1.0, 0.32), 1.0)
