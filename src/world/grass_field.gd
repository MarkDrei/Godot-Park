class_name GrassField
extends Node3D
## Grass and wild flowers round the camera, wherever the land map lets grass grow (LandMaps). A
## fixed number of tufts stands on a square that repeats over the whole world; the shader moves
## each tuft to its place next to the camera, onto the ground, and gives it the lawn's colour
## (grass.gdshader). So a meadow costs a few draw calls and no memory per square metre.
## Three layers: fine blades close by, coarser ones further out, flowers. The tufts of the grass are
## one mesh, not instances: a corner reads three values instead of six, and that is most of its price.

const GRASS := preload("res://src/shaders/grass.gdshader")
const FLOWERS := preload("res://src/shaders/wild_flowers.gdshader")
## Per quality level: [size of the square, metres between tufts, blades per tuft, bends in a blade,
## width, height] of the near and the far layer, [size, gap] of the flowers.
const LEVELS := {
	"high": {"near": [30.0, 0.32, 8, true, 0.036, 0.33], "far": [96.0, 1.1, 7, false, 0.1, 0.4], "flowers": [64.0, 1.15]},
	"medium": {"near": [20.0, 0.42, 6, false, 0.05, 0.33], "far": [58.0, 1.4, 6, false, 0.12, 0.38], "flowers": [38.0, 1.3]},
	"low": {"far": [40.0, 1.5, 6, false, 0.11, 0.36]},
}
## Which flowers grow in a season (cells of assets/textures/flowers.png), and how many.
const IN_BLOOM := [[0, 1, 2, 3, 0.75], [4, 5, 3, 6, 1.0], [7, 6, 7, 3, 0.4], [0, 0, 0, 0, 0.0]]

var _level := ""
var _flowers: ShaderMaterial
var _reach := {}                 # layer -> how far from the camera its plants may stand
var _look_wait := 0.0


func set_quality(level: String) -> void:
	if level == _level:
		return
	_level = level
	_reach.clear()
	_look_wait = 0.0
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var plan: Dictionary = LEVELS[level]
	var near_size: float = plan["near"][0] if plan.has("near") else 0.0
	if plan.has("near"):
		_layer("Near", plan["near"], 0.0)
	_layer("Far", plan["far"], near_size)
	if plan.has("flowers"):
		_flower_layer(plan["flowers"])


func _process(delta: float) -> void:
	# Where no lawn is near, there is nothing to look for either (a pier, the market square).
	_look_wait -= delta
	var camera := get_viewport().get_camera_3d()
	if _look_wait <= 0.0 and camera and LandMaps.current:
		_look_wait = 0.4
		var at := Vector2(camera.global_position.x, camera.global_position.z)
		for layer: GeometryInstance3D in _reach:
			layer.visible = LandMaps.current.lawn_near(at, _reach[layer] + 4.0)
	var s := Clock.season
	var bloom: Array = IN_BLOOM[s]
	var t := Clock.season_progress()
	var many: float = bloom[4]
	# Flowers come with the spring and go with the autumn.
	if s == Clock.Season.SPRING:
		many *= smoothstep(-0.1, 0.2, t)
	elif s == Clock.Season.AUTUMN:
		many *= smoothstep(1.0, 0.4, t)
	for m: ShaderMaterial in [_flowers, Materials.get_material("wildflower")]:
		if m:
			m.set_shader_parameter("species", Vector4(bloom[0], bloom[1], bloom[2], bloom[3]))
			m.set_shader_parameter("many", many)


func _layer(layer_name: String, plan: Array, hole: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GRASS
	mat.set_shader_parameter("square", plan[0])
	mat.set_shader_parameter("hole", hole)
	var tuft := _tuft(plan[2], plan[3], plan[4], plan[5])
	var corners: PackedVector3Array = tuft[Mesh.ARRAY_VERTEX]
	var blades: PackedVector2Array = tuft[Mesh.ARRAY_TEX_UV]
	var faces := MeshKit.corners(tuft[Mesh.ARRAY_INDEX])
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var home := PackedVector2Array()    # (UV2) where the corner's tuft stands in the square
	var here := PackedVector2Array()
	here.resize(corners.size())
	var i := PackedVector3Array()
	for xf: Transform3D in _places(plan[0], plan[1]):
		i.append_array(Transform3D(Basis(), Vector3(v.size(), v.size(), v.size())) * faces)
		v.append_array(Transform3D(xf.basis, Vector3.ZERO) * corners)
		uv.append_array(blades)
		here.fill(Vector2(xf.origin.x, xf.origin.z))
		home.append_array(here)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = home
	arrays[Mesh.ARRAY_INDEX] = MeshKit.numbers(i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_add(layer_name, mi, plan[0])


func _flower_layer(plan: Array) -> void:
	_flowers = ShaderMaterial.new()
	_flowers.shader = FLOWERS
	_flowers.set_shader_parameter("flowers_tex", preload("res://assets/textures/flowers.png"))
	_flowers.set_shader_parameter("square", plan[0])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var d := Vector3(cos(k * PI / 2.0), 0, sin(k * PI / 2.0)) * 0.24
		var q := [-d, d, d + Vector3(0, 0.46, 0), -d + Vector3(0, 0.46, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[i])
			st.set_normal(Vector3.UP)
			st.add_vertex(q[i])
	st.index()
	st.set_material(_flowers)
	var places := _places(plan[0], plan[1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_add("Flowers", mmi, plan[0])


## Where the tufts stand in the square, turned and sized at random.
static func _places(square: float, gap: float) -> Array[Transform3D]:
	var n := int(square / gap)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var step := square / n
	var out: Array[Transform3D] = []
	for z in n:
		for x in n:
			var p := Vector3((x + rng.randf()) * step, 0, (z + rng.randf()) * step)
			var s := rng.randf_range(0.75, 1.25)
			out.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	return out


func _add(layer_name: String, layer: GeometryInstance3D, square: float) -> void:
	layer.name = layer_name
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))
	add_child(layer)
	_reach[layer] = square * 0.8          # (the circle lies ahead of the camera: field.gdshaderinc)


## A tuft's arrays: blades leaning outwards. UV: random per blade, height 0..1.
static func _tuft(blades: int, bend: bool, width: float, height: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for b in blades:
		var a := TAU * (b + rng.randf_range(-0.3, 0.3)) / blades
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * width * 0.5
		var foot := out * rng.randf_range(0.02, 0.16)
		var h := height * rng.randf_range(0.55, 1.25)
		var lean := out * h * rng.randf_range(0.15, 0.55)
		var r := rng.randf()
		var first := v.size()
		v.append(foot - side)
		v.append(foot + side)
		uv.append(Vector2(r, 0))
		uv.append(Vector2(r, 0))
		if bend:
			v.append(foot - side * 0.75 + lean * 0.3 + Vector3(0, h * 0.55, 0))
			v.append(foot + side * 0.75 + lean * 0.3 + Vector3(0, h * 0.55, 0))
			uv.append(Vector2(r, 0.55))
			uv.append(Vector2(r, 0.55))
			v.append(foot + lean + Vector3(0, h, 0))
			uv.append(Vector2(r, 1))
			idx.append_array([first, first + 1, first + 3, first, first + 3, first + 2, first + 2, first + 3, first + 4])
		else:
			v.append(foot + lean + Vector3(0, h, 0))
			uv.append(Vector2(r, 1))
			idx.append_array([first, first + 1, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
