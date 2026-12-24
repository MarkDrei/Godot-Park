class_name GameAim
extends RefCounted
## Where the player points in an aiming game: `at` (right, up) in the game's own units. A finger drags it
## (relative, so it never covers what it aims at), the mouse points at it directly, keys and stick push it.

var at := Vector2.ZERO
var limits := Rect2(-1, -1, 2, 2)
var per_px := 0.005              # units per canvas pixel dragged
var mouse_px := 0.0              # units per canvas pixel from the middle for the mouse; 0: it drags, too
var middle := Vector2(0.5, 0.5)  # where `at` = 0 is on the screen for the mouse, 0..1
var key_speed := 1.0             # units per second at full tilt
var _push := Vector2.ZERO


## Takes an input event; true if it moved the aim.
func feed(event: InputEvent, view: Vector2) -> bool:
	var sd := event as InputEventScreenDrag
	if sd:
		_move(Vector2(sd.relative.x, -sd.relative.y) * per_px)
		return true
	var mm := event as InputEventMouseMotion
	if mm and mm.device != InputEvent.DEVICE_ID_EMULATION and not Controls.touch_mode:
		if mouse_px > 0.0:
			var q := mm.position - view * middle
			at = Vector2.ZERO
			_move(Vector2(q.x, -q.y) * mouse_px)
			return true
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(Vector2(mm.relative.x, -mm.relative.y) * per_px)
			return true
	return false


## Keys and stick; call it every frame. They start softly, so a short press moves it a little.
func tick(delta: float) -> void:
	var want := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	_push = _push.move_toward(want, delta * 4.0) if want != Vector2.ZERO else Vector2.ZERO
	if _push != Vector2.ZERO:
		_move(_push * key_speed * delta)


func _move(d: Vector2) -> void:
	at = Vector2(clampf(at.x + d.x, limits.position.x, limits.end.x), clampf(at.y + d.y, limits.position.y, limits.end.y))
