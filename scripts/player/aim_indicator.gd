extends Node2D


func _draw() -> void:
	# Subtle Limitless cyan directional chevron on the ground pointing along +X (rotated toward mouse)
	var pts := PackedVector2Array([
		Vector2(21, 0),
		Vector2(15, -4),
		Vector2(17, 0),
		Vector2(15, 4),
	])
	draw_colored_polygon(pts, Color(0.42, 0.94, 1.0, 0.85))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.05, 0.04, 0.12, 0.85), 1.0)
	draw_arc(Vector2.ZERO, 13.0, -0.55, 0.55, 10, Color(0.32, 0.85, 1.0, 0.42), 1.0)
