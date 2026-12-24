class_name BurgJoust
extends BurgHorseGame
## Tjost with Ritter Kunibert (doc/burg.md), offered by stable master Jolanda: three runs on Blitz down the
## lists, seen through the slit of the visor. Kunibert's shield comes closer: a gold middle (3 points), a red
## ring (2), a white rim (1). Held, the lance rises, let go, it sinks; where its tip meets the shield counts. In
## the second and third run he moves his shield on the way. The hit itself is seen from beside the lists: the lance
## splinters, the riders reel. Kunibert scores 0 to 3 a run. More points after three runs wins.

const RUNS := 3
const RINGS := [0.135, 0.3, 0.46]
const POINTS := [3, 2, 1]
const TOP_SPEED := 7.4          # metres per second, each
const READY := 1.7              # seconds before the first start (the visor closes)
const BETWEEN := 1.9            # … the meeting is watched from outside
## The two ride closer to the tilt than one alone (Ringstechen), or the lances would not reach.
const MINE := -117.0
const HIS := -119.0
const REACH := 3.3              # from the player's eye to the lance's tip: there it meets the shield
const EYE := 1.62               # the player's eye above the feet in the saddle
const LENS := 44.0

var knight: Actor
var horse: Actor
var knight_horse: Actor
var run := 0
var t := 0.0
var state := "ready"            # ready, run, met, done
var way := 0.0                  # metres each has ridden this run
var score := 0
var knight_score := 0
var last_points := -1
var hit := Vector2.ZERO         # where the lance met the shield (sideways, up), metres from its middle
var shield: MeshInstance3D
var my_shield: MeshInstance3D
var visor: Visor
var _shield_y := 0.0            # how far Kunibert has raised (or lowered) his shield
var _reel := {}                 # rider -> how hard he was hit (leans back)
var _pips: Array[int] = [0, 0, 0]


func _init() -> void:
	title = "Tjost"
	host_id = "jolanda"
	cost = 200


func describe() -> String:
	return "Reite drei Mal gegen Ritter Kunibert und triff seinen Schild mit der Lanze: goldene Mitte 3, roter Ring 2, Rand 1 Punkt. Einsatz 2 €."


func goal_done() -> bool:
	return GameState.stat("joust_wins") > 0


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Gegen Kunibert tjosten (%s)" % GameState.format_money(cost)


func begin() -> void:
	horse = take_horse("blitz")
	knight_horse = take_horse("donner")
	knight = world.find_actor("kunibert")
	knight.inside = false
	knight.visible = true
	if knight.brain:
		knight.brain.suspend()
	give_lance(actor, COLOURS["blitz"][0], COLOURS["blitz"][1])
	give_lance(knight, COLOURS["donner"][0], COLOURS["donner"][1])
	give_helmet(actor, COLOURS["blitz"][0])
	shield = MeshInstance3D.new()
	shield.mesh = BurgModels.joust_shield()
	add_child(shield)
	my_shield = MeshInstance3D.new()
	my_shield.mesh = BurgModels.joust_shield()
	add_child(my_shield)
	visor = Visor.new()
	hud.add_child(visor)
	hud.move_child(visor, 0)
	run = 0
	score = 0
	knight_score = 0
	_pips = [0, 0, 0]
	_reel.clear()
	host_say("Lanze ruhig halten, mitten auf seinen Schild!", 4.0)
	hint("Halten hebt die Lanze, loslassen senkt sie")
	main_button("Lanze heben")
	_start_run()


func _start_run() -> void:
	run += 1
	t = 0.0
	way = 0.0
	pitch = -0.1
	pitch_v = 0.0
	_shield_y = 0.0
	last_points = -1
	state = "ready"
	_reel.clear()
	break_lance(actor, false)
	break_lance(knight, false)
	visor.open = 1.0
	_view_from = Vector3.INF   # a cut, no flight back
	Sound.play("horn_fanfare", null, -12.0)
	_update_score()


func _update_score() -> void:
	set_score("Du %d : %d Kunibert" % [score, knight_score])
	set_pips(_pips)


## Metres ridden `at` seconds after the start: off at a walk, then the gallop.
static func ridden(at: float) -> float:
	var ramp := 1.5
	return TOP_SPEED * (at * at / (2.0 * ramp) if at < ramp else at - ramp * 0.5)


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	match state:
		"ready":
			_ride(0.0, delta)
			# The player's back and the knight at the far end; then through the helmet, the visor closes.
			var p := actor.global_position
			if t < READY * 0.55:
				glide(p + Vector3(-3.6, 1.75, 1.7 - t * 0.5), p + Vector3(9.0, 1.2, -0.9), delta, 9.0)
				zoom(50.0)
				visor.open = 1.0
			else:
				_through_visor()
				visor.open = 1.0 - smoothstep(0.55, 0.9, t / READY)
			actor.rig.visible = t < READY * 0.55
			my_shield.visible = actor.rig.visible
			if t >= READY:
				state = "run"
				t = 0.0
				Sound.play("clang", null, -14.0, 0.8)
		"run":
			steer_lance(delta)
			way = ridden(t)
			var speed := (way - ridden(maxf(t - delta, 0.0))) / maxf(delta, 0.001)
			_ride(speed, delta)
			gallop(horse, speed)
			gallop(knight_horse, speed)
			_through_visor()
			if _eye().distance_to(_shield_centre()) <= REACH or _gap() < 0.5:
				_meet()
		"met", "done":
			way += TOP_SPEED * lerpf(1.0, 0.35, smoothstep(0.0, BETWEEN, t)) * delta
			_ride(TOP_SPEED * 0.8, delta)
			gallop(horse, TOP_SPEED)
			for r: Actor in _reel.keys():
				_reel[r] = move_toward(_reel[r], 0.0, delta * 0.35)
			# The camera follows the player out of the clash.
			var q := actor.global_position
			glide(_out_from + Vector3((q.x - _out_from.x) * 0.45, 0, 0), Vector3(q.x - 1.4, q.y + 0.6, q.z - 0.6), delta, 2.6)
			if state == "met" and t >= BETWEEN:
				if run >= RUNS:
					_finish()
				else:
					_start_run()


## What the player sees out of the helmet: straight at the shield, a little below it so the lance is in the
## picture.
func _through_visor() -> void:
	var eye := _eye()
	var c := _shield_centre()
	var to := (c - eye).normalized()
	look(eye, eye + (to + Vector3(0, -0.055, 0)) * 10.0)
	zoom(LENS)


var _out_from := Vector3.ZERO


## Along the lists between the two.
func _gap() -> float:
	return (X1 - X0) - 2.0 * way


func _eye() -> Vector3:
	return actor.global_position + Vector3(0.12, EYE, 0.0)


## Both riders, their lances and shields for this moment.
func _ride(speed: float, delta: float) -> void:
	ride(actor, horse, lane(minf(X0 + way, X1 + 2.0), MINE), PI / 2, speed)
	ride(knight, knight_horse, lane(maxf(X1 - way, X0 - 2.0), HIS), -PI / 2, speed)
	# He holds his shield steady in the first run, in the others he moves it when they are close.
	if state == "run" and run > 1:
		var late := smoothstep(26.0, 12.0, _gap())
		_shield_y = late * (0.26 if (run + session) % 2 == 0 else -0.22)
	for r: Actor in [actor, knight]:
		var back: float = _reel.get(r, 0.0)
		r.puppet["bend"] = float(r.puppet.get("bend", 0.0)) - back
		r.puppet["twist"] = -0.5 * back
	_place_shield(shield, knight, _shield_y)
	_place_shield(my_shield, actor, 0.0)
	my_shield.visible = state != "run"
	knight.puppet["l"] = shield.global_position - _ahead(knight.yaw) * 0.08
	if state != "run":
		actor.puppet["l"] = my_shield.global_position - _ahead(actor.yaw) * 0.08
	if state in ["met", "done"]:
		# Past each other: what is left of the lances goes up.
		var up := smoothstep(0.1, 0.7, t)
		point_lance(actor, lance_grip(actor) + Vector3(1.0, 0.25 + up, -0.2))
		point_lance(knight, lance_grip(knight) + Vector3(-1.0, 0.1 + up, 0.2))
		return
	# The rider turns to his opponent by himself; high or low is in the player's hand. The tip lies in the
	# player's line of sight: where it covers the shield, it will hit.
	var eye := _eye()
	var target := _shield_centre()
	var to := target - eye
	var flat := Vector2(to.x, to.z).length()
	var sway := sin(world.burg.time * 2.1) * 0.012 + sin(world.burg.time * 1.3 + 1.0) * 0.01
	var angle := pitch + sin((horse.rig as HorseRig).phase) * 0.01 * minf(speed / 4.0, 1.0)
	var up := atan2(to.y, flat) + angle
	var dir := Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, sway) * cos(up) + Vector3(0, sin(up), 0)
	_aim_lance(eye + dir * REACH)
	hit = Vector2(sway, angle) * to.length()
	point_lance(knight, my_shield.global_position)


## The lance with its tip at `tip`, running back under the player's arm.
func _aim_lance(tip: Vector3) -> void:
	var mi: MeshInstance3D = _lances[actor]
	var dir := (tip - lance_grip(actor)).normalized()
	mi.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), tip - dir * LANCE)


## In front of the rider's left shoulder, turned to who comes towards him.
func _place_shield(m: MeshInstance3D, rider: Actor, lift: float) -> void:
	var f := _ahead(rider.yaw)
	var side := -_right(rider.yaw)
	m.global_transform = Transform3D(Basis.looking_at(-(f + side * 0.32).normalized(), Vector3.UP),
		rider.global_position + Vector3(0, 1.17 + lift, 0) + f * 0.42 + side * 0.24)


func _shield_centre() -> Vector3:
	return shield.global_position + _ahead(knight.yaw) * 0.02


func points_for(off: Vector2) -> int:
	var d := off.length()
	for i in RINGS.size():
		if d <= RINGS[i]:
			return POINTS[i]
	return 0


## The lances reach: points, splinters, and the picture jumps outside.
func _meet() -> void:
	last_points = points_for(hit)
	var kp: int = [0, 1, 1, 2, 2, 3][rng.randi() % 6]
	score += last_points
	knight_score += kp
	state = "met"
	t = 0.0
	visor.open = 1.0
	actor.rig.visible = true
	var at := _shield_centre()
	var mine := my_shield.global_position
	var mid := (actor.global_position + knight.global_position) * 0.5
	_out_from = mid + Vector3(-0.8, 0.75, 7.2)
	look(_out_from, mid + Vector3(0.2, 0.62, 0.0))
	zoom(48.0)
	if last_points > 0:
		learned()
		break_lance(actor, true)
		_reel[knight] = 0.14 + 0.16 * last_points
		Sound.play("crack", at, 4.0)
		Sound.play("clang", at, -4.0)
		GameFx.burst(world, "splinters", at, Vector3(0.6, 0.8, 0.4), 0.7 + 0.35 * last_points)
		GameFx.burst(world, "spark", at, Vector3(0, 0.6, 1), 1.0)
		pop("%d" % last_points, at + Vector3(0, 0.75, 0), UiTheme.GOLD if last_points == 3 else UiTheme.CREAM, 64)
		world.burg.excite(0.4 + 0.2 * last_points, 2.0)
		Sound.play("cheer", at, -10.0 + 3.0 * last_points)
	else:
		Sound.play("whoosh", at, 0.0)
		pop("Vorbei", at + Vector3(0, 0.8, 0), UiTheme.CREAM, 36)
		remind()
	if kp > 0:
		break_lance(knight, true)
		_reel[actor] = 0.1 + 0.15 * kp
		GameFx.burst(world, "splinters", mine, Vector3(-0.6, 0.8, 0.4), 0.6 + 0.3 * kp)
		Sound.play("splinter", mine, 0.0)
		pop("%d" % kp, mine + Vector3(0, 0.75, 0), Color("f08a7a"), 52)
	kick(0.12 + 0.08 * (last_points + kp))
	_pips[run - 1] = GameHud.Pips.PERFECT if last_points == 3 else (GameHud.Pips.HIT if last_points > 0 else GameHud.Pips.MISS)
	if last_points == 3:
		host_say("Mitten auf den Schild! Die Lanze splittert!", 2.2)
	elif last_points > 0:
		host_say("Getroffen!", 1.8)
	else:
		host_say("Zu hoch!" if hit.y > 0.0 else "Zu tief!", 1.8)
	_update_score()


func _finish() -> void:
	state = "done"
	var won := score > knight_score
	var draw := score == knight_score
	if won:
		GameState.add_stat("joust_wins")
		world.burg.excite(1.0, 3.0)
	var money := 600 if won else (200 if draw else 0)
	end_after(0.6, {"won": won, "money": money, "joy": 24.0 if won else 12.0,
		"text": "%d : %d gegen Kunibert. %s" % [score, knight_score,
			"Du gewinnst den Tjost! Oma Hiltrud jubelt am lautesten." if won else ("Unentschieden – Kunibert verbeugt sich." if draw
			else "Kunibert gewinnt. „Beim nächsten Mal!“, ruft er und lüftet das Visier.")]})


func cleanup() -> void:
	actor.rig.visible = true
	for m: MeshInstance3D in [shield, my_shield]:
		if is_instance_valid(m):
			m.queue_free()
	drop_lances()
	dismount(actor, lane(X0 - 4.0, LANE_S + 4.0))
	if knight:
		dismount(knight, lane(X1 + 4.0, LANE_N - 4.0))
		if knight.brain:
			knight.brain.resume()
	release_horses()
	state = "ready"


## The inside of the helmet: a slit to look through, closing from above and below.
class Visor extends Control:
	var open := 1.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		visible = open < 0.99
		if visible:
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var steel := Color("16191d")
		for side: float in [-1.0, 1.0]:
			# The edge of the slit: straight in the middle, coming together at the temples.
			var pts := PackedVector2Array()
			var edge := PackedVector2Array()
			for k in 25:
				var u := k / 24.0
				var bow := pow(absf(u * 2.0 - 1.0), 4.0)
				var y := h * (0.5 + side * (0.36 - 0.17 * bow))
				y = lerpf(y, h * (0.5 + side * 0.62), open)
				pts.append(Vector2(u * w, y))
				edge.append(Vector2(u * w, y))
			pts.append(Vector2(w, h * (0.5 + side * 0.7)))
			pts.append(Vector2(0, h * (0.5 + side * 0.7)))
			draw_colored_polygon(pts, steel)
			draw_polyline(edge, Color("3c434a"), 7.0, true)
			for k in edge.size():
				edge[k].y += side * 6.0
			draw_polyline(edge, Color("08090b"), 5.0, true)
