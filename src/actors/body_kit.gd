class_name BodyKit
extends RefCounted
## Builds a person as one smooth, skinned mesh (HumanRig): tubes through rings round the bones,
## balls and shells. Neighbouring faces share their vertices, so a knee bends without a gap and a
## phone moves a third of the vertices a MeshKit body has. A vertex follows up to four bones.
##
## COLOR.a says what a surface is made of (character.gdshader): CLOTH, SKIN, HAIR or GLOSS.
## UV: round the body and along it in metres, for folds and weave; 0 where there is none.

const CLOTH := 1.0
const SKIN := 0.0
const HAIR := 0.5
const GLOSS := 0.25
const RIM := 0.0012       # a cushion's edge lies this much over the (flat-facetted) surface

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()
var _copied := PackedVector3Array()    # more triangles (_faces)
var _bones := PackedInt32Array()       # four per vertex
var _weights := PackedFloat32Array()
var _ids: Dictionary                   # bone name -> index
var _single := {}                      # bone name -> its hold


func _init(bone_ids: Dictionary) -> void:
	_ids = bone_ids


func has_bone(name: String) -> bool:
	return _ids.has(name)


## Linear colour with the material in its alpha.
static func paint(c: Color, material := CLOTH) -> Color:
	var lin := c.srgb_to_linear()
	lin.a = material
	return lin


## What a vertex hangs on: one bone, or two with the second's share ("hold": four bones, four weights).
func on(a: String, b := "", share := 0.0) -> Array:
	if b != "" and share > 0.0:
		return hold([[a, 1.0 - share], [b, share]])
	if not _single.has(a):
		_single[a] = hold([[a, 1.0]])
	return _single[a]


## … or several [bone, share], whatever their sum; the four largest count.
func hold(parts: Array) -> Array:
	if parts.size() > 4:
		parts.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
		parts.resize(4)
	var ids := PackedInt32Array([0, 0, 0, 0])
	var shares := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var sum := 0.0
	for p: Array in parts:
		sum += float(p[1])
	for k in mini(parts.size(), 4):
		ids[k] = _ids[parts[k][0]]
		shares[k] = float(parts[k][1]) / sum
	return [ids, shares]


## The next `n` corners have one colour and hang on the same bones.
func _alike(n: int, c: Color, held: Array) -> void:
	var paint_ := PackedColorArray()
	paint_.resize(n)
	paint_.fill(c)
	colors.append_array(paint_)
	# (Four numbers of a corner are one Vector4, whatever they mean: that way they can be copied natively.)
	var four := PackedVector4Array()
	four.resize(n)
	four.fill((held[0] as PackedInt32Array).to_byte_array().to_vector4_array()[0])
	_bones.append_array(four.to_byte_array().to_int32_array())
	four.fill((held[1] as PackedFloat32Array).to_byte_array().to_vector4_array()[0])
	_weights.append_array(four.to_byte_array().to_float32_array())


func _add(v: Vector3, n: Vector3, c: Color, uv: Vector2, held: Array) -> int:
	verts.append(v)
	normals.append(n)
	colors.append(c)
	uvs.append(uv)
	_bones.append_array(held[0])
	_weights.append_array(held[1])
	return verts.size() - 1


## A tube through `rings` ([middle, half width (x), half depth (z), hold]), lying flat one over the
## other from bottom to top or top to bottom. `cols`: a colour, or one per band between two rings
## (they meet in a sharp line). `power` > 2 makes it squarer. A ring's hold can also be a Callable
## (point) -> hold, for cloth that follows several bones (skirts); a fifth value lays it in folds.
func tube(rings: Array, sides: int, cols: Variant, power := 2.0) -> void:
	var n := rings.size()
	var shape := _flat_outline(sides, power)
	var pts: Array[PackedVector3Array] = []
	for r: Array in rings:
		var line := PackedVector3Array()
		line.resize(sides)
		var mid: Vector3 = r[0]
		var rx: float = r[1]
		var rz: float = r[2]
		var folds: float = r[4] if r.size() > 4 else 0.0
		if folds > 0.0:
			for k in sides:
				var a := TAU * k / sides
				var q := shape[k] * (1.0 + folds * (cos(a * 7.0) + 0.4 * sin(a * 3.0 + 1.0)))
				line[k] = Vector3(mid.x + q.x * rx, mid.y, mid.z + q.z * rz)
		else:
			line = Transform3D(Basis.from_scale(Vector3(rx, 1.0, rz)), mid) * shape
		pts.append(line)
	var up := (rings[n - 1][0] as Vector3).y >= (rings[0][0] as Vector3).y
	var turn := 1.0 if up else -1.0
	# Normals from the neighbours round and along the tube.
	var nor: Array[PackedVector3Array] = []
	for i in n:
		var line := PackedVector3Array()
		line.resize(sides)
		var here := pts[i]
		var below := pts[maxi(i - 1, 0)]
		var above := pts[mini(i + 1, n - 1)]
		for k in sides:
			var v := (above[k] - below[k]).cross(here[k + 1 if k + 1 < sides else 0] - here[k - 1]) * turn
			if v.length_squared() < 1e-12:   # the tip of a cap
				v = (rings[i][0] as Vector3) - (rings[i - 1 if i > 0 else 1][0] as Vector3)
			line[k] = v.normalized()
		nor.append(line)
	var along := 0.0
	var first := 0
	for i in n - 1:
		var col: Color = cols[i] if cols is Array else cols
		if i == 0 or (cols is Array and cols[i] != cols[i - 1]):
			first = _ring(rings[i], pts[i], nor[i], col, along)
		else:
			first = verts.size() - sides
		along += maxf((rings[i + 1][0] as Vector3).distance_to(rings[i][0]), 0.001)
		_ring(rings[i + 1], pts[i + 1], nor[i + 1], col, along)      # (its corners follow those of the ring before)
		_faces(_band(sides, up), first)


## A smooth body along any line (a horse's trunk, neck, legs): `rings` are [middle, half axis u, half
## axis v, hold], u and v as vectors; `cols` a colour or one per ring (they blend). Both ends close in a point
## when their half axes are tiny.
func loft(rings: Array, sides: int, cols: Variant, power := 2.0) -> void:
	var n := rings.size()
	var shape := _outline(sides, power)
	var at := verts.size()
	var pts: Array[PackedVector3Array] = []
	for r: Array in rings:
		var line := PackedVector3Array()
		for q in shape:
			line.append((r[0] as Vector3) + (r[1] as Vector3) * q.x + (r[2] as Vector3) * q.y)
		pts.append(line)
	# Which way round: outwards is away from the middle.
	var probe := (pts[mini(n / 2 + 1, n - 1)][0] - pts[maxi(n / 2 - 1, 0)][0]).cross(pts[n / 2][1] - pts[n / 2][sides - 1])
	var turn := 1.0 if probe.dot(pts[n / 2][0] - (rings[n / 2][0] as Vector3)) > 0.0 else -1.0
	var along := 0.0
	for i in n:
		if i > 0:
			along += (rings[i][0] as Vector3).distance_to(rings[i - 1][0])
		for k in sides:
			var v := (pts[mini(i + 1, n - 1)][k] - pts[maxi(i - 1, 0)][k]).cross(pts[i][(k + 1) % sides] - pts[i][(k + sides - 1) % sides]) * turn
			if v.length_squared() < 1e-12:
				v = (rings[i][0] as Vector3) - (rings[1 if i == 0 else i - 1][0] as Vector3)
			_add(pts[i][k], v.normalized(), cols[i] if cols is Array else cols, Vector2(0.01 + 0.5 * absf(2.0 * k / sides - 1.0), 0.01 + along), rings[i][3])
	for i in n - 1:
		for k in sides:
			var k1 := (k + 1) % sides
			var a := at + i * sides
			var c := at + (i + 1) * sides
			indices.append_array([a + k, a + k1, c + k1, a + k, c + k1, c + k] if turn > 0.0 else [a + k, c + k1, a + k1, a + k, c + k, c + k1])


static var _outlines := {}
static var _flat := {}
static var _spheres := {}
static var _bands := {}
static var _sines := {}


## Triangles kept as MeshKit.Heap keeps them, copied natively: `list` with its corners counted from `first`.
func _faces(list: PackedVector3Array, first: int) -> void:
	_copied.append_array(Transform3D(Basis(), Vector3(first, first, first)) * list)


## The faces between a ring and the next one.
static func _band(sides: int, up: bool) -> PackedVector3Array:
	var key := sides * 2 + int(up)
	if not _bands.has(key):
		var list := PackedInt32Array()
		for k in sides:
			var k1 := k + 1 if k + 1 < sides else 0
			list.append_array([k, k1, sides + k1, k, sides + k1, sides + k] if up else [k, sides + k1, k1, k, sides + k, sides + k1])
		_bands[key] = MeshKit.corners(list)
	return _bands[key]


## Cosine and sine of the corners of a ring.
static func _round(sides: int) -> PackedVector2Array:
	if not _sines.has(sides):
		var out := PackedVector2Array()
		for k in sides:
			out.append(Vector2.from_angle(TAU * k / sides))
		_sines[sides] = out
	return _sines[sides]


## _outline lying on the ground.
static func _flat_outline(sides: int, power: float) -> PackedVector3Array:
	var key := sides * 1000 + roundi(power * 100.0)
	if not _flat.has(key):
		var out := PackedVector3Array()
		for q in _outline(sides, power):
			out.append(Vector3(q.x, 0.0, q.y))
		_flat[key] = out
	return _flat[key]


## How far round a ring's corners are from its seam at the back (x 0..1).
static func _from_seam(sides: int) -> PackedVector2Array:
	if not _bands.has(-sides):
		var out := PackedVector2Array()
		for k in sides:
			out.append(Vector2(absf(2.0 * k / sides - 1.0), 0.0))
		_bands[-sides] = out
	return _bands[-sides]


## The outline of a ring: a circle, squarer with a higher power.
static func _outline(sides: int, power: float) -> PackedVector2Array:
	var key := sides * 1000 + roundi(power * 100.0)
	if not _outlines.has(key):
		var out := PackedVector2Array()
		for k in sides:
			var a := TAU * k / sides
			out.append(Vector2(signf(cos(a)) * pow(absf(cos(a)), 2.0 / power), signf(sin(a)) * pow(absf(sin(a)), 2.0 / power)))
		_outlines[key] = out
	return _outlines[key]


func _ring(r: Array, pts: PackedVector3Array, nor: PackedVector3Array, col: Color, along: float) -> int:
	var at := verts.size()
	var sides := pts.size()
	var wide := maxf(float(r[1]) + float(r[2]), 0.02) * PI
	verts.append_array(pts)
	normals.append_array(nor)
	uvs.append_array(Transform2D(Vector2(wide, 0.0), Vector2(0.0, 1.0), Vector2(0.01, 0.01 + along)) * _from_seam(sides))
	if r[3] is Callable:
		for p in pts:
			_alike(1, col, (r[3] as Callable).call(p))
	else:
		_alike(sides, col, r[3])
	return at


## A closed curtain through `rows` of points (each from the person's left over the front and round),
## from top to bottom or bottom to top; `streaks` varies the colour from strand to strand, `inside`:
## seen from within.
func sheet(rows: Array[PackedVector3Array], col: Color, streaks: float, held: Array, inside := false) -> void:
	var sides := rows[0].size()
	var up := rows[-1][0].y + rows[-1][sides / 2].y > rows[0][0].y + rows[0][sides / 2].y
	var at := verts.size()
	for j in rows.size():
		for k in sides:
			var round_ := rows[j][(k + 1) % sides] - rows[j][(k + sides - 1) % sides]
			var along := rows[mini(j + 1, rows.size() - 1)][k] - rows[maxi(j - 1, 0)][k]
			var n := along.cross(round_) * (1.0 if up != inside else -1.0)
			if n.length_squared() < 1e-14:
				n = Vector3.UP
			var tone := 1.0 + streaks * (0.6 * sin(k * 2.7 + 0.5) + 0.4 * sin(k * 5.3 + 1.0))
			_add(rows[j][k], n.normalized(), Color(col.r * tone, col.g * tone, col.b * tone, col.a),
				Vector2(0.01 + 0.36 * absf(2.0 * k / sides - 1.0), 0.01 + 0.03 * j), held)
	for j in rows.size() - 1:
		for k in sides:
			var k1 := (k + 1) % sides
			var q := [at + j * sides + k, at + j * sides + k1, at + (j + 1) * sides + k1, at + (j + 1) * sides + k]
			indices.append_array([q[0], q[1], q[2], q[0], q[2], q[3]] if up != inside else [q[0], q[2], q[1], q[0], q[3], q[2]])


## An ellipsoid, turned by `turn`.
func ball(c: Vector3, radii: Vector3, col: Color, held: Array, rings := 6, sides := 10, turn := Basis()) -> void:
	var at := verts.size()
	var key := rings * 100 + sides
	if not _spheres.has(key):
		var dirs := PackedVector3Array()
		var faces := PackedInt32Array()
		for i in rings + 1:
			var a := PI * i / rings
			for k in sides:
				var b := TAU * k / sides
				dirs.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)))
				var k1 := (k + 1) % sides
				if i > 0 and i < rings:
					faces.append_array([i * sides + k, (i + 1) * sides + k1, i * sides + k1])
				if i < rings - 1:
					faces.append_array([i * sides + k, (i + 1) * sides + k, (i + 1) * sides + k1])
		_spheres[key] = [dirs, MeshKit.corners(faces)]
	var unit: PackedVector3Array = _spheres[key][0]
	verts.append_array(Transform3D(turn * Basis.from_scale(radii), c) * unit)
	var flat := turn * Basis.from_scale(Vector3.ONE / radii)
	for d in unit:
		normals.append((flat * d).normalized())
	uvs.resize(verts.size())
	_alike(unit.size(), col, held)
	_faces(_spheres[key][1], at)


## A round cord through `points` with the given radii (fingers, a smile, straps, plaits).
func cord(points: Array[Vector3], radii: Array[float], col: Color, held: Array, sides := 6, flat := 1.0) -> void:
	var at := verts.size()
	var n := points.size()
	var side := Vector3.ZERO
	for i in n:
		var d := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK).normalized()
		side = (side - d * side.dot(d)).normalized()
		var other := d.cross(side)
		for q in _round(sides):
			verts.append(points[i] + (side * q.x + other * (q.y * flat)) * radii[i])
			normals.append((side * q.x + other * (q.y / flat)).normalized())
	uvs.resize(verts.size())
	_alike(n * sides, col, held)
	for i in n - 1:
		_faces(_band(sides, false), at + i * sides)
	for e: int in [0, n - 1]:
		var d := (points[e] - points[1 if e == 0 else n - 2]).normalized()
		var tip := _add(points[e] + d * radii[e] * 0.7, d, col, Vector2.ZERO, held)
		for k in sides:
			var p := at + e * sides + k
			var p1 := at + e * sides + (k + 1) % sides
			indices.append_array([tip, p1, p] if e == n - 1 else [tip, p, p1])


## A cushion on a surface: `at` (u, v) -> [point, outward normal] with u and v from 0 to 1, raised by
## `lift` in the middle and touching the surface at its edge (pockets, aprons, lapels, beards).
## With a `rim` colour it fades out towards its edge (cheeks, stubble).
func patch(at: Callable, nu: int, nv: int, lift: float, col: Color, held: Variant, rim_col := Color(0, 0, 0, -1)) -> void:
	var fades := rim_col.a >= 0.0
	var first := verts.size()
	for j in nv + 1:
		for i in nu + 1:
			var s: Array = at.call(float(i) / nu, float(j) / nv)
			var rim := i == 0 or i == nu or j == 0 or j == nv
			var p: Vector3 = s[0] + (s[1] as Vector3) * ((0.0004 if fades else RIM) if rim else lift)
			_add(p, s[1], rim_col if rim and fades else col, Vector2(0.01 + 0.2 * i / nu, 0.01 + 0.2 * j / nv), (held as Callable).call(p) if held is Callable else held)
	# Seen from outside: which way round depends on how u and v run.
	var a := verts[first]
	var turn := (verts[first + 1] - a).cross(verts[first + nu + 1] - a).dot(normals[first]) < 0.0
	for j in nv:
		for i in nu:
			var q := [first + j * (nu + 1) + i, first + j * (nu + 1) + i + 1, first + (j + 1) * (nu + 1) + i + 1, first + (j + 1) * (nu + 1) + i]
			indices.append_array([q[0], q[1], q[2], q[0], q[2], q[3]] if turn else [q[0], q[2], q[1], q[0], q[3], q[2]])


## A box with flat faces.
func box(c: Vector3, size: Vector3, col: Color, held: Array, turn := Basis()) -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var at := verts.size()
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_add(c + turn * ((n + u * k.x + v * k.y) * size * 0.5), turn * n, col, Vector2.ZERO, held)
			indices.append_array([at, at + 2, at + 1, at, at + 3, at + 2])


func commit(surface: String) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	indices.append_array(_copied.to_byte_array().to_int32_array())    # (the engine keeps the lower 16 bits)
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Materials.get_material(surface))
	mesh.surface_set_name(0, surface)
	return mesh
