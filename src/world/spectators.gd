class_name Spectators
extends MultiMeshInstance3D
## The audience in a stand: simple seated figures in one draw call (crowd.gdshader), here while there is
## something to see (`open`), cheering when something happens (excite). The castle's people sit
## on the benches between them.

const SHIRTS := [Color("b8322a"), Color("2f5fa8"), Color("d9b44a"), Color("3f7a45"), Color("7a4a8a"), Color("c96a2a"), Color("8a6a4a"), Color("d8cdb4"), Color("5a7a8a")]
const SKINS := [Color("f0cdb0"), Color("d9a77e"), Color("a87450"), Color("e4b890")]

var _cheer := 0.0
var _hold := 0.0


## `places`: where each of them sits (feet on the board in front); some stay empty.
func setup(places: Array[Transform3D], seed_: int, full := 0.8) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var taken: Array[Transform3D] = []
	for t in places:
		if rng.randf() < full:
			var k := rng.randf_range(0.86, 1.06)
			taken.append(Transform3D(t.basis * Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)) * Basis.from_scale(Vector3(k, k, k)), t.origin + t.basis * Vector3(rng.randf_range(-0.12, 0.12), 0, 0)))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true        # without instance colours the renderer multiplies COLOR with nothing
	multimesh.use_custom_data = true
	multimesh.mesh = _figure()
	multimesh.instance_count = taken.size()
	for i in taken.size():
		multimesh.set_instance_transform(i, taken[i])
		multimesh.set_instance_color(i, Color.WHITE)
		var c: Color = (SHIRTS[rng.randi() % SHIRTS.size()] as Color).srgb_to_linear()
		multimesh.set_instance_custom_data(i, Color(c.r, c.g, c.b, rng.randf()))
	material_override = Materials.get_material("crowd").duplicate()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 110.0


## Cheering, 0..1, for some seconds.
func excite(amount: float, secs := 1.6) -> void:
	_cheer = maxf(_cheer, amount)
	_hold = secs


func _process(delta: float) -> void:
	if not visible or _cheer <= 0.0:
		return
	_hold -= delta
	if _hold <= 0.0:
		_cheer = move_toward(_cheer, 0.0, delta * 0.9)
	(material_override as ShaderMaterial).set_shader_parameter("cheer", _cheer)


## Somebody sitting, feet at the origin's height, facing +Z. The arms carry UV.x 1.
static func _figure() -> Mesh:
	return NatureModels.cached("spectator", func() -> Mesh:
		var body := MeshKit.new()
		body.smooth = true
		body.use("crowd", 1.0)
		body.lathe(PackedVector2Array([Vector2(0.17, 0.42), Vector2(0.185, 0.6), Vector2(0.175, 0.85), Vector2(0.19, 1.0), Vector2(0.06, 1.1)]), 7, Color.WHITE)
		body.use("crowd", 0.0)
		for x: float in [-0.09, 0.09]:
			body.rod(Vector3(x, 0.46, 0.0), Vector3(x * 1.2, 0.46, 0.4), 0.075, 0.06, 5, Color("4a4038"), false)
			body.rod(Vector3(x * 1.2, 0.47, 0.4), Vector3(x * 1.2, 0.02, 0.42), 0.055, 0.045, 5, Color("4a4038"), false)
			body.box(Vector3(x * 1.2, 0.03, 0.47), Vector3(0.08, 0.06, 0.2), Color("2a2420"))
		body.use("crowd", 0.4)
		body.sphere(Vector3(0, 1.24, 0.01), Vector3(0.105, 0.13, 0.115), Color.WHITE, 4, 8)
		body.use("crowd", 0.7)
		body.sphere(Vector3(0, 1.29, -0.02), Vector3(0.115, 0.11, 0.12), Color.WHITE, 3, 8)
		var arms := MeshKit.new()
		arms.smooth = true
		arms.use("crowd", 1.0)
		for x: float in [-0.19, 0.19]:
			arms.rod(Vector3(x, 1.0, 0.0), Vector3(x * 1.1, 0.76, 0.1), 0.05, 0.045, 5, Color.WHITE)
			arms.rod(Vector3(x * 1.1, 0.76, 0.1), Vector3(x * 0.6, 0.62, 0.3), 0.045, 0.035, 5, Color.WHITE)
		arms.use("crowd", 0.4)
		for x: float in [-0.19, 0.19]:
			arms.sphere(Vector3(x * 0.58, 0.61, 0.33), Vector3(0.042, 0.042, 0.05), Color.WHITE, 3, 5)
		return _join([[body.commit(), 0.0], [arms.commit(), 1.0]]))


## The parts as one mesh, each with its number in UV.x.
static func _join(parts: Array) -> Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for part: Array in parts:
		var a := (part[0] as ArrayMesh).surface_get_arrays(0)
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var cc: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if order.is_empty():
			order = PackedInt32Array(range(vv.size()))
		for i in order:
			v.append(vv[i])
			n.append(nn[i])
			c.append(cc[i])
			uv.append(Vector2(part[1], 0))
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_TEX_UV] = uv
	var st := SurfaceTool.new()
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	st.create_from(raw, 0)
	st.index()       # shared corners once: a third of the vertices
	return st.commit()
