class_name WhackAMole
extends BoothGame
## Hau den Maulwurf with Maulwurf-Moritz: 30 seconds, six molehills, moles pop up and duck away again ever faster. Tap
## one (or the keys 1–6, like the number pad) and the mallet comes down on it: it sees stars. Very rarely the
## golden mole shows up (five points).

const ROUND := 30.0
const HOLES := 6
## Two rows of three like on the number pad: 4 5 6 at the back, 1 2 3 at the front.
const KEYS := [KEY_4, KEY_5, KEY_6, KEY_1, KEY_2, KEY_3]
const PAD_KEYS := [KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_1, KEY_KP_2, KEY_KP_3]
const BOARD_Y := 1.12             # top of the board right behind the counter
const DEEP := 0.5                 # how far down they hide

var moles: Array[MeshInstance3D] = []
var score := 0
var pick := GamePick.new()
var _up: Array[float] = []        # seconds a mole stays up (0 = down)
var _rise: Array[float] = []      # 0 hidden … 1 right up
var _dizzy: Array[float] = []     # seconds since it was hit
var _gold: Array[bool] = []
var _left := ROUND
var _spawn := 0.5
var _mallet: MeshInstance3D
var _mark: MeshInstance3D
var _at := 0                      # the hole the mallet is over
var _blow := 1.0                  # 0 … 1 while it comes down
var _missed := 0
var _brown: Mesh
var _golden: Mesh
var _t := 0.0


func _init() -> void:
	title = "Hau den Maulwurf"
	host_id = "moritz"
	booth = "moles"
	cost = 100
	tap_anywhere = false


func describe() -> String:
	return "30 Sekunden, sechs Löcher: Hau die Maulwürfe, bevor sie wieder abtauchen. Ein Ticket für zwei Treffer. 1 € bei Maulwurf-Moritz im Westpark."


func goal_done() -> bool:
	return GameState.stat("moles_best") >= 20


## Hole i on the board: the back row stands on a step, offset by half a hole, so every mole
## is seen between the front ones.
func hole(i: int) -> Vector3:
	var back := i < 3
	return lp(-0.86 + (i % 3) * 0.86 + (0.22 if back else -0.22), BOARD_Y + (0.2 if back else 0.0), 0.22 if back else 0.86)


func camera() -> Array:
	return [lp(0, 2.38, 2.22), lp(0, 1.27, 0.52), 47.0]


func booth_begin() -> void:
	moles.clear()
	_up.clear()
	_rise.clear()
	_dizzy.clear()
	_gold.clear()
	pick = GamePick.new()
	pick.reach = 120.0
	_brown = _mole_mesh(false)
	_golden = _mole_mesh(true)
	_lawn()
	for i in HOLES:
		var hill := MeshKit.new()
		hill.use("nosnow")
		hill.smooth = true
		for k in 16:      # a ring of crumbly earth round the hole
			var a := TAU * k / 16
			hill.sphere(Vector3(cos(a) * 0.235, 0.015, sin(a) * 0.2), Vector3(0.075, 0.05 + 0.014 * (k % 3), 0.07), [Color("6b4526"), Color("7d5430"), Color("5a381e")][k % 3], 5, 8)
		hill.smooth = false
		hill.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.85)), Vector3(0, 0.012, 0)))
		hill.disc(Vector3.ZERO, 0.225, 20, Color("1c120a"))
		hill.pop()
		add_prop(hill.commit(), hole(i))
		var m := add_prop(_brown, hole(i) - Vector3.UP * DEEP)
		m.visible = false
		moles.append(m)
		_up.append(0.0)
		_rise.append(0.0)
		_dizzy.append(-1.0)
		_gold.append(false)
	_mallet = add_prop(_mallet_mesh(), Vector3.ZERO)
	_mark = GameFx.spot(scene, 0.33, Color("ffd76a"), 0.1)
	_mark.visible = false
	score = 0
	_missed = 0
	_left = ROUND
	_spawn = 0.7
	_at = 4
	_blow = 1.0
	_t = 0.0
	hud.aside = true      # the back row is right below the panel
	hint("Tippe die Maulwürfe an" if Controls.touch_mode else "Klicke die Maulwürfe an")
	host_say("Die sind heute schnell, die Burschen!")
	_update_score()


func _update_score() -> void:
	set_score("%d erwischt" % score)


## Two steps of lawn with a wooden edge, daisies between the hills.
func _lawn() -> void:
	var kit := MeshKit.new()
	kit.use("boards")
	kit.box(Vector3(0, BOARD_Y * 0.5 - 0.01, 0.86), Vector3(3.1, BOARD_Y - 0.02, 0.66), Color("e0923a"))
	kit.box(Vector3(0, (BOARD_Y + 0.2) * 0.5 - 0.01, 0.2), Vector3(3.1, BOARD_Y + 0.18, 0.68), Color("e0923a"))
	kit.use("nosnow")
	kit.box(Vector3(0, BOARD_Y - 0.01, 0.86), Vector3(3.04, 0.03, 0.66), Color("6fb83f"))
	kit.box(Vector3(0, BOARD_Y + 0.19, 0.2), Vector3(3.04, 0.03, 0.68), Color("63a838"))
	kit.smooth = true
	kit.rod(Vector3(-1.56, BOARD_Y + 0.02, 1.2), Vector3(1.56, BOARD_Y + 0.02, 1.2), 0.035, 0.035, 10, Color("fff2d0"))
	kit.rod(Vector3(-1.56, BOARD_Y + 0.22, 0.54), Vector3(1.56, BOARD_Y + 0.22, 0.54), 0.035, 0.035, 10, Color("fff2d0"))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for k in 90:
		var back := k % 2 == 0
		var p := Vector3(r.randf_range(-1.48, 1.48), BOARD_Y + (0.2 if back else 0.0), r.randf_range(-0.08, 0.48) if back else r.randf_range(0.6, 1.12))
		var near := false
		for i in HOLES:
			var h := local(hole(i))
			near = near or Vector2(h.x - p.x, h.z - p.z).length() < 0.33
		if near:
			continue
		if k % 5 == 0:
			for f in 6:
				var a := TAU * f / 6
				kit.sphere(p + Vector3(cos(a) * 0.022, 0.045, sin(a) * 0.022), Vector3(0.015, 0.006, 0.015), Color("ffffff"), 3, 6)
			kit.sphere(p + Vector3(0, 0.05, 0), Vector3(0.014, 0.01, 0.014), Color("ffd030"), 4, 7)
		else:
			for f in 3:
				var a := r.randf() * TAU
				kit.rod(p, p + Vector3(cos(a) * 0.03, r.randf_range(0.05, 0.09), sin(a) * 0.03), 0.006, 0.001, 4, Color("4f9a2f") if f else Color("86cc52"))
	add_prop(kit.commit(), lp(0, 0, 0))


## A cheerful mole (origin at the hole, looking at the player): velvet fur, a pink snout, big paws, whiskers.
func _mole_mesh(gold: bool) -> Mesh:
	return NatureModels.cached("whack_mole_%s" % gold, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.use("nosnow")
		var fur := Color("f0c030") if gold else Color("5d4a48")
		var belly := Color("ffe28a") if gold else Color("8a7470")
		kit.lathe(PackedVector2Array([Vector2(0.17, -0.25), Vector2(0.18, -0.05), Vector2(0.178, 0.1), Vector2(0.16, 0.22), Vector2(0.12, 0.32), Vector2(0.06, 0.375), Vector2(0.0, 0.385)]), 26, fur)
		kit.sphere(Vector3(0, 0.04, 0.085), Vector3(0.12, 0.13, 0.105), belly, 12, 18)
		kit.sphere(Vector3(0, 0.225, 0.15), Vector3(0.085, 0.066, 0.09), belly.lightened(0.18), 10, 16)
		kit.sphere(Vector3(0, 0.25, 0.235), Vector3(0.042, 0.034, 0.034), Color("ff8aa8"), 8, 14)
		for s: float in [-1.0, 1.0]:
			kit.sphere(Vector3(0.066 * s, 0.31, 0.118), Vector3(0.036, 0.042, 0.02), Color("ffffff"), 8, 14)
			kit.sphere(Vector3(0.062 * s, 0.306, 0.134), Vector3(0.019, 0.025, 0.012), Color("16161a"), 7, 12)
			kit.sphere(Vector3(0.068 * s, 0.317, 0.145), Vector3(0.0065, 0.0075, 0.004), Color("ffffff"), 4, 7)
			kit.sphere(Vector3(0.15 * s, 0.06, 0.14), Vector3(0.05, 0.032, 0.06), Color("ffa0b4"), 7, 12)
			for f in 3:
				kit.sphere(Vector3((0.125 + f * 0.026) * s, 0.055, 0.195), Vector3(0.012, 0.012, 0.022), Color("fff0e8"), 5, 8)
				kit.rod(Vector3(0.05 * s, 0.22 + 0.012 * f, 0.2), Vector3(0.15 * s, 0.205 + 0.03 * f, 0.2), 0.0025, 0.001, 4, Color("2a2222"))
			kit.sphere(Vector3(0.018 * s, 0.183, 0.215), Vector3(0.017, 0.022, 0.01), Color("ffffff"), 5, 8)
		return kit.commit())


## A big soft mallet, the handle's end at the origin, the head at -Y 0.62, striking towards +Z.
func _mallet_mesh() -> Mesh:
	return NatureModels.cached("whack_mallet", func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		kit.use("nosnow")
		kit.rod(Vector3(0, 0.03, 0), Vector3(0, -0.62, 0), 0.024, 0.024, 10, Color("e8b060"))
		kit.rod(Vector3(0, -0.62, -0.16), Vector3(0, -0.62, 0.16), 0.115, 0.115, 22, Color("e8442e"))
		for z: float in [-0.16, 0.16]:
			kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.62, z)))
			kit.torus(Vector3.ZERO, 0.108, 0.018, 22, 7, Color("fff2d0"))
			kit.pop()
		return kit.commit())


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if _left > 0.0:
		_left -= delta
		show_time(_left, ROUND)
		_spawn -= delta * pace
		var k := 1.0 - maxf(_left, 0.0) / ROUND   # later in the round, faster
		if _spawn <= 0.0:
			_spawn = lerpf(0.8, 0.42, k) * rng.randf_range(0.7, 1.3)
			_pop_up(k)
		if _left <= 0.0:
			_time_up()
	for i in HOLES:
		if _up[i] > 0.0:
			_up[i] -= delta * pace
		var hit := _dizzy[i] >= 0.0
		if hit:
			_dizzy[i] += delta
			if _dizzy[i] > 0.5:
				_dizzy[i] = -1.0
		_rise[i] = move_toward(_rise[i], 1.0 if _up[i] > 0.0 and _left > 0.0 else 0.0, delta * (9.0 if _up[i] > 0.0 else (3.4 if not hit else 5.0)))
		var up := 1.0 - pow(1.0 - _rise[i], 2.0)
		var squash := 1.0 - (0.45 * exp(-maxf(_dizzy[i], 0.0) * 7.0) if hit else 0.0)
		moles[i].visible = _rise[i] > 0.02
		moles[i].transform = Transform3D(basis() * Basis(Vector3.UP, 0.25 * sin(_t * 3.0 + i) if not hit else 0.5 * sin(_t * 26.0)) * Basis.from_scale(Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))), hole(i) - Vector3.UP * DEEP * (1.0 - up))
	_blow = minf(_blow + delta / 0.2, 1.0)
	_draw_mallet(delta)
	_mark.visible = pick.at >= 0 and _left > 0.0
	if _mark.visible:
		_mark.global_position = hole(pick.at) + Vector3(0, 0.07, 0)


func _pop_up(k: float) -> void:
	var free: Array[int] = []
	for i in HOLES:
		if _up[i] <= 0.0 and _rise[i] <= 0.0 and _dizzy[i] < 0.0:
			free.append(i)
	if free.is_empty():
		return
	var i: int = free[rng.randi() % free.size()]
	_up[i] = lerpf(1.25, 0.72, k)
	_gold[i] = rng.randf() < 0.025
	moles[i].mesh = _golden if _gold[i] else _brown
	Sound.play("dig", null, -16.0, 1.8)
	GameFx.burst(world, "earth", hole(i) + Vector3(0, 0.06, 0), Vector3.UP, 0.5, Color("6b4526"), 0.45)


## The mallet waits at the right of the board, out of the moles' way, and comes down where one taps.
func _draw_mallet(delta: float) -> void:
	var down := sin(_blow * PI) if _blow < 1.0 else 0.0
	var h := hole(_at)
	var rest := lerpf(1.15, -0.02, down)            # its turn about the handle's end: up … flat on the hole
	var butt := h + Vector3(0, 0.44 - 0.16 * down, 0) + fwd() * 0.62 + right() * 0.1
	var b := basis() * Basis(Vector3.RIGHT, PI / 2 + rest)
	if _blow >= 1.0:
		butt = hole(4) + right() * 1.32 + fwd() * 0.42 + Vector3(0, 0.34, 0)
		b = basis() * Basis(Vector3.BACK, -0.28) * Basis(Vector3.RIGHT, PI / 2 + 1.0)
	var goal := Transform3D(b, butt)
	var k := 1.0 if _blow < 0.6 else 1.0 - exp(-delta * 10.0)
	_mallet.global_transform = Transform3D(Basis(Quaternion(_mallet.global_basis.orthonormalized()).slerp(Quaternion(goal.basis.orthonormalized()), k)), _mallet.global_position.lerp(goal.origin, k)) if _mallet.global_position != Vector3.ZERO else goal


## Hits hole i: a mole that is up counts.
func whack(i: int) -> void:
	if not active or _left <= 0.0:
		return
	hud.pressed()
	_at = i
	_blow = 0.0
	if _rise[i] > 0.35 and _dizzy[i] < 0.0 and _up[i] > -0.12:
		_up[i] = 0.0
		_dizzy[i] = 0.0
		var points := 5 if _gold[i] else 1
		score += points
		GameState.add_stat("moles_hit", points)
		learned()
		later(0.07, func() -> void:
			Sound.play("bump", null, -1.0, 1.3)
			Sound.play("boing", null, -10.0, 1.5)
			GameFx.burst(world, "star", hole(i) + Vector3(0, 0.36, 0), Vector3.UP, 1.4, Color(0, 0, 0, 0), 0.6)
			kick(0.05))
		pop("+%d" % points, hole(i) + Vector3(0, 0.55, 0), UiTheme.GOLD if points > 1 else UiTheme.CREAM, 70 if points > 1 else 46)
		if _gold[i]:
			GameState.set_stat("golden_mole", 1)
			host_say("Der goldene Maulwurf! Den gibt's fast nie!", 2.5)
			Sound.play("coin", null, 0.0)
	else:
		_missed += 1
		later(0.07, func() -> void:
			Sound.play("dig", null, -2.0)
			GameFx.burst(world, "earth", hole(i) + Vector3(0, 0.05, 0), Vector3.UP, 0.8, Color("6b4526"), 0.5))
	_update_score()


func _time_up() -> void:
	GameState.set_stat_max("moles_best", score)
	if score / 2 > 0:
		win_tickets(score / 2, lp(0, 1.9, 0.6), score >= 20)
	set_score("%d erwischt" % score)
	Sound.play("whistle", null, -8.0)
	finish_round("%d Maulwürfe erwischt!" % score, score >= 15)


func game_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var k := KEYS.find(key.keycode)
		if k < 0:
			k = PAD_KEYS.find(key.keycode)
		if k >= 0:
			whack(k)
			return
	var places := []
	for i in HOLES:
		places.append(hole(i) + Vector3.UP * 0.2)
	var i := pick.feed(event, places, game.camera)
	if i >= 0:
		whack(i)


func booth_end() -> void:
	moles.clear()
