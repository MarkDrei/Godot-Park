class_name CanThrow
extends AimBooth
## Dosenwerfen with Dosen-Doris: three balls at a pyramid of six tin cans, which really topple, roll and clatter down
## (rigid bodies). A ball well placed at the foot of the pyramid brings all of them down at once (Dosenkönig).

const CAN_R := 0.135
const CAN_H := 0.33
const TABLE := 1.12               # the table's height
const BALL_R := 0.095
const FLIGHT := 0.22
const WATCH := 1.7                # seconds the cans may tumble before they are counted

var cans: Array[RigidBody3D] = []
var balls: int:
	get: return tries
var knocked := 0
var _ball: RigidBody3D
var _seen := 0.0
var _down: Array[bool] = []
var _clink := 0.0
var _pips: Array[int] = []


func _init() -> void:
	title = "Dosenwerfen"
	host_id = "doris"
	booth = "cans"
	cost = 100


func describe() -> String:
	return "Drei Bälle, sechs Dosen. Jede Dose bringt ein Ticket, die ganze Pyramide auf einmal fünf extra. 1 € bei Dosen-Doris im Westpark."


func goal_done() -> bool:
	return GameState.stat("cans_best") >= 6


func camera() -> Array:
	return [lp(0, 1.86, 2.3), lp(0, 1.52, -0.5), 44.0]


func booth_begin() -> void:
	cans.clear()
	_down.clear()
	_ball = null
	knocked = 0
	_pips.assign([0, 0, 0])
	plane = -0.4
	middle = Vector2(0, TABLE + CAN_H * 1.1)
	var kit := MeshKit.new()
	kit.use("boards")
	# A narrow stand: what is pushed a hand's breadth falls off it.
	kit.box(Vector3(0, TABLE * 0.5 - 0.03, 0), Vector3(0.74, TABLE - 0.06, 0.3), Color("a06a3c"))
	kit.box(Vector3(0, TABLE - 0.035, 0), Vector3(0.9, 0.06, 0.37), Color("8a5630"))
	kit.use("canvas")
	kit.box(Vector3(0, TABLE - 0.004, 0), Vector3(0.91, 0.014, 0.38), Color("f3e6c4"))
	add_prop(kit.commit(), lp(0, 0, plane))
	_wall(Vector3(0.9, 0.1, 0.37), lp(0, TABLE - 0.046, plane))        # the stand
	_wall(Vector3(0.74, TABLE - 0.1, 0.3), lp(0, TABLE * 0.5 - 0.05, plane))
	_wall(Vector3(5.0, 0.2, 5.0), lp(0, 0.0, 0.0))                     # the floor
	_wall(Vector3(5.0, 3.0, 0.2), lp(0, 1.5, -1.5))                    # the back wall
	_wall(Vector3(0.2, 3.0, 3.0), lp(-2.3, 1.5, 0))
	_wall(Vector3(0.2, 3.0, 3.0), lp(2.3, 1.5, 0))
	for i in 6:
		var b := RigidBody3D.new()
		b.mass = 0.16
		b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		b.freeze = true
		b.contact_monitor = true
		b.max_contacts_reported = 3
		var pm := PhysicsMaterial.new()
		pm.friction = 0.25
		pm.bounce = 0.22
		b.physics_material_override = pm
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = CAN_R
		cyl.height = CAN_H
		cs.shape = cyl
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = _can_mesh(i)
		b.add_child(mi)
		scene.add_child(b)
		var q := can_xy(i)
		b.global_transform = Transform3D(basis() * Basis(Vector3.UP, i * 1.1), lp(q.x, q.y, plane))
		b.body_entered.connect(func(_other: Node) -> void: _rattle(b))
		cans.append(b)
		_down.append(false)
	aim_begin(PropModels.ball(Color("f6f1e2"), BALL_R), Transform3D(Basis(), Vector3(-0.012, 0.075, -0.02)), 3, 0.105)
	host_say("Ziel auf die untere Mitte!")
	set_pips(_pips)
	show_tickets()


func _wall(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	scene.add_child(b)
	b.global_transform = Transform3D(basis(), at)


## A tin can (origin: its middle): ribbed steel, a paper label with a star.
func _can_mesh(i: int) -> Mesh:
	var kit := MeshKit.new()
	kit.smooth = true
	var h := CAN_H * 0.5
	kit.use("lacquer", 0.2)
	var steel := Color("d4d9de")
	kit.lathe(PackedVector2Array([Vector2(0.0, -h), Vector2(CAN_R - 0.006, -h), Vector2(CAN_R, -h + 0.008), Vector2(CAN_R, -h + 0.022), Vector2(CAN_R - 0.007, -h + 0.03),
		Vector2(CAN_R - 0.007, h - 0.03), Vector2(CAN_R, h - 0.022), Vector2(CAN_R, h - 0.008), Vector2(CAN_R - 0.006, h), Vector2(CAN_R - 0.02, h - 0.008), Vector2(0.0, h - 0.008)]), 28, steel)
	kit.use("nosnow")
	var col: Color = [Color("e8442e"), Color("2e86de"), Color("f2b530")][i % 3]
	kit.cylinder(Vector3(0, -h + 0.04, 0), CAN_H - 0.08, CAN_R - 0.003, CAN_R - 0.003, 28, col, false)
	for y: float in [-h + 0.05, h - 0.06]:
		kit.cylinder(Vector3(0, y, 0), 0.012, CAN_R - 0.001, CAN_R - 0.001, 28, Color("fff6dc"), false)
	for k in 4:
		var a := TAU * k / 4
		var n := Vector3(sin(a), 0, cos(a))
		var u := Vector3(cos(a), 0, -sin(a))
		for p in 5:
			var b0 := TAU * p / 5
			var tip := n * (CAN_R + 0.002) + (u * sin(b0) + Vector3.UP * cos(b0)) * 0.062
			var l := n * (CAN_R + 0.003) + (u * sin(b0 - 0.63) + Vector3.UP * cos(b0 - 0.63)) * 0.026
			var r := n * (CAN_R + 0.003) + (u * sin(b0 + 0.63) + Vector3.UP * cos(b0 + 0.63)) * 0.026
			kit.tri(n * (CAN_R + 0.004), r, tip, Color("fff6dc"))
			kit.tri(n * (CAN_R + 0.004), tip, l, Color("fff6dc"))
	return kit.commit()


## Where can i stands (x, y of its middle in the booth): three, two, one.
func can_xy(i: int) -> Vector2:
	var row := 0 if i < 3 else (1 if i < 5 else 2)
	var k: int = i - [0, 3, 5][row]
	return Vector2((k - (2 - row) * 0.5) * CAN_R * 2.13, TABLE + 0.004 + CAN_H * (0.5 + row))


func throw_at(to: Vector2, from: Vector3) -> void:
	for c in cans:
		c.freeze = false
	_ball = RigidBody3D.new()
	_ball.mass = 1.1      # (continuous_cd would swallow its momentum)
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = BALL_R
	cs.shape = s
	_ball.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.ball(Color("f6f1e2"), BALL_R)
	_ball.add_child(mi)
	scene.add_child(_ball)
	_ball.global_position = from
	var goal := lp(to.x, to.y, plane)
	_ball.linear_velocity = (goal - from) / FLIGHT + Vector3(0, 0.5 * 9.8 * FLIGHT, 0)
	scene.add_child(GameFx.Trail.new(_ball, Color(1, 1, 1, 0.45), 0.1, 0.12))
	Sound.play("whoosh", null, -6.0, 1.2)
	_seen = 0.0


## Tin on tin, on wood.
func _rattle(c: RigidBody3D) -> void:
	if _clink > 0.0 or not active or c.linear_velocity.length() < 0.7:
		return
	_clink = 0.045
	Sound.play("tin_one", c.global_position, clampf(-16.0 + c.linear_velocity.length() * 4.0, -16.0, 0.0), rng.randf_range(0.85, 1.25))


func booth_tick(delta: float) -> void:
	_clink -= delta
	if not throwing:
		return
	_seen += delta
	if _seen > FLIGHT * 0.8 and _seen - delta <= FLIGHT * 0.8 and is_instance_valid(_ball) and cans.any(func(c: RigidBody3D) -> bool: return c.global_position.distance_to(_ball.global_position) < 0.5 and not _down[cans.find(c)]):
		later(FLIGHT * 0.25, func() -> void:
			Sound.play("tin", lp(0, 1.4, plane), 3.0)
			kick(0.08))
	if _seen > WATCH:
		_count()


## A can is down if it lies or has fallen from the table.
func fallen(c: RigidBody3D) -> bool:
	return c.global_basis.y.dot(Vector3.UP) < 0.75 or local(c.global_position).y < TABLE + CAN_H * 0.35


func _count() -> void:
	throwing = false      # counted once
	var before := knocked
	for i in cans.size():
		if not _down[i] and fallen(cans[i]):
			_down[i] = true
	knocked = _down.count(true)
	for i in cans.size():       # what still stands stands firm
		if not _down[i]:
			cans[i].linear_velocity = Vector3.ZERO
			cans[i].angular_velocity = Vector3.ZERO
			cans[i].freeze = true
	if is_instance_valid(_ball):
		_ball.queue_free()
	var fell := knocked - before
	var king := knocked == 6 and tries == 2
	_pips[2 - tries] = GameHud.Pips.PERFECT if king else (GameHud.Pips.HIT if fell > 0 else GameHud.Pips.MISS)
	set_pips(_pips)
	var at := lp(0, TABLE + CAN_H * 2.2, plane)
	if king:
		win_tickets(11, at, true)
		GameState.set_stat("can_king", 1)
		GameFx.burst(world, "confetti", at + fwd() * 0.4, Vector3.UP, 1.2)
		Sound.play("success", null, -2.0)
		host_say("Alle auf einmal! Du bist der Dosenkönig!")
		crowd(true, lp(0, 0, 4), 12.0)
	elif fell > 0:
		win_tickets(fell, at)
		host_say(["Treffer!", "Gut geworfen!", "Weiter so!"][rng.randi() % 3], 2.0)
	else:
		host_say(["Daneben! Nochmal!", "Knapp vorbei.", "Die Dosen lachen dich aus."][rng.randi() % 3], 2.0)
	if knocked == 6 or tries == 0:
		tries = 0      # nothing left to throw at
		GameState.set_stat_max("cans_best", knocked)
		finish_round("Alle sechs Dosen auf einmal – Dosenkönig!" if king else ("Alle sechs Dosen sind gefallen!" if knocked == 6 else "%d von 6 Dosen gefallen." % knocked), knocked >= 4)
	else:
		next_throw()


func booth_end() -> void:
	super()
	cans.clear()
