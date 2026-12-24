class_name SwingRide
extends Ride
## Schiffschaukel: the swing boat swings higher and higher, then calms down.

const BOAT := 0


func _init() -> void:
	title = "Schiffschaukel"
	cost = 200
	ride_id = "swing"
	duration = 25.0
	joy = 28.0


func describe() -> String:
	return "Schaukeln, bis der Magen kribbelt. 2 € am Automaten im Westpark."


func ride_begin() -> void:
	fair().ride_boat = BOAT
	var y := -(FairModels.SWING_BAR - 1.2)
	company(fair().boats[1 - BOAT], Vector3(0, y - 0.05, -1.0), Vector3(0, y + 0.2, -0.52), 0.24)
	company(fair().boats[BOAT], Vector3(0, y - 0.05, 1.0), Vector3(0, y + 0.2, 0.52), 0.24).turned = PI


func ride_update(_delta: float) -> void:
	fair().ride_boat_amp = 0.15 + 0.95 * smoothstep(0.0, 9.0, t) * (1.0 - smoothstep(17.0, duration, t) * 0.8)


func ride_end() -> void:
	fair().ride_boat = -1


func mount() -> Transform3D:
	var boat := fair().boats[BOAT]
	return boat.global_transform.translated_local(Vector3(0, -(FairModels.SWING_BAR - 1.2) - 0.5, -1.0))


## On the bar before the bench.
func hands() -> Array:
	var xf := fair().boats[BOAT].global_transform
	var y := -(FairModels.SWING_BAR - 1.2) + 0.2
	return [xf * Vector3(0.24, y, -0.52), xf * Vector3(-0.24, y, -0.52)]


func camera_pose() -> Array:
	var bar := fair().boats[BOAT].global_position
	var side := [bar + Vector3(7.6, -1.7, 6.4), bar + Vector3(0, -2.4, 0)]
	# When it swings high one sees it from the bench: the ground, the sky, the ground.
	inside = t > 6.5 and t < 19.0
	zoom(66.0 if inside else 55.0)
	if not inside:
		return side
	var xf := fair().boats[BOAT].global_transform
	var y := -(FairModels.SWING_BAR - 1.2)
	return [xf * Vector3(0, y + 0.82, -0.98), xf * Vector3(0, y + 0.5, 2.0)]


func info_text() -> String:
	return "Höher, immer höher!"


func end_text() -> String:
	return "Puh! Die Schiffschaukel steht wieder still."
