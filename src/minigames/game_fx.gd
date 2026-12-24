class_name GameFx
extends RefCounted
## What the world answers when something happens in a minigame: splinters, sand, water, confetti …
## (burst), a ring that spreads out (ripple), a flash of light (glint), a ring that marks a place (spot), the track
## of something that flies (Trail). Everything but `spot` goes by itself. Words and numbers that pop up where it
## happened are drawn by the HUD (GameHud.pop).

## kind -> [pieces, size of a piece, speed (m/s), spread (degrees), gravity, seconds, colours, surface]
const KINDS := {
	"wood": [16, Vector3(0.035, 0.02, 0.16), 3.6, 60.0, 9.8, 0.9, ["d9a866", "b98a57", "8a5a34"], "chips"],
	"splinters": [34, Vector3(0.05, 0.03, 0.34), 6.0, 75.0, 9.8, 1.3, ["f1e6cc", "d9a866", "b8322a"], "chips"],
	"straw": [20, Vector3(0.012, 0.012, 0.13), 2.4, 55.0, 7.0, 0.9, ["e8cf7a", "d6b866", "c9a550"], "chips"],
	"sand": [26, Vector3(0.03, 0.03, 0.03), 2.6, 60.0, 9.8, 0.7, ["e2c994", "d9bf80", "c9ab6a"], "chips"],
	"earth": [18, Vector3(0.04, 0.03, 0.04), 2.8, 55.0, 9.8, 0.8, ["6b4a2a", "8a6440", "4f8a3a"], "chips"],
	"stone": [14, Vector3(0.05, 0.04, 0.05), 2.4, 60.0, 9.8, 0.8, ["a8a196", "8a857a", "6a665c"], "chips"],
	"water": [22, Vector3(0.035, 0.035, 0.035), 3.0, 38.0, 9.8, 0.7, ["cfeaf2", "9fd0e0", "ffffff"], "confetti"],
	"spark": [18, Vector3(0.02, 0.02, 0.09), 4.2, 80.0, 6.0, 0.45, ["fff2b0", "ffc24a", "ff8a2a"], "confetti"],
	"star": [10, Vector3(0.07, 0.012, 0.07), 2.4, 70.0, 3.0, 0.7, ["ffe14a", "fff2b0"], "confetti"],
	"rubber": [14, Vector3(0.05, 0.006, 0.09), 3.2, 180.0, 5.0, 0.9, ["ffffff"], "chips"],
	"confetti": [46, Vector3(0.05, 0.004, 0.035), 4.6, 42.0, 3.4, 2.2, ["e8442e", "f2c230", "2e86de", "27ae60", "f28db2", "f4f1ea"], "confetti"],
	"feather": [7, Vector3(0.03, 0.006, 0.12), 1.4, 90.0, 0.9, 1.6, ["ffffff", "e8e8ec"], "chips"],
	"leaf": [12, Vector3(0.07, 0.005, 0.05), 1.8, 90.0, 1.6, 1.4, ["5a9a3a", "86b84a", "c9a63a"], "chips"],
	"crumbs": [12, Vector3(0.025, 0.02, 0.025), 1.8, 60.0, 9.8, 0.7, ["d9a35c", "e8c48a"], "chips"],
	"dust": [9, Vector3(0.6, 0.6, 0.6), 0.9, 70.0, -0.3, 0.9, ["d8c8a4"], "puff"],
	"foam": [16, Vector3(0.5, 0.5, 0.5), 0.8, 70.0, 0.5, 1.4, ["ffffff"], "puff"],
	"spray": [12, Vector3(0.5, 0.5, 0.5), 1.4, 45.0, 1.2, 0.8, ["e8f4f8"], "puff"],
	"smoke": [10, Vector3(0.8, 0.8, 0.8), 0.7, 40.0, -0.7, 1.6, ["b8b8b8"], "puff"],
}

static var _meshes := {}


## Throws `kind` about from `at`, mostly towards `dir`. `amount` scales pieces and speed; a colour
## replaces the kind's own (the scraps of a red balloon); `size` makes the pieces and their flight smaller, for a game
## on a table.
static func burst(parent: Node, kind: String, at: Vector3, dir := Vector3.UP, amount := 1.0, colour := Color(0, 0, 0, 0), size := 1.0) -> void:
	if not is_instance_valid(parent) or DisplayServer.get_name() == "headless":
		return
	var k: Array = KINDS[kind]
	var soft: bool = k[7] == "puff"
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = maxi(3, int(k[0] * clampf(amount, 0.4, 2.0)))
	p.lifetime = k[5]
	p.lifetime_randomness = 0.35
	p.mesh = _piece(kind, k[1], k[7])
	p.direction = dir.normalized()
	p.spread = k[3]
	p.initial_velocity_min = float(k[2]) * 0.35 * sqrt(amount * size)
	p.initial_velocity_max = float(k[2]) * sqrt(amount * size)
	p.gravity = Vector3(0, -float(k[4]), 0)
	p.damping_min = 1.2 if soft else 0.3
	p.damping_max = 2.0 if soft else 0.8
	if soft:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.14 * amount
	p.scale_amount_min = 0.6 * size
	p.scale_amount_max = 1.25 * size
	var cols := []
	for c: String in k[6]:
		cols.append(Color(c))
	if colour.a > 0.0:
		cols = [colour, colour.darkened(0.15), colour.lightened(0.15)]
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offs := PackedFloat32Array()
	var list := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / cols.size())
		var lin: Color = (cols[i] as Color).srgb_to_linear()   # MeshKit's surfaces take linear colours
		lin.a = 0.75 if soft else 1.0
		list.append(lin)
	g.offsets = offs
	g.colors = list
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	_free_after(p, float(k[5]) + 0.4)


static func _piece(kind: String, size: Vector3, surface: String) -> Mesh:
	if not _meshes.has(kind):
		var kit := MeshKit.new()
		kit.use(surface)
		if surface == "puff":
			kit.quad_uv(Vector3(-0.5, -0.5, 0) * size, Vector3(0.5, -0.5, 0) * size, Vector3(0.5, 0.5, 0) * size, Vector3(-0.5, 0.5, 0) * size,
				Color.WHITE, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		else:
			kit.box(Vector3.ZERO, size, Color.WHITE)
		_meshes[kind] = kit.commit()
	return _meshes[kind]


## A ring that spreads from `at` to `radius` metres in `secs`, lying flat or facing `normal`.
static func ripple(parent: Node, at: Vector3, radius: float, colour := Color(1, 1, 1, 0.8), secs := 0.7, normal := Vector3.UP, width := 0.16) -> void:
	if not is_instance_valid(parent) or DisplayServer.get_name() == "headless":
		return
	var mi := _disc(radius, colour, normal, width)
	parent.add_child(mi)
	mi.global_position = at
	var m := mi.material_override as ShaderMaterial
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("life", k), 0.0, 1.0, secs)
	tw.tween_callback(mi.queue_free)


## The sun flashes on something small (glass, metal): four points of light, as large as they have to be to be seen
## from where the camera is.
static func glint(parent: Node, at: Vector3, secs := 0.55, colour := Color(1, 0.98, 0.86)) -> void:
	if not is_instance_valid(parent) or DisplayServer.get_name() == "headless":
		return
	var cam := parent.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		return
	var to := cam.global_position - at
	var mi := _disc(clampf(to.length() * 0.09, 0.7, 4.0), colour, to, 0.1)
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("star", 1.0)
	parent.add_child(mi)
	mi.global_position = at + to.normalized() * 0.15
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("life", k), 0.0, 1.0, secs)
	tw.tween_callback(mi.queue_free)


## A still ring on the ground (where something will land, where to stand); the caller moves it.
static func spot(parent: Node, radius: float, colour := Color(1, 1, 1, 0.9), width := 0.14, fill := 0.0) -> MeshInstance3D:
	var mi := _disc(radius, colour, Vector3.UP, width)
	(mi.material_override as ShaderMaterial).set_shader_parameter("life", -1.0)
	(mi.material_override as ShaderMaterial).set_shader_parameter("fill", fill)
	parent.add_child(mi)
	return mi


static func _disc(radius: float, colour: Color, normal: Vector3, width: float) -> MeshInstance3D:
	if not _meshes.has("disc"):
		var kit := MeshKit.new()
		kit.use("ripple")
		kit.quad_uv(Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1), Color.WHITE,
			Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		_meshes["disc"] = kit.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes["disc"]
	var m := (Materials.get_material("ripple") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("width", width)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := normal.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up)).scaled(Vector3.ONE * radius)
	return mi


static func _free_after(n: Node, secs: float) -> void:
	var ref: WeakRef = weakref(n)
	n.get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		var node: Node = ref.get_ref()
		if node:
			node.queue_free())


## A shadow-soft disc under something in the air, on the ground right below it: tells how high it is.
static func shadow(parent: Node, radius: float) -> MeshInstance3D:
	return spot(parent, radius, Color(0.05, 0.05, 0.08, 0.45), 1.0)


## The track of a node through the air for the last `secs`: a ribbon that turns to the camera. Add it anywhere;
## it goes with the node (or call `stop()`: it fades out where it is).
class Trail extends MeshInstance3D:
	var node: Node3D
	var secs := 0.3
	var width := 0.05
	var colour := Color(1, 1, 1, 0.7)
	var _pts: Array = []          # [position, age]
	var _im := ImmediateMesh.new()

	func _init(n: Node3D = null, col := Color(1, 1, 1, 0.7), w := 0.05, t := 0.3) -> void:
		node = n
		colour = col
		width = w
		secs = t
		mesh = _im
		top_level = true
		material_override = Materials.get_material("trail")
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func stop() -> void:
		node = null

	func _process(delta: float) -> void:
		for p: Array in _pts:
			p[1] += delta
		while not _pts.is_empty() and _pts[0][1] > secs:
			_pts.pop_front()
		if is_instance_valid(node) and node.is_inside_tree() and node.visible:
			_pts.append([node.global_position, 0.0])
		elif _pts.is_empty():
			queue_free()
			return
		global_transform = Transform3D.IDENTITY
		_im.clear_surfaces()
		if _pts.size() < 2:
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var eye := cam.global_position
		var lin := colour.srgb_to_linear()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _pts.size():
			var a: Vector3 = _pts[maxi(i - 1, 0)][0]
			var b: Vector3 = _pts[mini(i + 1, _pts.size() - 1)][0]
			var p: Vector3 = _pts[i][0]
			var side := (b - a).cross(eye - p).normalized() * width * 0.5
			var c := lin
			c.a = colour.a * (1.0 - float(_pts[i][1]) / secs)
			for s: float in [1.0, -1.0]:
				_im.surface_set_color(c)
				_im.surface_set_uv(Vector2(0, 0.5 + 0.5 * s))
				_im.surface_add_vertex(p + side * s)
		_im.surface_end()
