class_name BalloonDarts
extends AimBooth
## Ballon-Darts with Darts-Dieter: three strings of balloons draw past the wall, the middle one the other way round. Five
## darts, each a moment in the air: throw at where the balloon will be. Two tickets per balloon, five extra for
## five out of five.

const DARTS := 5
const ROWS := 3
const COUNT := 7                  # balloons per string
const GAP := 0.72
const FLIGHT := 0.2
const SPEED := [0.42, -0.55, 0.7]

var balloons: Array[Node3D] = []
var popped := 0
var darts: int:
	get: return tries
var _row_of := {}
var _colour_of := {}
var _shift := 0.0
var _dart: Node3D
var _fly := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _stuck: Array[Node3D] = []
var _pips: Array[int] = []


func _init() -> void:
	title = "Ballon-Darts"
	host_id = "dieter"
	booth = "darts"
	cost = 100


func describe() -> String:
	return "Lass Ballons platzen: zwei Tickets pro Ballon, fünf extra für fünf von fünf. 1 € bei Darts-Dieter im Westpark."


func booth_begin() -> void:
	balloons.clear()
	_row_of.clear()
	_colour_of.clear()
	_stuck.clear()
	popped = 0
	_shift = 0.0
	_pips.assign([0, 0, 0, 0, 0])
	plane = -1.12
	middle = Vector2(0, 1.6)
	trembling = 0.06
	var board := MeshKit.new()
	board.use("boards")
	board.box(Vector3(0, 1.6, -0.2), Vector3(4.6, 2.1, 0.06), Color("f3e4c0"))
	board.use("nosnow")
	board.smooth = true
	for r in ROWS:
		board.rod(Vector3(-2.3, 1.02 + r * 0.6 + 0.3, 0.02), Vector3(2.3, 1.02 + r * 0.6 + 0.3, 0.02), 0.008, 0.008, 5, Color("8a6a4a"))
	add_prop(board.commit(), lp(0, 0, plane))
	for r in ROWS:
		for k in COUNT:
			var col: Color = [Color("f0443a"), Color("ffb020"), Color("3a9af0"), Color("4ac05a"), Color("f07ab8"), Color("9a5ae8"), Color("ffe03a")][(k * 3 + r * 2) % 7]
			var b := Node3D.new()
			scene.add_child(b)
			var mi := MeshInstance3D.new()
			mi.mesh = PropModels.party_balloon(col)
			b.add_child(mi)
			b.set_meta("slot", k)
			balloons.append(b)
			_row_of[b] = r
			_colour_of[b] = col
	_place()
	aim_begin(_dart_mesh(), Transform3D(Basis(), Vector3(-0.01, 0.01, -0.02)), DARTS, 0.075)
	host_say("Ziel – und loslassen!")
	set_pips(_pips)
	show_tickets()


## A dart, its tip towards -Z.
func _dart_mesh() -> Mesh:
	return NatureModels.cached("dart", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		kit.rod(Vector3(0, 0, -0.17), Vector3(0, 0, -0.09), 0.0015, 0.005, 6, Color("d0d4d8"))
		kit.rod(Vector3(0, 0, -0.09), Vector3(0, 0, 0.03), 0.011, 0.01, 10, Color("c9a24a"))
		kit.rod(Vector3(0, 0, 0.03), Vector3(0, 0, 0.13), 0.006, 0.004, 6, Color("2a2a30"))
		kit.smooth = false
		for k in 4:
			kit.push(Transform3D(Basis(Vector3.BACK, k * PI / 2), Vector3.ZERO))
			kit.quad(Vector3(0, 0.0, 0.07), Vector3(0, 0.042, 0.1), Vector3(0, 0.042, 0.16), Vector3(0, 0.0, 0.14), Color("e8442e"))
			kit.quad(Vector3(0, 0.0, 0.14), Vector3(0, 0.042, 0.16), Vector3(0, 0.042, 0.1), Vector3(0, 0.0, 0.07), Color("e8442e"))
			kit.pop()
		return kit.commit())


## Where a balloon hangs `secs` from now (x, y in the booth).
func balloon_xy(b: Node3D, secs := 0.0) -> Vector2:
	var r: int = _row_of[b]
	var wide := COUNT * GAP
	var x := fposmod(int(b.get_meta("slot")) * GAP + (_shift + secs * pace) * float(SPEED[r]) + r * 0.24, wide) - wide * 0.5
	return Vector2(x, 1.04 + r * 0.6 + 0.025 * sin(_t * 2.0 + x * 3.0))


func _place() -> void:
	for b in balloons:
		if not b.visible:
			continue
		var q := balloon_xy(b)
		b.global_transform = Transform3D(basis() * Basis(Vector3.BACK, 0.12 * sin(_t * 2.4 + q.x * 4.0)), lp(q.x, q.y + 0.3, plane))
		# They come out from behind the posts at the sides.
		b.scale = Vector3.ONE * smoothstep(2.35, 2.0, absf(q.x))


func throw_at(to: Vector2, from: Vector3) -> void:
	_from = from
	_to = lp(to.x, to.y, plane - 0.04)
	_fly = 0.0
	_dart = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _dart_mesh()
	_dart.add_child(mi)
	scene.add_child(_dart)
	_dart.global_transform = Transform3D(Basis.looking_at(_to - _from, Vector3.UP), _from)
	scene.add_child(GameFx.Trail.new(_dart, Color(1, 1, 1, 0.5), 0.03, 0.1))
	Sound.play("whoosh", null, -10.0, 1.6)


func booth_tick(delta: float) -> void:
	_shift += delta * pace
	_place()
	if not throwing or _dart == null:
		return
	_fly += delta / FLIGHT
	_dart.global_position = _from.lerp(_to, minf(_fly, 1.0)) + Vector3(0, sin(minf(_fly, 1.0) * PI) * 0.06, 0)
	if _fly >= 1.0:
		_hit()


func _hit() -> void:
	var at := local(_to)
	var best: Node3D = null
	var best_d := 1.0
	for b in balloons:
		if b.visible:
			var d := (Vector2(at.x, at.y) - balloon_xy(b)) / Vector2(0.2, 0.25)      # an ellipse
			if d.length() < best_d:
				best_d = d.length()
				best = b
	var n := DARTS - 1 - tries
	if best:
		best.visible = false
		popped += 1
		var p := best.global_position - Vector3(0, 0.3, 0)
		Sound.play("pop", null, 2.0, rng.randf_range(0.9, 1.15))
		GameFx.burst(world, "rubber", p + fwd() * 0.1, fwd() * 0.4 + Vector3.UP, 1.6, _colour_of[best], 0.8)
		GameFx.ripple(scene, p + fwd() * 0.15, 0.42, Color(1, 1, 1, 0.8), 0.25, fwd(), 0.2)
		win_tickets(2, p + Vector3(0, 0.25, 0.1))
		_pips[n] = GameHud.Pips.HIT
		host_say(["Peng!", "Getroffen!", "Der war fällig!"][rng.randi() % 3], 1.5)
	else:
		Sound.play("thunk", null, -4.0, 1.5)
		_pips[n] = GameHud.Pips.MISS
		host_say(["Daneben!", "Knapp!", "Der Ballon lacht."][rng.randi() % 3], 1.5)
	_dart.global_position = lp(at.x, at.y, plane - 0.05)     # it stays in the board
	_stuck.append(_dart)
	_dart = null
	set_pips(_pips)
	if tries > 0:
		later(0.25, next_throw)
		return
	if popped == DARTS:
		win_tickets(5, lp(0, 2.1, plane), true)
		GameFx.burst(world, "confetti", lp(0, 1.9, -0.4), Vector3.UP, 1.2)
	finish_round("Fünf von fünf – Volltreffer!" if popped == DARTS else "%d Ballon%s geplatzt." % [popped, "" if popped == 1 else "s"], popped >= 3)


func booth_end() -> void:
	super()
	balloons.clear()
	_row_of.clear()
	_colour_of.clear()
	_stuck.clear()
