class_name NatureModels
extends RefCounted
## Procedural trees, bushes and ground cover. Every builder is deterministic for
## a given variant number, so meshes can be cached and shared via MultiMesh.

const BARK := Color("6b4a32")
const BARK_DARK := Color("4e3524")
const PINE_GREENS := [Color("2f5d3a"), Color("35663f"), Color("2a5233")]

## Tree kinds with their trunk radius (for obstacles) and number of variants.
const TREES := {
	"oak": {"trunk": 0.45, "variants": 4},
	"maple": {"trunk": 0.38, "variants": 3},
	"birch": {"trunk": 0.25, "variants": 3},
	"pine": {"trunk": 0.32, "variants": 3},
	"fir": {"trunk": 0.35, "variants": 3},
	"willow": {"trunk": 0.5, "variants": 2},
	"cherry": {"trunk": 0.3, "variants": 3},
	"chestnut": {"trunk": 0.45, "variants": 2},
}

static var _cache := {}


static func cached(key: String, builder: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


## A tree of a kind; `far`: the light version for trees a long way off, `tiny` one for those that
## are only a few pixels wide (TreeField). The mesh knows what it is (meta "tree"), so
## InstanceBatcher hands it to a TreeField.
static func tree(kind: String, variant: int, far := false, tiny := false) -> Mesh:
	return cached("tree_%s_%d_%s_%s" % [kind, variant, far, tiny], func() -> Mesh:
		var kit := PlantKit.new(kind, SEEDS.get(kind, 0) + variant, far, tiny)
		match kind:
			"maple": _maple(kit)
			"birch": _birch(kit)
			"pine": _pine(kit)
			"fir": _fir(kit)
			"willow": _willow(kit)
			"cherry": _cherry(kit)
			"chestnut": _chestnut(kit)
			"apple": _apple(kit)
			_: _oak(kit)
		var mesh := kit.commit()
		mesh.set_meta("tree", [kind, variant])
		return mesh)


const SEEDS := {"oak": 100, "maple": 200, "birch": 300, "pine": 400, "fir": 500, "willow": 600, "cherry": 700, "chestnut": 900, "apple": 1000}


static func seeded_rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7919 + 17
	return r


## Boughs from the trunk (from height `from`) into the parts of a crown, with smaller branches that
## end near its surface: the tree's skeleton in winter.
static func _boughs(kit: PlantKit, blobs: Array, from: float, r: float, smaller := 3) -> void:
	if kit.tiny:
		return
	for b: Array in blobs:
		var c: Vector3 = b[0]
		var radii: Vector3 = b[1]
		var start := Vector3(0, from + kit.rng.randf_range(-0.35, 0.3), 0)
		var tip := c + Vector3(0, radii.y * 0.15, 0)
		kit.branch(start, tip, r, r * 0.38, -0.06, 6, 0.15)
		if kit.far:
			continue
		for k in smaller:
			var a := TAU * (k + kit.rng.randf()) / smaller
			var d := Vector3(cos(a), kit.rng.randf_range(-0.1, 0.9), sin(a)).normalized()
			var from_p := start.lerp(tip, kit.rng.randf_range(0.55, 0.95))
			kit.tube([from_p, c + d * radii * kit.rng.randf_range(0.6, 0.8)], [r * 0.36, r * 0.07], 4, 0.3)


static func _oak(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(2.5, 3.1)
	kit.trunk(h, 0.42)
	var blobs := [[Vector3(rng.randf_range(-0.3, 0.3), h + 3.2, rng.randf_range(-0.3, 0.3)), Vector3(2.2, 1.7, 2.2)]]
	var turn := rng.randf() * TAU
	var n := 5
	for i in n:
		var a := turn + TAU * i / n + rng.randf_range(-0.2, 0.2)
		var d := rng.randf_range(1.9, 2.5)
		var s := rng.randf_range(0.9, 1.12)
		blobs.append([Vector3(cos(a) * d, h + rng.randf_range(1.2, 2.3), sin(a) * d), Vector3(1.85, 1.4, 1.85) * s])
	_boughs(kit, blobs, h * 0.92, 0.2)
	kit.crown(blobs, 1.4, "far" if kit.far else "oak", 1.55)


static func _chestnut(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(2.5, 3.0)
	kit.trunk(h, 0.44)
	var blobs := [[Vector3(0, h + 3.4, 0), Vector3(2.3, 1.9, 2.3)]]
	var turn := rng.randf() * TAU
	for i in 5:
		var a := turn + TAU * i / 5.0
		var d := rng.randf_range(1.6, 2.0)
		blobs.append([Vector3(cos(a) * d, h + rng.randf_range(1.35, 1.9), sin(a) * d), Vector3(1.95, 1.7, 1.95) * rng.randf_range(0.92, 1.08)])
	_boughs(kit, blobs, h * 0.95, 0.2)
	kit.crown(blobs, 1.45, "far" if kit.far else "chestnut", 1.75)


static func _maple(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(2.3, 2.9)
	kit.trunk(h + 0.6, 0.34)
	var blobs := [[Vector3(rng.randf_range(-0.25, 0.25), h + 4.4, rng.randf_range(-0.25, 0.25)), Vector3(1.55, 1.7, 1.55)]]
	var turn := rng.randf() * TAU
	for i in 4:
		var a := turn + TAU * i / 4.0 + rng.randf_range(-0.2, 0.2)
		blobs.append([Vector3(cos(a) * 1.35, h + rng.randf_range(1.2, 1.8), sin(a) * 1.35), Vector3(1.6, 1.45, 1.6) * rng.randf_range(0.9, 1.1)])
	for i in 3:
		var a := turn + 0.7 + TAU * i / 3.0
		blobs.append([Vector3(cos(a) * 0.95, h + rng.randf_range(2.8, 3.3), sin(a) * 0.95), Vector3(1.4, 1.35, 1.4)])
	_boughs(kit, blobs, h * 0.95, 0.17, 3)
	kit.crown(blobs, 1.35, "far" if kit.far else "maple", 1.5)


static func _birch(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(6.4, 7.8)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var top := Vector3(0, h, 0) + lean
	if kit.far:
		kit.tube([Vector3(0, -0.1, 0), top], [0.2, 0.05], 5)
	else:
		kit.tube([Vector3(0, -0.1, 0), Vector3(0, 0.3, 0), top * 0.35 + lean * -0.06, top * 0.7, top], [0.27, 0.2, 0.17, 0.11, 0.03], 7, 0.3)
	var blobs := []
	for i in 7:
		var t := 0.4 + i * 0.095
		var a := i * 2.4 + rng.randf()
		var d := (1.0 - t) * 1.5 + 0.25
		var c := top * t + Vector3(cos(a) * d, 0.35, sin(a) * d)
		var s := rng.randf_range(0.85, 1.1) * lerpf(1.15, 0.7, (t - 0.4) / 0.6)
		blobs.append([c, Vector3(1.0, 1.0, 1.0) * s])
		kit.branch(top * (t - 0.06), c + Vector3(0, 0.1, 0), 0.055, 0.015, 0.05, 4, 0.4)
	kit.crown(blobs, 1.1, "far" if kit.far else "birch", 1.35, 0.35)


static func _cherry(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(1.7, 2.1)
	kit.trunk(h, 0.27, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)))
	var blobs := [[Vector3(0, h + 2.1, 0), Vector3(1.6, 1.15, 1.6)]]
	var turn := rng.randf() * TAU
	for i in 5:
		var a := turn + TAU * i / 5.0 + rng.randf_range(-0.2, 0.2)
		var d := rng.randf_range(1.55, 1.95)
		blobs.append([Vector3(cos(a) * d, h + rng.randf_range(0.95, 1.6), sin(a) * d), Vector3(1.3, 0.95, 1.3) * rng.randf_range(0.9, 1.1)])
	_boughs(kit, blobs, h * 0.9, 0.13)
	kit.crown(blobs, 1.15, "far" if kit.far else "ovate", 1.6)


static func _apple(kit: PlantKit) -> void:
	var rng := kit.rng
	kit.trunk(1.45, 0.17)
	var blobs := [[Vector3(0, 3.0, 0), Vector3(1.15, 0.85, 1.15)]]
	for i in 4:
		var a := TAU * i / 4.0 + 0.5
		blobs.append([Vector3(cos(a) * 0.85, 2.45 + rng.randf_range(-0.15, 0.2), sin(a) * 0.85), Vector3(0.98, 0.8, 0.98)])
	_boughs(kit, blobs, 1.35, 0.09, 3)
	kit.crown(blobs, 0.95, "far" if kit.far else "ovate", 1.5)


static func _willow(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := 2.8
	kit.trunk(h, 0.5, Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), 1.7)
	var blobs := [[Vector3(0, h + 2.3, 0), Vector3(2.2, 1.0, 2.2)]]
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		blobs.append([Vector3(cos(a) * 1.9, h + 1.75, sin(a) * 1.9), Vector3(1.35, 0.85, 1.35)])
	_boughs(kit, blobs, h * 0.92, 0.2, 3)
	kit.crown(blobs, 1.3, "far" if kit.far else "ovate", 1.0)
	# Curtains of hanging strands in rings, longer towards the outside.
	var rings := [[3.1, 6, 3.6]] if kit.tiny else ([[3.2, 11, 3.6]] if kit.far else [[3.35, 19, 3.7], [2.6, 14, 3.1], [1.7, 9, 2.4]])
	for ring: Array in rings:
		var n: int = ring[1]
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / n
			var d: float = float(ring[0]) * rng.randf_range(0.92, 1.06)
			var l: float = float(ring[2]) * rng.randf_range(0.82, 1.12)
			var out := Vector3(cos(a), 0, sin(a))
			var top_y := h + 2.45 - d * 0.22 + rng.randf_range(-0.15, 0.2)
			var up := (Vector3.UP - out * 0.1).normalized()
			var face := out.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
			# The strands hang from the card's upper edge: they swing at the lower end.
			kit.card(out * (d + l * 0.05) + Vector3(0, top_y - l * 0.5, 0), up, face, (3.6 if kit.tiny else (2.2 if kit.far else 1.5)) * rng.randf_range(0.9, 1.15), l, "willow",
				(out * 0.8 + Vector3(0, 0.55, 0)).normalized(), Vector2(0.62, 1.0), Vector2(1.6, 0.25))


static func _fir(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(6.8, 8.8)
	if kit.far:
		kit.tube([Vector3(0, -0.1, 0), Vector3(0, 1.4, 0)], [0.3, 0.24], 5)
	else:
		kit.tube([Vector3(0, -0.12, 0), Vector3(0, 0.35, 0), Vector3(0, h * 0.8, 0)], [0.4, 0.28, 0.06], 7)
	var wide := rng.randf_range(2.1, 2.45)
	kit.core([Vector2(wide * 0.5, 1.0), Vector2(wide * 0.36, h * 0.35), Vector2(wide * 0.15, h * 0.7), Vector2(0.02, h * 0.93)], 5 if kit.far else 8, 0.4)
	# Tiers of small sprays, laid over each other like shingles on a cone, their tips a little up.
	var tiers := 4 if kit.tiny else (7 if kit.far else 17)
	for i in tiers:
		var t := float(i) / tiers
		var y := lerpf(0.75, h - 0.35, 1.0 - pow(1.0 - t, 1.15))   # closer together towards the top
		var r := lerpf(wide, 0.3, pow((y - 0.75) / (h - 1.1), 0.94))
		var l := clampf(r * 0.62, 0.42, 1.05) * (2.6 if kit.tiny else (1.75 if kit.far else 1.0))
		var n := maxi(4, roundi(TAU * r / (l * (0.85 if kit.far else 0.5))))
		var turn := rng.randf() * TAU
		var drop := lerpf(0.55, 0.3, t)
		for k in n:
			var a := turn + TAU * (k + rng.randf_range(-0.2, 0.2)) / n
			var out := Vector3(cos(a), 0, sin(a))
			var reach := r * rng.randf_range(0.86, 1.14)
			var fall := drop + rng.randf_range(-0.12, 0.12)
			var up := (out - Vector3(0, fall, 0)).normalized()
			var face := (Vector3.UP + out * fall).normalized().rotated(up, rng.randf_range(-0.45, 0.45))
			var size := l * rng.randf_range(0.85, 1.2)
			kit.card(Vector3(0, y + (wide - r) * 0.02, 0) + out * (reach - size * 0.4), up, face, size * 0.92, size, "fir",
				(out * 0.75 + Vector3(0, 0.7, 0)).normalized(), Vector2(0.42, 1.0) * lerpf(0.86, 1.0, t) * rng.randf_range(0.85, 1.05), Vector2(0.05, 0.45))
	# The tip.
	for k in 2:
		var a := k * PI / 2.0
		kit.card(Vector3(0, h - 0.12, 0), Vector3.UP, Vector3(cos(a), 0, sin(a)), 0.55, 1.1, "fir", Vector3(0.2, 0.95, 0.1).normalized(), Vector2(0.8, 1.0), Vector2(0.2, 0.6))


static func _pine(kit: PlantKit) -> void:
	var rng := kit.rng
	var h := rng.randf_range(7.2, 9.0)
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	var top := Vector3(0, h, 0) + lean
	if kit.far:
		kit.tube([Vector3(0, -0.1, 0), top], [0.28, 0.1], 5)
	else:
		kit.tube([Vector3(0, -0.1, 0), Vector3(0, 0.4, 0), top * 0.4 - lean * 0.12, top * 0.75 + lean * 0.05, top], [0.42, 0.29, 0.24, 0.17, 0.05], 8, 0.15)
	var blobs := []
	var n := 7
	for i in n:
		var t := 0.58 + 0.42 * i / (n - 1)
		var a := i * 2.4 + rng.randf_range(-0.4, 0.4)
		var d := lerpf(1.75, 0.15, (t - 0.58) / 0.42) * rng.randf_range(0.85, 1.15)
		var c := top * t + Vector3(cos(a) * d, 0.45, sin(a) * d)
		var s := lerpf(1.3, 0.95, (t - 0.58) / 0.42)
		blobs.append([c, Vector3(1.05, 0.5, 1.05) * s])
		kit.branch(top * (t - 0.05), c - Vector3(0, 0.15, 0), 0.085, 0.03, -0.05, 5, 0.2)
	for b: Array in blobs:
		var c: Vector3 = b[0]
		var r: Vector3 = b[1]
		var m := 3 if kit.tiny else (6 if kit.far else 17)
		for k in m:
			var a := k * 2.39996 + rng.randf()
			var q := sqrt((k + 0.5) / m)
			var out := Vector3(cos(a) * q, 0, sin(a) * q)
			var p := c + out * r + Vector3(0, (1.0 - q * q) * r.y * 0.7, 0)
			var up := (Vector3.UP * 1.0 + out * 0.95 + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))).normalized()
			var face := out.rotated(Vector3.UP, rng.randf_range(-1.4, 1.4)) + Vector3(0, 0.15, 0.01)
			var s := (2.3 if kit.tiny else (1.7 if kit.far else 1.05)) * rng.randf_range(0.88, 1.15)
			kit.card(p, up, (face - up * face.dot(up)).normalized(), s, s, "pine", (out * 0.7 + Vector3(0, 0.8, 0)).normalized(),
				Vector2(0.4, 1.0), Vector2(0.15, 0.6))


static func bush(v: int, flowering := false) -> Mesh:
	return cached("bush_%d_%s" % [v, flowering], func() -> Mesh:
		var kit := PlantKit.new("flower_bush" if flowering else "bush", 800 + v)
		var rng := kit.rng
		var blobs := []
		var turn := rng.randf() * TAU
		for i in rng.randi_range(3, 4):
			var a := turn + TAU * i / 3.6
			var r := rng.randf_range(0.6, 0.82)
			blobs.append([Vector3(cos(a) * 0.48, r * 0.82, sin(a) * 0.48), Vector3(r, r * 0.92, r)])
			kit.branch(Vector3(0, 0, 0), blobs[-1][0], 0.045, 0.012, 0.0, 4, 0.3)
		kit.crown(blobs, 0.8, ["ovate", "ovate", "maple", "ovate", "birch"][v % 5], 1.65)
		return kit.commit())


## A ball of leaves of a plant (tubs, beds, climbers on a trellis), to be merged into other models
## with MeshKit.add_mesh; `twigs`: the cell of the plants atlas.
static func leaf_ball(kind: String, radii: Vector3, twigs := "ovate", size := 0.4, seed := 0) -> Mesh:
	return cached("leaf_ball_%s_%s_%s_%.2f_%d" % [kind, radii, twigs, size, seed], func() -> Mesh:
		var kit := PlantKit.new(kind, 1900 + seed)
		kit.crown([[Vector3.ZERO, radii]], size, twigs, 1.7)
		return kit.commit())


## A clipped hedge along x, `length` metres: leafy faces with twigs standing off its edges.
static func hedge(length: float) -> Mesh:
	return cached("hedge_%.1f" % length, func() -> Mesh:
		var kit := PlantKit.new("hedge", int(length * 10))
		hedge_into(kit, Vector3(-length * 0.5, 0, 0), Vector3(length * 0.5, 0, 0), 1.35, 1.05)
		return kit.commit())


## A hedge from a to b into a plant kit (h high, w wide).
static func hedge_into(kit: PlantKit, a: Vector3, b: Vector3, h: float, w: float) -> void:
	var rng := kit.rng
	var d := b - a
	var length := d.length()
	var x := d / maxf(length, 0.01)
	var z := x.cross(Vector3.UP)
	var n := maxi(1, roundi(length / 1.25))
	var step := length / n
	for i in n:
		var c := a + x * (i + 0.5) * step
		for side: float in [-1.0, 1.0]:
			kit.card(c + z * side * w * 0.5 + Vector3(0, h * 0.5, 0), Vector3.UP, z * side, step * 1.02, h, "hedge",
				(z * side + Vector3(0, 0.25, 0)).normalized(), Vector2(0.45, 0.95), Vector2(0.0, 0.12))
		kit.card(c + Vector3(0, h, 0), z, Vector3.UP, step * 1.02, w, "hedge", Vector3(0, 1, 0), Vector2(1, 1), Vector2(0.12, 0.12))
		for k in 3:
			var p := c + x * rng.randf_range(-0.5, 0.5) * step + z * rng.randf_range(-0.5, 0.5) * w + Vector3(0, h + 0.02, 0)
			var up := (Vector3.UP + z * rng.randf_range(-0.5, 0.5) + x * rng.randf_range(-0.4, 0.4)).normalized()
			kit.card(p, up, z.rotated(Vector3.UP, rng.randf() * TAU), 0.55, 0.5, "ovate", Vector3(0, 1, 0), Vector2(0.7, 1.0), Vector2(0.1, 0.5))
		for side: float in [-1.0, 1.0]:
			var p := c + x * rng.randf_range(-0.5, 0.5) * step + z * side * (w * 0.5 + 0.04) + Vector3(0, rng.randf_range(0.35, 0.9) * h, 0)
			kit.card(p, (Vector3.UP * 0.6 + z * side).normalized(), (Vector3.UP - z * side * 0.6).normalized(), 0.5, 0.5, "ovate", (z * side + Vector3(0, 0.5, 0)).normalized(),
				Vector2(0.6, 1.0), Vector2(0.1, 0.4))
	for e: Array in [[a, -1.0], [b, 1.0]]:
		var q: Vector3 = e[0]
		kit.card(q + Vector3(0, h * 0.5, 0), Vector3.UP, x * float(e[1]), w, h, "hedge", (x * float(e[1]) + Vector3(0, 0.25, 0)).normalized(), Vector2(0.45, 0.95), Vector2(0.0, 0.12))


## Ferns of the forest floor.
static func fern(v: int) -> Mesh:
	return cached("fern_%d" % v, func() -> Mesh:
		var kit := PlantKit.new("fern", 1500 + v)
		for i in 3:
			var a := TAU * i / 6.0 + kit.rng.randf() * 0.4
			var face := Vector3(cos(a), 0.35, sin(a)).normalized()
			var up := (Vector3.UP - face * face.y).normalized()
			kit.card(up * 0.36, up, face, 1.35, 0.8, "fern", Vector3(face.x * 0.3, 0.95, face.z * 0.3).normalized(), Vector2(0.45, 1.0), Vector2(0.0, 0.8), kit.rng.randf() * 0.5)
		return kit.commit())


static func reeds(v: int) -> Mesh:
	return cached("reeds_%d" % v, func() -> Mesh:
		var kit := PlantKit.new("reed", 1200 + v)
		for i in 3:
			var a := TAU * i / 6.0 + kit.rng.randf() * 0.5
			var s := kit.rng.randf_range(1.35, 1.8)
			kit.card(Vector3(kit.rng.randf_range(-0.2, 0.2), s * 0.48, kit.rng.randf_range(-0.2, 0.2)), Vector3.UP, Vector3(cos(a), 0, sin(a)), 1.35, s, "reed",
				Vector3(cos(a) * 0.3, 0.9, sin(a) * 0.3).normalized(), Vector2(0.5, 1.0), Vector2(0.0, 1.4))
		return kit.commit())


## A bunch of flowers in a flower bed: two crossed cards; which kind it is (v 0..3 of the season's)
## changes with the season (wild_flowers.gdshader).
static func flower(v: int) -> Mesh:
	return cached("flower_%d" % (v % 4), func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("wildflower")
		for k in 2:
			var a := k * PI / 2.0 + 0.4
			var d := Vector3(cos(a), 0, sin(a)) * 0.27
			var up := Vector3(0, 0.52, 0)
			kit.quad_uv(-d, d, d + up, -d + up, Color((v % 4) / 4.0 + 0.05, 0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		return kit.commit())


static func rock(v: int) -> Mesh:
	return cached("rock_%d" % v, func() -> Mesh:
		var rng := seeded_rng(v + 1300)
		var kit := MeshKit.new()
		var s := rng.randf_range(0.5, 1.1)
		kit.use("rock")
		kit.sphere(Vector3(0, s * 0.25, 0), Vector3(s, s * 0.6, s * 0.85), Color("8d8a84").darkened(rng.randf() * 0.2),
			5, 9, 0.17, rng.randi())
		return kit.commit())


static func lily_pad(v: int) -> Mesh:
	return cached("lily_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		var r := 0.3 + 0.08 * (v % 3)
		for i in 10:
			if i == 0:
				continue
			var a0 := TAU * i / 10.0
			var a1 := TAU * (i + 1) / 10.0
			kit.tri(Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)) * r, Vector3(cos(a0), 0, sin(a0)) * r, Color("4a8a3a"))
		if v % 2 == 0:
			for p in 6:
				var a := TAU * p / 6.0
				kit.rod(Vector3(0, 0.02, 0), Vector3(cos(a) * 0.12, 0.12, sin(a) * 0.12), 0.03, 0.05, 3, Color("f6d7e8"))
		return kit.commit())


static func mushroom(glowing: bool) -> Mesh:
	return cached("mushroom_%s" % glowing, func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.18, 0.04, 0.035, 5, Color("efe6d2"))
		kit.use("glow" if glowing else "solid")
		var cap := Color("6fe8d0") if glowing else Color("d23a2a")
		kit.sphere(Vector3(0, 0.2, 0), Vector3(0.12, 0.07, 0.12), cap, 3, 6, 0.0, 0, Color("efe6d2"))
		if not glowing:
			kit.use("solid")
			for i in 4:
				var a := TAU * i / 4.0
				kit.box(Vector3(cos(a) * 0.07, 0.25, sin(a) * 0.07), Vector3(0.03, 0.02, 0.03), Color.WHITE)
		return kit.commit())


static func stump() -> Mesh:
	return cached("stump", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.5, 0.45, 0.4, 8, BARK, true, Color("c9a77a"))
		return kit.commit())


static func log_mesh() -> Mesh:
	return cached("log", func() -> Mesh:
		var kit := MeshKit.new()
		kit.rod(Vector3(-1.4, 0.3, 0), Vector3(1.4, 0.3, 0), 0.3, 0.28, 7, BARK)
		return kit.commit())


## Craggy mountain: elliptic base with `radii`, ridges and crags up to about `height`. `forest` is
## the share of the height covered by woods (alpha 0 of the surface "rock"); above it is rock.
static func massif(radii: Vector2, height: float, seed: int, forest := 0.15) -> Mesh:
	return cached("massif_%d_%d_%d_%d_%.2f" % [int(radii.x), int(radii.y), int(height), seed, forest], func() -> Mesh:
		var r := seeded_rng(seed)
		var kit := MeshKit.new()
		kit.use("rock")
		var size := maxf(radii.x, radii.y)
		var rings := clampi(int(size / 6.0), 9, 20)
		var segs := clampi(int(size / 2.4), 26, 76)
		var phase := r.randf() * TAU
		var crags := FastNoiseLite.new()
		crags.seed = seed
		crags.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		crags.fractal_octaves = 4
		crags.frequency = 0.85 / minf(radii.x, radii.y)
		var pts := []   # pts[ring][seg] -> Vector3
		for i in rings + 1:
			var t := float(i) / rings
			var row := []
			for j in segs:
				var a := TAU * j / segs
				var wobble := 1.0 + 0.1 * sin(3.0 * a + phase) + 0.06 * sin(7.0 * a + phase * 2.0)
				var rr := t * wobble * (1.0 + (r.randf_range(-0.03, 0.03) if 0 < i and i < rings else 0.0))
				var x := cos(a) * radii.x * rr
				var z := sin(a) * radii.y * rr
				var ridge := crags.get_noise_2d(x, z)   # -1..1, high on the ridges
				var y := height * pow(maxf(1.0 - t * t, 0.0), 1.25) * (0.86 + 0.42 * ridge)
				y += height * 0.07 * crags.get_noise_2d(x * 2.7 + 90.0, z * 2.7) * smoothstep(1.0, 0.8, t)
				row.append(Vector3(x, maxf(y, 0.0), z))
			pts.append(row)
		var rock := [Color("9a958c"), Color("8c877e"), Color("a39d93")]
		for i in rings:
			for j in segs:
				var a: Vector3 = pts[i][j]
				var b: Vector3 = pts[i][(j + 1) % segs]
				var c: Vector3 = pts[i + 1][(j + 1) % segs]
				var d: Vector3 = pts[i + 1][j]
				var h := (a.y + c.y) * 0.5 / height
				var up := (c - a).cross(b - d).normalized()
				# Woods up to the tree line and on what is not too steep, then rock.
				var wood := clampf((forest - h) / 0.14 + 0.5, 0.0, 1.0) * smoothstep(0.35, 0.6, absf(up.y))
				kit.use("rock", 1.0 - wood if wood > 0.0 else 0.98)
				kit.quad(a, b, c, d, rock[(i * 7 + j * 3) % 3].darkened(0.1 * (1.0 - h)))
		return kit.commit())


# --- Herbs (doc/burg.md: the potions' ingredients) -------------------------------------------

## A clump of a herb, about knee-high: leaves or stems and its flowers. Hidden while it regrows.
static func herb(id: String) -> Mesh:
	return cached("herb_" + id, func() -> Mesh:
		var r := seeded_rng(id.hash() & 0xffff)
		var kit := MeshKit.new()
		var green := PlantKit.new("herb", id.hash() & 0xffff)
		var heads: Array[Vector3] = []
		for k in 11:
			var a := TAU * k / 11.0 + 0.3
			var d := r.randf_range(0.06, 0.28)
			heads.append(Vector3(cos(a) * d, r.randf_range(0.36, 0.58), sin(a) * d))
		if id == "wild_garlic":
			for k in 16:   # broad leaves bending outwards
				var a := k * 2.39996
				var out := Vector3(cos(a), 0, sin(a))
				green.blade(out * r.randf_range(0.02, 0.12), r.randf_range(0.3, 0.44), 0.11, out * r.randf_range(0.12, 0.3), 0.5)
		else:
			# A leafy tuft at the foot, a stem for every flower with a few narrow leaves.
			green.crown([[Vector3(0, 0.1, 0), Vector3(0.3, 0.13, 0.3)]], 0.26, "fern" if id in ["chamomile", "lavender"] else "ovate", 1.3)
			for top: Vector3 in heads:
				var foot := Vector3(top.x * 0.6, 0.02, top.z * 0.6)
				green.blade(foot, top.y / 0.88, 0.022, Vector3(top.x * 0.4, 0, top.z * 0.4), 0.0)
				for j in 3:
					var b := r.randf() * TAU
					var out := Vector3(cos(b), 0, sin(b))
					green.blade(foot.lerp(top, 0.2 + j * 0.22), 0.1, 0.03, out * 0.1, 0.0)
		kit.add_mesh(green.commit(), Transform3D())
		kit.use("nosnow")
		for k in heads.size():
			var top := heads[k]
			match id:
				"chamomile":
					kit.disc(top, 0.07, 7, Color("f4f2ec"))
					kit.sphere(top + Vector3(0, 0.012, 0), Vector3(0.028, 0.02, 0.028), Color("f2b030"), 2, 4)
				"st_johns_wort":
					kit.disc(top, 0.065, 5, Color("f2c230"))
					kit.sphere(top + Vector3(0, 0.01, 0), Vector3(0.02, 0.015, 0.02), Color("d88a20"), 2, 4)
				"lavender":
					for j in 5:
						kit.sphere(top + Vector3(0, 0.03 + j * 0.04, 0), Vector3(0.03, 0.03, 0.03), Color("8e6fe0").darkened(j * 0.04), 2, 4)
				"woodruff":
					for j in 5:   # a small star of white blossoms on every stem
						var b := TAU * j / 5.0
						kit.sphere(top + Vector3(cos(b) * 0.035, 0.01, sin(b) * 0.035), Vector3(0.022, 0.016, 0.022), Color("f4f2ec"), 2, 4)
				"wild_garlic":
					if k % 2 == 0:
						var high := 0.36 + 0.16 * fmod(k * 0.37, 1.0)
						kit.rod(Vector3(top.x * 0.4, 0.05, top.z * 0.4), Vector3(top.x * 0.8, high - 0.01, top.z * 0.8), 0.01, 0.008, 3, Color("8fb060"))
						for j in 7:   # a ball of little stars
							var b := TAU * j / 6.0
							var o := Vector3(cos(b) * 0.05, 0.0, sin(b) * 0.05) if j < 6 else Vector3(0, 0.035, 0)
							kit.sphere(Vector3(top.x * 0.8, high, top.z * 0.8) + o, Vector3(0.03, 0.026, 0.03), Color("f6f5ee"), 2, 4)
		return kit.commit())


## The berries on an elder or a wild rose bush (NatureModels.bush): dark umbels or red hips.
static func bush_fruit(id: String) -> Mesh:
	return cached("bush_fruit_" + id, func() -> Mesh:
		var r := seeded_rng(id.hash() & 0xffff)
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		for k in 16 if id == "elder" else 26:
			var a := r.randf() * TAU
			var y := r.randf_range(0.45, 1.15)
			var d := 0.85 * sqrt(maxf(0.0, 1.0 - pow((y - 0.7) / 0.8, 2.0))) + 0.12
			var p := Vector3(cos(a) * d, y, sin(a) * d)
			if id == "elder":
				# A flat umbel hanging over: a ring of berries round the middle one.
				for j in 8:
					var b := TAU * j / 7.0
					var o := Vector3(cos(b) * 0.07, -0.03 + r.randf_range(-0.02, 0.02), sin(b) * 0.07) if j < 7 else Vector3.ZERO
					kit.sphere(p + o, Vector3(0.032, 0.03, 0.032), Color("33204a") if j % 3 else Color("4a2a5c"), 3, 5)
			else:
				kit.sphere(p, Vector3(0.045, 0.065, 0.045), Color("d8462a"), 3, 6)
				kit.sphere(p - Vector3(0, 0.065, 0), Vector3(0.016, 0.016, 0.016), Color("4a3a24"), 2, 4)
		return kit.commit())
