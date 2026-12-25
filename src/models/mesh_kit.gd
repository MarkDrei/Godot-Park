class_name MeshKit
extends RefCounted
## Builds flat-shaded, vertex-coloured low-poly meshes out of primitives.
##
## - Several named surfaces, each with its own material (see Materials).
## - A transform stack (push/pop) for hierarchical composition.
## - Optional rigid skinning: every vertex is bound to `bone` with weight 1,
##   which lets character rigs render as a single skinned mesh.
##
## All polygon helpers take vertices in counter-clockwise order as seen from
## the visible side; the kit flips them to Godot's clockwise front faces.

static var _weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])

var skinned := false
var bone := 0
## Multiplies the segments of round primitives (character style proposals).
var detail := 1.0
## Round primitives (sphere, cylinder, rod, lathe, torus) get their exact surface normals instead
## of flat faces: smooth shading, boxes and caps stay flat (characters).
var smooth := false

var _surfaces := {}            # surface name -> SurfaceTool
var _order: Array[String] = []
var _st: SurfaceTool
var _name := ""
var _used := {}                # surface name -> true: something was built on it
var _copied := {}              # surface name -> Heap of other meshes (add_mesh)
var _xf := Transform3D.IDENTITY
var _alpha := -1.0             # >= 0: overrides the alpha of plain tris (see use)
var _stack: Array[Transform3D] = []
var _bones := PackedInt32Array()   # [bone, 0, 0, 0], rebuilt when the bone changes
var _nb := Basis()             # transforms normals (inverse transpose of _xf.basis)


func _init(is_skinned := false) -> void:
	skinned = is_skinned
	use("solid")


## Switches the active surface. Surface names map to materials in Materials. `alpha` >= 0 is
## written into the alpha of the following plain tris, a per-vertex flag for the surface's
## shader (the fair's lacquer turns metal at 0, its bulbs stay steady at 0).
func use(surface: String, alpha := -1.0) -> MeshKit:
	_alpha = alpha
	if not _surfaces.has(surface):
		var st := SurfaceTool.new()
		if skinned:
			st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[surface] = st
		_order.append(surface)
	_st = _surfaces[surface]
	_name = surface
	return self


func push(xf: Transform3D) -> void:
	_stack.append(_xf)
	_xf = _xf * xf
	_nb = _xf.basis.inverse().transposed()


func pop() -> void:
	_xf = _stack.pop_back()
	_nb = _xf.basis.inverse().transposed()


func translate(offset: Vector3) -> void:
	push(Transform3D(Basis(), offset))


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var wa := _xf * a
	var wb := _xf * b
	var wc := _xf * c
	var n := (wb - wa).cross(wc - wa)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var lin := color.srgb_to_linear()
	if _alpha >= 0.0:
		lin.a = _alpha
	_used[_name] = true
	_vertex(wa, n, lin)
	_vertex(wc, n, lin)
	_vertex(wb, n, lin)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


## Triangle with a normal per corner (smooth shading); flat like tri() unless `smooth`.
func tri_n(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color) -> void:
	if not smooth:
		tri(a, b, c, color)
		return
	var wa := _xf * a
	var wb := _xf * b
	var wc := _xf * c
	if (wb - wa).cross(wc - wa).length_squared() < 1e-12:
		return
	var lin := color.srgb_to_linear()
	if _alpha >= 0.0:
		lin.a = _alpha
	_used[_name] = true
	_vertex(wa, (_nb * na).normalized(), lin)
	_vertex(wc, (_nb * nc).normalized(), lin)
	_vertex(wb, (_nb * nb).normalized(), lin)


func _vertex(v: Vector3, n: Vector3, lin: Color) -> void:
	_st.set_color(lin)
	_st.set_normal(n)
	if skinned:
		if _bones.is_empty() or _bones[0] != bone:
			_bones = PackedInt32Array([bone, 0, 0, 0])
		_st.set_bones(_bones)
		_st.set_weights(_weights)
	_st.add_vertex(v)


func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: Color) -> void:
	tri_n(a, b, c, na, nb, nc, color)
	tri_n(a, c, d, na, nc, nd, color)


## Triangle with a colour per corner (alpha carries per-vertex data, e.g. the flutter weight
## of the fair's canvas).
func tri_c(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var wa := _xf * a
	var wb := _xf * b
	var wc := _xf * c
	var n := (wb - wa).cross(wc - wa)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	_used[_name] = true
	for k in 3:
		_st.set_color([ca, cc, cb][k].srgb_to_linear())
		_st.set_normal(n)
		_st.add_vertex([wa, wc, wb][k])


func quad_c(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	tri_c(a, b, c, ca, cb, cc)
	tri_c(a, c, d, ca, cc, cd)


## Triangle with UV coordinates. A surface gets either only these or only plain tris.
func tri_uv(a: Vector3, b: Vector3, c: Vector3, color: Color, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var wa := _xf * a
	var wb := _xf * b
	var wc := _xf * c
	var n := (wb - wa).cross(wc - wa)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	_used[_name] = true
	_st.set_color(color.srgb_to_linear())      # (both stay for the corners after it)
	_st.set_normal(n)
	_st.set_uv(ua)
	_st.add_vertex(wa)
	_st.set_uv(uc)
	_st.add_vertex(wc)
	_st.set_uv(ub)
	_st.add_vertex(wb)


func quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	tri_uv(a, b, c, color, ua, ub, uc)
	tri_uv(a, c, d, color, ua, uc, ud)


## A window pane (surface "window", window.gdshader) facing +Z in the current transform: `kind` 0
## a home's, 0.5 a shop's, 1 an office's; `random` 0..1 tells the rooms apart. Leaves the kit on
## the surface "solid".
func pane(center: Vector3, size: Vector2, kind: float, random: float) -> void:
	use("window")
	_used[_name] = true
	var data := Color(size.x / 10.0, size.y / 10.0, kind, random)
	var h := size * 0.5
	var n := (_nb * Vector3(0, 0, 1)).normalized()
	for k: Array in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
		var q := Vector2(h.x * float(k[0]), h.y * float(k[1]))
		_st.set_color(data)
		_st.set_normal(n)
		_st.set_uv(q)
		_st.add_vertex(_xf * (center + Vector3(q.x, q.y, 0)))
	use("solid")


## A flame standing at `foot` (surface "flame": it moves by itself). Leaves the kit on "solid".
func flame(foot: Vector3, width: float, height: float, color: Color) -> void:
	use("flame")
	for k in 3:
		var a := PI * k / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a)) * width * 0.5
		var up := Vector3(0, height, 0)
		quad_uv(foot - d, foot + d, foot + d + up, foot - d + up, color, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	use("solid")


# --- Shapes -----------------------------------------------------------------------------
# Boxes, cylinders, balls and rings are built corner by corner only once, one unit in size, and from
# then on copied, stretched and coloured natively (_stamp): most props are made of nothing else.
# Skinned kits and shapes without thickness still draw them corner by corner (_draw_…).

const THIN := 1e-4
static var _units := {}          # what shape -> Piece


## The unit shape called `key`; `draw` builds it into a kit the first time.
func _unit(key: Array, draw: Callable) -> Piece:
	if not _units.has(key):
		var kit := MeshKit.new()
		kit.smooth = smooth
		draw.call(kit)
		_units[key] = piece("", kit._loose("solid"))
	return _units[key]


## A copy of a unit shape in the current surface, moved and stretched by `at`.
func _stamp(shape: Piece, at: Transform3D, color: Color) -> void:
	var full := _xf * at
	# Its normals, as long as before (as far as one factor for all of them can do that).
	var turn := full.basis.inverse().transposed()
	if shape.along_axes:
		turn = Basis(turn.x.normalized(), turn.y.normalized(), turn.z.normalized())
	else:
		turn = turn.scaled(Vector3.ONE / (turn * shape.n[0]).length())
	if not smooth and _xf.basis.determinant() < 0.0:
		turn = turn.scaled(-Vector3.ONE)
	var lin := color.srgb_to_linear()
	if _alpha >= 0.0:
		lin.a = _alpha
	if not _copied.has(_name):
		_copied[_name] = Heap.new()
	(_copied[_name] as Heap).stamp(shape, full, Transform3D(turn, Vector3.ZERO), lin)


## Axis-aligned box (in the current transform) centred at `center`.
func box(center: Vector3, size: Vector3, color: Color, top_color := Color(0, 0, 0, 0)) -> void:
	var top := color if top_color.a == 0.0 else top_color
	if skinned or minf(size.x, minf(size.y, size.z)) < THIN:
		paint(center, size, top)
		_draw_open_box(center, size, color)
		return
	var at := Transform3D(Basis.from_scale(size), center)
	if top == color:
		_stamp(_unit([&"box"], func(k: MeshKit) -> void:
			k.paint(Vector3.ZERO, Vector3.ONE, Color.WHITE)
			k._draw_open_box(Vector3.ZERO, Vector3.ONE, Color.WHITE)), at, color)
	else:
		_stamp(_unit([&"lid"], func(k: MeshKit) -> void: k.paint(Vector3.ZERO, Vector3.ONE, Color.WHITE)), at, top)
		_stamp(_unit([&"open box"], func(k: MeshKit) -> void: k._draw_open_box(Vector3.ZERO, Vector3.ONE, Color.WHITE)), at, color)


## A box without its upper side (that is paint()).
func _draw_open_box(center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, h.z), center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(-h.x, h.y, -h.z), center + Vector3(h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	quad(p[0], p[1], p[2], p[3], color)      # -Y
	quad(p[3], p[2], p[6], p[7], color)      # +Z
	quad(p[1], p[0], p[4], p[5], color)      # -Z
	quad(p[2], p[1], p[5], p[6], color)      # +X
	quad(p[0], p[3], p[7], p[4], color)      # -X


## Box between two points (a beam/plank), `thickness` is (width, height).
func beam(from: Vector3, to: Vector3, thickness: Vector2, color: Color) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 1e-5:
		return
	var y := dir / length
	var ref := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	push(Transform3D(Basis(x, y, z), from))
	box(Vector3(0, length * 0.5, 0), Vector3(thickness.x, length, thickness.y), color)
	pop()


## Frustum/cylinder along +Y from `base`. r1 = 0 makes a cone.
func cylinder(base: Vector3, height: float, r0: float, r1: float, segments: int, color: Color,
		caps := true, cap_color := Color(0, 0, 0, 0), phase := 0.0) -> void:
	segments = _seg(segments)
	var cc := color if cap_color.a == 0.0 else cap_color
	if skinned or r0 < THIN or height < THIN:
		_draw_mantle(base, height, r0, r1, segments, color, phase)
		if caps:
			_draw_caps(base, height, r0, r1, segments, cc, phase)
		return
	var at := Transform3D(Basis.from_scale(Vector3(r0, height, r0)), base)
	var ratio := r1 / r0 if r1 > THIN else 0.0
	_stamp(_unit([&"mantle", segments, ratio, phase, smooth], func(k: MeshKit) -> void:
		k._draw_mantle(Vector3.ZERO, 1.0, 1.0, ratio, segments, Color.WHITE, phase)), at, color)
	if caps:
		_stamp(_unit([&"caps", segments, ratio, phase], func(k: MeshKit) -> void:
			k._draw_caps(Vector3.ZERO, 1.0, 1.0, ratio, segments, Color.WHITE, phase)), at, cc)


func _draw_mantle(base: Vector3, height: float, r0: float, r1: float, segments: int, color: Color, phase: float) -> void:
	var top := base + Vector3(0, height, 0)
	for i in segments:
		var a0 := phase + TAU * i / segments
		var a1 := phase + TAU * (i + 1) / segments
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n0 := Vector3(d0.x * height, r0 - r1, d0.z * height)
		var n1 := Vector3(d1.x * height, r0 - r1, d1.z * height)
		if r1 > THIN:
			quad_n(base + d0 * r0, top + d0 * r1, top + d1 * r1, base + d1 * r0, n0, n0, n1, n1, color)
		else:
			tri_n(base + d0 * r0, top, base + d1 * r0, n0, n0 + n1, n1, color)


func _draw_caps(base: Vector3, height: float, r0: float, r1: float, segments: int, color: Color, phase: float) -> void:
	var top := base + Vector3(0, height, 0)
	for i in segments:
		var a0 := phase + TAU * i / segments
		var a1 := phase + TAU * (i + 1) / segments
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		if r1 > THIN:
			tri(top, top + d1 * r1, top + d0 * r1, color)
		if r0 > THIN:
			tri(base, base + d0 * r0, base + d1 * r0, color)


## Cylinder between two arbitrary points.
func rod(from: Vector3, to: Vector3, r0: float, r1: float, segments: int, color: Color, caps := true) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 1e-5:
		return
	var y := dir / length
	var ref := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	push(Transform3D(Basis(x, y, z), from))
	cylinder(Vector3.ZERO, length, r0, r1, segments, color, caps)
	pop()


## Low-poly ellipsoid. `jitter` > 0 displaces vertices for an organic look.
func sphere(center: Vector3, radius: Vector3, color: Color, rings := 4, segments := 6,
		jitter := 0.0, seed := 0, bottom_color := Color(0, 0, 0, 0)) -> void:
	rings = _seg(rings)
	segments = _seg(segments)
	var parts := [[0, rings, color]]         # its rows and their colour
	if bottom_color.a > 0.0:
		parts = [[0, rings / 2, color], [rings / 2, rings, bottom_color]]
	for p: Array in parts:
		if skinned or minf(radius.x, minf(radius.y, radius.z)) < THIN:
			_draw_ball(center, radius, p[2], rings, segments, jitter, seed, p[0], p[1])
		else:
			_stamp(_unit([&"ball", rings, segments, jitter, seed if jitter > 0.0 else 0, p[0], p[1], smooth], func(k: MeshKit) -> void:
				k._draw_ball(Vector3.ZERO, Vector3.ONE, Color.WHITE, rings, segments, jitter, seed, p[0], p[1])),
				Transform3D(Basis.from_scale(radius), center), p[2])


## The rows `from` to `to` of a ball with `rings` of them.
func _draw_ball(center: Vector3, radius: Vector3, color: Color, rings: int, segments: int, jitter: float, seed: int, from: int, to: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := []
	var nrm := []
	for r in rings + 1:
		var row := []
		var nrow := []
		var phi := PI * r / rings
		for s in segments:
			var theta := TAU * s / segments + (0.5 * TAU / segments if r % 2 == 1 else 0.0)
			var d := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			if jitter > 0.0 and r > 0 and r < rings:
				d *= 1.0 + rng.randf_range(-jitter, jitter)
			row.append(center + d * radius)
			nrow.append(Vector3(d.x / maxf(radius.x, 1e-5), d.y / maxf(radius.y, 1e-5), d.z / maxf(radius.z, 1e-5)))
		pts.append(row)
		nrm.append(nrow)
	for r in range(from, to):
		for s in segments:
			var s1 := (s + 1) % segments
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r][s1]
			var c: Vector3 = pts[r + 1][s1]
			var d: Vector3 = pts[r + 1][s]
			var na: Vector3 = nrm[r][s]
			var nb: Vector3 = nrm[r][s1]
			var nc: Vector3 = nrm[r + 1][s1]
			var nd: Vector3 = nrm[r + 1][s]
			if r == 0:
				tri_n(a, c, d, na, nc, nd, color)
			elif r == rings - 1:
				tri_n(a, b, d, na, nb, nd, color)
			else:
				quad_n(a, b, c, d, na, nb, nc, nd, color)


## Solid of revolution around +Y; profile points are (radius, y), bottom to top.
func lathe(profile: PackedVector2Array, segments: int, color: Color, phase := 0.0,
		colors: Array = []) -> void:
	segments = _seg(segments)
	# Profile normals (radial, y) per segment; at a joint the average unless it is a crease.
	var seg_n: Array[Vector2] = []
	for i in profile.size() - 1:
		var e := profile[i + 1] - profile[i]
		seg_n.append(Vector2(e.y, -e.x).normalized())
	for i in profile.size() - 1:
		var p0 := profile[i]
		var p1 := profile[i + 1]
		var col: Color = colors[i] if i < colors.size() else color
		var m0 := seg_n[i]
		var m1 := seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > 0.5:
			m0 = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < seg_n.size() - 1 and seg_n[i + 1].dot(seg_n[i]) > 0.5:
			m1 = (seg_n[i + 1] + seg_n[i]).normalized()
		for s in segments:
			var a0 := phase + TAU * s / segments
			var a1 := phase + TAU * (s + 1) / segments
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var b0 := d0 * p0.x + Vector3(0, p0.y, 0)
			var b1 := d1 * p0.x + Vector3(0, p0.y, 0)
			var t0 := d0 * p1.x + Vector3(0, p1.y, 0)
			var t1 := d1 * p1.x + Vector3(0, p1.y, 0)
			var nb0 := d0 * m0.x + Vector3(0, m0.y, 0)
			var nb1 := d1 * m0.x + Vector3(0, m0.y, 0)
			var nt0 := d0 * m1.x + Vector3(0, m1.y, 0)
			var nt1 := d1 * m1.x + Vector3(0, m1.y, 0)
			if p1.x < 0.0001:
				tri_n(b0, t0, b1, nb0, nt0, nb1, col)
			elif p0.x < 0.0001:
				tri_n(b0, t0, t1, nb0, nt0, nt1, col)
			else:
				quad_n(b0, t0, t1, b1, nb0, nt0, nt1, nb1, col)


## Vertical prism from a polygon given as (x, z) points; orientation is normalised.
func prism(poly: PackedVector2Array, y0: float, y1: float, color: Color,
		top_color := Color(0, 0, 0, 0), bottom := false) -> void:
	var tc := color if top_color.a == 0.0 else top_color
	var pts := poly
	if _signed_area(pts) < 0.0:
		pts = poly.duplicate()
		pts.reverse()
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]
		var b := pts[idx[i + 1]]
		var c := pts[idx[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var t := b
			b = c
			c = t
		tri(Vector3(a.x, y1, a.y), Vector3(c.x, y1, c.y), Vector3(b.x, y1, b.y), tc)
		if bottom:
			tri(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(c.x, y0, c.y), color)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		quad(Vector3(a.x, y0, a.y), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y0, b.y), color)


static func _signed_area(poly: PackedVector2Array) -> float:
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	return area * 0.5


## Flat disc on the XZ plane facing +Y.
func disc(center: Vector3, radius: float, segments: int, color: Color) -> void:
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		tri(center, center + Vector3(cos(a1), 0, sin(a1)) * radius,
			center + Vector3(cos(a0), 0, sin(a0)) * radius, color)


## A flat face looking at +Z.
func front(center: Vector3, size: Vector2, color: Color) -> void:
	var h := size * 0.5
	quad(center + Vector3(-h.x, -h.y, 0), center + Vector3(h.x, -h.y, 0), center + Vector3(h.x, h.y, 0), center + Vector3(-h.x, h.y, 0), color)


## Paint on the ground: the upper side of a box, nobody sees the others.
func paint(center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	quad(center + Vector3(-h.x, h.y, -h.z), center + Vector3(-h.x, h.y, h.z), center + Vector3(h.x, h.y, h.z), center + Vector3(h.x, h.y, -h.z), color)


## What is drawn in the XY plane next lies on the floor at `at` (pop() afterwards).
func painted_floor(at: Vector3) -> MeshKit:
	push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at))
	return self


## A round tube along a line of points, joined smoothly at the corners; `closed` joins the ends, too.
func tube(pts: PackedVector3Array, radius: float, sides: int, color: Color, closed := false) -> void:
	var n := pts.size()
	var side := Vector3.ZERO
	var rings: Array[PackedVector3Array] = []      # the directions from the middle to the surface
	for i in n:
		var before := pts[(i - 1 + n) % n] if closed or i > 0 else pts[0]
		var after := pts[(i + 1) % n] if closed or i < n - 1 else pts[n - 1]
		var along := (after - before).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - along * side.dot(along)).normalized()      # carried on along the line
		var up := side.cross(along)
		var ring := PackedVector3Array()
		for k in sides + 1:
			var a := TAU * k / sides
			ring.append(side * cos(a) + up * sin(a))
		rings.append(ring)
	for i in (n if closed else n - 1):
		var j := (i + 1) % n
		for k in sides:
			var a := rings[i][k]
			var b := rings[i][k + 1]
			var c := rings[j][k + 1]
			var d := rings[j][k]
			quad_n(pts[i] + b * radius, pts[i] + a * radius, pts[j] + d * radius, pts[j] + c * radius, b, a, d, c, color)
	if not closed:
		sphere(pts[0], Vector3.ONE * radius, color, 5, sides)
		sphere(pts[n - 1], Vector3.ONE * radius, color, 5, sides)


## Torus around +Y (rings, tyres, life buoys).
func torus(center: Vector3, major: float, minor: float, segments: int, sides: int, color: Color) -> void:
	segments = _seg(segments)
	sides = _seg(sides)
	if skinned or major < THIN or minor < THIN:
		_draw_torus(center, major, minor, segments, sides, color)
	else:
		_stamp(_unit([&"ring", segments, sides, minor / major, smooth], func(k: MeshKit) -> void:
			k._draw_torus(Vector3.ZERO, 1.0, minor / major, segments, sides, Color.WHITE)), Transform3D(Basis.from_scale(Vector3.ONE * major), center), color)


func _draw_torus(center: Vector3, major: float, minor: float, segments: int, sides: int, color: Color) -> void:
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		for j in sides:
			var b0 := TAU * j / sides
			var b1 := TAU * (j + 1) / sides
			var p00 := _torus_point(center, major, minor, a0, b0)
			var p10 := _torus_point(center, major, minor, a1, b0)
			var p11 := _torus_point(center, major, minor, a1, b1)
			var p01 := _torus_point(center, major, minor, a0, b1)
			var r0 := center + Vector3(cos(a0), 0, sin(a0)) * major
			var r1 := center + Vector3(cos(a1), 0, sin(a1)) * major
			quad_n(p00, p01, p11, p10, p00 - r0, p01 - r0, p11 - r1, p10 - r1, color)


func _torus_point(c: Vector3, major: float, minor: float, a: float, b: float) -> Vector3:
	var ring := Vector3(cos(a), 0, sin(a))
	return c + ring * (major + minor * cos(b)) + Vector3(0, minor * sin(b), 0)


## Copies a MeshKit-built mesh (surfaces named after their material) into this kit, moved by
## xf: many small props and trees merged into one mesh cost one draw call per surface.
func add_mesh(mesh: Mesh, xf: Transform3D) -> void:
	var full := _xf * xf
	var turn := Transform3D(full.basis.inverse().transposed(), Vector3.ZERO)
	for p: Piece in pieces(mesh):
		if not _copied.has(p.material):
			_copied[p.material] = Heap.new()
			if not _surfaces.has(p.material):
				use(p.material)
				use("solid")
		(_copied[p.material] as Heap).add(p, full, turn)


## One surface of a mesh, ready to be copied many times.
class Piece extends RefCounted:
	var material: String
	var v: PackedVector3Array
	var n: PackedVector3Array
	var c: PackedColorArray
	var uv: PackedVector2Array          # may be empty
	var face: PackedVector3Array        # may be empty: which way leaf cards look (CUSTOM1, PlantKit)
	var along_axes := false             # it looks along the axes only: a box
	var lighter := []                   # [what is off (metres), its triangles as in i], see lighter_piece
	var lighter_made := false
	var i: PackedVector3Array           # its triangles, see Heap.i


## Surfaces of the same material piled up into one, natively: a town of props takes a blink, vertex
## by vertex in GDScript it took seconds.
class Heap extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()      # empty, or as long as the others
	var face := PackedVector3Array()    # the same
	## The corners of the triangles as numbers from FIRST on. Integers can't be added up natively, but
	## a Transform3D moves floats, and between 2^23 and 2^24 the last bits of a float count upwards
	## one by one: read as integers they are the corner's number (and 0x4B000000).
	var i := PackedVector3Array()
	const FIRST := 8388608.0

	func add(p: Piece, xf: Transform3D, turn: Transform3D) -> void:
		if not p.uv.is_empty() and uv.is_empty():
			uv.resize(v.size())          # zeros for those without
		if not p.face.is_empty() and face.is_empty():
			face.resize(v.size())
		var at := float(v.size())
		i.append_array(Transform3D(Basis(), Vector3(at, at, at)) * p.i)
		v.append_array(xf * p.v)
		n.append_array(turn * p.n)
		c.append_array(p.c)
		if not p.uv.is_empty():
			uv.append_array(p.uv)
		elif not uv.is_empty():
			uv.resize(v.size())
		if not p.face.is_empty():
			face.append_array(turn * p.face)
		elif not face.is_empty():
			face.resize(v.size())

	func as_piece(material: String) -> Piece:
		var p := Piece.new()
		p.material = material
		p.v = v
		p.n = n
		p.c = c
		p.uv = uv
		p.face = face
		p.i = i
		return p

	## A unit shape in one colour (MeshKit._stamp).
	func stamp(p: Piece, xf: Transform3D, turn: Transform3D, colour: Color) -> void:
		var at := float(v.size())
		i.append_array(Transform3D(Basis(), Vector3(at, at, at)) * p.i)
		v.append_array(xf * p.v)
		n.append_array(turn * p.n)
		var one := PackedColorArray()
		one.resize(p.v.size())
		one.fill(colour)
		c.append_array(one)
		if not uv.is_empty():
			uv.resize(v.size())
		if not face.is_empty():
			face.resize(v.size())

	## As a surface's arrays. `plain`: for whoever reads the corners' numbers (lods), a little slower.
	func arrays(plain := false) -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		if not n.is_empty():
			a[Mesh.ARRAY_NORMAL] = n
		if not c.is_empty():
			a[Mesh.ARRAY_COLOR] = c
		if not uv.is_empty():
			a[Mesh.ARRAY_TEX_UV] = uv
		if not face.is_empty():
			a[Mesh.ARRAY_CUSTOM1] = face.to_byte_array().to_float32_array()
		if v.size() <= 65536 and not plain:
			a[Mesh.ARRAY_INDEX] = i.to_byte_array().to_int32_array()      # the engine keeps the lower 16 bits
		else:
			a[Mesh.ARRAY_INDEX] = MeshKit.numbers(i)
		return a


static var _pieces := {}         # mesh -> its surfaces
## While scenery is melted (until forget_pieces) every mesh made keeps its Pieces: to ask the mesh
## for them means waiting for the graphics card, more than a thousand times in a row.
static var melting := false


## The surfaces of a mesh as Pieces, kept for the next copy until forget_pieces().
static func pieces(mesh: Mesh) -> Array:
	if _pieces.has(mesh):
		return _pieces[mesh]
	var out := []
	for k in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(k)
		if a[Mesh.ARRAY_INDEX] == null or (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			var st := SurfaceTool.new()
			st.create_from_arrays(a)
			st.index()
			a = st.commit_to_arrays()
		out.append(piece(mesh.surface_get_name(k) if mesh is ArrayMesh else "solid", a))
	_pieces[mesh] = out
	return out


static func piece(material: String, a: Array) -> Piece:
	var p := Piece.new()
	p.material = material
	p.v = a[Mesh.ARRAY_VERTEX]
	if a[Mesh.ARRAY_NORMAL] != null:
		p.n = a[Mesh.ARRAY_NORMAL]
	if a[Mesh.ARRAY_COLOR] != null and not (a[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
		p.c = a[Mesh.ARRAY_COLOR]
	else:
		p.c.resize(p.v.size())
		p.c.fill(Color.WHITE)
	if a[Mesh.ARRAY_TEX_UV] != null:
		p.uv = a[Mesh.ARRAY_TEX_UV]
	if a[Mesh.ARRAY_CUSTOM1] != null and material == "plant":
		p.face = (a[Mesh.ARRAY_CUSTOM1] as PackedFloat32Array).to_byte_array().to_vector3_array()
	p.along_axes = Array(p.n).all(func(q: Vector3) -> bool: return q.length_squared() > 0.99 and absf(q[q.abs().max_axis_index()]) > 0.999) if p.n.size() < 60 else false
	p.i = corners(a[Mesh.ARRAY_INDEX])
	return p


static func forget_pieces() -> void:
	_pieces.clear()
	melting = false


static var _lasting := {}


## The only surface of a mesh that is copied again and again while playing (trees: TreeField).
static func lasting_piece(mesh: Mesh) -> Piece:
	if not _lasting.has(mesh):
		_lasting[mesh] = piece((mesh as ArrayMesh).surface_get_name(0), mesh.surface_get_arrays(0))
	return _lasting[mesh]


func _seg(n: int) -> int:
	return n if detail == 1.0 else maxi(3, int(round(n * detail)))


## The loose triangles of a surface, corners that are the same once.
func _loose(surface: String) -> Array:
	var st: SurfaceTool = _surfaces[surface]
	st.index()
	return st.commit_to_arrays()


## Builds the ArrayMesh; every surface gets the material of the same name. `lighter`: with lighter
## versions for the distance (lods), for heavy things that keep a mesh of their own.
func commit(lighter := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var keep := melting and not skinned
	var parts := []
	for name: String in _order:
		var arrays: Array
		if _used.has(name):
			arrays = _loose(name)
		if _copied.has(name):
			var heap: Heap = _copied[name]
			if _used.has(name):
				heap.add(piece(name, arrays), Transform3D(), Transform3D())
			arrays = heap.arrays(lighter)
			if keep:
				parts.append(heap.as_piece(name))
		elif keep and _used.has(name):
			parts.append(piece(name, arrays))
		if not arrays.is_empty():
			add_surface(mesh, arrays, name, 0, lods(arrays) if lighter else {})
	if keep:
		_pieces[mesh] = parts
	return mesh


## Corners whose sides meet at a smaller angle may melt into one in the lighter versions (lods):
## the sides of a pole, not those of a box, whose faces would take on each other's light.
const LOD_ANGLE := 62.0


## Lighter versions of a surface for the distance: what they get wrong (metres) -> their triangles.
## The engine takes the lightest that is off by less than a pixel.
static func lods(arrays: Array, angle := LOD_ANGLE, least := 180) -> Dictionary:
	var out := {}
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() < least:
		return out
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays.slice(0, Mesh.ARRAY_CUSTOM0) + [null, null, null, null, null, null, arrays[Mesh.ARRAY_INDEX]])
	im.generate_lods(angle, 0.0, [])
	for k in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, k)] = im.get_surface_lod_indices(0, k)
	return out


const SMALLEST := 60        # corners of triangles: nothing to gain below


## The triangles of a piece where it may be off by `error` metres: worked out once per thing, however
## many of it are melted together.
static func lighter_piece(p: Piece, error: float) -> PackedVector3Array:
	if not p.lighter_made:
		p.lighter_made = true
		if p.i.size() * 3 >= SMALLEST:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = p.v
			arrays[Mesh.ARRAY_NORMAL] = p.n
			if not p.uv.is_empty():
				arrays[Mesh.ARRAY_TEX_UV] = p.uv
			arrays[Mesh.ARRAY_INDEX] = numbers(p.i)
			var got := lods(arrays, LOD_ANGLE, SMALLEST)
			for off: float in got:
				p.lighter.append([off, corners(got[off])])
	var out := p.i
	for l: Array in p.lighter:
		if l[0] <= error:
			out = l[1]
	return out


## Corners' numbers as Heap adds them up, and back.
static func corners(list: PackedInt32Array) -> PackedVector3Array:
	return Transform3D(Basis(), Vector3(Heap.FIRST, Heap.FIRST, Heap.FIRST)) * PackedFloat32Array(Array(list)).to_byte_array().to_vector3_array()


static func numbers(i: PackedVector3Array) -> PackedInt32Array:
	var from_0 := Transform3D(Basis(), Vector3(-Heap.FIRST, -Heap.FIRST, -Heap.FIRST)) * i
	return PackedInt32Array(Array(from_0.to_byte_array().to_float32_array()))


static func add_surface(mesh: ArrayMesh, arrays: Array, name: String, flags := 0, lighter := {}) -> void:
	if arrays[Mesh.ARRAY_CUSTOM1] != null:
		flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lighter, flags)
	var i := mesh.get_surface_count() - 1
	mesh.surface_set_material(i, Materials.get_material(name))
	mesh.surface_set_name(i, name)
