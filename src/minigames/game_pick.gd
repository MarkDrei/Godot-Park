class_name GamePick
extends RefCounted
## Choosing one of the things in the scene (a cup, a field, a mole): tap or click it, or go from one to the next with the
## arrow keys or the stick and take it with the main action. The game marks `at`, the one the keys are on (-1 as
## long as nobody uses them).

var at := -1
var reach := 95.0                # canvas pixels round a thing that still count as a tap on it


## The one chosen by this event, -1 for none. `places` are world positions, INF for one that can't be chosen.
func feed(event: InputEvent, places: Array, cam: Camera3D) -> int:
	if Minigame.clicked(event):
		return nearest((event as InputEventMouseButton).position, places, cam)
	for d: Array in [["move_left", Vector2.LEFT], ["move_right", Vector2.RIGHT], ["move_forward", Vector2.UP], ["move_back", Vector2.DOWN]]:
		if event.is_action_pressed(d[0]):
			_step(d[1], places, cam)
			return -1
	if at >= 0 and at < places.size() and places[at] != Vector3.INF and Minigame.primary_pressed(event):
		return at
	return -1


func nearest(p: Vector2, places: Array, cam: Camera3D) -> int:
	var best := -1
	var best_d := reach
	for i in places.size():
		if places[i] == Vector3.INF:
			continue
		var d := cam.unproject_position(places[i]).distance_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


func _step(dir: Vector2, places: Array, cam: Camera3D) -> void:
	if at < 0 or at >= places.size() or places[at] == Vector3.INF:
		at = -1
		for i in places.size():      # the middle one first
			if places[i] != Vector3.INF and (at < 0 or absi(i - places.size() / 2) < absi(at - places.size() / 2)):
				at = i
		return
	var from := cam.unproject_position(places[at])
	var best := at
	var best_d := INF
	for i in places.size():
		if i == at or places[i] == Vector3.INF:
			continue
		var v := cam.unproject_position(places[i]) - from
		var along := v.dot(dir)
		if along < 8.0 or along < absf(v.dot(dir.orthogonal())) * 0.7:
			continue
		var d := along + 2.0 * absf(v.dot(dir.orthogonal()))
		if d < best_d:
			best_d = d
			best = i
	at = best
