class_name MapImage
extends RefCounted
## The world as a stylised map texture (used by the map screen and info boards). The game shows the
## baked image (BAKED, scripts/bake_map.sh): drawing it takes a moment of the loading time, and the
## areas that are not built yet are on it. What bakes and checks it draws it from the map (`live`).

const COLORS := {
	ParkMap.Ground.GRASS: Color("9cc77a"),
	ParkMap.Ground.PATH: Color("f3ead2"),
	ParkMap.Ground.GRAVEL: Color("e6d3a8"),
	ParkMap.Ground.SAND: Color("f0dc9c"),
	ParkMap.Ground.WATER: Color("6fb3d6"),
	ParkMap.Ground.BANK: Color("8fbf73"),
	ParkMap.Ground.PLAZA: Color("ddd4c3"),
	ParkMap.Ground.TRAIL: Color("d8c49a"),
	ParkMap.Ground.BRIDGE: Color("b0886a"),
	ParkMap.Ground.STONES: Color("8f8f8f"),
	ParkMap.Ground.ROCK: Color("c4beb2"),
	ParkMap.Ground.STREET: Color("8a8a90"),
	ParkMap.Ground.SIDEWALK: Color("e4ddcc"),
	ParkMap.Ground.CROSSING: Color("b8b8bc"),
	ParkMap.Ground.LOT: Color("a8a8ae"),
}
const ROOF_COLOR := Color("c98f6f")

const SCALE := 2
## The map views: city park, Nordwald and the two halves of the Oststadt (world rectangles in
## metres; the town's halves are twice as wide, which suits landscape screens).
const PARK_VIEW := Rect2(-130, -90, 260, 180)
const FOREST_VIEW := Rect2(-130, -270, 260, 180)
const CITY_NORTH_VIEW := Rect2(130, -270, 520, 180)
const CITY_SOUTH_VIEW := Rect2(130, -90, 520, 180)
const FAIR_VIEW := Rect2(-390, -90, 260, 180)
const BURG_VIEW := Rect2(-390, -270, 260, 180)
const COAST_VIEW := Rect2(-130, 90, 260, 180)
## Everything (ParkMap's whole grid).
const WORLD_VIEW := Rect2(-390, -270, 1040, 540)
## The sea beyond the world (rows south of the Westpark and the Oststadt).
const SEA_COLOR := Color("5d9fc4")
## The whole map with every area built, made by scripts/bake_map.sh (dev option bake_map=).
const BAKED := "res://assets/map/world.png"

## Draw the map instead of showing the baked image.
static var live := false
static var _texture: Texture2D
static var _image: Image         # what is drawn into, null with the baked image


## Texture with 2 px per metre. Trees are drawn as darker dots.
static func texture(map: ParkMap, trees: Array = []) -> Texture2D:
	if _texture:
		return _texture
	if not live and has_baked():
		_texture = load(BAKED)
		return _texture
	var scale := SCALE
	var img := Image.create(ParkMap.W * scale, ParkMap.H * scale, false, Image.FORMAT_RGB8)
	img.fill(Color("8d8a82"))
	img.fill_rect(Rect2i(0, ParkMap.COAST_Z0 * scale, ParkMap.W * scale, (ParkMap.H - ParkMap.COAST_Z0) * scale), SEA_COLOR)
	for z in ParkMap.COAST_Z0:
		for x in range(ParkMap.PARK_X0, ParkMap.CITY_X0):
			var kind: int = map.ground[z * ParkMap.W + x]
			var col: Color = COLORS[kind]
			if kind == ParkMap.Ground.GRASS and z + ParkMap.ORIGIN.y < ParkLayout.FOREST_EDGE:
				col = col.darkened(0.12)
			if kind == ParkMap.Ground.GRASS:
				var shade := 0.04 * sin(x * 0.3) * cos(z * 0.27)
				col = col.lightened(shade) if shade > 0 else col.darkened(-shade)
			img.fill_rect(Rect2i(x * scale, z * scale, scale, scale), col)
	# The dwarves' mountain (not walkable) as grey rock.
	var lo := ParkMap.to_cell(ParkLayout.MOUNTAIN_CENTER - ParkLayout.MOUNTAIN_RADII)
	var hi := ParkMap.to_cell(ParkLayout.MOUNTAIN_CENTER + ParkLayout.MOUNTAIN_RADII)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var w := ParkMap.ORIGIN + Vector2(x + 0.5, z + 0.5)
			if Vegetation.in_mountain(w):
				var col := Color("b3aa9c") if Vegetation.in_mountain(w, -2.0) else Color("8c8476")
				img.fill_rect(Rect2i(x * scale, z * scale, scale, scale), col)
	for t: Dictionary in trees:
		var p: Vector2 = t["pos"] - ParkMap.ORIGIN
		var r := 2 if t["kind"] in ["fir", "pine"] else 3
		var col := Color("4f8a4a") if t["kind"] in ["fir", "pine"] else Color("6ea65a")
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dz * dz <= r * r:
					var px := int(p.x * scale) + dx
					var pz := int(p.y * scale) + dz
					if px >= 0 and pz >= 0 and px < img.get_width() and pz < img.get_height():
						img.set_pixel(px, pz, col)
	_image = img
	_texture = ImageTexture.create_from_image(img)
	if map.city_ready:
		add_city(map)
	if map.fair_ready:
		add_fair(map, _fair_trees)
	if map.burg_ready:
		add_burg(map, _burg_trees)
	if map.coast_ready:
		add_coast(map)
	return _texture


static var _fair_trees: Array = []
static var _burg_trees: Array = []


## Draws the Ritterburg into the map (once it is loaded): ground shaded by height (the hill),
## walls and towers, buildings, the lists, trees.
static func add_burg(map: ParkMap, trees: Array) -> void:
	_burg_trees = trees
	if _image == null:
		return
	var scale := SCALE
	for z in ParkMap.FAIR_Z0:
		for x in ParkMap.PARK_X0:
			var kind: int = map.ground[z * ParkMap.W + x]
			var col: Color = COLORS.get(kind, Color("9cc77a"))
			if kind == ParkMap.Ground.GRASS:
				col = col.darkened(0.06)
			var h := map.heights[z * (ParkMap.W + 1) + x]
			col = col.lightened(clampf(h * 0.018, 0.0, 0.2))
			_image.fill_rect(Rect2i(x * scale, z * scale, scale, scale), col)
	for t: Dictionary in trees:
		_dot(t["pos"], 2 if t["kind"] in ["fir", "pine"] else 3, Color("4f8a4a") if t["kind"] in ["fir", "pine"] else Color("6ea65a"))
	for seg: Array in BurgMap.walls():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var n := int(a.distance_to(b) * scale)
		for k in n + 1:
			_dot(a.lerp(b, float(k) / maxi(n, 1)), 2, Color("8a8174"))
	for c: Vector2 in BurgMap.towers():
		_dot(c, 7, Color("8a8174"))
	_fill_world_rect(Rect2(BurgLayout.place("exhibition") - Vector2(9, 3.75), Vector2(18, 7.5)), Color("5a6470"))
	_fill_world_rect(Rect2(BurgLayout.place("tavern") - Vector2(7, 4.5), Vector2(14, 9)), Color("a8503c"))
	_fill_world_rect(Rect2(BurgLayout.place("stable") - Vector2(3.5, 6), Vector2(7, 12)), Color("8a4a34"))
	_fill_world_rect(Rect2(BurgLayout.place("smithy") - Vector2(4.5, 3.5), Vector2(9, 7)), Color("6a4a3a"))
	_fill_world_rect(Rect2(BurgLayout.place("tower") - Vector2(2.7, 2.7), Vector2(5.4, 5.4)), Color("8a8174"))
	_fill_world_rect(Rect2(BurgLayout.LISTS - Vector2(30, 0.4), Vector2(60, 0.8)), Color("b8322a"))
	for side: float in [-1.0, 1.0]:
		var z := BurgLayout.LISTS.y + side * (BurgLayout.LISTS_SIZE.y * 0.5 + 5.5)
		_fill_world_rect(Rect2(Vector2(BurgLayout.LISTS.x - 20, z - 1.5), Vector2(40, 3)), Color("b8322a") if side > 0 else Color("2f5fa8"))
	for st: Array in BurgBuilder.STALLS:
		_fill_world_rect(Rect2((st[1] as Vector2) - Vector2(2, 1.3), Vector2(4, 2.6)), (st[3] as Color).darkened(0.1))
	(_texture as ImageTexture).update(_image)


## Draws the Möwenbucht into the map (once it is loaded): ground (the sea deeper blue further
## out), the pier, the jetty and the mole, the lighthouse, the stands, the buoys.
static func add_coast(map: ParkMap) -> void:
	if _image == null:
		return
	var scale := SCALE
	for z in range(ParkMap.COAST_Z0, ParkMap.H):
		for x in range(ParkMap.PARK_X0, ParkMap.CITY_X0):
			var idx := z * ParkMap.W + x
			var kind: int = map.ground[idx]
			var col: Color = COLORS.get(kind, Color("9cc77a"))
			if kind == ParkMap.Ground.WATER:
				var depth := ParkLayout.WATER_Y - map.heights[z * (ParkMap.W + 1) + x]
				col = COLORS[kind].lerp(SEA_COLOR, clampf(depth / 3.0, 0.0, 1.0))
			elif kind == ParkMap.Ground.GRASS:
				var shade := 0.04 * sin(x * 0.3) * cos(z * 0.27)
				col = col.lightened(shade) if shade > 0 else col.darkened(-shade)
			_image.fill_rect(Rect2i(x * scale, z * scale, scale, scale), col)
	for d: Dictionary in map.decks:
		var a: Vector2 = d["a"]
		var b: Vector2 = d["b"]
		var n := int(a.distance_to(b) * scale) + 1
		for k in n + 1:
			_dot(a.lerp(b, float(k) / n), int(d["half"] * scale), COLORS[ParkMap.Ground.BRIDGE])
	for st: Array in CoastBuilder.STANDS:
		_fill_world_rect(Rect2((st[1] as Vector2) - Vector2(1.8, 1.3), Vector2(3.6, 2.6)), (st[2] as Color).darkened(0.1))
	_fill_world_rect(Rect2(CoastLayout.place("boat_rental") - Vector2(1.3, 1.8), Vector2(2.6, 3.6)), Color("2f6fb0"))
	_dot(CoastLayout.place("bandstand") + Vector2(0, -1.5), 10, Color("f4f1ea"))
	_dot(CoastLayout.place("lighthouse"), 5, Color("c8352e"))
	_dot(CoastLayout.place("lighthouse"), 2, Color("f4f1ea"))
	_fill_world_rect(Rect2(CoastLayout.place("cutter") - Vector2(5.5, 1.8), Vector2(11, 3.6)), Color("2e5a8a"))
	_fill_world_rect(Rect2(CoastLayout.place("lifeguard") - Vector2(1.4, 1.4), Vector2(2.8, 2.8)), Color("c8352e"))
	var x := -CoastLayout.BUOY_X
	while x <= CoastLayout.BUOY_X:
		_dot(Vector2(x, CoastLayout.BUOY_Z + 1.0), 1, Color("c8352e"))
		x += 13.0
	(_texture as ImageTexture).update(_image)


## Draws the Westpark into the map (once it is loaded): ground, rides and halls, trees.
static func add_fair(map: ParkMap, trees: Array) -> void:
	_fair_trees = trees
	if _image == null:
		return
	var scale := SCALE
	for z in range(ParkMap.FAIR_Z0, ParkMap.COAST_Z0):
		for x in ParkMap.PARK_X0:
			var kind: int = map.ground[z * ParkMap.W + x]
			var col: Color = COLORS.get(kind, Color("9cc77a"))
			if kind == ParkMap.Ground.GRASS:
				var shade := 0.04 * sin(x * 0.3) * cos(z * 0.27)
				col = col.lightened(shade) if shade > 0 else col.darkened(-shade)
			_image.fill_rect(Rect2i(x * scale, z * scale, scale, scale), col)
	for t: Dictionary in trees:
		_dot(t["pos"], 2 if t["kind"] in ["fir", "pine"] else 3, Color("4f8a4a") if t["kind"] in ["fir", "pine"] else Color("6ea65a"))
	# Rides and halls as coloured shapes.
	for b: Array in [["ghost_train", Vector2(26, 14), Color("5b3a7a")], ["arcade", Vector2(24, 16), Color("2c3e66")],
			["bumper_cars", Vector2(28, 18), Color("d8b040")], ["prize_counter", Vector2(4, 2.6), Color("2e86de")]]:
		var c: Vector2 = FairLayout.place(b[0])
		_fill_world_rect(Rect2(c - b[1] * 0.5, b[1]), b[2])
	for b: Array in FairBuilder.BOOTHS:
		var c: Vector2 = b[1]
		_fill_world_rect(Rect2(c - Vector2(2.5, 1.5), Vector2(5, 3)), (b[3] as Color).darkened(0.1))
	_dot(FairLayout.place("ferris_wheel"), 8, Color("e8442e"))
	_dot(FairLayout.place("ferris_wheel"), 5, Color("f1eee6"))
	_dot(FairLayout.place("carousel"), 6, Color("f2c230"))
	_dot(FairLayout.place("chain_swing"), 6, Color("2e86de"))
	_dot(FairLayout.place("fortune_teller"), 4, Color("5b2a7a"))
	var coaster: Vector2 = FairLayout.place("coaster")
	_fill_world_rect(Rect2(coaster - Vector2(25, 13), Vector2(50, 26)), Color("c8b8a0"))
	_fill_world_rect(Rect2(coaster - Vector2(21, 9), Vector2(42, 18)), Color("9cc77a"))
	(_texture as ImageTexture).update(_image)


static func _dot(p: Vector2, r: int, col: Color) -> void:
	var q := (p - ParkMap.ORIGIN) * SCALE
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dz * dz <= r * r:
				var px := int(q.x) + dx
				var pz := int(q.y) + dz
				if px >= 0 and pz >= 0 and px < _image.get_width() and pz < _image.get_height():
					_image.set_pixel(px, pz, col)


## Draws the Oststadt into the map (once it is loaded): ground runs and the buildings.
static func add_city(map: ParkMap) -> void:
	if _image == null:
		return
	var scale := SCALE
	for z in ParkMap.COAST_Z0:
		var x := ParkMap.CITY_X0
		while x < ParkMap.W:
			var kind: int = map.ground[z * ParkMap.W + x]
			var x1 := x + 1
			while x1 < ParkMap.W and map.ground[z * ParkMap.W + x1] == kind:
				x1 += 1
			_image.fill_rect(Rect2i(x * scale, z * scale, (x1 - x) * scale, scale), COLORS.get(kind, Color("9cc77a")))
			x = x1
	for h: Dictionary in CityLayout.houses():
		_fill_world_rect(h["rect"], ROOF_COLOR if h["roof"] == "gable" else Color("b0a8a0"))
	for b: Dictionary in CityLayout.BUILDINGS:
		_fill_world_rect(b["rect"], (b["color"] as Color).darkened(0.15))
	(_texture as ImageTexture).update(_image)


static func _fill_world_rect(r: Rect2, col: Color) -> void:
	var p := (r.position - ParkMap.ORIGIN) * SCALE
	_image.fill_rect(Rect2i(int(p.x), int(p.y), int(r.size.x * SCALE), int(r.size.y * SCALE)), col)


## Part of the map texture showing `view` (a world rectangle).
static func view_texture(map: ParkMap, view: Rect2, trees: Array = []) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = texture(map, trees)
	at.region = Rect2((view.position - ParkMap.ORIGIN) * SCALE, view.size * SCALE)
	return at


## The baked image (a copy), or null when it is missing or has the wrong size.
static func baked() -> Image:
	if not has_baked():
		return null
	var img := (load(BAKED) as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGB8)
	return img


static var _has_baked := -1


static func has_baked() -> bool:
	if _has_baked < 0:
		_has_baked = int(ResourceLoader.exists(BAKED) and Vector2i((load(BAKED) as Texture2D).get_size()) == Vector2i(ParkMap.W, ParkMap.H) * SCALE)
	return _has_baked == 1


## Saves the current map image (bake it with every area loaded).
static func save_png(path: String) -> Error:
	if _image == null:
		return ERR_UNCONFIGURED
	return _image.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)


## The parts of the baked image that differ from the current drawing: none when it is up to date
## (needs every area loaded).
static func stale_parts(world: World) -> Array[String]:
	var out: Array[String] = []
	var b := baked()
	if b == null:
		return ["no baked image"]
	draw_live(world)
	var parts := {"Stadtpark": Rect2i(ParkMap.PARK_X0, 0, ParkMap.CITY_X0 - ParkMap.PARK_X0, ParkMap.COAST_Z0),
		"Westpark": Rect2i(0, ParkMap.FAIR_Z0, ParkMap.PARK_X0, ParkMap.COAST_Z0 - ParkMap.FAIR_Z0),
		"Ritterburg": Rect2i(0, 0, ParkMap.PARK_X0, ParkMap.FAIR_Z0),
		"Oststadt": Rect2i(ParkMap.CITY_X0, 0, ParkMap.W - ParkMap.CITY_X0, ParkMap.COAST_Z0),
		"Möwenbucht": Rect2i(ParkMap.PARK_X0, ParkMap.COAST_Z0, ParkMap.CITY_X0 - ParkMap.PARK_X0, ParkMap.H - ParkMap.COAST_Z0)}
	for n: String in parts:
		var r: Rect2i = parts[n]
		r = Rect2i(r.position * SCALE, r.size * SCALE)
		if b.get_region(r).get_data() != _image.get_region(r).get_data():
			out.append(n)
	live = false
	reset()
	return out


## Draws the map as the world is now.
static func draw_live(world: World) -> void:
	live = true
	reset()
	texture(world.map, world.trees)


static func reset() -> void:
	_texture = null
	_image = null
