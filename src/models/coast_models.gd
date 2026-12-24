class_name CoastModels
extends RefCounted
## Procedural models of the Möwenbucht (doc/moewenbucht.md): the boats, Strandkörbe and parasols,
## the lifeguard tower, the stands, the bandstand, the pirate ship, the lighthouse, the cutter,
## buoys, posts, fences, beach grass and the seals. Origins sit on the ground (boats on the
## water line); "front" faces +Z unless stated otherwise.

const WHITE := Color("f4f1ea")
const RED := Color("c8352e")
const BLUE := Color("2f6fb0")
const NAVY := Color("24365a")
const WOOD := Color("9a6a3e")
const WOOD_LIGHT := Color("c49a63")
const WOOD_DARK := Color("6a4a2e")
const DRIFT := Color("a8987e")       # weathered wood (groynes, boardwalks)
const DECK := Color("a8927a")        # the pier's and the jetty's planks
const WICKER := Color("d9bf8a")
const STONE := Color("9d968a")
const STONE_DARK := Color("7e786e")
const IRON := Color("2f3b33")
const GLASS := Color("ffe7a8")
## Stripes of the Strandkörbe and parasols.
## Where a boat's keel and floorboards lie relative to its origin (the origin sits 8 cm below the
## water line, World bobs it 3 cm): the floorboards stay above the water, the boat dry inside.
const BOAT_KEEL := {"rowboat": -0.06, "pedalo": -0.1}
const BOAT_SOLE := {"rowboat": 0.24, "pedalo": 0.26}
const OARLOCK_Z := -0.24        # the rower on the middle thwart (z 0.15) has the handles before them
const STRIPES := [Color("2f6fb0"), Color("c8352e"), Color("2e9a6a"), Color("e0a32e"), Color("7a4a9a")]


static func cached(key: String, builder: Callable) -> Mesh:
	return NatureModels.cached("coast_" + key, builder)


## A face a-b-c-d seen from the side `outward` points to (the kit wants them anticlockwise).
static func _face(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outward: Vector3) -> void:
	if (b - a).cross(c - a).dot(outward) >= 0.0:
		kit.quad(a, b, c, d, col)
	else:
		kit.quad(a, d, c, b, col)


## An open hull along z (stern at -length/2, bow at +length/2): outside `col`, inside `inner`,
## a white rubbing strake; y = 0 is the keel. `bow` < 1: a blunter bow (pedal boat), closed by a
## bow board like the transom. `sole` > 0: floorboards across the whole inside at that height,
## so the sea round the boat never shows inside the hull.
static func _hull(kit: MeshKit, length: float, beam: float, depth: float, col: Color, inner: Color, bow := 1.0, sole := 0.0, sole_col := WOOD) -> void:
	var n := 9
	var stations: Array = []
	for i in n:
		var t := float(i) / (n - 1)
		var z := lerpf(-length * 0.5, length * 0.5, t)
		var u := (t - 0.42) / 0.58
		var w := beam * 0.5 * sqrt(maxf(0.0, 1.0 - u * u * bow))
		if t < 0.42:
			w = beam * 0.5 * lerpf(0.72, 1.0, smoothstep(0.0, 0.42, t))
		w = maxf(w, 0.03)
		var bottom := 0.16 * pow(t, 3.0)
		var top := depth + 0.1 * pow(t, 2.0)
		stations.append([Vector3(-w, top, z), Vector3(-w * 0.72, bottom + 0.07, z), Vector3(0, bottom, z),
			Vector3(w * 0.72, bottom + 0.07, z), Vector3(w, top, z)])
	for i in n - 1:
		var s0: Array = stations[i]
		var s1: Array = stations[i + 1]
		for j in 4:
			var a: Vector3 = s0[j]
			var b: Vector3 = s0[j + 1]
			var c: Vector3 = s1[j + 1]
			var d: Vector3 = s1[j]
			var mid := (a + b + c + d) * 0.25
			var out := Vector3(mid.x, mid.y - depth * 0.6, 0)
			_face(kit, a, b, c, d, col, out)
			_face(kit, a, b, c, d, inner, -out)
		for side in [0, 4]:
			kit.beam(s0[side] + Vector3(0, 0.02, 0), s1[side] + Vector3(0, 0.02, 0), Vector2(0.06, 0.06), WHITE)
	# The transom at the stern and the bow board: closed ends, seen from outside and inside.
	for end: Array in [[stations[0], -1.0], [stations[n - 1], 1.0]]:
		var st: Array = end[0]
		var out := Vector3(0, 0, end[1])
		var c := Vector3(0, (st[0] as Vector3).y, (st[0] as Vector3).z)
		for j in 4:
			var a: Vector3 = st[j]
			var b: Vector3 = st[j + 1]
			if (b - a).cross(c - a).length_squared() < 1e-8:
				continue
			if (c - a).cross(b - a).dot(out) >= 0.0:
				kit.tri(a, c, b, col)
			else:
				kit.tri(a, b, c, col)
			if (b - a).cross(c - a).dot(-out) >= 0.0:
				kit.tri(a, b, c, inner)
			else:
				kit.tri(a, c, b, inner)
	if sole <= 0.0:
		return
	# Floorboards: at every station the hull's half width at the sole's height.
	for i in n - 1:
		var w0 := _half_width(stations[i], sole)
		var w1 := _half_width(stations[i + 1], sole)
		var z0: float = (stations[i][0] as Vector3).z
		var z1: float = (stations[i + 1][0] as Vector3).z
		if w0 <= 0.0 and w1 <= 0.0:
			continue
		kit.quad(Vector3(-w0, sole, z0), Vector3(-w1, sole, z1), Vector3(w1, sole, z1), Vector3(w0, sole, z0), sole_col)   # seen from above
	for k in 5:
		kit.box(Vector3(-0.3 + k * 0.15, sole + 0.005, -length * 0.08), Vector3(0.015, 0.01, length * 0.6), sole_col.darkened(0.25))


## Half the width of a hull station (left top, left low, keel, right low, right top) at height y.
static func _half_width(st: Array, y: float) -> float:
	for j in [2, 3]:
		var a: Vector3 = st[j]
		var b: Vector3 = st[j + 1]
		if y >= a.y and y <= b.y and b.y > a.y:
			return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return (st[4] as Vector3).x if y > (st[4] as Vector3).y else 0.0


## The boats: "rowboat" (wooden, two thwarts, the oarlocks; the oars are boat_parts) and
## "pedalo" (a white swan with two seats and the paddle wheel's box). The water line is y = 0.
static func boat(kind: String, col: Color) -> Mesh:
	return cached("boat_%s_%s" % [kind, col.to_html(false)], func() -> Mesh:
		var kit := MeshKit.new()
		if kind == "rowboat":
			kit.translate(Vector3(0, BOAT_KEEL[kind], 0))
			_hull(kit, 3.4, 1.3, 0.62, col, WOOD_LIGHT, 1.0, BOAT_SOLE[kind], WOOD)
			for thwart: Array in [[-0.95, 1.0], [0.15, 1.16], [-1.42, 0.82]]:   # as wide as the hull there
				kit.box(Vector3(0, 0.46, thwart[0]), Vector3(thwart[1], 0.05, 0.26), WOOD_DARK)
			for side: float in [-1.0, 1.0]:
				kit.cylinder(Vector3(side * 0.63, 0.62, OARLOCK_Z), 0.12, 0.025, 0.025, 4, IRON)
			kit.pop()
		else:
			kit.translate(Vector3(0, BOAT_KEEL[kind], 0))
			_hull(kit, 2.7, 1.6, 0.6, WHITE, Color("dfe8ee"), 0.6, BOAT_SOLE[kind], Color("c9d6de"))
			# Seats side by side, the paddle wheel's box at the stern.
			for side: float in [-0.34, 0.34]:
				kit.box(Vector3(side, 0.42, -0.25), Vector3(0.5, 0.08, 0.45), Color("3a7ab8"))
				kit.box(Vector3(side, 0.7, -0.5), Vector3(0.5, 0.5, 0.08), Color("3a7ab8"))
			kit.box(Vector3(0, 0.55, -1.0), Vector3(0.5, 0.5, 0.55), WHITE)
			# The swan's neck and head at the bow.
			kit.smooth = true
			kit.detail = 1.7
			var neck: Array[Vector3] = [Vector3(0, 0.45, 0.98), Vector3(0, 0.72, 1.16), Vector3(0, 0.98, 1.22), Vector3(0, 1.22, 1.15), Vector3(0, 1.42, 1.1), Vector3(0, 1.57, 1.18)]
			for i in neck.size() - 1:
				kit.rod(neck[i], neck[i + 1], 0.17 - i * 0.018, 0.152 - i * 0.018, 8, WHITE, false)
				kit.sphere(neck[i + 1], Vector3.ONE * (0.152 - i * 0.018), WHITE, 4, 8)
			kit.sphere(Vector3(0, 1.6, 1.27), Vector3(0.12, 0.115, 0.17), WHITE, 5, 9)
			kit.sphere(Vector3(0, 1.575, 1.42), Vector3(0.06, 0.05, 0.07), Color("22242a"), 4, 7)
			kit.rod(Vector3(0, 1.57, 1.42), Vector3(0, 1.52, 1.62), 0.052, 0.022, 7, Color("f08a28"))
			for side: float in [-1.0, 1.0]:
				kit.sphere(Vector3(side * 0.095, 1.64, 1.33), Vector3(0.022, 0.026, 0.022), Color("16161a"), 4, 7)
				# Folded wings along the sides: three rows of feathers.
				for row in 3:
					kit.push(Transform3D(Basis.from_euler(Vector3(0.1 + row * 0.05, side * 0.06, 0)), Vector3(side * (0.79 - row * 0.012), 0.52 + row * 0.12, -0.02 - row * 0.1)))
					kit.sphere(Vector3.ZERO, Vector3(0.055, 0.13, 0.78 - row * 0.1), WHITE if row % 2 == 0 else Color("e6ebef"), 5, 9)
					kit.pop()
			kit.smooth = false
			kit.detail = 1.0
			kit.pop()
		return kit.commit())


## The moving parts of a boat as children of `boat` (oars of a rowing boat, the paddle wheel of
## a pedal boat); move_boat_parts animates them.
static func boat_parts(boat: Node3D, kind: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if kind == "rowboat":
		for side: float in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.63, 0.62, OARLOCK_Z)
			var mi := MeshInstance3D.new()
			mi.mesh = oar()
			mi.rotation.y = 0.0 if side > 0 else PI
			pivot.add_child(mi)
			pivot.set_meta("side", side)
			boat.add_child(pivot)
			out.append(pivot)
	elif kind == "pedalo":
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 0.24, -1.3)
		var mi := MeshInstance3D.new()
		mi.mesh = paddle_wheel()
		wheel.add_child(mi)
		boat.add_child(wheel)
		out.append(wheel)
	return out


static func move_boat_parts(parts: Array[Node3D], kind: String, stroke: float, active: bool) -> void:
	if kind == "rowboat":
		for p in parts:
			var side: float = p.get_meta("side")
			var sweep := sin(stroke) * 0.55 if active else 0.0
			var lift := (cos(stroke) * 0.18 + 0.05) if active else 0.22
			p.rotation = Vector3(0, -sweep * side, -lift * side)
	elif not parts.is_empty():
		parts[0].rotation.x = stroke * 2.0


## An oar from its oarlock outwards along +x: the loom, the blade.
static func oar() -> Mesh:
	return cached("oar", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.rod(Vector3(-0.56, 0.05, 0), Vector3(1.4, -0.25, 0), 0.028, 0.025, 7, WOOD_LIGHT)
		kit.rod(Vector3(-0.57, 0.052, 0), Vector3(-0.42, 0.03, 0), 0.034, 0.034, 7, WOOD_DARK)
		kit.push(Transform3D(Basis(Vector3.FORWARD, 0.14), Vector3(1.7, -0.3, 0)))
		kit.box(Vector3.ZERO, Vector3(0.6, 0.02, 0.16), WOOD_LIGHT)
		kit.pop()
		return kit.commit())


## A pedal boat's paddle wheel (axis along x).
static func paddle_wheel() -> Mesh:
	return cached("paddle_wheel", func() -> Mesh:
		var kit := MeshKit.new()
		kit.rod(Vector3(-0.25, 0, 0), Vector3(0.25, 0, 0), 0.05, 0.05, 6, IRON)
		for k in 6:
			var a := TAU * k / 6.0
			kit.push(Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO))
			kit.box(Vector3(0, 0.22, 0), Vector3(0.4, 0.26, 0.03), Color("3a7ab8"))
			kit.pop()
		return kit.commit())


## A Strandkorb: a wicker basket for two with a rounded hood, striped cushions inside and a
## striped valance along the hood's edge (seen from behind too); seats face +Z at 0.45 m.
static func strandkorb(v: int) -> Mesh:
	return cached("strandkorb_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var stripe: Color = STRIPES[v % STRIPES.size()]
		var wicker := Color("e6d3a3")
		var weave := Color("c9b07a")
		# Base with the footrest drawers, back and sides, the weave's lines.
		kit.box(Vector3(0, 0.22, 0.02), Vector3(1.34, 0.44, 0.86), wicker)
		kit.box(Vector3(0, 0.22, 0.46), Vector3(1.1, 0.3, 0.04), weave)
		kit.box(Vector3(0, 0.85, -0.38), Vector3(1.34, 0.84, 0.12), wicker)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(side * 0.62, 0.85, -0.02), Vector3(0.1, 0.84, 0.76), wicker)
			kit.box(Vector3(side * 0.62, 0.7, 0.3), Vector3(0.14, 0.06, 0.3), WOOD_LIGHT)
		for k in 9:
			var y := 0.1 + k * 0.13
			kit.box(Vector3(0, y, -0.445), Vector3(1.35, 0.025, 0.01), weave)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * 0.675, y, -0.02), Vector3(0.01, 0.025, 0.78), weave)
		# The hood: an arc from the back over the seats, wicker outside, the lining inside.
		var segs := 8
		var c := Vector3(0, 1.27, -0.02)
		var r := 0.44
		for k in segs:
			var a0 := PI - PI * k / segs
			var a1 := PI - PI * (k + 1) / segs
			var p0 := c + Vector3(0, sin(a0) * r, cos(a0) * r)
			var p1 := c + Vector3(0, sin(a1) * r, cos(a1) * r)
			var mid := (p0 + p1) * 0.5
			var len := p0.distance_to(p1) + 0.03
			kit.push(Transform3D(Basis(Vector3.RIGHT, -(a0 + a1) * 0.5 + PI / 2), mid))
			kit.box(Vector3.ZERO, Vector3(1.34, 0.07, len), wicker if k % 2 == 0 else weave.lightened(0.15))
			kit.box(Vector3(0, -0.045, 0), Vector3(1.2, 0.02, len), stripe if k % 2 == 0 else WHITE)
			kit.pop()
		# The hood's sides: half discs.
		for side: float in [-1.0, 1.0]:
			var o := c + Vector3(side * 0.66, 0, 0)
			for k in segs:
				var a0 := PI - PI * k / segs
				var a1 := PI - PI * (k + 1) / segs
				var q0 := o + Vector3(0, sin(a0) * r, cos(a0) * r)
				var q1 := o + Vector3(0, sin(a1) * r, cos(a1) * r)
				if (q0 - o).cross(q1 - o).x * side >= 0.0:
					kit.tri(o, q0, q1, weave)
				else:
					kit.tri(o, q1, q0, weave)
		# The striped valance along the hood's front edge.
		for k in 6:
			kit.box(Vector3(-0.56 + k * 0.224, 1.2, 0.43), Vector3(0.224, 0.14, 0.03), stripe if k % 2 == 0 else WHITE)
		# Cushions: seat and back, striped.
		kit.box(Vector3(0, 0.47, 0.06), Vector3(1.16, 0.07, 0.66), stripe)
		for k in 5:
			kit.box(Vector3(-0.464 + k * 0.232, 0.88, -0.315), Vector3(0.232, 0.74, 0.03), stripe if k % 2 == 0 else WHITE)
		return kit.commit())


## A beach parasol, striped.
static func parasol(v: int) -> Mesh:
	return cached("parasol_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var col: Color = STRIPES[(v + 2) % STRIPES.size()]
		kit.cylinder(Vector3(0, -0.3, 0), 2.6, 0.03, 0.03, 5, WHITE)
		for k in 8:
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			var top := Vector3(0, 2.35, 0)
			var e0 := Vector3(cos(a0) * 1.3, 1.95, sin(a0) * 1.3)
			var e1 := Vector3(cos(a1) * 1.3, 1.95, sin(a1) * 1.3)
			var c := col if k % 2 == 0 else WHITE
			kit.tri(top, e1, e0, c)
			kit.tri(top, e0, e1, c.darkened(0.15))
		return kit.commit())


## A towel lying on the sand.
static func towel(v: int) -> Mesh:
	return cached("towel_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var col: Color = STRIPES[(v + 1) % STRIPES.size()]
		for k in 4:
			kit.box(Vector3(0, 0.01, -0.75 + k * 0.5 + 0.25), Vector3(0.8, 0.02, 0.5), col if k % 2 == 0 else WHITE)
		return kit.commit())


## The lifeguard tower: a hut on stilts with a ladder, a flag and a lifebuoy (front +Z, the sea).
static func lifeguard_tower() -> Mesh:
	return cached("lifeguard_tower", func() -> Mesh:
		var kit := MeshKit.new()
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				kit.beam(Vector3(x * 1.25, -0.4, z * 1.25), Vector3(x * 1.0, 2.6, z * 1.0), Vector2(0.14, 0.14), WOOD)
		kit.box(Vector3(0, 2.65, 0.2), Vector3(2.8, 0.12, 2.8), WOOD_DARK)
		kit.box(Vector3(0, 3.6, -0.7), Vector3(2.3, 1.8, 1.0), WHITE)
		for x: float in [-1.1, 1.1]:
			kit.box(Vector3(x, 3.6, 0.1), Vector3(0.08, 1.8, 2.4), WHITE)
		kit.box(Vector3(0, 3.0, 1.35), Vector3(2.3, 0.6, 0.06), RED)
		kit.prism(PackedVector2Array([Vector2(-1.5, -1.4), Vector2(1.5, -1.4), Vector2(1.5, 1.7), Vector2(-1.5, 1.7)]), 4.5, 4.65, RED)
		# Ladder down to the beach at the front.
		for x: float in [-0.35, 0.35]:
			kit.beam(Vector3(x, -0.2, 2.9), Vector3(x, 2.7, 1.4), Vector2(0.07, 0.07), WOOD)
		for k in 6:
			var t := (k + 0.5) / 6.0
			kit.box(Vector3(0, lerpf(-0.2, 2.7, t), lerpf(2.9, 1.4, t)), Vector3(0.7, 0.04, 0.12), WOOD_LIGHT)
		kit.cylinder(Vector3(1.3, 4.6, -1.3), 2.0, 0.035, 0.03, 5, WHITE)
		kit.box(Vector3(1.6, 6.3, -1.3), Vector3(0.6, 0.4, 0.02), Color("e8c02e"))
		kit.box(Vector3(1.6, 6.3, -1.29), Vector3(0.6, 0.13, 0.02), RED)
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.8, 3.4, 1.42)))
		kit.torus(Vector3.ZERO, 0.28, 0.07, 12, 4, Color("f06a2a"))
		kit.pop()
		return kit.commit())


## Where a stand's name board hangs (its middle; CoastBuilder puts the letters in front of it
## and behind it).
const STAND_SIGN := Vector3(0, 3.2, 1.32)
const STAND_SIGN_DEPTH := 0.08
## Where a stand's pavement sign stands (an obstacle of its own).
const STAND_A_FRAME := Vector2(-2.3, 1.8)


## A seaside stand (StallParts, the Kirmes booths' detail): a beach hut of painted boards in a
## light `col` with white corner posts and a gabled roof, a counter with framed panels, a
## scalloped striped awning with lights under its edge, the name board (letters by the builder),
## pennants along the eaves, a big sign on the ridge and goods for its `kind` ("fish", "ice",
## "kiosk", "souvenirs", "rental") on the counter, the shelves and outside. `far`: only the shape
## (the backdrop's stand-in). Front +Z; the vendor stands inside.
## `bare`: without its goods (stand_goods).
static func beach_stand(kind: String, col: Color, far := false, bare := false) -> Mesh:
	return cached("beach_stand_%s_%s_%s_%s" % [kind, col.to_html(false), far, bare], func() -> Mesh:
		var kit := MeshKit.new()
		var wall := col.lightened(0.72)
		var trim := WHITE
		var roof := col.darkened(0.35)
		kit.box(Vector3(0, 0.04, 0), Vector3(3.8, 0.08, 2.8), WOOD_DARK)
		StallParts.siding(kit, Vector3(0, 1.4, -1.25), Vector2(3.6, 2.7), wall)
		for sx: float in [-1.0, 1.0]:
			kit.push(Transform3D(Basis(Vector3.UP, sx * PI / 2), Vector3(sx * 1.76, 0, 0)))
			StallParts.siding(kit, Vector3(0, 1.4, 0), Vector2(2.5, 2.7), wall)
			kit.pop()
			for z: float in [-1.28, 1.28]:
				kit.box(Vector3(sx * 1.78, 1.4, z), Vector3(0.14, 2.8, 0.14), trim)
		kit.box(Vector3(0, 2.68, 1.28), Vector3(3.6, 0.2, 0.12), trim)
		StallParts.counter(kit, 3.4, 1.34, 1.1, col, WOOD_LIGHT, trim, wall)
		# The gabled roof (ridge along x), white bargeboards, gables in the wall's colour.
		var run := 1.6
		var rise := 0.72
		var slope := Vector2(run, rise).length()
		var ang := atan2(rise, run)
		for sz: float in [1.0, -1.0]:
			kit.push(Transform3D(Basis(Vector3.RIGHT, sz * ang), Vector3(0, 2.8 + rise * 0.5, sz * run * 0.5)))
			kit.box(Vector3.ZERO, Vector3(4.1, 0.07, slope + 0.1), roof)
			for k in 4:
				kit.box(Vector3(0, 0.04, -slope * 0.5 + (k + 0.6) * slope / 4.2), Vector3(4.1, 0.02, 0.03), roof.darkened(0.2))
			kit.pop()
		for sx: float in [-1.0, 1.0]:
			for sz: float in [1.0, -1.0]:
				kit.beam(Vector3(sx * 2.06, 2.76, sz * (run + 0.06)), Vector3(sx * 2.06, 2.8 + rise + 0.04, 0), Vector2(0.06, 0.16), trim)
			# The gable, seen from outside.
			var gx := sx * 1.77
			var a := Vector3(gx, 2.79, 1.3)
			var b := Vector3(gx, 2.79, -1.3)
			if sx > 0:
				kit.tri(a, b, Vector3(gx, 2.8 + rise * 0.98, 0), wall)
			else:
				kit.tri(b, a, Vector3(gx, 2.8 + rise * 0.98, 0), wall)
		StallParts.sign_board(kit, STAND_SIGN, 3.0, 0.62, col.darkened(0.25), col.darkened(0.05), trim, not far, false)
		if far:
			StallParts.awning(kit, 3.6, 1.32, 2.62, col)
			return kit.commit()
		var edge := StallParts.awning(kit, 3.6, 1.32, 2.62, col, WHITE, 1.05, 0.48, true)
		StallParts.string_lights(kit, Vector3(-1.7, edge.x, edge.y), Vector3(1.7, edge.x, edge.y), 8, 0.06, true)
		for sx: float in [-1.0, 1.0]:
			StallParts.bunting(kit, Vector3(sx * 2.06, 2.78, 1.62), Vector3(sx * 2.06, 2.78, -1.62), 6, 0.18, StallParts.GAY, true)
		StallParts.topper(kit, _topper_of(kind), Vector3(1.15, 3.62, -0.05), 0.9, col)
		StallParts.a_frame(kit, Vector3(STAND_A_FRAME.x, 0, STAND_A_FRAME.y), WOOD_DARK, kind.length())
		if not bare:
			_stand_goods(kit, kind, col)
		return kit.commit())


static func stand_goods(kind: String, col: Color) -> Mesh:
	return cached("stand_goods_%s_%s" % [kind, col.to_html(false)], func() -> Mesh:
		var kit := MeshKit.new()
		_stand_goods(kit, kind, col)
		return kit.commit())


static func _topper_of(kind: String) -> String:
	return {"fish": "fish", "ice": "ice_cone", "kiosk": "beach_ball", "souvenirs": "shell", "rental": "wheel"}.get(kind, "star")


## The goods of a stand: on the counter, on the back wall's shelves, on the side walls and beside it.
static func _stand_goods(kit: MeshKit, kind: String, col: Color) -> void:
	var top := 1.16
	match kind:
		"fish":
			# Fish on ice, a basket of rolls, pickles on the shelves, a crate and a barrel outside.
			kit.box(Vector3(-0.7, top + 0.04, 1.42), Vector3(1.4, 0.08, 0.36), Color("dfeef4"))
			for k in 6:
				var c: Color = [Color("a9b8c4"), Color("c99a8a"), Color("8fa0aa")][k % 3]
				kit.sphere(Vector3(-1.25 + k * 0.22, top + 0.12, 1.42), Vector3(0.05, 0.035, 0.14), c, 2, 5)
			kit.cylinder(Vector3(0.6, top, 1.42), 0.12, 0.2, 0.24, 8, WICKER)
			for k in 5:
				kit.sphere(Vector3(0.48 + (k % 3) * 0.12, top + 0.15, 1.36 + (k / 3) * 0.12), Vector3(0.08, 0.05, 0.06), Color("d9a35c"), 2, 5)
			StallParts.shelves(kit, Vector3(0, 0, -1.08), 3.2, 2, "jars", 1.3, 0.5)
			StallParts.crate(kit, Vector3(2.3, 0, 0.6), Vector3(0.6, 0.35, 0.45), WOOD_LIGHT, [Color("a9b8c4"), Color("dfeef4")])
			StallParts.barrel(kit, Vector3(2.3, 0, -0.3), 0.8, 0.28)
			_side_menu(kit, 1.0, 5)
		"ice":
			# A glass case with the tubs, a stack of cones, wafers on the shelves, a freezer outside.
			kit.box(Vector3(-0.4, top + 0.05, 1.42), Vector3(2.0, 0.1, 0.4), Color("e8eef0"))
			for k in 8:
				kit.box(Vector3(-1.27 + k * 0.25, top + 0.13, 1.42), Vector3(0.2, 0.06, 0.3),
					[Color("f7c6d9"), Color("fff3c0"), Color("6b3e26"), Color("9fe0a0"), Color("f0a050"), Color("b0d8f0"), Color("e05a6a"), Color("f4f0e6")][k])
			kit.box(Vector3(-0.4, top + 0.3, 1.32), Vector3(2.0, 0.34, 0.02), Color("cfe6ee"))
			kit.box(Vector3(-0.4, top + 0.48, 1.42), Vector3(2.0, 0.02, 0.22), Color("cfe6ee"))
			for k in 4:
				kit.cylinder(Vector3(0.95, top + k * 0.06, 1.42), 0.22, 0.0, 0.07, 6, Color("d9a35c"))
			StallParts.shelves(kit, Vector3(0, 0, -1.08), 3.2, 2, "boxes", 1.3, 0.5, 2)
			kit.box(Vector3(2.3, 0.45, 0.5), Vector3(0.6, 0.9, 0.9), WHITE)
			kit.box(Vector3(2.3, 0.93, 0.5), Vector3(0.62, 0.06, 0.92), col)
			kit.box(Vector3(2.61, 0.55, 0.5), Vector3(0.02, 0.4, 0.6), col)
			_side_menu(kit, 1.0, 6)
		"kiosk":
			# Sweets in jars, newspapers, drinks; outside swim rings, buckets and spades, a fridge.
			StallParts.jars(kit, Vector3(-1.4, top, 1.42), 5)
			for k in 3:
				kit.box(Vector3(0.6 + k * 0.32, top + 0.03 + k * 0.01, 1.42), Vector3(0.28, 0.06, 0.36), [WHITE, Color("eaeaea"), Color("d8c9a0")][k])
			StallParts.shelves(kit, Vector3(0, 0, -1.08), 3.2, 3, "bottles", 1.2, 0.45)
			kit.box(Vector3(2.3, 0.8, 0.6), Vector3(0.6, 1.6, 0.6), Color("d0352b"))
			kit.box(Vector3(2.61, 0.9, 0.6), Vector3(0.02, 1.1, 0.45), Color("9fd3e8"))
			kit.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-1.84, 0, 0)))
			kit.rod(Vector3(-0.9, 2.3, 0.12), Vector3(0.9, 2.3, 0.12), 0.02, 0.02, 4, IRON)
			for k in 3:
				kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.6 + k * 0.6, 1.95, 0.16)))
				kit.torus(Vector3.ZERO, 0.24, 0.08, 10, 5, [Color("f2c230"), Color("e07aa8"), Color("4ab0e0")][k])
				kit.pop()
			kit.pop()
			for k in 3:
				var bp := Vector3(-2.25, 0, -0.6 + k * 0.45)
				kit.cylinder(bp, 0.24, 0.12, 0.15, 7, [Color("d8402e"), Color("2f6fb0"), Color("2e9a6a")][k], true, Color("1a1a1a"))
				kit.rod(bp + Vector3(0.05, 0.15, 0), bp + Vector3(0.15, 0.55, 0.05), 0.015, 0.015, 3, Color("f2c230"))
			_side_menu(kit, 1.0, 4)
		"souvenirs":
			# Shell chains under the awning, little lighthouses and shells, a postcard rack, hats.
			for k in 7:
				var x := -1.5 + k * 0.5
				kit.rod(Vector3(x, 2.55, 1.45), Vector3(x, 1.95, 1.45), 0.008, 0.008, 3, Color("d8c9a0"))
				for j in 4:
					kit.sphere(Vector3(x, 2.45 - j * 0.15, 1.45), Vector3(0.04, 0.04, 0.03), [Color("f2c8a8"), WHITE, Color("e8b0b0")][(j + k) % 3], 2, 4)
			for k in 4:
				var lp := Vector3(-1.3 + k * 0.35, top, 1.42)
				for j in 4:
					kit.cylinder(lp + Vector3(0, j * 0.07, 0), 0.07, 0.07 - j * 0.008, 0.065 - j * 0.008, 6, RED if j % 2 == 0 else WHITE)
				kit.cylinder(lp + Vector3(0, 0.28, 0), 0.06, 0.04, 0.0, 6, RED)
			for k in 5:
				kit.sphere(Vector3(0.4 + k * 0.22, top + 0.04, 1.42), Vector3(0.08, 0.04, 0.07), [Color("f2c8a8"), Color("e0d0b8"), Color("d89a8a")][k % 3], 2, 5)
			StallParts.shelves(kit, Vector3(0, 0, -1.08), 3.2, 2, "boxes", 1.3, 0.5, 4)
			# A postcard rack beside the stand.
			var rp := Vector3(2.3, 0, 0.5)
			kit.rod(rp, rp + Vector3(0, 1.6, 0), 0.025, 0.025, 4, IRON)
			for j in 4:
				for k in 4:
					var a := TAU * k / 4.0
					kit.push(Transform3D(Basis(Vector3.UP, a), rp + Vector3(0, 0.55 + j * 0.28, 0)))
					kit.box(Vector3(0, 0, 0.1), Vector3(0.16, 0.22, 0.01), StallParts.GAY[(j + k) % StallParts.GAY.size()].lightened(0.3))
					kit.pop()
			# Captain's hats on the left wall's shelf.
			kit.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-1.84, 0, 0)))
			kit.box(Vector3(0, 1.6, 0.14), Vector3(1.6, 0.04, 0.22), WOOD_DARK)
			for k in 3:
				kit.cylinder(Vector3(-0.5 + k * 0.5, 1.62, 0.16), 0.1, 0.14, 0.16, 8, WHITE)
				kit.cylinder(Vector3(-0.5 + k * 0.5, 1.62, 0.16), 0.03, 0.14, 0.14, 8, NAVY)
			kit.pop()
		"rental":
			# Lifebuoys and crossed oars on the walls, life jackets, a price board for the boats.
			for sx: float in [-1.0, 1.0]:
				kit.push(Transform3D(Basis(Vector3.UP, sx * PI / 2), Vector3(sx * 1.84, 0, 0)))
				kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.5, 1.6, 0.1)))
				kit.torus(Vector3.ZERO, 0.3, 0.09, 12, 5, RED)
				for k in 4:
					var a := TAU * k / 4.0 + PI / 4
					kit.box(Vector3(cos(a) * 0.3, 0, sin(a) * 0.3), Vector3(0.12, 0.19, 0.12), WHITE)
				kit.pop()
				kit.beam(Vector3(0.25, 1.0, 0.12), Vector3(0.95, 2.2, 0.12), Vector2(0.05, 0.03), WOOD_LIGHT)
				kit.beam(Vector3(0.95, 1.0, 0.13), Vector3(0.25, 2.2, 0.13), Vector2(0.05, 0.03), WOOD_LIGHT)
				for e: Vector3 in [Vector3(0.95, 2.2, 0.12), Vector3(0.25, 2.2, 0.13)]:
					kit.box(e + Vector3(0, 0.2, 0), Vector3(0.14, 0.4, 0.02), WOOD_LIGHT)
				kit.pop()
			for k in 3:
				kit.box(Vector3(-1.2 + k * 0.3, top + 0.08 + k * 0.02, 1.42), Vector3(0.26, 0.16, 0.34), Color("f08a2e"))
			kit.box(Vector3(0.6, top + 0.12, 1.42), Vector3(0.9, 0.04, 0.3), WOOD_LIGHT)
			StallParts.shelves(kit, Vector3(0, 0, -1.08), 3.2, 2, "boxes", 1.3, 0.5, 1)
			StallParts.menu_board(kit, Vector3(1.1, 1.85, -1.18), Vector2(1.0, 0.9), 3)


## A chalk price board outside on the right side wall.
static func _side_menu(kit: MeshKit, z: float, lines: int) -> void:
	kit.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(1.86, 0, 0)))
	StallParts.menu_board(kit, Vector3(-z * 0.3, 1.7, 0.03), Vector2(1.3, 1.1), lines, WOOD_DARK, lines)
	kit.pop()


## The beach bar: posts, a counter at the front (+Z), shelves with bottles, a straw roof.
static func beach_bar() -> Mesh:
	return cached("beach_bar", func() -> Mesh:
		var kit := MeshKit.new()
		var straw := Color("d8c07a")
		for x: float in [-2.0, 2.0]:
			for z: float in [-1.4, 1.4]:
				kit.cylinder(Vector3(x, -0.2, z), 2.8, 0.1, 0.09, 6, DRIFT)
		kit.box(Vector3(0, 0.03, 0), Vector3(4.3, 0.06, 3.1), WOOD)
		kit.box(Vector3(0, 0.55, 1.4), Vector3(4.2, 1.1, 0.2), Color("6fb0c0"))
		kit.box(Vector3(0, 1.14, 1.5), Vector3(4.4, 0.08, 0.5), WOOD_LIGHT)
		kit.box(Vector3(0, 1.2, -1.45), Vector3(3.8, 0.05, 0.3), WOOD_DARK)
		for k in 9:
			kit.cylinder(Vector3(-1.6 + k * 0.4, 1.23, -1.45), 0.3, 0.05, 0.04, 5, [Color("2e9a6a"), Color("e8a030"), Color("c8352e")][k % 3])
		# The straw roof in layers.
		for layer in 3:
			var y := 2.6 + layer * 0.28
			var r := 3.2 - layer * 0.9
			kit.cylinder(Vector3(0, y, 0), 0.32, r, r - 0.75, 8, straw.darkened(layer * 0.06), true, straw.darkened(0.2), PI / 8)
		kit.box(Vector3(0, 2.25, 1.55), Vector3(2.6, 0.45, 0.06), Color("2e9a6a"))
		# Lights round the roof's edge, pennants between the back posts, a coconut cocktail on
		# the roof, a price board on the bottles' shelf, crates and a barrel beside the bar.
		for z: float in [1.5, -1.5]:
			StallParts.string_lights(kit, Vector3(-2.05, 2.5, z), Vector3(2.05, 2.5, z), 9, 0.12, true, [StallParts.BULB, Color("ffb0c0"), Color("b0e0ff")])
		for sx: float in [-1.0, 1.0]:
			StallParts.string_lights(kit, Vector3(sx * 2.05, 2.5, -1.45), Vector3(sx * 2.05, 2.5, 1.45), 6, 0.1, true, [StallParts.BULB, Color("ffb0c0"), Color("b0e0ff")])
		StallParts.bunting(kit, Vector3(-2.0, 2.2, -1.45), Vector3(2.0, 2.2, -1.45), 9, 0.2, StallParts.GAY, true)
		StallParts.topper(kit, "drink", Vector3(0, 3.55, 0), 0.9, Color("f08a2e"))
		StallParts.menu_board(kit, Vector3(0, 1.75, -1.55), Vector2(1.4, 0.75), 4, WOOD_DARK, 2)
		kit.push(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		StallParts.menu_board(kit, Vector3(0, 1.75, 1.6), Vector2(1.4, 0.75), 4, WOOD_DARK, 2)
		kit.pop()
		StallParts.crate(kit, Vector3(2.75, 0, -0.9), Vector3(0.6, 0.35, 0.45), WOOD_LIGHT, [Color("6a4a2e"), Color("8a6a3e")])
		StallParts.crate(kit, Vector3(2.75, 0.35, -0.9), Vector3(0.5, 0.3, 0.4), WOOD_LIGHT, [Color("f2c230"), Color("2e9a6a")])
		StallParts.barrel(kit, Vector3(-2.75, 0, -0.8), 0.8, 0.3)
		StallParts.a_frame(kit, Vector3(BAR_A_FRAME.x, 0, BAR_A_FRAME.y), WOOD_DARK, 3)
		return kit.commit())


## Where the beach bar's pavement sign stands (model coordinates, front +Z).
const BAR_A_FRAME := Vector2(3.0, 1.2)


## A bar stool (a seat at 0.45 m facing +Z, like a bench's).
static func bar_stool() -> Mesh:
	return cached("bar_stool", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.42, 0.04, 0.04, 5, IRON)
		kit.cylinder(Vector3(0, 0.42, 0), 0.06, 0.2, 0.2, 8, Color("e8742e"))
		return kit.commit())


## A cluster of shells and a little seaweed on the sand (a gathering spot).
static func shells(v: int) -> Mesh:
	return cached("shells_%d" % v, func() -> Mesh:
		var rng := NatureModels.seeded_rng(v + 4600)
		var kit := MeshKit.new()
		for i in 5:
			var a := rng.randf() * TAU
			var q := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.28)
			var col: Color = [Color("f0d8c0"), Color("e8c8b0"), Color("f4ece0"), Color("d8b8a0")][i % 4]
			kit.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), q))
			kit.sphere(Vector3(0, 0.02, 0), Vector3(0.07, 0.035, 0.06), col, 2, 6)
			kit.pop()
		kit.box(Vector3(0.15, 0.01, -0.12), Vector3(0.35, 0.01, 0.06), Color("4a6a3a"))
		return kit.commit())


## The bandstand (Kurmuschel): a white shell over a round stage, open to +Z.
static func bandstand() -> Mesh:
	return cached("bandstand", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.6, 5.2, 5.2, 16, Color("d8d2c4"), true, Color("b99a6a"))
		for k in 4:
			kit.box(Vector3(0, 0.1 + k * 0.15, 5.3 + k * 0.0), Vector3(3.0, 0.15, 0.4), Color("d8d2c4"))
		# The shell: ribs and panels in a half dome behind the stage.
		var segs := 10
		var rings := 6
		for i in segs:
			var a0 := PI * i / segs
			var a1 := PI * (i + 1) / segs
			for j in rings:
				var b0 := PI * 0.5 * j / rings
				var b1 := PI * 0.5 * (j + 1) / rings
				var p := func(a: float, b: float) -> Vector3:
					return Vector3(cos(a) * cos(b) * 5.0, 0.6 + sin(b) * 6.0, -sin(a) * cos(b) * 5.0)
				var c: Color = WHITE if (i + j) % 2 == 0 else Color("e9e4d6")
				var q00: Vector3 = p.call(a0, b0)
				var q10: Vector3 = p.call(a1, b0)
				var q11: Vector3 = p.call(a1, b1)
				var q01: Vector3 = p.call(a0, b1)
				_face(kit, q00, q10, q11, q01, c, -((q00 + q11) * 0.5 - Vector3(0, 0.6, 0)))
				_face(kit, q00, q10, q11, q01, c.darkened(0.12), (q00 + q11) * 0.5 - Vector3(0, 0.6, 0))
		kit.box(Vector3(0, 6.75, 0), Vector3(0.3, 0.3, 0.3), Color("e0b040"))
		return kit.commit())


## The pirate ship of the playground: a wooden hull on the sand, a deck, a mast with a sail and
## a flag, a slide off the stern and a rope ladder. Bow +Z.
static func pirate_ship() -> Mesh:
	return cached("pirate_ship", func() -> Mesh:
		var kit := MeshKit.new()
		kit.translate(Vector3(0, -0.2, 0))
		_hull(kit, 9.0, 3.4, 1.8, Color("7a4a2a"), WOOD_LIGHT)
		kit.pop()
		kit.box(Vector3(0, 1.2, -0.4), Vector3(2.9, 0.1, 6.4), WOOD)
		kit.box(Vector3(0, 2.2, -3.4), Vector3(3.0, 0.1, 2.0), WOOD)
		for x: float in [-1.4, 1.4]:
			kit.box(Vector3(x, 1.2, -3.4), Vector3(0.1, 2.0, 2.0), Color("6a3e22"))
		kit.cylinder(Vector3(0, 1.2, 0.6), 7.0, 0.12, 0.08, 6, WOOD_DARK)
		kit.beam(Vector3(-1.8, 6.2, 0.6), Vector3(1.8, 6.2, 0.6), Vector2(0.08, 0.08), WOOD_DARK)
		kit.quad(Vector3(-1.7, 6.1, 0.65), Vector3(1.7, 6.1, 0.65), Vector3(1.9, 3.1, 0.75), Vector3(-1.9, 3.1, 0.75), Color("efe6d0"))
		kit.quad(Vector3(-1.7, 6.1, 0.55), Vector3(-1.9, 3.1, 0.45), Vector3(1.9, 3.1, 0.45), Vector3(1.7, 6.1, 0.55), Color("e2d8c0"))
		kit.box(Vector3(0, 7.6, 0.6), Vector3(0.02, 0.5, 0.8), Color("1a1a1a"))
		kit.sphere(Vector3(0, 7.6, 0.75), Vector3(0.03, 0.1, 0.1), WHITE, 2, 4)
		# Slide from the stern deck down to the sand.
		kit.beam(Vector3(0.0, 2.25, -4.4), Vector3(0.0, 0.1, -7.6), Vector2(0.8, 0.06), Color("d8a02e"))
		for x: float in [-0.42, 0.42]:
			kit.beam(Vector3(x, 2.4, -4.4), Vector3(x, 0.25, -7.6), Vector2(0.06, 0.2), Color("c8352e"))
		# Rope ladder on the side.
		for k in 5:
			kit.box(Vector3(1.85, 0.25 + k * 0.28, 0.0), Vector3(0.06, 0.04, 0.8), Color("c9b48a"))
		return kit.commit())


## The beach volleyball net with its poles, along x.
static func volleyball_net() -> Mesh:
	return cached("volleyball_net", func() -> Mesh:
		var kit := MeshKit.new()
		for sx: float in [-1.0, 1.0]:
			kit.smooth = true
			kit.cylinder(Vector3(sx * 4.8, -0.3, 0), 2.92, 0.05, 0.045, 14, WHITE)
			kit.sphere(Vector3(sx * 4.8, 2.64, 0), Vector3(0.065, 0.06, 0.065), RED, 8, 12)
			for k in 3:      # red and white bands
				kit.cylinder(Vector3(sx * 4.8, 0.2 + k * 0.5, 0), 0.25, 0.056, 0.056, 14, RED)
			for z: float in [-1.0, 1.0]:      # guy ropes
				kit.rod(Vector3(sx * 4.8, 2.45, 0), Vector3(sx * 5.9, 0.0, z * 1.1), 0.012, 0.012, 5, Color("e8dcc0"))
				kit.cylinder(Vector3(sx * 5.9, -0.02, z * 1.1), 0.2, 0.025, 0.018, 7, WOOD_DARK)
			kit.smooth = false
		for e: Array in [[2.4, 0.1], [1.5, 0.07]]:
			kit.box(Vector3(0, e[0], 0), Vector3(9.5, e[1], 0.025), WHITE)
		for x: float in [-4.0, 4.0]:
			kit.box(Vector3(x, 1.95, 0), Vector3(0.06, 0.94, 0.028), WHITE)
		for k in 8:
			kit.box(Vector3(0, 1.58 + k * 0.1, 0), Vector3(9.5, 0.018, 0.018), Color("e8e4d8"))
		for k in 80:
			kit.box(Vector3(-4.7 + k * 0.119, 1.95, 0), Vector3(0.018, 0.86, 0.018), Color("e8e4d8"))
		return kit.commit())


## The lighthouse: a round tower in red and white bands, the gallery, the lantern room (glows)
## and a red cap; the door faces +Z.
static func lighthouse() -> Mesh:
	return cached("lighthouse", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 1.2, 3.0, 2.8, 14, STONE_DARK)
		var bands := 6
		var h := 15.0
		for k in bands:
			var y0 := 1.2 + h * k / bands
			var r0 := lerpf(2.4, 1.6, float(k) / bands)
			var r1 := lerpf(2.4, 1.6, float(k + 1) / bands)
			kit.cylinder(Vector3(0, y0, 0), h / bands, r0, r1, 14, RED if k % 2 == 0 else WHITE, false)
		var top := 1.2 + h
		kit.cylinder(Vector3(0, top, 0), 0.2, 2.4, 2.4, 14, IRON)
		for k in 16:
			var a := TAU * k / 16.0
			kit.cylinder(Vector3(cos(a) * 2.25, top + 0.2, sin(a) * 2.25), 0.9, 0.03, 0.03, 4, IRON)
		kit.torus(Vector3(0, top + 1.1, 0), 2.25, 0.04, 16, 4, IRON)
		kit.use("glow")
		kit.cylinder(Vector3(0, top + 0.2, 0), 1.7, 1.15, 1.15, 10, GLASS)
		kit.use("solid")
		kit.cylinder(Vector3(0, top + 1.9, 0), 0.9, 1.4, 0.2, 10, RED)
		kit.sphere(Vector3(0, top + 2.9, 0), Vector3(0.18, 0.18, 0.18), IRON, 2, 5)
		kit.box(Vector3(0, 2.3, 2.45), Vector3(1.1, 2.1, 0.3), Color("3a4a5a"))
		for k in 3:
			kit.box(Vector3(0, 6.0 + k * 4.0, 2.05 - k * 0.2), Vector3(0.5, 0.7, 0.2), Color("2a3442"))
		return kit.commit())


## The lighthouse's beam at night: a long pale cone (additive, see-through), turned by the
## runtime.
static func light_beam() -> Mesh:
	return cached("light_beam", func() -> Mesh:
		var kit := MeshKit.new()
		var near := Color(1.0, 0.93, 0.7, 0.5)
		var far := Color(1.0, 0.93, 0.7, 0.0)
		var n := 10
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var b0 := Vector3(cos(a0) * 0.5, sin(a0) * 0.5, 0)
			var b1 := Vector3(cos(a1) * 0.5, sin(a1) * 0.5, 0)
			var t0 := Vector3(cos(a0) * 5.0, sin(a0) * 5.0, 70.0)
			var t1 := Vector3(cos(a1) * 5.0, sin(a1) * 5.0, 70.0)
			kit.quad_c(b0, b1, t1, t0, near, near, far, far)
		var mesh := kit.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
		mesh.surface_set_material(0, mat)
		return mesh)


## A fishing cutter moored at the quay: hull, wheelhouse, mast with a boom and nets. Bow +Z.
static func cutter() -> Mesh:
	return cached("cutter", func() -> Mesh:
		var kit := MeshKit.new()
		kit.translate(Vector3(0, -0.6, 0))
		_hull(kit, 11.0, 3.6, 2.0, Color("2e5a8a"), Color("c9c2b0"))
		kit.pop()
		kit.box(Vector3(0, 0.9, -0.5), Vector3(3.2, 0.1, 8.0), Color("b0a48a"))
		kit.box(Vector3(0, 2.0, -2.8), Vector3(2.2, 2.1, 2.4), WHITE)
		kit.box(Vector3(0, 2.4, -1.58), Vector3(1.8, 0.6, 0.04), Color("3a4a5a"))
		kit.prism(PackedVector2Array([Vector2(-1.25, -4.1), Vector2(1.25, -4.1), Vector2(1.25, -1.5), Vector2(-1.25, -1.5)]), 3.05, 3.2, RED)
		kit.cylinder(Vector3(0, 0.9, 1.5), 6.5, 0.1, 0.07, 6, WOOD_DARK)
		kit.beam(Vector3(0, 2.2, 1.5), Vector3(0, 5.0, 4.4), Vector2(0.08, 0.08), WOOD_DARK)
		kit.sphere(Vector3(0.6, 1.2, 3.2), Vector3(0.7, 0.35, 0.9), Color("3a6a4a"), 2, 6)
		kit.cylinder(Vector3(0, 7.4, 1.5), 0.4, 0.05, 0.0, 4, RED)
		for side: float in [-1.0, 1.0]:
			for z: float in [-3.0, 0.0, 3.0]:
				kit.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(side * 1.85, 0.5, z)))
				kit.torus(Vector3.ZERO, 0.25, 0.1, 8, 4, Color("2a2a2a"))
				kit.pop()
		return kit.commit())


## A buoy: a red or yellow float with a top mark.
static func buoy(v: int) -> Mesh:
	return cached("buoy_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.detail = 1.6
		var col: Color = [RED, Color("e8c02e"), RED, WHITE][v % 4]
		kit.sphere(Vector3(0, 0.05, 0), Vector3(0.45, 0.4, 0.45), col, 3, 8)
		kit.cylinder(Vector3(0, 0.3, 0), 0.7, 0.18, 0.1, 6, col.darkened(0.1))
		kit.box(Vector3(0, 0.62, 0), Vector3(0.36, 0.08, 0.36), WHITE)
		kit.sphere(Vector3(0, 1.08, 0), Vector3(0.12, 0.12, 0.12), col, 2, 5)
		return kit.commit())


## A weathered wooden post (groynes, bollards of the jetty), 2.4 m from y = -1.2.
static func post(v: int) -> Mesh:
	return cached("post_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var h := 2.4 - (v % 3) * 0.25
		kit.cylinder(Vector3(0, -1.2, 0), h, 0.15, 0.13, 6, DRIFT.darkened((v % 4) * 0.05))
		kit.cylinder(Vector3(0, -1.2 + h, 0), 0.04, 0.13, 0.1, 6, Color("8a8070"))
		return kit.commit())


## A bollard on the quay.
static func bollard() -> Mesh:
	return cached("bollard", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.55, 0.16, 0.14, 8, IRON)
		kit.cylinder(Vector3(0, 0.55, 0), 0.08, 0.22, 0.22, 8, IRON)
		return kit.commit())


## A post with a lifebuoy (Rettungsring).
static func lifebuoy_stand() -> Mesh:
	return cached("lifebuoy_stand", func() -> Mesh:
		var kit := MeshKit.new()
		kit.box(Vector3(0, 0.75, 0), Vector3(0.12, 1.5, 0.12), WOOD_DARK)
		kit.box(Vector3(0, 1.2, 0.08), Vector3(0.7, 0.7, 0.04), WHITE)
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.2, 0.14)))
		for k in 8:
			kit.push(Transform3D(Basis(Vector3.UP, TAU * k / 8.0), Vector3.ZERO))
			kit.box(Vector3(0.25, 0, 0), Vector3(0.12, 0.1, 0.2), RED if k % 2 == 0 else WHITE)
			kit.pop()
		kit.pop()
		return kit.commit())


## A seaside lamp: a slim white post with a round globe.
static func sea_lamp() -> Mesh:
	return cached("sea_lamp", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 0.3, 0.16, 0.12, 8, NAVY)
		kit.cylinder(Vector3(0, 0.3, 0), 3.2, 0.06, 0.05, 6, WHITE)
		kit.cylinder(Vector3(0, 3.5, 0), 0.1, 0.12, 0.12, 6, NAVY)
		kit.use("glow")
		kit.sphere(Vector3(0, 3.82, 0), Vector3(0.24, 0.24, 0.24), GLASS, 3, 7)
		kit.use("solid")
		kit.cylinder(Vector3(0, 4.05, 0), 0.06, 0.1, 0.0, 6, NAVY)
		return kit.commit())


## A sand fence across the dunes: thin sticks with a wire, `length` metres along x.
static func sand_fence(length: float) -> Mesh:
	return cached("sand_fence_%d" % int(length), func() -> Mesh:
		var kit := MeshKit.new()
		var n := int(length / 0.18)
		for k in n:
			var x := -length * 0.5 + (k + 0.5) * length / n
			kit.box(Vector3(x, 0.4 + (k % 3) * 0.03, 0), Vector3(0.04, 0.8 + (k % 3) * 0.06, 0.03), DRIFT.lightened((k % 4) * 0.04))
		for y: float in [0.25, 0.65]:
			kit.box(Vector3(0, y, 0.02), Vector3(length, 0.015, 0.015), Color("6a6a6a"))
		return kit.commit())


## Marram grass on the dunes (a tall, pale tuft).
static func beach_grass(v: int) -> Mesh:
	return cached("beach_grass_%d" % v, func() -> Mesh:
		var kit := PlantKit.new("marram", v + 4400)
		for i in 26:
			var a := i * 2.39996 + kit.rng.randf()
			var out := Vector3(cos(a), 0, sin(a))
			kit.blade(out * kit.rng.randf_range(0.0, 0.26), kit.rng.randf_range(0.5, 1.0), 0.035, out * kit.rng.randf_range(0.12, 0.5))
		return kit.commit())


## A granite rock of the point in the west: light grey with a darker, weathered foot.
static func rock(v: int) -> Mesh:
	return cached("rock_%d" % v, func() -> Mesh:
		var rng := NatureModels.seeded_rng(v + 4500)
		var kit := MeshKit.new()
		var col: Color = [Color("b3aa9c"), Color("a39a8c"), Color("bfb6a6"), Color("9c958a")][v % 4]
		kit.use("rock")
		kit.sphere(Vector3(0, 0.45, 0), Vector3(1.0, 0.75, 0.85), col, 5, 11, 0.16, rng.randi(), col.darkened(0.2))
		kit.sphere(Vector3(rng.randf_range(-0.4, 0.4), 0.9, rng.randf_range(-0.3, 0.3)), Vector3(0.55, 0.4, 0.5), col.lightened(0.05), 4, 8, 0.16, rng.randi())
		return kit.commit())


## A flat skipping stone, bright so it is seen in flight.
static func skipping_stone() -> Mesh:
	return cached("skipping_stone", func() -> Mesh:
		var kit := MeshKit.new()
		kit.sphere(Vector3.ZERO, Vector3(0.14, 0.04, 0.11), Color("d8d4cc"), 2, 8)
		return kit.commit())


## A fish roll (Fischbrötchen) on the counter: a bun, the herring, onion rings.
static func fish_roll() -> Mesh:
	return cached("fish_roll", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.detail = 1.6
		kit.sphere(Vector3(0, 0.06, 0), Vector3(0.18, 0.07, 0.09), Color("d9a55c"), 3, 8)
		kit.sphere(Vector3(0, 0.12, 0), Vector3(0.2, 0.03, 0.06), Color("b8c4cc"), 2, 8)
		kit.sphere(Vector3(0, 0.17, 0), Vector3(0.17, 0.05, 0.085), Color("e0b070"), 3, 8)
		for x: float in [-0.06, 0.05]:
			kit.torus(Vector3(x, 0.135, 0.06), 0.025, 0.006, 8, 3, Color("f0e8e0"))
		return kit.commit())


## A diving gull (wings spread, beak forward along -Z, as look_at points).
static func gull_mesh() -> Mesh:
	return cached("gull_mesh", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.detail = 1.6
		kit.sphere(Vector3.ZERO, Vector3(0.12, 0.11, 0.28), WHITE, 3, 8)
		kit.sphere(Vector3(0, 0.06, -0.26), Vector3(0.09, 0.09, 0.1), WHITE, 3, 7)
		kit.rod(Vector3(0, 0.05, -0.34), Vector3(0, 0.03, -0.46), 0.03, 0.01, 5, Color("f2c230"))
		for side: float in [-1.0, 1.0]:
			kit.quad(Vector3(side * 0.08, 0.02, -0.12), Vector3(side * 0.55, 0.12, -0.02), Vector3(side * 0.55, 0.12, 0.12), Vector3(side * 0.08, 0.02, 0.1), Color("9aa4ae"))
			kit.quad(Vector3(side * 0.08, 0.02, 0.1), Vector3(side * 0.55, 0.12, 0.12), Vector3(side * 0.55, 0.12, -0.02), Vector3(side * 0.08, 0.02, -0.12), Color("8a949e"))
			kit.box(Vector3(side * 0.56, 0.12, 0.05), Vector3(0.08, 0.02, 0.14), Color("2a2a30"))
			kit.sphere(Vector3(side * 0.05, 0.09, -0.32), Vector3(0.015, 0.015, 0.015), Color("1a1a1a"), 2, 4)
		kit.box(Vector3(0, 0.0, 0.3), Vector3(0.16, 0.03, 0.12), Color("e4e4e0"))
		return kit.commit())


## A message in a bottle: green glass, a cork, a rolled letter inside.
static func message_bottle() -> Mesh:
	return cached("message_bottle", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3(0, 0, 0), 0.24, 0.07, 0.07, 8, Color("3f8a5a"))
		kit.cylinder(Vector3(0, 0.24, 0), 0.08, 0.07, 0.025, 8, Color("3f8a5a"))
		kit.cylinder(Vector3(0, 0.32, 0), 0.06, 0.025, 0.025, 6, Color("4f8a5f"))
		kit.cylinder(Vector3(0, 0.37, 0), 0.04, 0.03, 0.03, 6, Color("b98a57"))
		kit.cylinder(Vector3(0, 0.03, 0), 0.18, 0.035, 0.035, 6, Color("efe6d0"))
		return kit.commit())


## Sunglasses lying in the sand.
static func sunglasses() -> Mesh:
	return cached("sunglasses", func() -> Mesh:
		var kit := MeshKit.new()
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(side * 0.06, 0.02, 0), Vector3(0.09, 0.012, 0.06), Color("1a1a24"))
			kit.box(Vector3(side * 0.11, 0.02, -0.06), Vector3(0.008, 0.01, 0.12), Color("c8352e"))
		kit.box(Vector3(0, 0.025, 0.02), Vector3(0.04, 0.01, 0.01), Color("c8352e"))
		return kit.commit())


## Driftwood washed up on the beach (a gathering spot): two bleached branches.
static func driftwood(v: int) -> Mesh:
	return cached("driftwood_%d" % v, func() -> Mesh:
		var rng := NatureModels.seeded_rng(v + 4700)
		var kit := MeshKit.new()
		var col := Color("c8bba4").darkened(rng.randf() * 0.12)
		var a := rng.randf() * TAU
		kit.rod(Vector3(cos(a) * -0.7, 0.07, sin(a) * -0.7), Vector3(cos(a) * 0.7, 0.07, sin(a) * 0.7), 0.07, 0.05, 6, col)
		var b := a + rng.randf_range(0.5, 1.2)
		kit.rod(Vector3(cos(b) * -0.4, 0.05, sin(b) * -0.4), Vector3(cos(b) * 0.5, 0.05, sin(b) * 0.5), 0.05, 0.03, 5, col.lightened(0.05))
		return kit.commit())


## A seal lying on the sandbank.
static func seal(v: int) -> Mesh:
	return cached("seal_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		var col: Color = [Color("8a8276"), Color("a0978a"), Color("6e685f")][v % 3]
		var rng := NatureModels.seeded_rng(v + 5200)
		kit.sphere(Vector3(0, 0.3, 0), Vector3(0.45, 0.32, 0.85), col, 8, 14)
		kit.sphere(Vector3(0, 0.27, -0.72), Vector3(0.26, 0.2, 0.52), col, 7, 12)
		kit.sphere(Vector3(0, 0.46, 0.62), Vector3(0.29, 0.29, 0.36), col.lightened(0.03), 7, 12)   # the neck
		kit.sphere(Vector3(0, 0.66, 0.86), Vector3(0.22, 0.21, 0.26), col.lightened(0.06), 8, 14)
		kit.sphere(Vector3(0, 0.6, 1.07), Vector3(0.12, 0.09, 0.09), col.lightened(0.22), 6, 10)
		kit.sphere(Vector3(0, 0.635, 1.15), Vector3(0.035, 0.025, 0.02), Color("1a1a1e"), 4, 8)
		for i in 14:   # dark spots on the back
			var a := rng.randf_range(-1.1, 1.1)
			var z := rng.randf_range(-0.6, 0.55)
			var r := sqrt(1.0 - pow(z / 0.86, 2.0))
			kit.sphere(Vector3(sin(a) * 0.45 * r, 0.3 + cos(a) * 0.32 * r, z) * Vector3(0.985, 0.985, 1.0), Vector3(0.05, 0.025, 0.06), col.darkened(0.3), 3, 6)
		for side: float in [-1.0, 1.0]:
			kit.sphere(Vector3(side * 0.115, 0.725, 1.03), Vector3(0.036, 0.04, 0.03), Color("121216"), 5, 8)
			for w in 3:   # whiskers
				kit.rod(Vector3(side * 0.07, 0.59 - w * 0.02, 1.12), Vector3(side * 0.24, 0.6 - w * 0.05, 1.14), 0.004, 0.002, 3, Color("e8e2d6"), false)
			kit.push(Transform3D(Basis(Vector3.UP, side * 0.6), Vector3(side * 0.46, 0.1, 0.34)))
			kit.sphere(Vector3.ZERO, Vector3(0.1, 0.035, 0.26), col.darkened(0.18), 4, 8)
			kit.pop()
			kit.push(Transform3D(Basis(Vector3.UP, side * -0.35), Vector3(side * 0.12, 0.2, -1.28)))
			kit.sphere(Vector3.ZERO, Vector3(0.11, 0.035, 0.22), col.darkened(0.18), 4, 8)
			kit.pop()
		return kit.commit())


## A sandcastle with a little flag.
static func sandcastle(v: int) -> Mesh:
	return cached("sandcastle_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var sand := Color("d9c08a")
		kit.cylinder(Vector3.ZERO, 0.25, 0.6, 0.55, 8, sand)
		for k in 4:
			var a := TAU * k / 4.0 + v * 0.3
			kit.cylinder(Vector3(cos(a) * 0.45, 0.2, sin(a) * 0.45), 0.35, 0.16, 0.13, 6, sand.lightened(0.05))
		kit.cylinder(Vector3(0, 0.25, 0), 0.55, 0.25, 0.2, 6, sand.lightened(0.08))
		kit.cylinder(Vector3(0, 0.8, 0), 0.4, 0.01, 0.01, 3, WOOD_DARK)
		kit.box(Vector3(0.08, 1.12, 0), Vector3(0.16, 0.1, 0.01), [RED, BLUE, Color("e8c02e")][v % 3])
		return kit.commit())


## A bucket and a spade on the sand.
static func bucket(v: int) -> Mesh:
	return cached("bucket_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.detail = 1.6
		var col: Color = [RED, BLUE, Color("e8c02e"), Color("2e9a6a")][v % 4]
		kit.cylinder(Vector3.ZERO, 0.22, 0.1, 0.13, 8, col)
		kit.torus(Vector3(0, 0.22, 0), 0.13, 0.012, 8, 3, col.darkened(0.2))
		kit.beam(Vector3(0.25, 0.0, 0.05), Vector3(0.45, 0.28, 0.1), Vector2(0.03, 0.03), col.darkened(0.1))
		kit.box(Vector3(0.22, 0.02, 0.04), Vector3(0.1, 0.02, 0.14), col.darkened(0.1))
		return kit.commit())


## The sign over the forecourt: two white posts and a board (letters from the builder).
static func sign_arch(width: float) -> Mesh:
	return cached("sign_arch_%d" % int(width * 10.0), func() -> Mesh:
		var kit := MeshKit.new()
		for x: float in [-width * 0.5, width * 0.5]:
			kit.cylinder(Vector3(x, 0, 0), 4.2, 0.14, 0.12, 8, WHITE)
			kit.sphere(Vector3(x, 4.3, 0), Vector3(0.18, 0.18, 0.18), BLUE, 2, 6)
		kit.box(Vector3(0, 3.65, 0), Vector3(width + 0.2, 0.9, 0.12), BLUE)
		kit.box(Vector3(0, 3.65, 0), Vector3(width - 0.1, 0.75, 0.16), NAVY)
		# Waves painted under the board.
		for k in 8:
			kit.box(Vector3(-width * 0.4 + k * width * 0.8 / 7.0, 3.1, 0), Vector3(0.4, 0.08, 0.1), WHITE)
		return kit.commit())


## The pier head's pavilion: eight white posts, a blue roof with a little tower.
static func pier_pavilion() -> Mesh:
	return cached("pier_pavilion", func() -> Mesh:
		var kit := MeshKit.new()
		var r := 3.2
		for k in 8:
			var a := TAU * k / 8.0
			kit.cylinder(Vector3(cos(a) * r, 0, sin(a) * r), 2.8, 0.09, 0.09, 6, WHITE)
		kit.cylinder(Vector3(0, 2.8, 0), 0.25, r + 0.4, r + 0.4, 8, WHITE)
		kit.cylinder(Vector3(0, 3.05, 0), 1.6, r + 0.5, 0.6, 8, BLUE, true, BLUE.darkened(0.3))
		kit.cylinder(Vector3(0, 4.65, 0), 0.7, 0.5, 0.5, 8, WHITE)
		kit.cylinder(Vector3(0, 5.35, 0), 0.6, 0.65, 0.0, 8, BLUE)
		kit.cylinder(Vector3(0, 5.9, 0), 0.8, 0.02, 0.02, 3, IRON)
		kit.box(Vector3(0.2, 6.55, 0), Vector3(0.4, 0.22, 0.01), RED)
		return kit.commit())


## A coin telescope on a post (the pier head).
static func telescope() -> Mesh:
	return cached("telescope", func() -> Mesh:
		var kit := MeshKit.new()
		kit.cylinder(Vector3.ZERO, 1.1, 0.1, 0.08, 6, IRON)
		kit.box(Vector3(0, 1.2, 0), Vector3(0.3, 0.25, 0.25), Color("3a6a8a"))
		kit.rod(Vector3(0, 1.32, -0.3), Vector3(0, 1.45, 0.45), 0.09, 0.12, 8, Color("3a6a8a"))
		for side: float in [-1.0, 1.0]:
			kit.rod(Vector3(side * 0.08, 1.4, -0.35), Vector3(side * 0.08, 1.38, -0.45), 0.04, 0.04, 5, IRON)
		return kit.commit())
