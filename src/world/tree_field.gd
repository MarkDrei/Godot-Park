class_name TreeField
extends Node3D
## The trees of an area with three levels of detail, melted together (doc/performance.md): every
## tile of land has all its trees in a light far version as one mesh, tiles far off show an even
## lighter one. Round the camera the squares of land get their trees in full, made when the camera
## comes close and forgotten when it has gone, and one mesh with the shapes that cast shadows.
## Which trees are near is decided tree by tree in the shaders (global value now.z: the far
## version leaves out what the near one shows), so nothing has to be swapped while walking.
## On the low level the near trees keep the far version's light shape, but not its shader, which
## knows no bark, no wind and no lamps.
## InstanceBatcher fills one for the trees it is given.

const TILE := 130.0
const SQUARE := 32.0              # metres of a square with full trees
const AHEAD := 14.0               # squares are made so far before their first tree is near
const TINY_FROM := 175.0          # tiles whose middle is further away than this
const PER_FRAME := 1              # squares made in one frame, when the camera walks
## How far from the camera trees are drawn as near ones (EnvironmentController.set_quality).
## The shaders get it with the global value `now` (EnvironmentController).
static var near_radius := 55.0
static var full := true           # … and with all their leaves (not on the low level)

var _trees: Array[Dictionary] = []   # kind, variant, xf, pos, hidden
var _tiles := {}                     # tile -> {trees: indices, far, tiny: MeshInstance3D}
var _squares := {}                   # square -> indices of its trees
var _near := {}                      # square -> MeshInstance3D (null: nothing there)
var _wanted: Array[Vector2i] = []    # squares to make, the nearest first
var _shadow: MeshInstance3D
var _shadow_of := -1                 # what _shadow was made of (_near_version)
var _near_version := 0
var _near_full := true               # how those in _near were made (full)
var _last := Vector3.INF
var _last_radius := -1.0


## Adds a tree; returns its index for set_tree_visible().
func add(kind: String, variant: int, xf: Transform3D) -> int:
	var i := _trees.size()
	var p := Vector2(xf.origin.x, xf.origin.z)
	_trees.append({"kind": kind, "variant": variant, "xf": xf, "pos": p, "hidden": false})
	for e: Array in [[_squares, SQUARE], [_tiles, TILE]]:
		var k := Vector2i(floori(p.x / float(e[1])), floori(p.y / float(e[1])))
		if not e[0].has(k):
			e[0][k] = []
		e[0][k].append(i)
	return i


func size() -> int:
	return _trees.size()


func build() -> void:
	for k: Vector2i in _tiles:
		var list: Array = _tiles[k]
		var middle := Vector3((k.x + 0.5) * TILE, 0.0, (k.y + 0.5) * TILE)
		var tile := {"trees": list, "middle": middle}
		for level: String in ["far", "tiny"]:
			var mi := MeshInstance3D.new()
			mi.name = "%s_%d_%d" % [level.capitalize(), k.x, k.y]
			mi.position = middle
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if level == "far":
				mi.visibility_range_end = TINY_FROM + 12.0
			else:
				mi.visibility_range_begin = TINY_FROM + 12.0
			tile[level] = mi
			add_child(mi)
		_tiles[k] = tile
		_fill_tile(tile)
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadows"
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)


func _fill_tile(tile: Dictionary) -> void:
	for level: String in ["far", "tiny"]:
		var mi: MeshInstance3D = tile[level]
		mi.mesh = _melt(tile["trees"], tile["middle"], level, "plant_far")


## The trees `list` (without the hidden ones) as one mesh round `middle`; level: "full", "far", "tiny".
func _melt(list: Array, middle: Vector3, level: String, material: String) -> ArrayMesh:
	var heap := MeshKit.Heap.new()
	var roots := PackedColorArray()
	for i: int in list:
		var t := _trees[i]
		if t["hidden"]:
			continue
		var xf: Transform3D = t["xf"]
		var mesh := NatureModels.tree(t["kind"], t["variant"] if level == "full" else 0, level != "full", level == "tiny")
		var p: MeshKit.Piece = MeshKit.lasting_piece(mesh)
		var s := xf.basis.get_scale().x
		heap.add(p, Transform3D(xf.basis, xf.origin - middle), Transform3D(xf.basis / (s * s), Vector3.ZERO))
		var root := PackedColorArray()
		root.resize(p.v.size())
		root.fill(Color(xf.origin.x - middle.x, xf.origin.y, xf.origin.z - middle.z, 0.0))
		roots.append_array(root)
	if heap.v.is_empty():
		return null
	if material == "plant_far":
		heap.face.clear()
	var arrays := heap.arrays()
	arrays[Mesh.ARRAY_CUSTOM0] = roots.to_byte_array().to_float32_array()
	var out := ArrayMesh.new()
	MeshKit.add_surface(out, arrays, material, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	if near_radius != _last_radius or p.distance_squared_to(_last) > 9.0:
		# (After a jump everything at once: a new place must not grow its trees before our eyes.)
		var jumped := near_radius != _last_radius or p.distance_squared_to(_last) > 400.0
		_last = p
		_last_radius = near_radius
		update_near(Vector2(p.x, p.z), jumped)
	for k in mini(PER_FRAME, _wanted.size()):
		_make(_wanted.pop_front())
	if _shadow_of != _near_version and _wanted.is_empty():
		_shadow_of = _near_version
		_cast_shadows()


## Makes the squares round `c` that are missing (`at_once`, or one by one in the next frames) and
## forgets those far behind.
func update_near(c: Vector2, at_once := true) -> void:
	_wanted.clear()
	var reach := near_radius + AHEAD
	for k: Vector2i in _near.keys():
		if _near_full != full or _distance(k, c) > reach + SQUARE * 0.5:
			if _near[k]:
				(_near[k] as Node).queue_free()
			_near.erase(k)
			_near_version += 1
	_near_full = full
	for x in range(floori((c.x - reach) / SQUARE), floori((c.x + reach) / SQUARE) + 1):
		for z in range(floori((c.y - reach) / SQUARE), floori((c.y + reach) / SQUARE) + 1):
			var k := Vector2i(x, z)
			if _squares.has(k) and not _near.has(k) and _distance(k, c) < reach:
				_wanted.append(k)
	_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a, c) < _distance(b, c))
	if at_once:
		for k in _wanted:
			_make(k)
		_wanted.clear()


## Metres from `c` to the nearest point of a square.
static func _distance(k: Vector2i, c: Vector2) -> float:
	var lo := Vector2(k) * SQUARE
	return c.distance_to(c.clamp(lo, lo + Vector2(SQUARE, SQUARE)))


func _make(k: Vector2i) -> void:
	var middle := Vector3((k.x + 0.5) * SQUARE, 0.0, (k.y + 0.5) * SQUARE)
	var mesh := _melt(_squares[k], middle, "full" if full else "far", "plant_near")
	_near_version += 1
	_near[k] = null
	if mesh:
		var mi := MeshInstance3D.new()
		mi.name = "Near_%d_%d" % [k.x, k.y]
		mi.mesh = mesh
		mi.position = middle
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_near[k] = mi


## Near trees cast shadows with the far version's shape; further away the ground is dark under the
## crowns anyway (LandMaps).
func _cast_shadows() -> void:
	if not full:
		_shadow.mesh = null      # (the sun casts none on the low level)
		return
	var list := []
	for k: Vector2i in _near:
		list.append_array(_squares[k])
	var middle := Vector3(_last.x, 0.0, _last.z)
	_shadow.mesh = _melt(list, middle, "far", "plant")
	_shadow.position = middle


## Hides a felled tree, or shows it again.
func set_tree_visible(i: int, on: bool) -> void:
	var t := _trees[i]
	if t["hidden"] == not on:
		return
	t["hidden"] = not on
	var p: Vector2 = t["pos"]
	_fill_tile(_tiles[Vector2i(floori(p.x / TILE), floori(p.y / TILE))])
	var k := Vector2i(floori(p.x / SQUARE), floori(p.y / SQUARE))
	if _near.has(k):
		if _near[k]:
			(_near[k] as Node).queue_free()
		_make(k)
