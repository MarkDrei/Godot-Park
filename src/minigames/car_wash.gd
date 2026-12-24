class_name CarWash
extends Minigame
## The car wash at Tankwart Toni's petrol station, cut open so that one sees in: the car stands, the portal runs to
## one of its four parts after another. Each part shows what it needs: caked with mud it wants foam, under foam the
## brushes, wet and dull it wants wax (keys 1–3). Three steps for each part; twelve in thirty seconds make it
## blitzblank.

const PRICE := 300
const STEPS := ["Schaum", "Bürsten", "Wachs"]
const COLOURS := [Color("f6c6dc"), Color("5aa8f0"), Color("f2c848")]
const BEATS := 12
const PARTS := 4
const TIME := 30.0
const WORK := 0.55                # seconds a step takes
const BLUNDER := 0.8              # … and what the wrong one costs
const ENTRY := CityLayout.WASH_ENTRY
const EXIT := CityLayout.WASH_EXIT
const MIDDLE := Vector2(195.0, -127.0)

var car: Car
var parts: Array[int] = [0, 0, 0, 0]     # what each part needs: 0 foam, 1 brushes, 2 wax, 3 nothing more
var part := 0                            # the one under the portal
var beat := 0                            # steps done
var left := TIME
var state := "in"                        # in, ready, work, blunder, out
var hits: int:
	get: return beat
var _t := 0.0
var _step := 0
var _portal: Node3D
var _rollers: Array[Node3D] = []
var _roof_roller: Node3D
var _coats := []                         # part -> [mud, foam, wet] meshes
var _z := 0.0                            # the portal along the car
var _near := 0.05
var _length := 4.0
var _high := 1.5


func _init() -> void:
	title = "Waschstraße"
	host_id = "toni"
	host_needed = false     # a machine: it runs without Toni
	cost = PRICE


func describe() -> String:
	return "Waschstraße an Tonis Tankstelle: mit dem Auto an die Einfahrt, dann jedem Teil geben, was es braucht: Schaum, Bürsten, Wachs."


func goal_done() -> bool:
	return GameState.stat("wash_best") >= 10


func can_start(a: Actor) -> bool:
	return not active and a.vehicle != null and a.vehicle.is_standing() and a.vehicle.length() < 5.5


func begin() -> void:
	car = actor.vehicle
	car.speed = 0.0
	car.place(ENTRY, 0.0)
	_length = car.length()
	_high = car.spec["height"]
	parts.assign([0, 0, 0, 0])
	beat = 0
	left = TIME
	state = "in"
	_t = 0.0
	part = 0
	_z = _part_z(0)
	for n in get_tree().get_nodes_in_group("wash_brushes"):
		(n as Node3D).visible = false
	_build()
	# From the street through the wall: everything nearer than the wall is left out.
	_near = game.camera.near
	game.camera.near = 7.3
	look(Vector3(205.6, 2.15, MIDDLE.y), Vector3(195.0, 1.42, MIDDLE.y))
	zoom(27.0)
	lamp(Vector3(197.2, 3.9, MIDDLE.y - 2.4), 2.0, 8.0, Color("eaf6ff"))
	lamp(Vector3(197.2, 3.9, MIDDLE.y + 2.4), 2.0, 8.0, Color("eaf6ff"))
	hint("Was braucht das Auto hier?")
	for i in STEPS.size():
		_button(i)
	_update()


func _button(i: int) -> void:
	var b := add_button(STEPS[i], func() -> void: choose(i), 210, str(i + 1))
	for s: String in ["normal", "hover", "pressed"]:
		var sb := UiTheme.button("normal").duplicate() as StyleBoxFlat
		sb.bg_color = {"normal": COLOURS[i], "hover": (COLOURS[i] as Color).lightened(0.12), "pressed": (COLOURS[i] as Color).darkened(0.18)}[s]
		sb.set_corner_radius_all(22)
		b.add_theme_stylebox_override(s, sb)


## Where the middle of a part is along the car (0 is the bonnet), metres from its middle; the car faces +Z.
func _part_z(i: int) -> float:
	return _length * (0.36 - 0.24 * i)


## How high the car is there.
func _part_high(i: int) -> float:
	return _high * [0.62, 0.96, 1.0, 0.9][i]


## Portal, tiles on the far wall, and three coats for every part of the car.
func _build() -> void:
	var tiles := MeshKit.new()
	tiles.use("nosnow")
	tiles.box(Vector3(0, 2.0, 0), Vector3(0.06, 4.0, 19.0), Color("d5ecf5"))
	for k in 20:
		tiles.box(Vector3(0.035, 2.0, -9.5 + k), Vector3(0.01, 4.0, 0.035), Color("a9cfe0"))
	for k in 5:
		tiles.box(Vector3(0.035, 0.4 + k * 0.85, 0), Vector3(0.01, 0.035, 19.0), Color("a9cfe0"))
	tiles.box(Vector3(0.04, 1.0, 0), Vector3(0.012, 0.22, 19.0), Color("f28db2"))
	tiles.box(Vector3(0.04, 1.3, 0), Vector3(0.012, 0.1, 19.0), Color("5aa8f0"))
	tiles.box(Vector3(3.4, 0.015, 0), Vector3(6.6, 0.03, 19.0), Color("6a7078"))
	for s: float in [-1.0, 1.0]:
		tiles.box(Vector3(3.6 + s * 1.0, 0.05, 0), Vector3(0.12, 0.08, 19.0), Color("e8c23a"))
	put(tiles.commit(), Transform3D(Basis(), Vector3(191.9, 0.0, MIDDLE.y)))
	_portal = Node3D.new()
	scene.add_child(_portal)
	var kit := MeshKit.new()
	kit.use("nosnow")
	# Only its far leg: the near one would stand before what one has to look at.
	kit.box(Vector3(-1.95, 1.5, 0), Vector3(0.22, 3.0, 0.5), Color("e4e8ec"), Color("f4f6f8"))
	kit.box(Vector3(-1.95, 0.2, 0), Vector3(0.3, 0.4, 0.62), Color("2f5fa8"))
	kit.box(Vector3(-0.2, 3.0, 0), Vector3(3.8, 0.4, 0.62), Color("2f5fa8"), Color("4a7ac0"))
	kit.use("glow")
	kit.tri(Vector3(1.72, 2.72, -0.26), Vector3(1.72, 2.72, 0.26), Vector3(1.72, 2.4, 0), Color("ffd84a"))
	kit.tri(Vector3(1.72, 2.72, 0.26), Vector3(1.72, 2.72, -0.26), Vector3(1.72, 2.4, 0), Color("ffd84a"))
	kit.use("nosnow")
	kit.smooth = true
	for k in 6:
		kit.cylinder(Vector3(-1.5 + k * 0.6, 2.78, 0), 0.14, 0.03, 0.05, 10, Color("c9ced6"))
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	_portal.add_child(mi)
	_rollers.clear()
	for s: float in [-1.0, 1.0]:
		var r := MeshInstance3D.new()
		r.mesh = CityModels.wash_brush()
		r.position = Vector3(s * 1.7, 0.1, 0)
		_portal.add_child(r)
		_rollers.append(r)
	_roof_roller = Node3D.new()
	_roof_roller.position = Vector3(0, 2.6, 0)
	_portal.add_child(_roof_roller)
	var rr := MeshInstance3D.new()
	rr.mesh = CityModels.wash_brush()
	rr.transform = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(1.1, 0, 0))
	_roof_roller.add_child(rr)
	_coats.clear()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 5
	for i in PARTS:
		var three := []
		for coat in 3:
			three.append(put(_coat(i, coat, r2)))
		_coats.append(three)


## Mud, foam or water on one part of the car, on the side one sees and on top.
func _coat(i: int, coat: int, r: RandomNumberGenerator) -> Mesh:
	var kit := MeshKit.new()
	kit.use("nosnow")
	kit.smooth = true
	var w := car.width() * 0.5
	var h := _part_high(i)
	var long := _length * 0.125
	for k in [26, 40, 34][coat]:
		var on_top: bool = k % 3 == 0
		var z := _part_z(i) + r.randf_range(-long, long)
		var p: Vector3
		var flat: Vector3
		if on_top:
			p = Vector3(r.randf_range(-0.3, 0.92) * w, h - 0.01, z)
			flat = Vector3(1, 0.35, 1)
		else:
			p = Vector3(w * lerpf(1.0, 0.86, clampf((k % 7) / 7.0, 0, 1)) + 0.0, lerpf(0.34, h * 0.86, r.randf()), z)
			flat = Vector3(0.35, 1, 1)
			if p.y > _high * 0.62:
				p.x -= 0.14
		match coat:
			0:
				var s := r.randf_range(0.07, 0.17)
				kit.sphere(p, flat * s, [Color("6b4a2a"), Color("7d5a35"), Color("5a3c20")][k % 3], 4, 8)
			1:
				var s := r.randf_range(0.1, 0.2)
				kit.sphere(p, flat * s + Vector3.ONE * s * 0.35, [Color("ffffff"), Color("f4f8ff"), Color("fde8f2")][k % 3], 6, 10)
			2:
				var s := r.randf_range(0.018, 0.04)
				kit.sphere(p + Vector3(0.012 if not on_top else 0.0, 0.0, 0), Vector3(s, s * (1.0 if on_top else 1.7), s), Color("cfe9f4"), 4, 7)
	return kit.commit()


## What the part under the portal needs, -1 for nothing.
func current_step() -> int:
	return parts[part] if parts[part] < 3 else -1


## The machine waits for a decision.
func window_open() -> bool:
	return state == "ready"


func choose(i: int) -> void:
	if not active or state != "ready":
		return
	hud.pressed()
	_step = i
	_t = 0.0
	if i == parts[part]:
		state = "work"
		learned()
	else:
		state = "blunder"
		Sound.play("fail", null, -6.0)
		pop(["Schaum hilft hier nicht", "Bürsten? Hier?", "Wachs auf Dreck?"][i] if parts[part] != 2 or i != 1 else "Schon sauber", car.global_position + Vector3(1.0, _part_high(part) + 0.7, _part_z(part)), UiTheme.CREAM, 38)
		kick(0.08)
		remind()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	match state:
		"in":
			var k := clampf(_t / 1.6, 0.0, 1.0)
			car.place(ENTRY.lerp(MIDDLE, 1.0 - pow(1.0 - k, 2.0)), 0.0)
			if k >= 1.0:
				state = "ready"
				_next_part()
		"ready", "work", "blunder":
			left -= delta
			show_time(left, TIME)
			if state == "work":
				_working(delta)
				if _t >= WORK:
					_done_step()
			elif state == "blunder" and _t >= BLUNDER:
				state = "ready"
			if left <= 0.0 and state != "out":
				_leave()
		"out":
			var k := clampf(_t / 1.5, 0.0, 1.0)
			car.place(MIDDLE.lerp(EXIT, k * k), 0.0)
			if k >= 1.0:
				_finish()
				return
	_z = lerpf(_z, _part_z(part) if state != "out" else 7.0, 1.0 - exp(-delta * 9.0))
	_portal.global_position = Vector3(MIDDLE.x, 0.0, MIDDLE.y + _z)
	var brushing := state == "work" and _step == 1
	_rollers[1].visible = brushing      # the near one comes in from the side only to work
	for r in _rollers:
		r.rotate_y(delta * (22.0 if brushing else 1.5))
		r.position.x = lerpf(r.position.x, signf(r.position.x) * (car.width() * 0.5 + 0.42 if brushing else 1.7), 1.0 - exp(-delta * 12.0))
	_roof_roller.rotate_x(delta * (22.0 if brushing else 1.5))
	_roof_roller.position.y = lerpf(_roof_roller.position.y, _part_high(part) + 0.42 if brushing else 2.55, 1.0 - exp(-delta * 12.0))
	var on_car := Transform3D(Basis(Vector3.UP, car.yaw), car.global_position)
	for i in PARTS:
		for coat in 3:
			var m: MeshInstance3D = _coats[i][coat]
			m.visible = parts[i] == coat
			m.global_transform = on_car
	_update()


## Foam flies, brushes splash, wax glitters.
func _working(delta: float) -> void:
	if fmod(_t, 0.12) > delta:
		return
	var at := car.global_position + Vector3(car.width() * 0.5 + 0.1, rng.randf_range(0.4, _part_high(part)), _part_z(part) + rng.randf_range(-0.4, 0.4))
	match _step:
		0:
			GameFx.burst(world, "foam", at, Vector3(1, 0.5, 0), 0.7, Color("ffffff") if rng.randf() < 0.6 else Color("ffd6e8"))
			Sound.play("foam", null, -8.0)
		1:
			GameFx.burst(world, "water", at, Vector3(0.6, 1, 0), 0.8, Color(0, 0, 0, 0), 0.9)
			Sound.play("brush", null, -8.0)
		2:
			GameFx.burst(world, "star", at, Vector3(0.5, 1, 0), 0.8, Color(0, 0, 0, 0), 0.7)
			Sound.play("chime", null, -14.0, 1.6 + rng.randf() * 0.4)


func _done_step() -> void:
	parts[part] += 1
	beat += 1
	Sound.play("coin" if parts[part] == 3 else "pop", null, -9.0)
	if beat >= BEATS:
		pop("Blitzblank!", car.global_position + Vector3(1.0, _high + 0.9, 0), UiTheme.GOLD, 64)
		GameFx.burst(world, "confetti", car.global_position + Vector3(1.2, _high + 0.5, 0), Vector3.UP, 1.2)
		Sound.play("success", null, -4.0)
		_leave()
		return
	state = "ready"
	_next_part()


## The portal goes on to another part that is not finished yet.
func _next_part() -> void:
	var open := range(PARTS).filter(func(i: int) -> bool: return parts[i] < 3 and (i != part or parts.count(3) == PARTS - 1))
	part = open[rng.randi() % open.size()]
	Sound.play("creak", null, -18.0, 1.6)


func _leave() -> void:
	state = "out"
	_t = 0.0
	show_progress(-1.0)
	for b in hud.buttons.get_children():
		(b as Button).disabled = true


func _update() -> void:
	set_score("%d von %d" % [beat, BEATS])


func _finish() -> void:
	GameState.set_stat_max("wash_best", beat)
	var won := beat >= 10
	end({"won": won, "money": PRICE if beat == BEATS else 0, "joy": 8.0 + beat,
		"text": "%d von %d Schritten. %s" % [beat, BEATS, "Blitzblank! Toni erlässt dir den Preis." if beat == BEATS else ("Das Auto glänzt!" if won else "Ein paar Flecken sind geblieben.")]})


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		var i := [KEY_1, KEY_2, KEY_3].find(k.keycode)
		if i >= 0:
			choose(i)


func cleanup() -> void:
	game.camera.near = _near
	_rollers.clear()
	_coats.clear()
	for n in get_tree().get_nodes_in_group("wash_brushes"):
		(n as Node3D).visible = true
	if car and is_instance_valid(car):
		car.place(EXIT, 0.0)
