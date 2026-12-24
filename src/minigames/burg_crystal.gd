class_name BurgCrystal
extends Minigame
## Meister Morwen's crystal ball (doc/burg.md): the mist in the ball lights up in a row of colours, each with its
## own tone; then the player repeats the row on the four gems. Each round the row grows by one and gets a little
## quicker; a mistake ends the game. 0,50 € per round from the fourth on. "Gedächtnis eines Zauberers": a row of eight.

const COLORS := {"Rot": Color("ff4a3a"), "Blau": Color("3a8aff"), "Grün": Color("4ae05a"), "Gelb": Color("ffd23a")}
const TONES := {"Rot": 0.75, "Blau": 1.0, "Grün": 1.26, "Gelb": 1.5}
const REST := Color("7a5ab8")
const START := 3
const ON := 0.55
const OFF := 0.2

var row: Array[String] = []
var typed := 0
var state := "show"             # show, input, done
var t := 0.0
var shown := -1                 # the colour of the row that is lit right now
var ball: MeshInstance3D
var ball_pos := Vector3.ZERO
var best := 0
var _shine: OmniLight3D
var _glass: ShaderMaterial
var _glow := 0.0
var _hold := 0.0                # seconds the ball stays bright
var _colour := REST
var _gems := {}                 # colour -> Button


func _init() -> void:
	title = "Die Kristallkugel"
	host_id = "morwen"
	cost = 100


func describe() -> String:
	return "Merk dir die Lichter in Meister Morwens Kristallkugel. Einsatz 1 €."


func goal_done() -> bool:
	return GameState.stat("crystal_best") >= 8


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "In die Kristallkugel schauen (%s)" % GameState.format_money(cost)


func begin() -> void:
	var mg := BurgLayout.place("magician")
	var turn := PI * 0.25
	var front := Vector3(0, 0, 1).rotated(Vector3.UP, turn)
	var side := Vector3.UP.cross(front)
	ball_pos = Vector3(mg.x, world.map.walk_height(mg.x, mg.y) + 1.05, mg.y) + front * 0.3
	ball = MeshInstance3D.new()
	var kit := MeshKit.new()
	kit.use("glow")
	kit.smooth = true
	kit.sphere(Vector3.ZERO, Vector3(0.232, 0.232, 0.232), Color.WHITE, 24, 44)
	ball.mesh = kit.commit()
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://src/shaders/crystal.gdshader")
	ball.material_override = _glass
	add_child(ball)
	ball.global_position = ball_pos
	_shine = OmniLight3D.new()   # its colour falls on the table and the magician
	_shine.omni_range = 3.4
	_shine.light_energy = 0.0
	_shine.position = Vector3(0, 0.3, 0.1)
	ball.add_child(_shine)
	var at := ball_pos + front * 2.4 + side * 1.2
	actor.teleport(Vector3(at.x, world.map.walk_height(at.x, at.z), at.z))
	actor.face(ball_pos, true)
	actor.visible = false
	var h := host()
	if h:
		# Morwen behind the ball, his hands round it.
		h.teleport(Vector3(mg.x, world.map.walk_height(mg.x, mg.y), mg.y) - front * 0.42)
		h.face(ball_pos, true)
		h.custom_motion = true
	look(ball_pos + front * 1.5 + side * 0.12 + Vector3(0, 0.36, 0), ball_pos + Vector3(0, 0.2, 0))
	zoom(44.0)
	var shade := Shade.new()
	hud.add_child(shade)
	hud.move_child(shade, 0)
	row.clear()
	for i in START:
		_grow()
	best = 0
	_glow = 0.0
	_set_colour(REST)
	hud.aside = true
	host_say("Schau in die Kugel … und merk dir, was du siehst.", 3.0)
	_gems.clear()
	for c: String in COLORS:
		_gems[c] = _gem(c)
	_start_show()


## One more colour, not three times the same in a row.
func _grow() -> void:
	var c: String = COLORS.keys()[rng.randi() % 4]
	while row.size() >= 2 and row[-1] == c and row[-2] == c:
		c = COLORS.keys()[rng.randi() % 4]
	row.append(c)


func _gem(c: String) -> Button:
	var b := add_button(c, func() -> void: press_color(c), 150, str(COLORS.keys().find(c) + 1))
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := UiTheme.button("normal").duplicate() as StyleBoxFlat
		var col: Color = COLORS[c]
		sb.bg_color = {"normal": col.lightened(0.05), "hover": col.lightened(0.15), "pressed": col.lightened(0.55), "disabled": Color(col.darkened(0.45), 0.85)}[s]
		sb.set_corner_radius_all(36)
		sb.border_color = col.lightened(0.5) if s != "disabled" else col.darkened(0.25)
		sb.set_border_width_all(3)
		b.add_theme_stylebox_override(s, sb)
	b.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0.55))
	return b


func _start_show() -> void:
	state = "show"
	t = -0.9 if best == 0 else -0.55
	shown = -1
	typed = 0
	for c: String in _gems:
		(_gems[c] as Button).disabled = true
	var dots: Array[int] = []
	dots.resize(row.size())
	set_pips(dots)


func _pace() -> float:
	return maxf(0.62, pow(0.965, row.size() - START))


func _process(delta: float) -> void:
	if not active:
		return
	_hold -= delta
	_glow = move_toward(_glow, 1.0 if _hold > 0.0 else 0.0, delta * (9.0 if _hold > 0.0 else 4.5))
	_glass.set_shader_parameter("glow", _glow)
	_glass.set_shader_parameter("colour", REST.lerp(_colour, smoothstep(0.0, 0.5, _glow)))   # back to its own mist in between
	_shine.light_energy = 0.25 + 2.2 * _glow
	var h := host()
	if h:
		var a := world.burg.time * 1.4
		var side := Vector3(cos(h.yaw), 0, -sin(h.yaw))
		h.puppet = {"bend": 0.2, "head": 0.16, "l": ball_pos + side * (0.31 + 0.02 * sin(a)) + Vector3(0, 0.1 + 0.05 * sin(a * 0.7), 0),
			"r": ball_pos - side * (0.31 + 0.02 * sin(a + 1.0)) + Vector3(0, 0.1 + 0.05 * sin(a * 0.7 + 2.0), 0)}
	if state != "show":
		return
	t += delta
	if t < 0.0:
		return
	var step := (ON + OFF) * _pace()
	var i := int(t / step)
	if i >= row.size():
		if t > row.size() * step + 0.1:
			_your_turn()
		return
	if i != shown:
		shown = i
		_light(row[i], ON * _pace())


## The ball lights up in colour c, its tone sounds, its gem glows.
func _light(c: String, secs: float) -> void:
	_set_colour(COLORS[c])
	_hold = secs
	_glow = maxf(_glow, 0.4)
	Sound.play("chime", null, -3.0, TONES[c])
	var b: Button = _gems.get(c)
	if b:
		b.modulate = Color(1.9, 1.9, 1.9)
		b.create_tween().tween_property(b, "modulate", Color.WHITE, secs + 0.1)


func _set_colour(c: Color) -> void:
	_colour = c
	_shine.light_color = c


func _your_turn() -> void:
	state = "input"
	_set_colour(REST)
	for c: String in _gems:
		(_gems[c] as Button).disabled = false
	if best == 0:
		hint("Jetzt du: dieselbe Reihe")


func press_color(c: String) -> void:
	if state != "input":
		return
	hud.pressed()
	if row[typed] != c:
		state = "done"
		Sound.play("crack", ball_pos, -2.0)
		Sound.play("fail", null, -6.0)
		_set_colour(Color("2a1a3a"))
		_hold = 0.0
		var dots := _dots()
		dots[typed] = GameHud.Pips.MISS
		set_pips(dots)
		var right: String = row[typed]
		later(0.8, func() -> void: _light(right, 0.9))   # what it would have been
		later(1.2, _finish)
		return
	_light(c, 0.28)
	typed += 1
	set_pips(_dots())
	learned()
	if typed >= row.size():
		best = row.size()
		state = "pause"
		Sound.play("coin", null, -8.0)
		GameFx.burst(self, "spark", ball_pos + Vector3(0, 0.2, 0), Vector3.UP, 0.8, Color(0, 0, 0, 0), 0.35)
		host_say(["Gut gesehen.", "Die Kugel ist zufrieden.", "Bemerkenswert …"][rng.randi() % 3], 1.8)
		_grow()
		later(0.7, _start_show)


func _dots() -> Array[int]:
	var dots: Array[int] = []
	for i in row.size():
		dots.append(GameHud.Pips.HIT if i < typed else GameHud.Pips.LEFT)
	return dots


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4].find(k.keycode)
		if i >= 0:
			press_color(COLORS.keys()[i])


func _finish() -> void:
	GameState.set_stat_max("crystal_best", best)
	var rounds := maxi(0, best - START)
	var per := 100 if BurgStories.staff() >= 7 else 50   # the staff shines again: Morwen pays double
	end_after(0.9, {"won": best >= 6, "money": rounds * per, "joy": 10.0 + best,
		"text": "Du hast dir eine Reihe von %d Farben gemerkt. %s" % [best,
			"Morwen hebt eine Augenbraue: „Ein Gedächtnis wie ein Zauberer.“" if best >= 8 else "Morwen murmelt: „Die Kugel vergisst nichts. Du schon.“"]})


func cleanup() -> void:
	actor.visible = true
	var h := host()
	if h:
		h.puppet = {}
		h.custom_motion = false
	if ball:
		ball.queue_free()
		ball = null
	_gems.clear()


## The tent grows dark round the ball.
class Shade extends ColorRect:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Shader.new()
		s.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 q = (UV - vec2(0.5, 0.52)) * vec2(1.5, 1.15);\n\tCOLOR = vec4(0.03, 0.01, 0.08, smoothstep(0.22, 0.85, length(q)) * 0.86);\n}\n"
		var m := ShaderMaterial.new()
		m.shader = s
		material = m
