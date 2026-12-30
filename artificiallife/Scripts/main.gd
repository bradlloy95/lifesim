extends Control #main.gd

const ORGANISM_SCENE = preload("res://Scenes/organism.tscn")
@onready var sun_light: PointLight2D = $SunLight


var sunlight_intensity = 1.0
var simulation_time = 0.0
var simulation_speed = 1.0  
var simulation_pause: bool = false
var time_multiplier := 1.0 #for testing chnage to 1.0 for normal spped
var base_day_length := 30.0
var day_length: float:
	get:
		return base_day_length / time_multiplier

var sunlight_min:= 0.0
var sunlight_max:= 1.0
var daylight_fraction = 0.65

var max_population := 200
var grid_cell_size := 100.0
var spatial_grid := {}
var sunlight_counts := {}
var sunlight_update_timer := 0.0
var sunlight_update_interval := 0.5

# UI vars
@onready var stat_panel = $StatsPanel
@onready var stats_button: Button = $UI/StatsButton

var stats_update_timer := 0.0
var stats_update_interval := 1.0

var top_info_timer := 0.0
var top_info_interval := 0.1


func _ready() -> void:
	process_priority = -1
	spawn_organism(Vector2(640,360))
	stats_button.pressed.connect(_on_stats_button_pressed)
	
	

func _process(delta: float) -> void:
	
	if simulation_pause:
		return
	
	var sim_delta = delta *simulation_speed * time_multiplier
	simulation_time += sim_delta
	update_spatial_grid()
	
	var day_progress = fposmod(simulation_time, base_day_length) / base_day_length
	sun_light.energy = sunlight_intensity * 0.6
	if day_progress < daylight_fraction:
		var daylight_progress = day_progress / daylight_fraction
		sunlight_intensity = maxf(
			0.0,
			sin(daylight_progress * PI)
		)
	else:
		sunlight_intensity = 0.0
	queue_redraw()
	
	# Stats panel
	top_info_timer += sim_delta
	if top_info_timer >= top_info_interval:
		top_info_timer = 0.0
		update_top_info()
	if stat_panel.visible:
		stats_update_timer += delta
		
		if stats_update_timer >= stats_update_interval:
			stats_update_timer = 0.0
			update_stats_panel()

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

func spawn_organism(position: Vector2) -> void:
	
	var organism = ORGANISM_SCENE.instantiate()
	organism.position = position
	add_child(organism)


func get_average_gene(gene_name: String) -> float:
	var organisms = get_tree().get_nodes_in_group("organisms")

	if organisms.is_empty():
		return 0.0

	var total = 0.0

	for organism in organisms:
		total += organism.genome.get_gene(gene_name)

	return total / organisms.size()

func update_spatial_grid() -> void:
	spatial_grid.clear()

	var organisms = get_tree().get_nodes_in_group("organisms")

	# Build spatial grid
	for organism in organisms:
		var grid_x = int(floor(organism.global_position.x / grid_cell_size))
		var grid_y = int(floor(organism.global_position.y / grid_cell_size))

		var cell = Vector2i(grid_x, grid_y)

		if not spatial_grid.has(cell):
			spatial_grid[cell] = []

		spatial_grid[cell].append(organism)

	# Update sunlight counts at set intervals
	sunlight_update_timer += get_process_delta_time() * simulation_speed * time_multiplier

	if sunlight_update_timer >= sunlight_update_interval:
		sunlight_update_timer = 0.0
		update_sunlight_counts(organisms)

func update_sunlight_counts(organisms: Array) -> void:
	sunlight_counts.clear()

	var radius = 100.0
	var radius_squared = radius * radius

	for organism in organisms:
		var nearby_count = 0

		var nearby = get_nearby_organisms(
			organism.global_position,
			radius
		)

		for other in nearby:
			if other == organism:
				continue

			var distance_squared = organism.global_position.distance_squared_to(
				other.global_position
			)

			if distance_squared < radius_squared:
				nearby_count += 1

		sunlight_counts[organism.get_instance_id()] = nearby_count

func get_nearby_organisms(position: Vector2, radius: float) -> Array:
	var nearby = []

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






# ui
func _on_stats_button_pressed():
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
