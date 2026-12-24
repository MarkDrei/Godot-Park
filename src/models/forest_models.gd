class_name ForestModels
extends RefCounted
## Procedural buildings and props of the Nordwald (doc/nordwald.md): lumber camp, sawmill,
## forest inn, quarry and the dwarves' mine. Origins sit on the ground; front faces +Z.

const LOG := Color("8a5a34")
const LOG_DARK := Color("5e3d22")
const LOG_END := Color("d2ac78")
const ROOF := Color("5a3a2a")
const ROOF_MOSS := Color("5d6e3a")
const ROCK := Color("8f897e")
const ROCK_DARK := Color("6e6960")
const IRON := Color("3a3a3e")
const FIRE := Color("ffb347")


static func cached(key: String, builder: Callable) -> Mesh:
	return NatureModels.cached("forest_" + key, builder)


## Gable roof over a w × d rectangle from height y0, ridge along X, overhang o.
static func _gable(kit: MeshKit, w: float, d: float, y0: float, rise: float, col: Color, o := 0.4) -> void:
	var x := w * 0.5 + o
	var z := d * 0.5 + o
	var top := y0 + rise
	var slab := 0.12
	for s: float in [1.0, -1.0]:
		var a := Vector3(-x, y0 - o * 0.4, z * s)
		var b := Vector3(x, y0 - o * 0.4, z * s)
		var c := Vector3(x, top, 0)
		var e := Vector3(-x, top, 0)
		if s > 0:
			kit.quad(a, b, c, e, col)
			kit.quad(a + Vector3(0, -slab, 0), e + Vector3(0, -slab, 0), c + Vector3(0, -slab, 0), b + Vector3(0, -slab, 0), col.darkened(0.3))
		else:
			kit.quad(b, a, e, c, col)
			kit.quad(b + Vector3(0, -slab, 0), c + Vector3(0, -slab, 0), e + Vector3(0, -slab, 0), a + Vector3(0, -slab, 0), col.darkened(0.3))
	# Gable triangles.
	for s: float in [1.0, -1.0]:
		var gx := w * 0.5 * s
		var p0 := Vector3(gx, y0, d * 0.5)
		var p1 := Vector3(gx, y0, -d * 0.5)
		var p2 := Vector3(gx, top - 0.05, 0)
		if s > 0:
			kit.tri(p0, p1, p2, LOG)
		else:
			kit.tri(p1, p0, p2, LOG)


## Log walls of a w × d cabin, height h: horizontal logs with light ends.
static func _log_walls(kit: MeshKit, w: float, d: float, h: float) -> void:
	kit.box(Vector3(0, h * 0.5, 0), Vector3(w, h, d), LOG)
	var rows := int(h / 0.32)
	for i in rows:
		var y := 0.16 + i * 0.32
		for s: float in [1.0, -1.0]:
			kit.box(Vector3(0, y, s * (d * 0.5 + 0.02)), Vector3(w, 0.05, 0.02), LOG_DARK)
			kit.box(Vector3(s * (w * 0.5 + 0.02), y, 0), Vector3(0.02, 0.05, d), LOG_DARK)
		# Crossed log ends at the corners.
		for sx: float in [1.0, -1.0]:
			for sz: float in [1.0, -1.0]:
				kit.box(Vector3(sx * (w * 0.5 + 0.12), y, sz * (d * 0.5 + 0.12)), Vector3(0.22, 0.26, 0.22), LOG_END)


## Window with a frame and a room behind it (window.gdshader).
static func _window(kit: MeshKit, p: Vector3, size: Vector2, facing_z := true) -> void:
	var frame := Vector3(size.x + 0.16, size.y + 0.16, 0.06) if facing_z else Vector3(0.06, size.y + 0.16, size.x + 0.16)
	kit.box(p, frame, LOG_DARK)
	var turn := 0.0 if facing_z else (PI / 2 if p.x > 0.0 else -PI / 2)
	kit.push(Transform3D(Basis(Vector3.UP, turn), p))
	kit.pane(Vector3(0, 0, 0.036), size, 0.0, fposmod(p.x * 0.37 + p.z * 0.23 + p.y * 0.11, 1.0))
	kit.pop()


## Forest inn "Waldschänke": log house with a porch, chimney and a terrace in front (+Z).
static func forest_inn() -> Mesh:
	return cached("inn", func() -> Mesh:
		var kit := MeshKit.new()
		var w := 10.0
		var d := 6.5
		kit.translate(Vector3(0, 0, -2.0))
		kit.box(Vector3(0, 0.15, 0), Vector3(w + 0.6, 0.3, d + 0.6), PropModels.STONE_DARK)
		kit.translate(Vector3(0, 0.3, 0))
		_log_walls(kit, w, d, 3.2)
		_gable(kit, w, d, 3.2, 2.6, ROOF)
		kit.box(Vector3(3.0, 5.2, -1.2), Vector3(0.7, 2.4, 0.7), PropModels.STONE, PropModels.STONE_DARK)
		kit.box(Vector3(0, 1.1, d * 0.5 + 0.03), Vector3(1.2, 2.2, 0.06), LOG_DARK)
		kit.box(Vector3(0.4, 1.1, d * 0.5 + 0.07), Vector3(0.08, 0.08, 0.04), Color("d8b040"))
		for x: float in [-3.4, -1.8, 1.8, 3.4]:
			_window(kit, Vector3(x, 1.7, d * 0.5 + 0.03), Vector2(0.9, 0.9))
		for z: float in [-1.5, 1.5]:
			for s: float in [1.0, -1.0]:
				_window(kit, Vector3(s * (w * 0.5 + 0.03), 1.7, z), Vector2(0.8, 0.8), false)
		# Sign board over the door.
		kit.box(Vector3(0, 2.75, d * 0.5 + 0.08), Vector3(3.4, 0.6, 0.08), Color("3e2a1a"))
		kit.pop()
		kit.pop()
		# Terrace (low, so walkers' feet stay on it) with a railing open in the middle.
		kit.box(Vector3(0, 0.06, 3.3), Vector3(w, 0.12, 4.4), PropModels.WOOD_LIGHT)
		for i in 11:
			var x := -w * 0.5 + i * w / 10.0
			if absf(x) > 1.0:
				kit.box(Vector3(x, 0.45, 5.45), Vector3(0.08, 0.7, 0.08), LOG_DARK)
		kit.box(Vector3(-3.0, 0.8, 5.45), Vector3(4.0, 0.08, 0.1), LOG)
		kit.box(Vector3(3.0, 0.8, 5.45), Vector3(4.0, 0.08, 0.1), LOG)
		return kit.commit())


## Open sawmill shed: posts, roof, saw bench with a big blade, plank stack.
static func sawmill() -> Mesh:
	return cached("sawmill", func() -> Mesh:
		var kit := MeshKit.new()
		var w := 9.0
		var d := 5.0
		for x: float in [-w * 0.5, w * 0.5]:
			for z: float in [-d * 0.5, d * 0.5]:
				kit.box(Vector3(x, 1.6, z), Vector3(0.25, 3.2, 0.25), LOG_DARK)
		_gable(kit, w, d, 3.2, 1.5, ROOF_MOSS, 0.5)
		kit.box(Vector3(0, 0.05, 0), Vector3(w, 0.1, d), Color("8a7a5a"))
		# Saw bench along X with a log on it.
		kit.box(Vector3(0, 0.45, 0), Vector3(6.0, 0.9, 1.0), PropModels.WOOD)
		kit.rod(Vector3(-2.8, 1.25, 0), Vector3(-0.4, 1.25, 0), 0.35, 0.33, 8, LOG)
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.2, 1.1, 0)))
		kit.cylinder(Vector3(0, -0.02, 0), 0.04, 0.6, 0.6, 14, Color("c8ccd0"))
		kit.pop()
		kit.box(Vector3(0.2, 0.75, 0), Vector3(0.4, 0.6, 0.5), IRON)
		kit.box(Vector3(0, 2.75, d * 0.5 + 0.05), Vector3(3.2, 0.6, 0.08), Color("3e2a1a"))
		# Plank stack and sawdust.
		for i in 5:
			kit.box(Vector3(3.2, 0.1 + i * 0.1, -1.6), Vector3(2.4, 0.08, 0.9), PropModels.WOOD_LIGHT.darkened(i * 0.04))
		kit.sphere(Vector3(1.2, 0.0, 0.7), Vector3(0.6, 0.15, 0.4), Color("e0c89a"), 2, 6)
		return kit.commit())


## A pile of logs (along X), ends showing.
static func log_pile(rows := 3) -> Mesh:
	return cached("log_pile_%d" % rows, func() -> Mesh:
		var kit := MeshKit.new()
		for r in rows:
			var n := rows - r + 1
			for i in n:
				var z := (i - (n - 1) * 0.5) * 0.46
				var y := 0.22 + r * 0.38
				kit.rod(Vector3(-1.4, y, z), Vector3(1.4, y, z), 0.22, 0.22, 7, LOG)
				for s: float in [-1.0, 1.0]:
					kit.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(s * 1.41, y, z)))
					kit.cylinder(Vector3.ZERO, 0.01, 0.2, 0.2, 7, LOG_END)
					kit.pop()
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(s * 1.1, 0.5, (rows * 0.23 + 0.15)), Vector3(0.1, 1.0, 0.1), LOG_DARK)
			kit.box(Vector3(s * 1.1, 0.5, -(rows * 0.23 + 0.15)), Vector3(0.1, 1.0, 0.1), LOG_DARK)
		return kit.commit())


## Workbench with a vise, saw and hammer.
static func workbench() -> Mesh:
	return cached("workbench", func() -> Mesh:
		var kit := MeshKit.new()
		kit.box(Vector3(0, 0.88, 0), Vector3(2.2, 0.12, 0.9), PropModels.WOOD_LIGHT)
		for x: float in [-1.0, 1.0]:
			for z: float in [-0.35, 0.35]:
				kit.box(Vector3(x, 0.42, z), Vector3(0.1, 0.84, 0.1), PropModels.WOOD_DARK)
		kit.box(Vector3(0, 0.25, 0), Vector3(2.0, 0.06, 0.7), PropModels.WOOD)
		kit.box(Vector3(-0.8, 1.02, 0.42), Vector3(0.3, 0.16, 0.14), IRON)
		kit.box(Vector3(0.3, 0.96, 0.0), Vector3(0.7, 0.02, 0.14), Color("c8ccd0"))
		kit.box(Vector3(0.75, 0.97, 0.0), Vector3(0.18, 0.06, 0.08), PropModels.WOOD_DARK)
		kit.beam(Vector3(0.5, 0.96, -0.25), Vector3(0.9, 0.96, -0.3), Vector2(0.04, 0.04), PropModels.WOOD_DARK)
		kit.box(Vector3(0.92, 0.98, -0.3), Vector3(0.08, 0.1, 0.16), IRON)
		# Tool wall behind.
		kit.box(Vector3(0, 1.5, -0.48), Vector3(2.2, 1.1, 0.06), PropModels.WOOD)
		for i in 4:
			kit.beam(Vector3(-0.8 + i * 0.5, 1.2, -0.43), Vector3(-0.8 + i * 0.5, 1.8, -0.43), Vector2(0.04, 0.03), PropModels.WOOD_DARK)
			kit.box(Vector3(-0.8 + i * 0.5, 1.82, -0.42), Vector3(0.16, 0.1, 0.03), IRON)
		return kit.commit())


## Stone ring with crossed logs; the flames are a separate glowing mesh (campfire_flames).
static func campfire() -> Mesh:
	return cached("campfire", func() -> Mesh:
		var kit := MeshKit.new()
		for i in 9:
			var a := TAU * i / 9.0
			kit.sphere(Vector3(cos(a) * 0.75, 0.08, sin(a) * 0.75), Vector3(0.2, 0.14, 0.18), ROCK if i % 2 == 0 else ROCK_DARK, 2, 5)
		for i in 4:
			var a := TAU * i / 4.0 + 0.3
			kit.rod(Vector3(cos(a) * 0.55, 0.06, sin(a) * 0.55), Vector3(0, 0.38, 0), 0.07, 0.05, 5, LOG_DARK)
		kit.disc(Vector3(0, 0.03, 0), 0.55, 9, Color("2a2420"))
		return kit.commit())


static func campfire_flames() -> Mesh:
	return cached("flames", func() -> Mesh:
		var kit := MeshKit.new()
		kit.flame(Vector3(0, 0.06, 0), 0.95, 1.15, Color("ff9a30"))
		kit.flame(Vector3(0.2, 0.06, 0.12), 0.5, 0.65, Color("ff8a2a"))
		kit.flame(Vector3(-0.18, 0.06, -0.14), 0.5, 0.75, Color("ffb040"))
		return kit.commit())


## Chopping block (a stump) with an axe stuck in it and split logs around.
static func chopping_block() -> Mesh:
	return cached("chopping_block", func() -> Mesh:
		var kit := MeshKit.new()
		kit.add_mesh(chop_block(), Transform3D.IDENTITY)
		kit.add_mesh(PropModels.item("axe"), Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -0.9), Vector3(0.18, 1.0, 0.24)))
		for i in 5:
			var a := 0.6 + i * 0.5
			kit.push(Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 1.0, 0.1, sin(a) * 1.0)))
			kit.box(Vector3.ZERO, Vector3(0.45, 0.16, 0.16), LOG_END if i % 2 == 0 else LOG)
			kit.pop()
		return kit.commit())


## How long the ropes are from the beam to the middle of the axe throwers' target.
const AXE_ROPE := 1.72


## Half a log as it comes off the chopping block, standing on its end, the split face towards -X.
static func half_log(r := 0.17, h := 0.46) -> Mesh:
	return cached("half_log_%.2f_%.2f" % [r, h], func() -> Mesh:
		var kit := MeshKit.new()
		var n := 8
		var top := Vector3(0, h, 0)
		for i in n:
			var a0 := -PI / 2 + PI * i / n
			var a1 := -PI / 2 + PI * (i + 1) / n
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			kit.quad_n(d0 * r, d0 * r + top, d1 * r + top, d1 * r, d0, d0, d1, d1, LOG if i % 3 else LOG.darkened(0.15))
			kit.tri(top, d1 * r + top, d0 * r + top, LOG_END)
			kit.tri(Vector3.ZERO, d0 * r, d1 * r, LOG_END.darkened(0.1))
			for k in 2:      # year rings
				var q0 := lerpf(0.35, 0.68, k) * r
				kit.quad(top + d0 * q0 + Vector3(0, 0.002, 0), top + d1 * q0 + Vector3(0, 0.002, 0), top + d1 * (q0 + 0.012) + Vector3(0, 0.002, 0), top + d0 * (q0 + 0.012) + Vector3(0, 0.002, 0), LOG_END.darkened(0.2))
		var w := Vector3(0, 0, r)
		kit.quad(-w, w, w + top, -w + top, Color("eccd98"))
		for k in 3:      # its grain
			var z := (k - 1) * r * 0.55
			kit.quad(Vector3(-0.002, 0.02, z - 0.006), Vector3(-0.002, 0.02, z + 0.006), Vector3(-0.002, h - 0.02, z + 0.012), Vector3(-0.002, h - 0.02, z), Color("cfa768"))
		return kit.commit())


## The dwarves' smelting furnace, its mouth towards -X where the track ends: a stone tower with iron bands, embers in
## the arch, a chimney.
static func smelter() -> Mesh:
	return cached("smelter", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("masonry")
		kit.cylinder(Vector3(0, -0.4, 0), 0.9, 1.75, 1.7, 16, Color("8d8478"))
		kit.cylinder(Vector3(0, 0.5, 0), 2.6, 1.55, 1.05, 16, Color("a0664c"))
		kit.cylinder(Vector3(0, 3.1, 0), 1.3, 0.62, 0.5, 12, Color("8d8478"))
		kit.use("solid")
		kit.smooth = true
		for y: Array in [[0.9, 1.5], [1.9, 1.3], [2.9, 1.1]]:
			kit.torus(Vector3(0, y[0], 0), y[1], 0.05, 24, 6, IRON)
		kit.torus(Vector3(0, 4.4, 0), 0.52, 0.07, 16, 6, IRON)
		kit.smooth = false
		# The mouth: an arch of iron, embers behind it.
		for k in 9:
			var a0 := PI * k / 9
			var a1 := PI * (k + 1) / 9
			var c := Vector3(-1.62, 0.95, 0)
			var p0 := c + Vector3(0, sin(a0) * 0.72, cos(a0) * 0.72)
			var p1 := c + Vector3(0, sin(a1) * 0.72, cos(a1) * 0.72)
			kit.beam(p0, p1, Vector2(0.18, 0.3), IRON)
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(-1.62, 0.45, 0.72 * s), Vector3(0.3, 1.0, 0.18), IRON)
		kit.use("glow")
		var cc := Vector3(-1.56, 0.95, 0)
		for k in 9:
			var a0 := PI * k / 9
			var a1 := PI * (k + 1) / 9
			kit.tri(cc, cc + Vector3(0, sin(a1), cos(a1)) * 0.7, cc + Vector3(0, sin(a0), cos(a0)) * 0.7, Color("ff9a2a"))
			kit.tri(cc, cc + Vector3(0, sin(a0), cos(a0)) * 0.7, cc + Vector3(0, sin(a1), cos(a1)) * 0.7, Color("ff9a2a"))
		kit.quad(Vector3(-1.56, 0.0, 0.7), Vector3(-1.56, 0.95, 0.7), Vector3(-1.56, 0.95, -0.7), Vector3(-1.56, 0.0, -0.7), Color("ffb84a"))
		kit.quad(Vector3(-1.56, 0.0, -0.7), Vector3(-1.56, 0.95, -0.7), Vector3(-1.56, 0.95, 0.7), Vector3(-1.56, 0.0, 0.7), Color("ffb84a"))
		return kit.commit())


## The dump beside the mine: a heap of grey rock.
static func rubble_heap() -> Mesh:
	return cached("rubble_heap", func() -> Mesh:
		var kit := MeshKit.new()
		var cols := [ROCK, ROCK_DARK, Color("a39d91"), Color("b4aea2")]
		for i in 46:
			var a := i * 2.399
			var u := sqrt((i + 0.5) / 46.0)
			var r := u * 2.2
			var h := 1.15 * (1.0 - u * u)
			var s := 0.5 - 0.22 * u + 0.1 * ((i * 7) % 5) / 5.0
			kit.sphere(Vector3(cos(a) * r, h * 0.8, sin(a) * r), Vector3(s, s * 0.8, s), cols[i % 4], 3, 6, 0.3, i)
		return kit.commit())


## A signal beside a switch: a lever as tall as a dwarf with a red knob, the origin at its joint near the ground.
static func switch_lever() -> Mesh:
	return cached("switch_lever", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.rod(Vector3.ZERO, Vector3(0, 1.05, 0), 0.045, 0.035, 10, IRON.lightened(0.15))
		kit.sphere(Vector3(0, 1.1, 0), Vector3(0.09, 0.09, 0.09), Color("d8362a"), 8, 12)
		return kit.commit())


## Only the block, scarred on top: ChopGame splits its logs on it.
static func chop_block() -> Mesh:
	return cached("chop_block", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.cylinder(Vector3(0, -0.1, 0), 0.6, 0.41, 0.36, 16, LOG, true, LOG_END)
		kit.smooth = false
		for k in 6:
			var a := k * 1.9
			kit.quad(Vector3(cos(a) * 0.05 - 0.004, 0.502, sin(a) * 0.05), Vector3(cos(a) * 0.05 + 0.004, 0.502, sin(a) * 0.05),
				Vector3(cos(a) * 0.3 + 0.006, 0.502, sin(a) * 0.3), Vector3(cos(a) * 0.3 - 0.006, 0.502, sin(a) * 0.3), LOG_DARK)
		return kit.commit())


## The axe throwers' stand, facing +Z: a wall of logs with a chalk line down its middle, before it a frame of logs. The
## target itself (axe_disc) hangs in it at (0, 3.3, 0.18).
static func axe_stand() -> Mesh:
	return cached("axe_stand", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		for i in 8:
			var y := 0.2 + i * 0.3
			var col := LOG.lightened(0.04 * (i % 3)) if i % 2 == 0 else LOG.darkened(0.08)
			kit.rod(Vector3(-1.75, y, -0.3), Vector3(1.75, y, -0.3), 0.16, 0.155, 12, col, false)
			for s: float in [-1.0, 1.0]:
				kit.push(Transform3D(Basis(Vector3.BACK, -s * PI / 2), Vector3(s * 1.75, y, -0.3)))
				kit.disc(Vector3.ZERO, 0.158, 12, LOG_END)
				kit.disc(Vector3(0, 0.002, 0), 0.08, 10, LOG_END.darkened(0.12))
				kit.pop()
			# Chalk on every log.
			kit.smooth = false
			for k in 3:
				var a := -0.62 + k * 0.42
				var q0 := Vector3(0, sin(a) * 0.166, cos(a) * 0.166)
				var q1 := Vector3(0, sin(a + 0.42) * 0.166, cos(a + 0.42) * 0.166)
				var c := Vector3(0, y, -0.3)
				var w := Vector3(0.028, 0, 0)
				kit.quad(c + q0 - w, c + q0 + w, c + q1 + w, c + q1 - w, Color("f7f5ee"))
			kit.smooth = true
		for s: float in [-1.0, 1.0]:
			kit.rod(Vector3(s * 1.95, 0, 0.75), Vector3(s * 1.72, 3.42, 0.16), 0.1, 0.085, 10, LOG_DARK)
			kit.rod(Vector3(s * 1.95, 0, -0.75), Vector3(s * 1.72, 3.42, 0.1), 0.1, 0.085, 10, LOG_DARK)
			kit.rod(Vector3(s * 1.86, 1.2, 0.5), Vector3(s * 1.86, 1.2, -0.5), 0.05, 0.05, 8, LOG_DARK)
		kit.rod(Vector3(-2.05, 3.36, 0.14), Vector3(2.05, 3.36, 0.14), 0.095, 0.095, 12, LOG)
		return kit.commit())


## The target on its two ropes, the origin at the beam it hangs from.
static func axe_disc() -> Mesh:
	return cached("axe_disc", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		for s: float in [-1.0, 1.0]:
			kit.rod(Vector3(s * 0.34, 0.06, 0), Vector3(s * 0.5, -AXE_ROPE + 0.5, 0), 0.02, 0.02, 7, Color("c9a86a"))
			kit.torus(Vector3(s * 0.34, 0.06, 0), 0.05, 0.02, 10, 5, Color("c9a86a"))
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -AXE_ROPE, 0)))
		kit.cylinder(Vector3(0, -0.12, 0), 0.16, 0.72, 0.72, 32, Color("6b4326"), true, LOG_END)
		var rings := [Color("efe1c4"), Color("c0392b"), Color("efe1c4"), Color("2e6fb8"), Color("f2c230")]
		var radii := [0.66, 0.52, 0.39, 0.26, 0.13]
		for i in rings.size():
			kit.cylinder(Vector3(0, 0.03, 0), 0.014 + i * 0.003, radii[i], radii[i], 32, rings[i])
		kit.pop()
		return kit.commit())


## Hammock between two posts (along X).
static func hammock() -> Mesh:
	return cached("hammock", func() -> Mesh:
		var kit := MeshKit.new()
		for s: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(s * 1.6, 0, 0), 1.8, 0.1, 0.09, 6, LOG_DARK)
		var cloth := [Color("d0573f"), Color("f2d080")]
		var n := 8
		for i in n:
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var x0 := lerpf(-1.3, 1.3, t0)
			var x1 := lerpf(-1.3, 1.3, t1)
			var y0 := 1.25 - sin(PI * t0) * 0.55
			var y1 := 1.25 - sin(PI * t1) * 0.55
			kit.quad(Vector3(x0, y0, -0.4), Vector3(x0, y0, 0.4), Vector3(x1, y1, 0.4), Vector3(x1, y1, -0.4), cloth[i % 2])
			kit.quad(Vector3(x0, y0 - 0.02, 0.4), Vector3(x0, y0 - 0.02, -0.4), Vector3(x1, y1 - 0.02, -0.4), Vector3(x1, y1 - 0.02, 0.4), cloth[i % 2].darkened(0.2))
		for s: float in [-1.0, 1.0]:
			kit.beam(Vector3(s * 1.6, 1.55, 0), Vector3(s * 1.3, 1.25, 0), Vector2(0.03, 0.03), Color("d8c9a0"))
		return kit.commit())


## Storage chest with iron bands.
static func chest() -> Mesh:
	return cached("chest", func() -> Mesh:
		var kit := MeshKit.new()
		kit.box(Vector3(0, 0.35, 0), Vector3(1.2, 0.7, 0.7), PropModels.WOOD)
		kit.box(Vector3(0, 0.78, 0), Vector3(1.24, 0.16, 0.74), PropModels.WOOD_DARK)
		for x: float in [-0.4, 0.4]:
			kit.box(Vector3(x, 0.45, 0), Vector3(0.08, 0.9, 0.76), IRON)
		kit.box(Vector3(0, 0.62, 0.37), Vector3(0.14, 0.18, 0.04), Color("d8b040"))
		return kit.commit())


## Lumberjack's hut: small log cabin.
static func hut() -> Mesh:
	return cached("hut", func() -> Mesh:
		var kit := MeshKit.new()
		_log_walls(kit, 4.0, 3.2, 2.4)
		_gable(kit, 4.0, 3.2, 2.4, 1.4, ROOF_MOSS)
		kit.box(Vector3(0.6, 0.95, 1.63), Vector3(0.9, 1.9, 0.06), LOG_DARK)
		_window(kit, Vector3(-1.0, 1.4, 1.63), Vector2(0.6, 0.6))
		kit.box(Vector3(-1.4, 2.4, -0.6), Vector3(0.4, 1.6, 0.4), PropModels.STONE)
		return kit.commit())


## The dwarves' office: low stone hut with a turf roof, round door and round windows.
static func dwarf_office() -> Mesh:
	return cached("dwarf_office", func() -> Mesh:
		var kit := MeshKit.new()
		var w := 5.0
		var d := 4.0
		kit.box(Vector3(0, 1.1, 0), Vector3(w, 2.2, d), ROCK, ROCK_DARK)
		# Stone blocks pattern.
		for i in 6:
			for j in 3:
				var x := -w * 0.5 + 0.45 + i * 0.82 + (0.4 if j % 2 == 1 else 0.0)
				if x < w * 0.5 - 0.3:
					kit.box(Vector3(x, 0.35 + j * 0.7, d * 0.5 + 0.02), Vector3(0.7, 0.6, 0.03), ROCK.lightened(0.06 * ((i + j) % 3)))
		# Turf roof (rounded) with grass.
		kit.sphere(Vector3(0, 2.2, 0), Vector3(w * 0.62, 1.1, d * 0.66), Color("5f8a3c"), 3, 10, 0.06, 3, ROCK_DARK)
		# Round door (arched) and windows.
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.0, d * 0.5 + 0.03)))
		kit.cylinder(Vector3(0, 0, -0.85), 0.04, 0.7, 0.7, 12, Color("2e7d5b"))
		kit.pop()
		kit.box(Vector3(0, 0.42, d * 0.5 + 0.035), Vector3(1.4, 0.84, 0.04), Color("2e7d5b"))
		kit.box(Vector3(0.45, 0.8, d * 0.5 + 0.07), Vector3(0.1, 0.1, 0.04), Color("d8b040"))
		for x: float in [-1.7, 1.7]:
			kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 0.0, d * 0.5 + 0.02)))
			kit.cylinder(Vector3(0, 0, -1.3), 0.03, 0.38, 0.38, 10, LOG_DARK)
			kit.use("glow")
			kit.cylinder(Vector3(0, 0.03, -1.3), 0.02, 0.3, 0.3, 10, PropModels.GLASS_WARM.darkened(0.25))
			kit.use("solid")
			kit.pop()
		# Sign board on two posts.
		kit.box(Vector3(0, 2.75, d * 0.5 + 0.35), Vector3(3.2, 0.55, 0.08), Color("3e2a1a"))
		return kit.commit())


## Mine entrance: timber frame in front of a dark opening (front +Z), lanterns.
static func mine_portal() -> Mesh:
	return cached("mine_portal", func() -> Mesh:
		var kit := MeshKit.new()
		kit.box(Vector3(0, 1.6, -1.2), Vector3(3.4, 3.2, 2.4), Color("141210"))
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(s * 1.8, 1.7, 0), Vector3(0.4, 3.4, 0.4), LOG_DARK)
			kit.box(Vector3(s * 1.8, 1.7, -0.8), Vector3(0.36, 3.4, 0.36), LOG_DARK)
		kit.box(Vector3(0, 3.5, 0), Vector3(4.4, 0.45, 0.5), LOG)
		kit.box(Vector3(0, 3.5, -0.8), Vector3(4.2, 0.4, 0.4), LOG_DARK)
		# Rock collar around the frame.
		for i in 9:
			var a := PI * i / 8.0
			kit.sphere(Vector3(cos(a) * 2.8, 0.4 + sin(a) * 3.4, -0.5), Vector3(0.9, 0.8, 0.9), ROCK if i % 2 == 0 else ROCK_DARK, 2, 6, 0.15, i)
		# Crossed hammers sign and two lanterns.
		kit.box(Vector3(0, 4.1, 0.1), Vector3(1.6, 0.6, 0.08), Color("3e2a1a"))
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(s * 1.8, 2.7, 0.35), Vector3(0.22, 0.32, 0.22), IRON)
			kit.use("glow")
			kit.box(Vector3(s * 1.8, 2.7, 0.35), Vector3(0.16, 0.24, 0.24), FIRE)
			kit.use("solid")
		return kit.commit())


## Straight track piece along +Z of `length`: two rails on sleepers.
static func rails(length: float) -> Mesh:
	return cached("rails_%.2f" % length, func() -> Mesh:
		var kit := MeshKit.new()
		var n := maxi(1, int(length / 0.7))
		for i in n:
			kit.box(Vector3(0, 0.05, (i + 0.5) * length / n), Vector3(1.4, 0.1, 0.22), LOG_DARK)
		for s: float in [-0.45, 0.45]:
			kit.box(Vector3(s, 0.14, length * 0.5), Vector3(0.07, 0.08, length), Color("6a6a70"))
		return kit.commit())


## Mine cart (along Z) with an optional load: "ore", "rock", "gems" or "": an iron tub on spoked wheels.
static func mine_cart(load := "") -> Mesh:
	return cached("cart_" + load, func() -> Mesh:
		var kit := MeshKit.new()
		var tub := Color("7a5a40")
		var band := Color("4a4d54")
		# The tub: wider at the top, boards with iron bands.
		var lo := Vector3(0.42, 0.42, 0.62)
		var hi := Vector3(0.6, 1.08, 0.82)
		for s: float in [-1.0, 1.0]:
			var x0 := Vector3(lo.x * s, lo.y, 0)
			var x1 := Vector3(hi.x * s, hi.y, 0)
			var q := [x0 + Vector3(0, 0, -lo.z), x0 + Vector3(0, 0, lo.z), x1 + Vector3(0, 0, hi.z), x1 + Vector3(0, 0, -hi.z)]
			var e := [Vector3(-lo.x, lo.y, lo.z * s), Vector3(lo.x, lo.y, lo.z * s), Vector3(hi.x, hi.y, hi.z * s), Vector3(-hi.x, hi.y, hi.z * s)]
			if s < 0.0:
				q.reverse()
			else:
				q = [q[1], q[0], q[3], q[2]]
			if s < 0.0:
				e = [e[1], e[0], e[3], e[2]]
			else:
				pass
			if s < 0.0:
				q = [x0 + Vector3(0, 0, -lo.z), x0 + Vector3(0, 0, lo.z), x1 + Vector3(0, 0, hi.z), x1 + Vector3(0, 0, -hi.z)]
			kit.quad(q[0], q[1], q[2], q[3], tub if s > 0.0 else tub.darkened(0.06))
			kit.quad(e[0], e[1], e[2], e[3], tub.darkened(0.03))
			# Inside.
			kit.quad(q[3], q[2], q[1], q[0], Color("2f2722"))
			kit.quad(e[3], e[2], e[1], e[0], Color("2f2722"))
		kit.box(Vector3(0, 0.42, 0), Vector3(0.84, 0.06, 1.24), Color("2f2722"))
		for t: float in [0.0, 0.55, 1.0]:
			var x := lerpf(lo.x, hi.x, t) + 0.012
			var z := lerpf(lo.z, hi.z, t) + 0.012
			var y := lerpf(lo.y, hi.y, t)
			for s: float in [-1.0, 1.0]:
				kit.box(Vector3(x * s, y, 0), Vector3(0.035, 0.07, z * 2.0 + 0.035), band)
				kit.box(Vector3(0, y, z * s), Vector3(x * 2.0 + 0.035, 0.07, 0.035), band)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				kit.beam(Vector3(lo.x * sx + 0.01 * sx, lo.y, lo.z * sz), Vector3(hi.x * sx + 0.01 * sx, hi.y, hi.z * sz), Vector2(0.05, 0.05), band)
		kit.box(Vector3(0, 0.34, 0), Vector3(0.7, 0.1, 1.1), IRON)
		kit.smooth = true
		for sx: float in [-0.45, 0.45]:
			for sz: float in [-0.42, 0.42]:
				kit.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(sx, 0.24, sz)))
				kit.torus(Vector3.ZERO, 0.2, 0.04, 16, 6, Color("5a5e66"))
				kit.cylinder(Vector3(0, -0.04, 0), 0.08, 0.05, 0.05, 10, IRON)
				for k in 5:
					var a := TAU * k / 5
					kit.rod(Vector3.ZERO, Vector3(cos(a) * 0.19, 0, sin(a) * 0.19), 0.018, 0.018, 5, Color("5a5e66"))
				kit.pop()
		kit.smooth = false
		var cols := []
		match load:
			"ore": cols = [Color("c8642a"), Color("e08a3a"), Color("a84e22")]
			"rock": cols = [Color("9a968e"), Color("7d7a74"), Color("b8b4aa")]
			"gems": cols = [Color("3fc8f0"), Color("f0509a"), Color("a070f0")]
		if load == "gems":
			kit.use("glow")
		for i in (11 if cols.size() > 0 else 0):
			var a := i * 2.4
			var d := 0.0 if i == 0 else (0.22 if i < 5 else 0.42)
			var y := 1.2 if i == 0 else (1.12 if i < 5 else 1.0)
			if load == "gems":
				var c := Vector3(cos(a) * d * 0.85, y - 0.06, sin(a) * d * 1.35)
				kit.cylinder(c, 0.17, 0.11, 0.0, 5, cols[i % 3], false, Color(0, 0, 0, 0), a)
				kit.cylinder(c + Vector3(0, -0.1, 0), 0.1, 0.0001, 0.11, 5, (cols[i % 3] as Color).darkened(0.2), false, Color(0, 0, 0, 0), a)
			else:
				kit.sphere(Vector3(cos(a) * d * 0.85, y, sin(a) * d * 1.35), Vector3(0.2, 0.17, 0.2), cols[i % 3], 3, 6, 0.28, i + 3)
		return kit.commit())


## Small signal box on stilts with stairs and a big lever (front +Z).
static func switch_tower() -> Mesh:
	return cached("switch_tower", func() -> Mesh:
		var kit := MeshKit.new()
		for x: float in [-1.4, 1.4]:
			for z: float in [-1.2, 1.2]:
				kit.box(Vector3(x, 1.1, z), Vector3(0.22, 2.2, 0.22), LOG_DARK)
		kit.box(Vector3(0, 2.25, 0), Vector3(3.2, 0.15, 2.8), PropModels.WOOD)
		kit.translate(Vector3(0, 2.3, 0))
		kit.box(Vector3(0, 0.55, -1.2), Vector3(3.0, 1.1, 0.1), Color("c0392b"))
		for x: float in [-1.45, 1.45]:
			kit.box(Vector3(x, 0.55, 0), Vector3(0.1, 1.1, 2.5), Color("c0392b"))
		kit.box(Vector3(0, 0.45, 1.2), Vector3(3.0, 0.9, 0.1), Color("c0392b"))
		for x: float in [-1.45, 1.45]:
			for z: float in [-1.2, 1.2]:
				kit.box(Vector3(x, 1.4, z), Vector3(0.12, 0.8, 0.12), LOG_DARK)
		_gable(kit, 3.0, 2.6, 1.8, 0.9, ROOF, 0.3)
		kit.box(Vector3(0.6, 1.2, 0.6), Vector3(0.12, 0.6, 0.12), IRON)
		kit.box(Vector3(0.6, 1.55, 0.6), Vector3(0.18, 0.12, 0.18), Color("e8442e"))
		kit.pop()
		# Stairs on the side (+X).
		for i in 7:
			kit.box(Vector3(2.0, 0.15 + i * 0.32, 1.1 - i * 0.32), Vector3(0.8, 0.08, 0.32), PropModels.WOOD)
		kit.beam(Vector3(2.4, 0, 1.3), Vector3(2.4, 2.4, -1.0), Vector2(0.06, 0.06), LOG_DARK)
		return kit.commit())


## Quarry wall piece, `size` metres wide: stepped, cut stone terraces (front +Z).
static func rock_face(v: int, size: float) -> Mesh:
	return cached("rock_face_%d_%.1f" % [v, size], func() -> Mesh:
		var r := NatureModels.seeded_rng(v + 900)
		var kit := MeshKit.new()
		var steps := 3
		var y := 0.0
		for i in steps:
			var w := size * (1.0 - i * 0.18)
			var d := size * 0.55 * (1.0 - i * 0.22)
			var h := size * r.randf_range(0.18, 0.26)
			var poly := PackedVector2Array()
			for k in 7:
				var a := TAU * k / 7.0 + r.randf_range(-0.2, 0.2)
				poly.append(Vector2(cos(a) * w * 0.5, sin(a) * d * 0.5 - i * size * 0.08) * r.randf_range(0.85, 1.1))
			var col: Color = [ROCK, ROCK_DARK, Color("a39d91")][(i + v) % 3]
			kit.use("rock")
			kit.prism(poly, y - 0.2, y + h, col, col.lightened(0.12))
			y += h
		return kit.commit())


## Beehive: stacked wooden boxes on legs.
static func beehive() -> Mesh:
	return cached("beehive", func() -> Mesh:
		var kit := MeshKit.new()
		for x: float in [-0.3, 0.3]:
			kit.box(Vector3(x, 0.2, 0), Vector3(0.08, 0.4, 0.5), PropModels.WOOD_DARK)
		var cols := [Color("f2d080"), Color("e8b860"), Color("f2d080")]
		for i in 3:
			kit.box(Vector3(0, 0.55 + i * 0.32, 0), Vector3(0.75, 0.3, 0.6), cols[i])
		kit.box(Vector3(0, 1.55, 0), Vector3(0.85, 0.1, 0.7), ROOF)
		kit.box(Vector3(0, 0.45, 0.31), Vector3(0.3, 0.06, 0.02), Color("2a2420"))
		return kit.commit())


# --- Gathering spots -------------------------------------------------------------------

## A few fallen twigs lying on the ground.
static func twig_bundle() -> Mesh:
	return cached("twigs", func() -> Mesh:
		var kit := MeshKit.new()
		var r := NatureModels.seeded_rng(31)
		for i in 6:
			var a := r.randf() * TAU
			var l := r.randf_range(0.5, 0.9)
			var c := Vector3(r.randf_range(-0.3, 0.3), 0.05 + i * 0.02, r.randf_range(-0.3, 0.3))
			kit.rod(c - Vector3(cos(a), 0, sin(a)) * l * 0.5, c + Vector3(cos(a), 0, sin(a)) * l * 0.5, 0.03, 0.02, 4, LOG if i % 2 == 0 else LOG_DARK)
		return kit.commit())


## Loose field stones, small enough to pick up by hand.
static func pebbles() -> Mesh:
	return cached("pebbles", func() -> Mesh:
		var kit := MeshKit.new()
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			var s := 0.14 + 0.04 * (i % 3)
			kit.sphere(Vector3(cos(a) * 0.3, s * 0.5, sin(a) * 0.25), Vector3(s, s * 0.7, s * 0.85), ROCK if i % 2 == 0 else ROCK_DARK, 2, 5, 0.2, i)
		return kit.commit())


## Round berry bush (the berries are a separate mesh on its surface).
static func berry_bush() -> Mesh:
	return cached("berry_bush", func() -> Mesh:
		var kit := PlantKit.new("bush", 1700)
		kit.crown([[Vector3(0, 0.6, 0), Vector3(0.85, 0.6, 0.85)]], 0.62, "ovate", 1.9)
		return kit.commit())


## Berries on the surface of berry_bush(), hidden when picked.
static func berries() -> Mesh:
	return cached("berries", func() -> Mesh:
		var kit := MeshKit.new()
		var r := NatureModels.seeded_rng(41)
		for i in 30:
			var a := r.randf() * TAU
			var e := r.randf_range(-0.2, 1.1)    # elevation on the ellipsoid
			var p := Vector3(cos(a) * cos(e) * 0.95, 0.6 + sin(e) * 0.7, sin(a) * cos(e) * 0.95)
			kit.sphere(p, Vector3(0.07, 0.07, 0.07), Color("5a1f6e") if i % 3 else Color("c0303a"), 2, 4)
		return kit.commit())


## A little group of ceps.
static func ceps() -> Mesh:
	return cached("ceps", func() -> Mesh:
		var kit := MeshKit.new()
		for i in 3:
			var a := TAU * i / 3.0
			var s := 0.8 + 0.2 * i
			var c := Vector3(cos(a) * 0.25, 0, sin(a) * 0.25)
			kit.cylinder(c, 0.16 * s, 0.06 * s, 0.05 * s, 6, Color("efe2c4"))
			kit.sphere(c + Vector3(0, 0.17 * s, 0), Vector3(0.13, 0.07, 0.13) * s, Color("8a5a2a"), 3, 7, 0.0, 0, Color("e8d8a8"))
		return kit.commit())


## Apple tree for the orchard (fruit is a separate mesh).
static func apple_tree() -> Mesh:
	return NatureModels.tree("apple", 0)


static func apples() -> Mesh:
	return cached("apples", func() -> Mesh:
		var kit := MeshKit.new()
		var r := NatureModels.seeded_rng(51)
		for i in 16:
			var a := r.randf() * TAU
			var y := r.randf_range(2.0, 3.4)
			var k := 1.0 - absf(y - 2.7) / 1.3
			var d := 1.75 * sqrt(maxf(0.15, 1.0 - (y - 2.7) * (y - 2.7) / 1.7)) + 0.02
			kit.sphere(Vector3(cos(a) * d, y, sin(a) * d * 1.0), Vector3(0.11, 0.11, 0.11) * (0.9 + k * 0.1), Color("d23a2a"), 2, 5)
		return kit.commit())


## A quarry boulder that can be mined.
static func boulder(v: int) -> Mesh:
	return cached("boulder_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("rock")
		kit.sphere(Vector3(0, 0.45, 0), Vector3(0.9, 0.7, 0.8), ROCK if v % 2 == 0 else ROCK_DARK, 4, 9, 0.2, v + 3)
		kit.use("solid")
		# Rusty streaks hint at ore.
		if v % 3 == 0:
			for i in 3:
				kit.sphere(Vector3(-0.3 + i * 0.3, 0.6 + (i % 2) * 0.15, 0.62), Vector3(0.08, 0.06, 0.05), Color("b06a3a"), 2, 4)
		return kit.commit())


## Farm shop stall: table with an awning, crates of apples and jars (front +Z).
static func market_stall() -> Mesh:
	return cached("market_stall", func() -> Mesh:
		var kit := MeshKit.new()
		for x: float in [-1.4, 1.4]:
			for z: float in [-0.5, 0.5]:
				kit.box(Vector3(x, 1.1, z), Vector3(0.1, 2.2, 0.1), LOG_DARK)
		kit.box(Vector3(0, 0.85, 0.1), Vector3(3.0, 0.08, 1.1), PropModels.WOOD_LIGHT)
		kit.box(Vector3(0, 0.45, 0.62), Vector3(3.0, 0.8, 0.04), PropModels.WOOD)
		StallParts.awning(kit, 3.0, -0.6, 2.3, Color("3a8a4a"), Color("f4f0e0"), 1.45, 0.3)
		# Goods.
		kit.box(Vector3(-0.9, 1.0, 0.2), Vector3(0.6, 0.22, 0.45), PropModels.WOOD)
		for i in 6:
			kit.sphere(Vector3(-1.1 + (i % 3) * 0.2, 1.15, 0.05 + (i / 3) * 0.25), Vector3(0.08, 0.08, 0.08), Color("d23a2a"), 2, 5)
		for i in 4:
			kit.cylinder(Vector3(0.3 + i * 0.22, 0.89, 0.2), 0.16, 0.07, 0.07, 6, [Color("8a2a5a"), Color("f2b030")][i % 2], true, Color("e8e2d0"))
		kit.box(Vector3(1.2, 0.98, 0.0), Vector3(0.3, 0.2, 0.25), Color("d2a36c"))
		# Sign board on top, crates of apples and potatoes beside the counter.
		StallParts.sign_board(kit, Vector3(0, 2.55, 0.66), 1.8, 0.42, Color("3e2a1a"), Color("4e3a26"), PropModels.WOOD_LIGHT)
		StallParts.crate(kit, Vector3(-1.95, 0, 0.25), Vector3(0.55, 0.35, 0.45), PropModels.WOOD_LIGHT, [Color("d23a2a"), Color("e86a3a")])
		StallParts.crate(kit, Vector3(1.95, 0, 0.25), Vector3(0.55, 0.35, 0.45), PropModels.WOOD_LIGHT, [Color("c8a060"), Color("b08a50")])
		StallParts.crate(kit, Vector3(1.95, 0.35, 0.2), Vector3(0.45, 0.3, 0.38), PropModels.WOOD_LIGHT, [Color("6aa84a")])
		return kit.commit())


## A big cooking pot over a small fire (the dwarves' kitchen).
static func cooking_pot() -> Mesh:
	return cached("cooking_pot", func() -> Mesh:
		var kit := MeshKit.new()
		for s: float in [-1.0, 1.0]:
			kit.beam(Vector3(s * 0.7, 0, -0.3), Vector3(s * 0.45, 1.3, 0), Vector2(0.06, 0.06), LOG_DARK)
			kit.beam(Vector3(s * 0.7, 0, 0.3), Vector3(s * 0.45, 1.3, 0), Vector2(0.06, 0.06), LOG_DARK)
		kit.beam(Vector3(-0.55, 1.3, 0), Vector3(0.55, 1.3, 0), Vector2(0.05, 0.05), LOG_DARK)
		kit.cylinder(Vector3(0, 0.45, 0), 0.5, 0.32, 0.38, 10, Color("2a2a2e"), true, Color("8a5a2a"))
		kit.beam(Vector3(0, 0.95, 0), Vector3(0, 1.3, 0), Vector2(0.02, 0.02), IRON)
		kit.disc(Vector3(0, 0.03, 0), 0.45, 8, Color("2a2420"))
		kit.flame(Vector3(0, 0.03, 0), 0.6, 0.5, Color("ff9a30"))
		return kit.commit())


## A log to sit on (along X), seat height ~0.42.
static func log_seat() -> Mesh:
	return cached("log_seat", func() -> Mesh:
		var kit := MeshKit.new()
		kit.rod(Vector3(-1.0, 0.22, 0), Vector3(1.0, 0.22, 0), 0.24, 0.24, 8, LOG)
		for s: float in [-1.0, 1.0]:
			kit.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(s * 1.01, 0.22, 0)))
			kit.cylinder(Vector3.ZERO, 0.01, 0.22, 0.22, 8, LOG_END)
			kit.pop()
		kit.box(Vector3(0, 0.44, 0), Vector3(1.9, 0.04, 0.3), LOG_END.darkened(0.1))
		return kit.commit())
