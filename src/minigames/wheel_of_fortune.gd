class_name WheelOfFortune
extends BoothGame
## Glücksrad with Glücksrad-Gisela: tap a colour, the wheel spins, its pegs click past the leather pointer at the top,
## slower and slower. One's own colour: six tickets; the golden field: twenty-five, whatever one picked.

const FIELDS := 12
const COLORS := {"Rot": Color("e8442e"), "Gelb": Color("f5d020"), "Blau": Color("2e86de"), "Grün": Color("27ae60")}
const GOLD := Color("ffdf70")
const RADIUS := 0.98

var choice := ""
var result := ""
var _wheel: Node3D
var _pointer: Node3D
var _spin := 0.0                 # rad/s
var _angle := 0.0
var _flap := 0.0                 # how far a peg has bent the pointer
var _peg := 0
var _t := 0.0
var _won := false


func _init() -> void:
	title = "Glücksrad"
	host_id = "gisela"
	booth = "wheel"
	cost = 50
	tap_anywhere = false


func describe() -> String:
	return "Setz auf eine Farbe: Bleibt das Rad dort stehen, gibt es sechs Tickets, auf dem goldenen Feld fünfundzwanzig. 50 Cent bei Glücksrad-Gisela im Westpark."


## Colour name of field i (one golden field among them).
static func field(i: int) -> String:
	if i == 0:
		return "Gold"
	return COLORS.keys()[i % 4]


func camera() -> Array:
	return [lp(0, 1.86, 2.1), lp(0, 1.66, -1.2), 42.0]


func hub() -> Vector3:
	return lp(0, 1.72, -1.1)


func booth_begin() -> void:
	_wheel = Node3D.new()
	scene.add_child(_wheel)
	var mi := MeshInstance3D.new()
	mi.mesh = _wheel_mesh()
	_wheel.add_child(mi)
	for i in FIELDS:      # what each field brings, and a letter for those who don't tell the colours apart
		var l := Label3D.new()
		var a := TAU * (i + 0.5) / FIELDS
		l.text = "25" if i == 0 else field(i)
		l.font_size = 96 if i == 0 else 58
		l.pixel_size = 0.0017
		l.outline_size = 14
		l.modulate = Color("8a4a00") if i == 0 else Color("ffffff")
		l.outline_modulate = Color("fff2c0") if i == 0 else Color(0, 0, 0, 0.45)
		l.transform = Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a), cos(a), 0) * RADIUS * 0.72 + Vector3(0, 0, 0.03))
		_wheel.add_child(l)
	_pointer = Node3D.new()
	scene.add_child(_pointer)
	_pointer.global_transform = Transform3D(basis(), hub() + Vector3(0, RADIUS + 0.2, 0) + fwd() * 0.06)
	var pk := MeshKit.new()
	pk.use("nosnow")
	pk.smooth = true
	pk.sphere(Vector3.ZERO, Vector3(0.05, 0.05, 0.04), Color("c9a24a"), 7, 12)
	pk.smooth = false
	for s: float in [-1.0, 1.0]:
		var z := 0.018 * s
		var tri := [Vector3(-0.055, 0.02, z), Vector3(0.055, 0.02, z), Vector3(0, -0.25, z)]
		if s > 0.0:
			tri.reverse()
		pk.tri(tri[0], tri[2], tri[1], Color("c0281e") if s > 0.0 else Color("8a1c14"))
		pk.tri(tri[0], tri[1], tri[2], Color("c0281e"))
	var pm := MeshInstance3D.new()
	pm.mesh = pk.commit()
	_pointer.add_child(pm)
	var stand := MeshKit.new()
	stand.use("lacquer")
	stand.smooth = true
	stand.rod(Vector3(0, -1.75, -0.16), Vector3(0, 0.0, -0.16), 0.11, 0.09, 14, Color("b8322a"))
	stand.cylinder(Vector3(0, -1.72, -0.1), 0.1, 0.55, 0.45, 20, Color("8a2018"))
	stand.rod(Vector3(0, RADIUS + 0.2, -0.16), Vector3(0, RADIUS + 0.2, 0.05), 0.03, 0.03, 8, Color("c9a24a"))
	stand.rod(Vector3(0, 0, -0.16), Vector3(0, RADIUS + 0.24, -0.16), 0.05, 0.04, 10, Color("b8322a"))
	add_prop(stand.commit(), hub())
	_angle = rng.randf() * TAU
	_spin = 0.0
	_flap = 0.0
	_t = 0.0
	_peg = _peg_no()
	choice = ""
	result = ""
	_won = false
	hud.aside = true             # the pointer is up in the middle
	set_score("Auf welche Farbe setzt du?")
	for n: String in COLORS:
		var b := add_button(n, func() -> void: pick(n), 160, str(COLORS.keys().find(n) + 1))
		for s: String in ["normal", "hover", "pressed"]:
			var sb := UiTheme.button("normal").duplicate() as StyleBoxFlat
			var c: Color = COLORS[n]
			sb.bg_color = {"normal": c, "hover": c.lightened(0.14), "pressed": c.darkened(0.2)}[s]
			sb.set_corner_radius_all(26)
			sb.border_color = c.lightened(0.45)
			sb.set_border_width_all(3)
			b.add_theme_stylebox_override(s, sb)
		b.add_theme_color_override("font_color", Color("1a1a1a") if n == "Gelb" else Color("ffffff"))
		b.add_theme_color_override("font_hover_color", Color("1a1a1a") if n == "Gelb" else Color("ffffff"))
		b.add_theme_color_override("font_pressed_color", Color("1a1a1a") if n == "Gelb" else Color("ffffff"))
	host_say("Dreh am Glück!")


func _wheel_mesh() -> Mesh:
	return NatureModels.cached("fortune_wheel", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		for i in FIELDS:
			var col: Color = Color("ffcf3a") if i == 0 else COLORS[field(i)]
			for k in 4:
				var a0 := TAU * (i + k / 4.0) / FIELDS
				var a1 := TAU * (i + (k + 1) / 4.0) / FIELDS
				kit.tri(Vector3.ZERO, Vector3(sin(a1), cos(a1), 0) * RADIUS, Vector3(sin(a0), cos(a0), 0) * RADIUS, col)
		kit.use("glow")
		for k in 7:      # the golden field sparkles
			var a := TAU * (0.16 + 0.68 * ((k * 5) % 7) / 6.0) / FIELDS
			var r := 0.3 + 0.085 * k
			kit.box(Vector3(sin(a) * r, cos(a) * r, 0.008), Vector3(0.024, 0.024, 0.006), Color("fffbe0"))
		kit.use("nosnow")
		kit.smooth = true
		for i in FIELDS:
			var a := TAU * i / FIELDS
			var d := Vector3(sin(a), cos(a), 0)
			kit.rod(d * 0.1 + Vector3(0, 0, 0.004), d * RADIUS + Vector3(0, 0, 0.004), 0.009, 0.009, 6, Color("fff2d0"))
			kit.rod(d * RADIUS, d * RADIUS + Vector3(0, 0, 0.09), 0.018, 0.016, 8, Color("d8dce0"))      # the pegs
		kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		kit.cylinder(Vector3(0, -0.09, 0), 0.08, RADIUS + 0.07, RADIUS + 0.07, 48, Color("8a2018"))
		kit.torus(Vector3(0, 0.0, 0), RADIUS + 0.055, 0.045, 48, 9, Color("e8c050"))
		kit.cylinder(Vector3(0, 0.0, 0), 0.07, 0.15, 0.11, 24, Color("e8c050"))
		kit.pop()
		kit.sphere(Vector3(0, 0, 0.08), Vector3(0.06, 0.06, 0.04), Color("b8322a"), 8, 14)
		kit.use("bulbs")
		for i in FIELDS * 2:
			var a := TAU * (i + 0.5) / (FIELDS * 2)
			kit.sphere(Vector3(sin(a), cos(a), 0) * (RADIUS + 0.055) + Vector3(0, 0, 0.045), Vector3(0.022, 0.022, 0.018), Color("fff2b0"), 5, 8)
		return kit.commit())


func _peg_no() -> int:
	return floori((_angle) / (TAU / FIELDS))


func _process(delta: float) -> void:
	if not active or _wheel == null:
		return
	_t += delta
	if _spin > 0.0:
		_angle += _spin * delta
		_spin = maxf(0.0, _spin - delta * (0.75 + _spin * 0.36))
		var p := _peg_no()
		if p != _peg:
			_peg = p
			_flap = minf(1.0, 0.45 + 0.08 * _spin)
			Sound.play("tick", null, -7.0, 0.85 + 0.03 * _spin)
		if _spin <= 0.0:
			_stop()
	_flap = move_toward(_flap, 0.0, delta * (5.0 + _spin * 2.0))
	_pointer.global_basis = basis() * Basis(Vector3.BACK, 0.62 * _flap)
	_wheel.global_transform = Transform3D(basis() * Basis(Vector3.BACK, _angle), hub())
	# The eye goes nearer while the wheel slows down.
	var k := 0.0 if choice == "" else (1.0 - clampf(_spin / 4.0, 0.0, 1.0))
	var cam := camera()
	glide((cam[0] as Vector3).lerp(hub() + fwd() * 2.0 + Vector3(0, 0.5, 0), k), (cam[1] as Vector3).lerp(hub() + Vector3(0, 0.55, 0), k), delta, 2.5)


## Field under the pointer at the top.
func field_at_top() -> int:
	return int(fposmod(_angle, TAU) / (TAU / FIELDS)) % FIELDS


func pick(color: String) -> void:
	if choice != "" or not active:
		return
	choice = color
	clear_buttons()
	_spin = rng.randf_range(8.0, 11.5)
	set_score("Du setzt auf %s" % color)
	Sound.play("whoosh", null, 0.0, 0.8)


func _stop() -> void:
	result = field(field_at_top())
	var at := hub() + Vector3(0, 0.75, 0) + fwd() * 0.15
	if result == "Gold":
		_won = true
		win_tickets(25, at, true)
		GameFx.burst(world, "confetti", at, Vector3.UP, 1.6)
		Sound.play("success", null, 0.0)
		host_say("GOLD! Das goldene Feld!", 3.0)
	elif result == choice:
		_won = true
		win_tickets(6, at, true)
		GameFx.burst(world, "star", at, Vector3.UP, 1.6)
		Sound.play("success", null, -5.0)
		host_say("%s! Gewonnen!" % result, 2.5)
	else:
		pop(result, at, UiTheme.CREAM, 44)
		Sound.play("aww", null, -8.0)
		host_say("%s. Schade! Nächstes Mal." % result, 2.5)
	finish_round("Das Rad bleibt auf %s stehen." % result, tickets > 0, 1.8)


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4].find(k.keycode)
		if i >= 0:
			pick(COLORS.keys()[i])


func booth_end() -> void:
	_wheel = null
	_pointer = null
