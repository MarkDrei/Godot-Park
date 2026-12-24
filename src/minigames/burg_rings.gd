class_name BurgRings
extends BurgHorseGame
## Ringstechen with squire Till (doc/burg.md): one ride on Wolke past five rings hanging at different
## heights beside the lane, seen from the side. Held, the lance rises, let go, it sinks: whoever brings its tip
## to the ring's height spears it, and the ring slides down the lance. A miss by a hand's breadth knocks the ring
## and sets it swinging. 0,50 € per ring; all five in one ride: Ringmeister.

const POSTS := 5
const SPEED := 5.6             # metres per second
const RING_R := 0.3
const HIT := 0.34              # metres above or below the ring's middle that still go through
const CLEAN := 0.11            # … right through the middle
const NUDGE := 0.62            # … that knock it
const RING_SIDE := 0.55        # the rings hang this far on the tilt's side of the lane
## The rings' heights above the lane; the first one is easy.
const HEIGHTS := [2.25, 2.62, 1.82, 2.5, 2.0]

var horse: Actor
var x := 0.0
var state := "ride"
var taken := 0
var tried := []                 # ring index -> true once speared or passed
var rings: Array[Node3D] = []   # each ring's pivot, up on the post's arm (it swings about it)
var on_lance: Array[Node3D] = []
var posts_x: Array[float] = []
var heights: Array[float] = []
var scenery: Node3D
var _tip := Vector3.ZERO        # the lance's tip this frame
var _tip_x := 0.0               # … and where it was the frame before
var _swing: Array[float] = []   # how hard each ring swings
var _t := 0.0
var _pips: Array[int] = []


func _init() -> void:
	title = "Ringstechen"
	host_id = "till"
	cost = 100


func describe() -> String:
	return "Reite an fünf Ringen vorbei und spieß sie mit der Lanze auf. 0,50 € pro Ring. Einsatz 1 €."


func goal_done() -> bool:
	return GameState.stat("rings_all") > 0


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Ringstechen reiten (%s)" % GameState.format_money(cost)


func ring_z() -> float:
	return LANE_S - RING_SIDE   # towards the tilt, on the rider's left


func begin() -> void:
	horse = take_horse("wolke")
	give_lance(actor, COLOURS["wolke"][0], COLOURS["wolke"][1])
	give_helmet(actor, COLOURS["wolke"][0])
	scenery = Node3D.new()
	add_child(scenery)
	posts_x.clear()
	heights.clear()
	rings.clear()
	on_lance.clear()
	tried.clear()
	_swing.clear()
	_pips.assign([0, 0, 0, 0, 0])
	for i in POSTS:
		posts_x.append(lerpf(X0 + 21.0, X1 - 7.0, float(i) / (POSTS - 1)))
		heights.append(HEIGHTS[i] + (rng.randf_range(-0.12, 0.12) if i > 0 else 0.0))
		tried.append(false)
		_swing.append(0.0)
		rings.append(_post(i))
	x = X0
	taken = 0
	pitch = 0.0
	pitch_v = 0.0
	_t = 0.0
	state = "ride"
	horse.play_anim("idle", 0.0)
	_tip = lane(X0, LANE_S)
	_tip_x = X0
	host_say("Heb die Lanze auf die Höhe der Ringe – und dann durch die Mitte!", 4.0)
	hint("Halten hebt die Lanze, loslassen senkt sie")
	main_button("Lanze heben")
	set_pips(_pips)
	_step(0.0)
	scenery.add_child(GameFx.Trail.new(_tip_node(), Color(1, 1, 1, 0.55), 0.05, 0.55))


var _tip_marker: Node3D


func _tip_node() -> Node3D:
	_tip_marker = Node3D.new()
	scenery.add_child(_tip_marker)
	_tip_marker.global_position = _tip
	return _tip_marker


## A post on the tilt whose arm carries the ring over the lane on two ribbons. Returns the ring's pivot.
func _post(i: int) -> Node3D:
	var at := lane(posts_x[i], ring_z())
	var arm := heights[i] + 0.95
	var mi := MeshInstance3D.new()
	var kit := MeshKit.new()
	kit.smooth = true
	kit.box(Vector3(0, arm * 0.5 + 0.05, -1.05), Vector3(0.13, arm + 0.1, 0.13), BurgModels.WOOD_DARK)
	kit.box(Vector3(0, arm, -0.42), Vector3(0.1, 0.1, 1.4), BurgModels.WOOD_DARK)
	kit.beam(Vector3(0, arm - 0.5, -1.0), Vector3(0, arm - 0.05, -0.55), Vector2(0.07, 0.07), BurgModels.WOOD)
	kit.sphere(Vector3(0, arm + 0.14, -1.05), Vector3(0.09, 0.09, 0.09), BurgModels.GOLD, 5, 8)
	kit.use("canvas")   # a little flag at the top (the vertex alpha lets its end flutter)
	var flag: Color = BurgModels.RED if i % 2 == 0 else BurgModels.BLUE
	var q := [Vector3(0, arm + 0.02, -1.05), Vector3(-0.7, arm + 0.02, -1.05), Vector3(-0.62, arm - 0.42, -1.05), Vector3(0, arm - 0.42, -1.05)]
	var c := [Color(flag, 1), Color(flag, 0.3), Color(flag, 0.3), Color(flag, 1)]
	kit.quad_c(q[0], q[1], q[2], q[3], c[0], c[1], c[2], c[3])
	kit.quad_c(q[3], q[2], q[1], q[0], c[3], c[2], c[1], c[0])
	mi.mesh = kit.commit()
	mi.position = at
	scenery.add_child(mi)
	var pivot := Node3D.new()
	pivot.position = at + Vector3(0, arm, 0)
	scenery.add_child(pivot)
	var ring := MeshInstance3D.new()
	var rk := MeshKit.new()
	rk.smooth = true
	rk.detail = 1.6
	rk.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3.ZERO))
	rk.torus(Vector3.ZERO, RING_R, 0.036, 20, 8, Color("f2c230"))
	rk.pop()
	ring.mesh = rk.commit()
	ring.name = "Ring"
	ring.position = Vector3(0, heights[i] - arm, 0)
	pivot.add_child(ring)
	var ribbon := MeshInstance3D.new()
	var bk := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		bk.beam(Vector3(0, 0, s * 0.03), Vector3(0, heights[i] - arm + RING_R, s * 0.1), Vector2(0.012, 0.03), Color("f1e6cc"))
	ribbon.mesh = bk.commit()
	ribbon.name = "Ribbon"
	pivot.add_child(ribbon)
	return pivot


## The next ring not yet decided, -1 when all are.
func next_ring() -> int:
	return tried.find(false)


func act() -> void:
	learned()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if state == "ride":
		x += SPEED * smoothstep(0.0, 1.6, _t) * delta
		steer_lance(delta)
	_step(delta)
	if state == "ride" and x >= X1 + 2.0:
		_finish()


## Places everything for this moment: horse, rider, lance, rings, camera.
func _step(delta: float) -> void:
	var speed := SPEED * smoothstep(0.0, 1.6, _t) if state == "ride" else 0.0
	var p := lane(minf(x, X1 + 3.0), LANE_S)
	ride(actor, horse, p, PI / 2, speed)
	gallop(horse, speed)
	var grip := lance_grip(actor)
	var ahead := Vector3(LANCE, 0, ring_z() - grip.z)
	_tip_x = _tip.x
	_tip = point_lance(actor, grip + ahead.normalized() * cos(pitch) + Vector3(0, sin(pitch), 0))
	if is_instance_valid(_tip_marker):
		_tip_marker.global_position = _tip
	var i := next_ring()
	if i >= 0 and _tip.x >= posts_x[i] and state == "ride":
		_pass(i)
	for k in POSTS:
		if is_instance_valid(rings[k]):
			_swing[k] = move_toward(_swing[k], 0.0, delta * 0.35)
			rings[k].rotation.z = sin(_t * 5.0 + k) * (_swing[k] + 0.02)
	var dir := (_tip - grip).normalized()
	for k in on_lance.size():
		var r := on_lance[k]
		var to: float = 0.45 + k * 0.13
		var at: float = maxf(to, r.get_meta("at") - delta * 7.0)
		r.set_meta("at", at)
		r.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP) * Basis(Vector3.UP, PI / 2), grip + dir * at + Vector3(0, -RING_R * 0.82, 0))
	# Seen from the side: the tip and the ring ahead are in the middle, at the same distance.
	var from := p + Vector3(3.6, 2.35, 8.6)
	glide(from, Vector3(from.x + 0.9, p.y + 2.02, ring_z()), delta, 9.0)
	zoom(41.0, delta, 4.0) if delta > 0.0 else zoom(50.0)


## The tip is level with ring i: through it, against it, or past it.
func _pass(i: int) -> void:
	tried[i] = true
	var ring: Node3D = rings[i].get_node("Ring")
	var at := ring.global_position
	var off := _tip.y - at.y
	if absf(off) <= HIT:
		taken += 1
		var clean := absf(off) <= CLEAN
		_pips[i] = GameHud.Pips.PERFECT if clean else GameHud.Pips.HIT
		ring.reparent(scenery)
		ring.set_meta("at", LANCE - 0.1)
		on_lance.append(ring)
		rings[i].get_node("Ribbon").queue_free()
		Sound.play("ring", at, 2.0, 1.0 + 0.06 * taken)
		GameFx.burst(world, "spark", at, Vector3(1, 0.6, 0), 1.0 if clean else 0.7)
		pop("Mitten durch!" if clean else "%d" % taken, at + Vector3(0, 0.5, 0), UiTheme.GOLD if clean else UiTheme.CREAM, 34 if clean else 44)
		host_say(["Aufgespießt!", "Sauber!", "Noch einer!"][taken % 3], 1.5)
		world.burg.excite(0.55 + 0.1 * taken, 1.2)
	else:
		_pips[i] = GameHud.Pips.MISS
		if absf(off) <= NUDGE:
			_swing[i] = 0.9
			Sound.play("ring", at, -8.0, 0.7)
			host_say("Zu hoch!" if off > 0.0 else "Zu tief!", 1.4)
		else:
			host_say("Verpasst!", 1.4)
		if tried.count(true) - taken >= 2:
			remind()
	set_pips(_pips)


func _finish() -> void:
	state = "done"
	var all := taken == POSTS
	if all:
		GameState.add_stat("rings_all")
	if taken >= 3:
		horse.velocity = Vector3.ZERO
		world.burg.excite(1.0, 2.5)
		Sound.play("cheer", actor.global_position)
	end_after(1.6, {"won": taken >= 3, "money": taken * 50, "joy": 10.0 + taken * 3.0,
		"text": "%d von %d Ringen! %s" % [taken, POSTS, "Till staunt: „Alle fünf! Du bist ein echter Ringmeister!“" if all
			else ("„Gar nicht schlecht!“, ruft Till." if taken >= 3 else "„Nächstes Mal triffst du mehr!“, meint Till.")]})


func cleanup() -> void:
	for r in on_lance:
		if is_instance_valid(r):
			r.queue_free()
	on_lance.clear()
	if scenery:
		scenery.queue_free()
		scenery = null
	drop_lances()
	dismount(actor, lane(X0 - 4.0, LANE_S + 4.0))
	release_horses()
