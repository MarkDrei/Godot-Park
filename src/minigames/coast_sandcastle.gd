class_name CoastSandcastle
extends Minigame
## Sandburg bauen with Opa Fietje (doc/moewenbucht.md): the player stands behind the castle and swings a bucket of wet
## sand to and fro above it; its shadow runs over the sand. Pressed, it comes down where it is and leaves a storey
## there. The next one has to stand on the last: what hangs over too far slides off and takes the top along. The tide
## comes in behind the player; when it licks at the castle, the storeys count.

const DURATION := 45.0
const SWING := 0.62              # metres either side of the castle
const BASE := 0.13               # height of the mound …
const LAYER := 0.155             # … and of a storey
const HIT := 0.16                # metres beside the storey below that still hold
const PERFECT := 0.035
const GRAZE := 0.36              # nearer than this but not held: it takes the top along
const LIFT := 0.27               # how high above the castle the bucket swings
const DOWN := 0.15               # seconds it takes to come down

var castle := Vector3.ZERO
var t := 0.0
var phase := 0.0
var offset := 0.0                # the bucket, metres beside the castle's middle
var storeys := 0
var perfect := 0
var tops: Array[float] = []      # where each storey stands (0: the mound)
var state := "swing"             # swing, down, up, done
var bucket: Node3D
var tide: MeshInstance3D
var pace := 1.0                  # < 1 slows the bucket (tests)
var _k := 0.0
var _layers: Array[Node3D] = []
var _shadow: MeshInstance3D
var _ripple := 0.0
var _flood := 0.0                # the last wave runs on round the castle
var _height := 0.0               # of the castle, as the camera sees it
var _host_home := Vector3.INF
var _tired := 0
var _ladder: MeshInstance3D
var _up := 0.0                   # how high the player stands on it


func _init() -> void:
	title = "Sandburg bauen"
	host_id = "fietje"
	cost = 0


func describe() -> String:
	return "Mit Opa Fietje eine Sandburg bauen: Eimer genau über der Burg stülpen, Stockwerk um Stockwerk, bevor die Flut kommt."


func goal_done() -> bool:
	return GameState.stat("sandcastle_best") >= 8


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Eine Sandburg bauen"


func begin() -> void:
	var c := CoastLayout.place("sandcastles") + Vector2(1.5, 7.0)
	castle = Vector3(c.x, world.map.height_at(c.x, c.y), c.y)
	storeys = 0
	perfect = 0
	t = 0.0
	phase = -0.9
	_height = 0.0
	_ripple = 0.0
	_ladder = null
	_up = 0.0
	_tired = 0
	_flood = 0.0
	_layers.clear()
	tops.assign([0.0])
	keep_clear(castle, 5.0)
	actor.custom_motion = true
	actor.anim = "idle"
	var h := host()
	_host_home = h.global_position if h else Vector3.INF
	if h:
		h.teleport(castle + Vector3(-1.35, 0, 0.3))
		h.face(castle, true)
	_mound()
	bucket = Node3D.new()
	scene.add_child(bucket)
	var mi := MeshInstance3D.new()
	mi.mesh = _bucket_mesh()
	bucket.add_child(mi)
	_shadow = GameFx.shadow(scene, 0.25)
	tide = MeshInstance3D.new()
	var tk := MeshKit.new()
	tk.use("sea")
	for x in 12:
		for z in 8:
			var a := Vector3(-24 + x * 4, 0, -3 + z * 4)
			tk.quad(a + Vector3(0, 0, 4), a + Vector3(4, 0, 4), a + Vector3(4, 0, 0), a, Color.WHITE)
	tide.mesh = tk.commit()
	tide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(tide)
	hud.aside = true
	state = "swing"
	_pose(0.0)
	_camera(-1.0)
	host_say("Nasser Sand hält! Genau drauf stülpen, mien Jung.", 3.0)
	hint("Der Eimer kommt herunter, wo er gerade ist")
	main_button("Stülpen!")
	_update_score()


func _update_score() -> void:
	set_score("1 Stockwerk" if storeys == 1 else "%d Stockwerke" % storeys)


## The half width of storey `i` (0: the mound).
static func radius(i: int) -> float:
	return 0.44 if i == 0 else maxf(0.27 - (i - 1) * 0.011, 0.17)


## Its top's height above the beach.
static func height_of(i: int) -> float:
	return BASE + i * LAYER


func top_y() -> float:
	return castle.y + height_of(storeys)


## Where the bucket is at swing phase `ph`.
func offset_at(ph: float) -> float:
	return SWING * sin(ph)


func speed() -> float:
	return (1.45 + storeys * 0.13) * pace


## How far beside the storey below the bucket is now.
func beside() -> float:
	return offset - tops[-1]


func _process(delta: float) -> void:
	if not active:
		return
	if state != "done":
		t += delta
		show_time(DURATION - t, DURATION)
	var in_k := clampf(t / DURATION, 0.0, 1.0)
	_flood = move_toward(_flood, 1.0 if state == "done" else 0.0, delta * 0.4)
	var sea := lerpf(ParkLayout.WATER_Y + 0.02, castle.y + 0.02, in_k) + 0.05 * _flood + 0.01 * sin(Time.get_ticks_msec() * 0.0013)
	tide.global_position = Vector3(castle.x, sea, castle.z + 1.5)
	match state:
		"swing":
			phase += speed() * delta
			offset = offset_at(phase)
			if t >= DURATION:
				_finish()
		"down":
			_k = minf(_k + delta / DOWN, 1.0)
			if _k >= 1.0:
				_land()
		"up":
			_k = maxf(_k - delta / 0.22, 0.0)
			if _k <= 0.0:
				state = "swing"
	_pose(delta)
	_camera(delta)
	if state == "done":
		_ripple -= delta
		if _ripple <= 0.0:
			_ripple = 0.8
			GameFx.ripple(scene, castle + Vector3(0, 0.03, 0.1), 0.9, Color(1, 1, 1, 0.6), 1.4)
			GameFx.burst(scene, "water", castle + Vector3(rng.randf_range(-0.3, 0.3), 0.05, 0.42), Vector3(0, 1, -0.4), 0.6, Color(0, 0, 0, 0), 0.5)


func act() -> void:
	drop()


## "Stülpen!": the bucket comes down where it is.
func drop() -> void:
	if state != "swing" or not active:
		return
	state = "down"
	_k = 0.0
	Sound.play("whoosh", null, -16.0, 1.3)


func _land() -> void:
	state = "up"
	var d := absf(beside())
	var at := Vector3(castle.x + offset, top_y(), castle.z)
	if d <= HIT:
		var exact := d <= PERFECT
		tops.append(tops[-1] if exact else offset)
		storeys += 1
		_put_layer(storeys, exact)
		Sound.play("sand", at, 2.0, 0.9)
		Sound.play("thunk", at, -10.0, 1.2)
		GameFx.burst(scene, "sand", at + Vector3(0, 0.02, -0.2), Vector3(0, 0.5, -1), 0.7, Color(0, 0, 0, 0), 0.6)
		if exact:
			perfect += 1
			Sound.play("chime", null, -10.0, 1.0 + minf(perfect, 8) * 0.06)
			GameFx.burst(scene, "star", at + Vector3(0, 0.2, -0.2), Vector3.UP, 0.8, Color(0, 0, 0, 0), 0.6)
		pop("Perfekt!" if exact else str(storeys), at + Vector3(0, 0.36, 0), UiTheme.GOLD if exact else UiTheme.CREAM, 50 if exact else 46)
		learned()
		_tired = 0
		if storeys % 3 == 1:
			host_say(["Schön, schön!", "Noch einen Turm!", "So wird das was!"][(storeys / 3) % 3], 1.6)
		var h := host()
		if h and exact:
			h.play_anim("clap", 1.2)
	else:
		# It slides down the side; near the edge it takes the top along.
		var side := signf(beside())
		_heap(castle + Vector3(offset + side * 0.08 if d > GRAZE else tops[-1] + side * (radius(storeys) + 0.24), 0, -0.02))
		GameFx.burst(scene, "sand", at, Vector3(side, 0.3, -0.4), 1.4)
		Sound.play("dig", at, 0.0, 0.8)
		if d <= GRAZE and storeys > 0:
			var top: Node3D = _layers.pop_back()
			tops.pop_back()
			storeys -= 1
			_topple(top, side)
			kick(0.06)
			Sound.play("aww", null, -14.0, 1.1)
		_tired += 1
		if _tired >= 2:
			remind()
	_update_score()


## The camera stands on the beach side, close; it goes up and back with the castle.
func _camera(delta: float) -> void:
	var h := storeys * LAYER
	_height = h if delta < 0.0 else lerpf(_height, h, 1.0 - exp(-delta * 2.5))
	var eye := castle + Vector3(0.35, 1.12 + _height * 0.62, -2.45 - _height * 0.5)
	var at := castle + Vector3(0.0, 0.6 + _height * 0.66, 0.1)
	if state == "done":
		eye = castle + Vector3(1.5, 0.85 + _height * 0.35, -2.9 - _height * 0.9)
		at = castle + Vector3(-0.15, 0.42 + _height * 0.55, 0.0)
	if delta < 0.0:
		look(eye, at)
		zoom(50.0)
	else:
		glide(eye, at, delta, 3.0)


## Bucket, hands and shadow.
func _pose(_delta: float) -> void:
	var down := _k * _k if state == "down" else smoothstep(0.0, 1.0, _k)
	if state == "swing" or state == "done":
		down = 0.0
	var y := lerpf(top_y() + LIFT, top_y() + (LAYER if state == "up" else 0.02), down)
	if state == "up":      # the storey is already there
		y = lerpf(top_y() + LIFT, castle.y + height_of(storeys) + 0.02, down)
	var r := radius(storeys + 1)
	var sway := cos(phase) * speed() * SWING if state == "swing" else 0.0
	bucket.global_transform = Transform3D(Basis(Vector3.BACK, -sway * 0.16) * Basis.from_scale(Vector3.ONE * r / 0.2), Vector3(castle.x + offset, y, castle.z))
	bucket.visible = state != "done"
	var g := world.map.height_at(castle.x + offset, castle.z)
	var under := g
	for i in tops.size():
		if absf(offset - tops[i]) < radius(i) * 0.97:
			under = maxf(under, castle.y + height_of(i))
	_shadow.global_position = Vector3(castle.x + offset, under + 0.012, castle.z)
	_shadow.scale = Vector3.ONE * r * 1.08 * (0.85 + 0.15 * (1.0 - down))
	_shadow.visible = state != "done"
	# The player behind it goes along, both hands on the bucket.
	# (for a high tower on a ladder).
	var up := maxf(0.0, bucket.position.y - castle.y - actor.rig.height * 1.02)
	if up > 0.0 and _ladder == null:
		_ladder = put(_ladder_mesh(), Transform3D(Basis(), castle + Vector3(0, 0, 0.84)))
		GameFx.burst(scene, "sand", castle + Vector3(0, 0.05, 0.7), Vector3.UP, 0.8)
		Sound.play("thunk", castle, -4.0, 0.8)
	var p := castle + Vector3(offset * (0.62 if up <= 0.0 else 0.2), 0, 0.56 if up <= 0.0 else 0.62)
	_up = lerpf(_up, up, 1.0 - exp(-_delta * 6.0))
	actor.global_position = Vector3(p.x, world.map.walk_height(p.x, p.z) + _up, p.z)
	actor.face(actor.global_position + Vector3(0, 0, -1), true)
	if state == "done":
		actor.puppet = {}
		return
	# As deep down as the bucket wants it.
	var b := bucket.global_transform
	var low := clampf((actor.rig.height * 0.8 - (bucket.position.y - actor.global_position.y) - 0.42) / 0.55, 0.0, 1.0)
	actor.puppet = {"crouch": 0.2 * low, "bend": 0.95 * low, "head": 0.1 + 0.25 * low,
		"l": b * Vector3(-0.2, 0.14, 0.06), "r": b * Vector3(0.2, 0.14, 0.06), "elbow_l": Vector3(0.9, -0.5, -0.1), "elbow_r": Vector3(0.9, -0.5, -0.1)}


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	if _main:
		_main.visible = false
	hint("")
	Sound.play("splash", castle, -4.0, 0.8)
	if storeys > 0:
		_flag(Vector3(castle.x + tops[-1], top_y(), castle.z))
	GameState.set_stat_max("sandcastle_best", storeys)
	var won := storeys >= 6
	if won:
		crowd(true, castle)
		GameFx.burst(scene, "confetti", castle + Vector3(0, height_of(storeys) + 0.5, 0))
		actor.play_anim("cheer", 2.0)
		var h := host()
		if h:
			h.play_anim("clap", 2.4)
	end_after(2.8, {"won": won, "money": 0, "joy": 12.0 + storeys * 1.5,
		"text": "%s, dann kam die Flut.\n\nOpa Fietje: „%s“" % ["1 Stockwerk" if storeys == 1 else "%d Stockwerke" % storeys, "Donnerwetter! So hoch hab ich das seit achtundsiebzig nicht gesehen!" if storeys >= 8
			else ("Eine stattliche Burg!" if won else "Nächstes Mal wird sie höher.")]})


func cleanup() -> void:
	_layers.clear()
	bucket = null
	var h := host()
	if h and _host_home != Vector3.INF:
		h.teleport(_host_home)
	go_home()


# --- Sand -------------------------------------------------------------------------------------

## A drum of wet sand from `y0` on, grainy, narrower at the top.
static func _drum(kit: MeshKit, y0: float, h: float, r0: float, r1: float, col: Color, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var n := 30
	var rows := 5
	var tone := []
	for i in (n + 1) * (rows + 1):
		tone.append(r.randf_range(-0.06, 0.05))
	var at := func(i: int, k: int) -> Vector3:
		var a := TAU * (i % n) / n
		var u := float(k) / rows
		var rr := lerpf(r0, r1, u) + 0.006 * sin(i * 2.7 + k * 1.9 + seed)
		return Vector3(cos(a) * rr, y0 + h * u, sin(a) * rr)
	var c := func(i: int, k: int) -> Color:
		var v: float = tone[(i % n) * (rows + 1) + k]
		return col.lightened(v) if v > 0.0 else col.darkened(-v)
	for i in n:
		for k in rows:
			kit.quad_c(at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k), c.call(i, k), c.call(i, k + 1), c.call(i + 1, k + 1), c.call(i + 1, k))
		kit.tri_c(Vector3(0, y0 + h, 0), at.call(i + 1, rows), at.call(i, rows), col.lightened(0.05), c.call(i + 1, rows), c.call(i, rows))


## The mound with a moat, four little towers and shells.
func _mound() -> void:
	var kit := MeshKit.new()
	kit.use("nosnow")
	var wet := Color("c7a566")
	_drum(kit, -0.05, BASE + 0.05, 0.5, 0.44, wet, 1)
	kit.smooth = true
	for k in 44:      # the thrown-up wall round the moat
		var a := TAU * k / 44
		kit.sphere(Vector3(cos(a) * 0.86, -0.012, sin(a) * 0.86), Vector3(0.12, 0.05 + 0.012 * (k * 7 % 3), 0.12), Color("d6ba7a").darkened(0.03 * (k * 5 % 3)), 6, 10)
	kit.smooth = false
	for k in 4:
		var a := TAU * (k + 0.5) / 4
		kit.push(Transform3D(Basis(), Vector3(cos(a) * 0.62, 0, sin(a) * 0.62)))
		_drum(kit, -0.02, 0.2, 0.105, 0.085, wet.lightened(0.04), k + 2)
		for q in 5:
			var b := TAU * q / 5
			kit.box(Vector3(cos(b) * 0.066, 0.2, sin(b) * 0.066), Vector3(0.032, 0.036, 0.032), wet.lightened(0.05))
		kit.pop()
	kit.smooth = true
	for k in 9:      # shells pressed into it
		var a := TAU * k / 9 + 0.3
		kit.sphere(Vector3(cos(a) * 0.47, 0.055, sin(a) * 0.47), Vector3(0.024, 0.02, 0.014), [Color("ffffff"), Color("ffd0c0"), Color("f0e0b0")][k % 3], 5, 8)
	put(kit.commit(), Transform3D(Basis(), castle))


func _put_layer(i: int, exact: bool) -> void:
	var n := Node3D.new()
	scene.add_child(n)
	n.global_position = Vector3(castle.x + tops[i], castle.y + height_of(i - 1), castle.z)
	var kit := MeshKit.new()
	kit.use("nosnow")
	var r := radius(i)
	var col := Color("c7a566").lightened(0.03 * (i % 2))
	_drum(kit, 0.0, LAYER, r, r * 0.9, col, i * 13)
	for k in 8:      # battlements round the edge, outside the next storey
		var a := TAU * (k + 0.5) / 8
		kit.push(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r * 0.86, LAYER + 0.016, sin(a) * r * 0.86)))
		kit.box(Vector3.ZERO, Vector3(0.034, 0.036, r * 0.36), col.lightened(0.04))
		kit.pop()
	# Windows and a door towards the camera.
	for k in 3:
		var a := -PI / 2 + (k - 1) * 0.7
		kit.push(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r * 0.95, LAYER * 0.5, sin(a) * r * 0.95)))
		kit.box(Vector3.ZERO, Vector3(0.02, 0.055, 0.03), Color("7a5c34"))
		kit.pop()
	if exact:      # a wreath of shells for one right in the middle
		kit.smooth = true
		for k in 14:
			var a := TAU * k / 14
			kit.sphere(Vector3(cos(a) * r * 0.985, LAYER * 0.16, sin(a) * r * 0.985), Vector3(0.02, 0.02, 0.02), [Color("ffffff"), Color("ffb8a8"), Color("ffe9b0")][k % 3], 5, 8)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	n.add_child(mi)
	_layers.append(n)


func _heap(at: Vector3) -> void:
	var kit := MeshKit.new()
	kit.use("nosnow")
	kit.smooth = true
	for k in 6:
		kit.sphere(Vector3(rng.randf_range(-0.12, 0.12), 0.02, rng.randf_range(-0.1, 0.1)), Vector3(rng.randf_range(0.07, 0.13), rng.randf_range(0.035, 0.075), rng.randf_range(0.07, 0.12)), Color("cdac6c").darkened(rng.randf() * 0.08), 6, 10)
	put(kit.commit(), Transform3D(Basis(), Vector3(at.x, world.map.height_at(at.x, at.z), at.z)))


## The top storey tips over and breaks up on the beach.
func _topple(n: Node3D, side: float) -> void:
	var from := n.global_position
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		n.global_transform = Transform3D(Basis(Vector3.BACK, -side * k * 1.9), Vector3(from.x + side * k * 0.55, lerpf(from.y, castle.y - 0.02, k * k), from.z)), 0.0, 1.0, 0.42)
	tw.tween_callback(func() -> void:
		if active and is_instance_valid(n):
			GameFx.burst(scene, "sand", n.global_position + Vector3(0, 0.1, 0), Vector3.UP, 1.6)
			_heap(n.global_position)
		n.queue_free())


func _flag(at: Vector3) -> void:
	var kit := MeshKit.new()
	kit.use("nosnow")
	kit.smooth = true
	kit.rod(Vector3(0, -0.05, 0), Vector3(0, 0.34, 0), 0.007, 0.006, 7, Color("8a5a34"))
	kit.use("canvas")
	var a := Vector3(0.006, 0.33, 0)
	var b := Vector3(0.2, 0.26, 0)
	var c := Vector3(0.006, 0.19, 0)
	var col := Color("e8442e")
	kit.tri_c(a, b, c, Color(col, 1.0), Color(col, 0.3), Color(col, 1.0))
	kit.tri_c(a, c, b, Color(col, 1.0), Color(col, 1.0), Color(col, 0.3))
	put(kit.commit(), Transform3D(Basis(), at))


## A wooden stepladder, its steps towards the castle.
static func _ladder_mesh() -> Mesh:
	return NatureModels.cached("beach_ladder", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		var wood := Color("d9a55c")
		for x: float in [-0.34, 0.34]:
			kit.beam(Vector3(x, -0.05, -0.12), Vector3(x * 0.8, 3.0, 0.34), Vector2(0.05, 0.08), wood)
			kit.beam(Vector3(x, -0.05, 0.95), Vector3(x * 0.8, 3.0, 0.4), Vector2(0.045, 0.06), wood.darkened(0.15))
		for k in 10:
			var u := (k + 0.8) / 10.6
			kit.box(Vector3(0, lerpf(-0.05, 3.0, u), lerpf(-0.12, 0.34, u)), Vector3(0.68 - 0.14 * u, 0.035, 0.14), wood.lightened(0.1))
		for k in 3:
			var u := (k + 1.0) / 4.0
			kit.beam(Vector3(-0.34 + 0.07 * u, lerpf(-0.05, 3.0, u), lerpf(0.95, 0.4, u)), Vector3(0.34 - 0.07 * u, lerpf(-0.05, 3.0, u), lerpf(0.95, 0.4, u)), Vector2(0.03, 0.05), wood.darkened(0.15))
		return kit.commit())


## A red bucket upside down, its rim on the ground, with a handle.
static func _bucket_mesh() -> Mesh:
	return NatureModels.cached("game_bucket", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		kit.smooth = true
		var red := Color("e03a2e")
		kit.lathe(PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.212, 0.0), Vector2(0.212, 0.02), Vector2(0.198, 0.026), Vector2(0.158, 0.2), Vector2(0.15, 0.206), Vector2(0.0, 0.208)]), 30, red)
		for k in 4:      # a raised ring and a star on its side
			kit.torus(Vector3(0, 0.05 + k * 0.045, 0), 0.193 - k * 0.0098, 0.004, 28, 5, red.lightened(0.12))
		kit.tube(PackedVector3Array(range(13).map(func(i: int) -> Vector3:
			var a := PI * i / 12.0
			return Vector3(cos(a) * 0.205, 0.03 - sin(a) * 0.03, sin(a) * 0.19)), ), 0.008, 7, Color("f4f1ea"))
		return kit.commit())
