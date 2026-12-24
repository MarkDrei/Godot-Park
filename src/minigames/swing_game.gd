class_name SwingGame
extends Minigame
## Schaukel-Duell with Finja at the playground (doc/playground.md): before each swing hangs a cloud of cotton wool;
## whoever first nudges theirs with their feet wins. Swinging as on a real swing: held, the legs go out and the body
## leans back, let go, they fold under. Legs out on the way forward and in on the way back gives height, the other
## way round it brakes.

const ROPE := 1.9                  # from the bar to the seat (Playground)
const G := 9.81 / 2.05
const PUMP := 0.36                 # what the legs add while going the right way
const DRAG := 0.075
const GOAL := 1.12                 # radians: this far up the feet reach the cloud
const HER_TIME := Vector2(21.0, 26.0)     # seconds until Finja is there
const LONGEST := 45.0
const SWING_SET := 0               # the first swing set: the player on one swing, Finja on the other

var seat: Seat
var pivot: Node3D
var host_seat: Seat
var host_pivot: Node3D
var angle := 0.0                   # of the player's swing (radians, forward is positive)
var speed := 0.0
var legs := 0.0                    # 0 folded … 1 stretched out
var best := 0.0                    # the highest turning point, as a part of GOAL
var host_angle := 0.0
var host_speed := 0.0
var host_best := 0.0
var time := 0.0
var state := "play"
var clouds: Array[Node3D] = []     # the player's, Finja's
var _her_pump := 0.4
var _knock := [0.0, 0.0]
var _side := 1.0                   # on which side of the set the player sits
var _bad := 0.0


func _init() -> void:
	title = "Schaukel-Duell mit Finja"
	host_id = "finja"


func describe() -> String:
	return "Auf dem Spielplatz im Stadtpark: Hol Schwung mit den Beinen und stups die Wolke an, bevor Finja ihre erreicht."


func goal_done() -> bool:
	return GameState.stat("swing_wins") > 0


func can_start(a: Actor) -> bool:
	return super(a) and world.playground != null and _free_swing(a) != null


func _free_swing(a: Actor) -> Seat:
	for r: Dictionary in world.playground.riders:
		var s: Seat = r["seat"]
		if s.kind == "swing" and s.owner_id == "swings_%d" % SWING_SET and (s.is_free_for(a) or s.occupant == a):
			return s
	return null


func _pivot_of(s: Seat) -> Node3D:
	for r: Dictionary in world.playground.riders:
		if r["seat"] == s:
			return r["node"]
	return null


func begin() -> void:
	var pg := world.playground
	seat = _free_swing(actor)
	pivot = _pivot_of(seat)
	actor.sit_on(seat)
	host_seat = null
	host_pivot = null
	var h := host()
	if h:
		if h.seat:
			h.stand_up()
		pg.stop(h)
		for r: Dictionary in pg.riders:
			var s: Seat = r["seat"]
			if s != seat and s.owner_id == seat.owner_id and s.is_free_for(h):
				host_seat = s
				host_pivot = r["node"]
		if host_seat:
			h.sit_on(host_seat)
		host_say("Wer zuerst die Wolken anstupst!", 3.0)
	angle = -0.3
	speed = 0.0
	legs = 0.0
	best = 0.0
	host_angle = -0.22
	host_speed = 0.0
	host_best = 0.0
	time = 0.0
	state = "play"
	_bad = 0.0
	_knock = [0.0, 0.0]
	_her_pump = _pump_for(rng.randf_range(HER_TIME.x, HER_TIME.y))
	var set_pos: Vector2 = Playground.SWINGS[SWING_SET]
	var base := pg.ground(set_pos)
	_side = signf(pivot.global_position.x - base.x)
	_clouds(base)
	keep_clear(base, 5.5)
	look(base + Vector3(_side * 5.3, 2.05, 3.3), base + Vector3(_side * 0.2, 1.5, 1.05))
	zoom(50.0)
	hint("Schwung: vorwärts halten, rückwärts loslassen")
	main_button("Beine raus")
	_drive()


## How hard Finja has to work to be at her cloud after `secs`.
static func _pump_for(secs: float) -> float:
	var lo := 0.1
	var hi := PUMP
	for i in 9:
		var mid := (lo + hi) * 0.5
		var a := -0.22
		var v := 0.0
		var t := 0.0
		while t < 60.0 and a < GOAL:
			var r := _step(a, v, 1.0 if v > 0.0 else 0.0, mid, 0.03)
			a = r[0]
			v = r[1]
			t += 0.03
		if t > secs:
			lo = mid
		else:
			hi = mid
	return hi


## Where the feet are on a swing at angle a with stretched legs.
func _feet(p: Vector3, a: float) -> Vector3:
	return p + Vector3(0, -cos(a), sin(a)) * (ROPE - 0.02) + Vector3(0, sin(a), cos(a)) * 0.82


## Two poles with an arm each; the clouds hang where the feet get to.
func _clouds(base: Vector3) -> void:
	clouds.clear()
	for p: Node3D in [pivot, host_pivot]:
		if p == null:
			continue
		var at := _feet(p.global_position, GOAL) + Vector3(0, 0.02, 0.34)
		var kit := MeshKit.new()
		kit.smooth = true
		var foot := Vector3(at.x, world.map.height_at(at.x, at.z + 1.35), at.z + 1.35)
		var top := at.y + 1.15
		for k in 9:      # a pole striped like a stick of rock
			var y0 := foot.y + (top - foot.y) * k / 9.0
			kit.rod(Vector3(foot.x, y0, foot.z), Vector3(foot.x, y0 + (top - foot.y) / 9.0, foot.z), 0.05, 0.05, 10, Color("ffffff") if k % 2 else Color("f07ab0"), false)
		kit.sphere(Vector3(foot.x, top, foot.z), Vector3(0.08, 0.08, 0.08), Color("f2c230"), 6, 10)
		kit.rod(Vector3(foot.x, top - 0.03, foot.z), Vector3(at.x, top - 0.03, at.z - 0.08), 0.032, 0.026, 8, Color("f07ab0"))
		put(kit.commit())
		var hang := Node3D.new()
		scene.add_child(hang)
		hang.global_position = Vector3(at.x, top - 0.03, at.z)
		var ck := MeshKit.new()
		ck.use("nosnow")
		ck.smooth = true
		ck.rod(Vector3.ZERO, Vector3(0, at.y - top + 0.2, 0), 0.007, 0.007, 5, Color("e8e2d0"))
		for q: Array in [[0.0, 0.0, 0.27], [0.24, -0.05, 0.2], [-0.24, -0.04, 0.21], [0.12, 0.12, 0.2], [-0.11, 0.13, 0.19], [0.4, -0.1, 0.13], [-0.4, -0.09, 0.14]]:
			ck.sphere(Vector3(q[0], at.y - top + 0.03 + q[1], 0), Vector3(q[2], float(q[2]) * 0.86, float(q[2]) * 0.8), Color("fbfdff"), 9, 14)
		for s: float in [-1.0, 1.0]:    # a friendly face towards the swing
			ck.sphere(Vector3(0.085 * s, at.y - top + 0.08, -0.215), Vector3(0.024, 0.032, 0.012), Color("2a3a50"), 5, 8)
			ck.sphere(Vector3(0.16 * s, at.y - top + 0.02, -0.19), Vector3(0.035, 0.022, 0.012), Color("ffb0c0"), 5, 8)
		var mi := MeshInstance3D.new()
		mi.mesh = ck.commit()
		hang.add_child(mi)
		clouds.append(hang)


## A pendulum with legs: stretched out (1) they push it forward, folded (0) back. Returns the new [angle, speed].
static func _step(a: float, v: float, out: float, pump: float, delta: float) -> Array:
	var push := pump * (out * 2.0 - 1.0) * minf(absf(v) * 2.5, 1.0)
	v += (-G * sin(a) + push - DRAG * v) * delta
	return [a + v * delta, v]


func _process(delta: float) -> void:
	if not active:
		return
	time += delta
	legs = move_toward(legs, 1.0 if holding and state == "play" else 0.0, delta * 6.5)
	var before := speed
	for k in 4:
		var r := _step(angle, speed, legs, PUMP if state == "play" else 0.0, delta / 4.0)
		angle = r[0]
		speed = r[1]
	if before > 0.0 and speed <= 0.0:
		best = maxf(best, minf(angle / GOAL, 1.0))
	if absf(speed) > 1.6 and signf(before) == signf(speed) and signf(angle) != signf(angle - speed * delta):
		Sound.play("whoosh", actor.global_position, -20.0 + 4.0 * absf(speed), 0.7)
		Sound.play("creak", pivot.global_position, -16.0, 1.3)
	# Working against the swing for a while: the hint comes back.
	_bad = maxf(0.0, _bad + (delta if state == "play" and absf(speed) > 0.5 and (legs > 0.5) != (speed > 0.0) else -delta * 0.8))
	if _bad > 2.6:
		_bad = 0.0
		remind()
	elif best > 0.55:
		learned()
	# Finja knows how it is done.
	var hv := host_speed
	for k in 4:
		var r := _step(host_angle, host_speed, 1.0 if host_speed > 0.0 else 0.0, _her_pump if state == "play" else 0.0, delta / 4.0)
		host_angle = r[0]
		host_speed = r[1]
	if hv > 0.0 and host_speed <= 0.0:
		host_best = maxf(host_best, minf(host_angle / GOAL, 1.0))
	_drive()
	for i in clouds.size():
		_knock[i] = maxf(0.0, float(_knock[i]) - delta * 0.35)
		clouds[i].rotation = Vector3(-0.75 * float(_knock[i]) * absf(sin(time * 5.0)) if _knock[i] > 0.0 else 0.02 * sin(time * 1.3 + i), 0, 0.03 * sin(time * 1.1 + i * 2.0))
	if state == "play":
		if angle >= GOAL and legs > 0.6:
			_touch(0)
		elif host_pivot and host_angle >= GOAL:
			_touch(1)
		elif time > LONGEST:
			_finish(best >= host_best)


func _drive() -> void:
	var pg := world.playground
	pg.swing_drive[pivot] = angle * -1.0 * _turn()
	if host_pivot:
		pg.swing_drive[host_pivot] = host_angle * -1.0 * _turn()
	(actor.rig as HumanRig).swing_legs = legs
	var h := host()
	if h and h.rig is HumanRig:
		(h.rig as HumanRig).swing_legs = clampf(0.5 + host_speed * 1.5, 0.0, 1.0)


## The pivots turn about +X: a positive turn moves the seat back.
func _turn() -> float:
	return 1.0


## Somebody's feet are at their cloud.
func _touch(i: int) -> void:
	_knock[i] = 1.0
	var at := clouds[i].global_position + Vector3(0, -1.0, 0)
	Sound.play("chime", null, 0.0, 1.5)
	Sound.play("boing", at, 0.0, 1.2)
	GameFx.burst(world, "foam", at, Vector3(0, 0.3, 1), 1.6)
	GameFx.burst(world, "feather", at, Vector3.UP, 1.8)
	if i == 0:
		best = 1.0
		GameFx.burst(world, "confetti", at, Vector3.UP, 1.2)
		pop("Angestupst!", at + Vector3(0, 0.5, 0), UiTheme.GOLD, 58)
	else:
		host_best = 1.0
		pop("Finja war schneller", at + Vector3(0, 0.5, 0), UiTheme.CREAM, 44)
	_finish(i == 0)


func _finish(won: bool) -> void:
	if state == "done":
		return
	state = "done"
	GameState.set_stat_max("swing_best", roundi(best * 100.0))
	if won:
		GameState.add_stat("swing_wins")
		crowd(true)
	_main.disabled = true
	host_say("Boah, du warst ja fast im Himmel!" if won else "Ätsch, höher!", 2.5)
	end_after(2.0, {"won": won, "joy": 24.0 if won else 12.0,
		"text": "Du hast die Wolke in %d Sekunden angestupst. Finja staunt!" % roundi(time) if won and best >= 1.0 else ("Du warst höher als Finja. Gewonnen!" if won else "Finja war zuerst an ihrer Wolke. Noch mal?")})


func cleanup() -> void:
	var pg := world.playground
	pg.swing_drive.erase(pivot)
	if host_pivot:
		pg.swing_drive.erase(host_pivot)
	(actor.rig as HumanRig).swing_legs = -1.0
	if actor and actor.seat == seat:
		actor.stand_up()
	var h := host()
	if h:
		if h.rig is HumanRig:
			(h.rig as HumanRig).swing_legs = -1.0
		if host_seat and h.seat == host_seat:
			h.stand_up()
	clouds.clear()
