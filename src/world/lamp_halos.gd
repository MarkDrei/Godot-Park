class_name LampHalos
extends MultiMeshInstance3D
## The shine round every lamp and fire at night (halo.gdshader): one card each, one draw call.


func _init() -> void:
	name = "LampHalos"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/shaders/halo.gdshader")
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))


## After an area is built: its lamps too.
func rebuild(lamps: Array[Vector3], fires: Array[Vector3]) -> void:
	multimesh.instance_count = lamps.size() + fires.size()
	var i := 0
	for l in lamps:
		multimesh.set_instance_transform(i, Transform3D(Basis(), l))
		multimesh.set_instance_color(i, Color.WHITE)
		i += 1
	for f in fires:
		multimesh.set_instance_transform(i, Transform3D(Basis(), f))
		multimesh.set_instance_color(i, Color.BLACK)   # fires are orange and flicker
		i += 1
