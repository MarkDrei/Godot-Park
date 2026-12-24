class_name BurgArchery
extends Minigame
## Bogenschießen with Ritterin Adelheid (doc/burg.md): five arrows, through the player's eyes. Holding draws
## the bow: the view narrows, the ring in the middle (where the arrow can go) closes; held too long, the arm
## begins to shake. Dragging, the mouse or the keys aim; letting go shoots. The wind carries the arrow aside:
## the pennant on the target shows how much. The camera flies along and looks at the hit. Rings 10, 8, 6, 4, 2;
## 0,20 € per point. Three bullseyes in one round: "Ins Schwarze".

const ARROWS := 5
const FACE := 0.82                # radius of the target's face (metres)
const POINTS := [10, 8, 6, 4, 2]
const RANGE := 17.0               # metres to the target
const DRAW := 1.0                 # seconds until the bow is drawn
const STEADY := 2.2               # … the arm stays calm
const WIDE := 34.0                # the lens, relaxed and drawn
const NARROW := 16.5
const FLIGHT := 0.95
const LOOK := 1.15                # seconds spent looking at the hit
const MIN_DRAW := 0.45            # less: the bow is eased again, no arrow lost

var center := Vector3.ZERO        # the middle of the target's face
var stand := Vector3.ZERO         # the player's eye
var arrows_left := ARROWS
var score := 0
var bullseyes := 0
var state := "aim"                # aim, flying, hit, done
var aim := GameAim.new()          # metres on the target from its middle
var wind := 0.0                   # metres the arrow is carried (right is positive)
var draw := 0.0                   # 0 relaxed … 1 drawn
var held := 0.0                   # seconds the button is held
var last_points := -1
var stuck: Array[Node3D] = []
var flying: Node3D
var _t := 0.0
var _set: Node3D                  # target, pennant
var _flag: Node3D
var _view: Node3D                 # bow and hands before the camera
var _string: Array[MeshInstance3D] = []
var _nocked: Node3D
var _hand: MeshInstance3D
var _sight: Sight
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fly := 0.0
var _pips: Array[int] = []
var _noise := 0.0


func _init() -> void:
	title = "Bogenschießen"
	host_id = "adelheid"
	cost = 100


func describe() -> String:
	return "Fünf Pfeile auf die Zielscheibe am Turnierplatz. Drei Mal ins Schwarze in einer Runde! Einsatz 1 €."


func goal_done() -> bool:
	return GameState.stat("archery_bullseyes") >= 3


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Bogenschießen (%s)" % GameState.format_money(cost)


func begin() -> void:
	var tp := BurgLayout.place("archery_targets") + Vector2(0, 2.4)
	var ground := world.map.height_at(tp.x, tp.y)
	center = Vector3(tp.x, ground + 1.62, tp.y)
	stand = Vector3(tp.x, 0, tp.y + RANGE)
	stand.y = maxf(world.map.walk_height(stand.x, stand.z) + 1.6, center.y - 0.1)
	actor.teleport(Vector3(stand.x, 0, stand.z + 0.4))
	actor.face(center, true)
	actor.visible = false
	var h := host()
	if h:
		h.teleport(Vector3(tp.x + 3.6, 0, tp.y + 2.2))
		h.face(center, true)
	_set = Node3D.new()
	add_child(_set)
	_build_target()
	_build_bow()
	_sight = Sight.new()
	hud.add_child(_sight)
	hud.move_child(_sight, 0)
	aim.at = Vector2(0.35, -0.3)
	aim.limits = Rect2(-2.2, -1.5, 4.4, 3.0)
	aim.per_px = 0.0042
	aim.mouse_px = 0.0042
	aim.key_speed = 1.1
	arrows_left = ARROWS
	score = 0
	bullseyes = 0
	stuck.clear()
	_pips.assign([0, 0, 0, 0, 0])
	_t = 0.0
	draw = 0.0
	held = 0.0
	host_say("Ruhig atmen. Dann loslassen.", 3.0)
	hint("Halten spannt, %s zielt, Loslassen schießt" % ("Ziehen" if Controls.touch_mode else "Maus"))
	main_button("Spannen")
	_next()


func _next() -> void:
	state = "aim"
	holding = false
	draw = 0.0
	held = 0.0
	var n := ARROWS - arrows_left
	wind = 0.0 if n == 0 else rng.randf_range(0.1, 0.17 + 0.07 * n) * (1.0 if rng.randf() < 0.5 else -1.0)
	_view.visible = true
	_nocked.visible = true
	_sight.visible = true
	_view_from = Vector3.INF
	_update_score()


func _update_score() -> void:
	set_score("%d Punkte" % score)
	set_pips(_pips)


## Where the arrow would go now, metres from the middle, without the wind.
func point_at() -> Vector2:
	var shake := lerpf(0.05, 0.014, draw) + 0.05 * tired()
	return aim.at + Vector2(sin(_t * 1.7) + 0.5 * sin(_t * 4.1 + 1.0), sin(_t * 2.2 + 0.6) + 0.5 * sin(_t * 5.3)) * shake


## How far from there it can end up (metres): the ring in the middle of the picture.
func spread() -> float:
	return lerpf(0.42, 0.045, smoothstep(0.0, 1.0, draw)) + 0.16 * tired()


## 0 while the arm is calm, 1 when it shakes badly.
func tired() -> float:
	return smoothstep(DRAW + STEADY, DRAW + STEADY + 1.8, held)


func act() -> void:
	if state == "aim":
		held = 0.0
		Sound.play("creak", null, -10.0, 0.8)


func let_go() -> void:
	if state != "aim":
		return
	if draw < MIN_DRAW:
		remind()   # hardly drawn: the string is eased again
		return
	shoot()


func shoot() -> void:
	learned()
	state = "flying"
	var off := point_at() + Vector2(wind, 0) - Vector2(0, (1.0 - draw) * 0.8)
	off += Vector2.RIGHT.rotated(rng.randf() * TAU) * spread() * sqrt(rng.randf()) * 0.75
	_from = stand + Vector3(0.12, -0.12, -0.8)
	_to = Vector3(center.x + off.x, center.y + off.y, center.z)
	_to.y = maxf(_to.y, world.map.height_at(_to.x, _to.z) + 0.05)
	_fly = 0.0
	flying = Node3D.new()
	flying.set_meta("off", off)
	var mi := MeshInstance3D.new()
	mi.mesh = BurgModels.flight_arrow()
	flying.add_child(mi)
	add_child(flying)
	flying.global_position = _from
	add_child(GameFx.Trail.new(flying, Color(1, 1, 1, 0.5), 0.05, 0.3))
	_view.visible = false
	_sight.visible = false
	Sound.play("whoosh", null, -4.0, 1.3)
	Sound.play("splinter", null, -18.0, 1.6)


func game_input(event: InputEvent) -> void:
	if state == "aim":
		aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if _flag:
		_flag.rotation.y = lerp_angle(_flag.rotation.y, -PI / 2 + (0.0 if wind >= 0.0 else PI) + sin(_t * 3.0) * 0.12, 1.0 - exp(-delta * 4.0))
		var s := 0.35 + absf(wind) * 2.2
		_flag.rotation.z = lerpf(_flag.rotation.z, -1.25 * (1.0 - clampf(s, 0.0, 1.0)), 1.0 - exp(-delta * 4.0)) + sin(_t * 7.0) * 0.02
	match state:
		"aim":
			aim.tick(delta)
			if holding:
				held += delta
				draw = 1.0 - pow(1.0 - minf(held / DRAW, 1.0), 2.0)
				if tired() > 0.05 and fmod(_t, 0.42) < delta:
					Sound.play("creak", null, -14.0 + 6.0 * tired(), 1.1)
			else:
				draw = move_toward(draw, 0.0, delta * 3.0)
			var p := point_at()
			look(stand, Vector3(center.x + p.x, center.y + p.y, center.z))
			zoom(lerpf(WIDE, NARROW, smoothstep(0.0, 1.0, draw)), delta, 10.0)
			_sight.radius = spread() / (tan(deg_to_rad(game.camera.fov * 0.5)) * RANGE) * hud.size.y * 0.5
			_sight.shaking = tired()
			_pose_bow()
		"flying":
			_fly += delta / FLIGHT
			var k := clampf(_fly, 0.0, 1.0)
			var arc := func(q: float) -> Vector3: return _from.lerp(_to, q) + Vector3(-wind * (q - q * q) * 0.8, sin(q * PI) * 0.35, 0)
			var pos: Vector3 = arc.call(k)
			var ahead: Vector3 = (arc.call(minf(k + 0.03, 1.0)) as Vector3) - pos
			if ahead.length() < 0.01:
				ahead = _to - _from
			flying.global_transform = Transform3D(Basis.looking_at(-ahead.normalized(), Vector3.UP), pos)
			var behind := pos + Vector3(0.55, 0.32, 2.3)
			var beside := center + Vector3(1.5, 0.3, 3.0)
			glide(behind.lerp(beside, smoothstep(0.55, 1.0, k)), pos.lerp(center, smoothstep(0.4, 1.0, k)) + Vector3(0, 0, -0.5), delta, 14.0)
			zoom(46.0, delta, 9.0)
			if k >= 1.0:
				_land()
		"hit":
			_fly += delta
			glide(center + Vector3(1.35, 0.25, 2.7), center + Vector3(0, 0.02, 0), delta, 4.0)
			zoom(44.0, delta, 4.0)
			if _fly >= LOOK:
				if arrows_left <= 0:
					_finish()
				else:
					_next()


func points_for(off: Vector2) -> int:
	var d := off.length() / FACE * 5.0
	return POINTS[int(d)] if d < 5.0 else 0


func _land() -> void:
	var off: Vector2 = flying.get_meta("off")
	last_points = points_for(off)
	score += last_points
	arrows_left -= 1
	if last_points == 10:
		bullseyes += 1
	_pips[ARROWS - 1 - arrows_left] = GameHud.Pips.PERFECT if last_points == 10 else (GameHud.Pips.HIT if last_points > 0 else GameHud.Pips.MISS)
	state = "hit"
	_fly = 0.0
	var at := flying.global_position
	if last_points > 0:
		stuck.append(flying)
		Sound.play("straw", at, 3.0)
		Sound.play("thunk", at, -3.0)
		GameFx.burst(world, "straw", at + Vector3(0, 0, 0.1), Vector3(0, 0.4, 1), 0.8 + 0.06 * last_points)
		pop("%d" % last_points, at + Vector3(0, 0.18, 0.1), UiTheme.GOLD if last_points == 10 else UiTheme.CREAM, 62 if last_points == 10 else 50)
		host_say(["Ins Schwarze!", "Gut gezielt!", "Getroffen!"][0 if last_points == 10 else (1 if last_points >= 6 else 2)], 1.6)
		if last_points == 10:
			crowd(true, center, 14.0)
	else:
		stuck.append(flying)
		Sound.play("dig", at, 0.0)
		GameFx.burst(world, "earth", at, Vector3.UP, 0.7)
		pop("Vorbei", at + Vector3(0, 0.35, 0), UiTheme.CREAM, 36)
		host_say("Vorbei! Der Wind war schuld." if absf(wind) > 0.12 and absf(off.x) > absf(off.y) else "Vorbei!", 1.6)
	flying = null
	_update_score()


func _finish() -> void:
	state = "done"
	var best := GameState.stat("archery_best")
	GameState.set_stat_max("archery_bullseyes", bullseyes)
	GameState.set_stat_max("archery_best", score)
	var good := score >= 30
	end_after(0.2, {"won": good, "money": score * 20, "joy": 18.0 if good else 10.0,
		"text": "%d Punkte, %d Mal ins Schwarze.%s %s" % [score, bullseyes, " Dein bestes Ergebnis!" if score > best and best > 0 else "", "Adelheid nickt anerkennend." if good else "„Der Bogen will geübt sein“, sagt Adelheid."]})


func cleanup() -> void:
	for n in stuck:
		if is_instance_valid(n):
			n.queue_free()
	stuck.clear()
	if is_instance_valid(flying):
		flying.queue_free()
	flying = null
	if is_instance_valid(_view):
		_view.queue_free()
	if is_instance_valid(_set):
		_set.queue_free()
	_flag = null
	actor.visible = true
	var sp := BurgLayout.place("archery")
	actor.teleport(Vector3(sp.x, 0, sp.y - 0.6))


# --- Things ---------------------------------------------------------------------------------

func _build_target() -> void:
	var kit := MeshKit.new()
	kit.smooth = true
	var gy := center.y - 1.62
	var c := Vector3(0, 1.62, 0)
	kit.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + Vector3(0, 0, -0.02)))
	kit.cylinder(Vector3(0, -0.24, 0), 0.24, FACE + 0.1, FACE + 0.1, 28, BurgModels.STRAW)
	for k in 3:
		kit.torus(Vector3(0, -0.22 + k * 0.1, 0), FACE + 0.1, 0.012, 28, 4, Color("a8843a"))
	var cols := [Color("f1eee6"), Color("26262c"), Color("2f5fa8"), Color("b8322a"), Color("e8bc3a")]
	for k in 5:
		kit.cylinder(Vector3(0, -0.02, 0), 0.022 + k * 0.004, FACE * (5 - k) / 5.0, FACE * (5 - k) / 5.0, 32, cols[k])
	kit.pop()
	for s: float in [-1.0, 1.0]:
		kit.beam(Vector3(s * 0.95, 0, -0.15), Vector3(s * 0.18, 2.75, -0.32), Vector2(0.11, 0.11), BurgModels.WOOD_DARK)
	kit.beam(Vector3(0, 0, -1.3), Vector3(0, 2.7, -0.38), Vector2(0.11, 0.11), BurgModels.WOOD_DARK)
	kit.beam(Vector3(-0.85, 0.62, -0.2), Vector3(0.85, 0.62, -0.2), Vector2(0.12, 0.12), BurgModels.WOOD)
	kit.rod(Vector3(0, 2.6, -0.36), Vector3(0, 3.5, -0.36), 0.022, 0.018, 6, BurgModels.WOOD_DARK)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.position = Vector3(center.x, gy, center.z)
	_set.add_child(mi)
	# The pennant: streams with the wind, hangs without it.
	_flag = Node3D.new()
	_flag.position = Vector3(center.x, gy + 3.38, center.z - 0.36)
	_set.add_child(_flag)
	var fk := MeshKit.new()
	fk.use("canvas")
	var n := 6
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		var col := Color("b8322a") if i % 2 == 0 else Color("f1e6cc")
		var ha := lerpf(0.17, 0.02, a)
		var hb := lerpf(0.17, 0.02, b)
		var q := [Vector3(0, ha, a * 0.95), Vector3(0, hb, b * 0.95), Vector3(0, -hb, b * 0.95), Vector3(0, -ha, a * 0.95)]
		var ca := Color(col, 1.0 - 0.5 * a)
		var cb := Color(col, 1.0 - 0.5 * b)
		fk.quad_c(q[0], q[1], q[2], q[3], ca, cb, cb, ca)
		fk.quad_c(q[3], q[2], q[1], q[0], ca, cb, cb, ca)
	var fm := MeshInstance3D.new()
	fm.mesh = fk.commit()
	fm.rotation.y = 0.0
	_flag.add_child(fm)


## Bow, arrow and hands, one metre before the camera (_pose_bow keeps their size on the screen).
func _build_bow() -> void:
	_view = Node3D.new()
	game.camera.add_child(_view)
	var skin: Color = HumanRig.SKIN_TONES[1]
	var r := actor.rig as HumanRig
	if r:
		skin = r._c("skin", skin)
	var kit := MeshKit.new()
	kit.smooth = true
	kit.detail = 1.4
	var pts: Array[Vector3] = []
	for k in 17:
		var u := k / 16.0 * 2.0 - 1.0
		var bow := 0.20 * (1.0 - u * u) - 0.07 * smoothstep(0.75, 1.0, absf(u))
		pts.append(Vector3(-bow, u * 0.78, 0))
	for k in 16:
		var u := absf((k + 0.5) / 16.0 * 2.0 - 1.0)
		kit.rod(pts[k], pts[k + 1], lerpf(0.024, 0.011, u), lerpf(0.024, 0.011, u), 7, Color("3a2416") if u < 0.16 else Color("8a5a30").lerp(Color("5a3a1e"), u))
	for s: float in [-1.0, 1.0]:
		kit.sphere(pts[0] if s < 0 else pts[16], Vector3(0.013, 0.02, 0.013), Color("e8dcc0"), 4, 6)
	# The left hand round the grip, a leather guard on the arm.
	var g := pts[8]
	kit.sphere(g + Vector3(0.012, 0.0, 0.02), Vector3(0.045, 0.062, 0.045), skin, 6, 10)
	for f in 4:
		kit.sphere(g + Vector3(-0.018, 0.038 - f * 0.025, -0.022), Vector3(0.026, 0.014, 0.02), skin.darkened(0.04), 4, 7)
	kit.rod(g + Vector3(0.01, -0.03, 0.05), g + Vector3(-0.12, -0.46, 0.42), 0.042, 0.062, 10, skin)
	kit.rod(g + Vector3(-0.02, -0.13, 0.135), g + Vector3(-0.095, -0.38, 0.35), 0.056, 0.068, 10, Color("5a3a22"))
	var bow_mi := MeshInstance3D.new()
	bow_mi.mesh = kit.commit()
	bow_mi.name = "Bow"
	_view.add_child(bow_mi)
	bow_mi.set_meta("tips", [pts[0], pts[16]])
	_string.clear()
	for k in 2:
		var sk := MeshKit.new()
		sk.rod(Vector3.ZERO, Vector3(0, 0, 1), 0.0035, 0.0035, 5, Color("e8e2d0"))
		var smi := MeshInstance3D.new()
		smi.mesh = sk.commit()
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_view.add_child(smi)
		_string.append(smi)
	_nocked = Node3D.new()
	_view.add_child(_nocked)
	var ak := MeshKit.new()
	ak.smooth = true
	ak.rod(Vector3(0, 0, 0), Vector3(0, 0, -0.92), 0.0075, 0.0075, 7, Color("c89a5a"))
	ak.cylinder(Vector3(0, 0, -0.92), 0.0001, 0.02, 0.0, 6, Color("4a4e54"))
	ak.rod(Vector3(0, 0, -0.9), Vector3(0, 0, -0.99), 0.017, 0.001, 6, Color("5a6068"))
	for f in 3:
		ak.push(Transform3D(Basis(Vector3.BACK, f * TAU / 3 + 0.5), Vector3.ZERO))
		ak.box(Vector3(0, 0.022, -0.1), Vector3(0.003, 0.034, 0.12), Color("ff4a3a") if f > 0 else Color("ffe14a"))
		ak.pop()
	var ami := MeshInstance3D.new()
	ami.mesh = ak.commit()
	ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nocked.add_child(ami)
	_hand = MeshInstance3D.new()
	var hk := MeshKit.new()
	hk.smooth = true
	hk.detail = 1.4
	hk.sphere(Vector3(0.028, -0.028, 0.03), Vector3(0.042, 0.05, 0.04), skin, 6, 10)
	for f in 3:
		hk.sphere(Vector3(-0.002, 0.02 - f * 0.021, 0.002), Vector3(0.026, 0.0125, 0.017), skin.darkened(0.04), 4, 7)
	hk.rod(Vector3(0.04, -0.05, 0.05), Vector3(0.3, -0.3, 0.2), 0.036, 0.056, 10, skin)
	_hand.mesh = hk.commit()
	_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(_hand)


func _pose_bow() -> void:
	# The bow stays as large on the screen while the lens narrows: it moves away instead.
	var k := tan(deg_to_rad(game.camera.fov * 0.5)) / tan(deg_to_rad(31.0))
	_view.scale = Vector3(1.0, 1.0, 1.0 / k)
	var tremble := Vector3(sin(_t * 31.0), sin(_t * 27.0), 0) * 0.004 * tired()
	var bow := _view.get_node("Bow") as Node3D
	var up := smoothstep(0.0, 0.25, draw)
	# Canted, so that the target stays free between its upper limb and the string.
	bow.transform = Transform3D(Basis(Vector3.BACK, -0.5), Vector3(0.27, -0.4 + 0.09 * up, -0.98) + tremble)
	var tips: Array = bow.get_meta("tips")
	var a: Vector3 = bow.transform * (tips[0] as Vector3)
	var b: Vector3 = bow.transform * (tips[1] as Vector3)
	var rest := (a + b) * 0.5
	var nock := rest.lerp(Vector3(0.155, -0.205, -0.42), draw) + tremble
	for i in 2:
		var tip: Vector3 = a if i == 0 else b
		var d := nock - tip
		_string[i].transform = Transform3D(Basis.looking_at(-d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, d.length())), tip)
	# The arrow lies over the hand and points into the middle of the picture.
	var over: Vector3 = bow.transform * Vector3(-0.185, 0.07, 0.0)
	var dir := (over - nock).normalized()
	_nocked.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), nock)
	_hand.position = nock


## The ring in the middle: the arrow lands somewhere inside it.
class Sight extends Control:
	var radius := 40.0
	var shaking := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := maxf(radius, 7.0)
		var col := Color(1, 0.98, 0.9, 0.95).lerp(Color("f08a5a"), shaking)
		draw_arc(c, r, 0, TAU, 48, Color(0, 0, 0, 0.55), 6.0, true)
		draw_arc(c, r, 0, TAU, 48, col, 3.0, true)
		draw_circle(c, 4.0, Color(0, 0, 0, 0.55))
		draw_circle(c, 2.6, col)
