class_name TreeField
extends Node3D
## The trees of an area as instances with three levels of detail: every tree stands in a light far
## version (one MultiMesh per kind and tile), a tile far off in an even lighter one; the trees near
## the camera are swapped for the full model (one MultiMesh per kind and variant that follows the
## camera). Only near trees cast shadows, with the far model's shape (one more MultiMesh per kind):
## further away the ground is dark under the crowns anyway (LandMaps). InstanceBatcher fills one
## for the trees it is given.

const TILE := 130.0
const CELL := 16.0                # buckets for finding the trees near the camera
const KEEP := 6.0                 # a near tree stays so much longer than it takes to become one
const CAPACITY := 192             # near trees per kind and variant
const SHADOWS := 400              # near trees per kind
const TINY_FROM := 175.0          # tiles whose middle is further away than this
## How far from the camera trees are drawn in full (EnvironmentController.set_quality); 0: never.
static var near_radius := 55.0

var _trees: Array[Dictionary] = []   # kind, variant, xf, pos, mm + slot (far), near (slot or -1), hidden
var _cells := {}                     # Vector2i -> Array of tree indices
var _near := {}                      # "kind_variant" -> {mm: MultiMesh, trees: Array of indices}
var _near_now := {}                  # tree index -> true
var _tiles: Array[Array] = []        # [MultiMesh, middle, kind, tiny now]
var _shadows := {}                   # kind -> MultiMesh of the shapes that cast shadows
var _last := Vector3.INF
var _last_radius := -1.0
var _timer := 0.0


## Adds a tree; returns its index for set_tree_visible().
func add(kind: String, variant: int, xf: Transform3D) -> int:
	var i := _trees.size()
	_trees.append({"kind": kind, "variant": variant, "xf": xf, "pos": Vector2(xf.origin.x, xf.origin.z), "near": -1, "hidden": false})
	var c := Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))
	if not _cells.has(c):
		_cells[c] = []
	_cells[c].append(i)
	return i


func size() -> int:
	return _trees.size()


func build() -> void:
	var tiles := {}   # "kind_x_z" -> Array of tree indices
	for i in _trees.size():
		var t := _trees[i]
		var p: Vector2 = t["pos"]
		var key := "%s_%d_%d" % [t["kind"], floori(p.x / TILE), floori(p.y / TILE)]
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(i)
	for key: String in tiles:
		var list: Array = tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = NatureModels.tree(_trees[list[0]]["kind"], 0, true)
		mm.instance_count = list.size()
		for k in list.size():
			var t := _trees[list[k]]
			mm.set_instance_transform(k, t["xf"])
			t["mm"] = mm
			t["slot"] = k
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Far_" + key
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var first: Vector2 = _trees[list[0]]["pos"]
		_tiles.append([mm, (Vector2(floori(first.x / TILE), floori(first.y / TILE)) + Vector2(0.5, 0.5)) * TILE, _trees[list[0]]["kind"], false])


func _process(delta: float) -> void:
	_timer -= delta
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	if near_radius == _last_radius and _timer > 0.0 and p.distance_squared_to(_last) < 9.0:
		return
	if near_radius == _last_radius and p.distance_squared_to(_last) < 0.25:
		return
	_timer = 0.4
	_last = p
	_last_radius = near_radius
	update_near(Vector2(p.x, p.z))
	for tile: Array in _tiles:
		var tiny := (tile[1] as Vector2).distance_to(Vector2(p.x, p.z)) > TINY_FROM + (0.0 if tile[3] else 12.0)
		if tiny != tile[3]:
			tile[3] = tiny
			(tile[0] as MultiMesh).mesh = NatureModels.tree(tile[2], 0, true, tiny)


## Swaps trees between their far and near versions around `c`.
func update_near(c: Vector2) -> void:
	var leave := (near_radius + KEEP) * (near_radius + KEEP) if near_radius > 0.0 else 0.0
	for i: int in _near_now.keys():
		if (_trees[i]["pos"] as Vector2).distance_squared_to(c) > leave or near_radius <= 0.0:
			_make_far(i)
	if near_radius <= 0.0:
		return
	var enter := near_radius * near_radius
	for cx in range(floori((c.x - near_radius) / CELL), floori((c.x + near_radius) / CELL) + 1):
		for cz in range(floori((c.y - near_radius) / CELL), floori((c.y + near_radius) / CELL) + 1):
			for i: int in _cells.get(Vector2i(cx, cz), []):
				if not _near_now.has(i) and not _trees[i]["hidden"] and (_trees[i]["pos"] as Vector2).distance_squared_to(c) < enter:
					_make_near(i)
	_cast_shadows()


## The shadow shapes of the near trees, one MultiMesh per kind.
func _cast_shadows() -> void:
	var of_kind := {}
	for i: int in _near_now:
		var kind: String = _trees[i]["kind"]
		if not of_kind.has(kind):
			of_kind[kind] = []
		of_kind[kind].append(i)
	for kind: String in of_kind:
		if not _shadows.has(kind):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = NatureModels.tree(kind, 0, true)
			mm.instance_count = SHADOWS
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Shadow_" + kind
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mmi.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))
			add_child(mmi)
			_shadows[kind] = mm
	for kind: String in _shadows:
		var mm: MultiMesh = _shadows[kind]
		var list: Array = of_kind.get(kind, [])
		var n := mini(list.size(), SHADOWS)
		for k in n:
			mm.set_instance_transform(k, _trees[list[k]]["xf"])
		mm.visible_instance_count = n


func _make_near(i: int) -> void:
	var t := _trees[i]
	var key := "%s_%d" % [t["kind"], t["variant"]]
	if not _near.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = NatureModels.tree(t["kind"], t["variant"])
		mm.instance_count = CAPACITY
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Near_" + key
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))   # they are round the camera
		add_child(mmi)
		_near[key] = {"mm": mm, "trees": []}
	var g: Dictionary = _near[key]
	var list: Array = g["trees"]
	if list.size() >= CAPACITY:
		return
	(g["mm"] as MultiMesh).set_instance_transform(list.size(), t["xf"])
	t["near"] = list.size()
	list.append(i)
	(g["mm"] as MultiMesh).visible_instance_count = list.size()
	_near_now[i] = true
	_show_far(t, false)


func _make_far(i: int) -> void:
	var t := _trees[i]
	var g: Dictionary = _near["%s_%d" % [t["kind"], t["variant"]]]
	var list: Array = g["trees"]
	var mm: MultiMesh = g["mm"]
	var slot: int = t["near"]
	var last: int = list.pop_back()
	if last != i:   # the last one takes its place
		list[slot] = last
		_trees[last]["near"] = slot
		mm.set_instance_transform(slot, _trees[last]["xf"])
	mm.visible_instance_count = list.size()
	t["near"] = -1
	_near_now.erase(i)
	if not t["hidden"]:
		_show_far(t, true)


func _show_far(t: Dictionary, on: bool) -> void:
	var xf: Transform3D = t["xf"]
	(t["mm"] as MultiMesh).set_instance_transform(t["slot"], xf if on else xf.scaled_local(Vector3(0.001, 0.001, 0.001)))


## Hides a felled tree, or shows it again.
func set_tree_visible(i: int, on: bool) -> void:
	var t := _trees[i]
	if t["hidden"] == not on:
		return
	t["hidden"] = not on
	if not on:
		if _near_now.has(i):
			_make_far(i)
		_show_far(t, false)
	else:
		_show_far(t, true)
		_last = Vector3.INF
