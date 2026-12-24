extends TestCase
## The people's bodies (HumanRig, HumanBody, BodyKit): every look builds, the skin holds together,
## fists reach where they should, things are held the right way up.

const LOOKS := {
	"top": ["tshirt", "tank", "shirt", "suit", "hoodie", "striped", "jacket", "apron", "dress", "robe", "armor"],
	"bottom": ["pants", "shorts", "skirt"],
	"hair": ["short", "spiky", "long", "bob", "ponytail", "bun", "curly", "pigtails", "bald_ring", "mohawk", ""],
	"beard": ["", "mustache", "full", "long", "goatee", "stubble"],
	"glasses": ["", "round", "sun", "square"],
	"hat": ["", "cap", "flatcap", "beret", "beanie", "headband", "sunhat", "bucket", "bowler", "tophat", "chef", "dwarf_helmet",
		"dwarf_hood", "knight_helmet", "witch_hat", "wizard_hat", "hood", "jester", "crown", "duck"],
	"extras": [["tie"], ["bowtie"], ["scarf"], ["necklace"], ["vest"], ["backpack"], ["camera_strap"], ["badge"], ["cape"], ["gloves"]],
}


func _person(look: Dictionary) -> HumanRig:
	var r := HumanRig.new()
	r.build(look)
	(Engine.get_main_loop() as SceneTree).root.add_child(r)   # outside the tree a skeleton keeps its first pose
	return r


func _mesh(r: HumanRig) -> ArrayMesh:
	return (r.skel.get_node("Body") as MeshInstance3D).mesh as ArrayMesh


func test_every_look_builds() -> void:
	var plain := _person({})
	var least: int = _mesh(plain).surface_get_array_len(0)
	plain.free()
	for key: String in LOOKS:
		for value: Variant in LOOKS[key]:
			var r := _person({key: value, "girth": 1.2})
			var mesh := _mesh(r)
			var a := mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			check_eq(mesh.get_surface_count(), 1, "%s %s: one surface" % [key, value])
			check(v.size() > least * 0.7 and v.size() < 7500, "%s %s: %d vertices" % [key, value, v.size()])
			var bad := 0
			for i in v.size():
				var sum := w[i * 4] + w[i * 4 + 1] + w[i * 4 + 2] + w[i * 4 + 3]
				if absf(sum - 1.0) > 0.01 or not v[i].is_finite():
					bad += 1
			check_eq(bad, 0, "%s %s: every vertex hangs fully on its bones" % [key, value])
			var box := mesh.get_aabb()
			check(box.position.y > -0.05 and box.end.y < 2.6 and box.size.x < 1.6 and box.size.z < 1.2, "%s %s: nothing sticks out (%s)" % [key, value, box])
			r.free()


func test_everybody_of_the_cast_builds() -> void:
	for d: Dictionary in Cast.PEOPLE + Cast.COAST:
		if d.has("look"):
			var r := _person(d["look"])
			check(_mesh(r).surface_get_array_len(0) < 7500, "%s: %d vertices" % [d["id"], _mesh(r).surface_get_array_len(0)])
			r.free()


func test_fists_reach_their_goal() -> void:
	for look: Dictionary in [{}, {"child": true, "height": 1.15}, {"girth": 1.4, "height": 1.9}]:
		var r := _person(look)
		for at: Vector3 in [Vector3(-0.15, 1.25, 0.3), Vector3(-0.3, 1.0, 0.25), Vector3(-0.05, 1.5, 0.25)]:
			r.clear_pose()
			r._reach("r", r._on_body(at.x, at.y, at.z))
			for i in 60:
				r.apply_pose(0.1)
			var fist := r.skel.get_bone_global_pose(r.idx["hand_r"]) * (r._fist("r") - r._hand_rest())
			var goal := r._on_body(at.x, at.y, at.z)
			check(fist.distance_to(goal) < 0.03, "%s: fist %.3f m from %s" % [look, fist.distance_to(goal), at])
		r.free()


func test_things_are_held_the_right_way_up() -> void:
	var r := _person({})
	for id: String in ["umbrella", "balloon", "icecream", "candyfloss", "flower", "basket"]:
		r.set_item(id)
		for anim: String in ["hold", "eat", "walk", "wave"]:
			for i in 20:
				r.animate(0.1, {"anim": anim, "speed": 1.2 if anim == "walk" else 0.0})
			var up := r.skel.get_bone_global_pose(r.idx["hand_r"]).basis * r._held.transform.basis * Vector3.UP
			check(up.normalized().y > 0.99, "%s upright while '%s' (%.2f)" % [id, anim, up.normalized().y])
	r.set_item("bottle")
	for i in 11:
		r.animate(0.1, {"anim": "drink"})
	var tip := r.skel.get_bone_global_pose(r.idx["hand_r"]).basis * r._held.transform.basis * Vector3.UP
	check(tip.y < 0.2, "the bottle is tipped at the mouth (%.2f)" % tip.y)
	r.free()
