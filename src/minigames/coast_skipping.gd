class_name CoastSkipping
extends Minigame
## Steine flitschen at the water's edge (doc/moewenbucht.md): three flat stones over the sea. Held, the arm swings from
## steep to flat and back, and rings on the water show where the stone would touch it: one close by when it is thrown
## steeply, more and more and further out the flatter it gets, few again when it is too flat. Let go, the stone flies
## just like that. Dragging turns the throw. The best of three counts.

const THROWS := 3
const STEEP := 30.0             # degrees: how the arm starts …
const FLAT := 2.0               # … and how low it gets
const TURN := 14.0              # degrees it moves a second
const BEST := 10.0              # the angle a stone likes most
const MOST := 10                # skips it does then
const STAND := Vector2(-30, 170.6)
const TAP := 0.16               # shorter than this was no throw

var throws := 0
var best := 0
var last := -1
var angle := STEEP
var held := 0.0
var state := "aim"              # aim, flying, landed, done
var pace := 1.0                 # < 1 slows the arm (tests)
var aim := GameAim.new()        # x: which way (radians)
var stone: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _flight: Array[Vector3] = []    # where the stone touches the water, the hand first
var _fly_t := 0.0
var _hop := 0
var _pips: Array[int] = []
var _swing := 1.0               # the arm's way through after letting go
var _stones: Array[MeshInstance3D] = []


func _init() -> void:
	title = "Steine flitschen"
	host_id = ""
	host_needed = false
	cost = 0


func describe() -> String:
	return "Am Strand flache Steine über das Wasser hüpfen lassen: Je flacher der Wurf, desto öfter hüpft der Stein. Drei Würfe, der beste zählt."


func goal_done() -> bool:
	return GameState.stat("skips_best") >= 8


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func stand() -> Vector3:
	return Vector3(STAND.x, world.map.walk_height(STAND.x, STAND.y), STAND.y)


func begin() -> void:
	throws = 0
	best = 0
	last = -1
	_pips.assign([0, 0, 0])
	_rings.clear()
	_stones.clear()
	aim.limits = Rect2(-0.5, 0, 1.0, 0)
	aim.per_px = 0.0016
	aim.key_speed = 0.5
	aim.at = Vector2.ZERO
	actor.custom_motion = true
	actor.teleport(stand())
	actor.face(stand() + Vector3(0, 0, 5), true)
	keep_clear(stand(), 4.0)
	stone = put(CoastModels.skipping_stone())
	scene.add_child(GameFx.Trail.new(stone, Color(1, 1, 1, 0.55), 0.09, 0.3))
	for i in MOST:
		var r := GameFx.spot(scene, 0.42 + i * 0.045, Color(1, 1, 1, 0.85), 0.2)
		r.visible = false
		_rings.append(r)
	# The next stones lie ready in the wet sand.
	for i in THROWS - 1:
		var q := stand() + Vector3(-0.75 - i * 0.24, 0, 0.35 + i * 0.12)
		_stones.append(put(CoastModels.skipping_stone(), Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(q.x, world.map.height_at(q.x, q.z) + 0.03, q.z))))
	hint("Halten, bis die Ringe weit hinausreichen · Ziehen dreht")
	main_button("Werfen")
	_next()


func _next() -> void:
	state = "aim"
	held = 0.0
	angle = STEEP
	_swing = 1.0
	set_pips(_pips)
	set_score("" if throws == 0 else "Bester: %d" % best)
	_view_from = Vector3.INF
	var v := _aim_view()
	look(v[0], v[1])
	zoom(54.0)


func way() -> Vector3:
	return Vector3(-sin(aim.at.x), 0, cos(aim.at.x))


func _aim_view() -> Array:
	var s := stand()
	var f := way()
	var right := Vector3(-f.z, 0, f.x)
	return [s - f * 2.5 + right * 1.0 + Vector3(0, 2.35, 0), s + f * 9.5 + right * 0.5 + Vector3(0, -0.7, 0)]


## How steep the arm is after holding for `secs`: steep first, down to flat, up again.
func angle_at(secs: float) -> float:
	return STEEP - (STEEP - FLAT) * there_and_back(secs, (STEEP - FLAT) / TURN)


## How often a stone thrown at `a` degrees skips.
static func skips_for(a: float) -> int:
	var off := absf(a - BEST) / (13.0 if a > BEST else 14.0)
	return int(round(MOST * pow(maxf(0.0, 1.0 - off), 1.3)))


## Where it touches the water: the first ring close by if steep, every hop shorter than the last.
func touches(a: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var s := stand()
	var f := way()
	var n := skips_for(a)
	var d := lerpf(6.4, 3.4, clampf((a - 4.0) / 30.0, 0.0, 1.0))
	var step := 3.4
	for i in maxi(n, 1):
		var p := s + f * d
		out.append(Vector3(p.x, ParkLayout.WATER_Y + 0.05, p.z))
		d += step
		step *= 0.88
	return out


func _process(delta: float) -> void:
	if not active:
		return
	match state:
		"aim":
			aim.tick(delta)
			if holding:
				held += delta * pace
				angle = angle_at(held)
			_show_rings()
			var v := _aim_view()
			glide(v[0], v[1], delta, 9.0)
		"flying":
			_fly(delta)
	_pose(delta)


func _show_rings() -> void:
	var on := holding and held > 0.05
	var at := touches(angle)
	for i in _rings.size():
		_rings[i].visible = on and i < at.size()
		if _rings[i].visible:
			_rings[i].global_position = at[i]


func act() -> void:
	if state == "aim":
		held = 0.0


func let_go() -> void:
	if state != "aim":
		return
	if held < TAP * pace:
		held = 0.0
		angle = STEEP
		remind()
		return
	throw()


## The stone leaves as the arm stands: the rings are its way.
func throw() -> void:
	if state != "aim" or not active:
		return
	state = "flying"
	last = skips_for(angle)
	_pips[throws] = GameHud.Pips.MISS if last < 2 else (GameHud.Pips.PERFECT if last >= 9 else GameHud.Pips.HIT)
	throws += 1
	best = maxi(best, last)
	_swing = 0.0
	for r in _rings:
		r.visible = false
	Sound.play("whoosh", null, -4.0, 1.4)
	_flight.assign([_hand()] + touches(angle))
	if last > 0:      # it sinks at the end of a last little hop
		var f := way()
		_flight.append(_flight[-1] + f * 0.9)
	_fly_t = 0.0
	_hop = 0
	if last >= 4:
		learned()
	if throws < THROWS:
		_stones.pop_back().visible = false


func _hand() -> Vector3:
	return actor.global_position + way() * 0.35 + Vector3(way().z, 0, -way().x) * -0.45 + Vector3(0, 0.62, 0)


## Seconds per leg of the flight: the first longer, the hops quicker.
func _leg_time(i: int) -> float:
	return 0.42 if i == 0 else maxf(0.17, 0.34 * pow(0.9, i))


func _fly(delta: float) -> void:
	_fly_t += delta
	var leg := _leg_time(_hop)
	var a := _flight[_hop]
	var b := _flight[_hop + 1]
	var k := clampf(_fly_t / leg, 0.0, 1.0)
	var arc := (lerpf(0.12, 1.3, clampf((angle - 5.0) / 30.0, 0.0, 1.0)) if _hop == 0 else 0.42 * pow(0.86, _hop)) * 4.0 * k * (1.0 - k)
	stone.visible = true
	stone.global_position = a.lerp(b, k) + Vector3(0, arc, 0)
	stone.rotation.y += delta * 26.0
	_follow(stone.global_position, delta)
	if k < 1.0:
		return
	_fly_t = 0.0
	_hop += 1
	if _hop >= _flight.size() - 1 or last == 0:
		_sinks(b)
		return
	GameFx.ripple(scene, b, 1.0, Color(1, 1, 1, 0.85), 1.1)
	GameFx.burst(scene, "water", b, Vector3(0, 1, 0) + way() * 0.5, 0.8)
	Sound.play("skip", null, -5.0, 0.92 + 0.07 * _hop)
	pop(str(_hop), b + Vector3(0, 0.55, 0), UiTheme.GOLD if _hop >= 8 else UiTheme.CREAM, 42 + _hop * 3)


func _sinks(at: Vector3) -> void:
	state = "landed"
	stone.visible = false
	Sound.play("plop", null, -2.0, 0.9)
	GameFx.ripple(scene, at, 1.7, Color(1, 1, 1, 0.8), 1.6)
	GameFx.burst(scene, "water", at, Vector3.UP, 1.6 if last == 0 else 0.7)
	set_pips(_pips)
	set_score("Bester: %d" % best)
	if last == 0:
		pop("Plopp!", at + Vector3(0, 0.8, 0), UiTheme.CREAM, 50)
		remind()
	else:
		pop("%d Sprünge" % last if last > 1 else "1 Sprung", at + Vector3(0, 1.0, 0), UiTheme.GOLD if last >= 8 else UiTheme.CREAM, 58)
		if last >= 8:
			Sound.play("success", null, -8.0)
			crowd(true, stand())
	later(1.6, func() -> void:
		if throws >= THROWS:
			_finish()
		else:
			_next())


## Low behind the stone over the water.
func _follow(pos: Vector3, delta: float) -> void:
	var f := way()
	var out := (pos - stand()).dot(f)
	if out < 3.0:
		return
	var side := lerpf(2.2, 0.7, smoothstep(5.0, 13.0, out))      # past the thrower's shoulder first
	glide(pos - f * 4.6 + Vector3(-f.z, 0, f.x) * side + Vector3(0, 1.5, 0), pos + f * 3.0 + Vector3(0, -0.3, 0), delta, 4.5)


## Sideways to the water, the arm out behind; the flatter the throw, the lower the body.
func _pose(delta: float) -> void:
	_swing = minf(_swing + delta / 0.24, 1.0)
	var f := way()
	var right := Vector3(-f.z, 0, f.x)
	actor.face(actor.global_position + f, true)
	var o := actor.global_position
	var flat := 1.0 - clampf(angle / STEEP, 0.0, 1.0)
	var back := minf(held / (0.3 * pace), 1.0) if holding and state == "aim" else 0.0
	var rest := o + right * 0.34 + f * 0.12 + Vector3(0, 0.95, 0)
	var cocked := o + right * 0.62 - f * 0.42 + Vector3(0, lerpf(1.5, 0.66, flat), 0)
	var hand := rest.lerp(cocked, back)
	var low := back * flat
	if state != "aim" and _swing < 1.0:
		var through := o + right * 0.2 + f * 0.66 + Vector3(0, 0.85, 0)
		hand = cocked.lerp(through, _swing)
		low = flat * (1.0 - _swing * 0.6)
	elif state != "aim":
		hand = o + right * 0.05 + f * 0.6 + Vector3(0, 1.0, 0)
	actor.puppet = {"crouch": 0.3 * low, "bend": 0.3 * low, "side": 0.55 * low, "twist": -0.6 * back + (0.7 * _swing if state != "aim" else 0.0), "stride": 0.28 * maxf(back, 0.0 if state == "aim" else 0.8), "r": hand,
		"l": o - right * 0.42 + f * 0.25 + Vector3(0, 1.05, 0)}
	if state == "aim":
		stone.visible = true
		stone.global_transform = Transform3D(Basis(), hand + Vector3(0, 0.02, 0) + f * 0.05)


func _finish() -> void:
	state = "done"
	GameState.set_stat_max("skips_best", best)
	GameState.add_stat("skips_games")
	var won := best >= 5
	end_after(0.2, {"won": won, "joy": 10.0 + best * 1.5,
		"text": "%s war dein bester Wurf. %s" % ["1 Sprung" if best == 1 else "%d Sprünge" % best, "Ein echter Flitscher!" if best >= 8
			else ("Schön flach!" if won else "Flacher werfen – dann hüpft er öfter.")]})


func cleanup() -> void:
	_rings.clear()
	_stones.clear()
	stone = null
	go_home()


func game_input(event: InputEvent) -> void:
	if state == "aim":
		aim.feed(event, hud.size)
