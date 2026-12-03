extends Node2D

const SHEET_PATH := "res://assets/sprites/vfx/dash_burst_sheet.png"
const FRAME_COUNT := 4
const FRAME_SIZE := 64
const FPS := 22.0

var _sprite: Sprite2D
var _timer: float = 0.0
var _frame_idx: int = 0
var _frames: Array[AtlasTexture] = []


func _ready() -> void:
	var tex := load(SHEET_PATH) as Texture2D
	if tex == null:
		queue_free()
		return

	for i in range(FRAME_COUNT):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		_frames.append(atlas)

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = _frames[0]
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sprite.material = mat
	_sprite.modulate = Color(0.55, 0.95, 1.0, 0.95)
	add_child(_sprite)


func _process(delta: float) -> void:
	_timer += delta
	var idx := int(_timer * FPS)
	if idx >= FRAME_COUNT:
		queue_free()
		return
	if idx != _frame_idx:
		_frame_idx = idx
		_sprite.texture = _frames[_frame_idx]
	var t := _timer / (float(FRAME_COUNT) / FPS)
	_sprite.modulate.a = lerpf(0.95, 0.0, clampf(t, 0.0, 1.0))
	scale = Vector2.ONE * lerpf(0.85, 1.25, clampf(t, 0.0, 1.0))
