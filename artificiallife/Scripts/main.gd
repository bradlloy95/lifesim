extends Control

const ORGANISM_SCENE = preload("res://Scenes/organism.tscn")

@onready var sun_light: PointLight2D = $SunLight
@onready var stat_panel = $StatsPanel
@onready var stats_button: Button = $UI/StatsButton

var species_manager := SpeciesManager.new()

# Simulation settings
var sunlight_intensity := 1.0
var simulation_time := 0.0
var simulation_speed := 1.0
var simulation_pause := false
var time_multiplier := 1.0

var base_day_length := 30.0
var day_length: float:
	get:
		return base_day_length / time_multiplier

var sunlight_min := 0.0
var sunlight_max := 1.0
var daylight_fraction := 0.65


# Population and spatial grid
var max_population := 500
var grid_cell_size := 100.0
var spatial_grid := {}
var section_sunlight := {}


# UI timers
var stats_update_timer := 0.0
var stats_update_interval := 1.0

var top_info_timer := 0.0
var top_info_interval := 0.1

var section_sunlight_update_timer := 0.0
var section_sunlight_update_interval := 1.0


var print_pop_timer := 0.0
var print_pop_interval := 10.0

func _ready() -> void:
	Engine.max_fps = 30
	process_priority = -1

	spawn_organism(Vector2(640, 360))

	stats_button.pressed.connect(_on_stats_button_pressed)


func _process(delta: float) -> void:
	if simulation_pause:
		return

	var sim_delta = delta * simulation_speed * time_multiplier
	simulation_time += sim_delta

	# Day and night cycle
	var day_progress = fposmod(simulation_time, base_day_length) / base_day_length

	if day_progress < daylight_fraction:
		var daylight_progress = day_progress / daylight_fraction

		sunlight_intensity = maxf(
			0.0,
			sin(daylight_progress * PI)
		)
	else:
		sunlight_intensity = 0.0

	sun_light.energy = sunlight_intensity * 0.6
	section_sunlight_update_timer += sim_delta

	if section_sunlight_update_timer >= section_sunlight_update_interval:
		section_sunlight_update_timer = 0.0
		update_section_sunlight()

	queue_redraw()

	# Update top information
	top_info_timer += sim_delta

	if top_info_timer >= top_info_interval:
		top_info_timer = 0.0
		update_top_info()

	# Update stats panel
	if stat_panel.visible:
		stats_update_timer += delta

		if stats_update_timer >= stats_update_interval:
			stats_update_timer = 0.0
			update_stats_panel()
	
	print_pop_timer += sim_delta
	if print_pop_timer >= print_pop_interval:
		print_pop_timer = 0.0
		print_species_populations()

func _draw() -> void:
	draw_string(
		ThemeDB.fallback_font,
		Vector2(1100, 30),
		"FPS: " + str(Engine.get_frames_per_second()),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color.WHITE
	)


# Organism spawning
func spawn_organism(position: Vector2) -> void:
	var organism = ORGANISM_SCENE.instantiate()
	organism.position = position
	add_child(organism)


# Genetics and population information
func get_average_gene(gene_name: String) -> float:
	var organisms = get_tree().get_nodes_in_group("organisms")

	if organisms.is_empty():
		return 0.0

	var total := 0.0

	for organism in organisms:
		if not is_instance_valid(organism):
			continue

		total += organism.genome.get_gene(gene_name)

	return total / organisms.size()


# Persistent spatial grid
func register_organism(organism: Node2D) -> void:
	var grid_x = int(floor(organism.global_position.x / grid_cell_size))
	var grid_y = int(floor(organism.global_position.y / grid_cell_size))

	var cell = Vector2i(grid_x, grid_y)

	if not spatial_grid.has(cell):
		spatial_grid[cell] = []

	if spatial_grid[cell].has(organism):
		return

	spatial_grid[cell].append(organism)
	organism.current_grid_cell = cell


func move_organism_to_cell(organism: Node2D, new_cell: Vector2i) -> void:
	var old_cell = organism.current_grid_cell

	if old_cell == new_cell:
		return

	if spatial_grid.has(old_cell):
		spatial_grid[old_cell].erase(organism)

		if spatial_grid[old_cell].is_empty():
			spatial_grid.erase(old_cell)

	if not spatial_grid.has(new_cell):
		spatial_grid[new_cell] = []

	if not spatial_grid[new_cell].has(organism):
		spatial_grid[new_cell].append(organism)

	organism.current_grid_cell = new_cell


func unregister_organism(organism: Node2D) -> void:
	var cell = organism.current_grid_cell

	if spatial_grid.has(cell):
		spatial_grid[cell].erase(organism)

		if spatial_grid[cell].is_empty():
			spatial_grid.erase(cell)


# Find organisms in nearby sections
func get_nearby_organisms(position: Vector2, radius: float) -> Array:
	var nearby := []

	var min_x = int(floor((position.x - radius) / grid_cell_size))
	var max_x = int(floor((position.x + radius) / grid_cell_size))

	var min_y = int(floor((position.y - radius) / grid_cell_size))
	var max_y = int(floor((position.y + radius) / grid_cell_size))

	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var cell = Vector2i(x, y)

			if spatial_grid.has(cell):
				nearby.append_array(spatial_grid[cell])

	return nearby


func update_section_sunlight() -> void:
	for cell in spatial_grid:
		var organisms = spatial_grid[cell]
		var nearby_count = organisms.size()

		var sunlight_penalty = nearby_count * 0.1

		section_sunlight[cell] = sunlight_intensity * maxf(
			0.0,
			1.0 - sunlight_penalty
		)

# UI
func _on_stats_button_pressed() -> void:
	stat_panel.visible = not stat_panel.visible
	update_stats_panel()


func update_stats_panel() -> void:
	var population = get_tree().get_nodes_in_group("organisms").size()

	$StatsPanel/VBoxContainer/PopulationLabel.text = "Population: " + str(population)

	$StatsPanel/VBoxContainer/PhotosynthesisLabel.text = "Photosynthesis: %.2f" % get_average_gene("photosynthesis")

	$StatsPanel/VBoxContainer/MetabolismLabel.text = "Metabolism: %.2f" % get_average_gene("metabolism")

	$StatsPanel/VBoxContainer/ReproductionLabel.text = "Reproduction: %.2f" % get_average_gene("reproduction_rate")

	$StatsPanel/VBoxContainer/MobilityLabel.text = "Mobility: %.2f" % get_average_gene("mobility")

	$StatsPanel/VBoxContainer/CellSizeLabel.text = "Cell size: %.2f" % get_average_gene("cell_size")

	$StatsPanel/VBoxContainer/ScavengingLabel.text = "Scavenging: %.2f" % get_average_gene("scavenging_efficiency")


func update_top_info() -> void:
	$TopInfo/DayLabel.text = "Day: " + str(int(simulation_time / base_day_length))

	$TopInfo/SunLightInfo/SunLightLabell.text = "Sunlight: " + str(round(sunlight_intensity * 100.0)) + "%"

	$TopInfo/SunLightInfo/SunLightBar.value = sunlight_intensity * 100.0


# Simulation speed controls
func _on_button_pressed() -> void:
	time_multiplier = 1.0


func _on_button_2_pressed() -> void:
	time_multiplier = 2.0


func _on_button_3_pressed() -> void:
	time_multiplier = 10.0


func _on_button_4_pressed() -> void:
	time_multiplier = 50.0


func _on_button_5_pressed() -> void:
	time_multiplier = 100.0



func print_species_populations() -> void:
	print("\n========== DAILY SPECIES REPORT ==========")

	for species_id in species_manager.species:
		var population = species_manager.species[species_id]["population"]

		print(
			"Species ", species_id,
			" | Population: ", population
		)

		if population == 0:
			print("  STATUS: EXTINCT")

	print("==========================================\n")
