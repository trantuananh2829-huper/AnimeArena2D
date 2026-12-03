extends Node2D

# Baked from Patch block `patch/pixel-effects` (tools/bake_pixelfx.mjs)
const TEX_HIT_LIGHT := preload("res://assets/sprites/vfx/vfx_hit_light.png")
const TEX_HIT_HEAVY := preload("res://assets/sprites/vfx/vfx_hit_heavy.png")

var is_heavy: bool = false
var _elapsed: float = 0.0
var _duration: float = 0.20
var _sprite: Sprite2D
var _total_frames: int = 7


func setup(world_pos: Vector2, heavy: bool = false) -> void:
	global_position = world_pos
	is_heavy = heavy
	_duration = 0.30 if is_heavy else 0.19
	z_index = 12
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.material = mat
	_sprite.rotation = randf_range(-0.35, 0.35)
	if is_heavy:
		_total_frames = 9
		_sprite.texture = TEX_HIT_HEAVY
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.56, 0.56)
		_sprite.modulate = Color(0.88, 0.98, 1.0, 1.0)
	else:
		_total_frames = 7
		_sprite.texture = TEX_HIT_LIGHT
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.46, 0.46)
		_sprite.modulate = Color(0.95, 0.98, 1.0, 1.0)
	add_child(_sprite)
	_sprite.frame = 0


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if _sprite:
		_sprite.frame = clampi(int(floor(t * float(_total_frames))), 0, _total_frames - 1)
		_sprite.modulate.a = lerpf(1.0, 0.0, t * t)
