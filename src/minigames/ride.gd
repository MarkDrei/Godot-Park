class_name Ride
extends Minigame
## A ride at the Kirmes (doc/kirmes.md): pay, sit in, the camera rides along, dragging (mouse, keys) looks about, joy
## and a stamp for the stamp card at the end. Subclasses move the ride (through the Fair node) and say
## where the rider sits (mount()) and where the camera is (camera_pose()).

var ride_id := ""            # stamp id (FairPass.STAMPS)
var duration := 30.0         # seconds; a subclass may end earlier or later with finish()
var joy := 30.0
var t := 0.0
var exit_spot := Vector3.ZERO
var rides_along := true      # the rider sits still on the ride, the camera rides with them
var about := GameAim.new()   # radians the player looks aside and up
var inside := false          # the camera looks through the rider's eyes: they are not to be seen
var astride := false         # they sit as on a horse
var _finishing := false
var _still := INF            # seconds since the player last looked about


func fair() -> Fair:
	return world.fair


## Open with the Kirmes, and only when its operator (if any) is there.
func host_available() -> bool:
	return Fair.open_now(world) and super()


func unavailable_text() -> String:
	return "geschlossen" if not Fair.open_now(world) else super()


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.fair != null


func begin() -> void:
	t = 0.0
	_finishing = false
	exit_spot = actor.global_position
	if rides_along:
		actor.custom_motion = true
		actor.anim = "sit"
	inside = false
	if not free_roam:
		hint("Ziehen: umschauen" if Controls.touch_mode else "Maus ziehen oder Pfeile: umschauen")
		later(9.0, func() -> void: hint(""))
	ride_begin()
	if rides_along:
		_place_rider()
	about.limits = Rect2(-2.6, -0.9, 5.2, 1.7)
	about.per_px = 0.0042
	about.key_speed = 1.3
	about.at = Vector2.ZERO
	_still = INF
	tell(info_text(), 4.0)
	show_progress(0.0)


## A line about the ride, for a few seconds.
func tell(text: String, secs := 5.0) -> void:
	if is_instance_valid(hud) and text != "":
		hud.say(text, secs)


func game_input(event: InputEvent) -> void:
	if rides_along and about.feed(event, hud.size):
		_still = 0.0
		learned()


## The camera's pose, turned to where the player looks; left alone it swings back.
func _turned(eye: Vector3, at: Vector3) -> void:
	if about.at.length() < 0.003:
		look(eye, at)
		return
	var v := at - eye
	var flat := Vector3(v.x, 0, v.z)
	var yaw := atan2(flat.x, flat.z) - about.at.x
	var pitch := clampf(atan2(v.y, flat.length()) + about.at.y, -1.35, 1.2)
	look(eye, eye + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * maxf(v.length(), 1.0))


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	ride_update(delta)
	if not active:
		return   # the ride ended in ride_update: the rider is off it, the camera follows again
	if rides_along:
		_place_rider()
		var was := about.at
		about.tick(delta)
		_still = 0.0 if about.at != was else _still + delta
		if _still > 2.5:
			about.at = about.at.lerp(Vector2.ZERO, 1.0 - exp(-delta * 1.6))
		var cam: Array = camera_pose()
		_turned(cam[0], cam[1])
		actor.visible = not inside
	show_progress(progress())
	if t >= duration and not _finishing:
		finish()


## 0..1 for the bar under the title: how much of the ride is done.
func progress() -> float:
	return clampf(t / duration, 0.0, 1.0)


## The ride is over: off the ride, joy, the stamp.
func finish() -> void:
	if _finishing:
		return
	_finishing = true
	end({"won": true, "joy": joy, "text": end_text()})


func cleanup() -> void:
	ride_end()
	if actor:
		actor.custom_motion = false
		actor.anim = "idle"
		actor.grip = []
		actor.puppet = {}
		actor.visible = true
		actor.rotation = Vector3(0, actor.yaw, 0)   # upright again (a coaster car tilts its rider)
		actor.teleport(exit_spot)
		game.camera.follow(actor, false)
	if t >= duration * 0.5 or _finishing:
		FairPass.rode(ride_id)


func _place_rider() -> void:
	var xf: Transform3D = mount()
	actor.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	actor.yaw = actor.rotation.y
	actor.anim = rider_anim()
	var h := hands()
	actor.grip = h
	actor.puppet = {"ride": true, "l": h[0], "r": h[1]} if astride and h.size() == 2 else {}


# --- Override --------------------------------------------------------------------------

func ride_begin() -> void:
	pass


func ride_update(_delta: float) -> void:
	pass


func ride_end() -> void:
	pass


## Where the rider's hips go (the actor's origin is at its feet; sit poses lower the hips).
func mount() -> Transform3D:
	return Transform3D(Basis(), exit_spot)


## Two places in the world the rider's hands hold (left, right), or none.
func hands() -> Array:
	return []


## Somebody from the crowd in another seat of the ride, so that nobody rides alone.
func company(thing: Node3D, seat: Vector3, holds: Vector3, apart := 0.12, on_a_horse := false) -> GameExtra:
	var who := GameExtra.new((Cast.city_kid(rng.randi() % 8, rng) if rng.randf() < 0.35 else Cast.visitor(rng.randi() % 40, rng))["look"])
	scene.add_child(who)
	who.sit_in(thing, seat, holds, apart, on_a_horse)
	return who


## [eye, target] of the camera.
func camera_pose() -> Array:
	return [exit_spot + Vector3(0, 6, 8), exit_spot]


func rider_anim() -> String:
	return "sit"


func info_text() -> String:
	return "Lehn dich zurück und genieß die Fahrt!"


func end_text() -> String:
	return "Was für eine Fahrt!"


func goal_done() -> bool:
	return FairPass.has(ride_id)
