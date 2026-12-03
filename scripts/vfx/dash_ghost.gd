extends Sprite2D

@export var fade_duration: float = 0.24

var _elapsed: float = 0.0
var _start_alpha: float = 0.72


func setup(tex: Texture2D, world_pos: Vector2, offset_vec: Vector2, tint: Color = Color(0.32, 0.88, 1.0, 0.72)) -> void:
	texture = tex
	global_position = world_pos
	offset = offset_vec
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = tint
	_start_alpha = tint.a
	z_index = -1


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / fade_duration, 0.0, 1.0)
	modulate.a = lerpf(_start_alpha, 0.0, t)
	scale = Vector2.ONE * lerpf(1.0, 1.08, t)
	if t >= 1.0:
		queue_free()
