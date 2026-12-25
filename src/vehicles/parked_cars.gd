class_name ParkedCars
extends Node3D
## The town's parked cars, melted into one mesh per square of land and level of detail
## (doc/performance.md): a street full of them cost fifty draw calls. A car keeps its own node with
## the door, the driver's seat and the meshes, which stay hidden while it is part of the melted
## ones; it leaves them the moment it is moved, hidden or drives off (Car.leave_row), and stays on
## its own after that.

const SQUARE := 52.0

var _rows := {}      # square -> {cars, near, far}


func _init() -> void:
	name = "ParkedCars"


## Takes in every car of `cars` that stands on its own meshes.
func melt(cars: Array[Car]) -> void:
	var changed := {}
	for c in cars:
		if c.row != null or not c.visible or c.far_mesh == null or c.locked:
			continue
		var k := Vector2i(floori(c.position.x / SQUARE), floori(c.position.z / SQUARE))
		if not _rows.has(k):
			_rows[k] = {"cars": [] as Array[Car], "near": _node(true), "far": _node(false)}
		(_rows[k]["cars"] as Array).append(c)
		c.row = self
		c.mesh.visible = false
		c.far_mesh.visible = false
		changed[k] = true
	for k: Vector2i in changed:
		_make(k)


func _node(near: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# (Measured to the middle of the row.)
	if near:
		mi.visibility_range_end = Car.NEAR + SQUARE * 0.5
	else:
		mi.visibility_range_begin = Car.NEAR + SQUARE * 0.5
		mi.visibility_range_end = 170.0
		mi.visibility_range_end_margin = 10.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## `c` is on its own again.
func let_go(c: Car) -> void:
	c.row = null
	c.mesh.visible = true
	c.far_mesh.visible = true
	for k: Vector2i in _rows:
		var cars: Array = _rows[k]["cars"]
		if cars.has(c):
			cars.erase(c)
			_make(k)
			return


func _make(k: Vector2i) -> void:
	var row: Dictionary = _rows[k]
	var middle := Vector3((k.x + 0.5) * SQUARE, 0.0, (k.y + 0.5) * SQUARE)
	for level: String in ["near", "far"]:
		var heap := MeshKit.Heap.new()
		for c: Car in row["cars"]:
			var xf := c.transform
			heap.add(MeshKit.lasting_piece((c.mesh if level == "near" else c.far_mesh).mesh), Transform3D(xf.basis, xf.origin - middle), Transform3D(xf.basis, Vector3.ZERO))
		var mi: MeshInstance3D = row[level]
		mi.position = middle
		mi.mesh = null
		if not heap.v.is_empty():
			var mesh := ArrayMesh.new()
			MeshKit.add_surface(mesh, heap.arrays(), "car")
			mi.mesh = mesh
