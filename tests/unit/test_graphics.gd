extends TestCase
## Graphics without a running game: the colours of the year, the plant meshes, the textures.


func test_every_plant_has_its_year() -> void:
	for kind: String in SeasonPalette.KINDS:
		check(SeasonPalette.COURSE.has(kind), "%s has colours" % kind)
		for step in 40:
			var c := SeasonPalette.at(kind, step * 0.1)
			check(c[0].a >= 0.0 and c[0].a <= 1.0 and c[1].a >= 0.0 and c[1].a <= 1.0, "%s at %.1f: shares within 0..1" % [kind, step * 0.1])
	check(SeasonPalette.KINDS.size() <= SeasonPalette.ROWS, "the kinds fit into the palette")


func test_trees_through_the_year() -> void:
	for kind: String in ["oak", "maple", "chestnut", "birch", "cherry", "apple"]:
		check_near(SeasonPalette.at(kind, 1.5)[0].a, 1.0, 0.01, "%s: all leaves in summer" % kind)
		check_near(SeasonPalette.at(kind, 3.4)[0].a, 0.0, 0.05, "%s: bare in winter" % kind)
		var summer := SeasonPalette.at(kind, 1.5)[1]
		var autumn := SeasonPalette.at(kind, 2.5)[1]
		check(summer.g > summer.r and autumn.r > autumn.g, "%s: green in summer, yellow to red in autumn" % kind)
	for kind: String in ["fir", "pine"]:
		check_near(SeasonPalette.at(kind, 3.4)[0].a, 1.0, 0.01, "%s: green all year" % kind)
	check(SeasonPalette.at("cherry", 0.2)[1].a > 0.8 and SeasonPalette.at("cherry", 1.5)[1].a < 0.05, "cherries blossom in spring")
	check(SeasonPalette.at("litter", 2.8)[0].a > 0.6 and SeasonPalette.at("litter", 1.2)[0].a < 0.01, "leaves lie on the ground in autumn")


## The year is a circle: the last day of winter runs into the first of spring.
func test_year_closes() -> void:
	for kind: String in SeasonPalette.KINDS:
		var a := SeasonPalette.at(kind, 3.999)
		var b := SeasonPalette.at(kind, 0.0)
		for i in 2:
			check_near(a[i].r, b[i].r, 0.02, "%s: colour at the turn of the year" % kind)
			check_near(a[i].a, b[i].a, 0.05, "%s: share at the turn of the year" % kind)


func test_plant_meshes_know_their_kind() -> void:
	for kind: String in ["oak", "fir", "willow", "cherry"]:
		var c: PackedColorArray = NatureModels.tree(kind, 0).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		check_near(c[0].b * 31.0, float(SeasonPalette.row(kind)), 0.3, "%s: its row in the palette" % kind)


## Far away textures without mipmaps flicker and are slow; the channels hold data, so nothing may
## touch the colours where the alpha is low.
func test_textures_are_imported_as_data() -> void:
	for id: String in ["noise", "detail", "water", "litter", "plants", "flowers", "stones"]:
		var tex := load("res://assets/textures/%s.png" % id) as Texture2D
		check(tex != null and tex.get_image().has_mipmaps(), "%s.png has mipmaps" % id)
		var settings := ConfigFile.new()
		settings.load("res://assets/textures/%s.png.import" % id)
		check_eq(settings.get_value("params", "process/fix_alpha_border"), false, "%s.png keeps its colours" % id)
