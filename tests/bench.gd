extends Node
## What a frame costs at fixed spots of the world (scripts/bench.py, doc/performance.md): script time
## of the physics ticks and of the frame, the whole frame, draw calls and triangles. Started by the dev
## option bench=<spot>[,<spot> …] or bench=all: every spot standing and walking. bench=parts:<spot>
## takes the frame apart: the same picture without scripts, HUD, shadows, people, plants, world.
## One line per spot: "BENCH <spot> key=value …".

## Where the player stands (x, z), which way they look (degrees) and what else the spot needs.
const SPOTS := {
	"park": {"at": [-20.0, 6.5], "yaw": 280.0},
	"meadow": {"at": [30.0, -40.0], "yaw": 60.0},
	"pond": {"at": [36.0, 25.0], "yaw": 150.0},
	"playground": {"at": [-38.0, 55.0], "yaw": 0.0},
	"forest": {"at": [-30.0, -150.0], "yaw": 200.0},
	"fair": {"at": [-230.0, 3.0], "yaw": 270.0},
	"burg": {"at": [-265.0, -160.0], "yaw": 180.0},
	"coast": {"at": [0.0, 140.0], "yaw": 0.0},
	"city": {"at": [212.0, -40.0], "yaw": 180.0},
	"market": {"at": [262.0, -40.0], "yaw": 90.0},
	"allee": {"at": [432.0, -40.0], "yaw": 180.0},
}
const FRAMES := 240


## First and last node of a frame's callbacks: the time in between is all script time.
class Edge extends Node:
	var bench: Node
	var last := false

	func _physics_process(_delta: float) -> void:
		var t := Time.get_ticks_usec()
		if last:
			bench.phys_us += t - bench._phys_from
			bench.ticks += 1
			bench.worst_tick = maxi(bench.worst_tick, t - bench._phys_from)
		else:
			bench._phys_from = t

	func _process(_delta: float) -> void:
		var t := Time.get_ticks_usec()
		if last:
			bench.proc_us += t - bench._proc_from
			bench.n += 1
		else:
			bench._proc_from = t


var game: Game
var phys_us := 0
var proc_us := 0
var ticks := 0
var n := 0
var worst_tick := 0
var _phys_from := 0
var _proc_from := 0


func run(g: Game, spec: String, frames := FRAMES) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	for last: bool in [false, true]:
		var e := Edge.new()
		e.bench = self
		e.last = last
		e.process_priority = 1 << 20 if last else -(1 << 20)
		e.process_physics_priority = e.process_priority
		add_child(e)
	if DisplayServer.get_name() == "headless":
		get_tree().root.size = Vector2i(1280, 720)
	if game.player.actor == null:
		game._start_with("jens")
	Engine.time_scale = 1.0
	var parts := spec.begins_with("parts:")
	spec = spec.trim_prefix("parts:")
	var names: Array = SPOTS.keys() if spec == "all" else Array(spec.split(","))
	print("BENCH start platform=%s areas=%s quality=%s" % [OS.get_name(), "split" if game.world.split_areas else "all", game.graphics.level])
	print("BENCH lods=%d" % MeshKit.lods(PropModels.bench(1).surface_get_arrays(0)).size())      # 0: this engine build has no simplifier
	for id: String in names:
		await _go(id)
		if parts:
			await _parts(id)
		else:
			await _spot(id, frames)
	print("BENCH done")
	get_tree().quit()


## The player to a spot, everybody there and busy.
func _go(id: String) -> void:
	var s: Dictionary = SPOTS[id]
	var world := game.world
	var at := Vector2(s["at"][0], s["at"][1])
	var area := ParkLayout.area_at(at)
	if not world.area(area).is_built():
		await world.load_area(area)
	if world.player_area != area or not world.area_awake(area):
		await world.enter_area(area)
	var a := game.player.actor
	a.teleport(Vector3(at.x, 0, at.y))
	var yaw := deg_to_rad(float(s["yaw"]))
	a.face(a.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 5.0, true)
	game.camera.follow(a, false)
	await _frames(150)      # people pick their activities, shaders compile, meshes load


func _spot(id: String, frames: int) -> void:
	for walking: bool in [false, true]:
		if walking:
			Input.action_press("move_forward")
		await _frames(10)
		await _measure("%s_%s" % [id, "walk" if walking else "stand"], frames)
		Input.action_release("move_forward")


## What a frame is made of: the same picture with one thing after the other left out.
func _parts(id: String) -> void:
	var world := game.world
	await _measure(id + "_all", 120)
	get_tree().paused = true              # no scripts from here on
	var steps := {"paused": func() -> void: pass,
		"no_hud": func() -> void: UI.visible = false,
		"no_shadows": func() -> void: world.env.sun.shadow_enabled = false,
		"no_people": func() -> void: world.actors_root.visible = false,
		"no_plants": func() -> void: world.env.grass.visible = false,
		"no_world": func() -> void: world.visible = false}
	for name: String in steps:
		(steps[name] as Callable).call()
		await _frames(8)
		await _measure("%s_%s" % [id, name], 120)
	get_tree().paused = false
	UI.visible = true
	world.env.sun.shadow_enabled = true
	world.actors_root.visible = true
	world.env.grass.visible = true
	world.visible = true


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _measure(label: String, frames: int) -> void:
	phys_us = 0
	proc_us = 0
	ticks = 0
	n = 0
	worst_tick = 0
	var active := Actor.ticks
	if EngineDebugger.is_active() and EngineDebugger.has_profiler("servers"):
		EngineDebugger.send_message("bench:spot", [label])
		EngineDebugger.profiler_enable("servers", true, [4096, false])
	_page("window.__bench && window.__bench.mark()")
	var t0 := Time.get_ticks_usec()
	await _frames(frames)
	var whole := Time.get_ticks_usec() - t0
	var page := _page("window.__bench ? window.__bench.take() : ''")
	if EngineDebugger.is_active() and EngineDebugger.has_profiler("servers"):
		EngineDebugger.profiler_enable("servers", false)
	var per_frame := 1000.0 * maxi(1, n)
	print("BENCH %s tick_ms=%.3f frame_script_ms=%.3f frame_ms=%.3f worst_tick_ms=%.1f ticks=%d frames=%d actors=%.1f draws=%d objects=%d triangles=%d%s" % [
		label, phys_us / (1000.0 * maxi(1, ticks)), proc_us / per_frame, whole / (1000.0 * frames), worst_tick / 1000.0, ticks, n,
		float(Actor.ticks - active) / maxi(1, ticks),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), page])


## In the browser: what tests/web/bench.cjs counts there (the time the page is busy per frame).
func _page(js: String) -> String:
	if not OS.has_feature("web"):
		return ""
	var answer: Variant = JavaScriptBridge.eval(js, true)
	var d: Variant = JSON.parse_string(str(answer)) if answer is String and answer != "" else null
	if not d is Dictionary:
		return ""
	return " busy_ms=%.3f page_frames=%d gl_draws=%.1f longest_ms=%.1f" % [d["busy"], d["frames"], d["gldraws"], d["long"]]
