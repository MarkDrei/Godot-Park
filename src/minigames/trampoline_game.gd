class_name TrampolineGame
extends Minigame
## Trampolin-Hüpfen with Robin at the playground (doc/playground.md): 25 seconds. The mat gives way when the feet meet
## it; pressing while they are on it pushes off, the deeper it is just then, the higher it goes. High up, holding tucks
## the body in and turns a somersault; whoever is not upright again when the mat comes lands on their back. Each jump
## scores its height, each somersault a bonus. Beat Robin's points.

const DURATION := 25.0
const MAX_H := 3.1
const MIN_H := 0.45
const GRAVITY := 11.0
const ON_MAT := 0.34             # seconds the feet are on the mat
const DIP := 0.3                 # how deep it gives (metres)
const SALTO_H := 1.35            # so high a somersault is possible
const SPIN := 1.32               # turns per second, tucked in
const SALTO_BONUS := 15

var base := Vector3.ZERO
var h := MIN_H                   # height of the current jump
var t := 0.0                     # seconds since take-off or since the feet met the mat
var state := "air"               # air, mat, flop, done
var points := 0
var jumps := 0
var saltos := 0
var robin_points := 0
var time_left := DURATION
var turned := 0.0                # turns in this jump
var tucked := 0.0
var pushed := -1.0               # how good this push was, -1 before it
var _y := 0.0
var _mat: MeshInstance3D
var _sink := 0.0


func _init() -> void:
	title = "Trampolin mit Robin"
	host_id = "robin"


func describe() -> String:
	return "Auf dem Spielplatz im Stadtpark: Hüpf auf dem Trampolin höher als Robin und dreh Saltos."


func goal_done() -> bool:
	return GameState.stat("trampoline_wins") > 0


func can_start(a: Actor) -> bool:
	return super(a) and world.playground != null and not world.playground.is_busy("jump")


func begin() -> void:
	var pg := world.playground
	pg.stop(actor)
	base = pg.ground(Playground.TRAMPOLINE) + Vector3(0, 0.05, 0)
	actor.custom_motion = true
	actor.global_position = base
	actor.yaw = PI / 2
	pg.busy["jump"] = actor
	h = MIN_H
	t = 0.0
	state = "air"
	points = 0
	jumps = 0
	saltos = 0
	turned = 0.0
	tucked = 0.0
	pushed = -1.0
	robin_points = rng.randi_range(190, 235)
	time_left = DURATION
	var hst := host()
	if hst:
		pg.stop(hst)
		if hst.seat:
			hst.stand_up()
		hst.teleport(base + Vector3(-1.0, -0.05, -2.5))
		hst.face(base + Vector3(0, 0, 1), true)
		host_say("Ich hab %d Punkte geschafft. Das schaffst du nie!" % robin_points, 3.0)
	keep_clear(base, 3.4)
	_scenery()
	look(base + Vector3(1.6, 1.7, 6.2), base + Vector3(0, 1.6, 0))
	zoom(44.0)
	hint("Abspringen, solange die Füße im Tuch sind")
	main_button("Abspringen")
	_update_score()


## The mat as it gives way, and a measuring pole.
func _scenery() -> void:
	var kit := MeshKit.new()
	kit.smooth = true
	var r := PlaygroundModels.TRAMPOLINE_R - 0.2
	var prof := PackedVector2Array()
	for k in 9:
		var u := 1.0 - k / 8.0
		prof.append(Vector2(r * u, -(1.0 - u * u) * (1.0 - u * 0.3)))
	kit.use("nosnow")
	kit.lathe(prof, 32, Color("3a3d46"))
	_mat = put(kit.commit(), Transform3D(Basis(), base + Vector3(0, 0.34, 0)))
	var ring := MeshKit.new()
	ring.smooth = true
	ring.use("nosnow")
	ring.torus(Vector3.ZERO, r + 0.02, 0.05, 36, 8, Color("2f7fd8"))
	for k in 6:
		var a := TAU * k / 6
		ring.rod(Vector3(cos(a) * (r + 0.02), 0, sin(a) * (r + 0.02)), Vector3(cos(a) * (r + 0.16), -0.4, sin(a) * (r + 0.16)), 0.035, 0.035, 8, Color("c9ced6"))
	put(ring.commit(), Transform3D(Basis(), base + Vector3(0, 0.34, 0)))
	var pole := MeshKit.new()
	pole.smooth = true
	for k in 8:
		pole.rod(Vector3(0, k * 0.5, 0), Vector3(0, k * 0.5 + 0.5, 0), 0.05, 0.05, 10, [Color("e8442e"), Color("f7f5ee")][k % 2], false)
	pole.sphere(Vector3(0, 4.0, 0), Vector3(0.1, 0.1, 0.1), Color("f2c230"), 6, 10)
	put(pole.commit(), Transform3D(Basis(), base + Vector3(-1.95, 0.0, -0.5)))
	for k in 3:
		var l := Label3D.new()
		l.text = "%d m" % (k + 1)
		l.font_size = 64
		l.pixel_size = 0.0045
		l.outline_size = 14
		l.modulate = Color("fff6dc")
		scene.add_child(l)
		l.global_position = base + Vector3(-2.35, 0.34 + 1.0 + k, -0.45)


func _update_score() -> void:
	set_score("%d Punkte · Robin %d" % [points, robin_points])


## Seconds from take-off to the mat again.
func air_time() -> float:
	return 2.0 * sqrt(2.0 * h / GRAVITY)


func act() -> void:
	if state == "mat" and pushed < 0.0:
		# Best when the mat is at its deepest.
		pushed = 1.0 - clampf(absf(t / ON_MAT - 0.5) * 1.5, 0.0, 0.7)
		Sound.play("boing", base, -4.0 + 4.0 * pushed, 0.9 + 0.25 * h / MAX_H)
		if pushed > 0.55:
			learned()


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	if state != "done":
		time_left -= delta
		show_time(time_left, DURATION)
	match state:
		"air", "done":
			var up := sqrt(2.0 * GRAVITY * h)
			_y = maxf(0.0, up * t - 0.5 * GRAVITY * t * t)
			var tuck := holding and h >= SALTO_H and t > 0.12 and state == "air"
			tucked = move_toward(tucked, 1.0 if tuck else 0.0, delta * 9.0)
			if tuck:
				turned += SPIN * delta
			elif turned > 0.0:      # stretched out, the turn runs on to the next upright, if it is near
				var rest := fposmod(turned, 1.0)
				if rest > 0.5:
					turned = minf(turned + 0.55 * delta, ceilf(turned))
				elif rest > 0.0:
					turned = maxf(turned - 0.35 * delta, floorf(turned))
			if t >= air_time():
				if state == "done":
					t = 0.0
					h = maxf(0.0001, h * 0.3)
				else:
					_meet_mat()
		"mat":
			_y = -DIP * sin(clampf(t / ON_MAT, 0.0, 1.0) * PI) * (0.35 + 0.65 * h / MAX_H)
			if t >= ON_MAT:
				_take_off()
		"flop":
			_y = -0.16 * maxf(0.0, cos(t * 9.0)) * exp(-t * 3.0)
			if t > 1.0:
				state = "mat"
				t = ON_MAT * 0.3
				turned = 0.0
				h = MIN_H
	_pose(delta)
	if state != "done" and time_left <= 0.0:
		_finish()


func _meet_mat() -> void:
	var off := absf(wrapf(turned, -0.5, 0.5))
	jumps += 1
	t = 0.0
	Sound.play("bump", base, -8.0 + 3.0 * h, 1.3)
	GameFx.ripple(world, base + Vector3(0, 0.37, 0), 0.95, Color(1, 1, 1, 0.5), 0.45)
	if off > 0.16:
		state = "flop"
		pop("Plumps!", base + Vector3(0, 1.2, 0), UiTheme.CREAM, 50)
		Sound.play("aww", base, -8.0)
		remind()
		turned = floorf(turned) + (0.75 if fposmod(turned, 1.0) > 0.5 else 0.25)
		return
	var worth := roundi(h * 10.0)
	var flips := roundi(turned)
	points += worth + flips * SALTO_BONUS
	if flips > 0:
		saltos += flips
		pop("Salto! +%d" % (worth + flips * SALTO_BONUS), base + Vector3(0, 2.0, 0), UiTheme.GOLD, 58)
		Sound.play("coin", null, -4.0)
		GameFx.burst(world, "star", base + Vector3(0, 1.0, 0), Vector3.UP, 1.2)
		crowd(true, base, 8.0)
	elif h > 0.9:
		pop("+%d" % worth, base + Vector3(0, 1.9, 0), UiTheme.CREAM, 44)
	turned = 0.0
	state = "mat"
	pushed = -1.0
	_update_score()


func _take_off() -> void:
	if pushed > 0.0:
		h = minf(MAX_H, h * 0.97 + 0.62 * pushed)
	else:
		h = maxf(MIN_H, h * 0.8)
	state = "air"
	t = 0.0
	if h >= SALTO_H and saltos == 0 and jumps > 2:
		hint("In der Luft halten: Salto. Rechtzeitig loslassen!")


## The body: feet on the mat, stretched, tucked in and turning.
func _pose(delta: float) -> void:
	var sink := minf(_y, 0.0)
	_sink = lerpf(_sink, sink, 1.0 - exp(-delta * 40.0))
	_mat.scale = Vector3(1, maxf(0.01, -_sink + 0.012), 1)
	var a := turned * TAU
	if state == "flop":
		a = lerpf(a, floorf(turned) * TAU + (PI * 1.5 if fposmod(turned, 1.0) > 0.5 else PI * 0.5), minf(t * 6.0, 1.0))
	var tall := 0.95
	var b := Basis(Vector3.UP, actor.yaw) * Basis(Vector3.RIGHT, a)
	var mid := Vector3(0, tall, 0)
	var foot := base + Vector3(0, 0.36 + (_y if state != "flop" else _y - 0.55), 0)
	actor.velocity = Vector3.ZERO
	actor.global_transform = Transform3D(b, foot + mid - b * mid)
	var press := sin(clampf(t / ON_MAT, 0.0, 1.0) * PI) if state == "mat" else 0.0
	var rise := 1.0 - tucked
	var hands := lerpf(1.95, 1.05, tucked) if state != "mat" else lerpf(1.7, 0.75, press)
	var wide := 0.42 * rise + 0.16
	var xf := actor.global_transform
	actor.puppet = {"crouch": 0.32 * press + 0.44 * tucked, "bend": 0.25 * press + 1.0 * tucked, "stride": 0.0, "head": 0.3 * tucked - 0.1 * rise,
		"l": xf * Vector3(wide, hands, 0.12 + 0.24 * tucked), "r": xf * Vector3(-wide, hands, 0.12 + 0.24 * tucked)}
	glide(base + Vector3(1.6, 1.75 + maxf(_y, 0.0) * 0.32, 6.2), base + Vector3(0, 1.45 + maxf(_y, 0.0) * 0.42, 0), delta, 6.0)


func _finish() -> void:
	state = "done"
	_main.disabled = true
	GameState.set_stat_max("trampoline_best", points)
	var won := points > robin_points
	if won:
		GameState.add_stat("trampoline_wins")
	host_say("Wow, voll hoch!" if won else "Hehe, gewonnen!", 2.5)
	end_after(1.5, {"won": won, "joy": 24.0 if won else 12.0,
		"text": "%d Sprünge, %d Saltos, %d Punkte – Robin hatte %d. %s" % [jumps, saltos, points, robin_points, "Gewonnen!" if won else "Robin hat gewonnen."]})


func cleanup() -> void:
	var pg := world.playground
	if pg.busy.get("jump") == actor:
		pg.busy.erase("jump")
	actor.puppet = {}
	actor.custom_motion = false
	actor.rotation = Vector3(0, actor.yaw, 0)
	actor.anim = "idle"
	actor.teleport(pg.ground(Playground.TRAMPOLINE + Vector2(0, -2.0)))
