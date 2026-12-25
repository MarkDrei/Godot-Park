class_name CameraRig
extends Camera3D
## Third-person orbit camera with terrain avoidance, smooth target switching
## and an override mode for minigames.

var target: Actor
var world: World
var yaw := PI
var pitch := -0.32
var distance := 5.5
var zoom := 1.0
var height := 1.5
var manual_timer := 0.0
var sensitivity := 1.0

var _focus := Vector3.ZERO
var _transition := 0.0
var _transition_from := Vector3.ZERO
var _override := false
var _override_xf := Transform3D()
var _override_blend := 0.0
var _shake := 0.0
var car: Car = null                 # the car the player drives (camera further out)
var _walk_view := Vector3.ZERO      # distance, height, pitch before getting into the car
var _pull := 1.0                    # < 1 while a building stands between camera and focus


func setup(w: World) -> void:
	world = w
	fov = 62.0
	near = 0.08
	far = 900.0
	current = true


func follow(a: Actor, smooth := true) -> void:
	if smooth and target:
		_transition_from = _focus
		_transition = 1.0
	target = a
	var size := a.rig.height
	height = clampf(size * 0.85, 0.3, 1.6)
	distance = clampf(size * 3.4, 2.4, 6.0)
	pitch = -0.32 if size > 1.2 else -0.42
	if not smooth:
		yaw = a.yaw + PI
		_focus = a.global_position + Vector3(0, height, 0)


## Driving view: further back and higher, turning with the car. drive(null) restores the
## walking view.
func drive(c: Car) -> void:
	if c and car == null:
		_walk_view = Vector3(distance, height, pitch)
	elif c == null and car:
		distance = _walk_view.x
		height = _walk_view.y
		pitch = _walk_view.z
	car = c
	if c:
		distance = clampf(c.length() * 1.3 + 3.2, 4.5, 14.0)
		height = clampf(float(c.spec["height"]) * 0.9, 0.8, 2.6)
		pitch = -0.3
		yaw = c.yaw + PI
		manual_timer = 0.0


## Swings behind somebody who looks that way, `aside` a little beside them, and stays there for `secs`.
func look_along(facing: float, aside := 0.0, secs := 2.5) -> void:
	var from := yaw
	var to := facing + PI + aside
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: yaw = lerp_angle(from, to, k), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	manual_timer = secs


func orbit(dx: float, dy: float) -> void:
	yaw -= dx * 0.005 * sensitivity
	pitch = clampf(pitch - dy * 0.004 * sensitivity, -1.25, 0.35)
	manual_timer = 2.5


func zoom_by(f: float) -> void:
	zoom = clampf(zoom * f, 0.45, 3.5)


func shake(amount := 0.3) -> void:
	_shake = amount


## Camera transform override (minigames, cut-scenes). Pass null-ish via end_override.
func set_override(xf: Transform3D) -> void:
	_override = true
	_override_xf = xf


func end_override() -> void:
	_override = false


func _process(delta: float) -> void:
	if target == null or world == null:
		return
	world.focus = target.global_position
	var desired_focus := target.global_position + Vector3(0, height, 0)
	if _transition > 0.0:
		_transition = maxf(0.0, _transition - delta / 1.2)
		var k := 1.0 - _transition
		k = k * k * (3.0 - 2.0 * k)
		_focus = _transition_from.lerp(desired_focus, k)
	else:
		_focus = _focus.lerp(desired_focus, clampf(delta * 10.0, 0.0, 1.0))
	# Drift behind the character while walking, unless the player steers the camera.
	manual_timer -= delta
	var turn := Input.get_axis("cam_left", "cam_right")
	if absf(turn) > 0.1:
		yaw -= turn * delta * 2.2
		manual_timer = 2.5
	if car and is_instance_valid(car):
		# Behind the car, quickly; when reversing the camera stays put.
		if manual_timer <= 0.0 and car.speed > 0.5:
			yaw = lerp_angle(yaw, car.yaw + PI, clampf(delta * 2.4, 0.0, 1.0))
	elif manual_timer <= 0.0 and target.velocity.length() > 0.6:
		yaw = lerp_angle(yaw, target.yaw + PI, clampf(delta * 0.8, 0.0, 1.0))
	var d := distance * zoom
	var offset := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * d
	# A house (or the park's kiosk) between the focus and the camera (or close beside it, its wall would fill half
	# the picture) pulls the camera in front of it.
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.06     # the arm goes in and out smoothly anyway
		_free_arm = _room_behind(offset)
	_pull = move_toward(_pull, _free_arm, delta * (6.0 if _free_arm < _pull else 1.5))
	var pos := _focus + offset * _pull
	# Keep above ground (and bridges).
	var steps := 4
	for i in range(1, steps + 1):
		var p := _focus.lerp(pos, float(i) / steps)
		var gy := world.map.walk_height(p.x, p.z) + 0.35
		if p.y < gy:
			pos.y += gy - p.y
	var xf := Transform3D(Basis(), pos).looking_at(_focus, Vector3.UP)
	_override_blend = move_toward(_override_blend, 1.0 if _override else 0.0, delta * 1.6)
	if _override_blend > 0.0:
		var k2 := _override_blend * _override_blend * (3.0 - 2.0 * _override_blend)
		xf = xf.interpolate_with(_override_xf, k2)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		xf.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.1
		xf.basis = xf.basis * Basis.from_euler(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.05 * fov / 62.0)
	global_transform = xf


var _look_wait := 0.0        # seconds until the arm is looked at again
var _free_arm := 1.0


## How much of the camera's arm `offset` is free of roofs, a quarter at least. (Every point on it is
## looked at in the map's cells directly: ParkMap.roof_at.)
func _room_behind(offset: Vector3) -> float:
	if _focus.x >= ParkLayout.CITY_EDGE - 20.0 and not world.map.city_ready:
		return 1.0
	var aside := Vector2(offset.z, -offset.x).normalized() * 0.9
	var from := Vector2(_focus.x, _focus.z) - ParkMap.ORIGIN
	var roofs := world.map.roof
	for i in range(1, 13):
		var k := i / 12.0
		var p := from + Vector2(offset.x, offset.z) * k
		var low := (_focus.y + offset.y * k - 0.6) * 10.0      # the cells hold decimetres
		var out := aside * k
		for q: Vector2 in [p, p + out, p - out]:
			var cell := clampi(int(q.y), 0, ParkMap.H - 1) * ParkMap.W + clampi(int(q.x), 0, ParkMap.W - 1)
			if roofs[cell] > 0 and low < roofs[cell]:
				return maxf(0.25, k - 0.12)
	return 1.0


## Ground point under a screen position (ray-marched against the height field).
func ground_point(screen: Vector2) -> Vector3:
	var o := project_ray_origin(screen)
	var dir := project_ray_normal(screen)
	var t := 0.0
	for i in 400:
		var p := o + dir * t
		var gy := world.map.walk_height(p.x, p.z)
		if p.y <= gy:
			return Vector3(p.x, gy, p.z)
		t += 0.25 if t < 30.0 else 0.6
		if t > 160.0:
			break
	return Vector3.INF
