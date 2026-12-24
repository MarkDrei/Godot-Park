class_name GhostRide
extends Ride
## Geisterbahn: the car rolls in through the left door, past five funny frights in the dark, and out of the right door,
## seen from its seat. Whoever is scared holds the button and shuts their eyes; the brave ones look every ghost in
## the face. The inside only exists during the ride.

const SPEED := 2.3
## The track in the building's own coordinates (x along the front, +z towards the doors).
const TRACK := [Vector2(-5.5, 11.0), Vector2(-5.5, 7.0), Vector2(-5.5, 4.0), Vector2(-9.0, 2.0), Vector2(-10.0, -2.5),
	Vector2(-7.0, -5.5), Vector2(-2.0, -3.5), Vector2(2.5, -5.5), Vector2(7.5, -4.5), Vector2(10.0, -0.5),
	Vector2(7.5, 3.0), Vector2(5.5, 4.0), Vector2(5.5, 7.0), Vector2(5.5, 11.0)]
## The frights: where on the track (0..1) they come out, where they stand, what the panel says.
const FRIGHTS := [
	[0.19, Vector2(-10.9, -5.0), "ghost", "Ein Gespenst! Es winkt und wünscht gute Fahrt."],
	[0.29, Vector2(-5.9, -6.1), "skeleton", "Ein Skelett spielt Xylophon."],
	[0.39, Vector2(0.9, -2.5), "spider", "Eine Riesenspinne: „Schönen Tag noch!“"],
	[0.55, Vector2(9.9, -4.9), "pumpkin", "Drei Kürbisse kichern. Und kichern."],
	[0.71, Vector2(9.7, 4.6), "vampire", "Graf Zahnlos lächelt. Ganz ohne Zähne."],
]
const LO := Vector3(-12.7, 0.02, -6.8)
const HI := Vector3(12.7, 6.2, 6.8)

var brave := 0                # frights looked in the face
var _inside: Node3D
var _props: Array[Node3D] = []
var _out: Array[float] = []   # how far each fright has come out, 0..1
var _popped := []
var _length := 0.0
var _rabbit: Node3D           # Hoppel in the dark (FairStories, the magician's quest)
var _lids: Lids
var _pips: Array[int] = []
var _mat: ShaderMaterial
var _flash := 0.0
var _flash_at := Vector3.ZERO
var _parts := {}              # moving parts by name
var _tone := -1
var _eyes: Array[Node3D] = []
var _nose: Node3D             # the car as it looks inside
static var _hall_mesh: ArrayMesh


func _init() -> void:
	title = "Geisterbahn"
	host_id = "geistgustav"
	cost = 250
	ride_id = "ghost"
	joy = 32.0
	duration = 40.0


func describe() -> String:
	return "Eine Fahrt durch die lustige Geisterbahn – nur für Mutige. 2,50 € bei Geister-Gustav im Westpark."


func _world(q: Vector2) -> Vector3:
	var b := fair().ghost_base
	return Vector3(b.x + q.x, b.y, b.z + q.y)


func ride_begin() -> void:
	fair().ride_ghost = true
	fair().ghost_car.visible = true
	_length = 0.0
	for i in TRACK.size() - 1:
		_length += (TRACK[i] as Vector2).distance_to(TRACK[i + 1])
	duration = _length / SPEED + 1.5
	_popped = []
	brave = 0
	_flash = 0.0
	_tone = -1
	_pips.assign([0, 0, 0, 0, 0])
	_build_inside()
	actor.visible = false
	_lids = Lids.new()
	hud.add_child(_lids)
	hud.move_child(_lids, 0)
	set_pips(_pips)
	main_button("Augen zu!")
	hint("Trau dich hinzuschauen, sonst halt die Augen zu")
	host_say("Gute Fahrt! Und keine Angst … hoffentlich.")
	zoom(66.0)


func ride_end() -> void:
	fair().ride_ghost = false
	_rabbit = null
	actor.visible = true
	fair().ghost_car.visible = true
	for n in get_tree().get_nodes_in_group("ghost_house"):
		(n as Node3D).visible = true
	if is_instance_valid(_inside):
		_inside.queue_free()
	_props.clear()
	_parts.clear()
	_eyes.clear()
	_nose = null


## Point and direction at `s` metres along the track, the corners rounded.
func _pose(s: float) -> Array:
	var a := _at(s - 0.7)
	var b := _at(s + 0.7)
	var d := (b - a).normalized()
	return [_world((a + b + _at(s) * 2.0) * 0.25), Vector3(d.x, 0, d.y)]


func _at(s: float) -> Vector2:
	s = clampf(s, 0.0, _length)
	for i in TRACK.size() - 1:
		var a: Vector2 = TRACK[i]
		var b: Vector2 = TRACK[i + 1]
		var l := a.distance_to(b)
		if s <= l or i == TRACK.size() - 2:
			return a.lerp(b, clampf(s / maxf(l, 0.001), 0.0, 1.0))
		s -= l
	return TRACK[0]


func ride_update(delta: float) -> void:
	var s := clampf((t - 0.5) * SPEED, 0.0, _length)
	var pose: Array = _pose(s)
	var car := fair().ghost_car
	car.global_transform = Transform3D(Basis.looking_at(-(pose[1] as Vector3), Vector3.UP) * Basis(Vector3.BACK, 0.02 * sin(t * 5.0)), (pose[0] as Vector3) + Vector3(0, 0.1 + 0.012 * sin(t * 17.0), 0))
	var k := s / _length
	# The house and the car as they look from outside, and from within only the hall and the car's nose.
	var indoors := s > 3.7 and s < _length - 3.6
	car.visible = not indoors
	for n in get_tree().get_nodes_in_group("ghost_house"):
		(n as Node3D).visible = not indoors
	_nose.visible = indoors
	_nose.global_transform = car.global_transform
	_lids.shut = move_toward(_lids.shut, 1.0 if holding else 0.0, delta * 7.0)
	for i in FRIGHTS.size():
		var fr: Array = FRIGHTS[i]
		if i in _popped or k < fr[0]:
			continue
		_popped.append(i)
		_jump_out(i)
	if fmod(t, 0.62) < delta and k > 0.08 and k < 0.92:
		Sound.play("clack", null, -20.0, 0.6)
	if k > 0.86 and _rabbit == null and FairStories.step() == 2 and Gameplay.stories:
		tell(Gameplay.stories.in_ghost_train(), 6.0)
		_rabbit = Node3D.new()
		var rm := MeshInstance3D.new()
		rm.mesh = FairModels.rabbit()
		_rabbit.add_child(rm)
		_rabbit.position = _world(Vector2(7.0, 5.2))
		_rabbit.scale = Vector3.ONE * 1.6
		_inside.add_child(_rabbit)
	if _rabbit:
		_rabbit.position.x += delta * 1.2
	for i in _props.size():
		if i in _popped:
			_out[i] = minf(_out[i] + delta * 2.2, 1.0)
		_animate(i, _out[i])
	_flash = move_toward(_flash, 1.0 if not _popped.is_empty() else 0.0, delta * 2.2)
	_mat.set_shader_parameter("flash", Vector4(_flash_at.x, _flash_at.y, _flash_at.z, _flash))
	for i in _eyes.size():      # eyes that blink in the dark
		_eyes[i].scale.y = 0.06 if fmod(t * 0.7 + i * 1.7, 3.1) < 0.14 else 1.0


func _jump_out(i: int) -> void:
	var fr: Array = FRIGHTS[i]
	var kind: String = fr[2]
	tell(fr[3], 3.4)
	_flash = 2.6
	var to_track := (_world(Vector2(0, 0)) - _world(fr[1])).normalized()
	_flash_at = _world(fr[1]) + Vector3(0, 2.6, 0) + to_track * 1.6
	Sound.play({"ghost": "owl", "skeleton": "clack", "spider": "whoosh", "pumpkin": "boing", "vampire": "creak"}[kind], null, 0.0, {"ghost": 0.8, "pumpkin": 1.4}.get(kind, 1.0))
	Sound.play("bump", null, -4.0, 0.7)
	kick(0.12)
	# Looking for a moment counts.
	later(0.75, func() -> void:
		if _lids.shut < 0.5:
			brave += 1
			_pips[i] = GameHud.Pips.HIT
			set_pips(_pips)
			Sound.play("coin", null, -14.0, 1.2)
			learned())


## A fright comes out (o 0..1) and goes on with what it does.
func _animate(i: int, o: float) -> void:
	var n := _props[i]
	var e := 1.0 - pow(1.0 - o, 3.0)
	var home := _world(FRIGHTS[i][1])
	match FRIGHTS[i][2]:
		"ghost":
			n.position = home + Vector3(0, lerpf(-2.6, 0.35 + 0.14 * sin(t * 2.2), e), 0)
			n.rotation.z = 0.08 * sin(t * 1.7)
			(_parts["wave"] as Node3D).rotation.z = 0.7 + 0.5 * sin(t * 7.0)
		"skeleton":
			n.position = home + Vector3(0, lerpf(-2.2, 0.0, e), 0)
			var beat := int(t * 6.0)
			for s: String in ["arm_l", "arm_r"]:
				var on := (beat % 2 == 0) == (s == "arm_l")
				(_parts[s] as Node3D).rotation.x = lerpf(-0.75, -0.25, absf(sin(t * 6.0 * PI))) if on else -0.75
			(_parts["skull"] as Node3D).rotation = Vector3(0.12 * sin(t * 12.0), 0.3 * sin(t * 3.0), 0)
			if o > 0.6 and beat != _tone and t < _length * 0.52 / SPEED:
				_tone = beat
				Sound.play("chime", null, -10.0, [1.0, 1.12, 1.26, 1.5, 1.68, 2.0][(beat * 5) % 6])
		"spider":
			n.position = home + Vector3(0, lerpf(6.0, 1.75 + 0.12 * sin(t * 2.4), e), 0)
			n.rotation.y = atan2(-1.0, -0.15) + 0.2 * sin(t * 1.4)
			for k in 8:
				(_parts["leg%d" % k] as Node3D).rotation.x = 0.16 * sin(t * 9.0 + k * 1.9)
		"pumpkin":
			n.position = home
			for k in 3:
				var p: Node3D = _parts["pumpkin%d" % k]
				var hop := absf(sin(t * 8.0 + k * 1.1)) * 0.12 * e
				p.scale = Vector3(1.0 + hop * 0.4, 1.0 - hop, 1.0 + hop * 0.4) * lerpf(0.25, 1.0, e)
				p.rotation.z = 0.1 * sin(t * 8.0 + k * 2.0) * e
		"vampire":
			n.position = home
			(_parts["lid"] as Node3D).rotation.y = lerpf(0.0, -2.1, e)
			var v: Node3D = _parts["count"]
			v.position = Vector3(0, 0, lerpf(-0.1, 0.55, e))
			v.rotation.x = 0.34 * smoothstep(0.7, 1.0, o) * maxf(0.0, sin(t * 2.4))


func mount() -> Transform3D:
	return fair().ghost_car.global_transform.translated_local(Vector3(0, 0.32, -0.3))


## From the seat, over the car's nose; the head turns towards what has just come out.
func camera_pose() -> Array:
	var xf := fair().ghost_car.global_transform
	var eye := xf * Vector3(0, 1.62, -0.3)
	var ahead := xf * Vector3(0, 1.25, 5.0)
	if _popped.is_empty():
		return [eye, ahead]
	var i: int = _popped[-1]
	var to := _world(FRIGHTS[i][1]) + Vector3(0, 1.7, 0)
	var v := to - eye
	var front := (ahead - eye).normalized().dot(v.normalized())
	var k := 0.82 * smoothstep(-0.55, 0.25, front) * smoothstep(0.0, 0.5, _out[i])
	return [eye, eye + (ahead - eye).normalized().slerp(v.normalized(), k) * 5.0]


# --- The hall -----------------------------------------------------------------------------------

## Stone walls, a floor of slabs, beams, lanterns, slime, graves, rails, and the frights. Everything is lit by the
## lamps in haunted.gdshader.
func _build_inside() -> void:
	_mat = Materials.get_material("haunted") as ShaderMaterial
	_inside = Node3D.new()
	_inside.name = "GhostInside"
	add_child(_inside)
	_inside.global_position = fair().ghost_base
	var r := RandomNumberGenerator.new()
	r.seed = 13
	var lamps: Array = []       # [place, reach, colour, flicker]
	# The hall itself stays the same, so it is made only once.
	if _hall_mesh == null:
		var stones := MeshKit.new()
		_hall(stones, r)
		_hall_mesh = stones.commit()
	_show(_inside, _hall_mesh)
	var kit := MeshKit.new()
	for i in [4, 6, 8, 10]:
		var q: Vector2 = TRACK[i]
		var at := Vector3(q.x + (1.75 if q.x < 0.0 else -1.75), 0, q.y)
		_lantern(kit, at)
		lamps.append([at + Vector3(0, 2.05, 0), 6.5, Color("ff9a3a") * 1.9, 0.35])
	lamps.append([Vector3(-9.0, 0.6, -6.0), 5.5, Color("49e03a") * 1.2, 0.1])
	lamps.append([Vector3(3.5, 0.6, -6.2), 5.5, Color("49e03a") * 1.2, 0.1])
	lamps.append([Vector3(-0.5, 5.4, 3.5), 8.5, Color("7a5af0") * 1.5, 0.05])
	lamps.append([Vector3(-5.5, 3.4, 6.0), 5.0, Color("8a7af0") * 1.3, 0.0])      # light falls in at the doors
	lamps.append([Vector3(5.5, 3.4, 6.0), 5.0, Color("8a7af0") * 1.3, 0.0])
	lamps.append([Vector3(11.6, 1.2, -5.6), 5.0, Color("ff7a1a") * 1.6, 0.45])
	_slime(kit, r)
	_graves(kit, r)
	_rails(kit)
	_add(_inside, kit)
	# The car once more, in the hall's light.
	_nose = MeshInstance3D.new()
	(_nose as MeshInstance3D).mesh = fair().ghost_car.mesh
	(_nose as MeshInstance3D).material_override = _mat
	_nose.top_level = true
	_inside.add_child(_nose)
	# Pairs of eyes in the dark.
	_eyes.clear()
	for i in 9:
		var back := i % 2 == 0
		var e := Node3D.new()
		e.position = Vector3(-11.0 + i * 2.7, r.randf_range(2.4, 4.6), -6.62 if back else 6.62)
		e.rotation.y = 0.0 if back else PI
		_inside.add_child(e)
		var ek := MeshKit.new()
		ek.smooth = true
		ek.use("solid", 0.2)
		for s: float in [-1.0, 1.0]:
			ek.sphere(Vector3(0.17 * s, 0, 0.0), Vector3(0.115, 0.13, 0.04), [Color("fff6c0"), Color("ffd0d0"), Color("d0ffd8")][i % 3], 8, 14)
		ek.use("solid", 1.0)
		for s: float in [-1.0, 1.0]:
			ek.sphere(Vector3(0.17 * s + 0.02, -0.01, 0.034), Vector3(0.036, 0.06, 0.014), Color("050508"), 6, 10)
		_add(e, ek)
		_eyes.append(e)
	var where: Array[Vector4] = []
	var cols: Array[Vector4] = []
	for l: Array in lamps:
		var p := fair().ghost_base + (l[0] as Vector3)
		where.append(Vector4(p.x, p.y, p.z, l[1]))
		var c: Color = (l[2] as Color)
		cols.append(Vector4(c.r, c.g, c.b, l[3]))
	_mat.set_shader_parameter("lamps", where)
	_mat.set_shader_parameter("colours", cols)
	_mat.set_shader_parameter("lamp_count", where.size())
	_mat.set_shader_parameter("flash", Vector4.ZERO)
	_props.clear()
	_out.clear()
	_parts.clear()
	for fr: Array in FRIGHTS:
		var n := Node3D.new()
		_inside.add_child(n)
		n.top_level = true
		var p := _world(fr[1])
		n.position = p
		# They face the track where one passes them.
		var near: Vector2 = _at(_length * float(fr[0]))
		n.rotation.y = atan2(near.x - (fr[1] as Vector2).x, near.y - (fr[1] as Vector2).y)
		_fright(n, fr[2])
		_props.append(n)
		_out.append(0.0)


## A kit's mesh in the hall's own light.
func _add(to: Node3D, kit: MeshKit) -> MeshInstance3D:
	return _show(to, kit.commit())


func _show(to: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, _mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


func _hall(kit: MeshKit, r: RandomNumberGenerator) -> void:
	# Walls of rough blocks, every one a little prouder or shyer than the next.
	var rows := 9
	var bh := (HI.y - LO.y) / rows
	for w: Array in [[Vector3(LO.x, 0, LO.z), Vector3(1, 0, 0), HI.x - LO.x, Vector3(0, 0, 1)], [Vector3(HI.x, 0, HI.z), Vector3(-1, 0, 0), HI.x - LO.x, Vector3(0, 0, -1)],
			[Vector3(LO.x, 0, HI.z), Vector3(0, 0, -1), HI.z - LO.z, Vector3(1, 0, 0)], [Vector3(HI.x, 0, LO.z), Vector3(0, 0, 1), HI.z - LO.z, Vector3(-1, 0, 0)]]:
		var o: Vector3 = w[0]
		var u: Vector3 = w[1]
		var long: float = w[2]
		var n: Vector3 = w[3]
		if n.z > -0.5:
			kit.quad(o, o + u * long, o + u * long + Vector3(0, HI.y, 0), o + Vector3(0, HI.y, 0), Color("17121e"))
		else:
			for q: Vector4 in [Vector4(0, 5.4, 0, HI.y), Vector4(5.4, 9.0, 4.2, HI.y), Vector4(9.0, 16.4, 0, HI.y), Vector4(16.4, 20.0, 4.2, HI.y), Vector4(20.0, long, 0, HI.y)]:
				kit.quad(o + u * q.x + Vector3(0, q.z, 0), o + u * q.y + Vector3(0, q.z, 0), o + u * q.y + Vector3(0, q.w, 0), o + u * q.x + Vector3(0, q.w, 0), Color("17121e"))
		for row in rows:
			var x := -0.55 * (row % 2)
			while x < long:
				var bw := r.randf_range(0.85, 1.35)
				var a := maxf(x, 0.0) + 0.03
				var b := minf(x + bw, long) - 0.03
				x += bw
				if b - a < 0.1:
					continue
				# The doorways in the front wall.
				var mid := o + u * ((a + b) * 0.5)
				if n.z < -0.5 and row < 6 and absf(absf(mid.x) - 5.5) < 1.75:
					continue
				var d := r.randf_range(0.05, 0.13)
				var y0 := LO.y + row * bh + 0.025
				var y1 := y0 + bh - 0.05
				var c := Color("6a6078").lerp(Color("4c4660"), r.randf()).darkened(0.1 * r.randf())
				var f := [o + u * (a + 0.04) + Vector3(0, y0 + 0.04, 0) + n * d, o + u * (b - 0.04) + Vector3(0, y0 + 0.04, 0) + n * d,
					o + u * (b - 0.04) + Vector3(0, y1 - 0.04, 0) + n * d, o + u * (a + 0.04) + Vector3(0, y1 - 0.04, 0) + n * d]
				var g := [o + u * a + Vector3(0, y0, 0) + n * 0.01, o + u * b + Vector3(0, y0, 0) + n * 0.01, o + u * b + Vector3(0, y1, 0) + n * 0.01, o + u * a + Vector3(0, y1, 0) + n * 0.01]
				kit.quad(f[0], f[1], f[2], f[3], c)
				for k in 4:
					kit.quad(g[k], g[(k + 1) % 4], f[(k + 1) % 4], f[k], c.darkened(0.1))
	# Slabs on the floor.
	var x := LO.x
	while x < HI.x:
		var z := LO.z
		while z < HI.z:
			var c := Color("3e3848").lerp(Color("2c2836"), r.randf())
			var y := LO.y + r.randf_range(0.0, 0.03)
			kit.quad(Vector3(x + 0.02, y, minf(z + 1.38, HI.z)), Vector3(minf(x + 1.38, HI.x), y, minf(z + 1.38, HI.z)), Vector3(minf(x + 1.38, HI.x), y, z + 0.02), Vector3(x + 0.02, y, z + 0.02), c)
			z += 1.4
		x += 1.4
	kit.quad(Vector3(LO.x, LO.y - 0.01, HI.z), Vector3(HI.x, LO.y - 0.01, HI.z), Vector3(HI.x, LO.y - 0.01, LO.z), Vector3(LO.x, LO.y - 0.01, LO.z), Color("0c0a12"))
	# The ceiling, beams under it, bats and webs hanging from them.
	kit.quad(Vector3(LO.x, HI.y, LO.z), Vector3(HI.x, HI.y, LO.z), Vector3(HI.x, HI.y, HI.z), Vector3(LO.x, HI.y, HI.z), Color("120d1a"))
	for i in 9:
		var bx := LO.x + 1.4 + i * 2.85
		kit.box(Vector3(bx, HI.y - 0.16, 0), Vector3(0.28, 0.32, HI.z - LO.z), Color("4a3626"))
		for k in 3:
			_bat(kit, Vector3(bx, HI.y - 0.34, -5.0 + r.randf() * 10.0), r.randf() * TAU)
	for c: Vector3 in [Vector3(LO.x + 0.15, HI.y - 0.3, LO.z + 0.15), Vector3(HI.x - 0.15, HI.y - 0.3, LO.z + 0.15), Vector3(LO.x + 0.15, HI.y - 0.3, HI.z - 0.15), Vector3(HI.x - 0.15, HI.y - 0.3, HI.z - 0.15)]:
		_web(kit, c, Vector3(-signf(c.x), 0, 0), Vector3(0, 0, -signf(c.z)))
	_web(kit, Vector3(-3.0, HI.y - 0.35, LO.z + 0.2), Vector3(1, 0, 0), Vector3(0, -1, 0.15))


func _bat(kit: MeshKit, at: Vector3, yaw: float) -> void:
	kit.push(Transform3D(Basis(Vector3.UP, yaw), at))
	kit.smooth = true
	kit.sphere(Vector3(0, -0.14, 0), Vector3(0.06, 0.12, 0.06), Color("3a2c44"), 6, 9)
	kit.sphere(Vector3(0, -0.28, 0), Vector3(0.055, 0.05, 0.055), Color("3a2c44"), 6, 9)
	kit.smooth = false
	for s: float in [-1.0, 1.0]:
		kit.tri(Vector3(0, -0.02, 0.05), Vector3(0.13 * s, -0.12, 0.03), Vector3(0.02 * s, -0.3, 0.06), Color("50405c"))
		kit.tri(Vector3(0.03 * s, -0.31, 0), Vector3(0.055 * s, -0.38, 0), Vector3(0.0, -0.32, 0.02), Color("50405c"))
	kit.use("solid", 0.2)
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(0.022 * s, -0.285, 0.05), Vector3(0.011, 0.011, 0.008), Color("ff5a4a"), 4, 6)
	kit.use("solid", 1.0)
	kit.pop()


## A cobweb in a corner: threads out along u and v, rings between them.
func _web(kit: MeshKit, c: Vector3, u: Vector3, v: Vector3) -> void:
	var col := Color("b8b4cc")
	var ends: Array[Vector3] = []
	for k in 6:
		var a := PI * 0.5 * k / 5.0
		ends.append((u * cos(a) + v * sin(a)) * (1.9 - 0.25 * (k % 2)) + Vector3(0, -0.5 * sin(a * 2.0), 0))
	for k in 6:
		kit.rod(c, c + ends[k], 0.008, 0.005, 4, col, false)
		if k < 5:
			for q in 5:
				var f := 0.22 + q * 0.17
				kit.rod(c + ends[k] * f, c + ends[k + 1] * f + Vector3(0, -0.02, 0), 0.005, 0.005, 3, col, false)


func _lantern(kit: MeshKit, at: Vector3) -> void:
	kit.smooth = true
	kit.rod(at, at + Vector3(0, 2.3, 0), 0.045, 0.035, 8, Color("5a5266"))
	kit.rod(at + Vector3(0, 2.3, 0), at + Vector3(0.0, 2.42, 0), 0.16, 0.02, 10, Color("5a5266"))
	kit.cylinder(at, 0.1, 0.17, 0.1, 12, Color("5a5266"))
	kit.use("solid", 0.2)
	kit.sphere(at + Vector3(0, 2.1, 0), Vector3(0.1, 0.17, 0.1), Color("ffb04a"), 8, 12)
	kit.use("solid", 1.0)
	for k in 4:
		var a := TAU * k / 4 + 0.4
		var d := Vector3(cos(a), 0, sin(a)) * 0.14
		kit.rod(at + d + Vector3(0, 1.88, 0), at + d + Vector3(0, 2.32, 0), 0.012, 0.012, 5, Color("5a5266"))
	kit.smooth = false


## Slime runs down the back wall and lies in puddles.
func _slime(kit: MeshKit, r: RandomNumberGenerator) -> void:
	kit.smooth = true
	for i in 34:
		var x := LO.x + 0.6 + i * 0.74
		if absf(x + 4.5) < 1.2 or absf(x - 7.0) < 1.6:
			continue
		var long := r.randf_range(0.35, 1.5)
		var top := 1.5 + 0.5 * sin(i * 0.9)
		kit.rod(Vector3(x, top, LO.z + 0.14), Vector3(x, top - long, LO.z + 0.17), r.randf_range(0.08, 0.15), 0.05, 10, Color("6ae04a"))
		kit.sphere(Vector3(x, top - long, LO.z + 0.17), Vector3(0.075, 0.11, 0.065), Color("8af06a"), 8, 12)
		kit.sphere(Vector3(x + 0.34, top + 0.04, LO.z + 0.12), Vector3(0.42, 0.16, 0.08), Color("6ae04a"), 8, 14)
	for p: Vector3 in [Vector3(-9.0, 0.03, -6.0), Vector3(3.4, 0.03, -6.1), Vector3(1.0, 0.03, -6.3)]:
		kit.sphere(p, Vector3(0.9, 0.03, 0.42), Color("6ae04a"), 5, 18)
		for k in 3:
			kit.sphere(p + Vector3(-0.4 + k * 0.4, 0.03, 0.1 * (k % 2)), Vector3(0.1, 0.07, 0.1), Color("7af05a"), 6, 10)
	kit.smooth = false


## Gravestones with a candle here and there, a cauldron, barrels.
func _graves(kit: MeshKit, r: RandomNumberGenerator) -> void:
	for g: Array in [[-11.6, 4.6, 0.6], [-8.6, 5.7, 0.2], [-2.0, 5.6, -0.2], [0.8, 4.6, 0.1], [2.6, 5.9, -0.1], [-4.5, 0.4, 0.3], [-1.6, 0.8, -0.2], [2.4, -0.6, 0.15], [5.2, 0.6, -0.25],
			[11.5, 5.6, -0.6], [11.8, -4.0, -0.9], [-11.8, -5.4, 0.9]]:
		kit.push(Transform3D(Basis(Vector3.UP, g[2]) * Basis(Vector3.BACK, r.randf_range(-0.1, 0.1)), Vector3(g[0], 0, g[1])))
		var h := r.randf_range(0.7, 1.1)
		var c := Color("807a90").darkened(r.randf() * 0.2)
		kit.box(Vector3(0, h * 0.5, 0), Vector3(0.62, h, 0.16), c)
		kit.smooth = true
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, h, 0)))
		kit.cylinder(Vector3(0, -0.08, 0), 0.16, 0.31, 0.31, 20, c)
		kit.pop()
		kit.smooth = false
		kit.box(Vector3(0, h * 0.72, 0.085), Vector3(0.34, 0.05, 0.02), c.darkened(0.45))
		kit.box(Vector3(0, h * 0.72, 0.085), Vector3(0.05, 0.3, 0.02), c.darkened(0.45))
		kit.box(Vector3(0, 0.04, 0.5), Vector3(0.7, 0.1, 0.95), Color("3a2e2a"))
		if r.randf() < 0.6:
			kit.smooth = true
			kit.cylinder(Vector3(0.22, 0.08, 0.3), 0.16, 0.035, 0.03, 8, Color("f0e8d8"))
			kit.use("solid", 0.2)
			kit.sphere(Vector3(0.22, 0.29, 0.3), Vector3(0.02, 0.045, 0.02), Color("ffc050"), 5, 8)
			kit.use("solid", 1.0)
			kit.smooth = false
		kit.pop()


func _rails(kit: MeshKit) -> void:
	var s := 4.1       # outside lie the house's own rails
	while s < _length - 4.6:
		var a := _at(s)
		var b := _at(s + 0.5)
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x)
		for k: float in [-0.5, 0.5]:
			var p := a + side * k
			var q := b + side * k
			kit.beam(Vector3(p.x, 0.07, p.y), Vector3(q.x, 0.07, q.y), Vector2(0.06, 0.08), Color("9a96a8"))
		kit.push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(a.x, 0.035, a.y)))
		kit.box(Vector3.ZERO, Vector3(1.4, 0.05, 0.18), Color("4a3626"))
		kit.pop()
		s += 0.5


# --- The frights --------------------------------------------------------------------------------------

## A part that moves on its own, turning about `at`.
func _part(to: Node3D, name: String, at: Vector3, kit: MeshKit) -> Node3D:
	var n := Node3D.new()
	n.position = at
	to.add_child(n)
	_add(n, kit)
	_parts[name] = n
	return n


func _fright(n: Node3D, kind: String) -> void:
	var kit := MeshKit.new()
	kit.smooth = true
	match kind:
		"ghost":
			var white := Color("e8e6ff")
			kit.use("solid", 1.0)
			kit.lathe(PackedVector2Array([Vector2(0.78, 0.2), Vector2(0.72, 0.6), Vector2(0.62, 1.2), Vector2(0.58, 1.7), Vector2(0.54, 2.1), Vector2(0.42, 2.45), Vector2(0.22, 2.64), Vector2(0.0, 2.7)]), 30, white)
			for k in 9:      # the hem in waves
				var a := TAU * k / 9
				kit.sphere(Vector3(cos(a) * 0.66, 0.2, sin(a) * 0.66), Vector3(0.22, 0.3, 0.22), white, 8, 12)
			for s: float in [-1.0, 1.0]:
				kit.sphere(Vector3(0.2 * s, 2.12, 0.49), Vector3(0.105, 0.16, 0.05), Color("0a0812"), 9, 14)
				kit.sphere(Vector3(0.2 * s + 0.03, 2.18, 0.535), Vector3(0.03, 0.04, 0.012), Color("ffffff"), 5, 8)
				kit.sphere(Vector3(0.36 * s, 1.9, 0.46), Vector3(0.09, 0.05, 0.04), Color("ffb0c8"), 6, 10)
			kit.sphere(Vector3(0, 1.8, 0.55), Vector3(0.1, 0.14, 0.04), Color("0a0812"), 9, 14)
			kit.sphere(Vector3(-0.66, 1.35, 0.25), Vector3(0.16, 0.3, 0.16), white, 9, 14)
			_add(n, kit)
			var arm := MeshKit.new()
			arm.smooth = true
			arm.rod(Vector3.ZERO, Vector3(0.1, 0.62, 0.05), 0.17, 0.13, 14, white)
			arm.sphere(Vector3(0.12, 0.74, 0.05), Vector3(0.17, 0.19, 0.13), white, 9, 14)
			_part(n, "wave", Vector3(0.55, 1.5, 0.12), arm)
		"skeleton":
			var bone := Color("f0ead8")
			for k in 6:
				kit.sphere(Vector3(0, 0.98 + k * 0.1, 0), Vector3(0.045, 0.045, 0.045), bone, 6, 9)
			for k in 4:
				for s: float in [-1.0, 1.0]:
					for q in 5:
						var a0 := lerpf(-0.2, PI * 0.86, q / 5.0)
						var a1 := lerpf(-0.2, PI * 0.86, (q + 1) / 5.0)
						var rw := 0.22 - 0.014 * k
						kit.rod(Vector3(sin(a0) * rw * s, 1.52 - k * 0.1, cos(a0) * -0.13 + 0.02), Vector3(sin(a1) * rw * s, 1.52 - k * 0.1, cos(a1) * -0.13 + 0.02), 0.018, 0.018, 6, bone, false)
			kit.sphere(Vector3(0, 0.96, 0), Vector3(0.19, 0.1, 0.11), bone, 8, 14)
			for s: float in [-1.0, 1.0]:
				kit.rod(Vector3(0.1 * s, 0.92, 0), Vector3(0.13 * s, 0.5, 0.05), 0.035, 0.03, 8, bone)
				kit.rod(Vector3(0.13 * s, 0.5, 0.05), Vector3(0.13 * s, 0.06, 0), 0.03, 0.026, 8, bone)
				kit.sphere(Vector3(0.13 * s, 0.04, 0.06), Vector3(0.055, 0.035, 0.12), bone, 6, 10)
				kit.sphere(Vector3(0.24 * s, 1.56, 0), Vector3(0.055, 0.05, 0.05), bone, 6, 9)
			# The xylophone on trestles.
			kit.smooth = false
			for k in 8:
				kit.box(Vector3(-0.56 + k * 0.16, 1.02, 0.56), Vector3(0.12, 0.035, 0.46 - k * 0.026), [Color("e8442e"), Color("f28a2a"), Color("f2d030"), Color("6ac04a"), Color("3a9ae0"), Color("6a5ae0"), Color("c05ae0"), Color("f07ab0")][k])
			for z: float in [0.42, 0.7]:
				kit.box(Vector3(0, 0.98, z), Vector3(1.36, 0.05, 0.05), Color("8a5a34"))
			for q: Vector2 in [Vector2(-0.6, 0.42), Vector2(0.6, 0.42), Vector2(-0.6, 0.7), Vector2(0.6, 0.7)]:
				kit.beam(Vector3(q.x, 0, q.y), Vector3(q.x, 0.98, q.y), Vector2(0.05, 0.05), Color("8a5a34"))
			_add(n, kit)
			for s: float in [-1.0, 1.0]:
				var arm := MeshKit.new()
				arm.smooth = true
				arm.rod(Vector3.ZERO, Vector3(0.05 * s, -0.3, 0.1), 0.028, 0.024, 8, bone)
				arm.rod(Vector3(0.05 * s, -0.3, 0.1), Vector3(-0.02 * s, -0.24, 0.42), 0.024, 0.02, 8, bone)
				arm.sphere(Vector3(-0.02 * s, -0.24, 0.45), Vector3(0.045, 0.03, 0.05), bone, 6, 9)
				arm.rod(Vector3(-0.02 * s, -0.22, 0.42), Vector3(-0.06 * s, -0.16, 0.74), 0.01, 0.01, 6, Color("c99a5e"))
				arm.sphere(Vector3(-0.06 * s, -0.16, 0.76), Vector3(0.04, 0.04, 0.04), Color("e8442e"), 6, 10)
				_part(n, "arm_l" if s > 0.0 else "arm_r", Vector3(0.26 * s, 1.54, 0.0), arm)
			var skull := MeshKit.new()
			skull.smooth = true
			skull.sphere(Vector3(0, 0.17, 0), Vector3(0.17, 0.18, 0.19), bone, 12, 18)
			skull.sphere(Vector3(0, 0.03, 0.08), Vector3(0.1, 0.08, 0.09), bone, 8, 14)
			for s: float in [-1.0, 1.0]:
				skull.sphere(Vector3(0.068 * s, 0.16, 0.165), Vector3(0.05, 0.055, 0.03), Color("0a0812"), 7, 12)
				skull.use("solid", 0.2)
				skull.sphere(Vector3(0.068 * s, 0.16, 0.188), Vector3(0.015, 0.015, 0.008), Color("7affb0"), 5, 8)
				skull.use("solid", 1.0)
			skull.sphere(Vector3(0, 0.085, 0.18), Vector3(0.02, 0.028, 0.014), Color("0a0812"), 5, 8)
			skull.smooth = false
			for k in 6:
				skull.box(Vector3(-0.05 + k * 0.02, 0.02, 0.163), Vector3(0.016, 0.035, 0.012), Color("ffffff"))
			skull.box(Vector3(0, 0.36, 0), Vector3(0.44, 0.02, 0.44), Color("16141c"))      # a top hat
			skull.smooth = true
			skull.cylinder(Vector3(0, 0.35, 0), 0.27, 0.14, 0.155, 18, Color("16141c"))
			skull.cylinder(Vector3(0, 0.37, 0), 0.05, 0.147, 0.148, 18, Color("c8281e"), false)
			_part(n, "skull", Vector3(0, 1.66, 0.02), skull)
		"spider":
			var fur := Color("5a4668")
			kit.sphere(Vector3(0, 0.1, -0.55), Vector3(0.62, 0.55, 0.7), fur, 14, 22)
			for k in 5:
				kit.sphere(Vector3(0, 0.52 - absf(k - 2) * 0.05, -0.95 + k * 0.2), Vector3(0.14, 0.04, 0.07), Color("e0508a"), 6, 10)
			kit.sphere(Vector3(0, 0.05, 0.2), Vector3(0.4, 0.36, 0.38), fur.lightened(0.06), 12, 18)
			for s: float in [-1.0, 1.0]:
				kit.sphere(Vector3(0.15 * s, 0.18, 0.5), Vector3(0.13, 0.15, 0.08), Color("ffffff"), 9, 14)
				kit.sphere(Vector3(0.13 * s, 0.16, 0.57), Vector3(0.055, 0.075, 0.03), Color("0a0812"), 7, 11)
				kit.sphere(Vector3(0.31 * s, 0.24, 0.42), Vector3(0.065, 0.075, 0.05), Color("ffffff"), 7, 11)
				kit.sphere(Vector3(0.31 * s, 0.23, 0.465), Vector3(0.028, 0.036, 0.014), Color("0a0812"), 5, 8)
				kit.sphere(Vector3(0.09 * s, -0.13, 0.55), Vector3(0.035, 0.07, 0.035), Color("fff6dc"), 6, 9)
			kit.sphere(Vector3(0, -0.06, 0.55), Vector3(0.15, 0.03, 0.03), Color("e0508a"), 5, 10)
			kit.rod(Vector3(0, 0.5, -0.4), Vector3(0, 6.0, -0.4), 0.012, 0.012, 5, Color("d8d4e8"), false)
			_add(n, kit)
			for k in 8:
				var s := -1.0 if k < 4 else 1.0
				var z := -0.15 + (k % 4) * 0.15
				var leg := MeshKit.new()
				leg.smooth = true
				var knee := Vector3(0.7 * s, 0.5, ((k % 4) - 1.5) * 0.3)
				var foot := Vector3(1.15 * s, -0.45, ((k % 4) - 1.5) * 0.55)
				leg.rod(Vector3.ZERO, knee, 0.055, 0.045, 9, fur)
				leg.sphere(knee, Vector3(0.06, 0.06, 0.06), Color("e0508a"), 6, 10)
				leg.rod(knee, foot, 0.045, 0.02, 9, fur)
				_part(n, "leg%d" % k, Vector3(0.3 * s, 0.0, z), leg)
		"pumpkin":
			for k in 3:
				var p := MeshKit.new()
				p.smooth = true
				for q in 9:      # ribs
					var a := TAU * q / 9
					p.sphere(Vector3(cos(a) * 0.24, 0.5, sin(a) * 0.24), Vector3(0.36, 0.47, 0.36), Color("f0801e") if q % 2 else Color("e06e14"), 10, 14)
				p.rod(Vector3(0, 0.92, 0), Vector3(0.05, 1.16, 0.02), 0.075, 0.05, 9, Color("4f7a3a"))
				p.smooth = false
				p.use("solid", 0.2)
				var hot := Color("ffd040")
				var f := 0.615
				for s: float in [-1.0, 1.0]:
					var eye := Vector3(0.2 * s, 0.62, f - 0.035)
					p.tri(eye + Vector3(-0.1, -0.06, 0), eye + Vector3(0.1, -0.06, 0), eye + Vector3(0.03 * s, 0.12, -0.02), hot)
				p.tri(Vector3(-0.045, 0.44, f + 0.01), Vector3(0.045, 0.44, f + 0.01), Vector3(0, 0.53, f + 0.01), hot)
				for q in 6:      # a jagged grin
					var x0 := -0.3 + q * 0.1
					var bow := 0.09 * (1.0 - pow((x0 + 0.05) / 0.3, 2.0))
					p.quad(Vector3(x0, 0.36 - bow, f - 0.02 - absf(x0) * 0.12), Vector3(x0 + 0.1, 0.36 - bow, f - 0.02 - absf(x0 + 0.1) * 0.12), Vector3(x0 + 0.1, 0.39 - bow * 0.3 + (0.03 if q % 2 else 0.0), f - 0.02 - absf(x0 + 0.1) * 0.12), Vector3(x0, 0.39 - bow * 0.3 + (0.0 if q % 2 else 0.03), f - 0.02 - absf(x0) * 0.12), hot)
				p.use("solid", 1.0)
				_part(n, "pumpkin%d" % k, [Vector3(-0.72, 0.55, 0.0), Vector3(0.72, 0.55, 0.0), Vector3(0.0, 1.45, -0.05)][k], p)
			kit.smooth = false      # on a stone step
			kit.box(Vector3(0, 0.27, 0), Vector3(2.9, 0.54, 1.4), Color("6a6078"))
			kit.box(Vector3(0, 1.0, -0.35), Vector3(1.1, 0.9, 0.6), Color("5c5268"))
			_add(n, kit)
		"vampire":
			# A coffin on its end, the lid on hinges, the count in it.
			var wood := Color("6a3a24")
			kit.smooth = false
			var shape := [Vector2(-0.36, 0.0), Vector2(0.36, 0.0), Vector2(0.58, 1.55), Vector2(0.36, 2.25), Vector2(-0.36, 2.25), Vector2(-0.58, 1.55)]
			for k in 6:
				var a: Vector2 = shape[k]
				var b: Vector2 = shape[(k + 1) % 6]
				kit.quad(Vector3(a.x, a.y, -0.3), Vector3(b.x, b.y, -0.3), Vector3(b.x, b.y, 0.25), Vector3(a.x, a.y, 0.25), wood)
				kit.quad(Vector3(a.x, a.y, 0.25), Vector3(b.x, b.y, 0.25), Vector3(b.x, b.y, -0.3), Vector3(a.x, a.y, -0.3), wood.darkened(0.2))
				kit.tri(Vector3(0, 1.1, -0.3), Vector3(a.x, a.y, -0.3), Vector3(b.x, b.y, -0.3), Color("8a1c2c"))
			_add(n, kit)
			var lid := MeshKit.new()
			for k in 6:
				var a: Vector2 = shape[k] + Vector2(0.58, 0)
				var b: Vector2 = shape[(k + 1) % 6] + Vector2(0.58, 0)
				lid.tri(Vector3(0.58, 1.1, 0.06), Vector3(a.x, a.y, 0.04), Vector3(b.x, b.y, 0.04), wood.lightened(0.08))
				lid.tri(Vector3(0.58, 1.1, -0.02), Vector3(b.x, b.y, 0.0), Vector3(a.x, a.y, 0.0), wood.darkened(0.15))
			lid.box(Vector3(0.58, 1.4, 0.07), Vector3(0.09, 0.8, 0.03), Color("d8b04a"))
			lid.box(Vector3(0.58, 1.55, 0.07), Vector3(0.42, 0.09, 0.03), Color("d8b04a"))
			_part(n, "lid", Vector3(-0.58, 0, 0.27), lid)
			var c := MeshKit.new()
			c.smooth = true
			c.lathe(PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.27, 0.7), Vector2(0.24, 1.2), Vector2(0.2, 1.42), Vector2(0.08, 1.5)]), 22, Color("1c1824"))
			c.sphere(Vector3(0, 1.1, 0.16), Vector3(0.13, 0.3, 0.09), Color("f4f0ff"), 10, 14)
			c.sphere(Vector3(0, 1.36, 0.2), Vector3(0.09, 0.035, 0.03), Color("c8281e"), 6, 10)
			for s: float in [-1.0, 1.0]:      # the cape's collar
				c.sphere(Vector3(0.23 * s, 1.5, -0.02), Vector3(0.09, 0.24, 0.17), Color("a01c30"), 8, 12)
				c.sphere(Vector3(0.3 * s, 0.75, 0.1), Vector3(0.1, 0.55, 0.16), Color("1c1824"), 9, 12)
			c.sphere(Vector3(0, 1.72, 0.03), Vector3(0.18, 0.22, 0.18), Color("cfe2c8"), 12, 18)
			c.sphere(Vector3(0, 1.86, -0.02), Vector3(0.19, 0.12, 0.19), Color("16141c"), 9, 16)
			c.smooth = false
			c.tri(Vector3(-0.07, 1.86, 0.185), Vector3(0.07, 1.86, 0.185), Vector3(0, 1.76, 0.2), Color("16141c"))
			c.smooth = true
			for s: float in [-1.0, 1.0]:
				c.sphere(Vector3(0.072 * s, 1.73, 0.18), Vector3(0.036, 0.04, 0.02), Color("ffffff"), 7, 11)
				c.sphere(Vector3(0.07 * s, 1.725, 0.198), Vector3(0.016, 0.02, 0.008), Color("c8281e"), 5, 8)
				c.sphere(Vector3(0.18 * s, 1.72, 0.0), Vector3(0.03, 0.09, 0.05), Color("cfe2c8"), 6, 9)
			c.sphere(Vector3(0, 1.67, 0.21), Vector3(0.028, 0.04, 0.03), Color("bcd2b4"), 6, 9)
			c.sphere(Vector3(0, 1.585, 0.175), Vector3(0.075, 0.032, 0.022), Color("4a0e18"), 7, 12)
			_part(n, "count", Vector3.ZERO, c)


func info_text() -> String:
	return ""


func end_text() -> String:
	if brave == FRIGHTS.size():
		return "Du hast allen fünf Geistern in die Augen geschaut. Mutig!"
	return "Wieder draußen! Das war ja gar nicht so gruselig. Oder doch?" if brave > 0 else "Schon vorbei? Du kannst die Augen wieder aufmachen."


## Eyelids that close over the picture.
class Lids extends Control:
	var shut := 0.0:
		set(v):
			if v != shut:
				shut = v
				queue_redraw()

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if shut <= 0.0:
			return
		var col := Color("1a0f12")
		var h := size.y
		for s: float in [1.0, -1.0]:
			var pts := PackedVector2Array()
			var edge := -40.0 if s > 0.0 else h + 40.0
			pts.append(Vector2(-20, edge))
			for k in 25:
				var u := k / 24.0
				var bow := (1.0 - pow(u * 2.0 - 1.0, 2.0)) * 0.22 * h * (1.0 - shut)
				var y := (h * 0.52 * shut + 30.0 * shut - bow * 0.9) if s > 0.0 else (h - h * 0.5 * shut - 30.0 * shut + bow * 0.9)
				pts.append(Vector2(u * (size.x + 40.0) - 20.0, y))
			pts.append(Vector2(size.x + 20, edge))
			if s < 0.0:
				pts.reverse()
			draw_colored_polygon(pts, col)
			var line := PackedVector2Array()
			for k in range(1, 26):
				line.append(pts[k])
			draw_polyline(line, Color("5a3a34"), 7.0 * shut, true)
