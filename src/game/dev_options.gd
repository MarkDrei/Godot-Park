class_name DevOptions
extends RefCounted
## Startup options for testing and screenshots. Read from the command line
## (after "--") or, on the web, from the URL query (?time=14&season=1&cam=...).
##   time=H  season=0..3  weather=0..5  control=<actor id>  cam=x,y,z,tx,ty,tz
##   quality=low|medium|high  autotest=1 (prints a status line, used by tests)
##   seed=N (reproducible randomness)  save=<name> (own, fresh save file for test runs)
##   scenario=<file>[:<test>] (runs tests/scenarios/<file>.gd, see doc/test-scenarios.md)
##   items=id:n,id:n (puts items into the controlled character's bag)  ui=bag|chest|workbench|campfire|map|map_whole
##   at=x,z (puts the controlled character there, e.g. at=-30,-150 in the Nordwald, at=240,-40 in town)
##   city=1 (loads the Oststadt at the start; at= east of the park does it too)  drive=<car kind> (in a car)
##   areas=split|all (setting "Bereiche"; scenario runs default to all, see AreaGates)
##   fair=1 (loads the Westpark at the start; at= west of the park does it too)
##   burg=1 (loads the Ritterburg at the start; at= in it does it too)
##   coast=1 (loads the Möwenbucht at the start; at= in it does it too)
##   bake_map=<png path> (builds every area, saves the whole map image there and quits; scripts/bake_map.sh)
##   gallery=<request file> (native screenshots on request, tests/gallery.gd, scripts/gallery.sh)
##   bench=<spot>,<spot>|all (measures what a frame costs there and quits: tests/bench.gd, scripts/bench.py)

var time := -1.0
var season := -1
var weather := -1
var control := ""
var cam := PackedFloat32Array()
var quality := ""
var autotest := false
var freeze_time := false
var minigame := ""
var ui := ""
var lineup := ""
var stats := false
var speed := 1.0
var sit := false
var press := ""
var touch := false
var rng_seed := -1
var save := ""
var scenario := ""
var at := PackedFloat32Array()
var items := ""
var city := false
var drive := ""
var areas := ""
var fair := false
var burg := false
var coast := false
var bake_map := ""
var gallery := ""
var bench := ""
var lineup_zoom := 1.0
var lineup_y := -1.0


static func parse() -> DevOptions:
	var d := DevOptions.new()
	var pairs := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var kv := arg.substr(2).split("=", true, 1)
			pairs[kv[0]] = kv[1]
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q is String and q.length() > 1:
			for part in (q as String).substr(1).split("&"):
				var kv := part.split("=", true, 1)
				if kv.size() == 2:
					pairs[kv[0]] = kv[1].uri_decode()
	d.time = float(pairs.get("time", "-1"))
	d.season = int(pairs.get("season", "-1"))
	d.weather = int(pairs.get("weather", "-1"))
	d.control = pairs.get("control", "")
	d.quality = pairs.get("quality", "")
	d.areas = pairs.get("areas", "")
	d.autotest = pairs.get("autotest", "0") == "1"
	d.freeze_time = pairs.get("freeze", "0") == "1"
	d.minigame = pairs.get("minigame", "")
	d.ui = pairs.get("ui", "")
	d.lineup = pairs.get("lineup", "")
	d.stats = pairs.get("stats", "0") == "1"
	d.speed = float(pairs.get("speed", "1"))
	d.sit = pairs.get("sit", "0") == "1"
	d.press = pairs.get("press", "")
	d.touch = pairs.get("touch", "0") == "1"
	d.rng_seed = int(pairs.get("seed", "-1"))
	d.scenario = pairs.get("scenario", "")
	Navigator.counted = d.scenario != ""   # the same seed plays the same, whatever the machine's load
	d.items = pairs.get("items", "")
	d.city = pairs.get("city", "0") == "1"
	d.drive = pairs.get("drive", "")
	d.fair = pairs.get("fair", "0") == "1"
	d.burg = pairs.get("burg", "0") == "1"
	d.coast = pairs.get("coast", "0") == "1"
	d.bake_map = pairs.get("bake_map", "")
	d.gallery = pairs.get("gallery", "")
	d.bench = pairs.get("bench", "")
	d.lineup_zoom = float(pairs.get("lineup_zoom", "1"))
	d.lineup_y = float(pairs.get("lineup_y", "-1"))
	if pairs.has("at"):
		d.at = PackedFloat32Array(Array(pairs["at"].split(",")).map(func(v: String) -> float: return v.to_float()))
	d.save = pairs.get("save", "scenario_" + d.scenario.replace(":", "_") if d.scenario != "" else "")
	if pairs.has("cam"):
		for v in (pairs["cam"] as String).split(","):
			d.cam.append(float(v))
	return d


## Before anything is loaded: separate save and settings files for test runs (deleted, so every
## run starts fresh with the default settings).
func apply_save() -> void:
	if save != "":
		GameState.save_path = "user://save_%s.json" % save
		GameState.delete_save()
		GameState.settings_path = "user://settings_%s.cfg" % save
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.settings_path))
		GameState.settings = GameState.DEFAULT_SETTINGS.duplicate()


## Fixed seeds for the global RNG and the RNGs created before the options were read.
func apply_seed(world: World) -> void:
	if rng_seed < 0:
		return
	seed(rng_seed)
	Clock._rng.seed = rng_seed + 1
	world.rng.seed = rng_seed + 2


func apply_world(game: Game) -> void:
	if season >= 0:
		Clock.season_locked = true
		Clock.day = season * Clock.DAYS_PER_SEASON + 1
		Clock.set_season(season)
	if time >= 0.0:
		Clock.set_time(time)
	if weather >= 0:
		Clock.set_weather(weather, 100000.0)
	if freeze_time:
		Clock.running = false
	if quality != "":
		GameState.settings["quality"] = quality
	if areas != "":
		GameState.settings["areas"] = areas
	elif scenario != "":
		GameState.settings["areas"] = "split"   # as on the phone; tests ask for "all" themselves
	game.world.split_areas = game.split_areas()


func after_start(game: Game) -> void:
	if bake_map != "":
		await game.world.load_area("city")
		await game.world.load_area("fair")
		await game.world.load_area("burg")
		await game.world.load_area("coast")
		MapImage.draw_live(game.world)
		var err := MapImage.save_png(bake_map)
		print("BAKE MAP %s: %s" % [bake_map, error_string(err)])
		game.get_tree().quit(0 if err == OK else 1)
		return
	if city or drive != "" or (at.size() == 2 and at[0] > ParkLayout.CITY_EDGE):
		await game.world.load_area("city")
	var at_area := ParkLayout.area_at(Vector2(at[0], at[1])) if at.size() == 2 else ""
	if fair or at_area == "fair":
		await game.world.load_area("fair")
	if burg or at_area == "burg":
		await game.world.load_area("burg")
	if coast or at_area == "coast":
		await game.world.load_area("coast")
	if cam.size() == 6:
		var pos := Vector3(cam[0], cam[1], cam[2])
		var tgt := Vector3(cam[3], cam[4], cam[5])
		game.title_mode = false
		UI.hide_title()
		game.camera.set_override(Transform3D(Basis(), pos).looking_at(tgt, Vector3.UP))
		game.camera._override_blend = 1.0
		if game.camera.target == null:
			game.camera.target = game.world.actors[0]
	if at.size() == 2 and game.player.actor:
		var a: Actor = game.player.actor
		a.teleport(Vector3(at[0], game.world.map.walk_height(at[0], at[1]), at[1]))
		game.camera.follow(a, false)
	if drive != "" and game.player.actor:
		# In a car of that kind on the nearest street lane (or where at= put the player).
		var a: Actor = game.player.actor
		var p := a.ground_pos() if at.size() == 2 else Vector2(210.0 - CityLayout.LANE_OFFSET, -40.0)
		var c: Car = game.world.city.spawn_car(drive, Color("c0392b"), p, 0.0)
		game.player.enter_car(c)
	if touch:
		Controls.set_touch_mode(true)      # before a game starts: its hint names the finger or the mouse
	if minigame != "" and Gameplay.minigames.has(minigame):
		var m: Minigame = Gameplay.minigames[minigame]
		var h := m.host()
		if h:
			h.inside = false
			h.visible = true
		await game.get_tree().create_timer(1.0).timeout
		if game.world.burg and game.world.burg.show_t >= 0.0:
			game.world.burg.end_show()       # on the hour the knights ride
		m.start(game.player.actor)
	if sit and game.player.actor:
		# Tired player on the nearest bench (shows fatigue recovering in the HUD).
		var a: Actor = game.player.actor
		a.needs.fatigue = 90.0
		var seat := game.world.find_free_seat(a.global_position, a, 200.0) as Seat
		if seat:
			a.teleport(seat.approach_point())
			a.sit_on(seat)
	if press != "":
		_press_loop(game, press)
	if lineup != "":
		_lineup(game, lineup.replace(" ", ",").replace("+", ",").split(","))
	if items != "" and game.player.actor:
		for part in items.split(","):
			var kv := part.split(":")
			game.player.actor.add_item(kv[0], int(kv[1]) if kv.size() > 1 else 1)
	if ui in ["map", "map_whole"]:
		UI.open_map()
		if ui == "map_whole":
			UI.map_screen.show_view(MapImage.WORLD_VIEW)
	elif ui in ["bag", "chest"]:
		UI.open_bag(ui == "chest")
	elif ui in ["workbench", "campfire"]:
		UI.open_craft(ui)
	elif ui == "tasks":
		UI.open_tasks()
	if speed != 1.0:
		Engine.time_scale = speed
	if scenario != "" and ResourceLoader.exists("res://tests/scenario.gd"):
		var runner: Node = load("res://tests/scenario.gd").new()
		game.add_child(runner)
		runner.call("run_file", game, scenario)
	if gallery != "" and ResourceLoader.exists("res://tests/gallery.gd"):
		var g: Node = load("res://tests/gallery.gd").new()
		game.add_child(g)
		g.call("run", game, gallery)
	if bench != "" and ResourceLoader.exists("res://tests/bench.gd"):
		var b: Node = load("res://tests/bench.gd").new()
		game.add_child(b)
		b.call("run", game, bench)
	if stats:
		_stats_loop(game)
		_invariants_loop(game)
	if autotest:
		await game.get_tree().create_timer(3.0).timeout
		print("AUTOTEST READY actors=%d fps=%d draw_calls=%d objects=%d primitives=%d" % [game.world.actors.size(),
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


## press=<action>@<seconds>[@<repeat seconds>]: simulated input for screenshots,
## e.g. press=interact@6@2 keeps throwing in boule.
func _press_loop(game: Game, spec: String) -> void:
	var parts := spec.split("@")
	await game.get_tree().create_timer(float(parts[1]) if parts.size() > 1 else 3.0).timeout
	while true:
		for down: bool in [true, false]:
			var ev := InputEventAction.new()
			ev.action = parts[0]
			ev.pressed = down
			Input.parse_input_event(ev)
			await game.get_tree().process_frame
		if parts.size() < 3:
			return
		await game.get_tree().create_timer(float(parts[2])).timeout


## Lines up the given actors on the food court for close-up screenshots.
func _lineup(game: Game, ids: PackedStringArray) -> void:
	var world: World = game.world
	var base := Vector3(6, 0, 47)
	var spacing := 1.1
	var i := 0
	for id in ids:
		var a := world.find_actor(id)
		if a == null:
			continue
		a.brain = null
		a.inside = false
		a.visible = true
		a.leash_dogs.clear()
		a.leash_owner = null
		var x := (i - (ids.size() - 1) * 0.5) * spacing
		a.teleport(base + Vector3(x, 0, 0))
		a.face(base + Vector3(x, 0, 5), true)
		a.anim = "idle"
		i += 1
	var y := world.map.walk_height(base.x, base.z)
	game.title_mode = false
	UI.hide_title()
	var width := ids.size() * spacing
	var look_y := lerpf(0.8, 1.45, clampf(lineup_zoom - 1.0, 0.0, 1.0)) if lineup_y < 0.0 else lineup_y
	var cam_y := y + 1.3 + (look_y - 0.8) * 0.5 if lineup_y < 0.0 else y + look_y + 0.08   # lineup_y: at eye level
	game.camera.set_override(Transform3D(Basis(), base + Vector3(0, cam_y, maxf(3.0, width * 0.85) / lineup_zoom)).looking_at(base + Vector3(0, y + look_y, 0), Vector3.UP))
	game.camera._override_blend = 1.0
	if game.camera.target == null:
		game.camera.target = world.actors[0]


## Prints what everybody is doing every few game hours (used by the long simulation test).
func _stats_loop(game: Game) -> void:
	var world: World = game.world
	var stuck := {"n": 0}
	var who := {}
	for a in world.actors:
		var actor := a
		a.path_failed.connect(func() -> void:
			stuck["n"] += 1
			var key := actor.actor_id
			if actor.brain is HumanBrain and (actor.brain as HumanBrain).current:
				key += "/" + (actor.brain as HumanBrain).current.kind
			elif actor.brain is AnimalBrain:
				key += "/" + (actor.brain as AnimalBrain).state
			who[key] = who.get(key, 0) + 1)
	var last_hour := -1
	while true:
		await game.get_tree().create_timer(5.0).timeout
		var h := int(Clock.hour())
		if h == last_hour or h % 3 != 0:
			continue
		last_hour = h
		var kinds := {}
		var in_park := 0
		var sad := 0
		var hungry := 0
		var hungry_ids := []
		for a in world.actors:
			if a.inside:
				continue
			in_park += 1
			if a.needs.is_sad():
				sad += 1
			if a.needs.hunger > 85.0:
				hungry += 1
				hungry_ids.append(a.actor_id)
			var k := "?"
			if a.brain is HumanBrain:
				var b := a.brain as HumanBrain
				k = b.current.kind if b.current else "think"
			elif a.brain is AnimalBrain:
				k = a.species + ":" + (a.brain as AnimalBrain).state
			kinds[k] = kinds.get(k, 0) + 1
		var top := kinds.keys()
		top.sort_custom(func(x, y) -> bool: return kinds[x] > kinds[y])
		var parts := []
		for k in top.slice(0, 14):
			parts.append("%s=%d" % [k, kinds[k]])
		var worst := who.keys()
		worst.sort_custom(func(x, y) -> bool: return who[x] > who[y])
		var wl := []
		for k in worst.slice(0, 8):
			wl.append("%s=%d" % [k, who[k]])
		print("TEST STUCK " + ", ".join(wl))
		if not hungry_ids.is_empty():
			print("TEST STARVING " + ", ".join(hungry_ids))
		print("TEST STATS day %d %s in_park=%d sad=%d starving=%d stuck_total=%d | %s" % [Clock.day, Clock.time_string(),
			in_park, sad, hungry, stuck["n"], ", ".join(parts)])


## Game hours a vendor's stand may stay closed during the working hours (a break, the way
## back from the snack machine) before the simulation reports it.
const VENDOR_AWAY_HOURS := 0.75


## Rules that must hold at any time; checked during the simulation (stats=1).
## Prints "TEST INVARIANT <rule>: <details>" once per rule and actor; test.sh fails on it.
func _invariants_loop(game: Game) -> void:
	var world: World = game.world
	var seen := {}
	var closed_since := {}   # shop id -> game hour (day * 24 + hour) its stand closed in working hours
	var report := func(rule: String, who: String, details: String) -> void:
		if not seen.has(rule + who):
			seen[rule + who] = true
			print("TEST INVARIANT %s: %s %s (day %d %s)" % [rule, who, details, Clock.day, Clock.time_string()])
	while true:
		await game.get_tree().create_timer(2.0).timeout
		if GameState.money < 0:
			report.call("money_negative", "", str(GameState.money))
		var occupants := {}
		if world.city:
			for c: Car in world.city.cars:
				if not c.is_parked() and not world.map.is_drivable(c.pos2()):
					report.call("car_off_road", c.name, "(%.1f, %.1f)" % [c.pos2().x, c.pos2().y])
		for a in world.actors:
			var p := a.global_position
			if not p.is_finite():
				report.call("position_nan", a.actor_id, str(p))
				continue
			var n := a.needs
			for v: float in [n.hunger, n.fatigue, n.joy]:
				if v < 0.0 or v > 100.0 or is_nan(v):
					report.call("need_out_of_range", a.actor_id, "%.1f/%.1f/%.1f" % [n.hunger, n.fatigue, n.joy])
			if a.inside:
				continue
			if not ParkMap.in_world(Vector2(p.x, p.z), -20.0):
				report.call("outside_park", a.actor_id, "(%.0f, %.0f)" % [p.x, p.z])
			# Arriving and leaving visitors stand at the gates for a moment, the Nordwald's people at
			# the forest entrances (outside the Nordwald, e.g. the east forest gate), the coast's at
			# the ends of its promenade and its harbour.
			var outside: Array[Vector3] = world.gate_outside.duplicate()
			for e: Array in world.forest_entrances + world.coast_entrances:
				outside.append(e[0])
			var at_gate := outside.any(func(g: Vector3) -> bool: return Vector2(g.x - p.x, g.z - p.z).length() < 8.0)
			if not World.allowed(a, p) and not at_gate:
				report.call("visitor_in_forest", a.actor_id, "(%.0f, %.0f) %s" % [p.x, p.z, a.brain.doing() if a.brain else ""])
			if a.is_human() and world.map.is_water(Vector2(p.x, p.z)) and p.y < ParkLayout.WATER_Y + 0.05:
				report.call("human_in_water", a.actor_id, "(%.1f, %.1f)" % [p.x, p.z])
			if world.city and a.vehicle == null:
				var c := world.city.car_at(Vector2(p.x, p.z), -0.05)
				if c and not c.is_parked():
					report.call("car_on_person", a.actor_id, "%s at (%.1f, %.1f)" % [c.kind, p.x, p.z])
			if a.seat:
				if a.seat.occupant != a:
					report.call("seat_mismatch", a.actor_id, "seat %s" % a.seat.owner_id)
				if occupants.has(a.seat):
					report.call("seat_shared", a.actor_id, "with %s" % occupants[a.seat])
				occupants[a.seat] = a.actor_id
			if a.leash_owner and not a.leash_owner.leash_dogs.has(a):
				report.call("leash_mismatch", a.actor_id, "not in %s's leash list" % a.leash_owner.actor_id)
			for d in a.leash_dogs:
				if d.leash_owner != a:
					report.call("leash_mismatch", d.actor_id, "in %s's leash list, held by %s" % [a.actor_id,
						d.leash_owner.actor_id if d.leash_owner else "nobody"])
		var now := Clock.day * 24.0 + Clock.hour()
		for id: String in world.shops:
			var shop: Shop = world.shops[id]
			var v := shop.vendor()
			if v == null or v.controlled:
				continue
			var hours: Array = v.def.get("work", {}).get("hours", [])
			if hours.is_empty() or Clock.hour() < hours[0] or Clock.hour() >= hours[1] or shop.is_open():
				closed_since.erase(id)
				continue
			var since: float = closed_since.get(id, now)
			closed_since[id] = since
			if now - since > VENDOR_AWAY_HOURS:
				report.call("vendor_away", v.actor_id, "%s closed since %.2f h (%s, %.0f m from the stand)" % [id, fmod(since, 24.0),
					v.brain.doing() if v.brain else "no brain", v.distance_to(shop.vendor_pos())])
