class_name BouleGame
extends Minigame
## Pétanque against Monsieur Jacques: three boules each, closest to the jack wins. The view is at the jack,
## where it is decided: held, a ring wanders over the gravel, away and back again; let go and the boule comes to rest
## there, give or take a hand's breadth, if nothing is in its way. Dragging turns the throw. A tape on the ground shows
## which boule lies best and how far it is.

const BALLS := 3
const R := 0.072
const JACK_R := 0.045
const FRICTION := 2.4
const ROLL := 1.05               # metres a boule rolls on after landing
const PLAYER_COL := Color("c3ccd6")
const AI_COL := Color("d9ad3e")
const REACH := 2.5               # metres short of and beyond the jack the ring wanders
const PACE := 1.55               # seconds from one end to the other
const SCATTER := 0.13
## Seconds the close-up stays on the balls after they stopped rolling.
const SETTLE_HOLD := 1.3

var sim := BallSim.new()
var court_c: Vector2
var court_y := 0.0
var throw_from: Vector2
var jack: BallSim.Ball
var player_left := BALLS
var ai_left := BALLS
var turn := ""                   # player, ai, wait, done
var aim := GameAim.new()         # x: degrees beside the line to the jack
var held := 0.0
var flying: Array = []
var owners := {}                 # Ball -> "player"/"ai"
var _ai_timer := 0.0
var _settle := 0.0
var _ring: MeshInstance3D
var _dots: Array[MeshInstance3D] = []
var _tape: MeshInstance3D
var _look := "jack"              # what the camera shows: jack, jacques
var _looked := ""
var _last: BallSim.Ball
var _t := 0.0


func _init() -> void:
	title = "Boule mit Monsieur Jacques"
	host_id = "jacques"


func describe() -> String:
	return "Wer seine Kugeln näher an die kleine Zielkugel wirft, gewinnt. Monsieur Jacques wartet am Boule-Platz."


func goal_done() -> bool:
	return GameState.stat("boule_wins") > 0


func begin() -> void:
	var area: Dictionary = ParkLayout.AREAS["boule"]
	court_c = area["pos"]
	court_y = world.map.height_at(court_c.x, court_c.y)
	throw_from = court_c + Vector2(-7.5, 0)
	sim = BallSim.new()
	sim.add_box_walls(court_c, area["size"] - Vector2(0.2, 0.2))
	owners.clear()
	flying.clear()
	_last = null
	_t = 0.0
	actor.teleport(Vector3(throw_from.x - 0.3, 0, throw_from.y + 0.9))
	actor.face(Vector3(court_c.x + 5, 0, court_c.y), true)
	var h := host()
	if h:
		h.teleport(Vector3(throw_from.x - 0.2, 0, throw_from.y - 0.7))
		h.face(Vector3(court_c.x, 0, court_c.y), true)
		host_say("Allez! Zeig mir, was du kannst!", 3.0)
	# The jack lands somewhere 6-10 m away.
	var jp := throw_from + Vector2(rng.randf_range(6.0, 9.6), rng.randf_range(-1.2, 1.2))
	jack = sim.add_ball(throw_from, JACK_R, FRICTION, "jack")
	jack.p = jp
	jack.node = _ball_node(Color("f0642a"), JACK_R)
	_launch(jack, jp, 0.0, 0.9, 0.5)
	_ring = GameFx.spot(scene, 0.2, Color("fff4c8"), 0.2, 0.25)
	_ring.visible = false
	_dots.clear()
	for i in 9:
		var d := GameFx.spot(scene, 0.045, Color(1, 0.97, 0.85, 0.85), 0.5, 1.0)
		d.visible = false
		_dots.append(d)
	_tape = MeshInstance3D.new()
	_tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(_tape)
	player_left = BALLS
	ai_left = BALLS
	aim.at = Vector2(rng.randf_range(4.0, 7.0) * (1.0 if rng.randf() < 0.5 else -1.0), 0)
	aim.limits = Rect2(-22, 0, 44, 0)
	aim.per_px = 0.045
	aim.mouse_px = 0.03
	aim.key_speed = 14.0
	keep_clear(Vector3(court_c.x, court_y, court_c.y), 9.5)
	turn = "wait"
	_look = "jacques"
	hint("Halten, bis der Ring stimmt · %s dreht" % ("Ziehen" if Controls.touch_mode else "Maus"))
	main_button("Werfen")
	_main.disabled = true
	_camera(-1.0)
	_update_score()


func _ball_node(col: Color, r: float) -> Node3D:
	var n := Node3D.new()
	scene.add_child(n)
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.boule(col, r) if r == R else PropModels.ball(col, r)
	n.add_child(mi)
	var s := GameFx.shadow(n, r * 1.7)
	s.top_level = true
	n.set_meta("shadow", s)
	return n


func _launch(b: BallSim.Ball, land: Vector2, roll_speed: float, dur: float, wait := 0.0) -> void:
	b.active = false
	var start := Vector3(throw_from.x, court_y + 1.2, throw_from.y)
	b.node.global_position = start
	b.node.visible = false
	flying.append({"ball": b, "from": start, "land": land, "roll": roll_speed, "t": -wait / dur, "dur": dur,
		"dir": (land - throw_from).normalized()})


## Throw model shared by player and AI: where the boule is meant to come to rest.
func _throw(rest: Vector2, owner: String) -> void:
	var b := sim.add_ball(throw_from, R, FRICTION, owner)
	b.node = _ball_node(PLAYER_COL if owner == "player" else AI_COL, R)
	owners[b] = owner
	var dir := (rest - throw_from).normalized()
	var land := rest - dir * ROLL
	_launch(b, land, sqrt(2.0 * FRICTION * ROLL), 0.85)
	scene.add_child(GameFx.Trail.new(b.node, Color(1, 1, 1, 0.45), 0.09, 0.22))
	_last = b
	Sound.play("whoosh", null, -8.0, 0.8)


## Where the ring is now: the boule would come to rest here.
func ring_at() -> Vector2:
	var dir := (jack.p - throw_from).normalized().rotated(deg_to_rad(aim.at.x))
	var k := there_and_back(held, PACE)
	return throw_from + dir * (throw_from.distance_to(jack.p) - REACH + 2.0 * REACH * k)


func act() -> void:
	if turn == "player":
		held = 0.0


func let_go() -> void:
	if turn != "player":
		return
	if held < 0.16:
		remind()
		return
	learned()
	var rest := ring_at() + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf() * SCATTER
	actor.play_anim("throw", 0.8)
	_throw(rest, "player")
	player_left -= 1
	turn = "wait"
	_main.disabled = true
	_update_score()


func game_input(event: InputEvent) -> void:
	if turn == "player":
		aim.feed(event, hud.size)


func _ai_throw() -> void:
	var target := jack.p
	var shoot := false
	var best_player := closest("player")
	var best_ai := closest("ai")
	if best_player >= 0.0 and (best_ai < 0.0 or best_player < best_ai) and ai_left >= 2 and rng.randf() < 0.35:
		for b in sim.balls:
			if owners.get(b, "") == "player" and b.p.distance_to(jack.p) <= best_player + 0.001:
				target = b.p + (b.p - throw_from).normalized() * 0.5
				shoot = true
	var to := target - throw_from
	var rest := throw_from + to.normalized().rotated(deg_to_rad(rng.randf_range(-2.4, 2.4))) * (to.length() + rng.randf_range(-0.55, 0.5))
	var h := host()
	if h:
		h.play_anim("throw", 0.8)
	host_say("Ich schieße!" if shoot else ["Allez!", "Et voilà …", "Doucement …"][rng.randi() % 3], 2.0)
	_throw(rest, "ai")
	ai_left -= 1
	turn = "wait"
	_update_score()


## How far the best boule of `owner` is from the jack (metres), -1 without one.
func closest(owner: String) -> float:
	var b := _best(owner)
	return b.p.distance_to(jack.p) if b else -1.0


func _best(owner := "") -> BallSim.Ball:
	var best: BallSim.Ball = null
	for b in sim.balls:
		if b == jack or not b.active or (owner != "" and owners.get(b, "") != owner):
			continue
		if best == null or b.p.distance_to(jack.p) < best.p.distance_to(jack.p):
			best = b
	return best


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	for i in range(flying.size() - 1, -1, -1):
		_fly(i, delta)
	sim.step(delta)
	for b in sim.balls:
		if b.active and b.node:
			b.node.global_position = Vector3(b.p.x, court_y + b.r, b.p.y)
			var axis := Vector3(b.v.y, 0, -b.v.x)
			if axis.length() > 0.01:
				(b.node.get_child(0) as Node3D).global_rotate(axis.normalized(), b.v.length() * delta / b.r)
		var s: Node3D = b.node.get_meta("shadow")
		var up := b.node.global_position.y - court_y
		s.visible = b.node.visible
		s.global_transform = Transform3D(Basis().scaled(Vector3.ONE * b.r * (1.6 + up * 1.5)), Vector3(b.node.global_position.x, court_y + 0.012, b.node.global_position.z))
	if turn == "player":
		aim.tick(delta)
		if holding:
			held += delta
	elif turn == "wait" and flying.is_empty() and sim.resting():
		_settle += delta
		if _settle >= SETTLE_HOLD or (_last == null and _settle > 0.7):
			_settle = 0.0
			_next_turn()
	elif turn == "ai":
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			_ai_throw()
	_draw_ring()
	_measure()
	_camera(delta)


func _fly(i: int, delta: float) -> void:
	var f: Dictionary = flying[i]
	f["t"] += delta / f["dur"]
	if f["t"] < 0.0:
		return
	var b: BallSim.Ball = f["ball"]
	b.node.visible = true
	var k := clampf(f["t"], 0.0, 1.0)
	if k > 0.25:
		_look = "jack"
	var land: Vector2 = f["land"]
	var to := Vector3(land.x, court_y + b.r, land.y)
	b.node.global_position = (f["from"] as Vector3).lerp(to, k) + Vector3(0, sin(k * PI) * 1.9, 0)
	if k >= 1.0:
		b.p = land
		b.v = (f["dir"] as Vector2) * f["roll"]
		b.active = true
		flying.remove_at(i)
		var at := b.node.global_position
		if b == jack:
			Sound.play("clack", at, -6.0, 1.3)
		else:
			Sound.play("dig", at, 3.0, 1.1)
			GameFx.burst(world, "stone", at, Vector3.UP, 0.8, Color("d8cbb0"), 0.5)
			GameFx.burst(world, "dust", at, Vector3.UP, 0.6, Color(0, 0, 0, 0), 0.6)
			kick(0.05)


## The ring where the boule would stop, dots on the ground up to it.
func _draw_ring() -> void:
	var on := turn == "player" and holding
	_ring.visible = on
	var p := ring_at()
	if on:
		_ring.global_position = Vector3(p.x, court_y + 0.02, p.y)
	var dir := (jack.p - throw_from).normalized().rotated(deg_to_rad(aim.at.x))
	var far := throw_from.distance_to(p) if on else throw_from.distance_to(jack.p) + 0.4
	for i in _dots.size():
		var q := throw_from + dir * (far - 0.42 - i * 0.42)
		_dots[i].visible = turn == "player"
		_dots[i].global_position = Vector3(q.x, court_y + 0.016, q.y)


## The tape from the jack to the best boule, in its owner's colour.
func _measure() -> void:
	var b := _best()
	_tape.visible = b != null and flying.is_empty() and sim.resting(0.25)
	if not _tape.visible:
		return
	var a := Vector3(jack.p.x, court_y + 0.02, jack.p.y)
	var c := Vector3(b.p.x, court_y + 0.02, b.p.y)
	var d := c - a
	if d.length() < 0.02:
		return
	var key := "%.3f %.3f" % [d.x, d.z]
	if _tape.get_meta("for", "") != key:
		_tape.set_meta("for", key)
		var kit := MeshKit.new()
		kit.use("glow")
		var side := d.normalized().cross(Vector3.UP) * 0.014
		var col := Color("ffffff") if owners.get(b, "") == "player" else Color("ffd45a")
		kit.quad(-side, side, d + side, d - side, col)
		kit.quad(side, -side, d - side, d + side, col)
		_tape.mesh = kit.commit()
	_tape.global_position = a


func _camera(delta: float) -> void:
	var eye: Vector3
	var at: Vector3
	if _look == "jacques":
		var h := host()
		var hp := h.global_position if h else Vector3(throw_from.x, court_y, throw_from.y)
		eye = Vector3(throw_from.x + 3.4, court_y + 1.55, throw_from.y + 1.5)
		at = hp + Vector3(0.2, 1.15, 0.35)
	else:
		var mid := jack.p
		if turn != "player" and _last and _last.active:
			mid = jack.p.lerp(_last.p, clampf(1.6 / maxf(_last.p.distance_to(jack.p), 0.1), 0.0, 0.5))
		var back := (jack.p - throw_from).normalized()
		var side := Vector2(-back.y, back.x)
		# Aiming needs the gravel round the jack, afterwards it is about hand's breadths: closer.
		var near := 1.0 if turn == "player" or _last == null or not _last.active else 0.66
		var e := mid - back * 3.3 * near + side * 0.4
		eye = Vector3(e.x, court_y + 2.1 * near, e.y)
		at = Vector3(mid.x, court_y, mid.y) + Vector3(back.x, 0, back.y) * 0.1
	zoom(36.0 if _look == "jack" else 40.0)
	if delta < 0.0 or _look != _looked:
		_looked = _look
		look(eye, at)       # a cut, not a flight over the court
	else:
		glide(eye, at, delta, 3.0)


func _next_turn() -> void:
	if player_left == 0 and ai_left == 0:
		_finish()
		return
	# Pétanque rule: the side that is not closest throws next.
	var bp := closest("player")
	var ba := closest("ai")
	var who := "player"
	if ai_left == 0 or (bp < 0.0 and ba < 0.0):
		who = "player"
	elif player_left == 0:
		who = "ai"
	elif bp >= 0.0 and (ba < 0.0 or bp < ba):
		who = "ai"
	turn = who
	held = 0.0
	_main.disabled = who != "player"
	if who == "ai":
		_ai_timer = 1.1
		_look = "jacques"
	else:
		_look = "jack"
	_update_score()


func _update_score() -> void:
	var bp := closest("player") if jack and turn != "" else -1.0
	var ba := closest("ai") if jack and turn != "" else -1.0
	var dots: Array[int] = []
	for i in BALLS:
		dots.append(GameHud.Pips.HIT if i < BALLS - player_left else GameHud.Pips.LEFT)
	set_pips(dots)
	if bp < 0.0 and ba < 0.0:
		set_score("")
	elif ba < 0.0 or (bp >= 0.0 and bp < ba):
		set_score("Du liegst vorn: %.0f cm" % (bp * 100.0))
	else:
		set_score("Jacques liegt vorn: %.0f cm" % (ba * 100.0))


func _finish() -> void:
	turn = "done"
	var bp := closest("player")
	var ba := closest("ai")
	var won := bp >= 0.0 and (ba < 0.0 or bp < ba)
	var points := 0
	var limit := ba if won else bp
	for b in sim.balls:
		var o: String = owners.get(b, "")
		if (won and o == "player") or (not won and o == "ai"):
			if b.p.distance_to(jack.p) < limit or limit < 0.0:
				points += 1
	pop("%.0f cm" % ((bp if won else ba) * 100.0), Vector3(jack.p.x, court_y + 0.35, jack.p.y), UiTheme.GOLD if won else UiTheme.CREAM, 60)
	var h := host()
	if won:
		GameState.add_stat("boule_wins")
		host_say("Magnifique! Du hast gewonnen!", 3.0)
		if h:
			h.play_anim("clap", 2.0)
		end_after(1.8, {"won": true, "money": 300 + points * 50, "joy": 30.0,
			"text": "Gewonnen mit %d Punkt%s! Deine beste Kugel lag %.0f cm von der Zielkugel entfernt." % [points, "" if points == 1 else "en", bp * 100.0]})
	else:
		host_say("Oh là là – diesmal gewinne ich!", 3.0)
		if h:
			h.play_anim("cheer", 2.0)
		end_after(1.8, {"won": false, "joy": 15.0, "text": "Monsieur Jacques gewinnt mit %d Punkt%s. Revanche?" % [points, "" if points == 1 else "en"]})


func cleanup() -> void:
	sim = BallSim.new()
	flying.clear()
	owners.clear()
	_dots.clear()
	go_home()
