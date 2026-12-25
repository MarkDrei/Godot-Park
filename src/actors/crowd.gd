class_name Crowd
extends Node
## Updates everybody but the player's character (doc/performance.md). Nobody has a _physics_process
## of their own: people and animals take turns. A step (needs, plans, steering, collisions) comes
## some ten times a second for those on the screen, a few times for the others. In between, whoever
## is seen glides on to where the step said, in every frame, and their bodies move the more often
## the bigger they are on the screen. The time between two steps adds up, so walking, needs and
## plans stay the same.

const RING := 64
## Seconds between two steps: on the screen up to 12 m, 50 m from the camera's focus, further away …
const SEEN := [0.066, 0.1, 0.15]
## … and off the screen up to 60 m, 120 m, further away; at home.
const UNSEEN := [0.2, 0.34, 0.5]
const AT_HOME := 1.0
## Nobody goes further than this in one step (metres): a longer one could skip over a wall.
const LONGEST := 0.7
## Beyond, people are not drawn (Rig: the body's visibility range).
const DRAWN := 140.0
## Seconds between two poses by the distance to the camera (metres, for the usual lens).
const POSES := [[7.0, 0.0], [14.0, 0.03], [28.0, 0.05], [50.0, 0.08], [DRAWN, 0.16]]
## Who stands, sits or lies hardly moves: this many times less often.
const STILL := 3.0
const STILL_POSES := ["idle", "sit", "sleep", "read", "chess", "lie", "blanket"]

var world: World
var shown: Array[Actor] = []        # who is on the screen (or right behind its edge)
var _gliding: Array[Actor] = []
var _ring: Array[Array] = []        # who is due in which physics frame
var _frame := 0
var _now := 0.0                     # seconds of the game
var _camera: Camera3D
var _eye := Vector3.ZERO
var _looked := -1
var _lens := 1.0                    # how much nearer the camera's lens brings things


func _init(w: World) -> void:
	world = w
	name = "Crowd"
	for i in RING:
		_ring.append([])


## `a` takes part from now on (registered, let go by the player, woken up).
func add(a: Actor) -> void:
	a.stepped_at = _now
	_schedule(a, 1 + randi() % 8)


## Something happened to `a`: its step comes in the next physics frame.
func hurry(a: Actor) -> void:
	if a.due > _frame + 1:
		_schedule(a, 1)


func _schedule(a: Actor, frames: int) -> void:
	frames = mini(frames, RING - 1)
	a.due = _frame + frames
	_ring[a.due % RING].append(a)


## Seconds until the next step of `a`.
func pace(a: Actor) -> float:
	if a.inside:
		return AT_HOME
	var d := a.lod_distance
	var t: float
	if a.seen:
		t = SEEN[0] if d < 12.0 else (SEEN[1] if d < 50.0 else SEEN[2])
	else:
		t = UNSEEN[0] if d < 60.0 else (UNSEEN[1] if d < 120.0 else UNSEEN[2])
	var v := a.velocity.length()
	return minf(t, LONGEST / v) if v > 1.4 else t


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return      # time stands still
	_frame += 1
	_now += delta
	var due: Array = _ring[_frame % RING]
	if due.is_empty():
		return
	_ring[_frame % RING] = []
	_look()
	for a: Actor in due:
		if a.due != _frame or a.dormant or a.controlled:
			continue
		var p := a.global_position
		a.lod_distance = Vector2(p.x - world.focus.x, p.z - world.focus.z).length()
		_see(a, p)
		var since := _now - a.stepped_at
		a.stepped_at = _now
		var frames := clampi(int(pace(a) / delta), 1, RING - 1)
		_schedule(a, frames)
		a.step(since, frames * delta)


## Whether something at `p` is on the screen, up to `reach` metres away.
func sees(p: Vector3, reach := DRAWN) -> bool:
	_look()
	var d := _eye.distance_to(p)
	return d < reach and (d < 8.0 or _camera != null and _camera.is_position_in_frustum(p + Vector3(0, 0.9, 0)))


func _look() -> void:
	var f := Engine.get_physics_frames()
	if f == _looked:
		return
	_looked = f
	_camera = get_viewport().get_camera_3d()
	if _camera:
		_eye = _camera.global_position
		_lens = tan(deg_to_rad(75.0) * 0.5) / maxf(tan(deg_to_rad(_camera.fov) * 0.5), 0.05)


## Whether `a` at `p` is on the screen.
func _see(a: Actor, p: Vector3) -> void:
	var d := _eye.distance_to(p)
	a.eye_distance = d / _lens
	var on := not a.inside and d < DRAWN and (d < 6.0 or _camera != null and _camera.is_position_in_frustum(p + Vector3(0, 0.9, 0)))
	if on != a.seen:
		a.seen = on
		if on:
			shown.append(a)
			a.pose_wait = 0.0
		else:
			shown.erase(a)


## Forgets `a` where it is on the screen (asleep, at home, the player's now).
func hide(a: Actor) -> void:
	if a.seen:
		a.seen = false
		shown.erase(a)


## `a` glides to where its step wants it (Actor.glide).
func glide(a: Actor) -> void:
	_gliding.append(a)


func _process(delta: float) -> void:
	var i := _gliding.size()
	while i > 0:
		i -= 1
		if not _gliding[i].glide_on(delta):
			_gliding[i] = _gliding[-1]
			_gliding.pop_back()
	for a in shown:
		a.pose_wait -= delta
		a.pose_time += delta
		if a.pose_wait <= 0.0:
			a.pose_wait = _pose_pause(a)
			a.show_pose()
		if not a.leash_dogs.is_empty():
			a.draw_leashes()


func _pose_pause(a: Actor) -> float:
	if not a.puppet.is_empty():
		return 0.0
	for e: Array in POSES:
		if a.eye_distance < e[0]:
			var t: float = e[1]
			if t > 0.03 and a.rig.has_overlays():
				return 0.03       # a bubble or a heart rises
			if t > 0.0 and a.pose_time_left() <= 0.0 and a.velocity.length_squared() < 0.02 and a.pose_anim() in STILL_POSES:
				t *= STILL
			return t
	return 0.3
