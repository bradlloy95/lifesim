extends Node2D  #organism.gd

const DEAD_CELL_SCENE = preload("res://Scenes/dead_cell.tscn")

# Biological properties
var energy := 50.0
var max_energy := 100.0
#var cell_size:= 8.0

# Genetic traits
var genome: Genome = Genome.new()
var genes: Genome:
	get:
		return genome

var genes_limits: Dictionary:
	get:
		return genome.genes_limits

 # Reproduction settings
var reproduction_threshold := 80.0
var reproduction_cost := 50.0

var reproduction_timer := 0.0
var reproduction_cooldown := 5.0

var genetics := Genetics.new()

# Movement
var movement_direction := Vector2.ZERO
var movement_speed : float:
	get:
		return genome.get_gene("mobility") * 30.0
var direction_timer := 0.0
var direction_change_interval := 2.5

# Predation
var eating_range := 20.0
var size_advantage := 1.03
var energy_from_food := 30.0
var has_eaten:= false
var hunt_timer := 0.0
var hunt_interval := 0.5
var scavenging_range := 20.0
var energy_from_remains := 15.0

# sunlight imers
var sunlight_check_timer := 0.19
var sunlight_check_interval := 1.0
var cached_local_sunlight := 0.5

func _ready() -> void:
	add_to_group("organisms")
	queue_redraw()
	#cached_local_sunlight = get_local_sunlight()

func _process(delta: float) -> void:
	var sim_delta = delta * get_parent().simulation_speed * get_parent().time_multiplier
	
	
	# get sunlight from main simulation
	#var sunlight = get_parent().sunlight_intensity
	sunlight_check_timer += sim_delta
	if sunlight_check_timer >= sunlight_check_interval:
		sunlight_check_timer -= sunlight_check_interval
		cached_local_sunlight = get_local_sunlight()
		#cached_local_sunlight = get_parent().sunlight_intensity
	var local_sunlight = cached_local_sunlight
	# Gain energy from sunlight
	var energy_gained := 0.0
	energy_gained = local_sunlight * genome.get_gene("photosynthesis") * 10.0
	
	#print("Energy: ", energy, " | Sunlight: ", local_sunlight)
		
	# lose energy through metabolism
	var size_multiplier = genome.get_gene("cell_size") / 8.0
	var energy_lost = genome.get_gene("metabolism") * 2.0 * size_multiplier
	
	# Update energy
	energy += (energy_gained - energy_lost) * sim_delta

	
	# Move
	update_movement(sim_delta)
	hunt_timer += sim_delta
	if hunt_timer >= hunt_interval:
		hunt_timer = 0.0
		hunt()
	#hunt()
	scavenge()
	# keep energy within limits
	energy = clampf(energy, 0.0, max_energy)
	
	# Die when energy reachs 0
	if energy <= 0.0:
		die()
		
	# Reproduce when en is high enough
	reproduction_timer -= sim_delta
	var current_reproduction_threshold = lerpf(
		95.0,
		55.0,
		genome.get_gene("reproduction_rate")
	)
	if energy >= current_reproduction_threshold and reproduction_timer <= 0.0:
		reproduce()
	
	queue_redraw()

func get_local_sunlight():
	var nearby_count = get_parent().sunlight_counts.get(
		get_instance_id(),
		0
	)

	var sunlight = get_parent().sunlight_intensity
	var sunlight_penalty = nearby_count * 0.1

	return sunlight * max(0.0, 1.0 - sunlight_penalty)

func hunt():
	var organisms = get_parent().get_nearby_organisms(
		global_position,
		eating_range
	)
	var my_size = genome.get_gene("cell_size")
	var eating_range_squared = eating_range * eating_range

	for organism in organisms:
		if organism == self:
			continue

	# Check distance first
		var distance_squared = global_position.distance_squared_to(
		organism.global_position
		)

		if distance_squared > eating_range_squared:
			continue

		# Only check size if prey is nearby
		var prey_size = organism.genome.get_gene("cell_size")

		if prey_size * size_advantage > my_size:
			continue

		energy += energy_from_food
		has_eaten = true
		queue_redraw()
		organism.die()
		return

func scavenge():
	for remains in get_tree().get_nodes_in_group("dead_cells"):
		var distance = global_position.distance_to(remains.global_position)
		
		if distance <= scavenging_range:
			if remains.consume():
				var energy_gained = energy_from_remains * genome.get_gene("scavenging_efficiency")
				energy = min(energy + energy_gained, max_energy)
				has_eaten = true
				queue_redraw()
				return

func _draw() -> void:
	
	# Draw cell body
	draw_circle(
		Vector2.ZERO,
		genome.get_gene("cell_size"),
		Color(1.0,0.45,0.1) if has_eaten else Color(0.2,0.8,0.4)
	)
	
func die() -> void:
	var remains = DEAD_CELL_SCENE.instantiate()
	remains.position = global_position
	remains.cell_size = genome.get_gene("cell_size")
	
	get_parent().add_child(remains)
	queue_free()

func reproduce():
	var population = get_tree().get_nodes_in_group("organisms").size()
	if population >= get_parent().max_population:
		return
	# Pay cost
	energy -= reproduction_cost
	reproduction_timer = reproduction_cooldown
	
	# create offspring
	var offspring = preload("res://Scenes/organism.tscn").instantiate()
	
	var spawn_angle = randf() * TAU
	var spawn_distance = randf_range(50.0,50.0)
	# Place near parent 
	offspring.position = position + Vector2(
		cos(spawn_angle),
		sin(spawn_angle)
	) * spawn_distance
	
	# inherit genetics with mutation
	for category in genome.genes:
		for gene in genome.genes[category]:
			var inherited_value = genome.get_gene(gene)
			
			var mutated_value = genetics.mutate_gene(
				gene,
				inherited_value,
				genome
			)
			offspring.genome.set_gene(gene, mutated_value)
	#for gene in genes:
		#var inherited_value = genes[gene]
		#offspring.genes[gene] = genetics.mutate_gene(
			#gene,
			#inherited_value,
			#genome
		#)
	
	# add off spring to world
	get_parent().add_child(offspring)


func update_movement(delta: float):
	direction_timer -= delta
	
	# occasionally choose a new random direction
	if direction_timer <= 0.0:
		movement_direction = Vector2(
			randf_range(-1.0,1.0,),
			randf_range(-1.0,1.0,)
		).normalized()
		
		direction_timer = randf_range(1.0, direction_change_interval)
		
	position += movement_direction * movement_speed * delta
	var world_size = get_viewport_rect().size
	position.x = clampf(position.x, 20.0, world_size.x - 20.0)
	position.y = clampf(position.y, 50.0, world_size.y - 50.0)
	
