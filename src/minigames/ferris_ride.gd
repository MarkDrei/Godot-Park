class_name FerrisRide
extends Ride
## Riesenrad: the gondola goes up to the top, stops there with the view over the whole map
## (the park, the Nordwald, the Oststadt), and comes down again.

const UP := 16.0
const TOP := 7.0
var gondola := 0
var _start_angle := 0.0
var _top_said := false


func _init() -> void:
	title = "Riesenrad"
	host_id = "karl"
	cost = 300
	ride_id = "ferris"
	duration = 1.0 + UP + TOP + UP + 0.5
	joy = 35.0


func describe() -> String:
	return "Fahr mit dem Riesenrad bis ganz nach oben – von dort siehst du die ganze Karte. 3 €, bei Riesenrad-Karl im Westpark."


func ride_begin() -> void:
	var f := fair()
	f.ride_wheel = true
	gondola = f.lowest_gondola()
	# Turn the wheel so that the gondola hangs right at the bottom.
	_start_angle = -PI / 2 - TAU * gondola / f.gondolas.size()
	f.wheel_angle = _start_angle
	_top_said = false
	host_say("Einsteigen und gut festhalten! Ganz oben halten wir kurz an.")
	var n := f.gondolas.size()
	for k: int in [1, 2, n - 1]:
		company(f.gondolas[(gondola + k) % n], Vector3(0, -1.9, -0.62), Vector3(0, -1.62, -0.28), 0.14)


## How far the wheel has turned since boarding: up to PI at the top, TAU back at the bottom.
func turned() -> float:
	if t < 1.0:
		return 0.0
	if t < 1.0 + UP:
		return PI * smoothstep(0.0, 1.0, (t - 1.0) / UP)
	if t < 1.0 + UP + TOP:
		return PI
	return PI + PI * smoothstep(0.0, 1.0, (t - 1.0 - UP - TOP) / UP)


func ride_update(_delta: float) -> void:
	fair().wheel_angle = _start_angle + turned()
	if not _top_said and t >= 1.0 + UP:
		_top_said = true
		var extra := Gameplay.stories.at_wheel_top(self) if Gameplay.stories else ""
		tell(extra if extra != "" else "Ganz oben!", 7.0 if extra != "" else 4.0)
		Sound.play("success", null, -10.0)


func ride_end() -> void:
	fair().ride_wheel = false


func at_top() -> bool:
	return t >= 1.0 + UP and t < 1.0 + UP + TOP


func _gondola() -> Node3D:
	return fair().gondolas[gondola]


## On the gondola's bench (1.9 m under the pivot), looking out of its open side.
func mount() -> Transform3D:
	return Transform3D(Basis(), _gondola().global_position + Vector3(0, -2.36, -0.62))


## First one sees who gets in, then the camera sits in the gondola itself: up with the view over the park, at the
## top once round, down over the Kirmes.
func camera_pose() -> Array:
	var g := _gondola().global_position
	var k := smoothstep(2.4, 5.0, t)
	inside = k > 0.8
	zoom(lerpf(50.0, 64.0, k))
	var whole := 1.0 + UP + TOP + UP
	var turn := lerpf(0.9, -0.3, smoothstep(4.0, 1.0 + UP, t)) + 0.9 * smoothstep(1.0 + UP, 1.0 + UP + TOP, t) + 1.9 * smoothstep(1.0 + UP + TOP, whole - 3.0, t)
	var down := -0.1 - 0.2 * smoothstep(8.0, 1.0 + UP, t) + 0.16 * smoothstep(1.0 + UP + TOP + 3.0, whole, t)
	var out := Vector3(cos(turn), 0, sin(turn))
	var eye := g + Vector3(0, -1.14, 0) + out * 0.42
	var from := g + Vector3(0.0, 0.1, 5.6)
	return [from.lerp(eye, k), (g + Vector3(0, -1.5, 0)).lerp(eye + out * 5.0 + Vector3(0, down * 5.0, 0), smoothstep(0.35, 1.0, k))]


func info_text() -> String:
	return "Langsam geht es nach oben …"


func end_text() -> String:
	return "Was für eine Aussicht! Von ganz oben sah man die ganze Gegend."
