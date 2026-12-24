class_name FuelGame
extends Minigame
## Tankwart Toni's game at the petrol station: fill up to the cent. His old pump has a glass column in which the petrol
## rises towards a mark; the counter runs faster and faster while the nozzle is held. Every new squeeze starts
## slowly again, so the last cents go in drop by drop, as in real life. Three rounds, twelve seconds each; points for
## every cent you are closer than one euro.

const ROUNDS := 3
const OVER := 300                 # cents too much: the tank overflows, round lost
const SECS := 13.0                # per round
const REST := 1.5                 # not squeezed for so long near the mark: that's it
const FULL := 4500.0              # cents the glass column holds
const GLASS := Vector2(0.075, 0.62)      # its radius and height

var round_i := 0
var target := 0                   # cents
var amount := 0.0                 # cents
var held_time := 0.0
var points: Array[int] = []
var state := "wait"               # wait, fill, show, done
var left := SECS
var _still := 0.0
var _show := 0.0
var _pour := 0.0
var _digits: Label3D
var _note: Label3D
var _petrol: MeshInstance3D
var _mark: Node3D
var _xf := Transform3D()          # the panel: its front towards +Z


func _init() -> void:
	title = "Punktlandung an der Zapfsäule"
	host_id = "toni"
	host_near = 25.0        # Toni plays along at the pump: he must be at his station


func describe() -> String:
	return "Bei Tankwart Toni: mit dem Auto an die Zapfsäule, dann genau auf den Cent tanken. Die Zapfsäule läuft immer schneller!"


func goal_done() -> bool:
	return GameState.stat("fuel_best") >= 95


func can_start(a: Actor) -> bool:
	return not active and a.vehicle != null and a.vehicle.is_standing()


## How fast it runs after holding for t seconds (cents per second): slow at first, then faster.
static func fill_rate(t: float) -> float:
	return minf(900.0, 60.0 + 420.0 * t)


func begin() -> void:
	round_i = 0
	points.clear()
	var c := actor.vehicle
	var pump := _nearest_pump(c.pos2())
	var out := Vector3(signf(176.0 - pump.x), 0, 0)      # from the pump to the lane between the two
	_xf = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(pump.x, 1.28, pump.y) + out * 0.42)
	_panel()
	look(_xf * Vector3(0.0, 0.1, 1.72), _xf * Vector3(0.0, 0.0, 0.0))
	zoom(40.0)
	lamp(_xf * Vector3(-0.8, 1.0, 1.3), 1.5, 3.6)
	hud.aside = true
	host_say("Volltanken kann jeder. Auf den Cent genau – das ist Kunst!", 3.0)
	hint("Halten zapft, für die letzten Cent nur antippen")
	main_button("Zapfen")
	_next_round()


static func _nearest_pump(p: Vector2) -> Vector2:
	var best := Vector2(172, -128)
	for q: Vector2 in [Vector2(172, -128), Vector2(172, -122), Vector2(180, -128), Vector2(180, -122)]:
		if q.distance_to(p) < best.distance_to(p):
			best = q
	return best


## Toni's old pump head: the counter behind glass, a slip of paper with the amount, the glass column.
func _panel() -> void:
	var kit := MeshKit.new()
	kit.use("nosnow")
	var red := Color("c8352a")
	kit.box(Vector3(0, 0, -0.09), Vector3(1.62, 0.98, 0.18), red, red.lightened(0.1))
	kit.box(Vector3(0, 0, 0.0), Vector3(1.5, 0.86, 0.02), Color("f3efe4"))
	kit.box(Vector3(-0.2, 0.17, 0.012), Vector3(0.96, 0.36, 0.02), Color("1c211e"))
	kit.smooth = true
	for q: Array in [[-0.68, -0.01], [0.28, -0.01], [-0.68, 0.35], [0.28, 0.35]]:
		kit.sphere(Vector3(q[0], q[1], 0.02), Vector3(0.012, 0.012, 0.01), Color("c9ced6"), 4, 7)
	# The column's caps and stand.
	kit.cylinder(Vector3(0.52, -0.35, 0.09), 0.05, 0.1, 0.1, 20, Color("c9a24a"))
	kit.cylinder(Vector3(0.52, -0.3 + GLASS.y, 0.09), 0.06, 0.1, 0.06, 20, Color("c9a24a"))
	put(kit.commit(), _xf)
	_digits = _text(_xf * Vector3(-0.2, 0.17, 0.03), 150, 0.00165, Color("7dffa0"))
	var paper := MeshKit.new()
	paper.use("nosnow")
	paper.box(Vector3.ZERO, Vector3(0.66, 0.3, 0.006), Color("ffe98a"))
	paper.box(Vector3(0, 0.15, 0.004), Vector3(0.18, 0.05, 0.004), Color(0.85, 0.85, 0.8))
	put(paper.commit(), _xf * Transform3D(Basis(Vector3.BACK, 0.05), Vector3(-0.24, -0.21, 0.02)))
	_note = _text(_xf * Vector3(-0.24, -0.22, 0.03), 110, 0.00105, Color("2a2a6a"))
	_note.basis = _note.basis * Basis(Vector3.BACK, 0.05)
	var gk := MeshKit.new()
	gk.smooth = true
	gk.use("glow")
	gk.cylinder(Vector3.ZERO, 1.0, GLASS.x * 0.9, GLASS.x * 0.9, 20, Color("ffb02e"), true, Color("ffd27a"))
	_petrol = put(gk.commit(), _xf * Transform3D(Basis(), Vector3(0.52, -0.3, 0.09)))
	var glass := MeshKit.new()
	glass.smooth = true
	glass.use("nosnow")
	for s: float in [-1.0, 1.0]:
		glass.rod(Vector3(0.52 + s * GLASS.x, -0.3, 0.09), Vector3(0.52 + s * GLASS.x, -0.3 + GLASS.y, 0.09), 0.004, 0.004, 6, Color("dfeef2"))
	put(glass.commit(), _xf)
	_mark = Node3D.new()
	scene.add_child(_mark)
	var mk := MeshKit.new()
	mk.smooth = true
	mk.use("nosnow")
	mk.torus(Vector3.ZERO, GLASS.x + 0.012, 0.009, 22, 6, Color("c01f1f"))
	mk.smooth = false
	mk.tri(Vector3(GLASS.x + 0.02, 0, 0.02), Vector3(GLASS.x + 0.1, -0.035, 0.02), Vector3(GLASS.x + 0.1, 0.035, 0.02), Color("c01f1f"))
	var mi := MeshInstance3D.new()
	mi.mesh = mk.commit()
	_mark.add_child(mi)


func _text(at: Vector3, px: int, size: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font_size = px
	l.pixel_size = size
	l.modulate = col
	l.outline_size = 0
	l.basis = _xf.basis
	scene.add_child(l)
	l.global_position = at
	return l


## Where the petrol stands for so many cents.
func _level(cents: float) -> Vector3:
	return _xf * Vector3(0.52, -0.3 + GLASS.y * clampf(cents / FULL, 0.0, 1.0), 0.09)


func _next_round() -> void:
	target = rng.randi_range(12, 40) * 100 + rng.randi_range(0, 19) * 5
	amount = 0.0
	held_time = 0.0
	left = SECS
	state = "wait"
	_note.text = "Genau\n%s" % GameState.format_money(target)
	_note.line_spacing = -18
	_mark.global_transform = Transform3D(_xf.basis, _level(target))
	_update()


func act() -> void:
	if state == "wait":
		state = "fill"
	if state == "fill":
		held_time = 0.0
		_still = 0.0
		Sound.play("clack", null, -4.0, 0.7)


func let_go() -> void:
	if state == "fill":
		Sound.play("clack", null, -8.0, 0.9)


func _process(delta: float) -> void:
	if not active:
		return
	match state:
		"fill":
			left -= delta
			show_time(left, SECS)
			if holding:
				var before := int(amount / 100.0)
				held_time += delta
				amount += fill_rate(held_time) * delta
				_still = 0.0
				_pour -= delta
				if _pour <= 0.0:
					_pour = 0.24
					Sound.play("pour", null, -10.0, 0.8 + 0.5 * fill_rate(held_time) / 900.0)
				if int(amount / 100.0) != before:
					Sound.play("tick", null, -16.0, 1.4)
			elif amount > target - 150.0:
				_still += delta
			if amount > target + OVER or left <= 0.0 or _still > REST:
				_judge()
		"show":
			_show -= delta
			if _show <= 0.0:
				round_i += 1
				if round_i >= ROUNDS:
					_finish()
				else:
					_next_round()
	_update()


func _update() -> void:
	_digits.text = GameState.format_money(int(round(amount)))
	var h := maxf(0.002, GLASS.y * clampf(amount / FULL, 0.0, 1.0))
	_petrol.global_transform = _xf * Transform3D(Basis().scaled(Vector3(1, h, 1)), Vector3(0.52, -0.3, 0.09))
	var dots: Array[int] = []
	for i in ROUNDS:
		dots.append(GameHud.Pips.LEFT if i >= points.size() else (GameHud.Pips.PERFECT if points[i] >= 95 else (GameHud.Pips.HIT if points[i] > 50 else GameHud.Pips.MISS)))
	set_pips(dots)
	set_score("%d Punkte" % _total())


## Points for a round: 100 minus the cents off (0 from one euro off, or when it overflowed).
static func round_points(target_ct: int, amount_ct: int) -> int:
	if amount_ct > target_ct + OVER:
		return 0
	return maxi(0, 100 - absi(amount_ct - target_ct))


func _judge() -> void:
	var a := int(round(amount))
	var p := round_points(target, a)
	points.append(p)
	GameState.set_stat_max("fuel_best", p)
	state = "show"
	_show = 2.2
	learned()
	show_progress(-1.0)
	var at := _xf * Vector3(0.14, 0.0, 0.2)
	var off := a - target
	if off > OVER:
		pop("Übergelaufen!", at, Color("ff8a7a"), 50)
		Sound.play("splash", null, 0.0)
		GameFx.burst(world, "water", _level(amount) + _xf.basis.z * 0.1, Vector3.UP, 1.6, Color("ffb02e"), 0.6)
		host_say("Übergelaufen! Jetzt riecht alles nach Benzin.", 2.5)
	elif p >= 95:
		pop("Punktlandung!" if off == 0 else ("%+d Cent" % off).replace("-", "−"), at, UiTheme.GOLD, 60)
		GameFx.burst(world, "star", at, Vector3.UP, 1.4, Color(0, 0, 0, 0), 0.4)
		Sound.play("success", null, -4.0)
		host_say("Punktlandung! Respekt!", 2.5)
	else:
		pop(("%+d Cent" % off).replace("-", "−") if absi(off) < 200 else ("%+.2f €" % (off / 100.0)).replace("-", "−").replace(".", ","), at, UiTheme.CREAM, 54)
		Sound.play("coin" if p > 50 else "fail", null, -8.0)
		host_say("Nicht schlecht!" if p > 50 else "Das war wohl nichts.", 2.0)


func _total() -> int:
	var n := 0
	for p in points:
		n += p
	return n


func _finish() -> void:
	state = "done"
	var total := _total()
	end_after(0.3, {"won": total >= 200, "money": total * 3, "joy": 12.0 + total / 20.0,
		"text": "%d von 300 Punkten. %s" % [total, "Toni klatscht Beifall." if total >= 200 else "Toni: „Mehr Gefühl im Finger!“"]})
