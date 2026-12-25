class_name TerrainBuilder
extends RefCounted
## Builds the ground, water, path and plaza meshes from a ParkMap.
## Ground is written straight into indexed arrays (~100k vertices).

const CHUNK := 65      # metres; the park is four of them wide
const GROUND_COLORS := {
	ParkMap.Ground.GRASS: Color("6fa04a"),
	ParkMap.Ground.PATH: Color("a89a80"),
	ParkMap.Ground.GRAVEL: Color("c3ad86"),
	ParkMap.Ground.SAND: Color("e3cf98"),
	ParkMap.Ground.WATER: Color("4f5a3a"),
	ParkMap.Ground.BANK: Color("7c7a48"),
	ParkMap.Ground.PLAZA: Color("aaa293"),
	ParkMap.Ground.TRAIL: Color("9c8560"),
	ParkMap.Ground.BRIDGE: Color("6c7044"),
	ParkMap.Ground.STONES: Color("4f5a3a"),
	ParkMap.Ground.ROCK: Color("948f86"),
}
const FOREST_GRASS := Color("4f7f3a")
## Bare earth where the lawn is worn (under the grass colour, ground.gdshader).
const SOIL := Color("8a7450")
## Details of the bare ground per kind (ground.gdshader): how pebbly, how earthy it is; the rest is
## sand, x -1 rock.
const GRAINS := {
	ParkMap.Ground.PATH: Vector2(0.6, 0.0), ParkMap.Ground.GRAVEL: Vector2(1.0, 0.0), ParkMap.Ground.TRAIL: Vector2(0.2, 0.8),
	ParkMap.Ground.BANK: Vector2(0.15, 0.85), ParkMap.Ground.WATER: Vector2(0.5, 0.5), ParkMap.Ground.STONES: Vector2(0.5, 0.5),
	ParkMap.Ground.BRIDGE: Vector2(0.3, 0.7), ParkMap.Ground.GRASS: Vector2(0.0, 1.0), ParkMap.Ground.ROCK: Vector2(-1.0, 0.0),
}
## The Möwenbucht's sand (paler than a sandpit) and its sea floor from the shallows to the deep.
const COAST_SAND := Color("dfcda6")
const SEA_BED := Color("c9b98f")
const SEA_DEEP := Color("6f7f74")
## Sand overgrown with marram grass on the dunes.
const DUNE_GRASS := Color("b7b682")
const PATH_COLORS := {"main": Color("c4b79e"), "side": Color("d2bf96"), "trail": Color("a78b62")}
## Surface pattern per path kind (Materials.PATTERNS).
const PATH_SURFACES := {"main": "paved", "side": "gravel", "trail": "earth"}

var map: ParkMap


func _init(park_map: ParkMap) -> void:
	map = park_map


func build(parent: Node3D) -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	parent.add_child(ground)
	build_chunks(ground, ParkMap.PARK_X0, ParkMap.CITY_X0, 0, ParkMap.COAST_Z0)
	parent.add_child(_water())
	parent.add_child(paths_mesh(map.paths))
	parent.add_child(plazas_mesh(ParkLayout.PLAZAS, ParkLayout.AREAS))
	parent.add_child(_surroundings())
	parent.add_child(_east_surroundings)


## Ground meshes for the cells of columns x0..x1 and rows z0..z1 (exclusive), in chunks.
func build_chunks(parent: Node3D, x0: int, x1: int, z0: int, z1: int) -> void:
	for cz in range(z0, z1, CHUNK):
		for cx in range(x0, x1, CHUNK):
			var mi := MeshInstance3D.new()
			mi.mesh = _ground_chunk(cx, cz, mini(cx + CHUNK, x1), mini(cz + CHUNK, z1))
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## One chunk: a vertex per grid point, shared by its cells, so slopes are smooth and the kinds of
## ground run into each other. A vertex carries the colour of the bare ground around it (alpha:
## how much of it is grass, whose colour is the season's) and its grain (UV, GRAINS).
func _ground_chunk(cx: int, cz: int, x_end: int, z_end: int) -> ArrayMesh:
	var nx := x_end - cx
	var nz := z_end - cz
	var vw := nx + 1
	var count := vw * (nz + 1)
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	colors.resize(count)
	uvs.resize(count)
	# Lawn as far as nothing else is said …
	var soil := SOIL.srgb_to_linear()
	soil.a = 1.0
	colors.fill(soil)
	uvs.fill(Vector2(0.0, 1.0))
	# … and at the corners of every other cell (one more on every side) the mean of the bare ones round it.
	var bare := {}       # vertex -> [colours added up, grains, how many]
	for z in nz + 2:
		var gz := clampi(cz + z - 1, 0, ParkMap.H - 1)
		var row := gz * ParkMap.W
		for x in nx + 2:
			var gx := clampi(cx + x - 1, 0, ParkMap.W - 1)
			var kind := map.ground[row + gx]
			if kind == ParkMap.Ground.GRASS:
				continue
			kind = _shown_kind(gx, gz, kind)
			if kind == ParkMap.Ground.GRASS:
				continue
			var colour := _cell_colour(gx, gz, kind)
			var grain: Vector2 = GRAINS.get(kind, Vector2.ZERO)
			for corner in 4:
				var vx := x - 1 + (corner & 1)
				var vz := z - 1 + (corner >> 1)
				if vx < 0 or vz < 0 or vx > nx or vz > nz:
					continue
				var v := vz * vw + vx
				if bare.has(v):
					var sum: Array = bare[v]
					sum[0] += colour
					sum[1] += grain
					sum[2] += 1
				else:
					bare[v] = [colour, grain, 1]
	for v: int in bare:
		var sum: Array = bare[v]
		var n: int = sum[2]
		var colour: Color = sum[0] / float(n)
		colour.a = 1.0 - n * 0.25
		colors[v] = colour
		uvs[v] = (sum[1] as Vector2) / n
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	verts.resize(count)
	normals.resize(count)
	var heights := map.heights
	var hw := ParkMap.W + 1
	var i := 0
	var burg := cz < ParkMap.FAIR_Z0 and cx < ParkMap.PARK_X0
	for z in nz + 1:
		var vz := cz + z
		var here := vz * hw + cx
		var up := (maxi(vz - 1, 0) - vz) * hw
		var down := (mini(vz + 1, ParkMap.H) - vz) * hw
		var at := Vector3(ParkMap.ORIGIN.x + cx, 0.0, ParkMap.ORIGIN.y + vz)
		for x in vw:
			at.y = heights[here]
			verts[i] = at
			normals[i] = Vector3(heights[here - (1 if cx + x > 0 else 0)] - heights[here + (1 if cx + x < ParkMap.W else 0)], 2.0,
				heights[here + up] - heights[here + down]).normalized()
			if burg:
				var p := Vector2(at.x, at.z)
				var rise := BurgLayout.crag(p)
				if rise != 0.0:
					verts[i].y += rise
					normals[i] = (normals[i] / normals[i].y - Vector3(BurgLayout.crag(p + Vector2(1, 0)) - BurgLayout.crag(p - Vector2(1, 0)), 0,
						BurgLayout.crag(p + Vector2(0, 1)) - BurgLayout.crag(p - Vector2(0, 1))) * 0.5).normalized()
			at.x += 1.0
			here += 1
			i += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = _ground_corners(nx, nz, (cx + cz) % 2)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Materials.get_material("ground"))
	return mesh


static var _corners := {}      # Vector3i(cells across, cells down, which diagonal comes first) -> triangles


## The triangles of nx by nz cells, clockwise from above; the diagonal alternates for a less regular surface.
static func _ground_corners(nx: int, nz: int, odd: int) -> PackedInt32Array:
	var key := Vector3i(nx, nz, odd)
	if _corners.has(key):
		return _corners[key]
	var indices := PackedInt32Array()
	indices.resize(nx * nz * 6)
	var i := 0
	for z in nz:
		for x in nx:
			var a := z * (nx + 1) + x
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			if (x + z + odd) % 2 == 0:
				indices[i] = a; indices[i + 1] = b; indices[i + 2] = d
				indices[i + 3] = a; indices[i + 4] = d; indices[i + 5] = c
			else:
				indices[i] = a; indices[i + 1] = b; indices[i + 2] = c
				indices[i + 3] = b; indices[i + 4] = d; indices[i + 5] = c
			i += 6
	_corners[key] = indices
	return indices


## The kind a cell is drawn as: under the smooth path surfaces the ground beside them.
func _shown_kind(x: int, z: int, kind: int) -> int:
	var under := _under_ribbon(x, z, kind)
	if under < 0:
		return kind
	if under == ParkMap.Ground.GRASS and z >= ParkMap.COAST_Z0 and ParkMap.ORIGIN.y + z > CoastLayout.PROMENADE_Z + 3.0:
		return ParkMap.Ground.SAND
	return under


## Linear colour of a cell; alpha 1: grass (its colour comes from the season's palette).
func _cell_colour(x: int, z: int, kind: int) -> Color:
	if _linear.is_empty():
		for k: int in GROUND_COLORS:
			var c: Color = GROUND_COLORS[k].srgb_to_linear()
			c.a = 1.0 if k == ParkMap.Ground.GRASS else 0.0
			_linear[k] = c
	if z >= ParkMap.COAST_Z0 and kind != ParkMap.Ground.GRASS:
		if kind == ParkMap.Ground.SAND:
			var dune := CoastLayout.dune(ParkMap.cell_center(Vector2i(x, z)))
			return _sheer(COAST_SAND.srgb_to_linear().lerp(DUNE_GRASS.srgb_to_linear(), clampf(dune * 1.4, 0.0, 0.8)))
		if kind == ParkMap.Ground.WATER or kind == ParkMap.Ground.BRIDGE:
			var depth := ParkLayout.WATER_Y - map.heights[z * (ParkMap.W + 1) + x]
			return _sheer(COAST_SAND.srgb_to_linear().lerp(SEA_BED.srgb_to_linear(), clampf(depth * 4.0, 0.0, 1.0))
				.lerp(SEA_DEEP.srgb_to_linear(), clampf((depth - 0.5) / 3.0, 0.0, 1.0)))
	return _linear.get(kind, _linear[ParkMap.Ground.PLAZA])


static var _linear := {}   # ground kind -> linear colour


static func _sheer(c: Color) -> Color:
	c.a = 0.0
	return c


## A path cell that the smooth path surface covers: drawn as grass (or as the ground of an area
## the path runs through, "keep_paths"), so the 1 m cells never show as a staircase along the
## path edges. -1: drawn as it is.
func _under_ribbon(x: int, z: int, kind: int) -> int:
	if kind != ParkMap.Ground.PATH and kind != ParkMap.Ground.GRAVEL and kind != ParkMap.Ground.TRAIL:
		return -1
	var idx := z * ParkMap.W + x
	if map.path_dist[idx] > 0.0 or kind != map.path_ground(idx):
		return -1
	var p := ParkMap.cell_center(Vector2i(x, z))
	var areas := ParkLayout.AREAS
	if p.x < ParkLayout.FAIR_EDGE:
		areas = BurgLayout.AREAS if p.y < ParkLayout.FOREST_EDGE else FairLayout.AREAS
	for key: String in areas:
		var area: Dictionary = areas[key]
		var size: Vector2 = area["size"]
		if p.distance_squared_to(area["pos"]) > (size.length_squared() * 0.25 + size.length() * 1.5 + 2.5):
			continue             # nowhere near it (its corners, the two metres round it)
		if area.get("keep_paths", false) and ParkMap.in_rect(p, area["pos"], area["size"], area["rot"]):
			var under := ParkMap.ground_kind(area["ground"])
			return (under if under >= 0 else ParkMap.Ground.GRASS) if not _skip_path_point(p) else -1
		if area["ground"] != "grass" and ParkMap.in_rect(p, area["pos"], area["size"] + Vector2(2, 2), area["rot"]):
			return -1    # keep gravel and dirt yards whole where a path runs into them
	return ParkMap.Ground.GRASS if not _skip_path_point(p) else -1


func _water() -> Node3D:
	var root := Node3D.new()
	root.name = "Water"
	var kit := MeshKit.new()
	kit.use("water")
	var y := ParkLayout.WATER_Y
	var col := Color("3d8aa0")
	for line: PackedVector2Array in map.water_lines():
		var half := ParkLayout.CREEK_HALF_WIDTH + 1.6
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			if _in_pond(a, 0.9) and _in_pond(b, 0.9):
				continue
			var na := normal_at(line, i) * half
			var nb := normal_at(line, i + 1) * half
			kit.quad(Vector3(a.x + na.x, y, a.y + na.y), Vector3(b.x + nb.x, y, b.y + nb.y),
				Vector3(b.x - nb.x, y, b.y - nb.y), Vector3(a.x - na.x, y, a.y - na.y), col)
	# Ponds as ellipse fans.
	for pond: Array in ParkLayout.ponds():
		var c: Vector2 = pond[0]
		var r: Vector2 = pond[1] + Vector2(1.6, 1.6)
		var n := 40
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			kit.tri(Vector3(c.x, y, c.y), Vector3(c.x + cos(a1) * r.x, y, c.y + sin(a1) * r.y),
				Vector3(c.x + cos(a0) * r.x, y, c.y + sin(a0) * r.y), col)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


static func _in_pond(p: Vector2, k: float) -> bool:
	for pond: Array in ParkLayout.ponds():
		if ((p - pond[0]) / pond[1]).length() < k:
			return true
	return false


## Left-pointing unit normal of a polyline at point i.
static func normal_at(line: PackedVector2Array, i: int, closed := false) -> Vector2:
	var n := line.size()
	var prev := line[(i - 1 + n) % n] if (closed or i > 0) else line[i]
	var next := line[(i + 1) % n] if (closed or i < n - 1) else line[i]
	var t := (next - prev).normalized()
	return Vector2(-t.y, t.x)


## Smooth surfaces of `list` (path polylines as ParkMap.paths).
func paths_mesh(list: Array) -> Node3D:
	var kit := MeshKit.new()
	var lifts := path_lifts(list)
	for index in list.size():
		var path: Dictionary = list[index]
		var pts: PackedVector2Array = path["points"]
		var closed: bool = path["closed"]
		var half: float = path["width"] * 0.5
		var col: Color = PATH_COLORS[path["kind"]]
		var surface: String = PATH_SURFACES[path["kind"]]
		var lift := lifts[index]
		var curb: bool = path["kind"] == "main"
		var n := pts.size()
		var offs := PackedVector2Array()
		for i in n:
			offs.append(_miter_at(pts, i, closed))
		var segs := n if closed else n - 1
		var along := 0.0     # metres from the start, the u of the surface pattern
		for i in segs:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			var oa := offs[i]
			var ob := offs[(i + 1) % n]
			var seg := a.distance_to(b)
			# Short pieces that follow the terrain; ends are clipped exactly at bridges.
			var steps := maxi(1, ceili(seg / 0.8))
			for k in steps:
				var t0 := float(k) / steps
				var t1 := float(k + 1) / steps
				var skip0 := _skip_path_point(a.lerp(b, t0))
				var skip1 := _skip_path_point(a.lerp(b, t1))
				if skip0 and skip1:
					continue
				if skip0 != skip1:
					var lo := t0
					var hi := t1
					for it in 10:
						var mid := (lo + hi) * 0.5
						if _skip_path_point(a.lerp(b, mid)) == skip0:
							lo = mid
						else:
							hi = mid
					if skip0:
						t0 = hi
					else:
						t1 = lo
				kit.use(surface)
				_ribbon(kit, a.lerp(b, t0), a.lerp(b, t1), oa.lerp(ob, t0) * half, oa.lerp(ob, t1) * half, half, lift, col, curb,
					along + t0 * seg, along + t1 * seg)
			along += seg
		if not closed:
			# Round ends, so paths meet other paths and plazas without square corners.
			kit.use(surface)
			for e: Array in [[pts[0], pts[0] - pts[1], 0.0], [pts[n - 1], pts[n - 1] - pts[n - 2], along]]:
				var c: Vector2 = e[0]
				if not _skip_path_point(c):
					_end_cap(kit, c, (e[1] as Vector2).normalized(), half, lift, col, e[2])
	var mi := MeshInstance3D.new()
	mi.name = "Paths"
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How far each path of `list` lies above the ground. Where paths overlap the higher one shows:
## main paths above side paths above trails, so a trail ends under the paving instead of
## cutting through it. Within a kind each path a little higher than the one before.
static func path_lifts(list: Array) -> PackedFloat32Array:
	var lifts := PackedFloat32Array()
	lifts.resize(list.size())
	var lift := 0.05
	for kind: String in ["trail", "side", "main"]:
		for i in list.size():
			if list[i]["kind"] == kind:
				lift += 0.0015
				lifts[i] = lift
		lift += 0.01
	return lifts


## Left offset at point i of a path, scaled at bends so the path keeps its width.
static func _miter_at(pts: PackedVector2Array, i: int, closed: bool) -> Vector2:
	var avg := normal_at(pts, i, closed)
	var n := pts.size()
	if not closed and (i == 0 or i == n - 1):
		return avg
	var t := (pts[(i + 1) % n] - pts[i]).normalized()
	var d := avg.dot(Vector2(-t.y, t.x))
	return avg / maxf(d, 0.5)


## One piece of path surface from a to b (left offsets oa, ob), with curbs on main paths.
## ua, ub: distance along the path at a and b (u of the pattern; v is metres left of the middle).
func _ribbon(kit: MeshKit, a: Vector2, b: Vector2, oa: Vector2, ob: Vector2, half: float, lift: float, col: Color, curb: bool,
		ua: float, ub: float) -> void:
	kit.quad_uv(_on_ground(a + oa, lift), _on_ground(b + ob, lift), _on_ground(b - ob, lift), _on_ground(a - oa, lift), col,
		Vector2(ua, half), Vector2(ub, half), Vector2(ub, -half), Vector2(ua, -half))
	if not curb:
		return
	# Low curb stones along both edges, except where another path joins.
	kit.use("curb")
	var edge := col.darkened(0.18)
	var k := (half - 0.18) / half
	var ck := (half - 0.09) / half
	var y := lift + 0.06
	var u0 := Vector2(ua, 0)
	var u1 := Vector2(ub, 0)
	for side: float in [1.0, -1.0]:
		if _path_dist_smooth(a + oa * ck * side) < -0.3 or _path_dist_smooth(b + ob * ck * side) < -0.3:
			continue
		var o0 := a + oa * side
		var o1 := b + ob * side
		var i0 := a + oa * k * side
		var i1 := b + ob * k * side
		# Top and the outer face down into the ground, so the curb never floats or sinks.
		var top0 := _on_ground(o0, y)
		var top1 := _on_ground(o1, y)
		var low0 := _on_ground(o0, -0.12)
		var low1 := _on_ground(o1, -0.12)
		if side < 0:
			kit.quad_uv(_on_ground(i0, y), _on_ground(i1, y), top1, top0, edge, u0, u1, u1, u0)
			kit.quad_uv(top0, top1, low1, low0, edge.darkened(0.1), u0, u1, u1, u0)
		else:
			kit.quad_uv(top0, top1, _on_ground(i1, y), _on_ground(i0, y), edge, u0, u1, u1, u0)
			kit.quad_uv(top0, low0, low1, top1, edge.darkened(0.1), u0, u0, u1, u1)


## Distance to the nearest path edge, interpolated between cell centres (the cell value
## alone is off by up to half a metre, which broke curbs into dashes).
func _path_dist_smooth(p: Vector2) -> float:
	var f := p - ParkMap.ORIGIN - Vector2(0.5, 0.5)
	var x := clampi(int(floor(f.x)), 0, ParkMap.W - 2)
	var z := clampi(int(floor(f.y)), 0, ParkMap.H - 2)
	var tx := clampf(f.x - x, 0.0, 1.0)
	var tz := clampf(f.y - z, 0.0, 1.0)
	var i := z * ParkMap.W + x
	var d := map.path_dist
	return lerpf(lerpf(d[i], d[i + 1], tx), lerpf(d[i + ParkMap.W], d[i + ParkMap.W + 1], tx), tz)


## Half disc at an open path end, pointing along out; u is the distance along the path there.
func _end_cap(kit: MeshKit, c: Vector2, out: Vector2, half: float, lift: float, col: Color, u: float) -> void:
	var left := Vector2(-out.y, out.x)
	# u grows away from the path start: backwards at the start, forwards at the end.
	var dir := -1.0 if u == 0.0 else 1.0
	var steps := 8
	var centre := _on_ground(c, lift)
	for s in steps:
		var a0 := PI * s / steps
		var a1 := PI * (s + 1) / steps
		var p0 := c + (left * cos(a0) + out * sin(a0)) * half
		var p1 := c + (left * cos(a1) + out * sin(a1)) * half
		var uv0 := Vector2(u + dir * sin(a0) * half, cos(a0) * half * dir)
		var uv1 := Vector2(u + dir * sin(a1) * half, cos(a1) * half * dir)
		kit.tri_uv(centre, _on_ground(p0, lift), _on_ground(p1, lift), col, Vector2(u, 0), uv0, uv1)


func _skip_path_point(p: Vector2) -> bool:
	if not ParkMap.in_bounds(p, 0.5) or p.x > ParkLayout.CITY_EDGE - 0.5:
		return true
	if map.water_dist_at(p.x, p.y) < 0.6:
		return true
	return not map.bridge_at(p).is_empty()


func _on_ground(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, map.height_at(p.x, p.y) + lift, p.y)


## Round plazas (stone rings) and paved areas, as ParkLayout.PLAZAS and AREAS.
func plazas_mesh(plazas: Dictionary, areas: Dictionary) -> Node3D:
	var kit := MeshKit.new()
	var stone := Color("c4bbab")
	for key: String in plazas:
		var pl: Dictionary = plazas[key]
		var c: Vector2 = pl["pos"]
		var r: float = pl["r"]
		var y := map.height_at(c.x, c.y) + 0.07
		# Stones in rings around the centre (surface shader); UV is the offset from the centre.
		kit.use("rings")
		var rings := maxi(2, int(r / 1.2))
		for ring in rings:
			var r0 := r * ring / rings
			var r1 := r * (ring + 1) / rings
			var sectors := 8 + ring * 6
			for s in sectors:
				var a0 := TAU * s / sectors
				var a1 := TAU * (s + 1) / sectors
				var d0 := Vector2(cos(a0), sin(a0))
				var d1 := Vector2(cos(a1), sin(a1))
				var p0 := Vector3(c.x + d0.x * r0, y, c.y + d0.y * r0)
				var p1 := Vector3(c.x + d1.x * r0, y, c.y + d1.y * r0)
				var p2 := Vector3(c.x + d1.x * r1, y, c.y + d1.y * r1)
				var p3 := Vector3(c.x + d0.x * r1, y, c.y + d0.y * r1)
				if ring == 0:
					kit.tri_uv(p0, p2, p3, stone, Vector2.ZERO, d1 * r1, d0 * r1)
				else:
					kit.quad_uv(p0, p1, p2, p3, stone, d0 * r0, d1 * r0, d1 * r1, d0 * r1)
		# Border ring of curb stones.
		kit.use("curb")
		var n := 48
		for s in n:
			var a0 := TAU * s / n
			var a1 := TAU * (s + 1) / n
			var o0 := Vector3(c.x + cos(a0) * (r + 0.3), y + 0.04, c.y + sin(a0) * (r + 0.3))
			var o1 := Vector3(c.x + cos(a1) * (r + 0.3), y + 0.04, c.y + sin(a1) * (r + 0.3))
			var i0 := Vector3(c.x + cos(a0) * r, y + 0.04, c.y + sin(a0) * r)
			var i1 := Vector3(c.x + cos(a1) * r, y + 0.04, c.y + sin(a1) * r)
			var u0 := Vector2(a0 * (r + 0.15), 0)
			var u1 := Vector2(a1 * (r + 0.15), 0)
			kit.quad_uv(i0, i1, o1, o0, Color("8f877a"), u0, u1, u1, u0)
	kit.use("paved")
	for key: String in areas:
		var area: Dictionary = areas[key]
		if area["ground"] != "plaza":
			continue
		var c2: Vector2 = area["pos"]
		var size: Vector2 = area["size"]
		var y2 := map.height_at(c2.x, c2.y) + 0.07
		for i in int(size.x):
			for j in int(size.y):
				var x0 := c2.x - size.x * 0.5 + i
				var z0 := c2.y - size.y * 0.5 + j
				kit.quad_uv(Vector3(x0, y2, z0), Vector3(x0, y2, z0 + 1), Vector3(x0 + 1, y2, z0 + 1), Vector3(x0 + 1, y2, z0), stone,
					Vector2(x0, z0), Vector2(x0, z0 + 1), Vector2(x0 + 1, z0 + 1), Vector2(x0 + 1, z0))
	var mi := MeshInstance3D.new()
	mi.name = "Plazas"
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Sidewalk and streets around the park and the Westpark, forest floor around the Nordwald.
## Everything east of the park fence goes into "EastSurroundings", which gives way to the
## Oststadt when it loads. The Westpark's own ground is FairBackdrop / FairBuilder.
func _surroundings() -> Node3D:
	var west := MeshKit.new()
	var east := MeshKit.new()
	var kits := [west, east]
	var lo := ParkLayout.WORLD_MIN
	var hi := ParkLayout.NATURE_MAX
	var fl := ParkLayout.FAIR_MIN.x
	var edge := ParkLayout.FOREST_EDGE
	var walk := 5.0
	var street := 14.0
	var far := 700.0
	var outer := walk + street
	var pave := Color("b9b4aa")
	var asphalt := Color("4a4a4e")
	var city := Color("8d8a82")
	var forest := FOREST_GRASS.darkened(0.1)
	# Sidewalks along the south of the Westpark, the west of the Westpark and the east of the park
	# (pavers along the walk), streets beyond them (asphalt). South of the park lies the
	# Möwenbucht (its own ground; the sea and its shores: CoastBackdrop).
	var cw := ParkLayout.COAST_MIN.x
	var ce := ParkLayout.COAST_MAX.x
	_split(kits, "paved", fl - walk, hi.y, cw, hi.y + walk, 0.02, pave, 1)
	_split(kits, "paved", ce, hi.y, hi.x + walk, hi.y + walk, 0.02, pave, 1)
	_split(kits, "paved", fl - walk, edge, fl, hi.y, 0.02, pave, 2)
	_split(kits, "paved", hi.x, edge, hi.x + walk, hi.y, 0.02, pave, 2)
	_split(kits, "solid", hi.x, lo.y - 40.0, hi.x + walk, edge, 0.02, forest, 3)
	_split(kits, "asphalt", fl - outer, hi.y + walk, cw, hi.y + outer, 0.0, asphalt)
	_split(kits, "asphalt", ce, hi.y + walk, hi.x + outer, hi.y + outer, 0.0, asphalt)
	_split(kits, "asphalt", fl - outer, edge, fl - walk, hi.y + walk, 0.0, asphalt)
	_split(kits, "asphalt", hi.x + walk, lo.y - 40.0, hi.x + outer, hi.y + walk, 0.0, asphalt)
	# Lane markings.
	var mid := walk + street * 0.5
	var t := fl - outer + 3.0
	while t < hi.x + outer - 3.0:
		if t > cw - 3.0 and t < ce:
			t += 6.0
			continue
		var k: MeshKit = east if t > ParkLayout.CITY_EDGE else west
		k.use("solid")
		k.paint(Vector3(t, 0.015, hi.y + mid), Vector3(3.0, 0.01, 0.2), Color("e8e2c8"))
		t += 6.0
	t = edge + 2.0
	while t < hi.y + walk:
		west.use("solid")
		west.paint(Vector3(fl - mid, 0.015, t), Vector3(0.2, 0.01, 3.0), Color("e8e2c8"))
		t += 6.0
	t = lo.y - 38.0
	while t < hi.y + walk:
		east.use("solid")
		east.paint(Vector3(hi.x + mid, 0.015, t), Vector3(0.2, 0.01, 3.0), Color("e8e2c8"))
		t += 6.0
	# City ground beyond the streets; forest floor north of the park, west of the Ritterburg and
	# between the streets in the east.
	# South of the streets: the town west of the bay up to the cliff, the harbour town's ground
	# east of it (CoastBackdrop); the sea beyond.
	_split(kits, "solid", -far, hi.y + outer, cw - 100.0, CoastBackdrop.CLIFF.end.y, 0.02, city)
	_split(kits, "solid", cw - 100.0, hi.y + outer, cw, CoastBackdrop.CLIFF.position.y, 0.02, city)
	_split(kits, "solid", CoastBackdrop.TOWN.end.x, hi.y + outer, far, CoastBackdrop.TOWN.end.y + 6.0, 0.02, city)
	_split(kits, "solid", -far, edge, fl - outer, hi.y + outer, 0.02, city)
	_split(kits, "solid", hi.x + outer, edge, far, hi.y + outer, 0.02, city)
	# West of the Nordwald lies the Ritterburg (its own ground, BurgBackdrop until it is loaded).
	_split(kits, "solid", -far, -far, ParkLayout.BURG_MIN.x, edge, 0.02, forest, 3)
	_split(kits, "solid", ParkLayout.BURG_MIN.x, -far, lo.x, ParkLayout.BURG_MIN.y, 0.02, forest, 3)
	_split(kits, "solid", hi.x + outer, -far, far, edge, 0.02, forest, 3)
	_split(kits, "solid", lo.x, -far, hi.x + outer, lo.y - 40.0, 0.02, forest, 3)
	_split(kits, "solid", lo.x, lo.y - 40.0, hi.x, lo.y, 0.02, forest, 3)
	var mi := MeshInstance3D.new()
	mi.name = "Surroundings"
	mi.mesh = west.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var em := MeshInstance3D.new()
	em.name = "EastSurroundings"
	em.mesh = east.commit()
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_east_surroundings = em
	return mi


var _east_surroundings: MeshInstance3D


## A rectangle cut at the park's east fence: the west part into kits[0], the east part into
## kits[1]. uv: 0 none, 1 pavers along x, 2 pavers along z, 3 woods to the horizon (rock.gdshader).
static func _split(kits: Array, surface: String, x0: float, z0: float, x1: float, z1: float, y: float, col: Color, uv := 0) -> void:
	var cut := ParkLayout.CITY_EDGE
	var parts := [[x0, minf(x1, cut), kits[0]], [maxf(x0, cut), x1, kits[1]]]
	for part: Array in parts:
		var a: float = part[0]
		var b: float = part[1]
		if b - a < 0.01:
			continue
		var kit: MeshKit = part[2]
		kit.use("rock" if uv == 3 else surface, 0.0 if uv == 3 else -1.0)
		if uv == 0 or uv == 3:
			ground_rect(kit, a, z0, b, z1, y, col, TILE if minf(b - a, z1 - z0) < 40.0 else 60.0)
		else:
			ground_rect_uv(kit, a, z0, b, z1, y, col, uv == 1)


## Flat ground is cut into tiles of at most TILE metres: haze and the shadows of the clouds are
## worked out at their corners (light.gdshaderinc), and near the camera a street in one piece had
## the haze of its far end.
const TILE := 18.0


## Calls f(x0, z0, x1, z1) for every tile of a rectangle.
static func tiles(x0: float, z0: float, x1: float, z1: float, f: Callable, size := TILE) -> void:
	var nx := maxi(1, ceili((x1 - x0) / size))
	var nz := maxi(1, ceili((z1 - z0) / size))
	for iz in nz:
		for ix in nx:
			f.call(lerpf(x0, x1, float(ix) / nx), lerpf(z0, z1, float(iz) / nz), lerpf(x0, x1, float(ix + 1) / nx), lerpf(z0, z1, float(iz + 1) / nz))


## Flat rectangle with UV in metres for patterns: u along x or along z.
static func ground_rect_uv(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, col: Color, along_x: bool) -> void:
	var uv := func(x: float, z: float) -> Vector2: return Vector2(x, z) if along_x else Vector2(z, x)
	tiles(x0, z0, x1, z1, func(a: float, b: float, c: float, d: float) -> void:
		kit.quad_uv(Vector3(a, y, b), Vector3(a, y, d), Vector3(c, y, d), Vector3(c, y, b), col, uv.call(a, b), uv.call(a, d), uv.call(c, d), uv.call(c, b)))


## Flat rectangle from (x0, z0) to (x1, z1), facing up.
static func ground_rect(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, col: Color, size := TILE) -> void:
	tiles(x0, z0, x1, z1, func(a: float, b: float, c: float, d: float) -> void:
		kit.quad(Vector3(a, y, b), Vector3(a, y, d), Vector3(c, y, d), Vector3(c, y, b), col), size)
