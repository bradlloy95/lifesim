extends Node2D # deadcell

var cell_size := 8.0
var decay_time := 5.0
var elapsed_time := 0.0
var consumed := false

func _ready() -> void:
	add_to_group("dead_cells")

func _process(delta: float) -> void:
	var sim_delta = delta * get_parent().simulation_speed * get_parent().time_multiplier
	elapsed_time += sim_delta

	var progress = elapsed_time / decay_time

	scale = Vector2.ONE * (1.0 - progress)
	queue_redraw()

	if progress >= 1.0:
		queue_free()

func consume():
	if consumed:
		return false
	consumed = true
	queue_free()
	return true

func _draw() -> void:
	var progress = elapsed_time / decay_time
	var colour = Color(0.35, 0.3, 0.25, 1.0 - progress)

	draw_circle(
		Vector2.ZERO,
		cell_size,
		colour
	)
