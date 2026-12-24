class_name Burg
extends Node3D
## The Ritterburg at runtime (doc/burg.md): built when the player comes close
## (World.load_area). Keeps the posts of its people and the spots of its games, lights the
## torches at dusk, and on the hour from 11 to 18 Kunibert and Adelheid joust as a show (three
## runs on Donner and Wolke) unless a game uses the lists.

var world: World
var rng := RandomNumberGenerator.new()
var time := 0.0

## Where the people of the castle work (id -> [position, yaw]; HumanBrain "burg:<id>" spots),
## where its games start (id -> position).
var posts := {}
var spots := {}
## The audience in the two stands, there while the tournament ground is open.
var spectators: Array[Spectators] = []
## Things a minigame puts away while it plays with its own: "tug" the rope, "dice" the board.
var props := {}
## All torch flames in one mesh (BurgBuilder), lit at dusk.
var flames: MeshInstance3D


func setup(w: World) -> void:
	world = w
	name = "Burg"
	rng.seed = 7272


## The market's stands as shops (their vendors come with the castle's people) and the talk
## options for brewing and forging (BurgTrade).
const SHOPS := {"burg_witch": "herb_witch", "burg_alchemist": "alchemist", "burg_pig": "pig", "burg_honey": "honey",
	"burg_fish": "fish", "burg_tavern": "tavern"}


func setup_gameplay() -> void:
	for id: String in SHOPS:
		var stall: String = SHOPS[id]
		var vendor: Vector3 = posts[stall][0]
		var counter: Vector3 = spots.get(stall, vendor + Vector3(0, 0, -2.0))
		world.shop_spots[id] = {"pos": counter, "vendor": vendor}
		var shop := Shop.new()
		shop.setup(world, id, world.shop_spots[id])
		add_child(shop)
		world.shops[id] = shop


## The joust show: the hour it last ran (day * 24 + hour), its time, the riders and horses.
const SHOW_HOURS := [11, 18]
const SHOW_RUN := 5.0
var show_t := -1.0
var _show_hour := -1
var _show := []                 # [[knight, horse, lane z, from x], …]


## The stands cheer (0..1).
func excite(amount: float, secs := 1.6) -> void:
	for s in spectators:
		s.excite(amount, secs)


func _process(delta: float) -> void:
	time += delta
	if flames:
		flames.visible = Clock.daylight() < 0.5
	var here := Clock.hour() >= 9.5 and Clock.hour() < 19.5
	for s in spectators:
		s.visible = here
	if show_t >= 0.0:
		_show_step(delta)
	elif _show_due():
		start_show()


func _show_due() -> bool:
	var h := int(Clock.hour())
	if h < SHOW_HOURS[0] or h > SHOW_HOURS[1] or Clock.hour() - h > 0.05 or _show_hour == Clock.day * 24 + h:
		return false
	return world.map.burg_open and not Gameplay.any_active()


## Starts the joust show now (also used by tests): the knights mount, the horses come out.
func start_show() -> bool:
	_show_hour = Clock.day * 24 + int(Clock.hour())
	_show.clear()
	for e: Array in [["kunibert", "donner", BurgJoust.HIS, BurgHorseGame.X1], ["adelheid", "wolke", BurgJoust.MINE, BurgHorseGame.X0]]:
		var k := world.find_actor(e[0])
		var hrs := world.find_actor(e[1])
		if k == null or hrs == null or k.controlled or k.inside or k.dormant or (hrs.brain as AnimalBrain).state == "ridden":
			_show.clear()
			return false
		_show.append([k, hrs, e[2], e[3]])
	_riding = BurgHorseGame.new()   # the riding games' way with horses and lances
	_riding.world = world
	add_child(_riding)
	for e: Array in _show:
		var k: Actor = e[0]
		if k.brain:
			k.brain.suspend()
		_riding.take_horse((e[1] as Actor).actor_id)
		var cols: Array = BurgHorseGame.COLOURS[(e[1] as Actor).actor_id]
		_riding.give_lance(k, cols[0], cols[1])
	show_t = 0.0
	_met = -1
	Sound.play("horn_fanfare", Vector3(BurgLayout.LISTS.x, 1, BurgLayout.LISTS.y), -8.0)
	return true


var _riding: BurgHorseGame
var _met := -1                  # the last run whose lances have met


func _show_step(delta: float) -> void:
	show_t += delta
	var run := int(show_t / SHOW_RUN)
	if run >= 3 or _show.is_empty():
		end_show()
		return
	var k := fmod(show_t, SHOW_RUN) / SHOW_RUN
	var dir := 1.0 if run % 2 == 0 else -1.0
	var speed := (BurgHorseGame.X1 - BurgHorseGame.X0) / SHOW_RUN
	if k < 0.5 and _met != run - 1:
		_met = run - 1
	for e: Array in _show:
		var x0: float = e[3]
		var x1 := BurgHorseGame.X0 + BurgHorseGame.X1 - x0
		var x := lerpf(x0, x1, k) if dir > 0 else lerpf(x1, x0, k)
		var yaw := PI / 2 if signf(x1 - x0) * dir > 0 else -PI / 2
		_riding.ride(e[0], e[1], Vector3(x, world.map.walk_height(x, e[2]), e[2]), yaw, speed)
		_riding.gallop(e[1], speed)
		if k < 0.03:
			_riding.break_lance(e[0], false)
	for i in 2:
		var me: Actor = _show[i][0]
		var other: Actor = _show[1 - i][0]
		var ahead := Vector3(sin(me.yaw), 0, cos(me.yaw))
		_riding.point_lance(me, other.global_position + Vector3(0, 1.2, 0) if k < 0.485 else _riding.lance_grip(me) + ahead + Vector3(0, 0.3 + 1.2 * smoothstep(0.5, 0.6, k), 0))
	if k >= 0.485 and _met != run:
		_met = run
		var at := ((_show[0][0] as Actor).global_position + (_show[1][0] as Actor).global_position) * 0.5 + Vector3(0, 1.3, 0)
		var broken := rng.randi() % 3      # one lance splinters, or both
		for i in 2:
			if broken in [i, 2]:
				_riding.break_lance(_show[i][0], true)
				GameFx.burst(world, "splinters", at, Vector3(1.0 if i == 0 else -1.0, 0.9, 0), 1.2)
		Sound.play("crack", at, 2.0)
		Sound.play("cheer", at, -4.0)
		excite(1.0, 1.8)


## Rides in the show right now (then nobody can play against them).
func in_show(a: Actor) -> bool:
	return show_t >= 0.0 and _show.any(func(e: Array) -> bool: return e[0] == a)


func end_show() -> void:
	for e: Array in _show:
		var knight: Actor = e[0]
		if is_instance_valid(knight):
			var q := Vector2(knight.global_position.x, knight.global_position.z + (3.5 if e[2] > BurgLayout.LISTS.y else -3.5))
			_riding.dismount(knight, Vector3(q.x, world.map.walk_height(q.x, q.y), q.y))
			if knight.brain:
				knight.brain.resume()
	if is_instance_valid(_riding):
		_riding.drop_lances()
		_riding.release_horses()
		_riding.queue_free()
		_riding = null
	_show.clear()
	show_t = -1.0
