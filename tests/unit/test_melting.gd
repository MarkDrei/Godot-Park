extends TestCase
## Scenery melted into few large meshes (StaticBatch, MeshKit.Heap): nothing gets lost, moved or
## turned, patterns keep their place, lighter versions stay in shape.


func _box(material: String, size := Vector3.ONE, colour := Color.RED) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.use(material)
	kit.box(Vector3(0, size.y * 0.5, 0), size, colour)
	return kit.commit()


func _melted(fill: Callable) -> Array[MeshInstance3D]:
	var root := Node3D.new()
	fill.call(StaticBatch.of(root))
	StaticBatch.finish(root)
	StaticBatch.forget()
	var out: Array[MeshInstance3D] = []
	for n in root.get_node("Melted").get_children():
		out.append(n)
	_roots.append(root)
	return out


var _roots: Array[Node3D] = []


func _done() -> void:
	for r in _roots:
		r.free()
	_roots.clear()


static func _is_shadow(mi: MeshInstance3D) -> bool:
	return mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Corners in the world with the way they face, once each: [Vector3, Vector3] as text.
static func _corners(mi: MeshInstance3D) -> Dictionary:
	var out := {}
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i: int in a[Mesh.ARRAY_INDEX]:
		out[str((mi.position + v[i]).snappedf(0.01)) + str(n[i].snappedf(0.1))] = true
	return out


## Copies of one material in one square are one mesh with every corner where it belongs, and one
## more for all their shadows.
func test_copies_become_one_mesh() -> void:
	var box := _box("solid", Vector3(2, 1, 1))
	var places := [Transform3D(Basis(), Vector3(5, 0, 5)), Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(20, 3, 9)),
		Transform3D(Basis().scaled(Vector3(2, 1, 1)), Vector3(40, 0, 50))]
	var got := _melted(func(b: StaticBatch) -> void:
		for xf: Transform3D in places:
			b.add(box, xf))
	var seen := got.filter(func(mi: MeshInstance3D) -> bool: return not _is_shadow(mi))
	check_eq(seen.size(), 1, "one mesh")
	var want := {}
	var a := box.surface_get_arrays(0)
	for xf: Transform3D in places:
		for i: int in a[Mesh.ARRAY_INDEX]:
			var at := xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
			var up := (xf.basis.inverse().transposed() * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i]).normalized()
			want[str(at.snappedf(0.01)) + str(up.snappedf(0.1))] = true
	var have := _corners(seen[0])
	check_eq(have.size(), want.size(), "as many corners")
	check(want.keys().all(func(k: String) -> bool: return have.has(k)), "every corner where it was, facing the same way")
	var dark := got.filter(_is_shadow)
	check(dark.size() >= 1, "shadows of their own")
	var tris := 0
	for mi: MeshInstance3D in dark:
		tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check_eq(tris, 36, "the shadows have the shape of the three boxes")
	_done()


## What asks for a distance vanishes at the next one of REACHES, everything else stays.
func test_reach_and_shadow() -> void:
	var got := _melted(func(b: StaticBatch) -> void:
		b.add(_box("solid"), Transform3D(Basis(), Vector3(5, 0, 5)), false, 60.0)
		b.add(_box("solid"), Transform3D(Basis(), Vector3(9, 0, 5)), false))
	check_eq(got.size(), 2, "near and far things apart, no shadows")
	var reach := got.map(func(mi: MeshInstance3D) -> float: return mi.visibility_range_end)
	reach.sort()
	check_eq(reach[0], 0.0, "one is always there")
	check(reach[1] >= 60.0 and reach[1] in StaticBatch.REACHES, "the other up to %.0f m" % reach[1])
	_done()


## Planks and stones follow their thing: the corners on the thing itself come along (CUSTOM0).
func test_patterns_keep_their_place() -> void:
	var got := _melted(func(b: StaticBatch) -> void:
		b.add(_box("planks", Vector3(2, 1, 1)), Transform3D(Basis(Vector3.UP, 1.0), Vector3(30, 2, 30)), false))
	var own := (got[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).to_byte_array().to_vector3_array()
	var box := AABB(own[0], Vector3.ZERO)
	for p in own:
		box = box.expand(p)
	check(box.position.distance_to(Vector3(-1, 0, -0.5)) < 0.01 and box.size.distance_to(Vector3(2, 1, 1)) < 0.01, "the plank as it was built (%s)" % box)
	_done()


## A mesh holds 65 536 corners at most: what is more goes into the next one, and the corners'
## numbers (Heap.i, added up as floats) stay right to the last.
func test_large_piles() -> void:
	var kit := MeshKit.new()
	for k in 40:
		kit.box(Vector3(k * 0.1, 0.5, 0), Vector3(0.05, 1, 1), Color.WHITE)
	var many := kit.commit()
	var each := many.surface_get_array_len(0)
	var copies := 70000 / each + 1
	var got := _melted(func(b: StaticBatch) -> void:
		for k in copies:
			b.add(many, Transform3D(Basis(), Vector3(10 + k % 40, 0, 10 + k / 40)), false))
	check_eq(got.size(), 2, "two meshes")
	var corners := 0
	for mi in got:
		var n: int = (mi.mesh as ArrayMesh).surface_get_array_len(0)
		corners += n
		check(n <= 65536, "%d corners in one" % n)
		var last := 0
		for i: int in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
			last = maxi(last, i)
		check_eq(last, n - 1, "the last corner is used, none beyond")
	check_eq(corners, copies * each, "no corner lost")
	_done()


## The lighter versions for the distance keep a box a box: its sides do not melt into each other.
func test_lighter_versions() -> void:
	var kit := MeshKit.new()
	for k in 12:
		kit.box(Vector3(k * 3.0, 0.5, 0), Vector3.ONE, Color.WHITE)
		kit.cylinder(Vector3(k * 3.0, 1.0, 3.0), 0.4, 0.4, 2.0, 16, Color.WHITE)
	var arrays := kit.commit().surface_get_arrays(0)
	var lighter := MeshKit.lods(arrays)
	check(not lighter.is_empty(), "there are some")
	var full := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var least := full
	for off: float in lighter:
		least = mini(least, (lighter[off] as PackedInt32Array).size())
		if off < 0.05:
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = lighter[off]
			var bad := 0
			for t in range(0, idx.size(), 3):
				var side := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]]).normalized()
				if side.dot((n[idx[t]] + n[idx[t + 1]] + n[idx[t + 2]]).normalized()) < 0.5:
					bad += 1
			check(bad == 0, "off by %.3f m: %d triangles lit from the wrong side" % [off, bad])
	check(least < full * 0.7, "%d of %d corners left" % [least, full])


## The page draws straight onto the canvas (doc/performance.md): both web exports carry the script.
func test_web_exports_draw_straight_onto_the_canvas() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var web := 0
	for s in presets.get_sections():
		if presets.get_value(s, "platform", "") == "Web":
			web += 1
			var head: String = presets.get_value(s + ".options", "html/head_include", "")
			check(head.contains("renderViaOffscreenBackBuffer") and head.contains("webgl2"), "%s has the script" % presets.get_value(s, "name"))
	check(web >= 2, "the game and its test build")
