extends Scenario
## Needs, day and night, weather and seasons as the player experiences them.


func test_hunger_and_fatigue_rise_over_time() -> void:
	var n := player().needs
	var h0 := n.hunger
	var j0 := n.joy
	await wait(20.0)  # a third of a game hour (Needs.hunger_rate 5 per hour)
	check(n.hunger > h0 + 1.0, "hunger rises (%.1f -> %.1f)" % [h0, n.hunger])
	check(n.joy < j0, "joy decays")


func test_very_hungry_is_slower() -> void:
	var a := player()
	var p0 := a.global_position
	await move(Vector2(0, 1), 2.0)
	var normal := a.global_position.distance_to(p0)
	a.needs.hunger = 95.0
	p0 = a.global_position
	await move(Vector2(0, -1), 2.0)
	var hungry := a.global_position.distance_to(p0)
	check(hungry < normal * 0.7, "very hungry walks slower (%.1f vs %.1f m)" % [hungry, normal])


func test_hint_when_hungry() -> void:
	player().needs.hunger = 78.0
	game.player._hint_timer = 0.5
	await wait(1.0)
	check(toasted("hat Hunger"), "hunger hint toast")


func test_hint_when_tired_and_sad() -> void:
	player().needs.fatigue = 80.0
	game.player._hint_timer = 0.5
	await wait(1.0)
	check(toasted("ist müde"), "fatigue hint toast")
	player().needs.fatigue = 10.0
	player().needs.joy = 10.0
	game.player._hint_timer = 0.5
	await wait(1.0)
	check(toasted("ist traurig"), "sad hint toast")


func test_people_go_home_at_night() -> void:
	var before := _humans_in_park()
	Clock.set_time(23.0)
	await wait_until(func() -> bool: return _humans_in_park() < before / 2, 240.0)
	var after := _humans_in_park()
	check(after < before / 2, "most people left the park (%d -> %d)" % [before, after])


## Vendors stop working after their hours, so the stands close at night.
func test_stands_close_at_night() -> void:
	var shop := await open_shop("donut_stand")
	check(shop != null, "donut stand open at 11:00")
	Clock.set_time(22.5)
	check(await wait_until(func() -> bool: return not shop.is_open(), 300.0), "donut stand closed at night")


func _humans_in_park() -> int:
	var n := 0
	for a in world.actors:
		if a.is_human() and not a.inside and not a.controlled:
			n += 1
	return n


func test_rain_sends_people_to_shelter() -> void:
	Clock.set_weather(Clock.Weather.RAIN, 100000.0)
	var count := func() -> int:
		var n := 0
		for a in world.actors:
			if a.brain is HumanBrain and (a.brain as HumanBrain).current and (a.brain as HumanBrain).current.kind == "shelter":
				n += 1
		return n
	await wait_until(func() -> bool: return count.call() >= 3, 120.0)
	check(count.call() >= 3, "people look for shelter in the rain (%d)" % count.call())


func test_frozen_pond_in_winter() -> void:
	Clock.season_locked = true
	Clock.day = 3 * Clock.DAYS_PER_SEASON + 1  # middle of winter
	Clock.set_season(Clock.Season.WINTER)
	await wait(2.0)
	check(world.ice > 0.5, "pond freezes (ice %.2f)" % world.ice)
	var duck := present("erwin")
	duck.teleport(Vector3(45, 0, 6))
	await wait(1.0)
	check(not duck.swimming, "duck stands on the ice")
	Clock.day = Clock.DAYS_PER_SEASON + 1
	Clock.set_season(Clock.Season.SUMMER)


func test_lamps_light_up_at_night() -> void:
	Clock.set_time(23.0)
	await wait(2.0)
	var lit := 0
	for l in world.env.lamp_lights:
		if l.visible and l.light_energy > 0.5:
			lit += 1
	check(lit > 0, "street lamps on at night (%d)" % lit)


## Bridge ends rest on the ground over the whole deck width, and walking from the path onto
## the bridge has no step (the creek is crossed at an angle, so one corner used to hang).
func test_bridge_ends_on_ground() -> void:
	var m := world.map
	for b: Dictionary in m.bridges:
		var dir: Vector2 = b["dir"]
		var side := Vector2(-dir.y, dir.x) * (float(b["width"]) * 0.5)
		for end: Array in [[b["a"], 0.0], [b["b"], 1.0]]:
			var e: Vector2 = end[0]
			var t: float = end[1]
			var deck: float = lerpf(b["h0"], b["h1"], t) + ParkMap.deck_lift(t, b["length"])
			for q: Vector2 in [e + side, e, e - side]:
				var gap := deck - m.height_at(q.x, q.y)
				check(gap > -0.1 and gap < 0.12, "%s: end corner on the ground (gap %.2f m)" % [b["name"], gap])
		# Walk the centre line from 2 m before to 2 m onto the bridge: no step.
		var a: Vector2 = b["a"]
		var prev := m.walk_height(a.x - dir.x * 2.0, a.y - dir.y * 2.0)
		var worst := 0.0
		for k in range(1, 41):
			var p := a - dir * 2.0 + dir * (k * 0.1)
			var h := m.walk_height(p.x, p.y)
			worst = maxf(worst, absf(h - prev))
			prev = h
		check(worst < 0.06, "%s: no step onto the bridge (%.2f m)" % [b["name"], worst])
	# The player walks over the Holzsteg.
	var br: Dictionary = m.bridges.filter(func(x: Dictionary) -> bool: return x["name"] == "Holzsteg")[0]
	var from: Vector2 = (br["a"] as Vector2) - (br["dir"] as Vector2) * 3.0
	var to: Vector2 = (br["b"] as Vector2) + (br["dir"] as Vector2) * 3.0
	await put_player(Vector3(from.x, 0, from.y))
	check(await walk_to(Vector3(to.x, 0, to.y), 30.0, false, 1.0), "walks over the Holzsteg")
	await shot("holzsteg", {"player": head(player())})


## Path surfaces are smooth strips: the 1 m ground cells under them are drawn as grass (no
## staircase at the edges), except in gravel and dirt yards and where no strip is drawn.
func test_smooth_path_edges() -> void:
	var m := world.map
	var tb := TerrainBuilder.new(m)
	var on_path := 0
	var hidden := 0
	for idx in range(0, ParkMap.W * ParkMap.H, 7):
		var x := idx % ParkMap.W
		var z := idx / ParkMap.W
		var kind: int = m.ground[idx]
		if m.path_dist[idx] <= 0.0 and kind == m.path_ground(idx):
			on_path += 1
			if tb._under_ribbon(x, z, kind) >= 0:
				hidden += 1
	check(hidden > on_path * 0.9, "almost all path cells are under the smooth strip (%d of %d)" % [hidden, on_path])
	var boule: Vector2 = ParkLayout.AREAS["boule"]["pos"]
	var c := ParkMap.to_cell(boule)
	check(tb._under_ribbon(c.x, c.y, m.ground[c.y * ParkMap.W + c.x]) < 0, "the boule yard keeps its gravel")
	var paths := world.find_child("Paths", true, false) as MeshInstance3D
	check(paths != null and paths.mesh.get_surface_count() > 0, "path strips are built")


## Procedural surface patterns (no textures): paths, bridges, plazas, sidewalks, streets, bark,
## leaves and needles. One surface per pattern; path strips carry u = metres along the path.
func test_surface_patterns() -> void:
	var paths := world.find_child("Paths", true, false) as MeshInstance3D
	var names := {}
	for i in paths.mesh.get_surface_count():
		var sname: String = paths.mesh.surface_get_name(i)
		names[sname] = i
		var mat := paths.mesh.surface_get_material(i) as ShaderMaterial
		check(mat != null and mat.shader == Materials.SURFACE and mat.get_shader_parameter("pattern") == Materials.PATTERNS.find(sname),
			"%s uses the surface shader with its pattern" % sname)
	for sname: String in ["paved", "gravel", "earth", "curb"]:
		check(names.has(sname), "paths have a %s surface" % sname)
	var arrays: Array = paths.mesh.surface_get_arrays(names["paved"])
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var longest := 0.0
	var across := 0.0
	for k in uv.size():
		longest = maxf(longest, uv[k].x)
		across = maxf(across, absf(uv[k].y))
	check(longest > 100.0, "u runs along the main paths in metres (%.0f m)" % longest)
	check(across > 1.0 and across < 3.0, "v is metres from the middle (%.2f)" % across)
	# Neighbouring vertices: u changes about as much as the distance between them.
	var ok := 0
	for k in range(0, mini(uv.size(), 600), 3):
		var du := absf(uv[k + 1].x - uv[k].x)
		var d := Vector2(verts[k + 1].x - verts[k].x, verts[k + 1].z - verts[k].z).length()
		if du <= d + 0.5:
			ok += 1
	check(ok >= mini(uv.size(), 600) / 3 * 0.95, "u follows the path, no jumps inside a piece")
	for style: Array in [["wood", "planks"], ["stone", "cobbles"], ["stone", "masonry"]]:
		var found := false
		for n in world.park_root.get_children():   # the park's scenery (World.seal_park)
			if n.name.begins_with("Bridge_") and n is MeshInstance3D:
				var mesh := (n as MeshInstance3D).mesh
				for i in mesh.get_surface_count():
					found = found or mesh.surface_get_name(i) == style[1]
		check(found, "a %s bridge has %s" % style)
	for node_name: String in ["Plazas", "Surroundings"]:
		var mesh := (world.find_child(node_name, true, false) as MeshInstance3D).mesh
		var have := []
		for i in mesh.get_surface_count():
			have.append(mesh.surface_get_name(i))
		for want: String in {"Plazas": ["rings", "curb", "paved"], "Surroundings": ["paved", "asphalt"]}[node_name]:
			check(want in have, "%s have %s (%s)" % [node_name, want, have])
	var oak := NatureModels.tree("oak", 0)
	var tree_surfaces := []
	for i in oak.get_surface_count():
		tree_surfaces.append(oak.surface_get_name(i))
	check(tree_surfaces == ["plant"], "wood and leaves of a tree are one draw call (%s)" % [tree_surfaces])
	var leaves: PackedVector2Array = oak.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	check(Array(leaves).any(func(q: Vector2) -> bool: return q.x >= 2.0) and Array(leaves).any(func(q: Vector2) -> bool: return q.x <= 1.0),
		"it has bark (u from 2 on) and leaf cards")
	var light := NatureModels.tree("oak", 0, true).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	check(light.size() * 3 < leaves.size(), "far trees are much lighter (%d of %d vertices)" % [light.size(), leaves.size()])
	var a := player()
	await put_player(Vector3(-27, 0, 12), Vector3(-32, 0, 8))
	await shot("pavers", {"player": head(a)})
	await put_player(Vector3(-50, 0, 25), Vector3(-56, 0, 18))
	await shot("plaza_rings", {"player": head(a)})


## Whoever is at home is rested at once, the bridge troll too while he is away by day.
func test_rested_at_home_at_once() -> void:
	var herbert := present("herbert")
	herbert.brain.suspend()
	herbert.needs.hunger = 85.0
	herbert.needs.fatigue = 90.0
	herbert.needs.joy = 10.0
	herbert.inside = true
	herbert.visible = false
	await frames(2)
	check(herbert.needs.hunger <= 20.0 and herbert.needs.fatigue <= 10.0 and herbert.needs.joy >= 75.0,
		"at home: fed, rested and cheerful at once (%s)" % herbert.needs.to_dict())
	# The troll leaves only when his performance at the bridge is over (up to 7 game hours, see
	# doc/testing-notes.md); send him home like a skipped night does.
	var bruno := present("bruno")
	bruno.brain.suspend()
	bruno.needs.fatigue = 90.0
	bruno.inside = true
	bruno.visible = false
	await frames(2)
	check(bruno.needs.fatigue <= 10.0, "the troll is rested while he is away")


## At midnight animals still in the park are rested; the controlled character is not.
func test_animals_rested_at_midnight() -> void:
	var animal: Actor = null
	for a in world.actors:
		if not a.is_human() and not a.inside and not a.controlled:
			animal = a
			break
	check(animal != null, "an animal in the park")
	animal.needs.hunger = 90.0
	animal.needs.fatigue = 90.0
	player().needs.hunger = 60.0
	Clock.set_time(23.95)
	var day := Clock.day
	check(await wait_until(func() -> bool: return Clock.day > day, 30.0), "midnight comes")
	await frames(2)
	check(animal.needs.hunger < 21.0 and animal.needs.fatigue < 11.0,
		"%s rested at midnight (%s)" % [animal.display_name, animal.needs.to_dict()])
	check(player().needs.hunger > 50.0, "the player's character is not rested at midnight")


## Storm: lightning lights up the sky, thunder plays, the wind gets loud.
func test_storm_lightning_and_thunder() -> void:
	var env: EnvironmentController = world.env
	var wind: AudioStreamPlayer = Sound._ambient["wind"]
	var wind0 := db_to_linear(wind.volume_db)
	Sound._ui.stream = null
	Clock.set_weather(Clock.Weather.STORM, 100000.0)
	env._storm_timer = 0.5
	check(await wait_until(func() -> bool: return env._flash > 0.5, 20.0), "a lightning flash")
	check(Sound._ui.stream == Sound._stream("thunder"), "thunder plays")
	await wait(3.0)
	check(db_to_linear(wind.volume_db) > wind0 + 0.05, "the wind gets louder (%.2f -> %.2f)" % [wind0, db_to_linear(wind.volume_db)])
	Clock.set_weather(Clock.Weather.SUNNY, 100000.0)


## Owl, hedgehog and fox sleep by day and come out at night; the squirrels go to their dreys.
func test_night_animals() -> void:
	var night_ids: Array[String] = ["eulalia", "stachel", "fridolin"]
	var all_inside := func() -> bool: return night_ids.all(func(id: String) -> bool: return world.find_actor(id).inside)
	check(await wait_until(all_inside, 60.0), "owl, hedgehog and fox sleep by day")
	Clock.set_time(23.0)
	check(await wait_until(func() -> bool: return night_ids.all(func(id: String) -> bool: return not world.find_actor(id).inside), 60.0),
		"they come out at night (%s)" % str(night_ids.filter(func(id: String) -> bool: return world.find_actor(id).inside)))
	var squirrels := world.actors.filter(func(a: Actor) -> bool: return a.species == "squirrel" and not a.controlled)
	check(not squirrels.is_empty(), "there are squirrels")
	var asleep := func(a: Actor) -> bool: return a.inside or (a.brain as AnimalBrain).state in ["climb", "up"]
	check(await wait_until(func() -> bool: return squirrels.all(asleep), 60.0),
		"the squirrels climb into their dreys (%s)" % str(squirrels.filter(func(a: Actor) -> bool: return not asleep.call(a)).map(func(a: Actor) -> String: return a.actor_id)))
