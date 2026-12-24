class_name GolfCourse
extends RefCounted
## The park's six minigolf lanes: their shapes (played by MinigolfGame), and the course as it stands in the park, with
## a windmill that always turns.

const FELT := Color("3fa562")
const BORDER := Color("f4efe2")
const BASE := Color("a5845a")
const RED := Color("d8463a")
const LANE_Y := 0.1
const CUP_R := 0.1

## Holes in local coordinates around the minigolf area centre.
const HOLES := [
	{"name": "Der Klassiker", "par": 2, "poly": [Vector2(-13, -5.1), Vector2(-5, -5.1), Vector2(-5, -3.9), Vector2(-13, -3.9)],
		"tee": Vector2(-12.4, -4.5), "cup": Vector2(-5.6, -4.5)},
	{"name": "Der Knick", "par": 3, "poly": [Vector2(-3, -5.1), Vector2(3, -5.1), Vector2(3, -0.5), Vector2(1.8, -0.5),
		Vector2(1.8, -3.9), Vector2(-3, -3.9)], "tee": Vector2(-2.4, -4.5), "cup": Vector2(2.4, -1.1)},
	{"name": "Die Windmühle", "par": 3, "poly": [Vector2(5, -5.1), Vector2(13, -5.1), Vector2(13, -3.9), Vector2(5, -3.9)],
		"tee": Vector2(5.6, -4.5), "cup": Vector2(12.4, -4.5), "windmill": Vector2(9, -4.5)},
	{"name": "Slalom", "par": 3, "poly": [Vector2(-11.4, 3.1), Vector2(-4.0, 3.1), Vector2(-4.0, 4.3), Vector2(-11.4, 4.3)],
		"tee": Vector2(-10.8, 3.7), "cup": Vector2(-4.6, 3.7),
		"posts": [Vector2(-9.1, 3.45), Vector2(-7.4, 3.95), Vector2(-5.8, 3.5)]},
	{"name": "Das Entenhaus", "par": 2, "poly": [Vector2(-3, 3.6), Vector2(3, 3.6), Vector2(3, 5.4), Vector2(-3, 5.4)],
		"tee": Vector2(-2.4, 4.5), "cup": Vector2(2.55, 4.5),
		"walls": [[Vector2(0.9, 3.6), Vector2(2.1, 4.25)], [Vector2(0.9, 5.4), Vector2(2.1, 4.75)]], "duckhouse": Vector2(2.4, 4.5)},
	{"name": "Die Brücke", "par": 3, "poly": [Vector2(5, 3.9), Vector2(7.5, 3.9), Vector2(7.5, 4.2), Vector2(10.5, 4.2),
		Vector2(10.5, 3.9), Vector2(13, 3.9), Vector2(13, 5.1), Vector2(10.5, 5.1), Vector2(10.5, 4.8), Vector2(7.5, 4.8),
		Vector2(7.5, 5.1), Vector2(5, 5.1)], "tee": Vector2(5.6, 4.5), "cup": Vector2(12.4, 4.5), "bridge": true},
]
const POST_R := 0.12
## The windmill: its hub over the lane, its four sails (length, width), a turn in so many seconds.
const HUB := 1.42
const SAIL := Vector2(1.34, 0.46)
const TURN := 5.6

static var mill: Mill
static var base := 0.0           # the lanes' foot (world height)


static func area_center() -> Vector2:
	return ParkLayout.AREAS["minigolf"]["pos"]


## The course in the park, built once.
static func build(world: World) -> void:
	var c := area_center()
	# As high as the highest ground under a lane, so no path runs over them.
	base = world.map.height_at(c.x, c.y)
	for h: Dictionary in HOLES:
		for p: Vector2 in h["poly"]:
			base = maxf(base, world.map.walk_height(c.x + p.x, c.y + p.y) - 0.02)
	var y := base
	var kit := MeshKit.new()
	for h: Dictionary in HOLES:
		_lane(kit, h)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.position = Vector3(c.x, y, c.y)
	mi.name = "MinigolfCourse"
	world.static_root.add_child(mi)
	_windmill(world, Vector3(c.x, y, c.y))
	for i in HOLES.size():
		var tee: Vector2 = HOLES[i]["tee"]
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font_size = 64
		l.pixel_size = 0.005
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.outline_size = 10
		l.position = Vector3(c.x + tee.x - 0.2, y + 0.9, c.y + tee.y - 0.95)
		l.add_to_group("golf_numbers")
		world.static_root.add_child(l)
	_hut(world, c)


static func _lane(kit: MeshKit, h: Dictionary) -> void:
	var poly := PackedVector2Array()
	for p: Vector2 in h["poly"]:
		poly.append(p)
	kit.prism(poly, -0.5, LANE_Y, BASE, FELT)
	for e: Array in border_segments(h):
		_rail(kit, e[0], e[1])
	for w: Array in h.get("walls", []):
		_rail(kit, w[0], w[1])
	kit.smooth = true
	for p: Vector2 in h.get("posts", []):     # striped like a barber's pole
		for k in 4:
			kit.cylinder(Vector3(p.x, LANE_Y + k * 0.08, p.y), 0.08, POST_R, POST_R, 16, RED if k % 2 == 0 else BORDER, k == 3, RED)
		kit.sphere(Vector3(p.x, LANE_Y + 0.35, p.y), Vector3(0.07, 0.07, 0.07), Color("f2c230"), 6, 10)
	var cup: Vector2 = h["cup"]
	kit.disc(Vector3(cup.x, LANE_Y + 0.004, cup.y), CUP_R, 24, Color("0c0d0c"))
	kit.torus(Vector3(cup.x, LANE_Y + 0.002, cup.y), CUP_R + 0.008, 0.012, 24, 5, Color("f7f5ee"))
	kit.cylinder(Vector3(cup.x, LANE_Y, cup.y), 1.15, 0.013, 0.011, 8, Color("f0f0f0"))
	kit.smooth = false
	kit.use("canvas")
	var at := Vector3(cup.x, LANE_Y, cup.y)
	var f := [at + Vector3(0, 1.14, 0), at + Vector3(0.46, 1.0, 0), at + Vector3(0, 0.84, 0)]
	var flag := Color("ff6a4a")
	kit.tri_c(f[0], f[2], f[1], Color(flag, 1.0), Color(flag, 1.0), Color(flag, 0.3))
	kit.tri_c(f[0], f[1], f[2], Color(flag, 1.0), Color(flag, 0.3), Color(flag, 1.0))
	kit.use("solid")
	var tee: Vector2 = h["tee"]
	kit.disc(Vector3(tee.x, LANE_Y + 0.004, tee.y), 0.2, 20, Color("2c7d48"))
	if h.get("bridge", false):
		# A pond under the bridge, planks on top.
		kit.use("water")
		kit.box(Vector3(9.0, 0.03, 4.5), Vector3(3.0, 0.02, 1.7), Color("3d8aa0"))
		kit.use("solid")
		for k in 10:
			kit.box(Vector3(7.65 + k * 0.3, LANE_Y + 0.008, 4.5), Vector3(0.27, 0.02, 0.62), PropModels.WOOD_LIGHT if k % 2 else PropModels.WOOD_LIGHT.darkened(0.08))
		for k in 9:      # stones round the water
			var a := TAU * k / 9.0
			kit.sphere(Vector3(9.0 + cos(a) * 1.6, 0.02, 4.5 + sin(a) * 1.0), Vector3(0.18, 0.1, 0.15), Color("a39d91"), 3, 6, 0.2, k)
	if h.has("duckhouse"):
		var d: Vector2 = h["duckhouse"]
		var x := d.x + 0.25
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(x, LANE_Y + 0.3, d.y + 0.66 * s), Vector3(0.9, 0.6, 0.12), Color("f2c230"))
		kit.translate(Vector3(x, 0, d.y))
		kit.lathe(PackedVector2Array([Vector2(0.98, LANE_Y + 0.6), Vector2(0.0, LANE_Y + 1.05)]), 4, RED, PI / 4)
		kit.pop()
		kit.smooth = true
		kit.sphere(Vector3(x, LANE_Y + 1.1, d.y), Vector3(0.24, 0.15, 0.18), Color("ffd84a"), 8, 12)
		kit.sphere(Vector3(x - 0.16, LANE_Y + 1.3, d.y), Vector3(0.12, 0.12, 0.12), Color("ffd84a"), 8, 12)
		kit.rod(Vector3(x - 0.25, LANE_Y + 1.28, d.y), Vector3(x - 0.36, LANE_Y + 1.27, d.y), 0.045, 0.02, 8, Color("f28a2a"))
		for s: float in [-1.0, 1.0]:
			kit.sphere(Vector3(x - 0.24, LANE_Y + 1.34, d.y + 0.065 * s), Vector3(0.018, 0.022, 0.018), Color("1a1a1a"), 4, 6)
		kit.smooth = false


static func _rail(kit: MeshKit, a: Vector2, b: Vector2) -> void:
	kit.beam(Vector3(a.x, LANE_Y + 0.02, a.y), Vector3(b.x, LANE_Y + 0.02, b.y), Vector2(0.07, 0.12), BORDER)
	for p: Vector2 in [a, b]:
		kit.cylinder(Vector3(p.x, 0.0, p.y), LANE_Y + 0.09, 0.048, 0.048, 8, BORDER)


static func _windmill(world: World, at: Vector3) -> void:
	var wm: Vector2 = HOLES[2]["windmill"]
	var house := MeshKit.new()
	var wall := Color("efe4cb")
	for s: float in [-1.0, 1.0]:
		house.box(Vector3(0, 0.75 + LANE_Y, 0.78 * s), Vector3(1.0, 1.5, 0.3), wall)
		house.box(Vector3(0, 0.12 + LANE_Y, 0.78 * s), Vector3(1.06, 0.24, 0.36), Color("a89c88"))
	house.box(Vector3(0, 1.3 + LANE_Y, 0), Vector3(1.0, 0.5, 1.86), wall)
	house.box(Vector3(-0.51, 1.02 + LANE_Y, 0), Vector3(0.05, 0.07, 1.3), PropModels.WOOD)
	house.lathe(PackedVector2Array([Vector2(1.0, 1.55 + LANE_Y), Vector2(0.62, 2.0 + LANE_Y), Vector2(0.0, 2.35 + LANE_Y)]), 4, Color("a8432e"), PI / 4)
	house.rod(Vector3(-0.5, HUB, 0), Vector3(-0.72, HUB, 0), 0.05, 0.05, 8, PropModels.WOOD)
	var hm := MeshInstance3D.new()
	hm.mesh = house.commit()
	hm.position = at + Vector3(wm.x, 0, wm.y)
	world.static_root.add_child(hm)
	mill = Mill.new()
	mill.position = at + Vector3(wm.x - 0.66, HUB, wm.y)
	var kit := MeshKit.new()
	for i in 4:
		kit.push(Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3.ZERO))
		kit.box(Vector3(0, -SAIL.x * 0.5, 0), Vector3(0.045, SAIL.x, 0.05), PropModels.WOOD)
		var red := i % 2 == 0
		for k in 5:      # laths with cloth between them
			var y := -0.3 - k * (SAIL.x - 0.3) / 5.0
			kit.box(Vector3(-0.01, y - 0.1, 0), Vector3(0.02, 0.19, SAIL.y), RED if red else Color("f7f3e8"))
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(0, -SAIL.x * 0.5 - 0.12, SAIL.y * 0.5 * s), Vector3(0.035, SAIL.x - 0.24, 0.03), PropModels.WOOD)
		kit.pop()
	kit.smooth = true
	kit.sphere(Vector3(-0.03, 0, 0), Vector3(0.07, 0.09, 0.09), Color("f2c230"), 6, 10)
	var bm := MeshInstance3D.new()
	bm.mesh = kit.commit()
	mill.add_child(bm)
	world.static_root.add_child(mill)


## The hut where the round is paid.
static func _hut(world: World, c: Vector2) -> void:
	var hut := MeshKit.new()
	hut.box(Vector3(0, 1.1, 0), Vector3(1.8, 2.2, 1.6), Color("e8dcc0"))
	hut.lathe(PackedVector2Array([Vector2(1.5, 2.2), Vector2(0.0, 3.0)]), 4, Color("2e6fbf"), PI / 4)
	hut.box(Vector3(0.91, 1.3, 0), Vector3(0.02, 0.8, 1.0), Color("3a3a3a"))
	hut.box(Vector3(0.98, 0.9, 0), Vector3(0.2, 0.05, 1.2), PropModels.WOOD_LIGHT)
	for k in 5:        # putters in a stand beside it
		hut.rod(Vector3(0.95, 0.05, -1.0 - k * 0.09), Vector3(0.95, 0.95, -1.0 - k * 0.09), 0.01, 0.01, 6, Color("c9ced6"))
		hut.box(Vector3(0.95, 0.05, -1.0 - k * 0.09), Vector3(0.14, 0.05, 0.04), Color("6a6f78"))
	hut.box(Vector3(0.95, 0.5, -1.18), Vector3(0.1, 0.06, 0.6), PropModels.WOOD)
	var mi := MeshInstance3D.new()
	mi.mesh = hut.commit()
	mi.position = Vector3(c.x - 15.5, world.map.height_at(c.x - 15.5, c.y + 2.0), c.y + 2.0)
	world.static_root.add_child(mi)
	world.map.add_obstacle_rect(Vector2(c.x - 15.5, c.y + 2.0), Vector2(1.8, 1.6), 0.0)
	var l := Label3D.new()
	l.text = "MINIGOLF\n%s" % GameState.format_money(MinigolfGame.PRICE)
	l.font_size = 48
	l.pixel_size = 0.004
	l.position = mi.position + Vector3(0.93, 2.0, 0)
	l.rotation.y = PI / 2
	l.outline_size = 8
	world.static_root.add_child(l)


static func border_segments(h: Dictionary) -> Array:
	var poly: Array = h["poly"]
	var out := []
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		# The bridge has no rails (fall into the water!).
		if h.get("bridge", false) and absf(a.y - b.y) < 0.01 and minf(a.x, b.x) >= 7.49 and maxf(a.x, b.x) <= 10.51 and absf(a.y - 4.5) < 0.35:
			continue
		out.append([a, b])
	return out


## The lane's walls and obstacles for the ball, `c` is the area's centre.
static func simulation(h: Dictionary, c: Vector2) -> BallSim:
	var sim := BallSim.new()
	sim.restitution = 0.7
	for e: Array in border_segments(h):
		sim.add_wall(c + e[0], c + e[1])
	for w: Array in h.get("walls", []):
		sim.add_wall(c + w[0], c + w[1])
	for p: Vector2 in h.get("posts", []):
		for k in 10:
			sim.add_wall(c + p + Vector2.RIGHT.rotated(TAU * k / 10) * POST_R, c + p + Vector2.RIGHT.rotated(TAU * (k + 1) / 10) * POST_R)
	if h.has("windmill"):
		var wm: Vector2 = c + h["windmill"] + Vector2(-0.66, 0)
		for s: float in [-1.0, 1.0]:       # the house left and right of its doorway
			sim.add_wall(wm + Vector2(0.16, 0.63 * s), wm + Vector2(1.16, 0.63 * s))
		sim.movers.append(func() -> Array:
			var z := sail_at()
			if is_nan(z):
				return [Vector2(9999, 9999), Vector2(9999, 9999.1)]
			return [wm + Vector2(0, z - SAIL.y * 0.5), wm + Vector2(0, z + SAIL.y * 0.5)])
	return sim


## Where the sail that is right down sweeps the lane: its middle beside the lane's, NAN if none reaches the ball.
static func sail_at() -> float:
	var d := wrapf(mill.angle if mill else 0.0, -PI / 4, PI / 4)
	if HUB - SAIL.x * cos(d) > LANE_Y + 0.11:
		return NAN
	return -SAIL.x * sin(d)


## The sails turn whether somebody plays or not.
class Mill extends Node3D:
	var angle := 0.0

	func _process(delta: float) -> void:
		angle = fposmod(angle + delta * TAU / TURN, TAU)
		rotation.x = angle
