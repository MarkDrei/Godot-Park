class_name CraneGame
extends Minigame
## The scrapyard crane with Schrott-Siggi: the magnet hangs on a long rope and swings when the crane moves. Lower it on
## a wreck, carry it over the platform, let it settle, drop it: what lies straight stays, what sticks out too far
## tumbles down. Its shadow shows where it will fall. Seventy-five seconds; every wreck on the stack counts.

const TIME := 75.0
const STACK := Vector2(319.5, -196.0)
const TOWER := Vector2(328.0, -200.0)
const AREA := Rect2(310.5, -207.5, 17.5, 16.0)
const CLEAR := 3.0                 # metres the magnet hangs over the highest thing on the stack
const PACE := 7.5                  # metres per second at most
const LAYER := 0.92                # a wreck's height
const LONG := 1.45                 # metres a wreck may lie off the one below along it …
const WIDE := 0.72                 # … and across, and still stay
const WRECKS := [Vector2(313.2, -204.6), Vector2(317.9, -205.2), Vector2(322.6, -204.4), Vector2(312.6, -200.6), Vector2(326.0, -194.6),
	Vector2(312.8, -194.8), Vector2(318.2, -201.6), Vector2(325.6, -191.8)]

var wrecks: Array[Dictionary] = []   # {node, pos (Vector2), y, stacked}
var held := {}
var height := 0                      # wrecks on the stack
var target := Vector2.ZERO           # where the player wants the magnet
var pos := Vector2.ZERO              # where the crane has it
var sway := Vector2.ZERO             # … and how far it swings from there
var y := 5.0
var time := 0.0
var state := "move"                  # move, down, up, done
var _vel := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _magnet: MeshInstance3D
var _rope: MeshInstance3D
var _shadow: MeshInstance3D
var _crane: Node3D
var _falling: Array = []             # [wreck, speed, tumbles to (Vector2 or INF)]
var _aim := GameAim.new()


func _init() -> void:
	title = "Schrottkran"
	host_id = "siggi"
	tap_anywhere = false


func describe() -> String:
	return "Am Kran auf Schrott-Siggis Schrottplatz: Autowracks mit dem Magneten greifen und stapeln – 75 Sekunden."


func goal_done() -> bool:
	return GameState.stat("crane_best") >= 5


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and a.vehicle == null


## Where the magnet really is.
func at() -> Vector2:
	return pos + sway


func begin() -> void:
	time = 0.0
	height = 0
	held = {}
	state = "move"
	target = Vector2(319.5, -200.0)
	pos = target
	sway = Vector2.ZERO
	_vel = Vector2.ZERO
	_sway_v = Vector2.ZERO
	_falling.clear()
	y = 5.0
	_crane = get_tree().get_first_node_in_group("scrap_crane") as Node3D
	_magnet = put(CityModels.magnet())
	_rope = MeshInstance3D.new()
	_rope.mesh = MeshKit.new().commit()
	scene.add_child(_rope)
	var kit := MeshKit.new()
	kit.smooth = true
	kit.rod(Vector3.ZERO, Vector3(0, 1, 0), 0.035, 0.035, 8, Color("3a3a3e"), false)
	_rope.mesh = kit.commit()
	_shadow = GameFx.shadow(scene, 1.0)
	var pk := MeshKit.new()
	pk.box(Vector3(0, 0.1, 0), Vector3(4.8, 0.2, 2.6), Color("8a8f96"), Color("a4a9b0"))
	for k in 12:      # black and yellow round the edge
		pk.box(Vector3(-2.2 + k * 0.4, 0.13, 1.301), Vector3(0.4, 0.14, 0.01), Color("f2c230") if k % 2 else Color("26262a"))
		pk.box(Vector3(-2.2 + k * 0.4, 0.13, -1.301), Vector3(0.4, 0.14, 0.01), Color("f2c230") if k % 2 else Color("26262a"))
	pk.use("glow")
	for s: float in [-1.0, 1.0]:
		pk.box(Vector3(2.0 * s, 0.205, 0), Vector3(0.08, 0.012, 1.75), Color("ffd84a"))
		pk.box(Vector3(0, 0.205, 0.875 * s), Vector3(4.08, 0.012, 0.08), Color("ffd84a"))
	put(pk.commit(), Transform3D(Basis(), Vector3(STACK.x, 0.0, STACK.y)))
	var cols := [Color("a8432f"), Color("2f5aa8"), Color("6a8a4a"), Color("8a8a90"), Color("c08a3a"), Color("8a3a6a"), Color("3a8a8a"), Color("d0b84a")]
	wrecks.clear()
	for i in WRECKS.size():
		var p: Vector2 = WRECKS[i]
		var mi := put(CityModels.wreck(cols[i], i + 10), Transform3D(Basis(Vector3.UP, PI / 2 + rng.randf_range(-0.08, 0.08)), Vector3(p.x, 0.02, p.y)))
		wrecks.append({"node": mi, "pos": p, "y": 0.02, "stacked": false})
	actor.teleport(Vector3(TOWER.x - 1.0, 0, TOWER.y + 3.4))
	actor.visible = false
	keep_clear(Vector3(319.5, 0, -198), 11.0)
	_aim.per_px = 0.019
	_aim.limits = Rect2(-1000, -1000, 2000, 2000)
	_aim.key_speed = 0.0
	_aim.at = Vector2.ZERO
	host_say("Greifen, heben, stapeln. Und nichts kaputt machen – also, mehr als schon ist.", 3.5)
	hint("%s bewegt den Magneten" % ("Ziehen" if Controls.touch_mode else "Die Maus"))
	main_button("Greifen")
	_view(0.0)
	_draw()
	_update_score()


func _update_score() -> void:
	set_score("1 gestapelt" if height == 1 else "%d gestapelt" % height)


func game_input(event: InputEvent) -> void:
	var before := _aim.at
	if _aim.feed(event, hud.size):
		var d := _aim.at - before
		target += Vector2(d.x, -d.y)
	var mm := event as InputEventMouseMotion
	if mm and mm.device != InputEvent.DEVICE_ID_EMULATION and not Controls.touch_mode:
		# The magnet comes to where the mouse is, at the height it hangs.
		var o := game.camera.project_ray_origin(mm.position)
		var dir := game.camera.project_ray_normal(mm.position)
		if dir.y < -0.05:
			var p := o + dir * ((y - o.y) / dir.y)
			target = Vector2(p.x, p.z)
	elif clicked(event) and not Controls.touch_mode:
		press_down()
	elif unclicked(event) and not Controls.touch_mode:
		let_up()


func act() -> void:
	grab()


func _process(delta: float) -> void:
	if not active:
		return
	if state != "done":
		time += delta
		show_time(TIME - time, TIME)
	target += Input.get_vector("move_left", "move_right", "move_forward", "move_back") * PACE * 0.9 * delta
	target.x = clampf(target.x, AREA.position.x, AREA.end.x)
	target.y = clampf(target.y, AREA.position.y, AREA.end.y)
	# The crane follows, what hangs on it swings.
	var want := ((target - pos) * 3.2).limit_length(PACE) if state == "move" else Vector2.ZERO
	var was := _vel
	_vel = _vel.move_toward(want, delta * 16.0)
	pos += _vel * delta
	var steps := 3
	for i in steps:
		var d := delta / steps
		_sway_v += (-sway * 8.4 - _sway_v * 1.5 - (_vel - was) / maxf(delta, 0.0001) * 0.13) * d
		sway += _sway_v * d
	var up := top() + CLEAR
	match state:
		"move":
			y = move_toward(y, up, delta * 4.0)
		"down":
			var goal := _grab_height()
			y = move_toward(y, goal, delta * 7.5)
			if absf(y - goal) < 0.03:
				_pick()
				state = "up"
		"up":
			y = move_toward(y, up, delta * 6.0)
			if absf(y - up) < 0.05:
				state = "move"
	for f: Array in _falling.duplicate():
		_fall(f, delta)
	_draw()
	_view(delta)
	if time >= TIME and state != "done" and _falling.is_empty():
		_finish()


## The height of the highest wreck on the stack.
func top() -> float:
	return 0.2 + height * LAYER


func _view(delta: float) -> void:
	var up := height * 0.42
	var mid := Vector3(lerpf(319.3, at().x, 0.3), 0, lerpf(-198.6, at().y, 0.25))
	var eye := mid + Vector3(-0.8, 9.6 + up, 14.0)
	if delta <= 0.0:
		look(eye, mid + Vector3(0, 0.9 + up, 0))
	else:
		glide(eye, mid + Vector3(0, 0.9 + up, 0), delta, 3.0)
	zoom(42.0)


## Magnet, rope, crane, what it holds and its shadow.
func _draw() -> void:
	var p := at()
	var trolley := Vector3(pos.x, 12.6, pos.y)
	var hang := Vector3(p.x, y, p.y)
	var axis := (trolley - hang).normalized()
	var x := Vector3.RIGHT
	var z := x.cross(axis).normalized()
	x = axis.cross(z)
	_magnet.global_transform = Transform3D(Basis(x, axis, z), hang)
	_rope.global_transform = Transform3D(Basis(x, axis * hang.distance_to(trolley), z), hang + axis * 0.3)
	if _crane:
		_crane.rotation.y = atan2(pos.x - TOWER.x, pos.y - TOWER.y)
	if not held.is_empty():
		var n: MeshInstance3D = held["node"]
		n.global_transform = Transform3D(Basis(x, axis, z) * Basis(Vector3.UP, PI / 2), hang - axis * 1.13)
	# Under it: a round shadow for the magnet, a long one for a wreck.
	var ground := 0.03
	if absf(p.x - STACK.x) < 2.6 and absf(p.y - STACK.y) < 1.5:
		ground = top() + 0.03
	elif held.is_empty():
		for w: Dictionary in wrecks:
			if not w["stacked"] and absf(p.x - (w["pos"] as Vector2).x) < 1.9 and absf(p.y - (w["pos"] as Vector2).y) < 0.85:
				ground = float(w["y"]) + 0.92
	_shadow.global_transform = Transform3D(Basis().scaled(Vector3(2.3, 1, 1.15) if not held.is_empty() else Vector3(0.95, 1, 0.95)), Vector3(p.x, ground, p.y))
	_shadow.visible = state != "down"


## The free wreck under the magnet (not on the stack), or {}.
func wreck_below() -> Dictionary:
	var best := {}
	var best_d := INF
	for w: Dictionary in wrecks:
		if w["stacked"] or w == held or w.get("falls", false):
			continue
		var d := (w["pos"] as Vector2) - at()
		if absf(d.x) < 1.9 and absf(d.y) < 1.15 and d.length() < best_d:
			best_d = d.length()
			best = w
	return best


func _grab_height() -> float:
	var w := wreck_below()
	return float(w["y"]) + 1.15 if not w.is_empty() else 0.45


## The main button: lower and grab, or let go.
func grab() -> void:
	if not active or state != "move":
		return
	if held.is_empty():
		state = "down"
		Sound.play("creak", _magnet.global_position, 0.0, 0.7)
	else:
		_drop()


func _pick() -> void:
	var w := wreck_below()
	var p := _magnet.global_position
	if w.is_empty():
		Sound.play("bump", p, 0.0, 0.8)
		GameFx.burst(world, "dust", p + Vector3(0, -0.4, 0), Vector3.UP, 1.2, Color(0, 0, 0, 0), 1.4)
		pop("Daneben", p + Vector3(0, 0.8, 0), UiTheme.CREAM, 38)
		remind()
		return
	held = w
	learned()
	_main.text = "Loslassen"
	Sound.play("clang", p, 3.0, 0.6)
	GameFx.burst(world, "spark", p + Vector3(0, -0.4, 0), Vector3.UP, 1.2, Color(0, 0, 0, 0), 1.6)
	kick(0.06)


func _drop() -> void:
	var w := held
	held = {}
	w["pos"] = at()
	w["y"] = (w["node"] as Node3D).global_position.y
	w["falls"] = true
	(w["node"] as Node3D).rotation = Vector3(0, PI / 2, 0)
	_falling.append([w, 0.0, Vector2.INF])
	_main.text = "Greifen"


## A wreck on its way down: onto the stack, beside it, or tumbling off it.
func _fall(f: Array, delta: float) -> void:
	var w: Dictionary = f[0]
	var node: Node3D = w["node"]
	f[1] += 18.0 * delta
	w["y"] = float(w["y"]) - float(f[1]) * delta
	var p: Vector2 = w["pos"]
	if f[2] != Vector2.INF:      # tumbling down beside the stack
		p = p.move_toward(f[2], delta * 5.5)
		w["pos"] = p
		node.rotation.x += delta * 2.6 * signf((f[2] as Vector2).y - STACK.y)
	var over: bool = absf(p.x - STACK.x) < 4.0 and absf(p.y - STACK.y) < 1.8 and f[2] == Vector2.INF
	var floor_y := (0.2 + height * LAYER + 0.02) if over else 0.02
	if float(w["y"]) <= floor_y and (f[2] == Vector2.INF or p.distance_to(f[2]) < 0.1):
		w["y"] = floor_y
		node.rotation = Vector3(0, PI / 2, 0)
		var below := _top_middle()
		if over and absf(p.x - below.x) <= LONG and absf(p.y - below.y) <= WIDE:
			w["stacked"] = true
			height += 1
			_landed(w, true, p.distance_to(below))
		elif over:
			var side := signf(p.y - below.y) if absf(p.y - below.y) > WIDE else (1.0 if p.y > -197.0 else -1.0)
			f[1] = -2.5
			f[2] = Vector2(clampf(p.x, STACK.x - 2.5, STACK.x + 2.5), STACK.y + side * 2.9)
			Sound.play("clang", node.global_position, 2.0, 0.5)
			Sound.play("aww", null, -8.0)
			pop("Rutscht ab!", node.global_position + Vector3(0, 1.4, 0), UiTheme.CREAM, 42)
			return
		else:
			_landed(w, false, 0.0)
		w["falls"] = false
		_falling.erase(f)
	node.global_position = Vector3(p.x, w["y"], p.y)


## The middle of what the next wreck has to lie on.
func _top_middle() -> Vector2:
	var best := STACK
	var y0 := 0.0
	for w: Dictionary in wrecks:
		if w["stacked"] and float(w["y"]) > y0:
			y0 = w["y"]
			best = w["pos"]
	return best


func _landed(w: Dictionary, on_stack: bool, off: float) -> void:
	var p := Vector3((w["pos"] as Vector2).x, w["y"], (w["pos"] as Vector2).y)
	Sound.play("clang", p, 4.0, 0.45)
	Sound.play("bump", p, 3.0, 0.7)
	for s: float in [-1.0, 1.0]:
		GameFx.burst(world, "dust", p + Vector3(1.6 * s, 0.1, 0.6), Vector3(s, 0.4, 0.4), 1.4, Color(0, 0, 0, 0), 1.7)
	kick(0.22)
	if on_stack:
		var neat := off < 0.3
		pop("%d" % height, p + Vector3(0, 1.5, 0), UiTheme.GOLD if neat else UiTheme.CREAM, 64 if neat else 52)
		if neat:
			GameFx.burst(world, "star", p + Vector3(0, 1.0, 0), Vector3.UP, 1.4, Color(0, 0, 0, 0), 1.8)
		host_say(["Sitzt!", "Saubere Arbeit!", "Noch einer!"][height % 3], 1.5)
	_update_score()


func _finish() -> void:
	state = "done"
	_main.disabled = true
	GameState.set_stat_max("crane_best", height)
	end_after(0.8, {"won": height >= 5, "money": height * 100, "joy": 10.0 + height * 2.0,
		"text": "%d Wracks gestapelt! %s" % [height, "Siggi: „Du kannst bei mir anfangen!“" if height >= 5 else "Siggi: „Na, das Stapeln üben wir noch.“"]})


func cleanup() -> void:
	wrecks.clear()
	held = {}
	_falling.clear()
	if is_instance_valid(_crane):
		_crane.rotation.y = PI
	go_home()
