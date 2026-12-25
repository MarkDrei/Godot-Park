class_name Cinema
extends Minigame
## The drive-in cinema (doc/oststadt.md): in the evening the silent film "Der Bankräuber vom Stadtpark" (CinemaFilm)
## runs on the big screen, with a piano (CinemaPiano). Buy a ticket at the booth, park in a row facing the screen and
## watch it from the driver's seat, through the windscreen, joy rises; popcorn comes to the window, and as at every
## drive-in one claps with horn and headlights: the others answer.

const SHOW := [19.0, 26.0]          # film evenings: 19:00 to 02:00
const PRICE := 300
const SEEN_FROM := 130.0            # metres from which passers-by see the film move …
const PASSING := 7.0                # … with so many pictures a second (a picture is 250 draw calls)
const EYE := Vector3(0, 1.05, 18.0)  # the driver's eye, seen from the foot of the screen
const TILT := 0.302                 # the cars stand nose up
const FOV := 36.0
## What the film's noise maker does: [reel, second, sound, volume, pitch].
const NOISES := [["park", 5.6, "creak", -8.0, 0.8], ["park", 5.9, "quack", -8.0, 1.0], ["park", 6.7, "quack", -10.0, 1.2], ["park", 10.3, "splash", -14.0, 1.4], ["park", 10.5, "quack", -10.0, 1.1],
	["chase", 4.1, "boing", -12.0, 1.2], ["chase", 5.0, "flap", -8.0, 1.0], ["chase", 6.4, "thunk", -6.0, 0.8], ["chase", 7.4, "tin", -14.0, 0.8], ["chase", 11.3, "chime", -14.0, 1.6],
	["race", 0.8, "honk", -14.0, 1.0], ["race", 3.0, "honk", -14.0, 1.2], ["race", 5.9, "gust", -12.0, 1.5], ["race", 9.75, "boing", -6.0, 0.7], ["race", 10.8, "quack", -8.0, 1.0],
	["end", 3.4, "chime", -14.0, 1.5], ["end", 6.0, "quack", -12.0, 1.0]]

var screen: MeshInstance3D
var film: CinemaFilm
var material: ShaderMaterial
var watching := false
var film_t := 0.0
var booth: FunctionSpot
var spot: FunctionSpot
var car: Car
var popcorn := 0.0                  # how much of the tub is left
var honks := 0
var _piano: CinemaPiano
var _heard := {}
var _cab: Node3D
var _tub: MeshInstance3D
var _tub_shown := -1
var _nodder: MeshInstance3D
var _glow: OmniLight3D
var _light := Color.BLACK
var _beams := [0.0, 0.0, 0.0, 0.0]  # headlights of the audience on the screen
var _own := 0.0                     # … and one's own
var _answers: Array[Array] = []     # [seconds to go, pitch, which car]


func _init() -> void:
	title = "Autokino"
	never_rests = true


func describe() -> String:
	return "Abends ab 19 Uhr läuft im Autokino ein Film. Ticket an der Kasse, dann mit dem Auto vor die Leinwand."


func goal_done() -> bool:
	return GameState.stat("films_watched") > 0


## Screen, subtitles and the two spots (called when the Oststadt is loaded).
func build_city(parent: Node3D) -> void:
	var lot: Rect2 = CityLayout.LOTS["cinema"]["rect"]
	var cx := lot.get_center().x
	screen = MeshInstance3D.new()
	screen.mesh = CityModels.screen_quad()
	material = ShaderMaterial.new()
	material.shader = preload("res://src/shaders/film.gdshader")
	film = CinemaFilm.new()
	parent.add_child(film)
	material.set_shader_parameter("film", film.get_texture())
	screen.material_override = material
	screen.position = Vector3(cx, 7.6, lot.position.y + 3.0 + 0.0)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(screen)
	booth = FunctionSpot.new()
	booth.name = "CinemaBooth"
	booth.position = Vector3(179.5, 0.0, -172.0)
	booth.radius = 3.2
	booth.from_car = true
	booth.prompt_fn = func(_a: Actor) -> String:
		if not is_show_time():
			return "Kasse: heute ab 19 Uhr"
		if has_ticket():
			return "Ticket gekauft – vor die Leinwand fahren"
		if not karla_here():
			return "Kasse (Kino-Karla ist gerade nicht da)"
		return "Ticket kaufen (%s)" % GameState.format_money(PRICE)
	booth.available_fn = func(a: Actor) -> bool: return is_show_time() and not has_ticket() and karla_here() and a.vehicle != null and a.vehicle.is_standing()
	booth.action_fn = func(_a: Actor) -> void: buy_ticket()
	parent.add_child(booth)
	spot = FunctionSpot.new()
	spot.name = "CinemaRows"
	spot.position = Vector3(cx, 0.0, lot.position.y + 31.0)
	spot.radius = 24.0
	spot.from_car = true
	spot.prompt_fn = func(a: Actor) -> String:
		if not is_show_time() or a.vehicle == null:
			return ""
		if not has_ticket():
			return "Erst ein Ticket an der Kasse kaufen"
		return "Film schauen" if parked_well(a.vehicle) else "In eine Parkbucht vor der Leinwand stellen"
	spot.available_fn = func(a: Actor) -> bool: return a.vehicle != null and is_show_time() and has_ticket() and parked_well(a.vehicle) and not active
	spot.action_fn = func(a: Actor) -> void: try_start(a)
	parent.add_child(spot)


## Kino-Karla sells the tickets at the booth.
func karla_here() -> bool:
	var k := world.find_actor("karla")
	return k != null and not k.inside and k.visible and not k.controlled and k.distance_to(Vector3(185.3, 0, -173.5)) < 4.0


static func is_show_time() -> bool:
	var h := Clock.hour()
	return h >= SHOW[0] or h < SHOW[1] - 24.0


## The evening the current show belongs to (after midnight: the day before).
static func show_day() -> int:
	return Clock.day - (1 if Clock.hour() < 12.0 else 0)


func has_ticket() -> bool:
	return GameState.done_today("cinema_ticket", show_day())


func buy_ticket() -> void:
	if has_ticket() or not GameState.spend(PRICE):
		return
	GameState.mark_today("cinema_ticket", show_day())   # the evening the ticket is for
	Sound.play("coin")
	GameState.toast.emit("Ticket gekauft! Fahr in eine Reihe vor der Leinwand.", "info")


## Standing in one of the spots, facing the screen.
func parked_well(c: Car) -> bool:
	if not c.is_standing():
		return false
	for s: Dictionary in CityBuilder.cinema_spots():
		if c.pos2().distance_to(s["pos"]) < 2.6 and absf(angle_difference(c.yaw, s["yaw"])) < 0.5:
			return true
	return false


func can_start(a: Actor) -> bool:
	return a.vehicle != null and not active


func begin() -> void:
	car = actor.vehicle
	watching = true
	film_t = 0.0
	popcorn = 0.0
	honks = 0
	_tub_shown = -1
	_heard.clear()
	_answers.clear()
	_piano = CinemaPiano.new()
	GameState.add_stat("films_watched")
	car.visible = false
	actor.visible = false
	hud.bare = true
	_take_seat()
	main_button("Hupen")
	add_button("Popcorn (%s)" % GameState.format_money(Food.ITEMS["popcorn"]["price"]), func() -> void: _popcorn(), 230)
	hint("Im Autokino klatscht man mit der Hupe")
	later(10.0, func() -> void: hint(""))


## In the driver's seat, leaning back: the dashboard, the wheel and the mirror stay before the eye.
func _take_seat() -> void:
	var foot := Vector3(screen.global_position.x, 0, screen.global_position.z)
	var eye := foot + EYE
	var to := Vector3(0, sin(TILT), -cos(TILT))
	look(eye, eye + to * 30.0)
	zoom(FOV)
	_cab = Node3D.new()
	scene.add_child(_cab)
	_cab.global_transform = Transform3D(Basis(), eye).looking_at(eye + to, Vector3.UP)
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(FOV) * 0.5) * size.x / maxf(size.y, 1.0)
	var inside := MeshInstance3D.new()
	inside.mesh = CarModels.cockpit(car.color, half)
	_cab.add_child(inside)
	_nodder = MeshInstance3D.new()
	_nodder.mesh = CarModels.dash_duck()
	_nodder.position = Vector3(-half * 0.62, -0.262, -0.93)
	_cab.add_child(_nodder)
	_tub = MeshInstance3D.new()
	_tub.position = Vector3(half * 0.36, -0.29, -0.86)
	_cab.add_child(_tub)
	_glow = lamp(eye + to * 0.55 + Vector3(0, 0.12, 0), 0.5, 1.7)


## The horn is the applause.
func act() -> void:
	if not watching:
		return
	learned()
	honks += 1
	Sound.play(car.horn_sound() if is_instance_valid(car) else "horn", null, -4.0)
	_own = 1.0
	kick(0.04)
	for i in mini(1 + honks, 3):
		_answers.append([0.35 + 0.22 * i + rng.randf() * 0.15, rng.randf_range(0.8, 1.3), rng.randi() % 4])


func _popcorn() -> void:
	if popcorn > 0.05 or not GameState.spend(Food.ITEMS["popcorn"]["price"]):
		return
	Sound.play("coin")
	Food.apply(actor, "popcorn")
	popcorn = 1.0
	hud.say("Kino-Karla bringt Popcorn ans Fenster. Mmh!", 3.5)


func _process(delta: float) -> void:
	if screen == null:
		return
	if watching and active:
		film_t += delta
		_watch(delta)
	if active:
		_own = move_toward(_own, 0.0, delta * 2.2)
		for i in 4:
			_beams[i] = move_toward(_beams[i], 0.0, delta * 2.2)
		material.set_shader_parameter("own", _own)
		material.set_shader_parameter("beams", Vector4(_beams[0], _beams[1], _beams[2], _beams[3]))
	# The film goes round all evening for whoever is near; by day the poster hangs there.
	var cam := get_viewport().get_camera_3d()
	var show := is_show_time()
	if active or (cam and _in_view(cam)):
		# After the end the curtain is closed.
		var t := (film_t if watching else 0.0) if active else floorf(fmod(Time.get_ticks_msec() / 1000.0, CinemaFilm.length()) * PASSING) / PASSING
		film.show_at(t if show or active else -1.0)
		material.set_shader_parameter("t", t)
		material.set_shader_parameter("old", 1.0 if show or active else 0.0)


func _in_view(cam: Camera3D) -> bool:
	var p := screen.global_position
	if cam.global_position.distance_to(p) > SEEN_FROM:
		return false
	return [Vector3.ZERO, Vector3(-9, 4, 0), Vector3(9, 4, 0), Vector3(-9, -4, 0), Vector3(9, -4, 0)].any(func(o: Vector3) -> bool: return cam.is_position_in_frustum(p + o))


func _watch(delta: float) -> void:
	actor.needs.enjoy(delta * Clock.MINUTES_PER_SECOND, 45.0)
	if film_t >= CinemaFilm.length():
		_curtain()
		return
	_piano.play(film_t)
	var r := CinemaFilm.reel_at(film_t)
	for n: Array in NOISES:
		if n[0] == r[0] and r[1] >= n[1] and r[1] < n[1] + 0.5 and not _heard.has(n):
			_heard[n] = true
			Sound.note(n[2], 12.0 * log(n[4]) / log(2.0), n[3])
	# The picture lights the car, the duck on the dashboard nods to the piano.
	_light = _light.lerp(CinemaFilm.tint(r[0]), 1.0 - exp(-delta * 3.0))
	_glow.light_color = _light
	_glow.light_energy = 0.5 + 0.06 * sin(film_t * 47.0) * sin(film_t * 13.0)
	_nodder.rotation = Vector3(0.16 * sin(film_t * TAU * 2.0), 0.5, 0.07 * sin(film_t * TAU))
	if popcorn > 0.0:
		popcorn = maxf(0.02, popcorn - delta / 40.0)
	if ceili(popcorn * 6.0) != _tub_shown:
		_tub_shown = ceili(popcorn * 6.0)
		_tub.visible = popcorn > 0.0
		if _tub.visible:
			_tub.mesh = CarModels.popcorn(_tub_shown / 6.0)
			Sound.play("sand", null, -16.0, 1.7)
	for a in _answers.duplicate():
		a[0] -= delta
		if a[0] <= 0.0:
			_answers.erase(a)
			_honk_back(a[1], a[2])


func _honk_back(pitch: float, which: int) -> void:
	Sound.note("horn", 12.0 * log(pitch) / log(2.0), -13.0)
	_beams[which] = 1.0


## The end: everybody honks.
func _curtain() -> void:
	watching = false
	Sound.play("cheer", null, -10.0)
	for i in 6:
		later(0.1 + i * 0.23, func() -> void: _honk_back([1.0, 1.26, 0.84, 1.5, 0.94, 1.12][i], i % 4))
	end_after(1.9, {"won": true, "joy": 20.0, "text": "Was für ein Film! Die Bank ist zurück, und die Ente hat ihren Donut."})


func cleanup() -> void:
	watching = false
	material.set_shader_parameter("own", 0.0)
	material.set_shader_parameter("beams", Vector4.ZERO)
	_beams = [0.0, 0.0, 0.0, 0.0]
	_own = 0.0
	if is_instance_valid(car):
		car.visible = true
	actor.visible = true
