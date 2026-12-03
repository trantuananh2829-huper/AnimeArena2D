extends Node2D


func _draw() -> void:
	# Stand / wooden base post
	draw_rect(Rect2(-4, -14, 8, 14), Color(0.32, 0.22, 0.16, 1.0))
	draw_rect(Rect2(-4, -14, 8, 14), Color(0.06, 0.05, 0.10, 1.0), false, 1.0)

	# Crossbar arms
	draw_rect(Rect2(-15, -34, 30, 5), Color(0.38, 0.26, 0.18, 1.0))
	draw_rect(Rect2(-15, -34, 30, 5), Color(0.06, 0.05, 0.10, 1.0), false, 1.0)

	# Torso (padded target dummy)
	draw_rect(Rect2(-9, -38, 18, 25), Color(0.76, 0.72, 0.64, 1.0))
	draw_rect(Rect2(-9, -38, 18, 25), Color(0.06, 0.05, 0.10, 1.0), false, 1.0)

	# Target bullseye on chest
	draw_circle(Vector2(0, -26), 6.0, Color(0.92, 0.22, 0.36, 1.0))
	draw_circle(Vector2(0, -26), 3.5, Color(0.96, 0.96, 0.98, 1.0))
	draw_circle(Vector2(0, -26), 1.5, Color(0.28, 0.88, 1.0, 1.0))

	# Head
	draw_circle(Vector2(0, -45), 7.0, Color(0.82, 0.78, 0.70, 1.0))
	draw_arc(Vector2(0, -45), 7.0, 0.0, TAU, 16, Color(0.06, 0.05, 0.10, 1.0), 1.0)

	# Headband accent (Limitless cyan)
	draw_rect(Rect2(-7, -48, 14, 3), Color(0.28, 0.88, 1.0, 0.95))
