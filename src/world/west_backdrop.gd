class_name WestBackdrop
extends RefCounted
## The park as seen from the Oststadt or the Westpark while the park sleeps (World.enter_area): a coarse
## ground (grass, paths, water), trees where the real trees stand and the fences with their two
## gates. A fraction of the park's triangles.

const STEP := 4.0
const TRUNK := Color("6b4f36")
const FENCE := Color("2b2f2c")
const STONE := Color("cfc3a8")


static func build(world: World) -> Node3D:
	var root := Node3D.new()
	root.name = "WestBackdrop"
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = _ground(world.map)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)
	var fence := MeshInstance3D.new()
	fence.name = "Fence"
	fence.mesh = _fence()
	root.add_child(fence)
	var batch := InstanceBatcher.new(130.0)
	for t: Dictionary in world.trees:
		var p: Vector2 = t["pos"]
		var s: float = t["height"] / float(TreePlanter.HEIGHT[t["kind"]])
		batch.add(NatureModels.tree(t["kind"], 0), Transform3D(Basis(Vector3.UP, p.x * 0.7 + p.y).scaled(Vector3(s, s, s)), Vector3(p.x, t["ground"] - 0.05, p.y)))
	batch.build(root, "Trees")
	return root


## One quad per 4 m cell, coloured by what lies at its centre.
static func _ground(map: ParkMap) -> ArrayMesh:
	var kit := MeshKit.new()
	var lo := ParkLayout.WORLD_MIN
	var x1 := ParkLayout.CITY_EDGE
	var z := lo.y
	while z < ParkLayout.WORLD_MAX.y - 0.01:
		var x := lo.x
		while x < x1 - 0.01:
			var c := Vector2(x + STEP * 0.5, z + STEP * 0.5)
			var col: Color
			var kind := map.ground_at(c)
			if kind == ParkMap.Ground.WATER:
				kit.use("water")
				col = Color.WHITE
			else:
				kit.use("ground", 1.0 if kind == ParkMap.Ground.GRASS else 0.0)   # 1: lawn in the season's colour
				col = TerrainBuilder.GROUND_COLORS.get(kind, TerrainBuilder.GROUND_COLORS[ParkMap.Ground.PLAZA])
			var h := func(px: float, pz: float) -> float:
				return ParkLayout.WATER_Y if kind == ParkMap.Ground.WATER else map.height_at(px, pz)
			var xe := minf(x + STEP, x1)
			var ze := z + STEP
			kit.quad(Vector3(x, h.call(x, z), z), Vector3(x, h.call(x, ze), ze), Vector3(xe, h.call(xe, ze), ze),
				Vector3(xe, h.call(xe, z), z), col)
			x += STEP
		z += STEP
	return kit.commit()


static func _hedge(kit: MeshKit, x: float, z: float, span: float) -> void:
	kit.add_mesh(NatureModels.hedge(6.0), Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(1, 0.85, span / 6.0)), Vector3(x, 0, z)))


## The fences between park and town and between park and Westpark like the real ones (stone
## posts, iron rails, a hedge behind; split rails along the Nordwald), open at the gates.
static func _fence() -> ArrayMesh:
	var kit := MeshKit.new()
	var x := ParkLayout.CITY_EDGE - 0.3
	var gates := [ParkLayout.place("gate_e").y, ParkLayout.place("gate_forest_e").y]
	var z := ParkLayout.WORLD_MIN.y + 1.0
	while z < ParkLayout.WORLD_MAX.y - 1.0:
		var in_gate := gates.filter(func(g: float) -> bool: return z >= g - 2.6 and z < g + 2.6)
		if not in_gate.is_empty():
			z = in_gate[0] + 2.6
			continue
		var z1 := minf(z + 6.0, ParkLayout.WORLD_MAX.y - 1.0)
		for g: float in gates:
			if z < g - 2.6 and z1 > g - 2.6:
				z1 = g - 2.6
		var mid := (z + z1) * 0.5
		var span := z1 - z
		if mid < ParkLayout.FOREST_EDGE:
			# Split-rail fence along the Nordwald.
			kit.box(Vector3(x, 0.55, z), Vector3(0.18, 1.1, 0.18), TRUNK)
			kit.box(Vector3(x, 0.85, mid), Vector3(0.1, 0.1, span), TRUNK)
			kit.box(Vector3(x, 0.45, mid), Vector3(0.1, 0.1, span), TRUNK)
			z = z1
			continue
		kit.box(Vector3(x, 0.6, z), Vector3(0.4, 1.2, 0.4), STONE)
		kit.box(Vector3(x, 1.0, mid), Vector3(0.05, 0.06, span), FENCE)
		kit.box(Vector3(x, 0.2, mid), Vector3(0.05, 0.06, span), FENCE)
		var b := z + 0.25
		while b < z1 - 0.1:
			kit.box(Vector3(x, 0.6, b), Vector3(0.03, 0.9, 0.03), FENCE)
			b += 0.5
		_hedge(kit, x - 1.0, mid, span)
		z = z1
	for g: float in gates:
		for side: float in [-2.6, 2.6]:
			kit.box(Vector3(x, 1.25, g + side), Vector3(0.7, 2.5, 0.7), STONE)
	# The fence towards the Westpark, open at the Westtor.
	var wx := ParkLayout.FAIR_EDGE + 0.3
	var wg := ParkLayout.place("gate_w").y
	z = ParkLayout.FAIR_MIN.y + 1.0
	while z < ParkLayout.FAIR_MAX.y - 1.0:
		if z >= wg - 2.6 and z < wg + 2.6:
			z = wg + 2.6
			continue
		var z1 := minf(z + 6.0, ParkLayout.FAIR_MAX.y - 1.0)
		if z < wg - 2.6 and z1 > wg - 2.6:
			z1 = wg - 2.6
		var mid := (z + z1) * 0.5
		var span := z1 - z
		kit.box(Vector3(wx, 0.6, z), Vector3(0.4, 1.2, 0.4), STONE)
		kit.box(Vector3(wx, 1.0, mid), Vector3(0.05, 0.06, span), FENCE)
		kit.box(Vector3(wx, 0.2, mid), Vector3(0.05, 0.06, span), FENCE)
		_hedge(kit, wx + 1.0, mid, span)
		z = z1
	for side: float in [-2.6, 2.6]:
		kit.box(Vector3(wx, 1.25, wg + side), Vector3(0.7, 2.5, 0.7), STONE)
	return kit.commit()
