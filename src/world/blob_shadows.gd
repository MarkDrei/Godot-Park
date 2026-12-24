class_name BlobShadows
extends MultiMeshInstance3D
## Soft dark discs under the people, animals and cars near the camera, for the low quality level,
## which has no real shadows: without them everybody would float.

const MOST := 48
const REACH := 34.0

var world: World


func setup(w: World) -> void:
	world = w
	name = "BlobShadows"
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/shaders/blob.gdshader")
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))


func _process(_delta: float) -> void:
	if not visible:
		return
	var n := 0
	for a in world.actors_near(world.focus, REACH):
		if n >= MOST or a.vehicle:
			continue
		var r := clampf(a.rig.height * 0.27, 0.1, 0.8)
		_put(n, a.global_position, Basis().scaled(Vector3(r, 1, r)))
		n += 1
	if world.city:
		for c: Car in world.city.cars:
			if n < MOST and c.global_position.distance_squared_to(world.focus) < REACH * REACH:
				_put(n, c.global_position, Basis(Vector3.UP, c.yaw) * Basis().scaled(Vector3(1.25, 1, c.length() * 0.62)))
				n += 1
	multimesh.visible_instance_count = n


func _put(i: int, p: Vector3, b: Basis) -> void:
	multimesh.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.035, 0)))
