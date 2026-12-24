class_name Drift
extends Node3D
## Everything that falls or flies round the camera: rain with its splashes, snow, leaves in the
## colours of the trees they fall from, cherry petals, pollen in the sun, fireflies, butterflies
## over the flowers, birds. One draw call each, only while there is some; the shader moves them
## (drift.gdshader).

const SHADER := preload("res://src/shaders/drift.gdshader")
## Per layer: kind in the shader, how many at the high quality level, the box round the camera.
const LAYERS := {
	"rain": [0, 1500, Vector3(22, 11, 22)], "splash": [1, 420, Vector3(20, 1, 20)], "snow": [2, 1700, Vector3(24, 11, 24)],
	"leaves": [3, 340, Vector3(36, 12, 36)], "petals": [4, 520, Vector3(36, 10, 36)], "pollen": [5, 260, Vector3(16, 6, 16)],
	"fireflies": [6, 110, Vector3(34, 1, 34)], "butterflies": [7, 90, Vector3(44, 1, 44)], "birds": [8, 27, Vector3(1, 1, 1)],
}

var _layers := {}        # name -> MultiMeshInstance3D
var _share := 1.0        # of the instances, by quality


func _init() -> void:
	name = "Drift"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for id: String in LAYERS:
		var plan: Array = LAYERS[id]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _butterfly() if id in ["butterflies", "birds"] else quad
		mm.instance_count = plan[1]
		for i in int(plan[1]):
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf())))
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("kind", plan[0])
		mat.set_shader_parameter("box", plan[2])
		mat.set_shader_parameter("amount", 0.0)
		mat.render_priority = 1
		var mmi := MultiMeshInstance3D.new()
		mmi.name = id
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-2000, -600, -2000), Vector3(4000, 1200, 4000))
		mmi.visible = false
		add_child(mmi)
		_layers[id] = mmi


## Two wings that share the body's line (x = 0), so they can beat.
static func _butterfly() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-0.5, 0.5]:
		for v: Vector2 in [Vector2(0, -0.5), Vector2(s, -0.5), Vector2(s, 0.5), Vector2(0, -0.5), Vector2(s, 0.5), Vector2(0, 0.5)]:
			st.add_vertex(Vector3(v.x, v.y, 0))
	return st.commit()


## low 0.35, medium 0.6, high 1 of the instances.
func set_share(share: float) -> void:
	_share = share
	for id: String in _layers:
		var mm: MultiMesh = (_layers[id] as MultiMeshInstance3D).multimesh
		mm.visible_instance_count = int(mm.instance_count * share)


## How much of a layer there is, 0 (off) .. 1.
func set_amount(id: String, amount: float) -> void:
	var mmi: MultiMeshInstance3D = _layers[id]
	mmi.visible = amount > 0.01
	if mmi.visible:
		(mmi.material_override as ShaderMaterial).set_shader_parameter("amount", amount)


func amount_of(id: String) -> float:
	var mmi: MultiMeshInstance3D = _layers[id]
	return float((mmi.material_override as ShaderMaterial).get_shader_parameter("amount")) if mmi.visible else 0.0
