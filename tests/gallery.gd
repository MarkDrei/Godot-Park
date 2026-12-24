extends Node
## Native screenshots of the running game (scripts/gallery.sh): one process stays open and takes
## requests, so a look at another season, hour, camera or shader costs seconds instead of an
## export. Started by the dev option gallery=<request file>.
##
## The request is a JSON file: {"id": "7", "out": "<dir>", "reload": true, "shots": [{"name": "pond",
## "cam": [x, y, z, tx, ty, tz], "time": 10, "season": 1, "progress": 0.3, "weather": 0,
## "quality": "high", "areas": ["coast"], "size": [1280, 720], "ui": false, "frames": 6}],
## "sheet": {"name": "seasons", "cols": 2, "scale": 0.5}, "run": "<script with func run(game)>"}.
## `actor`: the player's view of that
## character standing at `at` [x, z] facing `yaw` (degrees). The answer is "<request file>.done"
## with the id. "quit": true ends the process.

const SHADERS := "res://src/shaders/"

var game: Game
var path := ""
var _last := ""


func run(g: Game, request: String) -> void:
	game = g
	path = request
	game.title_mode = false
	UI.hide_title()
	UI.root.visible = false
	Clock.running = false
	Clock.season_locked = true
	print("GALLERY READY")
	while true:
		var req := _read()
		if req.is_empty():
			# With a fixed frame time nothing holds the loop back: draw nothing and sleep a little.
			RenderingServer.render_loop_enabled = false
			OS.delay_msec(40)
			await get_tree().process_frame
			continue
		RenderingServer.render_loop_enabled = true
		if req.get("quit", false):
			_answer(req)
			get_tree().quit()
			return
		if req.get("reload", false):
			_reload_shaders()
		if req.has("run"):
			await _run_script(str(req["run"]))
		for film: Dictionary in req.get("films", []):
			await load("res://tests/game_film.gd").new().take(game, film, str(req.get("out", "user://")))
		await _take(req)
		if req.has("profile"):
			await _profile()
		_answer(req)


func _read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or str(parsed.get("id", "")) == _last:
		return {}
	_last = str(parsed.get("id", ""))
	return parsed


## Runs func run(game: Game) of a script file read from disk: experiments without a restart.
func _run_script(file: String) -> void:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(file)
	if script.reload() != OK:
		push_error("gallery: %s does not compile" % file)
		return
	await script.new().call("run", game)


func _answer(req: Dictionary) -> void:
	var f := FileAccess.open(path + ".done", FileAccess.WRITE)
	f.store_string(str(req.get("id", "")))


## Shaders are read again from disk: includes first, then every shader (they recompile).
func _reload_shaders() -> void:
	for f in DirAccess.get_files_at(SHADERS):
		if f.ends_with(".gdshaderinc"):
			var inc: ShaderInclude = load(SHADERS + f)
			var code := FileAccess.get_file_as_string(SHADERS + f)
			if inc.code != code:
				inc.code = code
	for f in DirAccess.get_files_at(SHADERS):
		if f.ends_with(".gdshader"):
			var sh: Shader = load(SHADERS + f)
			var code := FileAccess.get_file_as_string(SHADERS + f)
			if sh.code != code:
				sh.code = code


func _take(req: Dictionary) -> void:
	var out: String = req.get("out", "user://")
	DirAccess.make_dir_recursive_absolute(out)
	var images: Array[Image] = []
	for shot: Dictionary in req.get("shots", []):
		var img := await _shot(shot)
		if shot.get("save", true):
			img.save_png(out.path_join(str(shot["name"]) + ".png"))
		images.append(img)
	var sheet: Dictionary = req.get("sheet", {})
	if not sheet.is_empty() and not images.is_empty():
		_sheet(images, int(sheet.get("cols", 2)), float(sheet.get("scale", 0.5))).save_png(out.path_join(str(sheet["name"]) + ".png"))


func _shot(s: Dictionary) -> Image:
	for id: String in s.get("areas", []):
		if not game.world.area(id).is_built():
			await game.world.load_area(id)
	var size: Array = s.get("size", [1280, 720])
	var want := Vector2i(int(size[0]), int(size[1]))
	if get_window().size != want:
		get_window().size = want
	var season := int(s.get("season", Clock.season))
	Clock.day = season * Clock.DAYS_PER_SEASON + int(float(s.get("progress", 0.4)) * Clock.DAYS_PER_SEASON)
	if Clock.season != season:
		Clock.set_season(season)
	Clock.set_time(float(s.get("time", 11.0)))
	Clock.set_weather(int(s.get("weather", 0)), 100000.0)
	var q := str(s.get("quality", "high"))
	if GameState.settings["quality"] != q:
		GameState.settings["quality"] = q
		game.apply_quality()
	game.world.env.settle()
	UI.root.visible = s.get("ui", false)
	if s.has("actor"):
		_place_actor(s)
	elif s.has("cam"):
		var c: Array = s["cam"]
		var pos := Vector3(c[0], c[1], c[2])
		var tgt := Vector3(c[3], c[4], c[5])
		if s.get("ground", false):   # heights above the ground, not above sea level
			pos.y += game.world.map.walk_height(pos.x, pos.z)
			tgt.y += game.world.map.walk_height(tgt.x, tgt.z)
		game.camera.set_override(Transform3D(Basis(), pos).looking_at(tgt, Vector3.UP))
		game.camera._override_blend = 1.0
		if game.camera.target == null:
			game.camera.target = game.world.actors[0]
	game.camera.fov = float(s.get("fov", 62.0))
	for i in int(s.get("frames", 6)):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var t0 := Time.get_ticks_usec()
	for i in 2:
		await RenderingServer.frame_post_draw
	print("GALLERY %s: draw_calls=%d objects=%d primitives=%d frame=%d ms" % [s["name"],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		(Time.get_ticks_usec() - t0) / 2000])
	return get_viewport().get_texture().get_image()


## What each part of the world costs in the current view: hides it, counts what is missing.
func _profile() -> void:
	var count := func() -> Array:
		for i in 3:
			await RenderingServer.frame_post_draw
		return [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
	var all: Array = await count.call()
	print("GALLERY PROFILE: all draw_calls=%d primitives=%d" % all)
	var parts: Array[Node] = []
	for n in game.world.static_root.get_children():
		if n.name == "Park" or n.name in ["Oststadt", "Westpark", "Ritterburg", "Moewenbucht"]:
			parts.append_array(n.get_children())
		else:
			parts.append(n)
	parts.append_array([game.world.actors_root, game.world.env.sun])
	for n: Node in [game.world.city, game.world.fair, game.world.burg, game.world.coast]:
		if n:
			parts.append(n)
	var groups := {}   # name without its number -> nodes
	for n in parts:
		if n is Node3D and (n as Node3D).visible:
			var key := String(n.name).rstrip("0123456789").replace("@", "")
			if not groups.has(key):
				groups[key] = []
			groups[key].append(n)
	var rows := []
	for key: String in groups:
		for n: Node3D in groups[key]:
			n.visible = false
		var c: Array = await count.call()
		for n: Node3D in groups[key]:
			n.visible = true
		if all[0] - c[0] != 0 or all[1] - c[1] != 0:
			rows.append([all[0] - c[0], all[1] - c[1], key, groups[key].size()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows:
		print("GALLERY   %5d draw calls %8d primitives  %s (%d nodes)" % r)


func _place_actor(s: Dictionary) -> void:
	var a := game.world.find_actor(str(s["actor"]))
	if a == null:
		push_error("gallery: no actor " + str(s["actor"]))
		return
	if game.player.actor != a:
		game._start_with(a.actor_id)
	UI.show_hud(s.get("ui", false))
	var at: Array = s["at"]
	a.inside = false
	a.visible = true
	a.teleport(Vector3(at[0], game.world.map.walk_height(at[0], at[1]), at[1]))
	var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
	a.face(a.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 5.0, true)
	game.camera.end_override()
	game.camera._override_blend = 0.0
	game.camera.follow(a, false)
	game.camera.zoom = float(s.get("zoom", 1.0))
	game.camera.yaw = yaw + PI + deg_to_rad(float(s.get("turn", 0.0)))
	if s.has("pitch"):
		game.camera.pitch = float(s["pitch"])
	if s.has("face"):   # looked at from the front: [distance, degrees round them, eye height]
		var f: Array = s["face"]
		var side := Vector3(sin(yaw + deg_to_rad(f[1])), 0, cos(yaw + deg_to_rad(f[1])))
		var eye := a.global_position + Vector3(0, f[2], 0)
		game.camera.set_override(Transform3D(Basis(), eye + side * float(f[0]) + Vector3(0, 0.1, 0)).looking_at(eye, Vector3.UP))
		game.camera._override_blend = 1.0
	if a.brain:
		a.brain.suspend()


func _sheet(images: Array[Image], cols: int, scale: float) -> Image:
	var w := int(images[0].get_width() * scale)
	var h := int(images[0].get_height() * scale)
	var rows := ceili(float(images.size()) / cols)
	var sheet := Image.create(w * cols + 4 * (cols - 1), h * rows + 4 * (rows - 1), false, Image.FORMAT_RGB8)
	for i in images.size():
		var img: Image = images[i].duplicate()
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % cols) * (w + 4), (i / cols) * (h + 4)))
	return sheet
