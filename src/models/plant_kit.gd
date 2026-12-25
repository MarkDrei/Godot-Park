class_name PlantKit
extends RefCounted
## Builds a plant as one surface ("plant", plant.gdshader, one draw call): wood as thin tubes,
## leaves as cards that carry a twig of the plants atlas (assets/textures/plants.png, drawn by
## tools/textures). Cards turn their faces outwards at a slant and are lit as if they were the
## round crown they make up. The shader gives them the season's colours (SeasonPalette), swaps
## them for blossoming or bare twigs, and lets them sway.
##
## Vertex colour: r light (0 deep inside the crown), g random per card, b kind (SeasonPalette.row
## / 31), a sway. UV: the atlas, or x from 2 on for wood (round the branch, along it in metres).

const CELLS := ["oak", "maple", "chestnut", "birch", "ovate", "blossom", "willow", "twig",
	"fir", "pine", "hedge", "fern", "far", "far_blossom", "flowering", "reed"]
## Keeps the neighbouring cells of the atlas out of a card.
const INSET := 0.012

var rng: RandomNumberGenerator
var far := false                    # the light version for trees far away: fewer, larger cards
var tiny := false                   # the lightest one, for trees a few pixels wide

var _kind := 0.0
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _face := PackedVector3Array()   # which way a card itself looks (CUSTOM1; 0: not a card)
var _i := PackedInt32Array()


func _init(kind: String, random_seed: int, far_version := false, tiny_version := false) -> void:
	_kind = SeasonPalette.row(kind) / 31.0
	rng = RandomNumberGenerator.new()
	rng.seed = random_seed * 7919 + 17
	far = far_version or tiny_version
	tiny = tiny_version


## A branch through `points` with a radius per point.
func tube(points: Array[Vector3], radii: Array[float], sides := 6, sway := 0.0) -> void:
	var first := _v.size()
	var along := 0.0
	var x := Vector3.RIGHT
	for k in points.size():
		var dir := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		x = (x - dir * x.dot(dir))
		x = x.normalized() if x.length_squared() > 1e-4 else dir.cross(Vector3.FORWARD).normalized()
		var z := dir.cross(x)
		if k > 0:
			along += points[k].distance_to(points[k - 1])
		var t := float(k) / maxi(1, points.size() - 1)
		for s in sides + 1:
			var a := TAU * s / sides
			var d := x * cos(a) + z * sin(a)
			_v.append(points[k] + d * radii[k])
			_n.append(d)
			_c.append(Color(1.0, 0.5, _kind, sway * t))
			_uv.append(Vector2(2.0 + float(s) / sides, along))
			_face.append(Vector3.ZERO)
	for k in points.size() - 1:
		for s in sides:
			var a := first + k * (sides + 1) + s
			var b := a + sides + 1
			_i.append_array([a, a + 1, b, a + 1, b + 1, b])


## A bent branch from `a` to `b`, sagging or rising by `bow` in the middle.
func branch(a: Vector3, b: Vector3, r0: float, r1: float, bow := 0.0, sides := 5, sway := 0.0) -> void:
	if tiny:
		return
	var m := (a + b) * 0.5 + Vector3(rng.randf_range(-0.08, 0.08), bow, rng.randf_range(-0.08, 0.08)) * a.distance_to(b)
	if far:
		tube([a, b], [r0, r1], 3, sway)
	else:
		tube([a, m, b], [r0, lerpf(r0, r1, 0.45), r1], sides, sway)


## A trunk with a flared foot and roots.
func trunk(height: float, radius: float, lean := Vector3.ZERO, flare := 1.55) -> void:
	var top := Vector3(0, height, 0) + lean
	if far:
		tube([Vector3(0, -0.1, 0), top], [radius * 1.25, radius * 0.6], 3 if tiny else 5)
		return
	tube([Vector3(0, -0.15, 0), Vector3(0, 0.12, 0), Vector3(0, 0.45, 0) + lean * 0.05, top * 0.5, top],
		[radius * flare, radius * (flare * 0.55 + 0.6), radius * 1.06, radius * 0.88, radius * 0.62], 8)
	for k in 3:
		var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		tube([Vector3(0, 0.34, 0) + d * radius * 0.7, Vector3(0, 0.08, 0) + d * radius * 1.7, Vector3(0, -0.1, 0) + d * radius * rng.randf_range(2.2, 2.9)],
			[radius * 0.4, radius * 0.27, radius * 0.08], 4)


## A card of size w x h with its middle at `p`, its stem edge down along -`up`, facing about
## `face`. `normal` lights it; light and sway go from the stem edge to the tip.
func card(p: Vector3, up: Vector3, face: Vector3, w: float, h: float, cell: String, normal: Vector3,
		light := Vector2(1, 1), sway := Vector2(0.5, 1), pick := -1.0, mirror := true) -> void:
	var side := up.cross(face)
	side = side.normalized() if side.length_squared() > 1e-5 else up.cross(Vector3(0.3, 0.2, 0.9)).normalized()
	if mirror and rng.randf() < 0.5:
		side = -side
	var c := CELLS.find(cell)
	var u := Vector2(c % 4, c / 4) * 0.25
	var r := rng.randf() if pick < 0.0 else pick
	var first := _v.size()
	var plane := side.cross(up).normalized()
	for k: Array in [[-1, -1, 0, 1], [1, -1, 1, 1], [1, 1, 1, 0], [-1, 1, 0, 0]]:
		_face.append(plane)
		_v.append(p + side * (w * 0.5 * float(k[0])) + up * (h * 0.5 * float(k[1])))
		_n.append(normal)
		var tip := float(k[1]) > 0.0
		_c.append(Color(light.y if tip else light.x, r, _kind, sway.y if tip else sway.x))
		_uv.append(u + Vector2(lerpf(INSET, 1.0 - INSET, k[2]), lerpf(INSET, 1.0 - INSET, k[3])) * 0.25)
	_i.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## Leaves over a crown made of `blobs` ([middle, radii]): cards all over the outside, leaning
## outwards, some standing off it like single twigs. `size` of the cards in metres; `cover`: how
## many times they cover the surface; `droop` lets the twigs hang.
func crown(blobs: Array, size: float, cell: String, cover := 1.5, droop := 0.0) -> void:
	if tiny:
		size *= 2.6
		cover *= 0.6
	elif far:
		size *= 1.75
		cover *= 0.62
	else:
		size *= 0.86
	var lo := INF
	var hi := -INF
	var mid := Vector3.ZERO
	for b: Array in blobs:
		lo = minf(lo, b[0].y - b[1].y)
		hi = maxf(hi, b[0].y + b[1].y)
		mid += b[0] as Vector3
	mid /= blobs.size()
	mid.y = lerpf(lo, hi, 0.35)
	for index in blobs.size():
		var c: Vector3 = blobs[index][0]
		var r: Vector3 = blobs[index][1]
		var area := 4.0 * PI * pow((pow(r.x * r.y, 1.6) + pow(r.x * r.z, 1.6) + pow(r.y * r.z, 1.6)) / 3.0, 1.0 / 1.6)
		var count := maxi(2 if tiny else 6, int(area * cover / (size * size)))
		var phase := rng.randf() * TAU
		for k in count:
			var y := 1.0 - 2.0 * (k + 0.5) / count
			var ring := sqrt(1.0 - y * y)
			var a := phase + k * 2.39996 + rng.randf_range(-0.25, 0.25)
			var d := Vector3(cos(a) * ring, y, sin(a) * ring)
			var deep := rng.randf_range(0.72, 0.98)
			var p := c + d * r * deep
			# Not inside another part of the crown.
			var crowded := 0.0
			for other in blobs.size():
				if other != index:
					var q: Vector3 = (p - (blobs[other][0] as Vector3)) / (blobs[other][1] as Vector3)
					crowded = maxf(crowded, 1.0 - q.length())
			if crowded > 0.3:
				continue
			var out := (d / r).normalized()
			var t := out.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)))
			t = t.normalized() if t.length_squared() > 1e-4 else Vector3.RIGHT
			var fin := rng.randf() < 0.3
			var up := (out * (1.0 if fin else 0.62) + t * (0.35 if fin else 0.75) + Vector3.UP * (0.3 - droop * 1.6)).normalized()
			var face := t.cross(up) if fin else (out - up * out.dot(up)).normalized()
			var s := size * rng.randf_range(0.85, 1.2)
			var high := clampf((p.y - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
			var light := lerpf(0.42, 1.0, pow(high, 0.8)) * (1.0 - clampf(crowded * 1.6, 0.0, 0.45)) * lerpf(0.72, 1.0, (deep - 0.72) / 0.26)
			var n := (out * 0.55 + (p - mid).normalized() * 0.6 + t * rng.randf_range(-0.22, 0.22)).normalized()
			card(p, up, face, s, s, cell, n, Vector2(light * 0.72, light), Vector2(0.35, 1.0))


## A single blade of grass, a stem or a long leaf, bent over by `lean` at its tip.
func blade(foot: Vector3, height: float, width: float, lean: Vector3, sway := 1.6) -> void:
	var u := (Vector2(2, 2) + Vector2(0.97, 0.03)) * 0.25   # the hedge cell's plain light corner
	var side := lean.cross(Vector3.UP)
	side = (side.normalized() if side.length_squared() > 1e-5 else Vector3.RIGHT) * width * 0.5
	var first := _v.size()
	var pick := rng.randf() * 0.6
	for k: Array in [[0.0, 1.0], [0.55, 0.75], [1.0, 0.0]]:
		var t: float = k[0]
		var p := foot + Vector3(0, height * (t - 0.12 * t * t), 0) + lean * t * t
		for s: float in [-1.0, 1.0]:
			_v.append(p + side * s * float(k[1]))
			_n.append((Vector3.UP + lean.normalized() * 0.3).normalized())
			_c.append(Color(lerpf(0.4, 1.0, t), pick, _kind, sway * t * t))
			_uv.append(u)
			_face.append(Vector3.ZERO)
	_i.append_array([first, first + 1, first + 3, first, first + 3, first + 2, first + 2, first + 3, first + 4])


## A dark solid heart (cone or ball) that closes the view through a dense crown.
func core(profile: Array[Vector2], segments := 7, light := 0.22) -> void:
	var first := _v.size()
	var u := Vector2(2, 2) * 0.25 + Vector2(0.03, 0.03) * 0.25   # the hedge cell's plain dark corner
	for k in profile.size():
		for s in segments + 1:
			var a := TAU * s / segments
			_v.append(Vector3(cos(a) * profile[k].x, profile[k].y, sin(a) * profile[k].x))
			_n.append(Vector3(cos(a), 0.35, sin(a)).normalized())
			_c.append(Color(light, 0.0, _kind, 0.1))
			_uv.append(u)
			_face.append(Vector3.ZERO)
	for k in profile.size() - 1:
		for s in segments:
			var a := first + k * (segments + 1) + s
			var b := a + segments + 1
			_i.append_array([a, a + 1, b, a + 1, b + 1, b])


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _i
	arrays[Mesh.ARRAY_CUSTOM1] = _face.to_byte_array().to_float32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.surface_set_material(0, Materials.get_material("plant"))
	mesh.surface_set_name(0, "plant")
	return mesh
