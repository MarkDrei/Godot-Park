class_name RingToss
extends BoothGame
## Ringwurf with Ring-Rita: fifteen bottles in three rows, five rings. Held, the ring's outline wanders from the front
## row to the back and home again; dragging moves it left and right; let go and the ring sails there. Round a
## neck it slides down and spins to rest: three tickets, five for one in the back row; beside it, it clinks off.

const RINGS := 5
const NECK := 0.1                 # how close to a neck counts
const TABLE_Y := 1.12             # the bottles stand on a table above the counter
const NECK_Y := 1.56              # where a ring lands round a neck
const RING_R := 0.12
const PACE := 1.75                # seconds from the front to the back
const NEAR := 0.12                # the ring's way (z in the booth)
const FAR := -1.32
const GLASS := [Color("4cc47a"), Color("d09040"), Color("62bde6")]

var bottles: Array[Vector3] = []  # neck positions (world)
var rings := RINGS
var ringed := 0
var aim := GameAim.new()          # x: metres right of the middle
var hand: GameHand
var throwing := false
var _ringed: Array[bool] = []
var _nodes: Array[Node3D] = []
var _held := 0.0
var _outline: MeshInstance3D
var _ring: Node3D
var _fly := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _pips: Array[int] = []
var _wobble: Array = []           # [bottle, how hard]


func _init() -> void:
	title = "Ringwurf"
	host_id = "rita"
	booth = "rings"
	cost = 100


func describe() -> String:
	return "Wirf Ringe über die Flaschenhälse: drei Tickets pro Treffer, fünf in der letzten Reihe. Fünf Ringe, 1 € bei Ring-Rita im Westpark."


func camera() -> Array:
	return [lp(0, 2.42, 2.35), lp(0, 1.5, -0.55), 44.0]


func booth_begin() -> void:
	bottles.clear()
	_ringed.clear()
	_nodes.clear()
	_wobble.clear()
	# A table full of bottles: fifteen in three rows, the back rows a step higher.
	add_prop(FairModels.ring_table(), lp(0, 0, 0))
	for k in 15:
		var row := k / 5
		var base := lp(-1.4 + (k % 5) * 0.7 + (0.12 if row == 1 else 0.0), TABLE_Y + row * 0.1, -0.2 - row * 0.45)
		_nodes.append(add_prop(FairModels.bottle(GLASS[(k + row) % GLASS.size()]), base))
		bottles.append(base + Vector3.UP * (NECK_Y - TABLE_Y))
		_ringed.append(false)
	_outline = GameFx.spot(scene, RING_R + 0.03, Color(1, 0.97, 0.85, 0.95), 0.2)
	(_outline.material_override as ShaderMaterial).render_priority = 2
	rings = RINGS
	ringed = 0
	throwing = false
	_held = 0.0
	_pips.assign([0, 0, 0, 0, 0])
	hand = GameHand.new(actor, _ring_mesh(), Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.1, 0.05, -0.05)))
	hand.overarm = false
	game.camera.add_child(hand)
	hand.take()
	aim.at = Vector2(rng.randf_range(-0.9, 0.9), 0)
	aim.limits = Rect2(-1.75, 0, 3.5, 0)
	aim.per_px = 0.0034
	aim.mouse_px = 0.0032
	aim.key_speed = 1.1
	hint("Halten, bis der Ring stimmt · %s: links und rechts" % ("Ziehen" if Controls.touch_mode else "Maus"))
	main_button("Werfen")
	host_say("Locker aus dem Handgelenk!")
	set_pips(_pips)
	show_tickets()


func _ring_mesh() -> Mesh:
	return NatureModels.cached("toss_ring", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		var n := 24
		for i in n:      # wound with ribbon, red and white
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			kit.rod(Vector3(cos(a), 0, sin(a)) * RING_R, Vector3(cos(b), 0, sin(b)) * RING_R, 0.017, 0.017, 8, Color("e8442e") if i % 4 < 2 else Color("fff6dc"), false)
		return kit.commit())


## Where the ring would come down now, over the necks.
func ring_at() -> Vector3:
	var z := lerpf(NEAR, FAR, there_and_back(_held, PACE))
	return lp(aim.at.x, NECK_Y + _step(z), z)


## The back rows stand higher.
static func _step(z: float) -> float:
	return clampf(-(z + 0.2) / 0.45, 0.0, 2.0) * 0.1


func act() -> void:
	if not throwing and rings > 0:
		_held = 0.0


func let_go() -> void:
	if throwing or rings <= 0:
		return
	if _held < 0.16:
		remind()
		return
	learned()
	rings -= 1
	throwing = true
	_fly = 0.0
	_from = hand.throw_it().origin
	_to = ring_at()
	_ring = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh()
	_ring.add_child(mi)
	scene.add_child(_ring)
	_ring.global_position = _from
	Sound.play("whoosh", null, -8.0, 1.1)


func game_input(event: InputEvent) -> void:
	if not throwing:
		aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	if not throwing:
		aim.tick(delta)
		if holding:
			_held += delta * pace
	hand.back = move_toward(hand.back, 0.9 if holding and not throwing else 0.0, delta * 4.0)
	hand.lean = Vector2(aim.at.x / 1.7, 0)
	_outline.visible = not throwing and rings > 0
	_outline.global_position = ring_at() if holding else lp(aim.at.x, NECK_Y, NEAR)
	var cam := camera()
	glide(cam[0], (cam[1] as Vector3) + right() * aim.at.x * 0.18, delta, 7.0)
	for w: Array in _wobble.duplicate():
		w[1] = float(w[1]) - delta * 1.6
		var node: Node3D = _nodes[w[0]]
		node.basis = basis() * Basis(Vector3.BACK, sin(float(w[1]) * 26.0) * 0.09 * maxf(0.0, w[1]))
		if w[1] <= 0.0:
			_wobble.erase(w)
	if throwing and _ring:
		_flying(delta)


func _flying(delta: float) -> void:
	_fly += delta / 0.5
	var k := minf(_fly, 1.0)
	_ring.global_position = _from.lerp(_to, k) + Vector3.UP * sin(k * PI) * 0.55
	_ring.rotation = Vector3(0.35 * (1.0 - k), _fly * 9.0, 0.0)
	if _fly >= 1.0:
		_land()


func _land() -> void:
	var hit := -1
	var close := -1
	for k in bottles.size():
		var d := Vector2(bottles[k].x - _to.x, bottles[k].z - _to.z).length()
		if not _ringed[k] and d < NECK:
			hit = k
		elif d < 0.24:
			close = k
	var n := RINGS - 1 - rings
	var ring := _ring
	_ring = null
	if hit >= 0:
		_ringed[hit] = true
		ringed += 1
		var worth := 5 if hit >= 10 else 3
		var rest := bottles[hit] - Vector3.UP * 0.2
		var tw := ring.create_tween().set_parallel()
		tw.tween_property(ring, "global_position", rest, 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		tw.tween_property(ring, "rotation", Vector3(0.0, ring.rotation.y + 5.0, 0.0), 0.5).set_ease(Tween.EASE_OUT)
		Sound.play("glass", null, -4.0, 1.2)
		Sound.play("ring", null, -2.0)
		_wobble.append([hit, 0.7])
		GameFx.burst(world, "star", bottles[hit] + Vector3(0, 0.1, 0), Vector3.UP, 1.2, Color(0, 0, 0, 0), 0.5)
		win_tickets(worth, bottles[hit] + Vector3(0, 0.25, 0), worth > 3)
		_pips[n] = GameHud.Pips.PERFECT if worth > 3 else GameHud.Pips.HIT
		host_say(["Treffer! Der sitzt!", "Wunderbar!", "Genau drüber!"][rng.randi() % 3], 2.0)
	else:
		# Off a bottle's shoulder and down to the floor.
		var off := (right() * rng.randf_range(-0.5, 0.5) + fwd() * rng.randf_range(0.2, 0.5))
		if close >= 0:
			off = (_to - bottles[close])
			off = Vector3(off.x, 0, off.z).normalized() * 0.4 + fwd() * 0.25
			_wobble.append([close, 1.0])
			Sound.play("glass", null, 0.0, rng.randf_range(0.85, 1.05))
		else:
			Sound.play("clack", null, -4.0, 0.9)
		var tw := ring.create_tween()
		tw.tween_property(ring, "global_position", _to + off * 0.5 + Vector3(0, 0.12, 0), 0.14)
		tw.tween_property(ring, "global_position", _to + off - Vector3(0, NECK_Y - 0.2, 0), 0.42).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ring, "rotation:x", 2.6, 0.42)
		tw.tween_callback(ring.hide)
		_pips[n] = GameHud.Pips.MISS
		host_say(["Klirr … daneben.", "Fast! Nochmal?", "Der Ring hüpft weg."][rng.randi() % 3], 2.0)
	set_pips(_pips)
	if rings == 0:
		finish_round("%d Ring%s sitzen auf den Flaschen." % [ringed, "" if ringed == 1 else "e"] if ringed > 0 else "Kein Ring hat gesessen.", ringed >= 2)
		return
	later(0.45, func() -> void:
		throwing = false
		_held = 0.0
		hand.take())


func booth_end() -> void:
	if is_instance_valid(hand):
		hand.queue_free()
	bottles.clear()
	_nodes.clear()
	_wobble.clear()
	_ring = null
