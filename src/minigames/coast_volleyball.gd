class_name CoastVolleyball
extends Minigame
## Beachvolleyball with Strandbar-Piet (doc/moewenbucht.md): you against Piet over the net, seen from the side line.
## The ball comes over in an arc; a ring in the sand shows where it lands, its shadow runs there, and so do you, by
## yourself. When the ball is down at the arms it is played back: right at the arms clean and flat, which is hard for
## Piet; higher or lower just so. Whoever swings too early needs a moment to be ready again. First to five points.

const WIN := 5
const NET_Z := 150.0
const REACH := Vector2(0.35, 2.15)     # the ball's height (m) while the player gets at it (~0.45 s)
const CLEAN := Vector2(0.72, 1.45)     # … and cleanly
const ARMS := 1.0                      # height of the arms that wait for it
const RECOVER := 0.45                  # seconds after a swing into the air
const BALL_R := 0.22
const RUN := 5.4                       # metres per second

var court := Vector2.ZERO
var me := 0
var piet := 0
var state := "wait"                    # wait, in (coming to the player), out (to Piet), point, done
var ball: Node3D
var marker: MeshInstance3D
var opponent: Actor
var clean := false                     # the last ball was played cleanly
var pace := 1.0                        # < 1 slows the ball (tests)
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _apex := 0.0
var _dur := 1.0
var _t := 0.0
var _shadow: MeshInstance3D
var _busy := 0.0                       # > 0: the player's arms are still in the last swing
var _hits := {}                        # Actor -> [seconds since their last swing, height of it]
var _piet_misses := false              # he will not get to this ball
var _spin := Vector3.ZERO
var _rally := 0
var _focus := Vector3.ZERO
var _bounce := Vector3.ZERO            # a ball that is lost rolls away


func _init() -> void:
	title = "Beachvolleyball"
	host_id = "piet"
	cost = 0


func describe() -> String:
	return "Beachvolleyball gegen Strandbar-Piet: Spiel den Ball zurück, wenn er unten an deinen Armen ist. Wer zuerst fünf Punkte hat, gewinnt."


func goal_done() -> bool:
	return GameState.stat("volleyball_wins") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Beachvolleyball spielen"


func begin() -> void:
	court = CoastLayout.place("volleyball")
	me = 0
	piet = 0
	_rally = 0
	_busy = 0.0
	_hits.clear()
	opponent = host()
	keep_clear(_v(court), 8.5)
	for a: Array in [[opponent, 3.2], [actor, -3.2]]:
		var who: Actor = a[0]
		if who:
			who.custom_motion = true
			who.teleport(_v(court + Vector2(0, a[1])))
			who.face(_v(court), true)
	ball = Node3D.new()
	scene.add_child(ball)
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # one shadow, right below it
	ball.add_child(mi)
	scene.add_child(GameFx.Trail.new(ball, Color(1, 1, 1, 0.4), 0.16, 0.22))
	ball.position = _piets_hand()
	marker = GameFx.spot(scene, 0.55, Color("ffe9a0"), 0.12)
	marker.visible = false
	_shadow = GameFx.shadow(scene, 0.34)
	_focus = _v(court)
	_camera(-1.0)
	host_say("Ich schlag auf!", 2.0)
	hint("Spiel den Ball, wenn er unten an den Armen ist")
	main_button("Baggern!")
	_update_score()
	_serve_in(1.6)


func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, world.map.height_at(p.x, p.y), p.y)


func _update_score() -> void:
	set_score("Du %d : %d Piet" % [me, piet])


func _piets_hand() -> Vector3:
	return (opponent.global_position if opponent else _v(court + Vector2(0, 3.2))) + Vector3(0.0, 1.15, -0.5)


## Piet serves after `secs`.
func _serve_in(secs: float) -> void:
	state = "wait"
	later(secs, func() -> void:
		if state == "wait":
			_swing(opponent, 1.1)
			_to_player())


func _to_player() -> void:
	var land := court + Vector2(rng.randf_range(-2.8, 2.8), -rng.randf_range(2.1, 3.7))
	_fly(land, 0.0, 2.7 + rng.randf() * 0.5, 1.95 / pace)
	state = "in"
	marker.position = _v(land) + Vector3(0, 0.03, 0)
	marker.visible = true
	Sound.play("thunk", ball.position, -6.0, 1.7)


## The ball sets out for `land`, to `up` metres above it.
func _fly(land: Vector2, up: float, apex: float, secs: float) -> void:
	_from = ball.position
	_to = _v(land) + Vector3(0, BALL_R + up, 0)
	_apex = apex
	_dur = secs
	_t = 0.0
	_spin = Vector3(rng.randf_range(-5.0, 5.0), 0, (6.0 if _to.z > _from.z else -6.0))


## The ball at flight time `at` (an arc from _from to _to with its top `_apex` above the line).
func ball_at(at: float) -> Vector3:
	var k := clampf(at / _dur, 0.0, 1.0)
	return _from.lerp(_to, k) + Vector3(0, _apex * 4.0 * k * (1.0 - k), 0)


func _ball_height(at: float) -> float:
	return ball_at(at).y - _v(Vector2(_to.x, _to.z)).y


## A swing now would reach the ball: it is on its way down, near enough.
func in_reach() -> bool:
	if state != "in" or _t / _dur <= 0.5:
		return false
	var h := _ball_height(_t)
	return h >= REACH.x and h <= REACH.y


func _process(delta: float) -> void:
	if not active:
		return
	_busy = maxf(0.0, _busy - delta)
	for a: Actor in _hits:
		_hits[a][0] += delta
	match state:
		"wait":
			ball.position = _piets_hand()
		"in", "out":
			_t += delta
			ball.position = ball_at(_t)
			ball.rotate_x(_spin.z * delta)
			ball.rotate_z(_spin.x * delta)
			if state == "in" and _t >= _dur:
				_down()
				_point(false)
			elif state == "out" and _t >= _dur:
				_piet_plays()
		"point", "done":      # it rolls out in the sand
			ball.position += _bounce * delta
			_bounce.y -= 9.8 * delta
			var g := world.map.height_at(ball.position.x, ball.position.z) + BALL_R
			if ball.position.y < g:
				ball.position.y = g
				_bounce = Vector3(_bounce.x * 0.55, absf(_bounce.y) * 0.35 if absf(_bounce.y) > 0.8 else 0.0, _bounce.z * 0.55)
			ball.rotate_x(_bounce.z * delta * 4.0)
	_player(delta)
	if opponent:
		_piet(delta)
	var p := ball.position
	var ground := world.map.height_at(p.x, p.z)
	_shadow.global_position = Vector3(p.x, ground + 0.025, p.z)
	var high := clampf((p.y - ground) / 4.0, 0.0, 1.0)
	_shadow.scale = Vector3.ONE * lerpf(0.34, 0.62, high)
	(_shadow.material_override as ShaderMaterial).set_shader_parameter("colour", Color(0.05, 0.05, 0.08, lerpf(0.55, 0.2, high)))
	_camera(delta)


## From the side line, near and low; it follows the play to the side where the ball goes.
func _camera(delta: float) -> void:
	var want := _v(court) + Vector3(0, 1.25, 0)
	if state == "in":
		want += Vector3(_to.x - court.x, 0, _to.z - court.y) * Vector3(0.3, 0, 0.62) * smoothstep(0.1, 0.6, _t / _dur)
	elif state == "out":
		want += Vector3(0, 0, (_to.z - court.y) * 0.22 * smoothstep(0.2, 0.8, _t / _dur))
	_focus = want if delta < 0.0 else _focus.lerp(want, 1.0 - exp(-delta * 4.2))
	look(_focus + Vector3(6.9, 1.35, -2.3), _focus)
	if delta < 0.0:
		zoom(48.0)


func _runs(who: Actor, to: Vector3, delta: float, fast := RUN) -> float:
	var p := who.global_position
	var step := Vector3(to.x - p.x, 0, to.z - p.z)
	var left := step.length()
	if left > 0.04:
		var mv := step.normalized() * minf(left, fast * delta)
		p += mv
		who.global_position = Vector3(p.x, world.map.walk_height(p.x, p.z), p.z)
		who.velocity = mv / maxf(delta, 0.001)
	else:
		who.velocity = Vector3.ZERO
	return left


## The arms: waiting low for the ball, or in a swing `h` metres high.
func _arms(who: Actor, dir: float, ready: float) -> void:
	var o := who.global_position
	var f := Vector3(0, 0, dir)
	var side := Vector3(-dir, 0, 0) * -0.045
	var y := lerpf(0.72, ARMS - 0.14, ready)
	var ahead := 0.5
	var crouch := 0.26 * ready
	var bend := 0.35 * ready
	if _hits.has(who) and float(_hits[who][0]) < 0.42:
		var k := sin(clampf(float(_hits[who][0]) / 0.42, 0.0, 1.0) * PI)
		var h: float = _hits[who][1]
		y = lerpf(y, h + 0.12, k)
		ahead = lerpf(0.5, 0.34 if h > 1.5 else 0.6, k)
		crouch = lerpf(crouch, 0.34 if h < 0.7 else 0.0, k)
		bend = lerpf(bend, 0.7 if h < 0.7 else -0.05, k)
		ready = maxf(ready, k)
	if ready <= 0.02:
		who.puppet = {}
		return
	var hands := o + f * ahead + Vector3(0, y, 0)
	who.puppet = {"crouch": crouch, "bend": bend, "head": -0.25 * ready, "l": hands + side, "r": hands - side,
		"elbow_l": Vector3(0.5, -1.0, 0.1), "elbow_r": Vector3(0.5, -1.0, 0.1), "stride": 0.12}


func _player(delta: float) -> void:
	var to := _v(court + Vector2(0, -2.9))
	if state == "in":
		to = Vector3(_to.x, 0, _to.z - 0.5)
	elif state in ["point", "done"]:
		to = actor.global_position
	var left := _runs(actor, to, delta)
	actor.face(Vector3(actor.global_position.x, 0, NET_Z), true)
	var ready := 0.0
	if state == "in" and left < 0.25:
		ready = smoothstep(0.35, 0.75, _t / _dur)
	_arms(actor, 1.0, ready if state != "wait" else 0.25)
	if state == "point" or state == "done":
		actor.puppet = {}


func _piet(delta: float) -> void:
	var to := _v(court + Vector2(0, 3.0))
	var fast := RUN
	if state == "out":
		to = Vector3(_to.x, 0, _to.z + 0.5)
		if _piet_misses:      # he starts too late
			fast = 0.0 if _t < _dur * 0.55 else RUN * 1.1
	elif state in ["point", "done"]:
		to = opponent.global_position
	var left := _runs(opponent, to, delta, fast)
	opponent.face(Vector3(opponent.global_position.x, 0, NET_Z - 0.1), true)
	_arms(opponent, -1.0, smoothstep(0.4, 0.8, _t / _dur) if state == "out" and left < 0.3 else 0.0)
	if state == "point" or state == "done":
		opponent.puppet = {}


func _swing(who: Actor, h: float) -> void:
	if who:
		_hits[who] = [0.0, h]


func act() -> void:
	bump()


## "Baggern!": while the ball is in reach it goes back over the net; earlier it is a swing into the air, and the arms
## need a moment; while it is still on Piet's side nothing happens.
func bump() -> void:
	if not active or state != "in" or _busy > 0.0:
		return
	if _t / _dur < 0.4:
		remind()
		return
	var h := _ball_height(_t)
	if not in_reach():
		_swing(actor, 1.9)
		_busy = RECOVER
		Sound.play("whoosh", null, -8.0)
		pop("Zu früh", actor.global_position + Vector3(0, 2.3, 0), UiTheme.CREAM, 36)
		return
	_swing(actor, h)
	_busy = 0.3
	clean = h >= CLEAN.x and h <= CLEAN.y
	_rally += 1
	learned()
	Sound.play("thunk", ball.position, 0.0, 1.5 if clean else 1.25)
	if clean:
		GameFx.burst(scene, "star", ball.position, Vector3(0, 1, 0.6), 0.8)
		pop("Sauber!", ball.position + Vector3(0, 0.5, 0), UiTheme.GOLD, 44)
	else:
		pop("Gerade noch!", ball.position + Vector3(0, 0.5, 0), UiTheme.CREAM, 36)
	GameFx.burst(scene, "sand", actor.global_position + Vector3(0, 0.05, 0), Vector3.UP, 0.6)
	_to_piet()


## A clean ball flies flat and fast into a corner, any other high and slowly to where Piet stands.
func _to_piet() -> void:
	marker.visible = false
	state = "out"
	var odds := clampf((0.34 if clean else 0.07) + 0.07 * (_rally - 1), 0.0, 0.75)
	_piet_misses = rng.randf() < odds
	var p := opponent.global_position if opponent else _v(court + Vector2(0, 3.0))
	var x := court.x + rng.randf_range(1.6, 2.9) * (-1.0 if p.x > court.x or p.x == court.x and rng.randf() < 0.5 else 1.0) if clean else p.x + rng.randf_range(-0.8, 0.8)
	var land := Vector2(x, court.y + rng.randf_range(2.2, 3.7))
	_fly(land, 0.0 if _piet_misses else ARMS - BALL_R, 2.4 if clean else 3.7, (1.15 if clean else 1.75) / pace)


func _piet_plays() -> void:
	if _piet_misses:
		_down()
		_point(true)
		return
	_swing(opponent, ARMS)
	_to_player()


## The ball hits the sand.
func _down() -> void:
	var at := Vector3(_to.x, _to.y - BALL_R, _to.z)
	var way := (_to - _from) / maxf(_dur, 0.1)
	_bounce = Vector3(way.x * 0.5, 2.2, way.z * 0.5)
	Sound.play("sand", at, 3.0, 0.8)
	GameFx.burst(scene, "sand", at, Vector3.UP, 1.5)


func _point(mine: bool) -> void:
	state = "point"
	marker.visible = false
	_rally = 0
	if mine:
		me += 1
		Sound.play("coin", ball.position)
		crowd(true, _v(court), 14.0)
		actor.play_anim("cheer", 1.2)
	else:
		piet += 1
		Sound.play("click", ball.position)
		if opponent:
			opponent.play_anim("cheer", 1.0)
		host_say(["Punkt für mich!", "Hab ich!", "Nächstes Mal!"][piet % 3], 1.4)
		remind()
	pop("Punkt für dich!" if mine else "Punkt für Piet", _to + Vector3(0, 1.2, 0), UiTheme.GOLD if mine else UiTheme.CREAM, 48)
	_update_score()
	if me >= WIN or piet >= WIN:
		_finish()
	else:
		var s := session
		get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
			if still_running(s) and state == "point":
				_serve_in(1.2))


func _finish() -> void:
	state = "done"
	var won := me >= WIN
	if won:
		GameState.add_stat("volleyball_wins")
	end_after(1.8, {"won": won, "money": 200 if won else 0, "joy": 22.0 if won else 12.0,
		"text": "%d : %d.\n\nPiet: „%s“" % [me, piet, "Respekt! Der Shake geht auf mich. Also, fast." if won else "Gutes Spiel! Revanche, wann du willst."]})


func cleanup() -> void:
	ball = null
	marker = null
	for a: Actor in [actor, opponent]:
		if a:
			a.puppet = {}
			a.velocity = Vector3.ZERO
			a.custom_motion = false
			a.anim = "idle"
	go_home()


## White, blue and yellow panels.
static func _ball_mesh() -> Mesh:
	return NatureModels.cached("beach_ball_volley", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		var cols := [Color("fdfdf8"), Color("2f7fd0"), Color("ffd23a")]
		var n := 24
		var m := 14
		for i in n:
			for k in m:
				var q := []
				for e: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
					var a := TAU * e.x / n
					var b := PI * e.y / m - PI * 0.5
					q.append(Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)))
				var c: Color = cols[int((i + absf(k - m * 0.5) * 0.9) / 4.0) % 3]
				if (i + int(absf(k - m * 0.5) * 0.9)) % 4 == 0:
					c = c.darkened(0.14)      # seams
				kit.quad_n(q[1] * BALL_R, q[0] * BALL_R, q[3] * BALL_R, q[2] * BALL_R, q[1], q[0], q[3], q[2], c)
		return kit.commit())
