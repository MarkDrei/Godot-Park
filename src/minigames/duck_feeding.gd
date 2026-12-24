class_name DuckFeedingGame
extends Minigame
## Futterchaos with Oma Gertrud on the pier: ducks crowd before it, the hungry ones think of bread. Tap the water and
## a piece flies there; the duck that gets it is full. Greedy Gustav the goose swims for every piece, too, so
## throw it where a hungry duck is closer than he is. 45 seconds long.

const DURATION := 45.0
const WAIT := 0.4                 # seconds between two pieces
const HUNGRY := 3

var time_left := DURATION
var score := 0
var target := Vector3.ZERO        # where the next piece goes
var hungry: Array[Actor] = []
var pier_end := Vector3.ZERO
var hand: GameHand
var _marker: MeshInstance3D       # shown for the mouse and the keys
var _by_keys := false
var _cooldown := 0.0


func _init() -> void:
	title = "Futterchaos"
	host_id = "gertrud"
	tap_anywhere = false


func describe() -> String:
	return "Wirf hungrigen Enten Brot zu – aber Gans Gustav ist gierig! Oma Gertrud füttert oft am Bootssteg."


func goal_done() -> bool:
	return GameState.stat("duck_game_best") >= 8


func begin() -> void:
	var to: Vector2 = ParkLayout.PIER["to"]
	pier_end = Vector3(to.x, world.map.walk_height(to.x, to.y), to.y + 0.8)
	actor.teleport(pier_end)
	actor.face(pier_end + Vector3(0, 0, -5), true)
	actor.visible = false            # through the player's eyes
	var h := host()
	if h:
		h.teleport(pier_end + Vector3(-1.35, 0, -0.3))
		h.face(pier_end + Vector3(0.6, 0, -5), true)
	look(pier_end + Vector3(0.25, 2.15, 0.75), pier_end + Vector3(0, -0.75, -4.6))
	zoom(54.0)
	hand = GameHand.new(actor, PropModels.item("bread"), Transform3D(Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * 1.25), Vector3(-0.01, 0.075, -0.02)))
	game.camera.add_child(hand)
	hand.take()
	target = pier_end + Vector3(0, 0, -4)
	_marker = GameFx.spot(scene, 0.42, Color(1, 1, 1, 0.8), 0.14, 0.15)
	_marker.visible = false
	_by_keys = false
	# Bring the ducks close.
	for a in world.actors:
		if a.species in ["duck", "goose"] and not a.controlled:
			var p := Vector3(pier_end.x + rng.randf_range(-4.5, 4.5), 0, pier_end.z - rng.randf_range(2.4, 7.5))
			if world.map.is_water(Vector2(p.x, p.z)):
				a.teleport(p)
				a.inside = false
				a.visible = true
	world.food_eaten.connect(_on_eaten)
	hungry.clear()
	for i in HUNGRY:
		_mark_new()
	score = 0
	time_left = DURATION
	_cooldown = 0.0
	host_say("Die mit dem Brot im Kopf haben Hunger, Kind!", 3.5)
	hint("Tippe aufs Wasser: Dort landet das Brot" if Controls.touch_mode else "Klicke aufs Wasser: Dort landet das Brot")
	_update_score()


func _update_score() -> void:
	set_score("1 satte Ente" if score == 1 else "%d satte Enten" % score)


func _mark_new() -> void:
	var options: Array[Actor] = []
	for a in world.actors:
		if a.species == "duck" and not hungry.has(a) and not a.inside and a.distance_to(pier_end) < 14.0:
			options.append(a)
	if options.is_empty():
		return
	var d: Actor = options[rng.randi() % options.size()]
	hungry.append(d)
	hud.bubble(d, func() -> Vector3: return d.global_position + Vector3(0, d.rig.height + 0.12, 0) if is_instance_valid(d) else Vector3.INF, ["bread"])


func _unmark(d: Actor) -> void:
	hungry.erase(d)
	if is_instance_valid(hud):
		hud.unbubble(d)


func _on_eaten(eater: Actor, feeder: Actor) -> void:
	if not active or feeder != actor:
		return
	var at := eater.global_position + Vector3(0, eater.rig.height + 0.35, 0)
	if eater.species == "goose":
		score = maxi(0, score - 1)
		Sound.play("honk", eater.global_position, 2.0)
		pop("−1", at, Color("ff8a7a"), 48)
		eater.play_anim("flap", 0.9)
		if rng.randf() < 0.4:
			host_say("Gustav! Pfui, du Gierschlund!", 2.0)
	elif hungry.has(eater):
		score += 1
		learned()
		eater.emote("heart")
		eater.play_anim("flap", 0.8)
		_unmark(eater)
		later(0.6, _mark_new)
		Sound.play("pickup", null, -6.0)
		pop("+1", at, UiTheme.GOLD, 52)
		GameFx.burst(world, "water", eater.global_position + Vector3(0, 0.1, 0), Vector3.UP, 0.6)
	else:
		eater.emote("happy")
	_update_score()


## A piece of bread flies to the target.
func _throw() -> void:
	if _cooldown > 0.0 or not active:
		return
	_cooldown = WAIT
	hud.pressed()
	var from := hand.throw_it().origin
	var p := Projectile.throw_item(world, "bread", from, target + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)), 0.55, 0.9, 0.1)
	p.scale = Vector3.ONE * 0.5
	Sound.play("whoosh", null, -14.0, 1.4)
	p.landed_at.connect(func(at: Vector3) -> void:
		world.add_food(at, "bread", actor)
		Sound.play("plop", at, -4.0, 1.3)
		GameFx.ripple(world, Vector3(at.x, ParkLayout.WATER_Y + 0.03, at.z), 0.7, Color(1, 1, 1, 0.55), 0.7))


func _process(delta: float) -> void:
	if not active:
		return
	time_left -= delta
	show_time(time_left, DURATION)
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			hand.take()
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if move != Vector2.ZERO:
		_by_keys = true
		target += Vector3(move.x, 0, move.y) * delta * 5.0
	target.x = clampf(target.x, pier_end.x - 9, pier_end.x + 9)
	target.z = clampf(target.z, pier_end.z - 12, pier_end.z - 1.3)
	target.y = ParkLayout.WATER_Y + 0.03
	_marker.visible = _by_keys or not Controls.touch_mode
	_marker.global_position = target + Vector3(0, 0.02, 0)
	hand.lean = Vector2(clampf((target.x - pier_end.x) / 5.0, -1, 1), 0)
	# Hungry ducks that wandered off get replaced.
	for d in hungry.duplicate():
		if d.distance_to(pier_end) > 16.0 or d.inside:
			_unmark(d)
			_mark_new()
	if time_left <= 0.0:
		_finish()


func _finish() -> void:
	GameState.set_stat_max("duck_game_best", score)
	host_say("Fein gemacht!" if score >= 8 else "Die Enten danken dir!", 3.0)
	end({"won": score >= 8, "money": score * 20, "joy": 20.0 + score,
		"text": "Du hast %d hungrige Enten satt gemacht!" % score})


func game_input(event: InputEvent) -> void:
	if primary_pressed(event):
		_throw()
	elif event is InputEventMouseMotion and not Controls.touch_mode:
		_aim_at((event as InputEventMouseMotion).position)
	elif clicked(event):
		_aim_at((event as InputEventMouseButton).position)
		_throw()


func _aim_at(screen: Vector2) -> void:
	var o := game.camera.project_ray_origin(screen)
	var d := game.camera.project_ray_normal(screen)
	if absf(d.y) < 0.01:
		return
	var k := (ParkLayout.WATER_Y - o.y) / d.y
	if k > 0.0:
		var p := o + d * k
		target = Vector3(p.x, target.y, p.z)


func cleanup() -> void:
	if world.food_eaten.is_connected(_on_eaten):
		world.food_eaten.disconnect(_on_eaten)
	hungry.clear()
	if is_instance_valid(hand):
		hand.queue_free()
	go_home()
