extends Node2D

const DEAD_CELL_SCENE = preload("res://Scenes/dead_cell.tscn")
const ORGANISM_SCENE = preload("res://Scenes/organism.tscn")
const CELL_APPEARANCE = preload("res://Scripts/cell_appearance.gd")


# --------------------------------------------------
# Biological properties
# --------------------------------------------------

var energy := 50.0
var max_energy := 100.0


# --------------------------------------------------
# Appearance
# --------------------------------------------------

var appearance_generator = CELL_APPEARANCE.new()
var appearance_seed: int


# --------------------------------------------------
# Genetics
# --------------------------------------------------

var genome: Genome = Genome.new()

var genes: Genome:
	get:
		return genome

var genes_limits: Dictionary:
	get:
		return genome.genes_limits

var genetics := Genetics.new()

var species_id: int = 0


# --------------------------------------------------
# Reproduction
# --------------------------------------------------

var reproduction_threshold := 80.0
var reproduction_cost := 50.0
var reproduction_timer := 0.0
var reproduction_cooldown := 5.0


# --------------------------------------------------
# Movement
# --------------------------------------------------

var movement_direction := Vector2.ZERO

var movement_speed: float:
	get:
		return genome.get_gene("mobility") * 30.0

var direction_timer := 0.0
var direction_change_interval := 2.5


# --------------------------------------------------
# Spatial grid
# --------------------------------------------------

var current_grid_cell := Vector2i(-1, -1)
var grid_check_timer := 0.0
var next_grid_check_interval := 0.5


# --------------------------------------------------
# Predation and scavenging
# --------------------------------------------------

var eating_range := 20.0
var size_advantage := 1.03
var energy_from_food := 30.0
var has_eaten := false

var hunt_timer := 0.0
var hunt_interval := 0.5

var scavenging_range := 20.0
var energy_from_remains := 15.0


# --------------------------------------------------
# Sunlight
# --------------------------------------------------

var sunlight_check_timer := 0.19
var sunlight_check_interval := 1.0
var cached_local_sunlight := 0.5


# --------------------------------------------------
# Initialisation
# --------------------------------------------------

func _ready() -> void:
	add_to_group("organisms")
	if species_id == 0:
		species_id = get_parent().species_manager.create_species(genome)
	get_parent().species_manager.add_to_population(species_id)
	
	appearance_seed = randi()
	update_appearance()

	get_parent().register_organism(self)


# --------------------------------------------------
# Main simulation update
# --------------------------------------------------

func _process(delta: float) -> void:
	var sim_delta = (
		delta *
		get_parent().simulation_speed *
		get_parent().time_multiplier
	)

	# Update local sunlight
	sunlight_check_timer += sim_delta

	if sunlight_check_timer >= sunlight_check_interval:
		sunlight_check_timer -= sunlight_check_interval

		var previous_sunlight = cached_local_sunlight
		cached_local_sunlight = get_local_sunlight()

		#if not is_equal_approx(previous_sunlight, cached_local_sunlight):
			#update_appearance()

	# Energy gain from photosynthesis
	var local_sunlight = cached_local_sunlight

	var energy_gained = (
		local_sunlight *
		genome.get_gene("photosynthesis") *
		10.0
	)

	# Energy loss through metabolism
	var size_multiplier = genome.get_gene("cell_size") / 8.0

	var energy_lost = (
		genome.get_gene("metabolism") *
		2.0 *
		size_multiplier
	)

	energy += (energy_gained - energy_lost) * sim_delta

	# Movement and spatial grid
	update_movement(sim_delta)

	grid_check_timer += sim_delta

	if grid_check_timer >= next_grid_check_interval:
		check_grid_cell()

	# Hunting
	hunt_timer += sim_delta

	if hunt_timer >= hunt_interval:
		hunt_timer = 0.0
		hunt()

	# Scavenging
	scavenge()

	# Keep energy within limits
	energy = clampf(energy, 0.0, max_energy)

	# Death
	if energy <= 0.0:
		die()
		return

	# Reproduction
	reproduction_timer -= sim_delta

	var current_reproduction_threshold = lerpf(
		95.0,
		55.0,
		genome.get_gene("reproduction_rate")
	)

	if energy >= current_reproduction_threshold and reproduction_timer <= 0.0:
		reproduce()


# --------------------------------------------------
# Appearance
# --------------------------------------------------

func update_appearance() -> void:
	var cell_colour = get_parent().species_manager.species[species_id]["colour"]

	cell_colour = cell_colour.lerp(
		Color.BLACK,
		1.0 - cached_local_sunlight
	)

	var texture = appearance_generator.generate_texture(
		genome.get_gene("cell_size"),
		cell_colour,
		appearance_seed
	)

	$CellSprite.texture = texture
	$CellSprite.scale = Vector2.ONE


# --------------------------------------------------
# Sunlight
# --------------------------------------------------

func get_local_sunlight() -> float:
	var cell = current_grid_cell

	if get_parent().section_sunlight.has(cell):
		return get_parent().section_sunlight[cell]

	return 0.0


# --------------------------------------------------
# Hunting
# --------------------------------------------------

func hunt() -> void:
	var organisms = get_parent().get_nearby_organisms(
		global_position,
		eating_range
	)

	var my_size = genome.get_gene("cell_size")
	var eating_range_squared = eating_range * eating_range

	for organism in organisms:
		if not is_instance_valid(organism):
			continue

		if organism == self:
			continue

		var distance_squared = global_position.distance_squared_to(
			organism.global_position
		)

		if distance_squared > eating_range_squared:
			continue

		var prey_size = organism.genome.get_gene("cell_size")

		if prey_size * size_advantage > my_size:
			continue

		energy += energy_from_food
		has_eaten = true

		organism.die()
		return


# --------------------------------------------------
# Scavenging
# --------------------------------------------------

func scavenge() -> void:
	for remains in get_tree().get_nodes_in_group("dead_cells"):
		if not is_instance_valid(remains):
			continue

		var distance = global_position.distance_to(
			remains.global_position
		)

		if distance <= scavenging_range:
			if remains.consume():
				var energy_gained = (
					energy_from_remains *
					genome.get_gene("scavenging_efficiency")
				)

				energy = minf(
					energy + energy_gained,
					max_energy
				)

				has_eaten = true
				return


# --------------------------------------------------
# Death
# --------------------------------------------------

func die() -> void:
	get_parent().unregister_organism(self)

	var remains = DEAD_CELL_SCENE.instantiate()
	remains.position = global_position
	remains.cell_size = genome.get_gene("cell_size")

	get_parent().add_child(remains)
	get_parent().species_manager.remove_from_population(species_id)
	queue_free()


# --------------------------------------------------
# Reproduction
# --------------------------------------------------

func reproduce() -> void:
	var population = get_tree().get_nodes_in_group("organisms").size()

	if population >= get_parent().max_population:
		return

	energy -= reproduction_cost
	reproduction_timer = reproduction_cooldown

	var offspring = ORGANISM_SCENE.instantiate()

	var spawn_angle = randf() * TAU
	var spawn_distance = 50.0

	offspring.position = position + Vector2(
		cos(spawn_angle),
		sin(spawn_angle)
	) * spawn_distance

	# Inherit genes with mutations
	for category in genome.genes:
		for gene in genome.genes[category]:
			var inherited_value = genome.get_gene(gene)

			var mutated_value = genetics.mutate_gene(
				gene,
				inherited_value,
				genome
			)

			offspring.genome.set_gene(gene, mutated_value)
			
	offspring.species_id = get_parent().species_manager.classify_offspring(
		offspring.genome,
		species_id
	)
	
	get_parent().add_child(offspring)


# --------------------------------------------------
# Movement
# --------------------------------------------------

func update_movement(delta: float) -> void:
	direction_timer -= delta

	if direction_timer <= 0.0:
		movement_direction = Vector2(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		).normalized()

		direction_timer = randf_range(
			1.0,
			direction_change_interval
		)

	position += movement_direction * movement_speed * delta

	var world_size = get_viewport_rect().size

	position.x = clampf(position.x, 20.0, world_size.x - 20.0)
	position.y = clampf(position.y, 50.0, world_size.y - 50.0)


# --------------------------------------------------
# Spatial grid checking
# --------------------------------------------------

func check_grid_cell() -> void:
	grid_check_timer = 0.0

	var grid_size = get_parent().grid_cell_size

	var local_x = fposmod(global_position.x, grid_size)
	var local_y = fposmod(global_position.y, grid_size)

	var distance_x = minf(local_x, grid_size - local_x)
	var distance_y = minf(local_y, grid_size - local_y)

	var distance_to_boundary = minf(distance_x, distance_y)

	var speed = maxf(movement_speed, 1.0)
	var time_to_boundary = distance_to_boundary / speed

	next_grid_check_interval = clampf(
		time_to_boundary * 0.5,
		0.02,
		0.5
	)

	var grid_x = int(floor(global_position.x / grid_size))
	var grid_y = int(floor(global_position.y / grid_size))

	var new_cell = Vector2i(grid_x, grid_y)

	if new_cell != current_grid_cell:
		get_parent().move_organism_to_cell(self, new_cell)
