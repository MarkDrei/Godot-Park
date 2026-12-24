class_name Lookout
extends Minigame
## A view from high up (the castle's tower, the lighthouse): the camera climbs, then turns slowly past
## the sights, whose names stand over them. Dragging, the mouse or the keys look about instead; the view lasts
## longer then. "Genug gesehen" goes down again.

const CLIMB := 3.4
const IDLE := 3.5                # seconds without looking about until the camera turns on by itself
const LONGEST := 90.0

var length := 20.0               # seconds, without looking about
var stat := ""                   # counts the visits
var ending := ""                 # the result's words
var from_yaw := 0.0              # the view turns from here …
var to_yaw := TAU                # … to here
var tilt := -0.22
var signs := []                  # [name, place]
var t := 0.0
var yaw := 0.0
var _start := Vector3.ZERO
var _aim := GameAim.new()
var _own := INF                  # seconds since the player last looked about
var _places: Places


## Override: where the camera stands when it looks towards `a`.
func eye_at(_a: float) -> Vector3:
	return Vector3.ZERO


## Override: the camera's way up, k 0..1.
func climb_at(k: float) -> Array:
	var up := eye_at(from_yaw)
	var p := _start.lerp(up, smoothstep(0.0, 1.0, k))
	return [p, p + _dir(from_yaw, lerpf(0.25, tilt, k)) * 30.0]


func _dir(a: float, b: float) -> Vector3:
	return Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b))


func start_view() -> void:
	_start = game.camera.global_position
	actor.visible = false
	t = 0.0
	yaw = from_yaw
	_own = INF
	_aim.at = Vector2.ZERO
	_aim.limits = Rect2(-100, -0.5, 200, 1.0)
	_aim.per_px = 0.0032
	_aim.key_speed = 0.9
	_places = Places.new()
	_places.signs = signs
	hud.add_child(_places)
	hud.move_child(_places, 0)
	hint("Ziehen: umschauen" if Controls.touch_mode else "Maus ziehen oder Pfeile: umschauen")
	later(12.0, func() -> void: hint(""))
	add_button("Genug gesehen", func() -> void: _done(), 220, "E")
	Sound.play("gust", null, -10.0)


func game_input(event: InputEvent) -> void:
	if t <= CLIMB:
		return
	if primary_pressed(event):
		_done()
	else:
		_aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	if t < CLIMB:
		var c: Array = climb_at(t / CLIMB)
		look(c[0], c[1])
		_places.fade = 0.0
		return
	_places.fade = move_toward(_places.fade, 1.0, delta * 1.5)
	_aim.tick(delta)
	var moved := _aim.at - _seen
	_own = 0.0 if moved != Vector2.ZERO else _own + delta
	if _own < IDLE:
		learned()
		yaw -= moved.x
		_tilt = clampf(_tilt + moved.y, -0.7, 0.35)
	else:
		yaw = move_toward(yaw, to_yaw, absf(to_yaw - from_yaw) / (length - CLIMB) * delta)
		_tilt = lerpf(_tilt, tilt, 1.0 - exp(-delta * 1.5))
	_seen = _aim.at
	var eye := eye_at(yaw)
	look(eye, eye + _dir(yaw, _tilt) * 60.0)
	if (t >= length and _own > IDLE and is_equal_approx(yaw, to_yaw)) or t > LONGEST:
		_done()


var _seen := Vector2.ZERO
var _tilt := -0.22


func _done() -> void:
	if not active:
		return
	if t > 5.0:
		GameState.add_stat(stat)
		end({"won": true, "joy": 20.0, "text": ending})
	else:
		quit()


func cleanup() -> void:
	actor.visible = true
	_seen = Vector2.ZERO
	_tilt = tilt


## Names over the places in view, each with a line down to its place.
class Places extends Control:
	var signs := []
	var fade := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null or fade <= 0.0:
			return
		var f := get_theme_default_font()
		var taken: Array[Rect2] = []
		for s: Array in signs:
			var at: Vector3 = s[1]
			if cam.is_position_behind(at):
				continue
			var q := cam.unproject_position(at)
			if q.x < 60.0 or q.x > size.x - 60.0 or q.y < 0.0 or q.y > size.y:
				continue
			var a := fade * smoothstep(0.0, 160.0, minf(q.x, size.x - q.x))
			var w := f.get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
			var box := Rect2(q.x - w * 0.5 - 12.0, q.y - 92.0, w + 24.0, 38.0)
			for r in taken:
				if r.intersects(box):
					box.position.y = r.position.y - 44.0
			box.position.y = maxf(box.position.y, 86.0)
			taken.append(box)
			draw_line(Vector2(q.x, box.end.y), q, Color(1, 1, 1, 0.75 * a), 2.0, true)
			draw_circle(q, 5.0, Color(1, 1, 1, 0.9 * a))
			draw_style_box(_box(a), box)
			draw_string(f, Vector2(box.position.x + 12.0, box.position.y + 28.0), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(UiTheme.CREAM, a))

	func _box(a: float) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiTheme.BG, 0.72 * a)
		sb.set_corner_radius_all(9)
		return sb
