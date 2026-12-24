class_name CoastGulls
extends Minigame
## Möwenalarm at Uwe's fish stand (doc/moewenbucht.md): the player stands behind the counter with a tea towel, three
## fish rolls before them, and gulls come in over the path to get one. A tap on the gull (or its roll) flicks the towel
## there; near enough, the gull lets go and flees, further away the towel only waves in the air. 45 seconds, the
## gulls come faster; the rolls left at the end count.

const DURATION := 45.0
const SCARE := 0.42                    # how far along its way a gull has to be to be scared off
const GAP := 0.82                      # metres between the rolls
const FLICK := 0.3                     # seconds the towel needs
const PLACES := ["links", "in der Mitte", "rechts"]      # as the player sees them

var stand := Vector3.ZERO              # the stand's middle on the ground, its front towards +Z
var rolls: Array[Node3D] = []
var alive := [true, true, true]
var gulls: Array[Dictionary] = []      # {node, roll, t, dur, from, way, state: dive|away, loot}
var t := 0.0
var next_gull := 1.5
var shooed := 0
var done := false
var pace := 1.0                        # < 1 slows the gulls (tests)
var pick := GamePick.new()
var _flick := 1.0                      # 0..1 the towel on its way to …
var _side := 1                         # … this roll
var _towel: Node3D
var _cloth: Node3D
var _mark: MeshInstance3D
var _shadows: Array[MeshInstance3D] = []
var _host_home := Vector3.INF


func _init() -> void:
	title = "Möwenalarm"
	host_id = "uwe"
	cost = 0


func describe() -> String:
	return "Pass bei Fischbrötchen-Uwe auf die Brötchen auf: Verscheuch die Möwen mit dem Geschirrtuch, bevor sie sich eins holen."


func goal_done() -> bool:
	return GameState.stat("gulls_all_rolls") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Auf die Fischbrötchen aufpassen"


## Roll 0 is on the player's left: behind the counter that is +X.
func roll_pos(i: int) -> Vector3:
	return stand + Vector3((1 - i) * GAP, 1.2, 1.4)


func begin() -> void:
	var st := CoastLayout.place("fish_stand")
	stand = Vector3(st.x, world.map.height_at(st.x, st.y), st.y)
	alive = [true, true, true]
	done = false
	t = 0.0
	next_gull = 1.6
	shooed = 0
	_flick = 1.0
	rolls.clear()
	_shadows.clear()
	pick.at = -1
	pick.reach = 210.0
	actor.custom_motion = true
	actor.visible = false
	# Uwe goes to the side of his stand and watches.
	var h := host()
	_host_home = h.global_position if h else Vector3.INF
	if h:
		h.teleport(stand + Vector3(2.75, 0, 3.1))
		h.face(stand + Vector3(0, 0, 1.4), true)
	keep_clear(stand + Vector3(0, 0, 4.0), 4.5)
	# A clear counter with a cloth on it.
	for n in get_tree().get_nodes_in_group("fish_goods"):
		(n as Node3D).visible = false
	var kit := MeshKit.new()
	kit.use("nosnow")
	kit.box(Vector3(0, 1.172, 1.34), Vector3(3.36, 0.04, 0.62), Color("f1e6cc"))
	kit.box(Vector3(0, 1.194, 1.34), Vector3(3.36, 0.004, 0.62), Color("3f7cc2"))
	for k in 13:
		kit.box(Vector3(-1.62 + k * 0.27, 1.1965, 1.34), Vector3(0.12, 0.003, 0.62), Color("f6f4ee"))
	put(kit.commit(), Transform3D(Basis(), stand))
	for i in 3:
		put(_plate(), Transform3D(Basis(), roll_pos(i) - Vector3(0, 0.004, 0)))
		rolls.append(put(_roll(), Transform3D(Basis(Vector3.UP, 0.25 * (i - 1)), roll_pos(i) + Vector3(0, 0.012, 0))))
	_mark = GameFx.spot(scene, 0.3, Color("ffd76a"), 0.12)
	_mark.visible = false
	_make_towel()
	look(stand + Vector3(0, 1.72, 0.3), stand + Vector3(0, 1.52, 3.0))
	zoom(56.0)
	lamp(stand + Vector3(0, 2.3, 0.7), 0.9, 3.4)
	host_say("Pass auf meine Brötchen auf! Die Möwen sind frech!", 3.0)
	hint("Tippe die Möwe an, bevor sie das Brötchen hat" if Controls.touch_mode else "Klicke die Möwe an, bevor sie das Brötchen hat")
	_update_score()


func _update_score() -> void:
	set_score("%d verscheucht" % shooed)


func _process(delta: float) -> void:
	if not active:
		return
	if not done:
		t += delta
		show_time(maxf(DURATION - t, 0.0), DURATION)
		if t < DURATION:
			next_gull -= delta
			if next_gull <= 0.0:
				_spawn()
				next_gull = lerpf(3.0, 1.35, t / DURATION) / pace
	for g: Dictionary in gulls.duplicate():
		_move(g, delta)
	_wave_towel(delta)
	_mark.visible = pick.at >= 0
	if _mark.visible:
		_mark.global_position = roll_pos(pick.at) + Vector3(0, 0.006, 0)
	if not done and ((t >= DURATION and not gulls.any(func(g: Dictionary) -> bool: return g["state"] == "dive")) or alive.count(true) == 0):
		_finish()


## A gull sets out for a roll that is left (not one another gull is already after, if possible).
func _spawn() -> void:
	var free := []
	for i in 3:
		if alive[i] and not gulls.any(func(g: Dictionary) -> bool: return g["roll"] == i and g["state"] == "dive"):
			free.append(i)
	if free.is_empty():
		return
	var roll: int = free[rng.randi() % free.size()]
	var node := GameGull.new()
	scene.add_child(node)
	# From far over the path, at the height of the eyes: it is seen all the way.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var from := stand + Vector3(side * rng.randf_range(2.0, 7.0), rng.randf_range(2.2, 3.0), rng.randf_range(15.0, 18.0))
	var way := roll_pos(roll) + Vector3(-side * rng.randf_range(0.2, 1.3), rng.randf_range(0.45, 0.8), 5.0)
	node.position = from
	var shade := GameFx.shadow(scene, 0.34)
	var dur := lerpf(2.9, 1.85, t / DURATION) / pace
	gulls.append({"node": node, "roll": roll, "t": 0.0, "dur": dur, "from": from, "way": way, "state": "dive", "shade": shade})
	node.scream = 0.7
	Sound.play("gull", from, 2.0, rng.randf_range(0.9, 1.15))


## How far along its way (0..1), 1 at the roll.
func along(g: Dictionary) -> float:
	return clampf(g["t"] / g["dur"], 0.0, 1.0)


func _path(g: Dictionary, k: float) -> Vector3:
	var a: Vector3 = g["from"]
	var b: Vector3 = g["way"]
	var c := roll_pos(g["roll"]) + Vector3(0, 0.2, 0.42)
	return a.lerp(b, k).lerp(b.lerp(c, k), k)


func _move(g: Dictionary, delta: float) -> void:
	var node: GameGull = g["node"]
	g["t"] += delta
	if g["state"] == "dive":
		var k := along(g)
		var p := _path(g, k)
		var ahead := _path(g, minf(k + 0.04, 1.0))
		if ahead.distance_to(p) > 0.01:
			node.look_at_from_position(p, ahead, Vector3.UP)
		node.position = p
		node.rotate_object_local(Vector3.BACK, 0.35 * sin(k * 7.0 + node._t * 0.05) * (1.0 - k))
		node.flap = lerpf(0.25, 0.05, smoothstep(0.0, 0.4, k)) + smoothstep(0.72, 1.0, k) * 0.9      # brakes with its wings
		if k > 0.62 and node.scream <= 0.0 and k < 0.68:
			node.scream = 0.4
		if k >= 1.0:
			_steal(g)
	else:
		# Off and away: to the side and up, over the awning's edge.
		var v: Vector3 = g["v"]
		v += Vector3(0, 2.6, 0) * delta
		g["v"] = v
		node.position += v * delta
		node.look_at(node.position + v, Vector3.UP)
		node.flap = 1.0
		if g["t"] > 1.7:
			g["shade"].queue_free()
			node.queue_free()
			gulls.erase(g)
			return
	var q := node.position
	var over_counter := q.z < stand.z + 1.75
	var ground := stand.y + 1.2 if over_counter else world.map.height_at(q.x, q.z)
	(g["shade"] as Node3D).global_position = Vector3(q.x, ground + 0.02, q.z)


func game_input(event: InputEvent) -> void:
	if done:
		return
	# A gull counts where it is, a roll where it lies: whatever is nearest to the finger.
	var places := []
	for i in 3:
		places.append(roll_pos(i))
	if clicked(event):
		var p := (event as InputEventMouseButton).position
		var best := pick.nearest(p, places, game.camera)
		var best_d := INF if best < 0 else game.camera.unproject_position(places[best]).distance_to(p)
		for g: Dictionary in gulls:
			if g["state"] == "dive":
				var d := game.camera.unproject_position((g["node"] as Node3D).position).distance_to(p) * 0.6
				if d < best_d:
					best_d = d
					best = g["roll"]
		if best >= 0:
			shoo(best)
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode in [KEY_1, KEY_2, KEY_3]:
		shoo([KEY_1, KEY_2, KEY_3].find(k.keycode))
		return
	var chosen := pick.feed(event, places, game.camera)
	if chosen >= 0:
		shoo(chosen)


## The towel flicks at roll `i`: a gull that is near it gives up, any other does not mind.
func shoo(i: int) -> void:
	if not active or done or _flick < 0.55:
		return
	_flick = 0.0
	_side = i
	hud.pressed()
	Sound.play("whoosh", null, -6.0, 1.2)
	var g: Dictionary = {}
	for o: Dictionary in gulls:
		if o["roll"] == i and o["state"] == "dive" and along(o) >= SCARE and (g.is_empty() or along(o) > along(g)):
			g = o
	if g.is_empty():
		return
	shooed += 1
	learned()
	var node: GameGull = g["node"]
	var at := node.position
	Sound.play("pop", at, -6.0, 0.7)
	Sound.play("flap", at, 4.0)
	Sound.play("gull", at, 0.0, 1.35)
	GameFx.burst(scene, "feather", at, Vector3(0, 0.6, 1), 1.5)
	pop("Husch!", at + Vector3(0, 0.35, 0), UiTheme.GOLD, 44)
	node.scream = 0.8
	_away(g)
	_update_score()


func _away(g: Dictionary) -> void:
	g["state"] = "away"
	g["t"] = 0.0
	var side := signf((g["node"] as Node3D).position.x - stand.x)
	g["v"] = Vector3((side if side != 0.0 else 1.0) * rng.randf_range(2.0, 3.4), rng.randf_range(0.4, 1.0), rng.randf_range(3.6, 5.0))


func _steal(g: Dictionary) -> void:
	var i: int = g["roll"]
	var node: GameGull = g["node"]
	alive[i] = false
	var loot := rolls[i]
	loot.reparent(node.beak, false)
	loot.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.06, 0))
	_away(g)
	Sound.play("gull", roll_pos(i), 3.0, 0.8)
	Sound.play("flap", roll_pos(i), 2.0)
	GameFx.burst(scene, "crumbs", roll_pos(i) + Vector3(0, 0.1, 0), Vector3.UP, 1.4)
	kick(0.1)
	pop("Geklaut!", roll_pos(i) + Vector3(0, 0.5, 0), UiTheme.CREAM, 46)
	remind()
	host_say(["Ey! Mein Brötchen!", "Diese Diebe!", "Schon wieder eins weg!"][rng.randi() % 3], 1.6)
	var h := host()
	if h:
		h.play_anim("point", 1.2)


func _finish() -> void:
	if done:
		return
	done = true
	hint("")
	var left: int = alive.count(true)
	if left == 3:
		GameState.add_stat("gulls_all_rolls")
	if left >= 2:
		crowd(true, stand + Vector3(0, 0, 3))
		for i in 3:
			if alive[i]:
				GameFx.burst(scene, "star", roll_pos(i) + Vector3(0, 0.25, 0), Vector3.UP, 1.0)
	var money: int = [0, 0, 100, 300][left]
	end_after(1.6, {"won": left >= 2, "money": money, "joy": 8.0 + left * 4.0,
		"text": "%d von 3 Brötchen gerettet, %d Möwen verscheucht.\n\nUwe: „%s“" % [left, shooed,
			["Alle weg! Die Möwen feiern heute.", "Eins ist übrig. Immerhin.", "Zwei gerettet, gut aufgepasst!", "Alle drei! Du bist der beste Möwenschreck der Küste!"][left]]})


func cleanup() -> void:
	gulls.clear()
	rolls.clear()
	for n in get_tree().get_nodes_in_group("fish_goods"):
		(n as Node3D).visible = true
	if is_instance_valid(_towel):
		_towel.queue_free()
	_towel = null
	var h := host()
	if h and _host_home != Vector3.INF:
		h.teleport(_host_home)
	go_home()


# --- What lies on the counter ----------------------------------------------------------------------

static func _plate() -> Mesh:
	return NatureModels.cached("game_plate", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("lacquer")
		kit.smooth = true
		kit.lathe(PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.2, 0.018), Vector2(0.205, 0.024), Vector2(0.19, 0.022), Vector2(0.13, 0.01), Vector2(0.0, 0.01)]), 30, Color("fbfaf4"))
		kit.torus(Vector3(0, 0.021, 0), 0.186, 0.004, 30, 5, Color("3f7cc2"))
		return kit.commit())


## A roll as one wants it: a crusty bun, lettuce, a herring with its tail out, onion rings.
static func _roll() -> Mesh:
	return NatureModels.cached("game_fish_roll", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		var bun := Color("d9964a")
		kit.sphere(Vector3(0, 0.04, 0), Vector3(0.17, 0.045, 0.085), bun.lightened(0.12), 10, 22)
		for k in 14:
			var a := TAU * k / 14
			kit.sphere(Vector3(cos(a) * 0.145, 0.066 + 0.006 * (k % 2), sin(a) * 0.082), Vector3(0.036, 0.01, 0.03), Color("6cc04a") if k % 2 else Color("8ad65f"), 5, 9)
		kit.sphere(Vector3(0.01, 0.088, 0.012), Vector3(0.2, 0.022, 0.058), Color("b4c4d2"), 9, 20)
		kit.sphere(Vector3(0.01, 0.1, 0.022), Vector3(0.18, 0.014, 0.04), Color("e8eef4"), 8, 18)
		for s: float in [-1.0, 1.0]:
			kit.push(Transform3D(Basis(Vector3.UP, 0.45 * s), Vector3(0.2, 0.09, 0.012)))
			kit.sphere(Vector3(0.03, 0, 0), Vector3(0.045, 0.006, 0.018), Color("90a4b8"), 5, 9)
			kit.pop()
		for x: float in [-0.08, 0.0, 0.08]:
			kit.torus(Vector3(x, 0.108, 0.045), 0.03, 0.006, 16, 6, Color("f6e8f4"))
		kit.sphere(Vector3(0, 0.135, -0.008), Vector3(0.165, 0.058, 0.08), bun, 12, 24)
		for k in 9:      # poppy seeds
			var a := k * 2.4
			kit.sphere(Vector3(cos(a) * 0.09 * sqrt(k / 9.0), 0.19 - 0.012 * (k % 3), sin(a) * 0.05 * sqrt(k / 9.0) - 0.008), Vector3(0.006, 0.004, 0.006), Color("4a3a2a"), 4, 6)
		return kit.commit())


## The towel in the player's fist, before the camera.
func _make_towel() -> void:
	_towel = Node3D.new()
	game.camera.add_child(_towel)
	var rig := actor.rig as HumanRig
	var fist := MeshInstance3D.new()
	fist.mesh = GameHand.fist(rig._c("skin", HumanRig.SKIN_TONES[1]) if rig else HumanRig.SKIN_TONES[1],
		rig._c("top_color", Color.GRAY) if rig and rig.look.get("top", "") in ["jacket", "hoodie", "suit", "shirt", "striped"] else Color(0, 0, 0, 0))
	fist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_towel.add_child(fist)
	_cloth = Node3D.new()
	_towel.add_child(_cloth)
	var kit := MeshKit.new()
	kit.use("nosnow")
	var n := 14
	for i in n:
		for j in 6:
			var at := func(a: int, b: int) -> Vector3:
				var u := float(a) / n
				var v := b / 6.0 - 0.5
				return Vector3(v * lerpf(0.03, 0.26, smoothstep(0.0, 0.7, u)), 0.035 * sin(u * 7.0 + v * 2.0) * u, -0.03 - u * 0.52)
			var c := Color("f6f4ee") if (i / 2) % 3 else Color("3f7cc2")
			kit.quad(at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1), c)
			kit.quad(at.call(i, j + 1), at.call(i + 1, j + 1), at.call(i + 1, j), at.call(i, j), c.darkened(0.08))
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloth.add_child(mi)
	_wave_towel(0.0)


## It hangs down in the hand; flicked, it shoots out towards the roll and snaps back.
func _wave_towel(delta: float) -> void:
	_flick = minf(_flick + delta / FLICK, 1.0)
	if not is_instance_valid(_towel):
		return
	var out := sin(pow(_flick, 0.6) * PI) if _flick < 1.0 else 0.0
	var home := Vector3(0.8, -0.28, -0.85)
	var to: Vector3 = game.camera.global_transform.affine_inverse() * (roll_pos(_side) + Vector3(0, 0.55, 0.9))
	var hand := home.lerp(Vector3(to.x * 0.42 + 0.12, -0.24, -0.8), out)
	_towel.position = hand + Vector3(0, 0.006 * sin(t * 2.0), 0)
	var aim := (to - hand).normalized()
	_towel.basis = Basis.IDENTITY.slerp(Basis.looking_at(aim, Vector3.UP), out * 0.5)
	_cloth.basis = Basis(Vector3.RIGHT, -1.25).slerp(_towel.basis.inverse() * Basis.looking_at(aim, Vector3.UP), clampf(out * 1.4, 0.0, 1.0))
	_cloth.scale = Vector3(1, 1, lerpf(0.8, 1.7, out))
