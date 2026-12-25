class_name SeasonalDecor
extends RefCounted
## What people put up in the park through the year (EnvironmentController shows the group
## "season_<n>" of the current season): eggs in a tree at Easter, sunflowers in summer, pumpkins and
## raked leaves in autumn, in winter a lit fir with a star, lights on the pavilion, icicles,
## snowmen, sleds and heaps of cleared snow along the ways. Nothing here is an obstacle: the ways
## are the same all year.
##
## A season's things are made when it comes (make), or, while the season before runs out, a step now
## and then (prepare), so neither the start of the game nor the first day of winter waits for them.

const EGGS := [Color("e8574a"), Color("f2c230"), Color("5aa0e6"), Color("8ac04a"), Color("f08ac0"), Color("f5913e"), Color("8e6fe0")]
const BULBS := [Color("ffd9a0"), Color("ffc060"), Color("ff6a50"), Color("ffd9a0"), Color("7ad0ff"), Color("ffe08a"), Color("9ae07a")]

var world: World
var map: ParkMap
var roots: Array[Node3D] = []
var rng: RandomNumberGenerator
var _rngs: Array[RandomNumberGenerator] = []       # one per season: whichever is made first, they look the same
var _steps: Array[Array] = []                      # per season what is left to do: [method, its arguments …]


func _init(w: World) -> void:
	world = w
	map = w.map


## Everything of `season`, at once.
func make(season: int) -> void:
	while not _steps[season].is_empty():
		prepare(season)


## A step towards the decorations of `season`; nothing when they are there.
func prepare(season: int) -> void:
	if not _steps[season].is_empty():
		rng = _rngs[season]
		MeshKit.melting = true
		var step: Array = _steps[season].pop_front()
		callv(step[0], step.slice(1))


## After the trees are planted (the decorated ones are the park's own).
func build(parent: Node3D) -> void:
	for s in 4:
		var n := Node3D.new()
		n.name = ["Spring", "Summer", "Autumn", "Winter"][s]
		n.add_to_group("season_%d" % s)
		parent.add_child(n)
		_rngs.append(RandomNumberGenerator.new())
		_rngs[s].seed = 3939 + s
		roots.append(n)
	_steps = [
		[["_egg_tree", ["cherry", "birch"], ParkLayout.place("fountain")], ["_egg_tree", ["cherry", "birch", "maple"], ParkLayout.place("food_court")]],
		[["sunflower", 0], ["sunflower", 1], ["sunflower", 2], ["_sunflowers", ParkLayout.place("kiosk") + Vector2(4.5, 2.5), Vector2(1, 0.15), 7],
			["_sunflowers", Vector2(-70, 80), Vector2(1, 0), 9], ["_sunflowers", Vector2(18, 84), Vector2(1, 0), 9]],
		[["_pumpkins"], ["leaf_pile", "maple"], ["leaf_pile", "oak"], ["leaf_pile", "chestnut"], ["leaf_pile", "birch"], ["leaf_pile", "cherry"], ["_raked_leaves"]],
		[["fir_lights"], ["pavilion_lights"], ["_snowmen_and_sleds"], ["_dressed_firs"], ["_snow_heaps"]],
	]
	for s in 4:
		_steps[s].append(["_finish", s])


func _finish(season: int) -> void:
	StaticBatch.finish(roots[season])
	if not UI.is_loading():      # (else the park still needs them)
		StaticBatch.forget()


func _put(season: int, mesh: Mesh, p: Vector2, yaw := 0.0, y := 0.0, scale := 1.0, shadow := true) -> void:
	StaticBatch.of(roots[season]).add(mesh, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale)),
		Vector3(p.x, map.height_at(p.x, p.y) + y, p.y)), shadow, 240.0)


## The park's tree of a kind nearest to p.
func _tree(kinds: Array, p: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for t: Dictionary in world.trees:
		if t["kind"] in kinds and not t["forest"]:
			var d := (t["pos"] as Vector2).distance_to(p)
			if d < best_d:
				best_d = d
				best = t
	return best


func _on_grass(p: Vector2) -> bool:
	return map.ground_at(p) == ParkMap.Ground.GRASS and map.path_dist_at(p) > 0.8 and map.water_dist_at(p.x, p.y) > 2.0


# --- Spring ----------------------------------------------------------------------------------

## Eggs on ribbons in the cherry and the birch nearest to the fountain and the food court, a nest
## of eggs under them.
func _egg_tree(kinds: Array, near: Vector2) -> void:
	var t := _tree(kinds, near)
	if t.is_empty():
		return
	var kit := MeshKit.new()
	kit.smooth = true
	kit.use("nosnow")
	var s: float = t["height"] / float(TreePlanter.HEIGHT[t["kind"]])
	for i in 34:
		var a := i * 2.39996
		var r := rng.randf_range(1.2, 2.7) * s
		var y := rng.randf_range(1.75, 3.0) * s
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		kit.rod(p, p + Vector3(0, 0.55, 0), 0.006, 0.006, 3, Color("f4f0e6"), false)
		_egg(kit, p - Vector3(0, 0.09, 0), 1.0, i)
	for i in 6:
		var a := TAU * i / 6.0
		_egg(kit, Vector3(cos(a) * 0.22 + 1.3, 0.09, sin(a) * 0.2 + 0.9), 1.1, i + 2)
	kit.torus(Vector3(1.3, 0.05, 0.9), 0.34, 0.09, 12, 5, Color("b8924a"))
	_put(Clock.Season.SPRING, kit.commit(), t["pos"])


static func _egg(kit: MeshKit, p: Vector3, size: float, i: int) -> void:
	var c: Color = EGGS[i % EGGS.size()]
	kit.sphere(p, Vector3(0.075, 0.1, 0.075) * size, c, 6, 9)
	kit.torus(p, 0.073 * size, 0.009 * size, 10, 4, Color("fff8e8") if i % 2 == 0 else c.darkened(0.3))


# --- Summer ----------------------------------------------------------------------------------

## Sunflowers behind the kiosk and along the hedge by the playground.
func _sunflowers(from: Vector2, along: Vector2, count: int) -> void:
	for i in count:
		var p := from + along * i * 0.75 + Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.2, 0.2))
		if _on_grass(p):
			_put(Clock.Season.SUMMER, sunflower(i % 3), p, rng.randf_range(-0.5, 0.5), -0.03, rng.randf_range(0.85, 1.15))


static func sunflower(v: int) -> Mesh:
	return NatureModels.cached("sunflower_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		var h := 1.75 + 0.2 * v
		kit.rod(Vector3.ZERO, Vector3(0.05, h, 0.06), 0.03, 0.022, 6, Color("5a8a34"), false)
		for i in 5:
			var a := i * 2.4
			var p := Vector3(0.02, 0.4 + i * 0.25, 0.02)
			var d := Vector3(cos(a), 0.25, sin(a)) * 0.38
			var side := Vector3(-sin(a), 0, cos(a)) * 0.13
			kit.quad(p, p + d * 0.5 + side, p + d - Vector3(0, 0.12, 0), p + d * 0.5 - side, Color("5f9a3a"))
			kit.quad(p, p + d * 0.5 - side, p + d - Vector3(0, 0.12, 0), p + d * 0.5 + side, Color("4f8a30"))
		# The head looks south and a little up.
		kit.push(Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(0.05, h + 0.02, 0.1)))
		for ring in 2:
			for i in 15:
				var a := TAU * (i + 0.5 * ring) / 15.0
				var d := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-d.z, 0, d.x) * 0.045
				var y := 0.015 * ring
				var c := Color("ffc81e") if ring == 0 else Color("ffdc3c")
				kit.quad(d * 0.1 + Vector3(0, y, 0), d * 0.2 + side + Vector3(0, y + 0.02, 0), d * 0.31 + Vector3(0, y, 0), d * 0.2 - side + Vector3(0, y + 0.02, 0), c)
				kit.quad(d * 0.1 + Vector3(0, y, 0), d * 0.2 - side + Vector3(0, y + 0.02, 0), d * 0.31 + Vector3(0, y, 0), d * 0.2 + side + Vector3(0, y + 0.02, 0), c.darkened(0.15))
		kit.sphere(Vector3(0, 0.01, 0), Vector3(0.13, 0.04, 0.13), Color("5a3418"), 4, 12)
		kit.pop()
		return kit.commit())


# --- Autumn ----------------------------------------------------------------------------------

const SHEDDING := ["maple", "oak", "chestnut", "birch", "cherry"]


func _pumpkins() -> void:
	for p: Vector2 in [Vector2(3, 61), Vector2(10.5, 60.5), Vector2(-19, -47), Vector2(-14, -50), Vector2(-60, 26), Vector2(18, 28)]:
		for k in 3:
			_put(Clock.Season.AUTUMN, PropModels.pumpkin(k), p + Vector2(k * 0.6, (k % 2) * 0.5), rng.randf() * TAU)


## Under the park's trees that shed them.
func _raked_leaves() -> void:
	var n := 0
	for t: Dictionary in world.trees:
		if n >= 26:
			break
		if t["forest"] or not t["kind"] in SHEDDING or rng.randf() > 0.12:
			continue
		var p: Vector2 = t["pos"] + Vector2(2.6, 0).rotated(rng.randf() * TAU)
		if _on_grass(p):
			_put(Clock.Season.AUTUMN, leaf_pile(t["kind"]), p, rng.randf() * TAU, -0.05, rng.randf_range(0.8, 1.25))
			n += 1


static func leaf_pile(kind: String) -> Mesh:
	return NatureModels.cached("leaf_pile_" + kind, func() -> Mesh:
		var kit := PlantKit.new(kind, 2100)
		var cell := {"cherry": "ovate"}.get(kind, kind) as String
		kit.crown([[Vector3(0, 0.0, 0), Vector3(0.95, 0.42, 0.95)], [Vector3(0.45, 0.0, 0.3), Vector3(0.6, 0.28, 0.6)]], 0.5, cell, 2.6)
		return kit.commit())


# --- Winter ----------------------------------------------------------------------------------

func _snowmen_and_sleds() -> void:
	for p: Vector2 in [Vector2(28, -38), Vector2(84, -52), Vector2(-50, 24), Vector2(-20, 28)]:
		_put(Clock.Season.WINTER, PropModels.snowman(), p, rng.randf_range(-0.5, 0.5))
	var hill := ParkLayout.place("sled_hill")
	for i in 3:
		_put(Clock.Season.WINTER, sled(), hill + Vector2(-4 + i * 3, 6 + i), 0.3 * i)


## The firs nearest to the fountain and the pavilion, and one by the pond; the pavilion itself.
func _dressed_firs() -> void:
	var dressed := []
	for at: Vector2 in [ParkLayout.place("fountain"), ParkLayout.place("pavilion"), ParkLayout.place("food_court"), ParkLayout.place("statue")]:
		var t := _tree(["fir"], at)
		if t.is_empty() or t in dressed:
			continue
		dressed.append(t)
		var s: float = t["height"] / float(TreePlanter.HEIGHT["fir"])
		_put(Clock.Season.WINTER, fir_lights(), t["pos"], rng.randf() * TAU, 0.0, s, false)
	_put(Clock.Season.WINTER, pavilion_lights(), ParkLayout.place("pavilion"), 0.55, 0.0, 1.0, false)


## A spiral of lights, baubles and a star for a fir of scale 1 (NatureModels, about 7.8 m high).
static func fir_lights() -> Mesh:
	return NatureModels.cached("fir_lights", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		var h := 7.7
		kit.use("bulbs")
		for i in 120:
			var t := i / 120.0
			var a := t * TAU * 8.0
			var r := lerpf(2.45, 0.3, pow(t, 0.9))
			kit.sphere(Vector3(cos(a) * r, lerpf(0.75, h - 0.5, pow(t, 0.94)) - 0.1, sin(a) * r), Vector3(0.055, 0.07, 0.055), BULBS[i % BULBS.size()], 3, 6)
		kit.use("lacquer")
		for i in 34:
			var t := fposmod(i * 0.618, 1.0) * 0.86
			var a := i * 2.39996
			var r := lerpf(2.35, 0.4, t)
			kit.sphere(Vector3(cos(a) * r, lerpf(0.65, h - 0.9, t) - 0.12, sin(a) * r), Vector3(0.13, 0.13, 0.13), [Color("c8202c"), Color("d8a02a"), Color("b8c4d4")][i % 3], 5, 8)
		# The star.
		kit.use("bulbs", 0.0)
		for i in 5:
			var a := TAU * i / 5.0 + PI / 2
			var tip := Vector3(cos(a) * 0.42, h + 0.42 + sin(a) * 0.42, 0)
			for side: float in [-1.0, 1.0]:
				var b := a + side * TAU / 10.0
				var inner := Vector3(cos(b) * 0.17, h + 0.42 + sin(b) * 0.17, 0)
				for z: float in [-0.09, 0.09]:
					var mid := Vector3(0, h + 0.42, z)
					if (side > 0) == (z > 0):
						kit.tri(mid, tip, inner, Color("ffd24a"))
					else:
						kit.tri(mid, inner, tip, Color("ffd24a"))
		return kit.commit())


## Lights along the pavilion's eaves and round its columns, icicles between them.
static func pavilion_lights() -> Mesh:
	return NatureModels.cached("pavilion_lights", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		var r := 6.1
		var corners: Array[Vector3] = []
		for i in 9:
			var a := TAU * i / 8.0 + TAU / 16.0
			corners.append(Vector3(cos(a) * r, 3.3, sin(a) * r))
		for i in 8:
			var a := corners[i]
			var b := corners[i + 1]
			kit.use("bulbs")
			for k in 11:
				var t := k / 11.0
				kit.sphere(a.lerp(b, t) - Vector3(0, 0.12 + 0.28 * sin(t * PI), 0), Vector3(0.05, 0.065, 0.05), BULBS[(i * 3 + k) % 2 * 5], 3, 6)
			kit.use("lacquer")
			for k in 9:
				var t := (k + 0.5) / 9.0
				var l := 0.14 + 0.3 * absf(sin(k * 7.3 + i * 3.1))
				kit.push(Transform3D(Basis(Vector3.RIGHT, PI), a.lerp(b, t) + Vector3(0, 0.03, 0)))
				kit.cylinder(Vector3.ZERO, l, 0.035, 0.0, 5, Color("cfe6f4"), false)
				kit.pop()
			var ca := TAU * i / 8.0 + TAU / 16.0
			var column := Vector3(cos(ca) * 4.95, 0.9, sin(ca) * 4.95)
			kit.use("bulbs")
			for k in 14:
				var q := k * 1.25
				kit.sphere(column + Vector3(cos(q) * 0.15, k * 0.2, sin(q) * 0.15), Vector3(0.035, 0.045, 0.035), Color("ffd9a0"), 3, 5)
		return kit.commit())


## Snow shovelled off the main ways lies in heaps beside them.
func _snow_heaps() -> void:
	var batch := InstanceBatcher.new(65.0)
	for path: Dictionary in map.paths:
		if path["kind"] != "main":
			continue
		var pts: PackedVector2Array = path["points"]
		for i in range(1, pts.size() - 1):
			for side: float in [-1.0, 1.0]:
				if rng.randf() > 0.42:
					continue
				var p := pts[i].lerp(pts[i + 1], rng.randf()) + TerrainBuilder.normal_at(pts, i) * side * (float(path["width"]) * 0.5 + rng.randf_range(0.35, 0.75))
				if not ParkMap.in_world(p, 2.0) or map.path_dist_at(p) < 0.05 or map.ground_at(p) != ParkMap.Ground.GRASS or map.is_solid(p):
					continue
				var s := rng.randf_range(0.6, 1.25)
				batch.add(snow_heap(rng.randi() % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.85, s)), Vector3(p.x, map.height_at(p.x, p.y) - 0.06, p.y)), true, 120.0)
	batch.build(roots[Clock.Season.WINTER], "SnowHeaps")


static func snow_heap(v: int) -> Mesh:
	return NatureModels.cached("snow_heap_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.use("snow")
		kit.sphere(Vector3(0, 0, 0), Vector3(0.75, 0.3, 0.5), Color("dce6f2"), 7, 12, 0.05, v)
		kit.sphere(Vector3(0.38, 0, 0.12), Vector3(0.45, 0.2, 0.4), Color("dce6f2"), 6, 10, 0.05, v + 9)
		return kit.commit())


static func sled() -> Mesh:
	return NatureModels.cached("sled", func() -> Mesh:
		var kit := MeshKit.new()
		kit.box(Vector3(0, 0.25, 0), Vector3(0.45, 0.04, 1.0), PropModels.WOOD_LIGHT)
		for x: float in [-0.2, 0.2]:
			kit.beam(Vector3(x, 0.02, -0.55), Vector3(x, 0.02, 0.45), Vector2(0.03, 0.03), Color("c0392b"))
			kit.beam(Vector3(x, 0.02, 0.45), Vector3(x, 0.25, 0.55), Vector2(0.03, 0.03), Color("c0392b"))
			kit.beam(Vector3(x, 0.02, 0.0), Vector3(x, 0.25, 0.0), Vector2(0.03, 0.03), Color("c0392b"))
		return kit.commit())
