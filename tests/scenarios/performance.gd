extends Scenario
## Performance: actors far from the camera update less often (and still get where they go),
## the town's traffic rests while the player is in the park, the bucket grids for cars and
## people find the same as a full search, path searches keep to a budget per physics tick,
## people react to the rain one by one, and the performance overlay in the settings.

const PARK := Vector3(60, 0, -40)
const TOWN := Vector3(240, 0, -51)   # market square


func test_far_actors_update_less_often() -> void:
	await put_player(PARK)
	await wait(0.5)
	var far: Actor = null
	for a in world.actors:
		if a.is_human() and not a.inside and not a.controlled and a.lod_distance > 170.0:
			far = a
	check(far != null, "somebody far away")
	if far == null:
		return
	check(world.crowd.pace(far) >= 0.2, "far away: a few steps a second (%.2f s)" % world.crowd.pace(far))
	check(player().is_physics_processing() and not far.is_physics_processing(), "only the player moves in every physics frame")
	# Still walks to its goal, in coarser steps.
	far.brain.suspend()
	(far.brain as HumanBrain).think = 600.0
	var goal := far.global_position
	for i in 16:
		var q := far.global_position + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 12.0
		if not world.map.is_solid(Vector2(q.x, q.z), far.nav_profile) and Vector2(q.x - PARK.x, q.z - PARK.z).length() > 170.0:
			goal = q
			break
	check(goal != far.global_position, "a free spot 12 m away")
	far.go_to(goal)
	check(await wait_until(func() -> bool: return far.path.is_empty() and far.global_position.distance_to(goal) < 1.5, 30.0),
		"far walker arrives (%.1f m left)" % far.global_position.distance_to(goal))
	# Fewer updates than actors.
	var t0 := Actor.ticks
	var f0 := Engine.get_physics_frames()
	await frames(30)
	var per_step := float(Actor.ticks - t0) / maxi(1, Engine.get_physics_frames() - f0)
	check(per_step < world.actors.size() * 0.25, "%.0f of %d actors update per physics frame" % [per_step, world.actors.size()])


## Somebody walking close by glides from step to step: in every frame a little, never far at once,
## and ends up where the steps say.
func test_walkers_glide() -> void:
	await put_player(PARK)
	var a := hold_npc("lena", PARK + Vector3(4, 0, -3))
	player().face(a.global_position, true)
	game.camera.follow(player(), false)
	await wait(0.4)
	check(a.seen, "she is on the screen")
	var goal := a.global_position
	for i in 16:
		var q := a.global_position + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 6.0
		if world.nav.line_clear(a.ground_pos(), Vector2(q.x, q.z)):
			goal = q
			break
	a.go_to(goal)
	await wait(0.6)
	var steps := []
	var last := a.global_position
	var t0 := Actor.ticks
	for i in 40:
		await get_tree().process_frame
		steps.append(last.distance_to(a.global_position) / maxf(get_process_delta_time(), 0.001))
		last = a.global_position
	var standing := steps.filter(func(v: float) -> bool: return v < 0.2).size()
	check(standing <= 4, "moves on in every frame (%d of 40 without a move)" % standing)
	check(steps.max() < Actor.BASE_WALK * 2.2, "never jumps (%.1f m/s at most)" % steps.max())
	check(await wait_until(func() -> bool: return a.path.is_empty() and a.global_position.distance_to(goal) < 0.6, 20.0),
		"arrives (%.1f m left)" % a.global_position.distance_to(goal))


## The town's parked cars are melted into one mesh per square; a car that is moved takes its own
## meshes again and leaves the melted ones.
func test_parked_cars_are_melted() -> void:
	var c := await city()
	var parked := c.cars.filter(func(x: Car) -> bool: return x.row != null)
	check(parked.size() > 60, "%d cars stand in melted rows" % parked.size())
	check(parked.all(func(x: Car) -> bool: return not x.mesh.visible and not x.far_mesh.visible), "their own meshes are hidden")
	var row: ParkedCars = parked[0].row
	var corners := func() -> int:
		var n := 0
		for mi: MeshInstance3D in row.get_children():
			n += (mi.mesh as ArrayMesh).surface_get_array_len(0) if mi.mesh else 0
		return n
	var one: Car = parked[0]
	var own := (one.mesh.mesh as ArrayMesh).surface_get_array_len(0) + (one.far_mesh.mesh as ArrayMesh).surface_get_array_len(0)
	var before: int = corners.call()
	check(row.get_child_count() < parked.size(), "%d meshes for %d cars" % [row.get_child_count(), parked.size()])
	var at := one.pos2()
	one.place(at + Vector2(0, 30), one.yaw)
	check(one.row == null and one.mesh.visible and one.far_mesh.visible, "moved: seen on its own")
	check_eq(corners.call(), before - own, "… and gone from the row")
	check(c.car_at(at) != one and c.car_at(at + Vector2(0, 30)) == one, "found where it stands now")
	one.place(at, one.yaw)


func test_traffic_rests_in_the_park() -> void:
	await all_areas()   # split: the town sleeps anyway while the player is in the park
	var t := (await city()).traffic
	await put_player(TOWN)
	await wait(1.0)
	check(not t.resting, "traffic drives while the player is in town")
	await put_player(PARK)
	await wait(0.5)
	check(t.resting, "traffic rests while the player is in the park")
	var before := {}
	for a: Traffic.Agent in t.agents:
		before[a.car] = a.car.pos2()
	await wait(2.0)
	var moved := 0
	for c: Car in before:
		if is_instance_valid(c) and c.pos2().distance_to(before[c]) > 0.05:
			moved += 1
	check_eq(moved, 0, "no AI car moved while resting")
	await put_player(TOWN)
	await wait(4.0)
	check(not t.resting, "back in town: the traffic drives again")
	moved = 0
	for c: Car in before:
		if is_instance_valid(c) and c.pos2().distance_to(before[c]) > 1.0:
			moved += 1
	check(moved >= 3, "%d AI cars drove on" % moved)


func test_grids_find_the_same_as_a_full_search() -> void:
	await city()
	await wait(0.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40:
		var p := Vector2(rng.randf_range(135, 385), rng.randf_range(-265, 85))
		var r := rng.randf_range(3.0, 30.0)
		var full := world.city.cars.filter(func(c: Car) -> bool: return c.pos2().distance_to(p) <= r)
		check_eq(world.city.cars_near(p, r).size(), full.size(), "cars within %.0f m of %s" % [r, str(p.round())])
	for i in 40:
		var q := Vector3(rng.randf_range(-130, 390), 0, rng.randf_range(-270, 90))
		var r := rng.randf_range(2.0, 40.0)
		var full := world.actors.filter(func(a: Actor) -> bool:
			return a.visible and not a.inside and Vector2(a.global_position.x - q.x, a.global_position.z - q.z).length() <= r)
		check_eq(world.actors_near(q, r).size(), full.size(), "people within %.0f m of %s" % [r, str(q.round())])
	# A car put somewhere by hand is found there at once.
	var c := await new_car("small", Vector2(208.25, -30.0))
	c.place(Vector2(208.25, -20.0), 0.0)
	check(world.city.car_at(Vector2(208.25, -20.0)) == c, "moved car found at its new place")


func test_path_budget_per_tick() -> void:
	await city()
	await put_player(TOWN)
	await get_tree().physics_frame
	# Long walks across the town until this tick's budget is spent.
	var n := 0
	var ok := true
	while not Navigator.busy() and n < 200:
		ok = ok and not world.nav.find_path(Vector3(150, 0, -40), Vector3(600, 0, -40 + n % 40)).is_empty()
		n += 1
	check(Navigator.busy(), "budget spent after %d long paths" % n)
	check(ok, "the paths were found")
	# Nobody picks a new activity (and so a new path) in this tick ...
	var idle: Array[HumanBrain] = []
	for a in world.actors_near(player().global_position, 120.0):
		if a.brain is HumanBrain and not a.controlled and (a.brain as HumanBrain).current == null:
			idle.append(a.brain)
	for b in idle:
		b.think = 0.0
		b.update(0.01)
		check(b.current == null, "%s waits for the next tick" % b.actor.display_name)
		# (People take turns in fixed ticks: beside somebody who searches every time one would wait forever.)
		check_eq(b.actor.due, world.crowd._frame + 1, "… and gets the very next one")
	# ... and in the next one the budget is free again.
	await get_tree().physics_frame
	check(not Navigator.busy(), "budget free in the next tick")


func test_rain_reaction_spread() -> void:
	await put_player(PARK)
	Clock.set_weather(Clock.Weather.SUNNY, 100000.0)
	var start := {}   # brain -> activity at the start of the rain
	# The park woke up for this test (split areas): its people pick their activities first.
	await wait_until(func() -> bool:
		start.clear()
		for a in world.actors:
			var b := a.brain as HumanBrain
			if b and not a.inside and not a.controlled and b.current and b.current.kind == "wander":
				start[b] = b.current
		return start.size() >= 4, 20.0)
	check(start.size() >= 4, "%d people wandering" % start.size())
	Clock.set_weather(Clock.Weather.RAIN, 100000.0)
	var f0 := Engine.get_physics_frames()
	var tps := float(Engine.physics_ticks_per_second)
	var reacted := []   # game seconds after the rain started
	var left := start.duplicate()
	while not left.is_empty() and Engine.get_physics_frames() - f0 < 16.0 * tps:
		await get_tree().physics_frame
		for b: HumanBrain in left.keys():
			if b.current != left[b]:
				reacted.append(snappedf((Engine.get_physics_frames() - f0) / tps, 0.1))
				left.erase(b)
	var first_second := reacted.filter(func(t: float) -> bool: return t <= 1.0).size()
	check(reacted.size() >= 3, "%d of %d stopped wandering" % [reacted.size(), start.size()])
	check(first_second * 2 <= start.size(), "they notice the rain one by one, not all at once (%s s)" % str(reacted))
	Clock.set_weather(Clock.Weather.SUNNY, 100000.0)


func test_performance_overlay() -> void:
	GameState.settings["show_fps"] = false   # settings.cfg is shared by all runs
	await press("pause")
	check(await click_button("Einstellungen"), "Einstellungen")
	check(await tap_button("Leistung anzeigen"), "checkbox Leistung anzeigen")
	check(GameState.settings.get("show_fps", false), "setting on")
	await click_button("Zurück")
	await click_button("Weiterspielen")
	await wait(3.0)
	var text := UI.hud.fps_label.text
	check(UI.hud.fps_label.visible and text.contains("FPS") and text.contains("Skript") and text.contains("Draws")
		and text.contains("Figuren aktiv") and not text.contains(" 0/"), "overlay shows frame rate, script time, draw calls, actors (%s)" % text)
	for screen in screens():
		await set_screen(screen)
		check_layout("perf overlay " + screen)
	await set_screen("desktop")
	GameState.settings["show_fps"] = false
	GameState.save_settings()
