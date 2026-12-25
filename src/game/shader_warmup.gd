class_name ShaderWarmup
extends RefCounted
## Compiles shaders behind the loading screen: a browser or phone compiles a shader when it is first
## drawn, which would make the game stutter at the first rain, window or lamp. Each material is
## drawn as a speck in front of the camera, once lit by the sun and once by a lamp, a few per frame
## so the loading bar keeps moving. The camera sees nothing but the specks (and the sun) meanwhile
## (LAYER), so a slow device is not held up by the whole world. At last one real picture is drawn:
## what stands in view at the start (people, grass, shadows) compiles there, not on the title screen.

## MeshKit surfaces the park needs at some time or other, and those that come with an area.
const PARK := ["solid", "plant", "wildflower", "ground", "glow", "water", "facade", "roof", "rock", "flame", "paved", "character", "unshaded", "boards",
	"chips", "puff", "ripple", "trail"]
const AREAS := {"city": ["car"], "fair": ["bulbs", "haunted"], "burg": ["crowd"], "coast": ["surf", "sea"]}
const PER_FRAME := 3
const LAYER := 1 << 18


static func run(game: Game, surfaces: Array) -> void:
	if DisplayServer.get_name() == "headless" or surfaces.is_empty() or game == null or game.camera == null:
		return
	var t0 := Time.get_ticks_msec()
	var view := game.get_viewport()
	var off := view.disable_3d
	var seen := game.camera.cull_mask
	view.disable_3d = false
	game.camera.cull_mask = LAYER
	var lights: Array[Light3D] = [game.world.env.sun, game.world.env.moon]
	for l in lights:
		l.layers |= LAYER         # else it is dark for the specks, and their versions in the sun are missing
	var root := Node3D.new()
	game.camera.add_child(root)
	root.position = Vector3(0, 0, -1.5)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 0.6
	lamp.light_energy = 0.2
	lamp.position = Vector3(0, 0, 0.3)
	root.add_child(lamp)
	var todo := surfaces.duplicate()
	while not todo.is_empty():
		for k in mini(PER_FRAME, todo.size()):
			var id: String = todo.pop_front()
			var kit := MeshKit.new()
			kit.use(id)
			kit.quad_uv(Vector3(-0.004, -0.004, 0), Vector3(0.004, -0.004, 0), Vector3(0.004, 0.004, 0), Vector3(-0.004, 0.004, 0), Color(0.5, 0.5, 0.5, 0.5),
				Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
			for lit: bool in [false, true]:   # beyond the lamp's reach, and within it
				var mi := MeshInstance3D.new()
				mi.mesh = kit.commit()
				mi.layers = LAYER
				mi.position = Vector3(root.get_child_count() * 0.012 - 0.2, 0.05, 0.0 if lit else -1.2)
				root.add_child(mi)
		UI.loading_progress(0.95 + 0.05 * (1.0 - float(todo.size()) / surfaces.size()), "Putze die Brille …")
		await RenderingServer.frame_post_draw
	if surfaces == PARK:
		var drift := game.world.env.drift
		for id: String in ["rain", "splash"]:   # one shader for all of them, blended and not
			drift.set_amount(id, 0.02)
			(drift.get_node(id) as VisualInstance3D).layers |= LAYER
		var halo := LampHalos.new()   # black by day, but drawn
		halo.layers = LAYER
		root.add_child(halo)
		halo.rebuild([root.global_position] as Array[Vector3], [] as Array[Vector3])
		await RenderingServer.frame_post_draw
	root.queue_free()
	for l in lights:
		l.layers &= ~LAYER
	game.camera.cull_mask = seen
	await RenderingServer.frame_post_draw
	view.disable_3d = off
	print("BANKFREI shaders in %d ms" % (Time.get_ticks_msec() - t0))
