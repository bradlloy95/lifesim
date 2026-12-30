extends Node2D

var sunlight_intensity := 0.0

func set_sunlight(value: float):
	if is_equal_approx(sunlight_intensity,value):
		return
	
	sunlight_intensity = value
	queue_redraw()

func _draw() -> void:
	if sunlight_intensity <= 0.01:
		return

	var ray_colour = Color(1.0, 0.78, 0.4, sunlight_intensity * 0.12)

	draw_colored_polygon(
		PackedVector2Array([
			Vector2(250, 0),
			Vector2(310, 0),
			Vector2(520, 720),
			Vector2(100, 720)
		]),
		ray_colour
	)

	draw_colored_polygon(
		PackedVector2Array([
			Vector2(600, 0),
			Vector2(660, 0),
			Vector2(900, 720),
			Vector2(450, 720)
		]),
		ray_colour
	)
