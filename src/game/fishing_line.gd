class_name FishingLine
extends Node3D
## The line from an angler's rod to a red and white float on the water (Gathering; Gesche in CoastFishingContest).
## The float drifts and twitches now and then; when a fish bites it goes under. What is caught flies out of the water to
## the angler.

const FAR := [1.0, 1.2, 0.84, 1.4, 0.68, 0.5]     # how far out, the first place that is water
const TIP := Vector3(0, -1.9, 0)                 # of the rod in the hand (PropModels.item "rod")

var angler: Actor
var biting := false
var float_at := Vector3.ZERO      # where the float lies
var size := 1.0
var _under := 0.0                 # 0 afloat … 1 pulled under
var _twitch := 0.0
var _next := 1.4
var _t := 0.0
var _float: Node3D
var _line: MeshInstance3D
var _im := ImmediateMesh.new()
var _thrown := 0.0                # the float's way out


## Casts the line from `a` towards the place `at`.
static func cast(a: Actor, at: Vector3, world: World) -> FishingLine:
	var l := FishingLine.new()
	l.angler = a
	var p := a.global_position
	var dir := Vector3(at.x - p.x, 0, at.z - p.z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(sin(a.yaw), 0, cos(a.yaw))
	# From a pier farther out: closer the float would be hidden below its edge.
	var far := 5.0 + 2.4 * maxf(p.y - ParkLayout.WATER_Y - 0.6, 0.0)
	var goal := p + dir * far
	for k: float in FAR:
		var q := p + dir * far * k
		if world.map.is_water(Vector2(q.x, q.z)):
			goal = q
			break
	l.float_at = Vector3(goal.x, ParkLayout.WATER_Y + 0.02, goal.z)
	l.size = 1.0 + 0.07 * (far - 5.0)
	world.add_child(l)
	return l


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_float = Node3D.new()
	add_child(_float)
	var mi := MeshInstance3D.new()
	mi.mesh = _float_mesh()
	mi.scale = Vector3.ONE * size
	_float.add_child(mi)
	_line = MeshInstance3D.new()
	_line.mesh = _im
	_line.material_override = Materials.get_material("trail")
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	Sound.play("whoosh", angler.global_position if angler else null, -8.0, 1.2)
	_float.global_position = _tip()


func _tip() -> Vector3:
	if angler and angler.rig and angler.rig._held and angler.rig.item_id == "rod":
		return angler.rig._held.global_transform * TIP
	return (angler.global_position if angler else float_at) + Vector3(0, 1.8, 0)


## The fish has the hook: the float goes under.
func bite() -> void:
	biting = true
	Sound.play("plop", null, 0.0)
	GameFx.ripple(self, float_at, 1.5, Color(1, 1, 1, 0.9), 1.1)
	GameFx.burst(self, "water", float_at, Vector3.UP, 1.3)


func _process(delta: float) -> void:
	if not is_instance_valid(angler):
		queue_free()
		return
	_t += delta
	_thrown = minf(_thrown + delta / 0.6, 1.0)
	if _thrown < 1.0:
		_float.global_position = _tip().lerp(float_at, _thrown) + Vector3(0, 1.6 * 4.0 * _thrown * (1.0 - _thrown), 0)
		if _thrown + delta / 0.6 >= 1.0:
			Sound.play("plop", null, -10.0, 1.3)
			GameFx.ripple(self, float_at, 1.0, Color(1, 1, 1, 0.7), 1.0)
	else:
		# Now and then something only nibbles.
		_next -= delta
		if _next <= 0.0 and not biting:
			_next = randf_range(1.1, 2.6)
			_twitch = 1.0
			GameFx.ripple(self, float_at, 0.55, Color(1, 1, 1, 0.5), 0.9)
			Sound.play("skip", null, -20.0, 1.3)
		_twitch = maxf(0.0, _twitch - delta * 2.6)
		_under = move_toward(_under, 1.0 if biting else 0.0, delta * 5.0)
		var pull := Vector3(sin(_t * 9.0), 0, cos(_t * 7.0)) * 0.16 * _under
		if biting and fmod(_t, 0.4) < delta:
			GameFx.ripple(self, float_at + pull, 0.9, Color(1, 1, 1, 0.6), 0.8)
		_float.global_position = float_at + pull + Vector3(0.05 * sin(_t * 0.7), 0.025 * sin(_t * 2.1) - 0.08 * sin(_twitch * PI) - 0.85 * size * _under, 0.05 * cos(_t * 0.6))
		_float.rotation = Vector3(0.12 * sin(_t * 1.7) + 0.35 * sin(_twitch * PI), 0, 0.12 * cos(_t * 1.3) + 0.3 * _under)
	_draw_line(_tip(), _float.global_position + Vector3(0, 0.18, 0))


## A thin ribbon, hanging through a little, taut when something pulls.
func _draw_line(a: Vector3, b: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	_im.clear_surfaces()
	if cam == null:
		return
	var side := (b - a).cross(cam.global_position - (a + b) * 0.5).normalized() * 0.007
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 13:
		var u := k / 12.0
		var p := a.lerp(b, u) - Vector3(0, 0.55 * (1.0 - _under) * 4.0 * u * (1.0 - u), 0)
		_im.surface_set_color(Color(1, 1, 1, 0.75))
		_im.surface_add_vertex(p + side)
		_im.surface_set_color(Color(1, 1, 1, 0.75))
		_im.surface_add_vertex(p - side)
	_im.surface_end()


## Out of the water with it: `id` flies to the angler (nothing if it got away). The line is gone.
func pull_out(id := "") -> void:
	if id != "" and is_instance_valid(angler):
		var fish := MeshInstance3D.new()
		fish.mesh = catch_mesh(id)
		angler.get_parent().add_child(fish)
		var from := float_at
		var who := angler
		GameFx.burst(angler.get_parent(), "water", from, Vector3.UP, 1.8)
		GameFx.ripple(angler.get_parent(), from, 1.8, Color(1, 1, 1, 0.9), 1.2)
		Sound.play("splash", null, -4.0, 1.2)
		var tw := fish.create_tween()
		tw.tween_method(func(k: float) -> void:
			var to := who.global_position + Vector3(0, 1.1, 0) if is_instance_valid(who) else from
			fish.global_transform = Transform3D(Basis(Vector3.UP, k * 5.0) * Basis(Vector3.BACK, 0.9 + 0.5 * sin(k * 26.0)), from.lerp(to, k) + Vector3(0, 1.7 * 4.0 * k * (1.0 - k), 0)), 0.0, 1.0, 0.75)
		tw.tween_callback(fish.queue_free)
	queue_free()


static func _float_mesh() -> Mesh:
	return NatureModels.cached("fishing_float", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		kit.sphere(Vector3(0, 0.0, 0), Vector3(0.18, 0.18, 0.18), Color("f8f6ee"), 12, 18)
		kit.sphere(Vector3(0, 0.075, 0), Vector3(0.177, 0.13, 0.177), Color("ef3b28"), 12, 18)
		kit.rod(Vector3(0, 0.16, 0), Vector3(0, 0.6, 0), 0.026, 0.018, 9, Color("f8f6ee"))
		kit.sphere(Vector3(0, 0.63, 0), Vector3(0.055, 0.055, 0.055), Color("ef3b28"), 8, 12)
		return kit.commit())


static func catch_mesh(id: String) -> Mesh:
	return NatureModels.cached("catch_%s" % id, func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		kit.smooth = true
		match id:
			"old_boot":
				kit.rod(Vector3(0, 0.0, 0), Vector3(0, 0.3, 0), 0.075, 0.085, 14, Color("3f7a45"))
				kit.sphere(Vector3(0.07, 0.0, 0), Vector3(0.16, 0.07, 0.075), Color("3f7a45"), 9, 14)
				kit.torus(Vector3(0, 0.3, 0), 0.085, 0.012, 14, 6, Color("e8d9b0"))
			"lobster":
				var red := Color("d8402a")
				for k in 5:
					kit.sphere(Vector3(-0.05 - k * 0.05, 0, 0), Vector3(0.05, 0.045 - k * 0.004, 0.055 - k * 0.006), red, 7, 12)
				kit.sphere(Vector3(0.05, 0, 0), Vector3(0.11, 0.055, 0.062), red, 9, 14)
				for s: float in [-1.0, 1.0]:
					kit.rod(Vector3(0.1, 0, 0.05 * s), Vector3(0.22, 0, 0.12 * s), 0.018, 0.022, 7, red)
					kit.sphere(Vector3(0.28, 0, 0.12 * s), Vector3(0.08, 0.03, 0.042), red.lightened(0.08), 8, 12)
					kit.rod(Vector3(0.14, 0.02, 0.02 * s), Vector3(0.36, 0.12, 0.09 * s), 0.004, 0.002, 5, red.darkened(0.2))
			_:
				var col: Color = {"herring": Color("b8c8d6"), "mackerel": Color("4a80aa"), "plaice": Color("b8965e"), "cod": Color("9a9a72")}.get(id, Color("a8946a"))
				var r: Vector3 = {"herring": Vector3(0.17, 0.05, 0.03), "plaice": Vector3(0.19, 0.13, 0.025), "cod": Vector3(0.27, 0.085, 0.06)}.get(id, Vector3(0.21, 0.065, 0.042))
				kit.sphere(Vector3.ZERO, r, col, 12, 20)
				kit.sphere(Vector3(0.01, -r.y * 0.35, 0), r * Vector3(0.9, 0.7, 1.02), Color("eef2f2"), 10, 18)
				for s: float in [-1.0, 1.0]:
					kit.push(Transform3D(Basis(Vector3.BACK, 0.55 * s), Vector3(-r.x * 0.95, 0, 0)))
					kit.sphere(Vector3(-0.05, 0, 0), Vector3(0.075, 0.03, 0.01), col.darkened(0.15), 6, 10)
					kit.pop()
					kit.sphere(Vector3(r.x * 0.72, r.y * 0.25, r.z * 0.72 * s), Vector3(0.014, 0.014, 0.008), Color("16161a"), 6, 9)
				kit.sphere(Vector3(-0.02, r.y * 0.95, 0), Vector3(r.x * 0.35, 0.03, 0.008), col.darkened(0.2), 6, 10)
				if id == "mackerel":
					for k in 6:
						kit.sphere(Vector3(-r.x * 0.55 + k * r.x * 0.22, r.y * 0.5, 0), Vector3(0.01, r.y * 0.45, r.z * 0.98), Color("1f3a55"), 6, 9)
		return kit.commit())
