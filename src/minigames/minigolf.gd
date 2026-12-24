class_name MinigolfGame
extends Minigame
## Minigolf on the park's six lanes (GolfCourse), 2 € a round. Dragging turns the putter; held, it swings back and a
## ring runs up the lane as far as the ball would roll, round the corners, too, and back again; let go and it is
## hit. A ball that arrives slowly enough drops. Beside the bridge is water: one stroke more.

const PRICE := 200
const BALL_R := 0.055
const FRICTION := 0.85
const LONGEST := 11.0            # metres the hardest stroke rolls
const PACE := 1.7                # seconds until the ring is there
const CATCH := 2.0               # faster than this the ball runs over the cup
const LIMIT := 6                 # strokes per lane

var center: Vector2
var base_y := 0.0
var hole := 0
var strokes := 0
var total := 0
var aim := GameAim.new()         # x: degrees beside where the stroke first pointed
var facing := 0.0                # … that direction (radians)
var held := 0.0
var state := "show"              # show (the lane is shown), aim, stroke, rolling, between, done
var sim: BallSim
var ball: BallSim.Ball
var ball_node: Node3D
var putter: MeshInstance3D
var poly_world := PackedVector2Array()
var cup_world := Vector2.ZERO
var hole_scores: Array[int] = []
var _ring: MeshInstance3D
var _dots: Array[MeshInstance3D] = []
var _shadow: MeshInstance3D
var _t := 0.0
var _back := 0.0                 # the putter's swing: 1 back … -0.4 through
var _speed := 0.0                # of the stroke that is on its way
var _safe := Vector2.ZERO
var _drop := 0.0
var _cam_dir := Vector2.RIGHT
var _loud := 0.0


func _init() -> void:
	title = "Minigolf"
	cost = PRICE


func describe() -> String:
	return "Sechs knifflige Bahnen mit Windmühle und Entenhaus. 2,00 € an der Minigolf-Hütte."


func goal_done() -> bool:
	return GameState.is_unlocked("minigolf_pro")


static func area_center() -> Vector2:
	return GolfCourse.area_center()


func begin() -> void:
	center = area_center()
	base_y = GolfCourse.base + GolfCourse.LANE_Y
	hole = 0
	total = 0
	hole_scores.clear()
	ball_node = Node3D.new()
	scene.add_child(ball_node)
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.ball(Color("ffffff"), BALL_R)
	ball_node.add_child(mi)
	_shadow = GameFx.shadow(scene, BALL_R * 1.8)
	putter = put(PropModels.putter())
	_ring = GameFx.spot(scene, 0.17, Color("fff4c8"), 0.22, 0.25)
	_dots.clear()
	for i in 12:
		_dots.append(GameFx.spot(scene, 0.035, Color(1, 1, 0.92, 0.9), 0.5, 1.0))
	actor.custom_motion = true
	hud.aside = true             # the cup is up in the middle
	for n in get_tree().get_nodes_in_group("golf_numbers"):
		(n as Node3D).visible = false
	keep_clear(Vector3(center.x, base_y, center.y), 15.0)
	aim.limits = Rect2(-75, 0, 150, 0)
	aim.per_px = 0.07
	aim.key_speed = 26.0
	hint("Halten, bis der Ring stimmt · Ziehen dreht")
	main_button("Schlagen")
	_start_hole()


func _start_hole() -> void:
	var h: Dictionary = GolfCourse.HOLES[hole]
	sim = GolfCourse.simulation(h, center)
	poly_world = PackedVector2Array()
	for p: Vector2 in h["poly"]:
		poly_world.append(center + p)
	cup_world = center + h["cup"]
	ball = sim.add_ball(center + h["tee"], BALL_R, FRICTION)
	_safe = ball.p
	strokes = 0
	_drop = 0.0
	_t = 0.0
	state = "show"
	_main.disabled = true
	_turn_to_ball(true)
	# First the cup, then along the lane to the tee.
	var cup := Vector3(cup_world.x, base_y, cup_world.y)
	look(cup - _dir3(_cam_dir) * 2.6 + Vector3(0, 1.7, 0), cup)
	zoom(48.0)
	set_cue(h["name"], UiTheme.GOLD, 0.5, 0.2)
	_update_score()


## The stroke points at the cup (at the lane's end, where it is round a corner), a little beside it.
func _turn_to_ball(first: bool) -> void:
	var h: Dictionary = GolfCourse.HOLES[hole]
	var to := cup_world - ball.p
	if hole == 1 and ball.p.x < center.x + 1.6:
		to = Vector2(1, 0)
	facing = to.angle()
	aim.at = Vector2(rng.randf_range(3.0, 6.5) * (1.0 if rng.randf() < 0.5 else -1.0) * (1.0 if first else 0.7), 0)
	if h.has("posts") and first:
		aim.at.x = 8.0
	_cam_dir = Vector2.RIGHT.rotated(facing)
	held = 0.0


func dir() -> Vector2:
	return Vector2.RIGHT.rotated(facing + deg_to_rad(aim.at.x))


static func _dir3(d: Vector2) -> Vector3:
	return Vector3(d.x, 0, d.y)


## How far the ball would roll now (metres), and the speed that takes.
func reach() -> float:
	return 0.35 + (LONGEST - 0.35) * pow(there_and_back(held, PACE), 1.35)


static func speed_for(metres: float) -> float:
	return sqrt(2.0 * FRICTION * metres)


func act() -> void:
	if state == "aim":
		held = 0.0


func let_go() -> void:
	if state != "aim":
		return
	if held < 0.16:
		remind()
		return
	learned()
	stroke(speed_for(reach()))


func stroke(speed: float) -> void:
	_speed = speed
	state = "stroke"
	_loud = clampf(speed / speed_for(LONGEST), 0.1, 1.0)
	_main.disabled = true


func game_input(event: InputEvent) -> void:
	if state == "aim":
		aim.feed(event, hud.size)


func _hit() -> void:
	ball.v = dir() * _speed
	strokes += 1
	state = "rolling"
	Sound.play("putt", _at_ball(), -4.0 + 6.0 * _loud)
	_update_score()


func _at_ball() -> Vector3:
	return Vector3(ball.p.x, base_y, ball.p.y)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	match state:
		"show":
			if _t > 1.1:
				set_cue("")
				state = "aim"
				_main.disabled = false
		"aim":
			aim.tick(delta)
			if holding:
				held += delta
			_back = lerpf(_back, there_and_back(held, PACE) if holding else 0.0, 1.0 - exp(-delta * 14.0))
		"stroke":
			_back -= delta / 0.13 * (1.0 + _loud)
			if _back <= 0.0:
				_hit()
		"rolling":
			_back = move_toward(_back, -0.45, delta * 4.0)
			_roll(delta)
		"between":
			_drop = minf(_drop + delta * 5.0, 1.0)
			if _t > 1.7:
				hole += 1
				if hole >= GolfCourse.HOLES.size():
					_finish()
					return
				_start_hole()
	_draw()
	_golfer()
	var b := _at_ball()
	var d := _dir3(_cam_dir)
	var high := 1.45 if state in ["aim", "stroke"] else 1.6
	if state != "between":
		var eye := b - d * 1.95 + Vector3(0, high, 0)
		var at := b + d * 1.9 + Vector3(0, 0.05, 0)
		var through := false
		if hole == 2 and _cam_dir.x > 0.8:      # not through the mill: before it until the ball is out, then behind it
			var mx := center.x + (GolfCourse.HOLES[2]["windmill"] as Vector2).x
			if ball.p.x > mx + 0.7:
				eye.x = maxf(eye.x, mx + 0.9)
				through = _view_from.x < mx
			else:
				eye.x = minf(eye.x, mx - 1.9)
		if through:
			look(eye, at)
		else:
			glide(eye, at, delta, 2.6 if state == "show" or _t < 2.0 else 4.0)
	# The camera follows the ball past the golfer, not through their head.
	actor.visible = Vector2(_view_from.x, _view_from.z).distance_to(Vector2(actor.global_position.x, actor.global_position.z)) > 1.3


func _roll(delta: float) -> void:
	var before := ball.v
	sim.step(delta)
	if before.length() > 0.4 and before.normalized().dot(ball.v.normalized()) < 0.96:
		Sound.play("clack", _at_ball(), -12.0 + before.length() * 1.6, 1.2)
	var speed := ball.v.length()
	# The faster it comes, the more exactly it has to meet the middle.
	if speed < CATCH and ball.p.distance_to(cup_world) < GolfCourse.CUP_R + 0.012 - 0.05 * speed / CATCH:
		_holed()
	elif not Geometry2D.is_point_in_polygon(ball.p, poly_world):
		# Off the bridge into the water.
		Sound.play("splash", _at_ball())
		GameFx.burst(world, "water", _at_ball(), Vector3.UP, 1.0)
		GameFx.ripple(world, _at_ball() + Vector3(0, -0.05, 0), 0.7, Color(1, 1, 1, 0.7), 0.8)
		pop("+1", _at_ball() + Vector3(0, 0.3, 0), Color("8ad0f0"), 48)
		strokes += 1
		ball.p = _safe
		ball.v = Vector2.ZERO
		_stopped()
	elif speed < 0.02:
		ball.v = Vector2.ZERO
		_safe = ball.p
		_stopped()


func _stopped() -> void:
	_update_score()
	if strokes >= LIMIT:
		pop("Weiter geht’s", _at_ball() + Vector3(0, 0.3, 0), UiTheme.CREAM, 40)
		_hole_done()
		return
	state = "aim"
	_main.disabled = false
	_turn_to_ball(false)


## Ball, its shadow, the dotted line and the ring.
func _draw() -> void:
	var b := _at_ball()
	ball_node.global_position = b + Vector3(0, BALL_R - _drop * 0.16, 0)
	ball_node.visible = _drop < 0.9
	_shadow.visible = _drop <= 0.0
	_shadow.global_position = b + Vector3(0, 0.006, 0)
	var on := state == "aim"
	var path := sim.trace(ball.p, dir(), LONGEST, BALL_R) if on else PackedVector2Array()
	for i in _dots.size():
		var q := BallSim.along(path, 0.2 + i * 0.2) if on else Vector2.INF
		_dots[i].visible = on and q != Vector2.INF
		if _dots[i].visible:
			_dots[i].global_position = Vector3(q.x, base_y + 0.012, q.y)
	_ring.visible = on and holding
	if _ring.visible:
		var r := sim.trace(ball.p, dir(), reach(), BALL_R)[-1]      # as far as it gets with the walls it touches
		_ring.global_position = Vector3(r.x, base_y + 0.016, r.y)


## The player beside the ball, the putter in both hands.
func _golfer() -> void:
	if state == "between" or state == "show" and _t < 0.05:
		return
	var d := _dir3(dir())
	if state == "rolling":
		if _t_rolling == Vector3.INF:
			_t_rolling = d
			_from_ball = _at_ball()
		d = _t_rolling
	else:
		_t_rolling = Vector3.INF
		_from_ball = _at_ball()
	var f := d.cross(Vector3.UP)
	var feet := _from_ball - f * 0.62 - d * 0.04
	feet.y = world.map.walk_height(feet.x, feet.z)
	var s := (actor.rig as HumanRig).s if actor.rig is HumanRig else 1.0
	actor.velocity = Vector3.ZERO
	actor.yaw = atan2(f.x, f.z)
	actor.global_transform = Transform3D(Basis(Vector3.UP, actor.yaw), feet)
	var hands := feet + f * 0.3 + Vector3(0, 0.88 * s, 0) - d * _back * 0.14
	var head := _from_ball - d * (BALL_R + 0.03 + _back * 0.62) + Vector3(0, 0.05 + 0.32 * _back * _back, 0)
	var y := (hands - head).normalized()
	var x := (d - y * d.dot(y)).normalized()
	putter.global_transform = Transform3D(Basis(x, y * hands.distance_to(head) / 0.88, x.cross(y)), hands)
	actor.puppet = {"bend": 0.42, "crouch": 0.07, "stride": 0.0, "twist": -0.35 * _back, "head": 0.25,
		"r": hands - y * 0.07, "l": hands + y * 0.03, "elbow_l": Vector3(0.8, -0.6, 0.0), "elbow_r": Vector3(0.8, -0.6, 0.0)}


var _t_rolling := Vector3.INF
var _from_ball := Vector3.ZERO


func _holed() -> void:
	ball.v = Vector2.ZERO
	ball.p = cup_world
	var at := _at_ball() + Vector3(0, 0.35, 0)
	Sound.play("cup", at, 2.0)
	var par: int = GolfCourse.HOLES[mini(hole, 5)]["par"]
	if strokes == 1:
		GameState.add_stat("hole_in_one")
		pop("Ass!", at, UiTheme.GOLD, 74)
		GameFx.burst(world, "confetti", at, Vector3.UP, 1.0, Color(0, 0, 0, 0), 0.7)
		Sound.play("success", null, -4.0)
	else:
		var under := strokes - par
		pop(["Eagle!", "Birdie!", "Par", "Bogey", "Doppel-Bogey"][clampi(under + 2, 0, 4)], at, UiTheme.GOLD if under < 0 else UiTheme.CREAM, 58)
		if under < 0:
			GameFx.burst(world, "star", at, Vector3.UP, 1.0, Color(0, 0, 0, 0), 0.7)
	_hole_done()


func _hole_done() -> void:
	hole_scores.append(strokes)
	total += strokes
	state = "between"
	_t = 0.0
	_main.disabled = true
	_update_score()


func _update_score() -> void:
	var h: Dictionary = GolfCourse.HOLES[mini(hole, 5)]
	set_score("Bahn %d von 6  ·  Par %d" % [mini(hole + 1, 6), h["par"]])
	var dots: Array[int] = []
	for i in maxi(strokes, h["par"]):
		dots.append(GameHud.Pips.LEFT if i >= strokes else (GameHud.Pips.HIT if i < h["par"] else GameHud.Pips.MISS))
	set_pips(dots)


func _finish() -> void:
	state = "done"
	var par := 0
	for h: Dictionary in GolfCourse.HOLES:
		par += h["par"]
	var diff := total - par
	if diff < 0:
		GameState.add_stat("minigolf_under_par")
	var text := "Runde beendet: %d Schläge bei Par %d (%s)." % [total, par, ("%+d" % diff) if diff != 0 else "genau Par"]
	end({"won": diff <= 0, "money": maxi(0, -diff) * 100 + (200 if diff <= 0 else 0), "joy": 30.0, "text": text})


func cleanup() -> void:
	_dots.clear()
	for n in get_tree().get_nodes_in_group("golf_numbers"):
		(n as Node3D).visible = true
	go_home()
