class_name Genetics
extends RefCounted

var mutation_chance := 0.05
var mutation_strength := 0.1



func mutate_gene(gene_name: String, parent_value: float, genome: Genome):
	var new_value = parent_value
	
	if randf() < mutation_chance:
		new_value += randf_range(-mutation_strength, mutation_strength)
		#print("Mutation: ", gene_name, " | ", parent_value, " -> ", new_value)
	
	var limits = genome.genes_limits[gene_name]
	
	return clampf(new_value, limits.x, limits.y)
