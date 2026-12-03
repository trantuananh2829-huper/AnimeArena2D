extends Node2D

# Baked from Patch block `patch/pixel-effects` (`ui/damage-number` & `ui/crit-number`)
const TEX_DMG_10 := preload("res://assets/sprites/vfx/vfx_dmg_10.png")
const TEX_DMG_12 := preload("res://assets/sprites/vfx/vfx_dmg_12.png")
const TEX_DMG_14 := preload("res://assets/sprites/vfx/vfx_dmg_14.png")
const TEX_DMG_18 := preload("res://assets/sprites/vfx/vfx_dmg_18.png")
const TEX_CRIT_30 := preload("res://assets/sprites/vfx/vfx_crit_30.png")
const TEX_CRIT_100 := preload("res://assets/sprites/vfx/vfx_crit_100.png")
const TEX_CRIT_200 := preload("res://assets/sprites/vfx/vfx_crit_200.png")

var _elapsed: float = 0.0
var _duration: float = 0.85
var _sprite: Sprite2D
var _total_frames: int = 14


func setup(world_pos: Vector2, amount: int, is_heavy: bool = false) -> void:
	global_position = world_pos + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 2.0))
	z_index = 25
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if amount >= 200:
		_duration = 1.35
		_total_frames = 16
		_sprite.texture = TEX_CRIT_200
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.82, 0.82)
		_sprite.position = Vector2(0.0, -14.0)
	elif amount >= 100:
		_duration = 1.25
		_total_frames = 16
		_sprite.texture = TEX_CRIT_100
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.72, 0.72)
		_sprite.position = Vector2(0.0, -12.0)
	elif is_heavy or amount >= 30:
		_duration = 1.15
		_total_frames = 16
		_sprite.texture = TEX_CRIT_30
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.58, 0.58)
		_sprite.position = Vector2(0.0, -8.0)
	else:
		_duration = 0.82
		_total_frames = 14
		if amount >= 18:
			_sprite.texture = TEX_DMG_18
		elif amount >= 14:
			_sprite.texture = TEX_DMG_14
		elif amount >= 12:
			_sprite.texture = TEX_DMG_12
		else:
			_sprite.texture = TEX_DMG_10
		_sprite.hframes = _total_frames
		_sprite.scale = Vector2(0.62, 0.62)
		_sprite.position = Vector2(0.0, -4.0)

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
