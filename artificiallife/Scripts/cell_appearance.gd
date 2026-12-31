
extends RefCounted
class_name CellAppearance


func generate_texture(
	cell_size: float,
	cell_colour: Color,
	seed_value: int
) -> ImageTexture:

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var texture_size := 64
	var centre := Vector2(texture_size / 2.0, texture_size / 2.0)

	var image := Image.create(
		texture_size,
		texture_size,
		false,
		Image.FORMAT_RGBA8
	)

	image.fill(Color.TRANSPARENT)

	# Generate the cell's irregular outline.
	var points := PackedVector2Array()
	var point_count := rng.randi_range(12, 16)
	var radius := clampf(cell_size, 6.0, 24.0)

	for i in range(point_count):
		var angle := TAU * float(i) / point_count
		var distance := radius * rng.randf_range(0.85, 1.15)

		var point := centre + Vector2(
			cos(angle) * distance,
			sin(angle) * distance
		)

		points.append(point)

	# Draw the cell body.
	for y in range(texture_size):
		for x in range(texture_size):
			var pixel := Vector2(x + 0.5, y + 0.5)

			if Geometry2D.is_point_in_polygon(pixel, points):
				image.set_pixel(x, y, cell_colour)

	# Generate and draw the nucleus.
	var nucleus_position := centre + Vector2(
		rng.randf_range(-4.0, 4.0),
		rng.randf_range(-4.0, 4.0)
	)

	var nucleus_radius := radius * rng.randf_range(0.25, 0.35)
	var nucleus_colour := cell_colour.darkened(0.55)

	for y in range(texture_size):
		for x in range(texture_size):
			var pixel := Vector2(x + 0.5, y + 0.5)

			if pixel.distance_to(nucleus_position) <= nucleus_radius:
				image.set_pixel(x, y, nucleus_colour)

	return ImageTexture.create_from_image(image)
