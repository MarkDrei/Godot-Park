class_name DuckFishing
extends BoothGame
## Entenangeln with Enten-Erna: rubber ducks swim round a tub of water. The hook hangs over it on a rod, its shadow on
## the water shows where it will go in; press and it dips down for a moment, and a duck whose ring is just there
## hangs on it. Under every duck stands how many tickets it brings. Five tries. Once in a while a glitter
## duck swims along (fifteen tickets).

const TRIES := 5
const COUNT := 8
const R := Vector2(1.3, 0.56)     # the ducks' round
const POOL := Vector2(1.75, 0.92) # the tub
const WATER := 1.16               # its water (y in the booth)
const HIGH := 0.5                # how high the hook hangs over it
const DIP := 0.24                 # seconds down
const CATCH := 0.13               # so near to the ring it catches
const MID := -0.05                # the tub's middle (z in the booth)

var ducks: Array[Node3D] = []
var values: Array[int] = []
var tries := TRIES
var caught := 0
var golden := -1
var aim := GameAim.new()          # x, z: where the rod holds the hook
var state := "wait"               # wait, dip, up, lift
var _angle := 0.0
var _t := 0.0
var _state_t := 0.0
var _hook: Node3D
var _line: MeshInstance3D
var _rod: MeshInstance3D
var _shadow: MeshInstance3D
var _lift := -1                   # the duck on the hook
var _hook_y := HIGH
var _pips: Array[int] = []
var _swing := 0.0


func _init() -> void:
	title = "Entenangeln"
	host_id = "erna"
	booth = "ducks"
	cost = 100


func describe() -> String:
	return "Angel dir Gummienten: Unter jeder steht, wie viele Tickets sie bringt. Fünf Versuche, 1 € bei Enten-Erna im Westpark."


func camera() -> Array:
	return [lp(0, 2.5, 2.2), lp(0, 1.22, -0.02), 45.0]


func booth_begin() -> void:
	ducks.clear()
	values.clear()
	_tub()
	golden = rng.randi() % COUNT if rng.randf() < 0.08 else -1
	for i in COUNT:
		var gold := i == golden
		var d := Node3D.new()
		scene.add_child(d)
		var mi := MeshInstance3D.new()
		mi.mesh = _duck_mesh(gold, i)
		d.add_child(mi)
		ducks.append(d)
		values.append(15 if gold else [1, 1, 2, 2, 3, 3, 4, 5][rng.randi() % 8])
	_hook = Node3D.new()
	scene.add_child(_hook)
	var hk := MeshKit.new()
	hk.use("lacquer", 0.1)
	hk.smooth = true
	for k in 10:      # a big brass hook
		var a0 := -PI * 0.1 - PI * 1.15 * k / 10.0
		var a1 := -PI * 0.1 - PI * 1.15 * (k + 1) / 10.0
		hk.rod(Vector3(cos(a0) * 0.045, 0.045 + sin(a0) * 0.045, 0), Vector3(cos(a1) * 0.045, 0.045 + sin(a1) * 0.045, 0), 0.009, 0.009, 7, Color("e8c050"), false)
	hk.rod(Vector3(0.045, 0.04, 0), Vector3(0.0, 0.17, 0), 0.009, 0.007, 7, Color("e8c050"))
	hk.sphere(Vector3(0, 0.19, 0), Vector3(0.03, 0.035, 0.03), Color("e8442e"), 7, 12)
	var hm := MeshInstance3D.new()
	hm.mesh = hk.commit()
	_hook.add_child(hm)
	var lk := MeshKit.new()
	lk.rod(Vector3.ZERO, Vector3(0, 1, 0), 0.004, 0.004, 5, Color("fff6dc"), false)
	_line = add_prop(lk.commit(), Vector3.ZERO)
	var rk := MeshKit.new()
	rk.smooth = true
	rk.rod(Vector3.ZERO, Vector3(0, 0, -1), 0.013, 0.005, 9, Color("c99a5e"))
	rk.rod(Vector3(0, 0, 0.05), Vector3(0, 0, -0.12), 0.02, 0.018, 10, Color("8a3a2a"))
	_rod = add_prop(rk.commit(), Vector3.ZERO)
	_shadow = GameFx.shadow(scene, 0.11)
	tries = TRIES
	caught = 0
	_lift = -1
	_angle = rng.randf() * TAU
	_t = 0.0
	state = "wait"
	_hook_y = HIGH
	_pips.assign([0, 0, 0, 0, 0])
	aim.at = Vector2(0, -0.55)
	aim.limits = Rect2(-1.45, -0.62, 2.9, 1.24)
	aim.per_px = 0.0026
	aim.mouse_px = 0.0026
	aim.middle = Vector2(0.5, 0.55)
	aim.key_speed = 1.0
	hint("Der Haken fängt den Ring auf dem Kopf")
	main_button("Eintauchen")
	host_say("Jede Ente gewinnt. Fast jede.")
	set_pips(_pips)
	show_tickets()
	_draw()


## An oval tub of water with a painted rim.
func _tub() -> void:
	var kit := MeshKit.new()
	var n := 36
	kit.use("lacquer")
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(cos(a) * POOL.x, 0, sin(a) * POOL.y)
		var q := Vector3(cos(b) * POOL.x, 0, sin(b) * POOL.y)
		var np := Vector3(cos(a) / POOL.x, 0, sin(a) / POOL.y).normalized()
		var nq := Vector3(cos(b) / POOL.x, 0, sin(b) / POOL.y).normalized()
		var col := Color("2f7fd8") if i % 4 < 2 else Color("fff6dc")
		var h := Vector3(0, WATER + 0.1, 0)
		kit.quad_n(q, p, p + h, q + h, nq, np, np, nq, col)
		kit.quad_n(p * 0.95 + h, p * 0.95 + Vector3(0, WATER - 0.25, 0), q * 0.95 + Vector3(0, WATER - 0.25, 0), q * 0.95 + h, -np, -np, -nq, -nq, Color("7fc8e8"))
	kit.smooth = true
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		kit.rod(Vector3(cos(a) * POOL.x * 0.975, WATER + 0.1, sin(a) * POOL.y * 0.975), Vector3(cos(b) * POOL.x * 0.975, WATER + 0.1, sin(b) * POOL.y * 0.975), 0.05, 0.05, 9, Color("f2c230"), false)
	kit.smooth = false
	add_prop(kit.commit(), lp(0, 0, MID))
	var wk := MeshKit.new()
	wk.use("water")
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		wk.tri(Vector3.ZERO, Vector3(cos(b) * POOL.x * 0.96, 0, sin(b) * POOL.y * 0.96), Vector3(cos(a) * POOL.x * 0.96, 0, sin(a) * POOL.y * 0.96), Color("3fb0dc"))
	var water := add_prop(wk.commit(), lp(0, WATER, MID))
	water.material_override = _water()
	# Water lilies and an island in the middle.
	var ik := MeshKit.new()
	ik.use("nosnow")
	ik.smooth = true
	ik.sphere(Vector3.ZERO, Vector3(0.34, 0.12, 0.17), Color("e8cf8a"), 7, 16)
	ik.rod(Vector3(0.02, 0.05, 0), Vector3(0.08, 0.26, 0), 0.026, 0.018, 8, Color("a8743c"))
	for k in 7:
		var a := TAU * k / 7
		var tip := Vector3(0.08 + cos(a) * 0.2, 0.2, sin(a) * 0.17)
		var top := Vector3(0.08, 0.27, 0)
		var one := top + Vector3(cos(a + 0.3) * 0.11, 0.03, sin(a + 0.3) * 0.09)
		var two := top + Vector3(cos(a - 0.3) * 0.11, 0.03, sin(a - 0.3) * 0.09)
		ik.quad(top, one, tip, two, Color("3fa050"))
		ik.quad(two, tip, one, top, Color("2f8040"))
	add_prop(ik.commit(), lp(0, WATER - 0.02, MID))


## Clear, light water that ripples: the pond's shader is far too deep and dark for a tub.
func _water() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz * 1.7;
	float a = texture(noise_tex, p * 0.55 + vec2(TIME * 0.03, TIME * 0.021)).r;
	float b = texture(noise_tex, p * 0.8 - vec2(TIME * 0.027, TIME * 0.034)).g;
	float net = 1.0 - smoothstep(0.0, 0.09, abs(a - b));
	vec3 n = normalize(vec3((a - 0.5) * 0.35, 1.0, (b - 0.5) * 0.35));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - w);
	float f = pow(1.0 - max(dot(n, eye), 0.0), 3.0);
	vec3 c = mix(vec3(0.06, 0.42, 0.62), vec3(0.16, 0.66, 0.82), a) + vec3(0.5, 0.62, 0.62) * net * 0.45 + sky_env(reflect(-eye, n)) * f * 0.5;
	ALBEDO = to_srgb(tone(c));
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## A rubber duck (origin on its waterline) with a big ring on its head.
func _duck_mesh(gold: bool, i: int) -> Mesh:
	var kit := MeshKit.new()
	kit.smooth = true
	var col: Color = Color("ffd84a") if gold else [Color("ffd02a"), Color("ffc21a"), Color("ff9ac0"), Color("ffd02a"), Color("8ad0f0"), Color("ffd02a"), Color("a8e070"), Color("ffc21a")][i % 8]
	kit.use("glow" if gold else "car")
	kit.sphere(Vector3(0, 0.05, 0), Vector3(0.14, 0.1, 0.18), col, 12, 20)
	kit.sphere(Vector3(0, 0.1, -0.15), Vector3(0.05, 0.05, 0.07), col, 8, 12)
	kit.sphere(Vector3(0, 0.2, 0.09), Vector3(0.09, 0.088, 0.09), col, 12, 18)
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(0.115 * s, 0.08, -0.02), Vector3(0.045, 0.05, 0.1), col.darkened(0.06), 8, 12)
	kit.use("nosnow")
	kit.sphere(Vector3(0, 0.185, 0.185), Vector3(0.045, 0.017, 0.05), Color("f07a1a"), 6, 12)
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(0.042 * s, 0.225, 0.158), Vector3(0.018, 0.022, 0.014), Color("1a1a1e"), 6, 10)
		kit.sphere(Vector3(0.046 * s, 0.232, 0.17), Vector3(0.006, 0.007, 0.004), Color("ffffff"), 4, 6)
	kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.335, 0.08)))
	kit.torus(Vector3.ZERO, 0.05, 0.011, 20, 7, Color("d8dce0"))
	kit.pop()
	return kit.commit()


## Where duck i swims `secs` from now (on the water), and which way it faces.
func duck_at(i: int, secs := 0.0) -> Array:
	var a := _angle + _speed() * secs + TAU * i / COUNT
	var p := lp(cos(a) * R.x, WATER, MID + sin(a) * R.y)
	var d := right() * -sin(a) * R.x + fwd() * cos(a) * R.y
	return [p, atan2(d.x, d.z)]


## The place of its ring.
func ring_of(i: int, secs := 0.0) -> Vector3:
	var q := duck_at(i, secs)
	return (q[0] as Vector3) + Vector3(sin(q[1]), 0, cos(q[1])) * 0.08


func _speed() -> float:
	return pace * (0.42 + (TRIES - tries) * 0.06)


func hook_at() -> Vector3:
	return lp(aim.at.x, WATER, MID - aim.at.y)


## The duck whose ring is where the hook goes in, or -1.
func duck_under_hook(secs := 0.0) -> int:
	var h := hook_at()
	for i in ducks.size():
		if not ducks[i].visible or i == _lift:
			continue
		var p := ring_of(i, secs)
		if Vector2(p.x - h.x, p.z - h.z).length() < CATCH:
			return i
	return -1


func act() -> void:
	if state != "wait" or tries <= 0:
		return
	tries -= 1
	state = "dip"
	_state_t = 0.0
	Sound.play("whoosh", null, -14.0, 1.3)


func game_input(event: InputEvent) -> void:
	if state == "wait":
		aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_state_t += delta
	_angle += delta * _speed()
	if state == "wait":
		aim.tick(delta)
	match state:
		"wait":
			_hook_y = lerpf(_hook_y, HIGH + 0.02 * sin(_t * 2.0), 1.0 - exp(-delta * 8.0))
		"dip":
			_hook_y = lerpf(HIGH, 0.27, smoothstep(0.0, 1.0, _state_t / DIP))
			if _state_t >= DIP:
				_try_catch()
		"up":
			_hook_y = lerpf(_hook_y, HIGH, 1.0 - exp(-delta * 7.0))
			if _state_t > 0.45:
				_next()
		"lift":
			_hook_y = lerpf(_hook_y, 0.95, 1.0 - exp(-delta * 5.0))
			if _state_t > 1.5:
				ducks[_lift].visible = false
				_lift = -1
				_next()
	for i in ducks.size():
		if i == _lift:
			continue
		var q := duck_at(i)
		ducks[i].transform = Transform3D(Basis(Vector3.UP, q[1]) * Basis(Vector3.BACK, 0.07 * sin(_t * 3.0 + i)), (q[0] as Vector3) + Vector3.UP * sin(_t * 2.6 + i * 1.7) * 0.012)
	_draw()


func _draw() -> void:
	var h := hook_at() + Vector3(0, _hook_y, 0)
	_hook.global_transform = Transform3D(basis(), h)
	var tip := lp(aim.at.x * 0.75 + 0.1, WATER + 1.25, MID + 0.05)
	var line := tip - (h + Vector3(0, 0.2, 0))
	_line.global_transform = Transform3D(Basis(Vector3.RIGHT, line, Vector3.BACK), h + Vector3(0, 0.2, 0))
	var butt := lp(aim.at.x * 0.3 + 1.05, WATER + 0.55, 2.0)
	_rod.global_transform = Transform3D(Basis.looking_at((tip - butt).normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, tip.distance_to(butt))), butt)
	_shadow.global_position = hook_at() + Vector3(0, 0.012, 0)
	_shadow.visible = state != "lift"
	if _lift >= 0:
		# It swings on the hook and shows its underside.
		var k := minf(_state_t / 0.5, 1.0)
		ducks[_lift].global_transform = Transform3D(basis() * Basis(Vector3.RIGHT, -1.15 * k) * Basis(Vector3.BACK, 0.25 * sin(_t * 6.0) * (1.0 - k * 0.6)), h - basis() * Basis(Vector3.RIGHT, -1.15 * k) * Vector3(0, 0.335, 0.08))


func _try_catch() -> void:
	var i := duck_under_hook()
	var at := hook_at()
	var n := TRIES - 1 - tries
	_state_t = 0.0
	GameFx.burst(world, "water", at + Vector3(0, 0.02, 0), Vector3.UP, 0.8, Color(0, 0, 0, 0), 0.6)
	GameFx.ripple(scene, at + Vector3(0, 0.014, 0), 0.4, Color(1, 1, 1, 0.8), 0.7)
	Sound.play("plop", null, -2.0)
	if i >= 0:
		_lift = i
		state = "lift"
		caught += 1
		learned()
		Sound.play("quack", null, -2.0)
		_number(i)
		_pips[n] = GameHud.Pips.PERFECT if values[i] >= 4 else GameHud.Pips.HIT
		var worth := values[i]
		later(0.55, func() -> void:
			win_tickets(worth, hook_at() + Vector3(0.35, 0.95, 0), worth >= 4)
			if i == golden:
				GameFx.burst(world, "confetti", hook_at() + Vector3(0, 1.0, 0), Vector3.UP, 1.0, Color(0, 0, 0, 0), 0.6)
				host_say("Die Glitzerente! Fünfzehn Tickets!", 3.0)
			else:
				host_say("Eine %d! Gut geangelt!" % worth, 2.0))
	else:
		state = "up"
		_pips[n] = GameHud.Pips.MISS
		host_say(["Daneben – die Enten sind schnell!", "Fast!", "Geduld, Geduld."][rng.randi() % 3], 2.0)
		if n == 1 and caught == 0:
			remind()
	set_pips(_pips)


## The number on its bottom.
func _number(i: int) -> void:
	var l := Label3D.new()
	l.text = str(values[i])
	l.font_size = 120
	l.pixel_size = 0.0013
	l.outline_size = 16
	l.modulate = Color("c8281e")
	l.outline_modulate = Color("fff6dc")
	l.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, 0.0), Vector3(0, -0.052, 0))
	ducks[i].add_child(l)


func _next() -> void:
	if tries > 0:
		state = "wait"
		return
	state = "done"
	finish_round("%d Ente%s geangelt." % [caught, "" if caught == 1 else "n"] if caught > 0 else "Keine Ente erwischt. Die Enten winken zum Abschied.", caught >= 2, 0.6)


func booth_end() -> void:
	ducks.clear()
