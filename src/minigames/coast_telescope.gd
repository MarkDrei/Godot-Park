class_name CoastTelescope
extends Minigame
## The coin telescope on the pier head (doc/moewenbucht.md): 20 cents for half a minute of looking through it. The view
## is narrow and round; dragging, the mouse or the keys turn it. What gets into the middle of the glass is named and
## counted: the seals, the lighthouse, the cutter …

const DURATION := 40.0
const FOV := 13.0
const GLASS := 0.475            # the round view's radius, of the picture's height
const FOUND := 0.62             # how near the middle of the glass a sight has to be
const LOOK := 0.5               # … and for how many seconds

var t := 0.0
var yaw := PI                   # looking south, out to sea
var pitch := -0.04
var eye := Vector3.ZERO
var sights := []                # [name, place, seconds in the glass, found]
var aim := GameAim.new()
var _mask: Glass
var _pips: Array[int] = []


func _init() -> void:
	title = "Münzfernrohr"
	host_id = ""
	host_needed = false
	cost = 20


func describe() -> String:
	return "Das Münzfernrohr auf dem Brückenkopf der Seebrücke: eine halbe Minute ganz nah heran. 0,20 €."


func goal_done() -> bool:
	return GameState.stat("telescope") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func begin() -> void:
	var s: Vector3 = world.coast.spots.get("telescope", actor.global_position)
	var bank := CoastLayout.SANDBANK
	var to_bank := (bank - Vector2(s.x, s.z)).normalized()
	eye = s + Vector3(to_bank.x * 0.75, 1.45, to_bank.y * 0.75)
	var house := CoastLayout.place("lighthouse")
	var cutter := CoastLayout.place("cutter") if CoastLayout.PLACES.has("cutter") else Vector2(110, 166)
	var tower := CoastLayout.place("lifeguard")
	var court := CoastLayout.place("volleyball")
	sights = [["Robben auf der Sandbank", Vector3(bank.x, 0.4, bank.y), 0.0, false], ["Der Leuchtturm", Vector3(house.x, 13.0, house.y), 0.0, false],
		["Der Kutter im Hafen", Vector3(cutter.x, 2.5, cutter.y), 0.0, false], ["Der Rettungsturm", Vector3(tower.x, 3.5, tower.y), 0.0, false],
		["Das Volleyballfeld", Vector3(court.x, 1.5, court.y), 0.0, false]]
	_pips.assign([0, 0, 0, 0, 0])
	# Not quite on the seals: one turn of the glass finds them.
	yaw = atan2(bank.x - eye.x, bank.y - eye.z) + 0.16
	pitch = -0.01
	actor.visible = false
	keep_clear(eye, 7.0)
	t = 0.0
	aim.limits = Rect2(-100, -100, 200, 200)
	aim.per_px = 0.0011
	aim.key_speed = 0.42
	aim.at = Vector2.ZERO
	_mask = Glass.new()
	hud.add_child(_mask)
	hud.move_child(_mask, 0)
	hud.aside = true
	set_pips(_pips)
	hint("Ziehen dreht das Fernrohr" if Controls.touch_mode else "Maus ziehen oder Pfeile drehen das Fernrohr")
	add_button("Fertig", func() -> void: _done(), 140, "E")
	Sound.play("clack", null, -4.0, 0.8)
	GameState.add_stat("telescope")


func game_input(event: InputEvent) -> void:
	if primary_pressed(event):
		_done()
	else:
		aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	aim.tick(delta)
	if aim.at != Vector2.ZERO:
		yaw -= aim.at.x
		pitch = clampf(pitch + aim.at.y, -0.25, 0.2)
		aim.at = Vector2.ZERO
		if t > 2.0:
			learned()
	var sway := Vector2(sin(t * 0.9), sin(t * 1.3)) * 0.0011      # nobody holds it quite still
	var dir := Vector3(sin(yaw + sway.x) * cos(pitch + sway.y), sin(pitch + sway.y), cos(yaw + sway.x) * cos(pitch + sway.y))
	look(eye, eye + dir * 100.0)
	zoom(FOV)
	show_time(maxf(DURATION - t, 0.0), DURATION)
	_look_at_sights(delta)
	if t >= DURATION:
		_done()


## A sight that stays in the glass for a moment is found: its name appears below it.
func _look_at_sights(delta: float) -> void:
	var r := hud.size.y * GLASS
	var near := ""
	for i in sights.size():
		var s: Array = sights[i]
		var inside := false
		if not game.camera.is_position_behind(s[1]):
			var d := game.camera.unproject_position(s[1]).distance_to(hud.size * 0.5)
			inside = d < r * FOUND
			if d < r * 0.95 and s[3]:
				near = s[0]
		s[2] = float(s[2]) + delta if inside else 0.0
		if inside and not s[3] and float(s[2]) > LOOK:
			s[3] = true
			_pips[i] = GameHud.Pips.HIT
			var row: Array[int] = []
			row.assign(_pips)
			row.sort()
			row.reverse()
			set_pips(row)
			near = s[0]
			Sound.play("chime", null, -4.0, 1.0 + 0.12 * sights.filter(func(q: Array) -> bool: return q[3]).size())
	_mask.words = near


func _done() -> void:
	if not active:
		return
	var n := sights.filter(func(q: Array) -> bool: return q[3]).size()
	var text := "Klack – die Klappe fällt zu. "
	text += "Alles entdeckt: Robben, Leuchtturm, Kutter, Rettungsturm und das Volleyballfeld!" if n == sights.size() else ("Ganz nah dran war das!" if n < 2 else "%d von %d Sehenswürdigkeiten entdeckt." % [n, sights.size()])
	Sound.play("clack", null, -4.0, 0.8)
	end({"won": true, "joy": 12.0 + n, "text": text})


func cleanup() -> void:
	actor.visible = true
	_mask = null


## The round view of the telescope: a brass ring, black outside it, the edge of the glass a little dark; the name of what
## one sees under the middle.
class Glass extends Control:
	var words := ""
	var _a := 0.0
	var _shown := ""

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if words != "":
			_shown = words
		_a = move_toward(_a, 1.0 if words != "" else 0.0, delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.y * CoastTelescope.GLASS
		var big := maxf(size.x, size.y) + 60.0
		for k in 14:      # darker towards the edge
			draw_arc(c, r * (0.86 + k * 0.01), 0, TAU, 72, Color(0.01, 0.02, 0.04, 0.05 + k * 0.03), r * 0.012, true)
		for q in 4:
			var poly := PackedVector2Array()
			for k in 25:
				var a := TAU * (q * 24 + k) / 96.0
				poly.append(c + Vector2(cos(a), sin(a)) * r)
			for k in range(24, -1, -1):
				var a := TAU * (q * 24 + k) / 96.0
				poly.append(c + Vector2(cos(a), sin(a)) * big)
			draw_colored_polygon(poly, Color(0.012, 0.016, 0.028))
		draw_arc(c, r + 5.0, 0, TAU, 96, Color("5a4420"), 16.0, true)
		draw_arc(c, r + 5.0, 0, TAU, 96, Color("c79a44"), 9.0, true)
		draw_arc(c, r + 3.0, PI * 1.1, PI * 1.7, 48, Color("ffe9b0"), 3.0, true)
		if _a > 0.0:
			var f := get_theme_default_font()
			var w := f.get_string_size(_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var at := Vector2(c.x - w * 0.5, c.y + r * 0.62)
			draw_string_outline(f, at, _shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color(0, 0, 0, 0.8 * _a))
			draw_string(f, at, _shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(UiTheme.CREAM, _a))
