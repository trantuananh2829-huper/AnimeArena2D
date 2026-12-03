extends Node2D

const BLOCK_WIDTH := 960.0
const BLOCK_HEIGHT := 640.0
const GRID_COLS := 3
const GRID_ROWS := 3
const ARENA_WIDTH := BLOCK_WIDTH * GRID_COLS
const ARENA_HEIGHT := BLOCK_HEIGHT * GRID_ROWS
const ARENA_CENTER := Vector2(ARENA_WIDTH * 0.5, ARENA_HEIGHT * 0.5)

var _time: float = 0.0
var _neon_lights: Array[Node2D] = []
var _hazard_beacons: Array[Sprite2D] = []


func _ready() -> void:
	_expand_arena_3x3()

	for child in get_tree().get_nodes_in_group("shibuya_neon"):
		if child is Node2D:
			_neon_lights.append(child)
	for child in get_tree().get_nodes_in_group("hazard_beacon"):
		if child is Sprite2D:
			_hazard_beacons.append(child)

	_tag_pullable_props()


func _tag_pullable_props() -> void:
	for node in find_children("*", "StaticBody2D", true, false):
		var lower_name := node.name.to_lower()
		if lower_name.contains("cone") or lower_name.contains("barricade") or lower_name.contains("vending") or lower_name.contains("guard") or lower_name.contains("taxi"):
			node.add_to_group("pullable_objects")
	for node in find_children("*", "Sprite2D", true, false):
		var lower_name := node.name.to_lower()
		if lower_name.contains("cone") or lower_name.contains("barricade"):
			if not (node.get_parent() is StaticBody2D):
				node.add_to_group("pullable_objects")


func _expand_arena_3x3() -> void:
	var base_ground := get_node_or_null("Ground") as Sprite2D
	var base_neons := get_node_or_null("NeonPools") as Node2D
	var base_entities := get_node_or_null("YSortEntities") as Node2D

	for gy in range(GRID_ROWS):
		for gx in range(GRID_COLS):
			if gx == 0 and gy == 0:
				continue
			var block_offset := Vector2(gx * BLOCK_WIDTH, gy * BLOCK_HEIGHT)

			if base_ground:
				var g_clone := base_ground.duplicate() as Sprite2D
				g_clone.position = block_offset
				add_child(g_clone)

			if base_neons:
				var n_clone := base_neons.duplicate() as Node2D
				n_clone.position = block_offset
				add_child(n_clone)

			if base_entities:
				var e_clone := base_entities.duplicate() as Node2D
				e_clone.position = block_offset
				add_child(e_clone)

	_update_arena_bounds()


func _update_arena_bounds() -> void:
	var bounds := get_node_or_null("ArenaBounds")
	if bounds == null:
		return

	var north := bounds.get_node_or_null("NorthWall") as CollisionShape2D
	var south := bounds.get_node_or_null("SouthWall") as CollisionShape2D
	var west := bounds.get_node_or_null("WestWall") as CollisionShape2D
	var east := bounds.get_node_or_null("EastWall") as CollisionShape2D

	if north:
		var s := RectangleShape2D.new()
		s.size = Vector2(ARENA_WIDTH, 24.0)
		north.shape = s
		north.position = Vector2(ARENA_WIDTH * 0.5, 34.0)
	if south:
		var s := RectangleShape2D.new()
		s.size = Vector2(ARENA_WIDTH, 24.0)
		south.shape = s
		south.position = Vector2(ARENA_WIDTH * 0.5, ARENA_HEIGHT - 12.0)
	if west:
		var s := RectangleShape2D.new()
		s.size = Vector2(24.0, ARENA_HEIGHT)
		west.shape = s
		west.position = Vector2(8.0, ARENA_HEIGHT * 0.5)
	if east:
		var s := RectangleShape2D.new()
		s.size = Vector2(24.0, ARENA_HEIGHT)
		east.shape = s
		east.position = Vector2(ARENA_WIDTH - 8.0, ARENA_HEIGHT * 0.5)


func _process(delta: float) -> void:
	_time += delta
	# Gentle Shibuya nighttime neon hum/pulse
	for i in range(_neon_lights.size()):
		var n := _neon_lights[i]
		var pulse := 0.88 + 0.12 * sin(_time * 2.4 + float(i) * 1.37)
		if n is Sprite2D:
			n.modulate.a = clampf(n.get_meta("base_alpha", 0.32) * pulse, 0.05, 0.95)

	# Blinking yellow Shibuya road-barricade hazard lights
	var blink := 0.25 + 0.75 * maxf(0.0, sin(_time * 5.2))
	for b in _hazard_beacons:
		b.modulate.a = blink * 0.65
