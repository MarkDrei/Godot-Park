class_name ArcadeGame
extends Minigame
## A machine in the arcade hall of the Kirmes (doc/kirmes.md): the camera goes up to the cabinet until its screen
## fills the picture, and on it runs a little 2D game in big pixels (240 × 180, ArcadeArt). First its title with the
## high-score table (the fair people's scores are the ones to beat), a tap starts it; tickets by the score.
## Subclasses play it in step(), draw it in draw_screen() and set `score` and `over`.

const SCREEN := Vector2(240, 180)
## The best scores of the fair people per machine (the player has to beat the first).
const TABLE := {
	"snake": [["Sascha", 420], ["Aylin", 310], ["Lothar", 190], ["Zora", 120], ["Max", 60]],
	"astro": [["Sascha", 1800], ["Geister-Gustav", 1250], ["Dieter", 900], ["Rita", 500], ["Erna", 200]],
	"bricks": [["Sascha", 2600], ["Claudette", 1900], ["Moritz", 1100], ["Karl", 700], ["Bernd", 300]],
}
const FOV := 42.0
const SHARE := 0.74          # how much of the picture's height the screen takes
const SWIPE := 22.0          # canvas pixels a finger moves for a turn

var machine := ""            # snake | astro | bricks (stat "arcade_<id>")
var cabinet := Vector3.ZERO  # where the player stands, in front of the screen
var score := 0
var over := false
var state := "title"         # title | play | over
var aim := GameAim.new()     # paddle and cannon: x from -1 to 1
var colour := Color("4ff3ff")    # the machine's own
var keys := {"left": false, "right": false, "up": false, "down": false, "fire": false}
var _screen: Control
var _front: Transform3D      # the middle of the screen, +Z out of it
var _stick: Node3D
var _knob: Node3D
var _lean := Vector2.ZERO
var _step := 0.0
var _t := 0.0
var _swipe := Vector2.ZERO
var _sparks: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _jolt := 0.0
var _was_best := 0
## The old code (up up down down left right left right) shows a bonus picture: an easter egg.
const RETRO := ["up", "up", "down", "down", "left", "right", "left", "right"]
var _code: Array[String] = []
var bonus := 0.0


func _init() -> void:
	cost = 50


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.fair != null


func host_available() -> bool:
	return Fair.open_now(world)


func unavailable_text() -> String:
	return "geschlossen"


## Best score of the player on this machine.
func best() -> int:
	return GameState.stat("arcade_" + machine)


## The table with the player's best in it: [[name, score, is_player], ...] best first.
func table() -> Array:
	var out := []
	for e: Array in TABLE[machine]:
		out.append([e[0], e[1], false])
	if best() > 0:
		out.append(["Du", best(), true])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out.slice(0, 6)


func first_place() -> bool:
	return best() > TABLE[machine][0][1]


func begin() -> void:
	score = 0
	over = false
	state = "title"
	_t = 0.0
	_step = 0.0
	_jolt = 0.0
	_swipe = Vector2.ZERO
	_sparks.clear()
	_pops.clear()
	for k: String in keys:
		keys[k] = false
	aim.limits = Rect2(-1, 0, 2, 0)
	aim.per_px = 0.0042
	aim.key_speed = 1.7
	aim.at = Vector2.ZERO
	actor.teleport(cabinet)
	actor.face(cabinet + Vector3(0, 0, -2), true)
	actor.visible = false
	keep_clear(cabinet, 1.6)
	_build_cabinet()
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.draw.connect(_draw_all)
	hud.add_child(_screen)
	hud.move_child(_screen, 0)
	var tube := ColorRect.new()
	tube.set_anchors_preset(Control.PRESET_FULL_RECT)
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://src/shaders/crt.gdshader")
	tube.material = glass
	_screen.add_child(tube)
	reset_game()
	main_button("Start")
	hint(help_text())
	_code.clear()
	bonus = 0.0
	hud.bare = true      # the points stand on the machine's screen
	look(cabinet + Vector3(0.9, 1.95, 1.4), _front.origin)
	zoom(56.0)
	_place_screen()


## The machine up close, in front of the one in the hall.
func _build_cabinet() -> void:
	var at := Transform3D(Basis(), Vector3(cabinet.x, fair_floor(), cabinet.z - 1.3))
	put(FairModels.arcade_cabinet(colour.darkened(0.15) if machine != "bricks" else colour), at * Transform3D(Basis(), Vector3(0, 0, 0.012)))
	_front = at * FairModels.CABINET_SCREEN
	_stick = Node3D.new()
	scene.add_child(_stick)
	var board := at * Transform3D(Basis(Vector3.RIGHT, 0.385), Vector3(0, 1.025, 0.397))
	_stick.global_transform = board * Transform3D(Basis(), Vector3(-0.17, 0.02, 0.05))
	var kit := MeshKit.new()
	kit.use("lacquer", 0.3)
	kit.smooth = true
	kit.rod(Vector3.ZERO, Vector3(0, 0.05, 0), 0.009, 0.009, 9, Color("c9ced6"))
	kit.sphere(Vector3(0, 0.062, 0), Vector3(0.027, 0.027, 0.027), Color("e8442e"), 11, 18)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	_stick.add_child(mi)
	_knob = Node3D.new()
	scene.add_child(_knob)
	_knob.global_transform = board * Transform3D(Basis(), Vector3(0.15, 0.02, 0.025))
	var bk := MeshKit.new()
	bk.use("lacquer", 0.3)
	bk.smooth = true
	bk.cylinder(Vector3(0, 0, 0), 0.022, 0.026, 0.024, 20, Color("ffd84a"))
	var bi := MeshInstance3D.new()
	bi.mesh = bk.commit()
	_knob.add_child(bi)
	lamp(_front * Vector3(0, 0, 0.55), 0.7, 2.2, colour.lerp(Color.WHITE, 0.4))


## The hall's floor lies on the ground like a slab.
func fair_floor() -> float:
	return world.map.height_at(cabinet.x, cabinet.z) + 0.16


## The camera's place before the screen, which lies a little above the middle of the picture.
func _view() -> Array:
	var h: float = FairModels.CABINET_SCREEN_SIZE.y / SHARE
	var size := hud.size if is_instance_valid(hud) else Vector2(1280, 720)
	h = maxf(h, FairModels.CABINET_SCREEN_SIZE.x / 0.94 * size.y / maxf(size.x, 1.0))
	var far := h * 0.5 / tan(deg_to_rad(FOV * 0.5))
	var low := _front.basis.y * h * 0.062
	return [_front.origin + _front.basis.z * far - low, _front.origin - low]


## The 2D picture lies exactly on the cabinet's screen.
func _place_screen() -> void:
	if not is_instance_valid(_screen):
		return
	var cam := game.camera
	var half: Vector2 = FairModels.CABINET_SCREEN_SIZE * 0.5
	var a := cam.unproject_position(_front * Vector3(-half.x, half.y, 0))
	var b := cam.unproject_position(_front * Vector3(half.x, -half.y, 0))
	_screen.position = a
	_screen.size = (b - a).max(Vector2(8, 6))


## From the title into the game.
func play() -> void:
	if state != "title" or not active:
		return
	state = "play"
	_step = 0.0
	Sound.play("eat8", null, -8.0, 1.5)
	started()


func act() -> void:
	if state == "title":
		if _t > 0.25:
			play()
	elif state == "play":
		fire()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if state != "title":
		aim.tick(delta)
	for k: String in ["left", "right", "up", "down"]:
		var down := Input.is_action_pressed({"left": "move_left", "right": "move_right", "up": "move_forward", "down": "move_back"}[k])
		if down and not keys[k] and state == "play":
			turned(k)      # a gamepad's stick; a key has come as an event already
		keys[k] = down
	keys["fire"] = holding
	if state == "title" and (keys["left"] or keys["right"] or keys["up"] or keys["down"]) and _t > 0.4:
		play()
	bonus = maxf(0.0, bonus - delta)
	_jolt = move_toward(_jolt, 0.0, delta * 3.0)
	if state == "play":
		_step = minf(_step + delta, 0.25)
		while _step >= 1.0 / 60.0:
			_step -= 1.0 / 60.0
			step(1.0 / 60.0)
			if over:
				_game_over()
				break
		if not active:
			return
	for list: Array in [_sparks, _pops]:
		for k in range(list.size() - 1, -1, -1):
			var e: Dictionary = list[k]
			e["t"] += delta
			e["p"] += (e["v"] as Vector2) * delta
			e["v"].y += float(e["g"]) * delta
			if e["t"] > e["life"]:
				list.remove_at(k)
	# Stick and button go along with the player's hands.
	var want := Vector2(float(keys["right"]) - float(keys["left"]), float(keys["up"]) - float(keys["down"]))
	if want == Vector2.ZERO and state == "play":
		want = stick()
	_lean = _lean.lerp(want, 1.0 - exp(-delta * 18.0))
	(_stick.get_child(0) as Node3D).rotation = Vector3(-_lean.y * 0.4, 0, -_lean.x * 0.4)
	(_knob.get_child(0) as Node3D).position.y = -0.011 if holding else 0.0
	var v := _view()
	glide(v[0], v[1], delta, 5.0)
	zoom(FOV, delta, 5.0)
	if _view_from.distance_to(v[0]) < 0.004:
		look(v[0], v[1])
		zoom(FOV)
	_place_screen()
	_screen.queue_redraw()


## A direction pressed: part of the retro code?
func code_key(k: String) -> void:
	if not k in ["up", "down", "left", "right"]:
		return
	_code.append(k)
	if _code.size() > RETRO.size():
		_code.pop_front()
	if _code == RETRO:
		bonus = 6.0
		_code.clear()
		GameState.set_stat("retro_code", 1)
		Sound.play("achievement", null, -4.0)


func game_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		var k: String = {KEY_W: "up", KEY_UP: "up", KEY_S: "down", KEY_DOWN: "down", KEY_A: "left", KEY_LEFT: "left",
			KEY_D: "right", KEY_RIGHT: "right"}.get((event as InputEventKey).keycode, "")
		if k != "":
			code_key(k)
			turned(k)
		return
	aim.feed(event, hud.size)
	# Swipes: every so many pixels in one direction are a turn; the finger may stay on the glass.
	var by := dragged(event)
	if by == Vector2.ZERO:
		if clicked(event):
			_swipe = Vector2.ZERO
		return
	_swipe += by
	if _swipe.length() > SWIPE and maxf(absf(_swipe.x), absf(_swipe.y)) > 1.3 * minf(absf(_swipe.x), absf(_swipe.y)):
		var k := ("right" if _swipe.x > 0.0 else "left") if absf(_swipe.x) > absf(_swipe.y) else ("down" if _swipe.y > 0.0 else "up")
		_swipe = Vector2.ZERO
		code_key(k)
		turned(k)


# --- What happens on the screen ---------------------------------------------------------------------

## Bits fly from a place on the screen.
func sparks(p: Vector2, col: Color, n := 8, speed := 60.0, size := 2.0, gravity := 0.0) -> void:
	for i in n:
		var a := rng.randf() * TAU
		_sparks.append({"p": p, "v": Vector2(cos(a), sin(a)) * speed * rng.randf_range(0.35, 1.0), "g": gravity, "t": 0.0, "life": rng.randf_range(0.25, 0.6), "col": col, "size": size})


## A number rises from there.
func points(p: Vector2, value: int, col := Color("ffffff")) -> void:
	_pops.append({"p": p, "v": Vector2(0, -26), "g": 30.0, "t": 0.0, "life": 0.7, "col": col, "text": "+%d" % value})


func jolt(amount: float) -> void:
	_jolt = maxf(_jolt, amount)


func _draw_all() -> void:
	var c := _screen
	var s := c.size.x / SCREEN.x
	c.clip_contents = true
	if _jolt > 0.0:
		c.draw_set_transform(Vector2(sin(_t * 71.0), cos(_t * 57.0)) * _jolt * 4.0 * s)
	draw_screen(c, s)
	for e: Dictionary in _sparks:
		var left := 1.0 - float(e["t"]) / float(e["life"])
		var d := float(e["size"]) * (0.4 + 0.6 * left)
		ArcadeArt.block(c, s, e["p"].x - d * 0.5, e["p"].y - d * 0.5, d, d, Color(e["col"], minf(1.0, left * 2.0)))
	for e: Dictionary in _pops:
		ArcadeArt.text(c, s, e["p"].x, e["p"].y, e["text"], Color(e["col"], minf(1.0, 2.0 - 2.0 * float(e["t"]) / float(e["life"]))), 1.0, true)
	c.draw_set_transform(Vector2.ZERO)
	# The points and the score to beat.
	if state != "title":
		ArcadeArt.block(c, s, 0, 0, SCREEN.x, 10, Color(0, 0, 0, 0.78))
		ArcadeArt.text(c, s, 7, 1.6, "%d" % score, Color.WHITE, 1.4)
		var goal := maxi(TABLE[machine][0][1], best())
		var line := "%s %d" % ["Du" if best() > int(TABLE[machine][0][1]) else str(TABLE[machine][0][0]), goal]
		ArcadeArt.text(c, s, SCREEN.x - 7 - ArcadeArt.width(line, 1.4), 1.6, line, colour, 1.4)
	if state == "title":
		_draw_title(c, s)
	elif state == "over":
		_draw_over(c, s)
	if bonus > 0.0:
		_draw_bonus(c, s)


func _draw_title(c: Control, s: float) -> void:
	ArcadeArt.block(c, s, 0, 0, SCREEN.x, SCREEN.y, Color(0.01, 0.01, 0.04, 0.72))
	var size := minf(5.0, 214.0 / ArcadeArt.width(title, 1.0))
	size = floorf(size * 2.0) * 0.5
	for k in 3:
		ArcadeArt.text(c, s, SCREEN.x * 0.5 + (2 - k), 22 + (2 - k) + 1.5 * sin(_t * 2.0), title, [colour.darkened(0.72), colour.darkened(0.4), Color.WHITE.lerp(colour, 0.35)][k], size, true)
	_draw_table(c, s, 66)
	if fmod(_t, 1.0) < 0.68:
		ArcadeArt.text(c, s, SCREEN.x * 0.5, 156, "Tippen zum Start" if Controls.touch_mode else "Knopf zum Start", Color("ffd84a"), 2.0, true)


func _draw_table(c: Control, s: float, y: float) -> void:
	ArcadeArt.text(c, s, SCREEN.x * 0.5, y, "Highscore", colour, 2.0, true)
	var i := 0
	for e: Array in table():
		var mine: bool = e[2]
		var col: Color = Color("ffd84a") if mine else Color(0.82, 0.86, 0.95)
		if mine and state == "over" and fmod(_t, 0.4) < 0.14:
			col = Color.WHITE
		ArcadeArt.text(c, s, 58, y + 17 + i * 10, "%d. %s" % [i + 1, e[0]], col, 1.4)
		ArcadeArt.text(c, s, 184 - ArcadeArt.width(str(e[1]), 1.4), y + 17 + i * 10, str(e[1]), col, 1.4)
		i += 1


func _draw_over(c: Control, s: float) -> void:
	ArcadeArt.block(c, s, 0, 9, SCREEN.x, SCREEN.y, Color(0.01, 0.01, 0.04, 0.78))
	ArcadeArt.text(c, s, SCREEN.x * 0.5, 22, "Neuer Rekord!" if score > _was_best and score > 0 else "Game over", Color("ffd84a") if score > _was_best and score > 0 else Color("ff4f6a"), 3.0, true)
	ArcadeArt.text(c, s, SCREEN.x * 0.5, 45, "%d Punkte" % score, Color.WHITE, 2.0, true)
	_draw_table(c, s, 68)


## The bonus picture: the park's bronze duck with a crown, in big pixels.
func _draw_bonus(c: Control, s: float) -> void:
	ArcadeArt.block(c, s, 40, 20, 160, 140, Color("1a1430"))
	ArcadeArt.sprite(c, s, 126, 82, "duck", 7.0)
	ArcadeArt.text(c, s, 120, 144, "Quak! Geheimcode", Color("ffd84a"), 2.0, true)


func _game_over() -> void:
	state = "over"
	_t = 0.0
	_was_best = best()
	if _main:
		_main.visible = false
	hint("")
	var was_first := first_place()
	GameState.set_stat_max("arcade_" + machine, score)
	var tickets := score_tickets()
	var text := "%d Punkte." % score
	if first_place() and not was_first:
		text += " Platz 1 der Highscore-Liste! Sascha staunt."
	elif best() == score and score > 0:
		text += " Neuer persönlicher Rekord!"
	FairPass.stamp("arcade")
	var firsts := 0
	for m: String in TABLE:
		if GameState.stat("arcade_" + m) > TABLE[m][0][1]:
			firsts += 1
	GameState.set_stat_max("arcade_firsts", firsts)
	if tickets > 0:
		GameState.add_tickets(tickets, title)
		text += "\n\nDu gewinnst %d Ticket%s." % [tickets, "" if tickets == 1 else "s"]
	end_after(3.2, {"won": first_place(), "joy": 10.0 + tickets, "text": text})


func cleanup() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	actor.visible = true


# --- Override --------------------------------------------------------------------------

func reset_game() -> void:
	pass


## The title is over: the main button gets its word for the game.
func started() -> void:
	pass


func step(_dt: float) -> void:
	pass


## The button (or a tap) during the game.
func fire() -> void:
	pass


## A direction was pressed or swiped: "left", "right", "up", "down".
func turned(_way: String) -> void:
	pass


## Where the machine's stick leans while a finger or the mouse steers.
func stick() -> Vector2:
	return Vector2.ZERO


func draw_screen(_c: Control, _s: float) -> void:
	pass


func help_text() -> String:
	return ""


func score_tickets() -> int:
	return score / 100


func goal_done() -> bool:
	return first_place()
