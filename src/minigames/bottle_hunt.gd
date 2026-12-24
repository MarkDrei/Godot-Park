class_name BottleHuntGame
extends Minigame
## Pfandjagd: collect as many deposit bottles as possible in 150 seconds and bring them to the bottle machine at the
## kiosk. Most stand by the benches, where people had a drink; the sun flashes on every one now and then. With
## bottles in the bag a ring lies before the machine. For every bottle in the machine somebody leaves another one
## somewhere.

const DURATION := 150.0
const COUNT := 14
const BY_BENCHES := 9
const FAR := 48.0                # metres from the machine

var time_left := DURATION
var spawned: Array[Node3D] = []
var start_returned := 0
var _next_glint := {}            # bottle -> seconds until it flashes
var _ring: MeshInstance3D
var _returned := 0
var _benches: Array[Vector3] = []


func _init() -> void:
	title = "Pfandjagd"
	host_id = "kemal"
	free_roam = true


func describe() -> String:
	return "Sammle in 2½ Minuten so viele Pfandflaschen wie möglich und bring sie zum Automaten am Kiosk. Frag Kiosk-Kemal."


func goal_done() -> bool:
	return GameState.stat("bottles") >= 10


func begin() -> void:
	time_left = DURATION
	start_returned = GameState.stat("bottles")
	spawned.clear()
	_next_glint.clear()
	_returned = 0
	_benches.clear()
	for s in world.seats:
		if s.kind in ["bench", "table"] and _far(s.position) < FAR:
			_benches.append(s.approach_point())
	for i in COUNT:
		_put(i < BY_BENCHES)
	_ring = GameFx.spot(world, 0.9, Color("ffe9a0"), 0.1, 0.18)
	_ring.global_position = Vector3(world.bottle_machine.x, world.map.walk_height(world.bottle_machine.x, world.bottle_machine.z) + 0.05, world.bottle_machine.z)
	_ring.visible = false
	world.bottle_collected.connect(_picked_up)
	var h := host()
	if h:
		h.say("Los geht's! Die Uhr läuft!", 3.0)
	set_info("Bring Flaschen zum Automaten am Kiosk")
	later(9.0, func() -> void: set_info(""))


func _far(p: Vector3) -> float:
	return Vector2(p.x - world.bottle_machine.x, p.z - world.bottle_machine.z).length()


## Somebody leaves a bottle: by a bench where none stands yet, or anywhere.
func _put(by_bench: bool) -> void:
	var p := world.nav.random_point_near(Vector2(world.bottle_machine.x, world.bottle_machine.z), FAR, rng)
	var benches := _benches.filter(func(b: Vector3) -> bool:
		return spawned.all(func(v: Variant) -> bool: return not is_instance_valid(v) or (v as Node3D).global_position.distance_to(b) > 5.0))
	if by_bench and not benches.is_empty():
		var at: Vector3 = benches[rng.randi() % benches.size()]
		p = Vector2(at.x, at.z) + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(0.6, 1.4)
	var b := world.spawn_bottle(Vector3(p.x, 0, p.y))
	if b:
		b.stand()
		spawned.append(b)
		_next_glint[b] = rng.randf() * 1.6


func _process(delta: float) -> void:
	if not active:
		return
	time_left -= delta
	var carried: int = actor.inventory.get("empty_bottle", 0)
	var returned := GameState.stat("bottles") - start_returned
	set_score("%d dabei · %d abgegeben" % [carried, returned])
	show_time(time_left, DURATION)
	_ring.visible = carried > 0
	if returned > _returned:
		pop("+%s" % GameState.format_money((returned - _returned) * 25), world.bottle_machine + Vector3(0, 1.9, 0), UiTheme.GOLD, 52)
		GameFx.burst(world, "star", world.bottle_machine + Vector3(0, 1.2, 0), Vector3.UP, 1.5)
		for i in returned - _returned:
			_put(rng.randf() < 0.65)
		_returned = returned
	_glint(delta)
	if time_left <= 0.0:
		_finish()


func _picked_up() -> void:
	pop("+1", actor.global_position + Vector3(0, 1.9, 0))


## The sun flashes on every bottle now and then, so one sees them from afar.
func _glint(delta: float) -> void:
	for v: Variant in spawned:
		if not is_instance_valid(v):
			continue
		var b := v as Bottle
		_next_glint[b] -= delta
		if _next_glint[b] <= 0.0:
			_next_glint[b] = rng.randf_range(1.2, 2.0)
			if actor.global_position.distance_to(b.global_position) < 60.0:
				GameFx.glint(world, b.global_position + Vector3(0, 0.36, 0))


func _finish() -> void:
	var returned := GameState.stat("bottles") - start_returned
	var bonus := 100 if returned >= 10 else 0
	end({"won": returned >= 6, "money": bonus, "joy": 15.0 + returned,
		"text": "Zeit um! Du hast %d Flasche%s abgegeben.%s" % [returned, "" if returned == 1 else "n",
			"\nKemal legt einen Euro Bonus drauf!" if bonus > 0 else ""]})


func quit() -> void:
	_finish()


func cleanup() -> void:
	if world.bottle_collected.is_connected(_picked_up):
		world.bottle_collected.disconnect(_picked_up)
	if is_instance_valid(_ring):
		_ring.queue_free()
	_next_glint.clear()
	for b in spawned:
		if is_instance_valid(b):
			world.remove_bottle(b)
	spawned.clear()
