class_name AxeThrowGame
extends Minigame
## Axe throwing with Holzfäller Holger at the lumber camp, through the player's eyes: the target hangs on
## ropes and swings past the chalk line on the log wall. An axe always flies straight at that line, for a third of a
## second: it has to leave the hand a little before the target gets there. Five throws, the target swings
## faster each time; the axes stay in it. Rings: 10, 8, 6, 4, 2 points.

const THROWS := 5
const RINGS := [0.13, 0.26, 0.39, 0.52, 0.66]
const POINTS := [10, 8, 6, 4, 2]
const GOAL := 30
const FLIGHT := 0.36              # seconds the axe is in the air
const LINE := 6.2                 # metres from the target to the player's eye
const PERIODS := [3.3, 3.0, 2.7, 2.45, 2.2]   # seconds for a swing there and back
const WIDE := [0.62, 0.74, 0.84, 0.92, 1.0]   # … and how far (metres)

var center := Vector3.ZERO        # the middle of the hanging target (world); the chalk line is behind it
var stand := Vector3.ZERO         # the player's eye
var throws_left := THROWS
var score := 0
var state := "aim"                # aim, flying, stuck, done
var flying_axe: Node3D
var last_points := -1
var disc: Node3D                  # the target's pivot, up at the beam (ForestDecorator)
var hand: GameHand
var phase := 0.0
var swing := 0.0                  # where the target is, metres right of the line
var _off := Vector2.ZERO          # where the axe hit, from the target's middle
var _from := Transform3D()
var _fly := 0.0
var _stuck: Array[Node3D] = []
var _pips: Array[int] = []
var _right := Vector3.ZERO        # to the right, seen by the player
var _jolt := 0.0


func _init() -> void:
	title = "Axtwerfen mit Holger"
	host_id = "holger"
	cost = 100


func describe() -> String:
	return "Fünf Würfe auf die pendelnde Zielscheibe im Holzfällerlager. Schaffe %d Punkte! Einsatz 1 €." % GOAL


func goal_done() -> bool:
	return GameState.stat("axe_best") >= GOAL


func begin() -> void:
	disc = get_tree().get_first_node_in_group("axe_disc") as Node3D
	var out := disc.get_parent_node_3d().global_basis.z      # away from the wall, towards the player
	_right = Vector3.UP.cross(out)
	center = disc.global_position + Vector3(0, -ForestModels.AXE_ROPE, 0)
	stand = center + out * LINE + Vector3(0, 0.12, 0)
	actor.teleport(stand + out * 0.3)
	actor.face(center, true)
	actor.visible = false
	var h := host()
	if h:
		h.teleport(center + out * 1.9 + _right * 2.35)
		h.face(stand, true)
	throws_left = THROWS
	score = 0
	last_points = -1
	_stuck.clear()
	_pips.assign([0, 0, 0, 0, 0])
	phase = rng.randf() * TAU
	hand = GameHand.new(actor, PropModels.item("axe"), Transform3D(Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, 0.12), Vector3(0, -0.16, 0)))
	game.camera.add_child(hand)
	look(stand, center + Vector3(0, 0.1, 0))
	zoom(33.0)
	lamp(center + out * 2.6 + Vector3(0, 1.9, 0) - _right * 0.8, 2.6, 5.5)   # the firs keep the sun away
	host_say("Ruhig atmen, dann werfen!", 3.0)
	hint("Die Axt fliegt auf den Kreidestrich")
	main_button("Werfen")
	_next_throw()


func _next_throw() -> void:
	state = "aim"
	hand.take()
	_update_score()


func _update_score() -> void:
	set_score("%d Punkte" % score)
	set_pips(_pips)


func _throw_no() -> int:
	return mini(THROWS - throws_left, THROWS - 1)


## Where the target will be in `secs` seconds (metres right of the line).
func swing_in(secs: float) -> float:
	return sin(phase + TAU * secs / float(PERIODS[_throw_no()])) * float(WIDE[_throw_no()])


func act() -> void:
	if state == "aim" and hand._up > 0.9:
		throw()


func throw() -> void:
	if state != "aim" or not active:
		return
	state = "flying"
	_from = hand.throw_it()
	_fly = 0.0
	flying_axe = _axe()
	scene.add_child(flying_axe)
	flying_axe.global_transform = _from
	scene.add_child(GameFx.Trail.new(flying_axe, Color(1, 1, 1, 0.4), 0.16, 0.16))
	Sound.play("whoosh", null, -2.0, 0.9)


func _axe() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.item("axe")
	mi.position = Vector3(0, 0.4, 0)      # it turns about a point near its head
	n.add_child(mi)
	return n


func _process(delta: float) -> void:
	if not active:
		return
	phase += delta * TAU / float(PERIODS[_throw_no()])
	swing = lerpf(swing, swing_in(0.0), 1.0 - exp(-delta * 20.0))
	_jolt = move_toward(_jolt, 0.0, delta * 2.5)
	var a := asin(clampf(swing / ForestModels.AXE_ROPE, -0.95, 0.95))
	disc.rotation = Vector3(-_jolt * 0.16 * absf(sin(_jolt * 14.0)), 0, a)
	match state:
		"aim":
			hand.back = 0.35 + 0.1 * sin(phase)
		"flying":
			hand.back = 0.0
			_fly += delta / FLIGHT
			var k := clampf(_fly, 0.0, 1.0)
			var goal := center - disc.get_parent_node_3d().global_basis.z * -0.1
			flying_axe.global_transform = Transform3D(_turned(lerpf(-0.5, TAU, k)), _from.origin.lerp(goal, k) + Vector3(0, sin(k * PI) * 0.22, 0))
			if k >= 1.0:
				_land()
		"stuck":
			_fly += delta
			if _fly > 0.95:
				if throws_left <= 0:
					_finish()
				else:
					_next_throw()


## The axe turned by `a` on its way: at 0 the head is up, the edge towards the wall.
func _turned(a: float) -> Basis:
	var out := disc.get_parent_node_3d().global_basis.z
	var upright := Basis(-_right, Vector3.DOWN, -out)      # its head hangs at -Y, the edge at +Z
	return Basis(_right, -a) * upright


func points_for(off: Vector2) -> int:
	var d := off.length()
	for i in RINGS.size():
		if d <= RINGS[i]:
			return POINTS[i]
	return 0


func _land() -> void:
	# From the target's middle, in its own turned plane.
	var on := disc.global_transform.affine_inverse() * (center + Vector3(0, rng.randf_range(-0.04, 0.05), 0))
	_off = Vector2(on.x, on.y + ForestModels.AXE_ROPE)
	last_points = points_for(_off)
	score += last_points
	_pips[_throw_no()] = GameHud.Pips.PERFECT if last_points == 10 else (GameHud.Pips.HIT if last_points > 0 else GameHud.Pips.MISS)
	throws_left -= 1
	state = "stuck"
	_fly = 0.0
	var tilt := _turned(0.32)
	if last_points > 0:
		flying_axe.global_transform = Transform3D(tilt, center + disc.get_parent_node_3d().global_basis.z * 0.1)
		flying_axe.reparent(disc)
		_jolt = 1.0
		Sound.play("chop", center, 4.0)
		Sound.play("thunk", center, 0.0)
		GameFx.burst(world, "wood", center + disc.get_parent_node_3d().global_basis.z * 0.12, disc.get_parent_node_3d().global_basis.z, 1.0 + 0.06 * last_points)
		pop(str(last_points), center + Vector3(0, 0.3, 0), UiTheme.GOLD if last_points == 10 else UiTheme.CREAM, 64 if last_points == 10 else 50)
		kick(0.1)
		host_say(["Volltreffer!", "Nicht schlecht!", "Sauber!"][0 if last_points >= 10 else (1 if last_points <= 4 else 2)], 1.6)
		if last_points >= 6:
			learned()
		if last_points == 10:
			crowd(true, center, 14.0)
	else:
		# Past the target into the log wall, on the chalk line.
		flying_axe.global_transform = Transform3D(tilt, center - disc.get_parent_node_3d().global_basis.z * 0.24)
		Sound.play("chop", center, 0.0, 0.8)
		GameFx.burst(world, "wood", center - disc.get_parent_node_3d().global_basis.z * 0.2, disc.get_parent_node_3d().global_basis.z, 0.7)
		pop("Vorbei", center + Vector3(0, 0.45, 0), UiTheme.CREAM, 36)
		host_say("Zu früh!" if signf(swing_in(0.0)) != signf(swing_in(-0.1) - swing_in(0.0)) else "Zu spät!", 1.6)
		remind()
	_stuck.append(flying_axe)
	flying_axe = null
	_update_score()


func _finish() -> void:
	state = "done"
	GameState.set_stat_max("axe_best", score)
	var won := score >= GOAL
	end_after(0.3, {"won": won, "money": score * 10, "joy": 20.0 if won else 10.0,
		"text": "%d Punkte! %s" % [score, "Holger klopft dir auf die Schulter." if won else "Holger meint: „Übung macht den Meister.“"]})


func cleanup() -> void:
	for n in _stuck:
		if is_instance_valid(n):
			n.queue_free()
	_stuck.clear()
	if is_instance_valid(flying_axe):
		flying_axe.queue_free()
	flying_axe = null
	if is_instance_valid(hand):
		hand.queue_free()
	if is_instance_valid(disc):
		disc.rotation = Vector3.ZERO
	go_home()
