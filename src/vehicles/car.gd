class_name Car
extends Node3D
## A car of the Oststadt (doc/oststadt.md). Kinematic like the actors: an arcade bicycle
## model on the ParkMap. It drives only on drivable ground (streets, crossings, lots) and
## never into a person: it looks ahead along its way and brakes so that it stops in time;
## the last guard refuses any step that would touch somebody. Walls and other cars bounce
## it back softly. Driven by the player (driver), by the traffic (ai) or standing parked.
## The bumper cars of the Kirmes are cars too (kind "scooter"), driving in a closed rink, and so
## are the Möwenbucht's boats (spec "water": on the water only, bobbing, gliding on).

signal bumped(speed: float)

var kind := "small"
var spec := {}
var color := Color.WHITE
var world: World
var yaw := 0.0
var speed := 0.0                 # m/s along the heading (negative = reverse)
var steer := 0.0                 # current steering angle (radians)
var throttle_input := 0.0        # -1 (brake/reverse) .. 1 (gas)
var steer_input := 0.0           # -1 (left) .. 1 (right)
var max_speed_factor := 1.0      # a minigame or the AI may limit the top speed
var driver: Actor = null
var ai: RefCounted = null        # traffic agent (Traffic), sets the inputs
var job := ""                    # minigame vehicle ("taxi", "tow" …): only its job may use it
var locked := false              # nobody may get in (minigame props, the cinema's cars …)
var auto_braked := false         # the safety brake acted in the last step (HUD hint, tests)
var ignore: Car = null           # a car hanging on this one (tow truck) is no obstacle
var horn_time := 0.0
var base_y := 0.0                # ground height (the town is flat; the bumper rink is not at 0)
var arena := Rect2()             # a closed rink (bumper cars): drives only inside it
var arena_cars: Array[Node3D] = []   # the other cars in the rink (same size as this one)
var exit_hint := ""              # set: the driver can't get out (a ride), the toast says why
var mesh: MeshInstance3D
var far_mesh: MeshInstance3D     # the car without small details, beyond NEAR metres
var row: ParkedCars = null       # parked: drawn together with its neighbours, not by its own meshes
var door: CarDoor
var _bump_cooldown := 0.0
var _stopped_time := 0.0
var held_time := 0.0             # seconds the driver has held the car still
var gliding := false             # an AI car between two of its steps (cruise)
var _to := Vector2.ZERO          # … where the last one ends
var _glide_v := Vector2.ZERO
var _glide_turn := 0.0
var _glide_yaw := 0.0
var _glide_left := 0.0
var oars: Array[Node3D] = []     # a rowing boat's oars, a pedal boat's paddle wheel (they move with the speed)
var _stroke := 0.0

const SAFETY_MARGIN := 1.0       # metres kept to a person in front when stopping
const REST_AFTER := 3.0         # held still this long, the driver rests as on a bench
const NEAR := 45.0               # metres up to which the detailed car mesh is shown
const DODGE_RANGE := 9.0         # people this close in front of a fast car jump aside
const STEER_FADE := 20.0         # m/s at which the steering lock is halved (calmer at speed)


func setup(w: World, car_kind: String, col: Color, pos: Vector2, heading: float) -> void:
	world = w
	kind = car_kind
	spec = CarSpecs.spec(kind)
	color = col
	yaw = heading
	name = "Car_%s" % kind
	mesh = MeshInstance3D.new()
	mesh.mesh = CoastModels.boat(kind, col) if on_water() else CityModels.car(kind, col)
	add_child(mesh)
	if on_water():
		base_y = ParkLayout.WATER_Y - 0.08
		mesh.visibility_range_end = 170.0
		mesh.visibility_range_end_margin = 10.0
		oars = CoastModels.boat_parts(self, kind)
		add_to_group("bobbing")
	elif kind != "scooter":
		# Near the full car, further away the one without small details.
		mesh.visibility_range_end = NEAR
		far_mesh = MeshInstance3D.new()
		far_mesh.mesh = CityModels.car(kind, col, true)
		far_mesh.visibility_range_begin = NEAR
		far_mesh.visibility_range_end = 170.0
		far_mesh.visibility_range_end_margin = 10.0
		add_child(far_mesh)
	else:
		mesh.visibility_range_end = 170.0
		mesh.visibility_range_end_margin = 10.0
	door = CarDoor.new()
	door.car = self
	door.radius = length() * 0.5 + 1.4
	add_child(door)
	_set_pose(pos, heading)
	_wake(false)
	visibility_changed.connect(func() -> void:
		if not visible:
			leave_row())


func length() -> float:
	return spec["length"]


## A boat (CarSpecs "water"): drives on the sea only.
func on_water() -> bool:
	return spec.get("water", false)


func width() -> float:
	return spec["width"]


func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward2(h := NAN) -> Vector2:
	var a := yaw if is_nan(h) else h
	return Vector2(sin(a), cos(a))


## Right-hand side of the heading (right-hand traffic: the lane is on this side).
static func right_of(fwd: Vector2) -> Vector2:
	return Vector2(-fwd.y, fwd.x)


## Puts the car somewhere (jobs, tests): the town sorts its cars again.
func place(p: Vector2, heading: float) -> void:
	_set_pose(p, heading)
	if world and world.city:
		world.city.moved_by_hand()


func _set_pose(p: Vector2, heading: float) -> void:
	yaw = heading
	gliding = false
	leave_row()
	global_transform = Transform3D(Basis(Vector3.UP, heading), Vector3(p.x, base_y, p.y))


## Shows its own meshes again: it is about to move or to vanish.
func leave_row() -> void:
	if row:
		row.let_go(self)


## Moves by itself from now on, or stands parked (the town keeps the two apart: City.cars_near).
## The traffic drives its cars (Traffic), the others have their own steps.
func _wake(on: bool) -> void:
	set_physics_process(on and (ai == null or driver != null))
	if on:
		leave_row()
	if world and world.city:
		world.city.car_moves(self, on)


func is_standing() -> bool:
	return absf(speed) < 0.6


## The driver has held the car still for REST_AFTER seconds: sitting, so fatigue recovers.
func resting() -> bool:
	return driver != null and held_time >= REST_AFTER


func is_parked() -> bool:
	return driver == null and ai == null


## Whether `actor` may get in now.
func can_enter(actor: Actor) -> bool:
	return actor.is_human() and driver == null and not locked and is_standing() and actor.vehicle == null


## The largest effective steering angle at the current speed (the AI scales its input by it).
func max_turn() -> float:
	return float(spec["steer"]) / (1.0 + absf(speed) / STEER_FADE)


func set_input(throttle: float, steering: float) -> void:
	throttle_input = clampf(throttle, -1.0, 1.0)
	steer_input = clampf(steering, -1.0, 1.0)
	if ai == null and not is_physics_processing() and (absf(throttle_input) > 0.01 or not is_standing()):
		_wake(true)


## Wakes the car up (driver or AI took over).
func activate() -> void:
	if gliding:
		_set_pose(pos2(), rotation.y)
	_wake(true)


# --- Geometry ------------------------------------------------------------------------

## The four corners of the footprint at a pose (grown by `margin`).
func corners(p: Vector2, h: float, margin := 0.0) -> PackedVector2Array:
	var f := forward2(h) * (length() * 0.5 + margin)
	var r := right_of(forward2(h)) * (width() * 0.5 + margin)
	return PackedVector2Array([p + f + r, p + f - r, p - f - r, p - f + r])


## True if q lies within the footprint grown by `margin`.
func contains(q: Vector2, margin := 0.0) -> bool:
	var d := q - pos2()
	var f := forward2()
	return absf(d.dot(f)) <= length() * 0.5 + margin and absf(d.dot(right_of(f))) <= width() * 0.5 + margin


## Separating axis test of two car footprints.
static func overlap(a_pos: Vector2, a_yaw: float, a_size: Vector2, b_pos: Vector2, b_yaw: float, b_size: Vector2) -> bool:
	var af := Vector2(sin(a_yaw), cos(a_yaw))
	var bf := Vector2(sin(b_yaw), cos(b_yaw))
	var axes := [af, right_of(af), bf, right_of(bf)]
	var d := b_pos - a_pos
	for ax: Vector2 in axes:
		var ra := absf(af.dot(ax)) * a_size.y * 0.5 + absf(right_of(af).dot(ax)) * a_size.x * 0.5
		var rb := absf(bf.dot(ax)) * b_size.y * 0.5 + absf(right_of(bf).dot(ax)) * b_size.x * 0.5
		if absf(d.dot(ax)) > ra + rb:
			return false
	return true


func size2() -> Vector2:
	return Vector2(width(), length())


## Ground, obstacles, other cars and people at a pose. Returns "" when free, otherwise
## "wall", "car" or "person".
func pose_blocked(p: Vector2, h: float) -> String:
	var f := forward2(h)
	var r := right_of(f)
	var hl := length() * 0.5
	var hw := width() * 0.5
	for k: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var q := p + f * hl * k.x + r * hw * k.y
		if arena.has_area():
			if not arena.has_point(q):
				return "wall"
		elif not (CoastMap.sailable(world.map, q) if on_water() else world.map.is_drivable(q)):
			return "wall"
	for other: Node3D in arena_cars:
		if overlap(p, h, size2(), Vector2(other.position.x, other.position.z), other.rotation.y, size2()):
			return "car"
	if on_water() and world.coast:
		for other: Car in world.coast.boats:
			if other != self and other.pos2().distance_to(p) < 6.0 and overlap(p, h, size2(), other.pos2(), other.yaw, other.size2()):
				return "car"
	elif world.city:
		for other: Car in world.city.cars_near(p, 10.0):
			if other == self or other == ignore or other.ignore == self:
				continue
			if overlap(p, h, size2(), other.pos2(), other.yaw, other.size2()):
				return "car"
	for a in world.actors_near(Vector3(p.x, 0.0, p.y), 7.0):
		if a.vehicle != null or a == driver or not _in_arena(a):
			continue
		var d := Vector2(a.global_position.x, a.global_position.z) - p
		if absf(d.dot(f)) <= hl + a.radius and absf(d.dot(r)) <= hw + a.radius:
			return "person"
	return ""


## People outside a rink (watching the bumper cars) are not in its way.
func _in_arena(a: Actor) -> bool:
	return not arena.has_area() or arena.has_point(Vector2(a.global_position.x, a.global_position.z))


## Free distance in front of the car (behind it when reversing) up to the nearest person
## in its way, or INF. People within `dodge` metres in front of a fast player car jump aside.
func gap_to_people(reverse: bool, p := pos2()) -> float:
	var f := forward2()
	var r := right_of(f)
	var hl := length() * 0.5
	var corridor := width() * 0.5 + 0.55
	var best := INF
	var dodge := driver != null and absf(speed) > 2.5
	# As far as it takes to stop, and then some.
	var reach := minf(30.0, hl + speed * speed / (1.6 * float(spec["brake"])) + 5.0 + (DODGE_RANGE if dodge else 0.0))
	for a in world.actors_near(Vector3(p.x, 0.0, p.y), reach):
		if a.vehicle != null or a == driver or not _in_arena(a):
			continue
		var d := Vector2(a.global_position.x, a.global_position.z) - p
		var along := d.dot(f) * (-1.0 if reverse else 1.0)
		var side := d.dot(r)
		if along < hl - 0.3 or absf(side) > corridor + a.radius + absf(steer) * along * 0.5:
			continue
		var gap := along - hl - a.radius
		best = minf(best, gap)
		if dodge and gap < DODGE_RANGE and not a.controlled:
			a.dodge(Vector3(f.x, 0, f.y) * (-1.0 if reverse else 1.0), signf(side) if absf(side) > 0.05 else 1.0)
	return best


# --- Driving ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if world == null:
		return
	_drive(delta)
	if driver:
		carry_driver()
	horn_time = maxf(0.0, horn_time - delta)
	_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	held_time = held_time + delta if driver and is_standing() else 0.0
	# Parked and still: sleep until somebody drives again.
	if driver == null and ai == null and is_standing() and absf(throttle_input) < 0.01:
		_stopped_time += delta
		if _stopped_time > 0.5:
			speed = 0.0
			_wake(false)
	else:
		_stopped_time = 0.0


## The top speed now (0 while a race counts down).
func _top() -> float:
	return maxf(float(spec["max"]) * max_speed_factor, 0.01)


## Steering and speed after `delta` seconds of the inputs.
func _pedals(delta: float) -> void:
	var sp := spec
	var top := _top()
	# Wheels turn in at 3.2 rad/s and come back more than twice as fast (letting go of the
	# stick straightens the car without counter-steering).
	var want := steer_input * float(sp["steer"])
	var back := absf(want) < absf(steer) or want * steer < 0.0
	steer = move_toward(steer, want, delta * (7.5 if back else 3.2))
	var t := throttle_input
	if t > 0.05:
		if speed < -0.3:
			speed = move_toward(speed, 0.0, float(sp["brake"]) * delta)
		else:
			speed = minf(top, speed + float(sp["accel"]) * t * delta * (1.0 - 0.5 * clampf(speed / top, 0.0, 1.0)))
	elif t < -0.05:
		if speed > 0.3:
			speed = move_toward(speed, 0.0, float(sp["brake"]) * -t * delta)
		else:
			speed = maxf(-float(sp["reverse"]), speed - float(sp["accel"]) * 0.6 * -t * delta)
	else:
		speed = move_toward(speed, 0.0, float(sp.get("drag", 1.8)) * delta)
	if speed > top:
		speed = move_toward(speed, top, float(sp["brake"]) * delta)

## Slows down so that it stops SAFETY_MARGIN before somebody `gap` metres ahead.
func _brake_for(gap: float, delta: float) -> void:
	if gap == INF:
		return
	var brake: float = spec["brake"]
	var allowed := sqrt(2.0 * brake * maxf(0.0, gap - SAFETY_MARGIN))
	if absf(speed) > allowed:
		auto_braked = true
		speed = signf(speed) * maxf(allowed, absf(speed) - brake * 1.5 * delta)


func _drive(delta: float) -> void:
	_pedals(delta)
	# Safety brake: stop in time before anybody in the way.
	auto_braked = false
	if absf(speed) > 0.05:
		_brake_for(gap_to_people(speed < 0.0), delta)
	if on_water():
		_row(delta)
	if absf(speed) < 0.01:
		if on_water() and absf(steer_input) > 0.05:
			_turn_on_the_spot(delta)
		return
	var top := _top()
	var eff := steer / (1.0 + absf(speed) / STEER_FADE)
	# Positive steer turns right: yaw grows to the left (yaw 0 faces +z, PI/2 faces +x).
	var new_yaw := yaw - speed * tan(eff) / float(spec["wheelbase"]) * delta
	if on_water():
		# Paddling turns a slow boat round, too.
		new_yaw -= steer_input * float(spec["turn"]) * delta * (1.0 - clampf(absf(speed) / top, 0.0, 1.0))
	var p := pos2()
	var step := speed * delta
	var np := p + forward2(new_yaw) * step
	var hit := pose_blocked(np, new_yaw)
	if hit == "":
		_set_pose(np, new_yaw)
		return
	# Arcade: a glancing hit deflects the car along the wall or car (the player's car only;
	# the traffic keeps its lanes).
	if hit != "person" and driver and _glance(p, new_yaw, step, delta):
		return
	# Slide: keep the old heading, or only turn.
	var np2 := p + forward2() * step
	if hit != "person" and pose_blocked(np2, yaw) == "":
		_set_pose(np2, yaw)
		return
	if pose_blocked(p, new_yaw) == "":
		_set_pose(p, new_yaw)
	if hit == "person":
		auto_braked = true
		speed = 0.0
		return
	_bump(hit)


## Where the last step took it (a gliding car is shown on the way there).
func here() -> Vector2:
	return _to if gliding else pos2()


## A step of the traffic's cars (Traffic): `delta` seconds along the lane; the car glides there
## during the next `ahead` seconds (0: it is there at once). `near`: the cars close by.
func cruise(delta: float, ahead: float, near: Array[Car]) -> void:
	horn_time = maxf(0.0, horn_time - delta)
	var p := here()
	_pedals(delta)
	auto_braked = false
	if speed > 0.05:
		_brake_for(gap_to_people(false, p) - speed * ahead * 0.5, delta)
	if speed < 0.01:
		if gliding and p.distance_squared_to(pos2()) < 0.0001:
			_set_pose(p, yaw)
		return
	var turn := -speed * tan(steer / (1.0 + speed / STEER_FADE)) / float(spec["wheelbase"]) * delta
	var np := p + forward2(yaw + turn) * speed * delta
	for other in near:
		if other != ignore and other.ignore != self and other.here().distance_to(np) < 7.0 \
				and overlap(np, yaw + turn, size2(), other.here(), other.yaw, other.size2()):
			if not overlap(p, yaw, size2(), other.here(), other.yaw, other.size2()):
				speed = 0.0
				return
	if ahead <= 0.0:
		_set_pose(np, yaw + turn)
		return
	var from := pos2()
	var shown_yaw := _glide_yaw if gliding else yaw
	yaw += turn
	_to = np
	_glide_v = (np - from) / ahead
	_glide_yaw = shown_yaw
	_glide_turn = angle_difference(shown_yaw, yaw) / ahead
	_glide_left = ahead
	gliding = true


## A frame on the way to the end of the last step; false when it is there.
func glide_on(delta: float) -> bool:
	if not gliding or _glide_left <= 0.0:
		return false
	var t := minf(delta, _glide_left)
	_glide_left -= t
	_glide_yaw += _glide_turn * t
	transform = Transform3D(Basis(Vector3.UP, _glide_yaw), position + Vector3(_glide_v.x * t, 0.0, _glide_v.y * t))
	return _glide_left > 0.0


## A standing boat turns on the spot while the driver steers.
func _turn_on_the_spot(delta: float) -> void:
	var nh := yaw - steer_input * float(spec["turn"]) * delta
	if pose_blocked(pos2(), nh) == "":
		_set_pose(pos2(), nh)


## The oars sweep (the paddle wheel turns) with the boat's speed and the driver's pedalling.
func _row(delta: float) -> void:
	if oars.is_empty():
		return
	var effort := maxf(absf(throttle_input), absf(steer_input) * 0.6) if driver else 0.0
	_stroke += delta * (absf(speed) * 1.6 + effort * 2.5) * (signf(speed) if absf(speed) > 0.1 else 1.0)
	CoastModels.move_boat_parts(oars, kind, _stroke, effort > 0.05 or absf(speed) > 0.2)


## Angles (degrees) a glancing hit may deflect the car by; steeper hits bump.
const GLANCE_ANGLES := [6.0, 12.0, 20.0, 28.0, 36.0, 42.0]
## Steeper deflections, only towards the side the player steers to.
const STEER_ANGLES := [55.0, 70.0, 85.0]
## How fast a glancing car turns parallel to what it touches (radians per second).
const GLANCE_TURN := 2.2


## Tries to go on along the obstacle: the move turned by a small angle (to the freer side,
## the steering side first), the car turning a little that way too. Costs a bit of speed.
## Steering into it also turns along steeper obstacles, backing off a few centimetres.
func _glance(p: Vector2, h: float, step: float, delta: float) -> bool:
	var dir := signf(speed) if absf(speed) > 0.001 else 1.0
	var steering := absf(steer_input) > 0.3
	# Positive steering turns right (yaw down) going forward, the other way reversing.
	var side := -signf(steer_input) * dir if steering else 1.0
	var tries := []
	for deg: float in GLANCE_ANGLES:
		tries.append([deg, side])
		if not steering:
			tries.append([deg, -side])   # steering picks the side
	if steering:
		for deg: float in STEER_ANGLES:
			tries.append([deg, side])
	for t: Array in tries:
		var a := deg_to_rad(t[0])
		var s: float = t[1]
		var nh := h + s * minf(a, GLANCE_TURN * delta)
		var np := _about_rear_axle(p, h, nh) + forward2(h + s * a) * step * cos(a)
		if pose_blocked(np, nh) != "":
			continue
		_set_pose(np, nh)
		var impact := absf(speed) * sin(a)
		speed -= speed * sin(a) * 3.0 * delta
		if impact > 3.0 and _bump_cooldown <= 0.0:
			_bump_cooldown = 0.6
			bumped.emit(impact)   # jobs count a hard scrape as a bump
			Sound.play("bump", global_position, -10.0)
		return true
	if steering:
		# Nose against it: pivot out, backing off a little while turning.
		# The front corner moves forward by half the width times the turn: back off a bit more.
		var turn := GLANCE_TURN * 0.5 * delta
		var nh := h + side * turn
		var np := _about_rear_axle(p, h, nh) - forward2(h) * dir * (width() * 0.5 * turn + 0.02)
		if pose_blocked(np, nh) == "":
			_set_pose(np, nh)
			speed *= 0.5
			return true
	return false


## Where the car's centre goes when it turns from h to nh about its rear axle (like a car,
## so the tail does not swing into the curb).
func _about_rear_axle(p: Vector2, h: float, nh: float) -> Vector2:
	var axle := length() * 0.3
	return p - forward2(h) * axle + forward2(nh) * axle


func _bump(what: String) -> void:
	var hard := absf(speed)
	if hard > 2.5 and _bump_cooldown <= 0.0:
		_bump_cooldown = 0.6
		bumped.emit(hard)
		Sound.play("bump", global_position, -2.0 if hard > 6.0 else -8.0)
		if driver and driver.controlled and UI.game:
			UI.game.camera.shake(clampf(hard / 20.0, 0.1, 0.5))
	speed = -speed * 0.25 if hard > 2.5 else 0.0
	if what == "car":
		speed *= 0.5


## Where the driver sits and which way they look.
func driver_place() -> Array:
	var f := forward2()
	var seat := pos2()
	var facing := yaw
	if kind == "scooter":
		seat += f * -0.35
	elif kind == "rowboat":
		seat += f * 0.15
		facing = yaw + PI   # rowers look back over the stern
	elif kind == "pedalo":
		seat += right_of(f) * -0.34 + f * -0.2
	elif kind == "oldtimer":
		seat += right_of(f) * -0.32 + f * -0.98   # on the leather seat, behind the wheel
	elif spec["open"]:
		seat += f * -0.15 if kind == "kart" else right_of(f) * -width() * 0.22 + f * -0.1
	return [Vector3(seat.x, global_position.y + seat_height() - HumanRig.SEATED, seat.y), facing]


## Keeps the driver (the player's actor) at the driver's seat.
func carry_driver() -> void:
	var at := driver_place()
	var f := forward2()
	driver.global_position = at[0]
	driver.yaw = at[1]
	driver.rotation.y = at[1]
	driver.velocity = Vector3(f.x, 0, f.y) * speed


## Where the driver's hands are (left, right; global): on the steering wheel, turning with it, or
## on the oars. Empty where there is nothing to hold.
func hand_places() -> Array[Vector3]:
	var wheel := {"kart": [Vector3(0, 0.47, 0.13), 0.125], "scooter": [Vector3(0, 1.08, 0.0), 0.19], "oldtimer": [Vector3(0.32, 1.26, -0.47), 0.165]}
	var out: Array[Vector3] = []
	if wheel.has(kind):
		var middle: Vector3 = wheel[kind][0]
		for side: float in [1.0, -1.0]:
			var a := steer * -1.4 + (0.15 if side > 0.0 else PI - 0.15)
			out.append(to_global(middle + Vector3(cos(a), sin(a) * 0.75, -sin(a) * 0.5) * float(wheel[kind][1])))
	elif kind == "rowboat" and oars.size() == 2:
		for i: int in [0, 1]:   # rowers face the stern: their left is the boat's right
			out.append(oars[i].to_global(Vector3(-0.5 * float(oars[i].get_meta("side")), 0.05, 0.0)))
		if driver and driver.to_local(out[0]).x < driver.to_local(out[1]).x:
			out.reverse()
	return out


## Top of the driver's seat above the vehicle's origin (open cars show the driver sitting).
func seat_height() -> float:
	match kind:
		"kart": return 0.33
		"scooter": return 0.8
		"pedalo": return 0.36
		"rowboat": return 0.425
		"oldtimer": return 1.08
	return 0.9


## How far the feet are below the seat: low seats stretch the legs out. (Legs that vanish in the
## body hang down.)
func leg_room() -> float:
	return {"kart": 0.21, "pedalo": 0.2, "rowboat": 0.25}.get(kind, 0.47)


## Honk: people nearby turn round, animals jump.
func honk() -> void:
	if horn_time > 0.0:
		return
	horn_time = 0.8
	Sound.play(horn_sound(), global_position)
	for a in world.actors_near(global_position, 12.0):
		if a == driver or a.controlled or a.vehicle:
			continue
		a.face(global_position)
		if a.is_human() and randf() < 0.4:
			a.say(VoiceLines.pick(a, VoiceLines.HONKED), 2.0)


## The horn's sound: a bought horn (car parts at the scrapyard) for the player.
func horn_sound() -> String:
	if on_water():
		return "bell"
	if driver and driver.controlled:
		match Items.tool_tier(driver.inventory, "horn"):
			1: return "horn_duck"
			2: return "horn_cucaracha"
			3: return "horn_fanfare"
	return "horn"
