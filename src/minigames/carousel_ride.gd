class_name CarouselRide
extends Ride
## Karussell: round and round on a carousel horse that bobs up and down.

var horse := 0


func ride_begin() -> void:
	astride = true
	for i: int in [2, 3, 5, 10]:
		company(fair().horses[i], Vector3(0, 1.285, -0.1), Vector3(0, 1.55, 0.2), 0.03, true)


func _init() -> void:
	title = "Karussell"
	cost = 150
	ride_id = "carousel"
	duration = 28.0
	joy = 22.0


func describe() -> String:
	return "Eine Runde auf dem Pferdekarussell im Westpark. 1,50 € am Automaten."


func _horse() -> Node3D:
	return fair().horses[horse]


func mount() -> Transform3D:
	var h := _horse()
	return h.global_transform.translated_local(Vector3(0, 0.825, -0.1))


## On the pole.
func hands() -> Array:
	var xf := _horse().global_transform
	return [xf * Vector3(0.03, 1.62, 0.2), xf * Vector3(-0.03, 1.5, 0.2)]


func camera_pose() -> Array:
	# Riding along beside the horse, a little ahead of it, the park wandering past behind.
	var c := fair().carousel.global_position
	var h := _horse()
	var p := h.global_position
	var out := Vector3(p.x - c.x, 0, p.z - c.z).normalized()
	var ahead := Vector3(h.global_basis.z.x, 0, h.global_basis.z.z).normalized()
	var base := Vector3(p.x, c.y, p.z)
	return [base + out * 2.9 + ahead * 2.3 + Vector3(0, 2.1, 0), base - out * 0.35 + Vector3(0, 1.75, 0)]


func info_text() -> String:
	return "Hoch und runter, rundherum!"


func end_text() -> String:
	return "Das Karussell hält an. Dir ist kein bisschen schwindelig. Fast."
