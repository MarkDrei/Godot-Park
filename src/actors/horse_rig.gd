class_name HorseRig
extends QuadrupedRig
## The castle's horses: a smooth body (BodyKit.loft) with knees and hocks, mane and tail, that walks,
## trots, gallops, grazes and looks about. For the tournament it wears saddle, bridle and a caparison
## in its rider's colours (set_tack). Faces +Z, 1.55 m at the withers.

const COATS := {
	"horse": [Color("8a5430"), Color("6e3f22"), Color("231712"), Color("5a3520")],          # coat, shade, mane, legs
	"horse_white": [Color("eae6de"), Color("cfc9bf"), Color("b9b2a6"), Color("d6d0c6")],
	"horse_black": [Color("36302e"), Color("241f1e"), Color("151211"), Color("ece8e0")],
}
const LEGS := ["fl", "fr", "bl", "br"]
const BACK := 1.52                  # the saddle's seat above the ground

var gait := 0.0                     # 0 standing … 1 walk … 2 trot … 3 gallop
var _tack: MeshInstance3D
var _bones := {}


func build(preset: String, _overrides := {}) -> void:
	kind = preset
	p = PRESETS[preset].duplicate()
	height = 2.2
	var rb := RigBuilder.new("fur")
	rb.bone("root", "", Vector3.ZERO)
	rb.bone("body", "root", Vector3(0, 1.22, -0.3))
	rb.bone("chest", "body", Vector3(0, 1.25, 0.28))
	rb.bone("neck", "chest", Vector3(0, 1.38, 0.58))
	rb.bone("neck2", "neck", Vector3(0, 1.7, 0.78))
	rb.bone("head", "neck2", Vector3(0, 1.98, 0.96))
	rb.bone("eyes", "head", Vector3(0, 1.93, 1.1))
	rb.bone("ear_l", "head", Vector3(0.06, 2.08, 0.95))
	rb.bone("ear_r", "head", Vector3(-0.06, 2.08, 0.95))
	rb.bone("tail", "body", Vector3(0, 1.42, -0.86))
	rb.bone("tail2", "tail", Vector3(0, 1.12, -1.0))
	for id: String in LEGS:
		var x := 0.155 if id.ends_with("l") else -0.155
		var front := id.begins_with("f")
		rb.bone("leg_" + id, "chest" if front else "body", Vector3(x, 1.0, 0.5) if front else Vector3(x, 1.04, -0.56))
		rb.bone("shin_" + id, "leg_" + id, Vector3(x, 0.54, 0.52) if front else Vector3(x, 0.6, -0.78))
		rb.bone("hoof_" + id, "shin_" + id, Vector3(x, 0.16, 0.51) if front else Vector3(x, 0.17, -0.72))
	_bones = rb.bones
	var b := BodyKit.new(rb.bones)
	_body(b, COATS[preset])
	hand_bone = "head"
	_init_skeleton(rb.finish(b.commit("fur")))


static func _v(x: float) -> Vector3:
	return Vector3(x, 0, 0)


func _body(b: BodyKit, coat: Array) -> void:
	var main := BodyKit.paint(coat[0])
	var shade := BodyKit.paint(coat[1])
	var hair := BodyKit.paint(coat[2])
	var low := BodyKit.paint(coat[3])
	# The trunk from the tail to the chest: [z, middle, half width, half height].
	var rings := []
	var cols := []
	for r: Array in [[-0.93, 1.3, 0.02, 0.02], [-0.9, 1.3, 0.11, 0.14], [-0.82, 1.27, 0.19, 0.24], [-0.66, 1.25, 0.255, 0.315], [-0.45, 1.235, 0.27, 0.325],
			[-0.2, 1.2, 0.275, 0.32], [0.05, 1.185, 0.275, 0.325], [0.28, 1.195, 0.262, 0.345], [0.46, 1.21, 0.235, 0.35], [0.6, 1.2, 0.205, 0.31],
			[0.72, 1.18, 0.16, 0.24], [0.8, 1.17, 0.09, 0.14], [0.83, 1.17, 0.02, 0.03]]:
		var share := smoothstep(-0.15, 0.3, float(r[0]))
		rings.append([Vector3(0, r[1], r[0]), _v(r[2]), Vector3(0, r[3], 0), b.on("body", "chest", share)])
		cols.append(main)
	b.loft(rings, 18, cols, 2.15)
	# Neck: broad at the shoulders, up to the poll.
	var neck := []
	for r: Array in [[Vector3(0, 1.22, 0.42), 0.15, 0.27, "chest", "neck", 0.3], [Vector3(0, 1.4, 0.58), 0.13, 0.235, "chest", "neck", 0.7],
			[Vector3(0, 1.58, 0.71), 0.105, 0.19, "neck", "neck2", 0.35], [Vector3(0, 1.75, 0.82), 0.092, 0.16, "neck", "neck2", 0.8],
			[Vector3(0, 1.9, 0.9), 0.085, 0.138, "neck2", "head", 0.35], [Vector3(0, 2.0, 0.94), 0.078, 0.11, "neck2", "head", 0.8], [Vector3(0, 2.07, 0.95), 0.02, 0.03, "head", "", 0.0]]:
		neck.append([r[0], _v(r[1]), Vector3(0, 0.5, -0.86).normalized() * float(r[2]), b.on(r[3], r[4], r[5])])
	b.loft(neck, 14, main)
	# Head: poll, brow, cheeks, the long nose, the muzzle.
	var head := []
	var hcols := []
	var down := Vector3(0, -0.62, 0.78).normalized()
	var over := Vector3(0, 0.78, 0.62)
	for r: Array in [[-0.09, 0.02, 0.02, 0.0], [-0.06, 0.07, 0.07, 0.0], [0.02, 0.098, 0.115, -0.005], [0.12, 0.102, 0.125, -0.01], [0.24, 0.086, 0.105, -0.006], [0.36, 0.066, 0.078, 0.0],
			[0.46, 0.062, 0.068, -0.002], [0.53, 0.066, 0.066, -0.006], [0.58, 0.05, 0.05, -0.012], [0.6, 0.01, 0.01, -0.012]]:
		head.append([Vector3(0, 1.99, 0.97) + down * float(r[0]) + over * float(r[3]), _v(r[1]), over * float(r[2]), b.on("head")])
		hcols.append(main.lerp(shade, smoothstep(0.38, 0.55, float(r[0]))))
	b.loft(head, 14, hcols)
	for x: float in [-1.0, 1.0]:
		var side := "l" if x > 0 else "r"
		var eye := Vector3(0, 1.99, 0.97) + down * 0.1 + over * 0.035
		b.ball(eye + Vector3(x * 0.093, 0, 0), Vector3(0.02, 0.024, 0.026), BodyKit.paint(Color("120c0a"), BodyKit.GLOSS), b.on("eyes"), 5, 8)
		b.ball(eye + Vector3(x * 0.108, 0.008, 0.008), Vector3(0.005, 0.006, 0.006), BodyKit.paint(Color.WHITE), b.on("eyes"), 3, 5)
		b.ball(Vector3(0, 1.99, 0.97) + down * 0.555 + over * 0.03 + Vector3(x * 0.036, 0, 0), Vector3(0.012, 0.016, 0.016), BodyKit.paint(Color("1a1210")), b.on("head"), 4, 6)
		var ear := Vector3(x * 0.055, 2.06, 0.95)
		b.loft([[ear, _v(0.026), Vector3(0, 0, 0.02), b.on("ear_" + side)], [ear + Vector3(x * 0.012, 0.06, 0.012), _v(0.032), Vector3(0, 0, 0.02), b.on("ear_" + side)],
			[ear + Vector3(x * 0.014, 0.12, 0.026), _v(0.02), Vector3(0, 0, 0.012), b.on("ear_" + side)], [ear + Vector3(x * 0.01, 0.16, 0.036), _v(0.003), Vector3(0, 0, 0.003), b.on("ear_" + side)]],
			8, main)
	# The mane falls to the right in strands, a forelock between the ears.
	var crest: Array[Vector3] = [Vector3(0, 2.09, 0.93), Vector3(0, 2.02, 0.83), Vector3(0, 1.9, 0.75), Vector3(0, 1.77, 0.67), Vector3(0, 1.64, 0.57), Vector3(0, 1.55, 0.45), Vector3(0, 1.54, 0.36)]
	var bones := ["head", "neck2", "neck2", "neck2", "neck", "neck", "chest"]
	for i in crest.size() - 1:
		for k in 2:
			var t := (k + 0.5) / 2.0
			var c := crest[i].lerp(crest[i + 1], t)
			var held := b.on(bones[i], bones[i + 1], t)
			var fall := 0.2 + 0.05 * sin(i * 2.1 + k)
			b.loft([[c + Vector3(0.0, 0.025, 0), Vector3(0.004, 0, 0), Vector3(0, 0.03, 0.05), held], [c + Vector3(-0.055, 0.0, 0), Vector3(0.016, 0.004, 0), Vector3(0, 0.02, 0.055), held],
				[c + Vector3(-0.115, -fall * 0.5, 0.01), Vector3(0.014, 0.006, 0), Vector3(0, 0.01, 0.045), held], [c + Vector3(-0.12, -fall, 0.02), Vector3(0.004, 0, 0), Vector3(0, 0, 0.012), held]], 6, hair)
	b.loft([[Vector3(0, 2.11, 0.95), _v(0.02), Vector3(0, 0, 0.012), b.on("head")], [Vector3(0.0, 2.06, 1.03), _v(0.032), Vector3(0, 0.01, 0.012), b.on("head")], [Vector3(0.006, 1.95, 1.12), _v(0.006), Vector3(0, 0, 0.004), b.on("head")]], 6, hair)
	# Tail: a short dock, then long hair.
	b.loft([[Vector3(0, 1.45, -0.85), _v(0.03), Vector3(0, 0.03, 0), b.on("tail")], [Vector3(0, 1.4, -0.95), _v(0.05), Vector3(0, 0.03, 0.03), b.on("tail")],
		[Vector3(0, 1.22, -1.02), _v(0.075), Vector3(0, 0.01, 0.055), b.on("tail", "tail2", 0.4)], [Vector3(0, 0.98, -1.03), _v(0.08), Vector3(0, 0, 0.055), b.on("tail2")],
		[Vector3(0, 0.74, -1.01), _v(0.055), Vector3(0, 0, 0.04), b.on("tail2")], [Vector3(0, 0.56, -0.98), _v(0.008), Vector3(0, 0, 0.006), b.on("tail2")]], 10, hair)
	# Legs: shoulder or haunch, knee or hock, the slim cannon, the hoof.
	for id: String in LEGS:
		var x := 0.155 if id.ends_with("l") else -0.155
		var inw := -signf(x) * 0.02
		var up := b.on("leg_" + id)
		var mid := b.on("shin_" + id)
		var toe := b.on("hoof_" + id)
		var bend := b.on("leg_" + id, "shin_" + id, 0.5)
		var line: Array
		if id.begins_with("f"):
			line = [[Vector3(x + inw, 1.3, 0.42), 0.05, 0.1, b.on("chest", "leg_" + id, 0.3)], [Vector3(x + inw * 0.5, 1.14, 0.46), 0.095, 0.16, b.on("chest", "leg_" + id, 0.6)], [Vector3(x, 0.96, 0.49), 0.08, 0.11, up],
				[Vector3(x, 0.76, 0.51), 0.06, 0.075, up], [Vector3(x, 0.61, 0.52), 0.048, 0.056, up], [Vector3(x, 0.54, 0.525), 0.05, 0.056, bend], [Vector3(x, 0.47, 0.52), 0.04, 0.046, mid],
				[Vector3(x, 0.32, 0.515), 0.032, 0.036, mid], [Vector3(x, 0.19, 0.515), 0.041, 0.046, mid], [Vector3(x, 0.11, 0.535), 0.037, 0.04, toe]]
		else:
			line = [[Vector3(x + inw, 1.38, -0.62), 0.06, 0.14, b.on("body", "leg_" + id, 0.3)], [Vector3(x + inw * 0.3, 1.2, -0.62), 0.115, 0.23, b.on("body", "leg_" + id, 0.6)], [Vector3(x, 1.0, -0.6), 0.1, 0.19, up],
				[Vector3(x, 0.82, -0.66), 0.066, 0.11, up], [Vector3(x, 0.68, -0.745), 0.046, 0.068, up], [Vector3(x, 0.6, -0.785), 0.045, 0.06, bend], [Vector3(x, 0.5, -0.77), 0.036, 0.046, mid],
				[Vector3(x, 0.33, -0.745), 0.033, 0.038, mid], [Vector3(x, 0.19, -0.725), 0.042, 0.046, mid], [Vector3(x, 0.11, -0.7), 0.038, 0.041, toe]]
		var lr := []
		var lc := []
		for q: Array in line:
			lr.append([q[0], _v(q[1]), Vector3(0, 0, q[2]), q[3]])
			lc.append(main.lerp(low, smoothstep(0.62, 0.36, (q[0] as Vector3).y)))
		b.loft(lr, 10, lc)
		var f: Vector3 = line[-1][0]
		var hoof := BodyKit.paint(Color("2e2620") if kind != "horse_white" else Color("5a4e44"), BodyKit.GLOSS)
		b.loft([[f + Vector3(0, 0.01, 0), _v(0.04), Vector3(0, 0, 0.044), toe], [f + Vector3(0, -0.03, 0.01), _v(0.052), Vector3(0, 0, 0.056), toe],
			[f + Vector3(0, -0.105, 0.03), _v(0.062), Vector3(0, 0, 0.07), toe], [f + Vector3(0, -0.108, 0.03), _v(0.002), Vector3(0, 0, 0.002), toe]], 10, hoof)


# --- Tack ---------------------------------------------------------------------------------------

## Saddled for the tournament in two colours, or bare again.
func set_tack(on: bool, a := Color("2f5fa8"), c := Color("f1e6cc")) -> void:
	if not on:
		if _tack:
			_tack.queue_free()
			_tack = null
		return
	if _tack:
		return
	var b := BodyKit.new(_bones)
	_cloth(b, a, c)
	_leather(b, a)
	_tack = MeshInstance3D.new()
	_tack.name = "Tack"
	_tack.mesh = b.commit("character")
	var body := skel.get_node("Body") as MeshInstance3D
	_tack.skin = body.skin
	_tack.visibility_range_end = body.visibility_range_end
	skel.add_child(_tack)
	_tack.skeleton = NodePath("..")


## The caparison: hangs over croup and chest, quartered in the rider's colours, with a lighter hem.
func _cloth(b: BodyKit, a: Color, c: Color) -> void:
	var nu := 13
	var nv := 16
	var at := func(u: float, v: float) -> Vector3:
		var z := lerpf(-0.95, 0.88, u)
		var end := smoothstep(-0.02, 0.08, u) * smoothstep(1.0, 0.86, u)
		var ang := (v - 0.5) * 2.0       # -1 the right hem … 0 the back … 1 the left hem
		var top := 1.6 + 0.03 * cos(z * 3.0) - (1.0 - end) * 0.12
		var w := lerpf(0.15, 0.33, end)
		var round_ := clampf(absf(ang) / 0.38, 0.0, 1.0)
		var x := sin(round_ * PI * 0.5) * w
		var y := top - (1.0 - cos(round_ * PI * 0.5)) * 0.3
		var hang := maxf(absf(ang) - 0.38, 0.0) / 0.62
		x += hang * 0.03 + 0.018 * sin(z * 9.0 + 1.0) * hang
		y -= hang * (0.58 + 0.06 * absf(sin(z * PI * 3.2)))
		return Vector3(x * signf(ang), y, z)
	for i in nu:
		for j in nv:
			var quarter := (1 if i > nu / 2 else 0) + (1 if j >= nv / 2 else 0)
			var hem := j == 0 or j == nv - 1
			var lozenge := (i * 3 + j) % 5 == 0 and not hem
			var col := c if hem or quarter % 2 == 1 else a
			if lozenge:
				col = a if quarter % 2 == 1 else c
			var paint := BodyKit.paint(col)
			var q: Array[Vector3] = []
			for d: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				q.append(at.call((i + d.x) / nu, (j + d.y) / nv))
			var first := b.verts.size()
			for k in 4:
				var d: Vector2 = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k]
				var u := (i + d.x) / nu
				var v := (j + d.y) / nv
				var du: Vector3 = at.call(minf(u + 0.02, 1.0), v) - at.call(maxf(u - 0.02, 0.0), v)
				var dv: Vector3 = at.call(u, minf(v + 0.02, 1.0)) - at.call(u, maxf(v - 0.02, 0.0))
				var n := dv.cross(du).normalized()
				if n.dot(Vector3(signf(v - 0.5) * 0.4, 1.0, 0)) < 0.0 and absf(v - 0.5) < 0.2:
					n = -n
				b._add(q[k], n, paint, Vector2(0.01 + v, 0.01 + u), _cloth_hold(b, q[k]))
			b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
			b.indices.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


## What hangs beside a leg goes along with it a little.
func _cloth_hold(b: BodyKit, p: Vector3) -> Array:
	var share := smoothstep(-0.15, 0.3, p.z)
	var low := smoothstep(1.25, 0.8, p.y) * 0.45
	var parts := [["body", (1.0 - share) * (1.0 - low)], ["chest", share * (1.0 - low)]]
	var side := "l" if p.x > 0.0 else "r"
	if low > 0.01:
		if p.z > 0.25:
			parts.append(["leg_f" + side, low * smoothstep(0.1, 0.45, p.z)])
			parts.append(["chest", low * (1.0 - smoothstep(0.1, 0.45, p.z))])
		elif p.z < -0.25:
			parts.append(["leg_b" + side, low * smoothstep(-0.2, -0.5, p.z)])
			parts.append(["body", low * (1.0 - smoothstep(-0.2, -0.5, p.z))])
		else:
			parts.append(["body", low])
	return b.hold(parts)


## Saddle with a high back, bridle and reins, a plate on the forehead.
func _leather(b: BodyKit, a: Color) -> void:
	var hide := BodyKit.paint(Color("5a3320"), BodyKit.GLOSS)
	var gold := BodyKit.paint(Color("d9b44a"), BodyKit.GLOSS)
	var on := b.on("body", "chest", 0.45)
	b.loft([[Vector3(0, 1.585, -0.28), _v(0.16), Vector3(0, 0.02, 0), on], [Vector3(0, 1.62, -0.24), _v(0.2), Vector3(0, 0.035, 0), on], [Vector3(0, 1.6, -0.05), _v(0.21), Vector3(0, 0.03, 0), on],
		[Vector3(0, 1.62, 0.12), _v(0.18), Vector3(0, 0.035, 0), on], [Vector3(0, 1.6, 0.17), _v(0.14), Vector3(0, 0.02, 0), on]], 12, hide)
	b.loft([[Vector3(0, 1.6, -0.27), _v(0.19), Vector3(0, 0, 0.03), on], [Vector3(0, 1.76, -0.31), _v(0.17), Vector3(0, 0, 0.022), on], [Vector3(0, 1.83, -0.33), _v(0.1), Vector3(0, 0, 0.015), on], [Vector3(0, 1.845, -0.335), _v(0.01), Vector3(0, 0, 0.005), on]], 12, BodyKit.paint(a.darkened(0.25)))
	b.loft([[Vector3(0, 1.6, 0.16), _v(0.12), Vector3(0, 0, 0.03), on], [Vector3(0, 1.74, 0.2), _v(0.09), Vector3(0, 0, 0.022), on], [Vector3(0, 1.79, 0.21), _v(0.01), Vector3(0, 0, 0.005), on]], 12, BodyKit.paint(a.darkened(0.25)))
	var head := b.on("head")
	var o := Vector3(0, 1.99, 0.97)
	var down := Vector3(0, -0.62, 0.78).normalized()
	var over := Vector3(0, 0.78, 0.62)
	for ring: Array in [[0.4, 0.072, 0.08], [0.03, 0.105, 0.125]]:
		var pts: Array[Vector3] = []
		var rad: Array[float] = []
		for k in 13:
			var ang := TAU * k / 12.0
			pts.append(o + down * float(ring[0]) + _v(cos(ang) * float(ring[1])) + over * (sin(ang) * float(ring[2])))
			rad.append(0.011)
		b.cord(pts, rad, hide, head, 5, 0.5)
	for x: float in [-1.0, 1.0]:
		var cheek: Array[Vector3] = [o + down * 0.03 + Vector3(x * 0.106, 0, 0), o + down * 0.2 + Vector3(x * 0.1, 0, 0), o + down * 0.4 + Vector3(x * 0.074, 0, 0)]
		b.cord(cheek, [0.01, 0.01, 0.01] as Array[float], hide, head, 5, 0.5)
		b.ball(o + down * 0.4 + Vector3(x * 0.08, 0, 0), Vector3(0.012, 0.022, 0.022), gold, head, 4, 7)
	b.ball(o + down * 0.05 + over * 0.13, Vector3(0.05, 0.055, 0.02), gold, head, 4, 8, Basis(Vector3.RIGHT, -0.9))
	var reins: Array[Vector3] = []
	var radii: Array[float] = []
	for k in 9:
		var t := k / 8.0
		var x := 0.085 * cos(t * PI)
		reins.append(Vector3(x * lerpf(1.0, 2.2, sin(t * PI)), lerpf(1.74, 1.86, sin(t * PI)), lerpf(1.24, 0.42, sin(t * PI))))
		radii.append(0.009)
	b.cord(reins, radii, hide, b.on("neck", "chest", 0.5), 5, 0.6)


# --- Motion ------------------------------------------------------------------------------------------

## How the back moves under a rider: up and down (m), and its pitch (radians, nose down).
func seat_motion() -> Vector2:
	var canter := clampf(gait - 2.0, 0.0, 1.0)
	var trot := clampf(gait - 1.0, 0.0, 1.0) * (1.0 - canter)
	return Vector2(absf(sin(phase)) * 0.045 * trot + (0.5 + 0.5 * sin(phase)) * 0.09 * canter, sin(phase + 0.9) * 0.07 * canter)


func pose(delta: float, st: Dictionary) -> void:
	var anim: String = st.get("anim", "idle")
	var speed: float = st.get("speed", 0.0)
	set_bone_scale("eyes", Vector3(1, 0.12, 1) if anim == "sleep" or fmod(time, 4.3) < 0.12 else Vector3.ONE)
	var want := 0.0
	if speed > 0.1:
		want = clampf(remap(speed, 0.3, 1.7, 0.6, 1.0), 0.6, 1.0) if speed < 1.7 else (remap(speed, 1.7, 3.6, 1.0, 2.0) if speed < 3.6 else clampf(remap(speed, 3.6, 5.2, 2.0, 3.0), 2.0, 3.0))
	gait = move_toward(gait, want, delta * 4.0)
	var wind := sin(time * 1.3)
	rot("tail", Vector3(0.12 + 0.55 * clampf(gait - 1.0, 0.0, 2.0) * 0.5, wind * 0.12, 0))
	rot("tail2", Vector3(0.1 + 0.3 * clampf(gait - 1.0, 0.0, 2.0) * 0.5 + sin(phase + 1.0) * 0.08 * gait, sin(time * 1.3 - 0.8) * 0.2, 0))
	rot("ear_l", Vector3(0, 0, -0.12 - 0.25 * maxf(0.0, sin(time * 0.7) - 0.7)))
	rot("ear_r", Vector3(0, 0, 0.12 + 0.25 * maxf(0.0, sin(time * 0.6 + 2.0) - 0.7)))
	if gait > 0.05 and anim in ["idle", "walk", "run", "crouch", "follow", "ride"]:
		var canter := clampf(gait - 2.0, 0.0, 1.0)
		var trot := clampf(gait - 1.0, 0.0, 1.0) * (1.0 - canter)
		var walk := minf(gait, 1.0) * (1.0 - trot) * (1.0 - canter)
		phase += delta * (4.4 * walk + 9.0 * trot + 12.0 * canter)
		# When each leg swings forward, as a part of the turn: walk 4 beats, trot pairs, gallop bounds.
		var beats := {"fl": [0.25, 0.0, 0.42], "fr": [0.75, 0.5, 0.55], "bl": [0.0, 0.5, 0.92], "br": [0.5, 0.0, 0.05]}
		for id: String in LEGS:
			var off: Array = beats[id]
			var a := phase + TAU * (float(off[0]) * walk + float(off[1]) * trot + float(off[2]) * canter)
			var reach := 0.34 * walk + 0.42 * trot + 0.68 * canter
			var fold := maxf(0.0, cos(a))        # lifted while it comes forward
			var front := id.begins_with("f")
			rot("leg_" + id, Vector3(-sin(a) * reach + (0.0 if front else 0.1 * canter) - fold * (0.25 * trot + 0.35 * canter) * (1.0 if front else 0.3), 0, 0))
			rot("shin_" + id, Vector3(fold * (0.7 * walk + 1.15 * trot + 1.45 * canter) * (1.0 if front else -0.62) + (0.0 if front else 0.12 * canter), 0, 0))
			rot("hoof_" + id, Vector3(fold * (0.4 * walk + 0.7 * trot + 0.9 * canter), 0, 0))
		var m := seat_motion()
		offset("body", Vector3(0, m.x + absf(sin(phase * 2.0)) * 0.012 * walk, 0))
		rot("body", Vector3(m.y, 0, 0))
		rot("neck", Vector3(sin(phase * (2.0 if walk > 0.5 else 1.0) + 1.2) * (0.05 * walk + 0.1 * canter) + 0.18 * trot + 0.42 * canter, 0, 0))
		rot("neck2", Vector3(0.05 * trot + 0.12 * canter, 0, 0))
		rot("head", Vector3(-0.1 * trot - 0.42 * canter, 0, 0))
		return
	rot("chest", Vector3(sin(time * 1.7) * 0.012, 0, 0))
	match anim:
		"eat", "sniff", "dig":
			# Grazing: the neck goes right down.
			rot("neck", Vector3(1.0, 0.0, 0))
			rot("neck2", Vector3(0.62, 0.05 * sin(time * 0.8), 0))
			rot("head", Vector3(0.12 + sin(time * 5.0) * 0.05, sin(time * 0.7) * 0.12, 0))
			rot("leg_fl", Vector3(-0.22, 0, 0))
			rot("shin_fl", Vector3(0.05, 0, 0))
		"sleep":
			rot("neck", Vector3(0.45, 0, 0))
			rot("neck2", Vector3(0.25, 0, 0))
			rot("leg_br", Vector3(-0.12, 0, 0))
			rot("shin_br", Vector3(0.3, 0, 0))
		"rear":
			# Up on the hind legs: the start of a joust, a win.
			var up := sin(clampf(anim_time / 1.1, 0.0, 1.0) * PI)
			rot("root", Vector3(-0.62 * up, 0, 0))
			offset("root", Vector3(0, 0.28 * up, -0.42 * up))
			for id: String in ["fl", "fr"]:
				rot("leg_" + id, Vector3(-0.9 * up + sin(time * 9.0 + (0.0 if id == "fl" else 1.7)) * 0.25 * up, 0, 0))
				rot("shin_" + id, Vector3(1.3 * up, 0, 0))
			for id: String in ["bl", "br"]:
				rot("leg_" + id, Vector3(0.5 * up, 0, 0))
			rot("neck", Vector3(-0.15 * up, 0, 0))
		_:
			# Standing: looks about, shifts its weight, a nod now and then.
			rot("neck", Vector3(0.1 + sin(time * 0.43) * 0.08, sin(time * 0.31) * 0.2, 0))
			rot("neck2", Vector3(0.05, sin(time * 0.31 + 0.4) * 0.2, 0))
			rot("head", Vector3(sin(time * 0.5) * 0.05 + 0.12 * maxf(0.0, sin(time * 1.9) - 0.85), sin(time * 0.31 + 0.6) * 0.15, 0))
			rot("leg_bl", Vector3(-0.1 * smoothstep(0.3, 0.6, sin(time * 0.2)), 0, 0))
			rot("shin_bl", Vector3(0.28 * smoothstep(0.3, 0.6, sin(time * 0.2)), 0, 0))
