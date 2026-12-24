class_name CoasterRide
extends Ride
## Achterbahn: in the front car up the lift hill, down the drop, over the camel back and
## round the turn, once, back into the station.

var _laps := 0
var _drop_said := false
var _eye := Vector3.ZERO      # smoothed camera
var _at := Vector3.ZERO


func _init() -> void:
	title = "Achterbahn"
	cost = 350
	ride_id = "coaster"
	duration = 90.0     # the ride ends when the train is back in the station
	joy = 40.0


func describe() -> String:
	return "Einmal die Achterbahn im Westpark: vorne sitzen, Arme hoch! 3,50 € am Automaten."


func ride_begin() -> void:
	fair().coaster_board(2.0)
	_laps = fair().coaster_laps
	_drop_said = false
	_eye = Vector3.ZERO
	# Everybody else on the train.
	for q: Array in [[0, -0.42], [1, 0.33], [1, -0.42], [2, 0.33]]:
		var x := -0.27 if rng.randf() < 0.5 else 0.27
		company(fair().coaster_cars[q[0]], Vector3(x, 0.66, q[1]), Vector3(x, 0.95, float(q[1]) + 0.34), 0.14)


func ride_update(_delta: float) -> void:
	var car := fair().coaster_cars[0]
	var dir := car.global_transform.basis.z
	if not _drop_said and dir.y < -0.3:
		_drop_said = true
		tell("Festhalten!", 2.5)
		Sound.play("whistle", null, -6.0)
	if fair().coaster_laps > _laps:
		finish()


func rider_anim() -> String:
	return "cheer" if fair().coaster_cars[0].global_transform.basis.z.y < -0.2 else "sit"


func mount() -> Transform3D:
	return fair().coaster_cars[0].global_transform.translated_local(Vector3(0, 0.2, 0.33))


## On the bar over the lap, or up in the air.
func hands() -> Array:
	if rider_anim() != "sit":
		return []
	var xf := fair().coaster_cars[0].global_transform
	return [xf * Vector3(0.2, 0.95, 0.67), xf * Vector3(-0.2, 0.95, 0.67)]


## In the station from the platform, then from the front seat over the dragon's nose; eased a little, so the
## camera glides through the curves. The faster, the wider.
func camera_pose() -> Array:
	var f := fair()
	var xf := f.coaster_cars[0].global_transform
	var k := smoothstep(1.6, 3.6, t)
	inside = k > 0.72
	var eye := (xf * Vector3(2.7, 1.9, 3.4)).lerp(xf * Vector3(0, 1.62, 0.12), k)
	var at := (xf * Vector3(0, 0.9, -0.3)).lerp(xf * Vector3(0, 0.75, 6.0), smoothstep(0.2, 1.0, k))
	if _eye == Vector3.ZERO:
		_eye = eye
		_at = at
	var dt := get_process_delta_time()
	_eye = _eye.lerp(eye, 1.0 - exp(-dt * 26.0)) if k < 1.0 else eye
	_at = _at.lerp(at, 1.0 - exp(-dt * 9.0))
	zoom(lerpf(52.0, 60.0 + clampf(f.coaster_speed() - 3.0, 0.0, 9.0) * 2.0, k), dt, 3.0)
	return [_eye, _at]


## The bar follows the train round the track.
func progress() -> float:
	return fair().coaster_progress() if fair().coaster_laps == _laps else 1.0


func info_text() -> String:
	return "Klack, klack, klack … es geht den Lifthügel hinauf."


func end_text() -> String:
	return "Zurück im Bahnhof. Die Haare stehen noch zu Berge!"
