class_name Genome
extends Resource

var genes = {
	"metabolism": {
		"photosynthesis": 0.8,
		"metabolism": 1.0
	},

	"movement": {
		"mobility": 0.5
	},

	"feeding": {
		"scavenging_efficiency": 0.5
	},

	"reproduction": {
		"reproduction_rate": 0.6
	},

	"physical": {
		"cell_size": 8.0
	}
}

var genes_limits = {
	"photosynthesis": Vector2(0.0,1.0),
	"metabolism": Vector2(0.0,3.0),
	"reproduction_rate": Vector2(0.0,1.0),
	"mobility": Vector2(0.0,1.0),
	"cell_size": Vector2(4.0, 16.0),
	"scavenging_efficiency": Vector2(0.0, 1.0)
}

func get_gene(gene_name: String) -> float:
	for category in genes:
		if genes[category].has(gene_name):
			return genes[category][gene_name]

	push_error("Gene not found: " + gene_name)
	return 0.0


func set_gene(gene_name: String, value: float) -> void:
	for category in genes:
		if genes[category].has(gene_name):
			genes[category][gene_name] = value
			return

	push_error("Gene not found: " + gene_name)
