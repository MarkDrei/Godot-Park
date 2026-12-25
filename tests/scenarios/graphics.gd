extends Scenario
## Graphics (doc/graphics.md): the year's decorations, what falls and flies in which weather, the
## light of the lamps, grass only where it may grow, trees near and far, the quality levels and
## the automatic choice between them, no holes in the ground between the areas. How it looks is
## checked with pictures (scripts/gallery.py, scripts/web_test.sh).


func _day(season: int, progress: float, hour := 11.0, weather := Clock.Weather.SUNNY) -> void:
	Clock.day = season * Clock.DAYS_PER_SEASON + int(progress * Clock.DAYS_PER_SEASON)
	Clock.set_season(season)
	Clock.set_time(hour)
	Clock.set_weather(weather, 100000.0)
	world.env.settle()
	await frames(4)


func teardown() -> void:
	super()
	for key: String in ["quality", "auto_rank", "auto_ceiling"]:
		GameState.settings[key] = GameState.DEFAULT_SETTINGS[key]
	game.graphics._gave_up = false
	game.graphics._from_fps = 0.0
	game.apply_quality()
	Clock.day = Clock.Season.SUMMER * Clock.DAYS_PER_SEASON + 1
	Clock.set_season(Clock.Season.SUMMER)
	world.env.settle()


# --- The year ------------------------------------------------------------------------------

func test_seasonal_decorations() -> void:
	var names := ["Spring", "Summer", "Autumn", "Winter"]
	for s in 4:
		await _day(s, 0.4)
		for k in 4:
			var root := world.static_root.find_child(names[k], true, false) as Node3D
			check_eq(root.visible, k == s, "%s's decorations in %s" % [names[k], names[s]])
		var pieces := world.static_root.find_child(names[s], true, false).find_children("*", "MeshInstance3D", true, false).size()
		check(pieces >= 2, "%s has decorations (%d)" % [names[s], pieces])


## The next season's things are made step by step while the current one runs out: its first day
## does not have to wait for them.
func test_next_season_is_prepared() -> void:
	var before := world.seasons
	var holder := Node3D.new()
	world.add_child(holder)
	world.seasons = SeasonalDecor.new(world)
	world.seasons.build(holder)
	var autumn := holder.get_node("Autumn") as Node3D
	await _day(Clock.Season.SUMMER, 0.3)
	check(holder.get_node("Summer").has_node("Melted"), "summer's things are there")
	check(not autumn.has_node("Melted"), "nothing for autumn yet")
	await _day(Clock.Season.SUMMER, 0.9)
	check(await wait_until(func() -> bool: return autumn.has_node("Melted"), 200.0), "autumn's things are made before it comes")
	check(not autumn.visible, "… and wait out of sight")
	await _day(Clock.Season.WINTER, 0.1)
	check(holder.get_node("Winter").has_node("Melted"), "a season that comes all of a sudden gets them at once")
	world.seasons = before
	holder.queue_free()
	await frames(1)


func test_what_falls_and_flies() -> void:
	var drift := world.env.drift
	await _day(Clock.Season.SPRING, 0.3)
	check(drift.amount_of("petals") > 0.5, "petals fall in spring (%.2f)" % drift.amount_of("petals"))
	check(drift.amount_of("butterflies") > 0.2, "butterflies on a fine day in spring")
	check_eq(drift.amount_of("leaves"), 0.0, "no leaves fall in spring")
	await _day(Clock.Season.SUMMER, 0.4, 23.5)
	check(drift.amount_of("fireflies") > 0.5, "fireflies on a summer night")
	check_eq(drift.amount_of("butterflies"), 0.0, "butterflies sleep at night")
	await _day(Clock.Season.AUTUMN, 0.6)
	check(drift.amount_of("leaves") > 0.7, "leaves fall in autumn (%.2f)" % drift.amount_of("leaves"))
	await _day(Clock.Season.WINTER, 0.4, 12.0, Clock.Weather.SNOW)
	check(drift.amount_of("snow") > 0.9, "snow falls (%.2f)" % drift.amount_of("snow"))
	check(world.ice > 0.9, "the pond is frozen (%.2f)" % world.ice)
	await _day(Clock.Season.SUMMER, 0.4, 12.0, Clock.Weather.RAIN)
	check(drift.amount_of("rain") > 0.5 and drift.amount_of("splash") > 0.5, "rain falls and splashes")
	check_eq(drift.amount_of("butterflies"), 0.0, "butterflies hide from the rain")
	check_eq(world.ice, 0.0, "no ice in summer")


func test_balloons_and_kites() -> void:
	var sky := world.env.sky_life
	await _day(Clock.Season.SUMMER, 0.4)
	check(sky._balloons.all(func(b: Node3D) -> bool: return b.visible), "balloons on a fine summer's day")
	check(not sky._kites[0].visible, "no kites in summer")
	Clock.set_weather(Clock.Weather.RAIN, 100000.0)
	world.env.settle()
	await frames(3)
	check(not sky._balloons[0].visible, "no balloons in the rain")
	await _day(Clock.Season.AUTUMN, 0.3)
	check(await wait_until(func() -> bool: return sky._kites.all(func(k: Node3D) -> bool: return k.visible and k.position.y > 15.0), 30.0),
		"kites rise over the great meadow in autumn")


# --- Light and land ------------------------------------------------------------------------

func test_lamps_light_the_ground() -> void:
	await _day(Clock.Season.SUMMER, 0.4, 12.0)
	check(not world.env.halos.visible, "no halos by day")
	await _day(Clock.Season.SUMMER, 0.4, 23.0)
	check(world.env.halos.visible, "halos round the lamps at night")
	check_eq(world.env.halos.multimesh.instance_count, world.lamps.size() + world.fires.size(), "one halo per lamp and fire")
	for l: Vector3 in world.lamps:
		check(world.land.light_at(Vector2(l.x, l.z)) > 0.6, "the ground under the lamp at %s is lit" % l)
	check_eq(world.land.light_at(Vector2(60, -40)), 0.0, "the middle of the meadow is dark")
	var before := world.lamps.size()
	await city()
	check(world.lamps.size() > before, "the town brings its lamps (%d, before %d)" % [world.lamps.size(), before])
	check_eq(world.env.halos.multimesh.instance_count, world.lamps.size() + world.fires.size(), "… with their halos")
	check(world.land.light_at(Vector2(world.lamps[-1].x, world.lamps[-1].z)) > 0.6, "… and their light")
	check(not get_viewport().disable_3d, "the world is drawn again after loading")


func test_grass_only_where_it_may_grow() -> void:
	var land := world.land
	check(land.grass_at(Vector2(60, -40)) > 0.8, "high grass on the great meadow (%.2f)" % land.grass_at(Vector2(60, -40)))
	for id: String in ["fountain", "food_court"]:
		check_eq(land.grass_at(ParkLayout.place(id) + Vector2(4.5, 0)), 0.0, "no grass on the square '%s'" % id)
	for path: Dictionary in world.map.paths:
		var pts: Array = path["points"]
		var p: Vector2 = pts[pts.size() / 2]
		if world.map.ground_at(p) != ParkMap.Ground.GRASS:
			check_eq(land.grass_at(p), 0.0, "no grass on the way '%s' at %s" % [path.get("id", ""), p])
	for g: Vector3 in Gameplay.eggs.gnome_spots.values():
		check(land.grass_at(Vector2(g.x, g.z)) <= 0.3, "a gnome does not drown in the grass at %s" % g)


# --- Trees ---------------------------------------------------------------------------------

func _fields() -> Array[TreeField]:
	var out: Array[TreeField] = []
	for n in world.static_root.find_children("*", "Node3D", true, false):
		if n is TreeField:
			out.append(n)
	return out


func test_trees_near_and_far() -> void:
	GameState.settings["quality"] = "medium"
	game.apply_quality()
	await put_player(place("fountain") + Vector3(0, 0, 9))
	await wait(1.5)
	var cam := get_viewport().get_camera_3d().global_position
	var near := 0
	var made := 0
	for f in _fields():
		made += f._near.size()
		for i in f.size():
			var t := f._trees[i]
			var p: Vector2 = t["pos"]
			if p.distance_to(Vector2(cam.x, cam.z)) < TreeField.near_radius:
				near += 1
				check(f._near.has(Vector2i(floori(p.x / TreeField.SQUARE), floori(p.y / TreeField.SQUARE))), "the full version of a near tree is there")
	check(near > 10, "trees round the camera in full (%d)" % near)
	check(made < 40, "only the squares round the camera are made (%d)" % made)
	var here := _corners_near(cam)
	check(here > 0, "trees right beside the camera")
	GameState.settings["quality"] = "low"
	game.apply_quality()
	await wait(1.0)
	check(_corners_near(cam) > 0 and _corners_near(cam) < here * 0.5, "low: near trees keep the light shape (%d of %d corners)" % [_corners_near(cam), here])


func test_felled_tree_is_gone_near_and_far() -> void:
	var f := _fields()[0]
	var c := f._trees[0]["pos"] as Vector2
	f.update_near(c)
	var near := func() -> int: return _corners(f._near[Vector2i(floori(c.x / TreeField.SQUARE), floori(c.y / TreeField.SQUARE))])
	var far := func() -> int: return _corners(f._tiles[Vector2i(floori(c.x / TreeField.TILE), floori(c.y / TreeField.TILE))]["far"])
	var full: int = near.call()
	var light: int = far.call()
	check(full > 0 and light > 0, "the tree beside the camera is drawn in both versions")
	f.set_tree_visible(0, false)
	check(near.call() < full and far.call() < light, "felled: gone from both")
	f.set_tree_visible(0, true)
	check(near.call() == full and far.call() == light, "… and there again")


## Corners of the near trees in the squares within 20 m of p.
func _corners_near(p: Vector3) -> int:
	var n := 0
	for f in _fields():
		for k: Vector2i in f._near:
			if TreeField._distance(k, Vector2(p.x, p.z)) < 20.0:
				n += _corners(f._near[k])
	return n


func _corners(mi: MeshInstance3D) -> int:
	return (mi.mesh as ArrayMesh).surface_get_array_len(0) if mi and mi.mesh else 0


# --- Quality -------------------------------------------------------------------------------

func test_quality_levels() -> void:
	for level: String in GraphicsQuality.LEVELS:
		GameState.settings["quality"] = level
		game.apply_quality()
		var env := world.env
		check_eq(env.sun.shadow_enabled, level != "low", "%s: shadows of the sun" % level)
		check_eq(env.blobs.visible, level == "low", "%s: round shadows under people instead" % level)
		check_eq(env.env.glow_enabled, level == "high", "%s: glow" % level)
		check_eq((Materials.get_material("water") as ShaderMaterial).shader == Materials.WATER_MIRROR, level == "high", "%s: water mirrors the bank" % level)
		check(env.grass.get_child_count() > 0, "%s: grass grows" % level)
	var share := func(level: String) -> int:
		GameState.settings["quality"] = level
		game.apply_quality()
		await frames(2)
		return ((world.env.drift.get_node("rain") as MultiMeshInstance3D).multimesh).visible_instance_count
	check(await share.call("low") < await share.call("high"), "less rain on slow phones")


## "Automatisch": coarser picture first, then a lower level; up again when there is room; not back
## to what was too much; left alone where less does not help.
func test_automatic_quality() -> void:
	var g := game.graphics
	GameState.settings["quality"] = "auto"
	GameState.settings["auto_rank"] = -1
	GameState.settings["auto_ceiling"] = 99
	game.apply_quality()
	check_eq([g.level, g.step], ["high", 0], "a PC starts with everything")
	g.judge(60.0)
	check_eq([g.level, g.step], ["high", 0], "fast enough: stays")
	g.judge(22.0)
	check_eq([g.level, g.step], ["high", 1], "too slow: a coarser picture")
	g.judge(27.0)
	g.judge(33.0)
	check_eq([g.level, g.step], ["medium", 0], "still too slow: a lower level")
	for i in 4:
		g.judge(60.0)
	check_eq([g.level, g.step], ["medium", 0], "fast now, but the step above was too much")
	check_eq(GameState.settings["auto_rank"], g._rank("medium", 0), "remembered for the next start")
	game.apply_quality()   # the next start
	check_eq([g.level, g.step], ["medium", 0], "the next start begins there")
	for i in 3:
		g.judge(60.0)
	check_eq([g.level, g.step], ["high", 2], "… and tries one step more")
	# Where the frames are capped, less picture does not help.
	GameState.settings["auto_rank"] = -1
	GameState.settings["auto_ceiling"] = 99
	game.apply_quality()
	for i in 4:
		g.judge(30.0)
	check_eq([g.level, g.step], ["high", 0], "a level less was not faster: back to the full picture")
	check(g._gave_up, "… and left alone")


# --- No holes ------------------------------------------------------------------------------

func _vertices(mesh: Mesh, at: Vector3, cond: Callable) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if cond.call(v + at):
				n += 1
	return n


## The cheap views of the castle and the bay reach their neighbours' ground (there was a gap of two
## metres, the sky showed through it).
func test_backdrops_reach_the_neighbours() -> void:
	var burg := world.burg_backdrop.get_node("Ground") as MeshInstance3D
	check(_vertices(burg.mesh, burg.position, func(v: Vector3) -> bool: return absf(v.x - ParkLayout.BURG_MAX.x) < 0.01) > 40, "the castle's hill up to the Nordwald")
	check(_vertices(burg.mesh, burg.position, func(v: Vector3) -> bool: return absf(v.z - ParkLayout.BURG_MAX.y) < 0.01) > 60, "… and to the Westpark")
	var bay := world.coast_backdrop.get_node("Ground") as MeshInstance3D
	check(_vertices(bay.mesh, bay.position, func(v: Vector3) -> bool: return absf(v.x - ParkLayout.COAST_MAX.x) < 0.01) > 15, "the beach up to the harbour town")


## The sea is closed from the bay to the horizon (its rings of squares left a strip open).
func test_sea_has_no_gaps() -> void:
	var arrays := CoastBackdrop.sea_mesh().surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for z: float in [251.3, 333.3, 777.7]:
		var spans: Array[Vector2] = []
		for i in range(0, corners.size(), 6):   # a square is two triangles
			var lo := v[corners[i]]
			var hi := lo
			for k in 6:
				lo = lo.min(v[corners[i + k]])
				hi = hi.max(v[corners[i + k]])
			if lo.z <= z and z <= hi.z:
				spans.append(Vector2(lo.x, hi.x))
		spans.sort()
		var x := CoastBackdrop.SEA.position.x
		for s in spans:
			check(s.x <= x + 0.01, "the sea at z %.0f has a gap from x %.0f to %.0f" % [z, x, s.x])
			x = maxf(x, s.y)
		check(x >= CoastBackdrop.SEA.end.x - 0.01, "the sea at z %.0f reaches x %.0f" % [z, x])
