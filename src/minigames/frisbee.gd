class_name FrisbeeGame
extends Minigame
## Frisbee with Labrador Balu on the great meadow: five throws. Balu waits ahead, now left, now right; held, a ring
## runs out over the grass, let go and the disc flies there. Balu is off like the wind: what he gets to in time
## he plucks out of the air, and the metres count. Too far, or away from him, and it lands in the grass.
## Playing as Balu instead, Lukas throws and you have to run where the ring lies.

const THROWS := 5
const NEAR := 5.0
const FAR := 24.0
const PACE := 2.3                # seconds until the ring is out there
const RUN := 6.1                 # Balu's sprint (metres per second)
const REACH := 1.3               # metres from the landing that he can still jump

var dog: Actor
var thrower: Actor
var as_dog := false
var throws := 0
var catches := 0
var metres := 0
var aim := GameAim.new()         # x: degrees beside the middle of the meadow
var held := 0.0
var state := "aim"               # aim, flying, result, ai_wait
var disc: Node3D
var land := Vector3.ZERO
var flight := 0.0
var flight_t := 0.0
var meadow: Vector2
var last_metres := 0             # of the last throw, 0 if it was missed
var _from := Vector3.ZERO
var _wait := 0.0
var _ring: MeshInstance3D
var _shadow: MeshInstance3D
var _dots: Array[MeshInstance3D] = []
var _spot := Vector3.ZERO        # where Balu waits
var _pips: Array[int] = []
var _will_catch := false
var _seen := Vector3.ZERO        # what the camera follows after a throw


func _init() -> void:
	title = "Frisbee mit Balu"
	host_id = "lukas"


func describe() -> String:
	return "Wirf die Frisbee für Labrador Balu – fängt er sie? Lukas ist nachmittags auf der Großen Wiese."


func goal_done() -> bool:
	return GameState.stat("frisbee_catches") >= 3


## Talking to Lukas while he isn't throwing for Balu: he points to the meadow.
func talk_option(player: Actor, npc: Actor) -> String:
	if player.actor_id != "balu" and npc.brain is HumanBrain:
		var hb := npc.brain as HumanBrain
		if hb.current == null or hb.current.kind != "fetch":
			return "Frisbee spielen (Lukas wirft gleich wieder auf der Großen Wiese)"
	return super(player, npc)


func can_start(a: Actor) -> bool:
	return not active and (a.is_human() or a.actor_id == "balu")


func begin() -> void:
	meadow = ParkLayout.place("great_meadow")
	as_dog = actor.actor_id == "balu"
	dog = world.find_actor("balu")
	thrower = host() if as_dog else actor
	if dog == null or thrower == null:
		end({"won": false, "text": "Balu ist gerade nicht da."})
		return
	var start := Vector3(meadow.x - 12, 0, meadow.y)
	for a: Actor in [dog, thrower]:
		a.inside = false
		a.visible = true
	thrower.teleport(start)
	thrower.face(Vector3(meadow.x + 10, 0, meadow.y), true)
	for d in thrower.leash_dogs.duplicate():
		thrower.detach_leash(d)
	var lukas := world.find_actor("lukas")
	if lukas and lukas.leash_dogs.has(dog):
		lukas.detach_leash(dog)
	dog.teleport(start + Vector3(4.0, 0, 1.0))
	if dog.brain:
		dog.brain.suspend()
	throws = 0
	catches = 0
	metres = 0
	last_metres = 0
	disc = null
	_pips.assign([0, 0, 0, 0, 0])
	_ring = GameFx.spot(scene, 0.95, Color("fff4c8"), 0.12, 0.2)
	_ring.visible = false
	_shadow = GameFx.shadow(scene, 0.3)
	_shadow.visible = false
	_dots.clear()
	if as_dog:
		game.player.input_enabled = true
		UI.clear_modal("minigame")
		host_say("Lauf, Balu!", 3.0)
		_wait = 1.5
		state = "ai_wait"
	else:
		if lukas:      # he watches from the side
			lukas.teleport(start + Vector3(2.4, 0, -4.4))
			lukas.face(start + Vector3(12, 0, 0), true)
		thrower.set_item("frisbee")
		dog.custom_motion = true
		keep_clear(Vector3(meadow.x, 0, meadow.y), 17.0, [dog] as Array[Actor])
		for i in 10:
			_dots.append(GameFx.spot(scene, 0.09, Color(1, 0.98, 0.88, 0.85), 0.5, 1.0))
		aim.limits = Rect2(-38, 0, 76, 0)
		aim.per_px = 0.06
		aim.mouse_px = 0.05
		aim.key_speed = 26.0
		aim.at = Vector2.ZERO
		hint("Halten, bis der Ring stimmt · %s dreht" % ("Ziehen" if Controls.touch_mode else "Maus"))
		main_button("Werfen")
		_next()
	_update()


func _next() -> void:
	state = "aim"
	held = 0.0
	_main.disabled = false
	thrower.set_item("frisbee")
	dog.set_item("")
	var side := 1.0 if throws % 2 == 0 else -1.0
	var a := deg_to_rad(rng.randf_range(12.0, 30.0) * side)
	_spot = thrower.global_position + Vector3(cos(a), 0, sin(a)) * rng.randf_range(5.0, 7.5)
	_view_from = Vector3.INF


func _update() -> void:
	set_pips(_pips)
	set_score("%d m" % metres if not as_dog else "")


func _dir() -> Vector3:
	return Vector3(cos(deg_to_rad(aim.at.x)), 0, sin(deg_to_rad(aim.at.x)))


## Where the disc would land.
func ring_at() -> Vector3:
	var p := thrower.global_position + _dir() * lerpf(NEAR, FAR, there_and_back(held, PACE))
	return Vector3(p.x, world.map.height_at(p.x, p.z), p.z)


static func flight_for(dist: float) -> float:
	return 0.8 + dist * 0.062


## Balu gets there before the disc does.
func catchable(p: Vector3) -> bool:
	var d := Vector2(p.x - dog.global_position.x, p.z - dog.global_position.z).length() - REACH
	return d <= RUN * (flight_for(thrower.global_position.distance_to(p)) - 0.12)


func act() -> void:
	if state == "aim":
		held = 0.0


func let_go() -> void:
	if state != "aim":
		return
	if held < 0.16:
		remind()
		return
	learned()
	_throw(ring_at())


func game_input(event: InputEvent) -> void:
	if state == "aim" and not as_dog:
		aim.feed(event, hud.size)


func _throw(to: Vector3) -> void:
	if state not in ["aim", "ai_wait"]:
		return
	land = to
	flight = flight_for(thrower.global_position.distance_to(to)) * (1.45 if as_dog else 1.0)
	flight_t = 0.0
	_will_catch = catchable(land) if not as_dog else false
	thrower.play_anim("throw", 0.8)
	thrower.set_item("")
	if _main:
		_main.disabled = true
	_from = thrower.global_position + Vector3(0, 1.35, 0) + _dir() * 0.6
	disc = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.item("frisbee")
	disc.add_child(mi)
	scene.add_child(disc)
	disc.global_position = _from
	scene.add_child(GameFx.Trail.new(disc, Color(1, 1, 1, 0.55), 0.2, 0.35))
	state = "flying"
	throws += 1
	Sound.play("whoosh", thrower.global_position, 0.0, 0.9)
	if not as_dog:
		Sound.play("bark", dog.global_position, -4.0)
	_update()


func _process(delta: float) -> void:
	if not active:
		return
	match state:
		"aim":
			aim.tick(delta)
			if holding:
				held += delta
			thrower.yaw = atan2(_dir().x, _dir().z)
			thrower.rotation.y = thrower.yaw
			_dog_to(_spot, 4.6, delta, thrower.global_position)
			var at := thrower.global_position
			var d := _dir()
			var right := d.cross(Vector3.UP)
			glide(at - d * 3.3 + Vector3(0, 2.75, 0) + right * 1.25, at + d * 8.0 + Vector3(0, 0.1, 0) + right * 0.5, delta, 7.0)
			zoom(48.0, delta)
		"ai_wait":
			_wait -= delta
			if _wait <= 0.0:
				aim.at.x = rng.randf_range(-30.0, 30.0)
				thrower.yaw = atan2(_dir().x, _dir().z)
				thrower.rotation.y = thrower.yaw
				var p := thrower.global_position + _dir() * rng.randf_range(11.0, 20.0)
				_throw(Vector3(p.x, world.map.height_at(p.x, p.z), p.z))
		"flying":
			_flying(delta)
		"result":
			_wait -= delta
			if as_dog:
				pass
			elif last_metres > 0:      # proudly back with it
				_dog_to(thrower.global_position + _dir() * 1.6, 4.2, delta, thrower.global_position)
			if not as_dog and _wait < 1.25 and _wait > -1.0:
				_seen = _seen.lerp(dog.global_position, 1.0 - exp(-delta * 4.0))
				glide(_seen - _dir() * 4.6 + Vector3(0, 1.8, 0), _seen + Vector3(0, 0.45, 0), delta, 6.0)
			if _wait <= 0.0:
				if is_instance_valid(disc):
					disc.queue_free()
				if throws >= THROWS:
					_finish()
				elif as_dog:
					state = "ai_wait"
					_wait = 1.2
					dog.set_item("")
				else:
					_next()
	_marks()


## The ring, the dots to it and the disc's shadow.
func _marks() -> void:
	var aiming: bool = state == "aim" and not as_dog
	_ring.visible = aiming and holding or as_dog and state == "flying"
	var p := ring_at() if aiming else land
	if _ring.visible:
		_ring.global_position = Vector3(p.x, world.map.height_at(p.x, p.z) + 0.3, p.z)      # over the grass
	for i in _dots.size():
		_dots[i].visible = aiming
		if aiming:
			var q := thrower.global_position + _dir() * (1.6 + i * 0.75)
			_dots[i].global_position = Vector3(q.x, world.map.height_at(q.x, q.z) + 0.22, q.z)
	_shadow.visible = state == "flying" and is_instance_valid(disc)
	if _shadow.visible:
		var g := disc.global_position
		_shadow.global_position = Vector3(g.x, world.map.height_at(g.x, g.z) + 0.05, g.z)


func _flying(delta: float) -> void:
	flight_t += delta
	var k := clampf(flight_t / flight, 0.0, 1.0)
	var dist := _from.distance_to(land)
	var goal := land + Vector3(0, 0.95 if _will_catch or as_dog else 0.06, 0)
	# It floats: up quickly, then it hangs and sinks.
	disc.global_position = _from.lerp(goal, k) + Vector3(0, sin(pow(k, 0.8) * PI) * (0.9 + dist * 0.09), 0)
	disc.rotation = Vector3(0.12, flight_t * 14.0, 0.0)
	if not as_dog:
		var left := flight - flight_t
		if flight_t > 0.12:
			_dog_to(land - _dir() * 0.25, RUN, delta, thrower.global_position)
		if _will_catch and left < 0.28:     # the leap
			var u := 1.0 - left / 0.28
			dog.global_position.y = world.map.height_at(dog.global_position.x, dog.global_position.z) + 0.55 * sin(u * PI * 0.5)
			dog.rotation = Vector3(-0.55 * u, dog.yaw, 0)
		_seen = disc.global_position.lerp(dog.global_position, 0.5)
		var back := _dir()
		glide(disc.global_position - back * 5.2 + Vector3(0, 1.1, 0), _seen, delta, 3.2)
		zoom(46.0, delta)
	if k >= 1.0:
		_landed()


## Balu runs to p (straight over the meadow) and looks at `at` when he is there.
func _dog_to(p: Vector3, speed: float, delta: float, at: Vector3) -> void:
	var v := Vector3(p.x - dog.global_position.x, 0, p.z - dog.global_position.z)
	var d := v.length()
	var step := minf(speed * delta, d)
	if d > 0.05:
		dog.yaw = lerp_angle(dog.yaw, atan2(v.x, v.z), 1.0 - exp(-delta * 14.0))
		dog.global_position += v / d * step
		dog.velocity = v / d * (step / maxf(delta, 0.0001))
		dog.anim = "run" if speed > 3.0 else "walk"
	else:
		dog.velocity = Vector3.ZERO
		dog.yaw = lerp_angle(dog.yaw, atan2(at.x - dog.global_position.x, at.z - dog.global_position.z), 1.0 - exp(-delta * 8.0))
		dog.anim = "sit" if state == "aim" and not holding else "idle"
	dog.global_position.y = world.map.height_at(dog.global_position.x, dog.global_position.z)
	dog.rotation = Vector3(0, dog.yaw, 0)


func _landed() -> void:
	var off := Vector2(dog.global_position.x - land.x, dog.global_position.z - land.z).length()
	var caught := off < REACH + 0.1 if as_dog else _will_catch
	var far := int(round(Vector2(land.x - thrower.global_position.x, land.z - thrower.global_position.z).length()))
	last_metres = far if caught else 0
	_pips[throws - 1] = GameHud.Pips.HIT if caught else GameHud.Pips.MISS
	state = "result"
	_wait = 1.9
	if caught:
		catches += 1
		metres += far
		dog.set_item("frisbee")
		disc.visible = false
		dog.emote("heart")
		Sound.play("clack", land, 0.0, 0.9)
		Sound.play("bark", dog.global_position)
		pop("%d m" % far, dog.global_position + Vector3(0, 1.5, 0), UiTheme.GOLD if far >= 15 else UiTheme.CREAM, 60)
		crowd(true, thrower.global_position, 10.0)
	else:
		dog.velocity = Vector3.ZERO
		disc.global_position = land + Vector3(0, 0.05, 0)
		disc.rotation.x = 0.0
		Sound.play("dig", land, 0.0, 1.4)
		GameFx.burst(world, "leaf", land + Vector3(0, 0.1, 0), Vector3.UP, 0.8, Color("6aa83a"))
		pop("%.1f m zu weit" % maxf(0.1, off - REACH) if off < 6.0 else "Zu weit weg", land + Vector3(0, 0.7, 0), UiTheme.CREAM, 40)
		Sound.play("aww", thrower.global_position, -10.0)
		remind()
	GameState.set_stat_max("frisbee_catches", catches)
	_update()


func _finish() -> void:
	dog.set_item("")
	var best := GameState.stat("frisbee_metres")
	GameState.set_stat_max("frisbee_metres", metres)
	var text := "Balu hat %d von 5 Würfen gefangen, zusammen %d Meter!%s" % [catches, metres, " Dein weitestes Spiel!" if metres > best and best > 0 else ""]
	if as_dog:
		text = "Du hast als Balu %d von 5 Frisbees gefangen!" % catches
	end({"won": catches >= 3, "money": catches * 50, "joy": 20.0 + catches * 4.0, "text": text})


func cleanup() -> void:
	_dots.clear()
	if dog:
		dog.set_item("")
		dog.custom_motion = false
		dog.anim = "idle"
		dog.rotation = Vector3(0, dog.yaw, 0)
		if dog.brain and not dog.controlled:
			dog.brain.resume()
	if thrower:
		thrower.set_item("")
	if not as_dog:
		go_home()
