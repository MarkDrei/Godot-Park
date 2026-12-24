class_name CoastBoatRace
extends DriveJob
## Tretbootrennen with boat renter Ole (doc/moewenbucht.md): in a pedal boat against two others
## round three big yellow buoys in the bay, numbered 1, 2, 3, and back through the finish between the two flags. The
## next buoy blinks and has the light pillar; an arrow at the bottom of the screen points to it with the metres left
## (also when it is behind the boat); near it (within REACH) counts. A countdown, then go; the other boats steer by
## themselves to their next buoy.

const BUOYS := [Vector2(52, 200), Vector2(34, 238), Vector2(76, 246)]
const START := Vector2(100, 190)          # between the flags; also the finish
const GRID := [[Vector2(100, 186), -PI / 2], [Vector2(100, 190), -PI / 2], [Vector2(100, 194), -PI / 2]]
const REACH := 6.0
const TOPS := [2.3, 2.15]

var boats: Array[Car] = []          # the player's first, then the two others
var next := {}                      # Car -> index of the next mark (3 = the finish)
var finished_boats: Array[Car] = []
var countdown := 0.0
var race_time := 0.0
var marks: Array[Node3D] = []
var pointer: TargetArrow
var _lamps: Array[MeshInstance3D] = []      # one on every buoy, the next one blinks
var _blink := 0.0


func _init() -> void:
	super()
	title = "Tretbootrennen"
	host_id = "ole"
	host_needed = true
	on_radio = false
	cost = 100
	guide = false
	slim = true


func describe() -> String:
	return "Mit dem Tretboot um die gelben Bojen 1, 2 und 3 und zurück ins Ziel, gegen zwei andere Boote. Bei Bootsverleiher Ole, 1 €."


func goal_done() -> bool:
	return GameState.stat("boat_race_wins") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func blocked_text(_a: Actor) -> String:
	return "" if host_available() else unavailable_text()


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Tretbootrennen fahren (%s)" % GameState.format_money(cost)


func begin() -> void:
	if actor.vehicle:
		game.player.exit_car(true)
	var c := world.coast
	c.moor_boats()
	boats.clear()
	var pedalos := c.boats.filter(func(b: Car) -> bool: return b.kind == "pedalo" and b.driver == null)
	for i in 3:
		var b: Car = pedalos[i]
		b.speed = 0.0
		b.place(GRID[i][0], GRID[i][1])
		b.locked = i > 0
		boats.append(b)
		next[b] = 0
	game.player.enter_car(boats[0])
	start_driving()
	for i in range(1, 3):
		boats[i].activate()
	_build_marks()
	pointer = TargetArrow.new()
	pointer.name = "TargetArrow"
	hud.add_child(pointer)
	_place_pointer.call_deferred()
	finished_boats.clear()
	countdown = 3.0
	race_time = 0.0
	for b in boats:
		b.max_speed_factor = 0.0
	_show_next()
	for i in range(1, 3):      # somebody pedals the others
		var who := GameExtra.new(Cast.visitor(rng.randi() % 40, rng)["look"])
		scene.add_child(who)
		who.kart = boats[i]
	host_say("Um die gelben Bojen, eins, zwei, drei – und zurück zu mir!", 3.5)
	hint("Um die drei Bojen und zurück durchs Ziel")
	later(8.0, func() -> void: hint(""))
	_show_state()


func _place_pointer() -> void:
	if pointer and hud:
		pointer.size = Vector2(150, 150)
		pointer.position = Vector2((hud.size.x - 150.0) * 0.5, hud.size.y - 260.0)


## The three race buoys, numbered, and the finish between two flags.
func _build_marks() -> void:
	_lamps.clear()
	for i in BUOYS.size():
		var p: Vector2 = BUOYS[i]
		var m := MeshInstance3D.new()
		m.mesh = _buoy_mesh()
		m.position = Vector3(p.x, ParkLayout.WATER_Y - 0.1, p.y)
		m.add_to_group("bobbing")
		scene.add_child(m)
		for side: float in [0.0, PI]:
			var l := Label3D.new()
			l.text = str(i + 1)
			l.font_size = 200
			l.pixel_size = 0.007
			l.outline_size = 0
			l.modulate = Color("1f2a44")
			l.position = Vector3(0, 1.35, 1.02).rotated(Vector3.UP, side + PI * 0.5)
			l.rotation.y = side + PI * 0.5
			m.add_child(l)
		var lamp_ball := MeshInstance3D.new()
		lamp_ball.mesh = _lamp_mesh()
		lamp_ball.position = Vector3(0, 3.1, 0)
		lamp_ball.visible = false
		m.add_child(lamp_ball)
		_lamps.append(lamp_ball)
		marks.append(m)
	var f := put(_finish_mesh(), Transform3D(Basis(), Vector3(START.x, ParkLayout.WATER_Y, START.y)))
	marks.append(f)
	for side: float in [-PI / 2, PI / 2]:
		var l := Label3D.new()
		l.text = "ZIEL"
		l.font_size = 160
		l.pixel_size = 0.0075
		l.outline_size = 0
		l.modulate = Color("1f2a44")
		l.position = Vector3(signf(side) * 0.05, 4.3, 0)
		l.rotation.y = side
		f.add_child(l)


## A big inflated buoy with white rings and a lamp mast.
static func _buoy_mesh() -> Mesh:
	return NatureModels.cached("race_buoy", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		kit.smooth = true
		kit.lathe(PackedVector2Array([Vector2(0.0, -0.5), Vector2(1.0, -0.45), Vector2(1.16, -0.1), Vector2(1.1, 0.35), Vector2(1.02, 1.2), Vector2(0.94, 2.1), Vector2(0.7, 2.38), Vector2(0.0, 2.45)]), 28, Color("ffc928"))
		for y: float in [0.42, 2.0]:
			kit.torus(Vector3(0, y, 0), 1.085 - (y - 0.42) * 0.09, 0.05, 28, 8, Color("fbfaf4"))
		kit.torus(Vector3(0, -0.02, 0), 1.16, 0.12, 28, 8, Color("e8a81e"))
		kit.rod(Vector3(0, 2.4, 0), Vector3(0, 3.0, 0), 0.05, 0.04, 9, Color("fbfaf4"))
		return kit.commit())


static func _lamp_mesh() -> Mesh:
	return NatureModels.cached("race_buoy_lamp", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("glow")
		kit.smooth = true
		kit.sphere(Vector3.ZERO, Vector3(0.2, 0.2, 0.2), Color("fff0a8"), 9, 14)
		return kit.commit())


## Two poles with flags and a banner with checkers between them, high enough for the swans' heads.
static func _finish_mesh() -> Mesh:
	return NatureModels.cached("race_finish", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		kit.smooth = true
		for s: float in [-1.0, 1.0]:
			kit.rod(Vector3(0, -3.0, s * 7.0), Vector3(0, 5.6, s * 7.0), 0.11, 0.08, 12, Color("fbfaf4"))
			for k in 4:
				kit.cylinder(Vector3(0, 0.4 + k * 1.1, s * 7.0), 0.5, 0.114 - k * 0.006, 0.112 - k * 0.006, 12, Color("e8442e"))
			kit.sphere(Vector3(0, 5.65, s * 7.0), Vector3(0.15, 0.15, 0.15), Color("e2c050"), 8, 12)
		kit.smooth = false
		kit.use("nosnow")
		kit.box(Vector3(0, 4.3, 0), Vector3(0.04, 1.0, 13.7), Color("fbfaf4"))
		for k in 46:
			for row in 2:
				if (k + row) % 2 == 0:
					for y: float in [4.68 + row * 0.12, 3.8 + row * 0.12]:
						kit.box(Vector3(0, y, -6.75 + k * 0.3), Vector3(0.055, 0.12, 0.3), Color("1f2a44"))
		return kit.commit())


## The light pillar on the player's next mark; its lamp blinks.
func _show_next() -> void:
	var n: int = next.get(boats[0], 0)
	show_target(BUOYS[n] if n < BUOYS.size() else START, "", Color("ffe08a"))


## The buoys done as dots, the place beside them.
func _show_state() -> void:
	var dots: Array[int] = []
	for i in BUOYS.size() + 1:
		dots.append(GameHud.Pips.HIT if i < int(next.get(boats[0], 0)) else GameHud.Pips.LEFT)
	set_pips(dots)
	set_score("Platz %d" % place_of(boats[0]) if race_time > 1.5 else "")


func mark_pos(i: int) -> Vector2:
	return BUOYS[i] if i < BUOYS.size() else START


func job_tick(delta: float) -> void:
	if countdown > 0.0:
		var before := ceili(countdown)
		countdown -= delta
		set_cue(str(maxi(1, ceili(countdown))) if countdown > 0.0 else "Los!", UiTheme.GOLD)
		if ceili(countdown) != before:
			Sound.play("beep" if countdown > 0.0 else "bell")
		if countdown <= 0.0:
			for b in boats:
				b.max_speed_factor = 1.0
			var s := session
			get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
				if still_running(s):
					set_cue(""))
		return
	race_time += delta
	_point()
	for b in boats:
		_check_mark(b)
	for i in range(1, boats.size()):
		_ai(boats[i])
	_show_state()
	_blink += delta
	for i in _lamps.size():
		_lamps[i].visible = i == int(next[boats[0]]) and fmod(_blink, 0.8) < 0.5
	if finished_boats.has(boats[0]):
		_finish()


## The arrow: the next mark's direction as seen from the camera, and its distance.
func _point() -> void:
	if pointer == null or boats.is_empty():
		return
	var me := boats[0]
	var n: int = next[me]
	var v := mark_pos(n) - me.pos2()
	var cam := -game.camera.global_transform.basis.z
	var f := Vector2(cam.x, cam.z).normalized()
	pointer.angle = atan2(f.x * v.y - f.y * v.x, f.dot(v))
	pointer.text = "%s · %d m" % ["Boje %d" % (n + 1) if n < BUOYS.size() else "Ziel", int(v.length())]


func _check_mark(b: Car) -> void:
	var n: int = next[b]
	if n > BUOYS.size() or finished_boats.has(b):
		return
	if b.pos2().distance_to(mark_pos(n)) <= REACH:
		next[b] = n + 1
		if n == BUOYS.size():
			finished_boats.append(b)
		if b == boats[0]:
			Sound.play("coin" if n < BUOYS.size() else "success", b.global_position)
			if n < BUOYS.size():
				var at := Vector3(BUOYS[n].x, ParkLayout.WATER_Y + 3.6, BUOYS[n].y)
				pop("Boje %d" % (n + 1), at, UiTheme.GOLD, 54)
				GameFx.burst(scene, "confetti", at)
				learned()
				_show_next()


## Place of a boat: finished_boats ones by order, the others by marks passed and the way to the next.
func place_of(b: Car) -> int:
	if finished_boats.has(b):
		return finished_boats.find(b) + 1
	var place := 1 + finished_boats.size()
	for o in boats:
		if o == b or finished_boats.has(o):
			continue
		if next[o] > next[b] or (next[o] == next[b] and o.pos2().distance_to(mark_pos(next[o])) < b.pos2().distance_to(mark_pos(next[b]))):
			place += 1
	return place


## The other boats steer straight for their next mark, a little to its outside.
func _ai(b: Car) -> void:
	if finished_boats.has(b):
		b.set_input(-0.6 if b.speed > 0.3 else 0.0, 0.0)
		return
	var target := mark_pos(next[b])
	var f := b.forward2()
	var to := target - b.pos2()
	var alpha := atan2(f.x * to.y - f.y * to.x, f.dot(to))
	var steer := clampf(alpha * 2.0, -1.0, 1.0)
	var top: float = TOPS[boats.find(b) - 1]
	b.max_speed_factor = top / float(b.spec["max"])
	b.set_input(1.0 if absf(alpha) < 1.2 else 0.3, steer)


func _finish() -> void:
	var place := place_of(boats[0])
	GameState.add_stat("boat_races")
	if place == 1:
		GameState.add_stat("boat_race_wins")
	var money: int = [300, 100, 0][place - 1]
	var line: String = ["Erster! Du trittst ja wie ein Weltmeister!", "Zweiter! Knapp war's!", "Dritter. Beim nächsten Mal schneller treten!"][place - 1]
	end({"won": place == 1, "money": money, "joy": [24.0, 16.0, 10.0][place - 1],
		"text": "Platz %d nach %d Sekunden.\n\nOle: „%s“" % [place, int(race_time), line]})


func job_left() -> void:
	end({"won": false, "joy": 2.0, "text": "Rennen abgebrochen – du bist ausgestiegen."})


func cleanup() -> void:
	super()
	set_cue("")
	if is_instance_valid(pointer):
		pointer.queue_free()
	pointer = null
	marks.clear()
	_lamps.clear()
	for b in boats:
		if is_instance_valid(b):
			b.max_speed_factor = 1.0
			b.locked = false
			b.set_input(0.0, 0.0)
	boats.clear()
	if world.coast:
		world.coast.moor_boats()


## An arrow pointing to the next mark (up = straight ahead), with its name and distance.
class TargetArrow extends Control:
	var angle := 0.0
	var text := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.42)
		draw_circle(c, 46.0, Color(0, 0, 0, 0.45))
		var pts := PackedVector2Array([Vector2(0, -38), Vector2(26, 6), Vector2(9, 6), Vector2(9, 30), Vector2(-9, 30), Vector2(-9, 6), Vector2(-26, 6)])
		var rot := PackedVector2Array()
		for p in pts:
			rot.append(c + p.rotated(angle))
		draw_colored_polygon(rot, UiTheme.GOLD)
		rot.append(rot[0])
		draw_polyline(rot, Color(0, 0, 0, 0.8), 3.0)
		var f := get_theme_default_font()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var at := Vector2(size.x * 0.5 - w * 0.5, size.y - 8.0)
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.85))
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("f4f1ea"))
