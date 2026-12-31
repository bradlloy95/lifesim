class_name SpeciesManager
extends RefCounted

var species := {}

var next_species_id := 1

# Genetic distance required to establish a new species
var speciation_threshold := 0.05

func calculate_genetic_fingerprint(genome: Genome) -> float:
	var total := 0.0
	var trait_count := 0

	for gene_name in genome.genes_limits:
		var value = genome.get_gene(gene_name)
		var limits = genome.genes_limits[gene_name]

		var normalised = (
			(value - limits.x) / (limits.y - limits.x)
		)

		total += normalised
		trait_count += 1

	if trait_count == 0:
		return 0.0

	return total / trait_count


func create_species(genome: Genome) -> int:
	var species_id = next_species_id
	next_species_id += 1

	var founding_genes := {}

	for gene_name in genome.genes_limits:
		founding_genes[gene_name] = genome.get_gene(gene_name)
	
	var species_colour = Color.from_hsv(
	randf(),
	0.75,
	0.9
)

	species[species_id] = {
		"fingerprint": calculate_genetic_fingerprint(genome),
		"founding_genes": founding_genes,
		"population": 0,
		"colour": species_colour
	}

	print("New species discovered: ", species_id)

	return species_id
	
func calculate_genetic_distance(
	genome: Genome,
	species_id: int
) -> float:

	var founding_genes = species[species_id]["founding_genes"]

	var total_difference := 0.0
	var trait_count := 0

	for gene_name in genome.genes_limits:
		var limits = genome.genes_limits[gene_name]
		var current_value = genome.get_gene(gene_name)
		var founding_value = founding_genes[gene_name]

		var difference = absf(
			current_value - founding_value
		)

		var normalised_difference = difference / (
			limits.y - limits.x
		)

		total_difference += normalised_difference
		trait_count += 1

	if trait_count == 0:
		return 0.0

	return total_difference / trait_count


func classify_offspring(genome: Genome, parent_species_id: int) -> int:
	if not species.has(parent_species_id):
		return create_species(genome)

	var parent_distance = calculate_genetic_distance(genome, parent_species_id)

	if parent_distance <= speciation_threshold:
		return parent_species_id

	# Check whether another existing species is a genetic match.
	for existing_species_id in species:
		if existing_species_id == parent_species_id:
			continue

		var distance = calculate_genetic_distance(genome, existing_species_id)

		if distance <= speciation_threshold:
			print(
				"New genetic variation matched existing species: ",
				existing_species_id
			)
			return existing_species_id

	# No existing species matches, so establish a new one.
	return create_species(genome)


func add_to_population(species_id: int) -> void:
	if species.has(species_id):
		species[species_id]["population"] += 1

		#print(
			#"Species ", species_id,
			#" population: ",
			#species[species_id]["population"]
		#)


func remove_from_population(species_id: int) -> void:
	if species.has(species_id):
		species[species_id]["population"] = maxi(
			0,
			species[species_id]["population"] - 1
		)

		var population = species[species_id]["population"]

		#print(
			#"Species ", species_id,
			#" population: ",
			#population
		#)
#
		#if population == 0:
			#print("SPECIES EXTINCT: ", species_id)
