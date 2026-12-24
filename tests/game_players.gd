class_name GamePlayers
extends RefCounted
## Plays the minigames as a person would, from what is to be seen on the screen: for the films
## (scripts/gallery.py film) and the scenario tests (Scenario.play_game). Each frame `wants` says whether
## the main button is held, `others` presses the game's further buttons and aims.

## A person's hand is a moment behind the eye.
const REACTION := 0.12


static func wants(m: Minigame) -> bool:
	if m is BurgRings:
		return _rings(m)
	if m is BurgJoust:
		return _joust(m)
	if m is BurgArchery:
		return _archery(m)
	if m is BurgTug:
		return _tug(m)
	if m is BurgDice:
		return _dice(m)
	if m is BurgBet:
		return m.state == "fight" and _every(m, 1.1)
	if m is ChopGame:       # as high as the log is thick
		return m.state == "play" and not m.me.striking and m.me.wait <= 0.0 and m.me.lift < minf(m.me.left + 0.06, 0.99)
	if m is BouleGame:      # until the ring lies on the jack
		var to: float = m.throw_from.distance_to(m.jack.p) - m.throw_from.distance_to(m.ring_at())
		return m.turn == "player" and absf(m.aim.at.x) < 0.6 and (m.held < 0.2 or absf(to) > 0.12)
	if m is MinigolfGame:
		return _golf(m)
	if m is FrisbeeGame:   # as far as Balu still gets, towards him
		return m.state == "aim" and absf(m.aim.at.x - _balu(m)) < 1.5 and (m.held < 0.2 or m.catchable(m.ring_at() + m._dir() * 2.0)) and m.dog.global_position.distance_to(m._spot) < 0.3
	if m is AimBooth:      # arm back, ring on the target
		if m.throwing or m.tries <= 0 or m.hand._up < 0.9:
			return false
		return m._held < 0.6 or m.aim_xy().distance_to(_booth_goal(m)) > (0.06 if m is CanThrow else 0.09)
	if m is HighStriker:   # let go when the mallet is right up
		return m.state == "ready" and m.strikes > 0 or m.state == "lift" and m._held < HighStriker.RAISE + 0.05
	if m is RingToss:      # until the ring lies round the neck
		if m.throwing or m.rings <= 0 or m.hand._up < 0.9 or absf(m.aim.at.x - _neck(m).x) > 0.03:
			return false
		return m._held < 0.2 or absf(m.local(m.ring_at()).z - _neck(m).z) > 0.05
	if m is DuckFishing:
		return m.state == "wait" and m.duck_under_hook(DuckFishing.DIP + 0.05) >= 0 and m._state_t > 0.4
	if m is CraneGame:
		return _crane(m)
	if m is FuelGame:
		return _fuel(m)
	if m is SwingGame:     # legs out on the way forward
		return m.state == "play" and m.speed > 0.05
	if m is TrampolineGame:
		if m.state == "mat":
			return m.t > TrampolineGame.ON_MAT * 0.36
		return m.state == "air" and m.h >= 1.9 and m.t > 0.1 and m.turned < 0.86
	if m is PhotoGame:     # when everything is on it and Peggy smiles
		return not m._busy and m.judge().all(func(c: Array) -> bool: return c[1])
	if m is SwitchGame:
		var c: Dictionary = m.next_cart()
		return not c.is_empty() and c["d"] > 1.5 and m.switch_right != SwitchGame.wants_right(c["kind"]) and Engine.get_process_frames() % 4 < 2
	if m is CoastSandcastle:      # when the bucket gets over the storey below
		return m.state == "swing" and absf(m.offset_at(m.phase + m.speed() * 0.03) - m.tops[-1]) < 0.03 + 0.03 * absf(sin(m.storeys * 2.3))
	if m is CoastVolleyball:      # when it is at the arms, now and then too early
		return m.state == "in" and m._t / m._dur > 0.5 and m._ball_height(m._t) < (1.35 if m._rally % 3 else 1.9) + (1.6 if m.me + m.piet == 1 else 0.0)
	if m is CoastSkipping:       # until the most rings lie on the water
		return m.state == "aim" and (m.held < 0.3 or CoastSkipping.skips_for(m.angle) < [2, 10, 7][m.throws % 3])
	if m is ArcadeGame:    # start; then fire all the time
		return m._t > 1.6 if m.state == "title" else m.state == "play" and (m is AstroMachine or m is BricksMachine and m._stuck and m._t > 2.2)
	if m is AxeThrowGame:   # the target gets to the line when the axe does
		return m.state == "aim" and m.hand._up > 0.95 and absf(m.swing_in(AxeThrowGame.FLIGHT + 0.03)) < 0.09
	return false


## Aiming, colour buttons, keys: whatever a game needs besides its main button.
static func others(m: Minigame, delta: float) -> void:
	if m is BurgArchery and m.state == "aim":
		# Hold against the wind.
		_drag((Vector2(-m.wind, 0.0) - m.aim.at) * minf(1.0, delta * 5.0) / m.aim.per_px)
	elif m is CoastTelescope:      # from one sight to the next
		for s: Array in m.sights:
			if not s[3]:
				var v: Vector3 = (s[1] as Vector3) - m.eye
				var off := Vector2(-angle_difference(m.yaw, atan2(v.x, v.z)), atan2(v.y, Vector2(v.x, v.z).length()) - m.pitch)
				_drag(off.limit_length(delta * 0.5) / m.aim.per_px)
				break
	elif m is CoastFishingContest:
		var g := Gameplay.gathering
		if g.fishing.is_empty() and Engine.get_process_frames() % 40 == 0:
			g.target = g._nearest(m.actor)
			g.interact(m.actor)
		elif not g.fishing.is_empty() and 0.0 < float(g.fishing["bite_left"]) and float(g.fishing["bite_left"]) < 1.1:
			g.interact(m.actor)
	elif m is CoastBoatRace:
		_drive(m, m.boats[0], m.mark_pos(m.next[m.boats[0]]))
	elif m is CoastGulls and not m.done:      # one of them now and then is quicker
		for g: Dictionary in m.gulls:
			if g["state"] == "dive" and m.along(g) > 0.9 and (m.shooed % 5 != 3 or m.alive.count(true) < 3):
				m.shoo(g["roll"])
	elif m is ArcadeGame and m.state == "play" and m._t < 25.0:      # then they get tired
		_arcade(m, delta)
	elif m is AlmondShift and m._customer and m._customer.way == Vector3.INF and m._give < 0.0 and m._shake <= 0.0 and m.patience() - m._left > 0.7 and Engine.get_process_frames() % 20 == 0:
		if m._pick.get("size", "") != m._order["size"]:
			m.take(m._order["size"])
		elif bool(m._pick.get("cinnamon", false)) != bool(m._order["cinnamon"]):
			m.sprinkle()
		elif m._shake <= 0.0:
			m.serve()
	elif m is WhackAMole:
		for i in WhackAMole.HOLES:
			if m._rise[i] > 0.75 and m._dizzy[i] < 0.0 and m._up[i] > 0.0 and m._blow >= 1.0:
				m.whack(i)
				break
	elif m is WheelOfFortune and m.choice == "" and Engine.get_process_frames() % 50 == 0:
		m.pick("Blau")
	elif m is RingToss and not m.throwing:
		_drag(Vector2((_neck(m).x - m.aim.at.x) * minf(1.0, delta * 6.0) / m.aim.per_px, 0))
	elif m is AimBooth and not m.throwing:
		_drag((_booth_goal(m) - m.middle - m.aim.at) * minf(1.0, delta * 9.0) / m.aim.per_px)
	elif m is CraneGame and m.state == "move":
		var to := _crane_goal(m)
		if to != Vector2.INF:
			m.target = to
	elif m is CarWash and m.window_open() and Engine.get_process_frames() % 16 == 0:
		m.choose(m.current_step())
	elif m is PhotoGame and not m._busy:
		_photo(m, delta)
	elif m is DuckFeedingGame:
		_ducks(m)
	elif m is Cinema and m.watching:
		if m.film_t > 14.0 and m.popcorn <= 0.0:
			m._popcorn()
		if m.honks < [16.5, 34.0, 53.0].filter(func(t: float) -> bool: return m.film_t > t).size():
			m.act()
	elif m is BottleHuntGame and Engine.get_process_frames() % 6 == 0:
		_bottles(m)
	elif m is SandDigGame and m.state == "play" and not m.actor.is_moving() and Engine.get_process_frames() % 70 == 0:
		_treasure(m)
	elif m is ShellGame and m.state == "pick" and m.t > 0.6:
		m._pick(m.slots.find(m.nut_cup))
	elif m is TicTacToeGame and m.turn == 1 and not m._over and Engine.get_process_frames() % 40 == 0:
		m._player_move(TicTacToeGame.minimax(m.board.duplicate(), 1)[1])
	elif m is BouleGame and m.turn == "player":
		_drag(Vector2(-m.aim.at.x * minf(1.0, delta * 5.0) / m.aim.per_px, 0))
	elif m is FrisbeeGame and m.state == "aim" and not m.as_dog:
		_drag(Vector2((_balu(m) - m.aim.at.x) * minf(1.0, delta * 5.0) / m.aim.per_px, 0))
	elif m is MinigolfGame and m.state == "aim":
		_drag(Vector2((_golf_aim(m) - m.aim.at.x) * minf(1.0, delta * 6.0) / m.aim.per_px, 0))
	elif m is BurgCrystal:
		_crystal(m, delta)
	elif m is BurgBet and m.active and Engine.get_process_frames() % 45 == 0:
		if m.state == "pick":
			m.choose("till")
		elif m.state == "stake":
			m.bet(200)


## A finger drags by so many canvas pixels (right, up).
static func _drag(d: Vector2) -> void:
	if d.length() < 0.5:
		return
	var ev := InputEventScreenDrag.new()
	ev.relative = Vector2(d.x, -d.y)
	ev.position = Vector2(300, 400)
	Input.parse_input_event(ev)


## Lift the lance while its tip is below the next ring.
static func _rings(m: BurgRings) -> bool:
	var i := m.next_ring()
	if i < 0:
		return false
	var ring: Node3D = m.rings[i].get_node_or_null("Ring")
	if ring == null:
		return m.holding
	return m._tip.y + m.pitch_v * BurgHorseGame.LANCE * 0.2 < ring.global_position.y


## Keep the tip on the middle of the shield.
static func _joust(m: BurgJoust) -> bool:
	return m.state == "run" and m.pitch + m.pitch_v * 0.2 < 0.0


## Draw, wait until the arm is calm and the ring lies on the gold, let go.
static func _archery(m: BurgArchery) -> bool:
	if m.state != "aim":
		return false
	return m.draw < 0.995 or (m.point_at() + Vector2(m.wind, 0)).length() > 0.05


## Pull when the drummer's mallet comes down.
static func _tug(m: BurgTug) -> bool:
	return m.state == "pull" and not m.pulled and m.t >= m.beat_at - 0.02 and m.t < m.beat_at + 0.15


## Roll, keep the fours and better, roll the others again.
static func _dice(m: BurgDice) -> bool:
	if m.state == "keep":
		for i in 3:
			if m.mine[i].value >= 4 and not m.mine[i].keep and m.mine[i].t >= 1.0:
				m.toggle(i)
				return false
		return _every(m, 0.9)
	return m.state == "roll" and _every(m, 0.7)


## A press of a tenth of a second every `secs` seconds.
static func _every(m: Minigame, secs: float) -> bool:
	var t := fmod(Engine.get_process_frames() / 30.0 + m.session * 0.37, secs)
	return t > secs - 0.12


## Press the gems in the order the ball showed.
static func _crystal(m: BurgCrystal, _delta: float) -> void:
	if m.state == "input" and Engine.get_process_frames() % 14 == 0:
		m.press_color(m.row[m.typed])


## The turn (degrees) whose way leads closest past the cup, and how long that way is.
static func _golf_best(m: MinigolfGame) -> Vector2:
	var key := "%s %d %d" % [m.ball.p, m.hole, m.session]
	if _golf_key == key:
		return _golf_found
	_golf_key = key
	var best := INF
	for k in range(-140, 141):
		var a := k * 0.25
		var path := m.sim.trace(m.ball.p, Vector2.RIGHT.rotated(m.facing + deg_to_rad(a)), MinigolfGame.LONGEST - 1.0, MinigolfGame.BALL_R)
		var gone := 0.0
		for i in range(1, path.size()):
			var q := Geometry2D.get_closest_point_to_segment(m.cup_world, path[i - 1], path[i])
			var d := q.distance_to(m.cup_world) + 0.02 * gone + 0.0005 * absf(a)
			if d < best:
				best = d
				_golf_found = Vector2(a, gone + q.distance_to(path[i - 1]))
			gone += path[i].distance_to(path[i - 1])
	return _golf_found


static var _golf_key := ""
static var _golf_found := Vector2.ZERO


static func _golf_aim(m: MinigolfGame) -> float:
	return _golf_best(m).x


## Hold until the ring is a little behind the cup.
static func _golf(m: MinigolfGame) -> bool:
	if m.state != "aim" or absf(m.aim.at.x - _golf_aim(m)) > 0.25:
		return m.holding
	var want := _golf_best(m).y + 0.6
	return m.held < 0.15 or m.reach() < want


## Balu's side of the meadow (degrees).
static func _balu(m: FrisbeeGame) -> float:
	var v: Vector3 = m._spot - m.thrower.global_position
	return rad_to_deg(atan2(v.z, v.x))


## Peggy and the landmark into the middle, as close as both allow.
static func _photo(m: PhotoGame, delta: float) -> void:
	var mark: Vector3 = m.landmark["pos"]
	var mid := (m.tourist.global_position + Vector3(0, 0.95, 0)).lerp(Vector3(mark.x, m.tourist.global_position.y + 1.4, mark.z), 0.45)
	var v := mid - m.eye
	var want := Vector2(wrapf(m.facing - atan2(v.x, v.z), -PI, PI), atan2(v.y, Vector2(v.x, v.z).length()))
	_drag((want - m.aim.at) * minf(1.0, delta * 3.0) / m.aim.per_px)


## Bread to a hungry duck that is closer to it than the goose.
static func _ducks(m: DuckFeedingGame) -> void:
	if m._cooldown > 0.0 or m.hungry.is_empty():
		return
	var goose: Actor = null
	for a in m.world.actors:
		if a.species == "goose":
			goose = a
	var best: Actor = null
	for d in m.hungry:
		if d.distance_to(m.pier_end) < 11.0 and (goose == null or goose.distance_to(d.global_position) > 1.5) and (best == null or d.distance_to(m.pier_end) < best.distance_to(m.pier_end)):
			best = d
	if best:
		m.target = best.global_position + Vector3(sin(best.yaw), 0, cos(best.yaw)) * 0.4
		m._throw()


## Where the magnet should go: over the nearest wreck, or over the stack.
static func _crane_goal(m: CraneGame) -> Vector2:
	if not m.held.is_empty():
		return m._top_middle()
	var best := Vector2.INF
	for w: Dictionary in m.wrecks:
		if not w["stacked"] and not w.get("falls", false) and (w["pos"] as Vector2).distance_to(m.at()) < best.distance_to(m.at()):
			best = w["pos"]
	return best


## Press when it hangs still over the right place.
static func _crane(m: CraneGame) -> bool:
	var to := _crane_goal(m)
	return m.state == "move" and to != Vector2.INF and m.at().distance_to(to) < 0.28 and m._sway_v.length() < 0.6 and not m.holding


## Hold until shortly before the mark, then squirt.
static func _fuel(m: FuelGame) -> bool:
	if m.state not in ["wait", "fill"]:
		return false
	var missing: float = m.target - m.amount
	var next := FuelGame.fill_rate(m.held_time)
	if missing < 3.0:
		return false
	if m.holding:
		return missing > next * 0.1 + (90.0 if next > 300.0 else 0.0)
	return Engine.get_process_frames() % 4 == 0


## What to aim at in a throwing booth (x, y in the booth).
static func _booth_goal(m: AimBooth) -> Vector2:
	if m is CanThrow:      # low between the cans that still stand
		var up := range(6).filter(func(i: int) -> bool: return not m._down[i])
		if up.size() == 6:
			return m.can_xy(1) + Vector2(0.1, CanThrow.CAN_H * 0.36)
		if up.is_empty():
			return m.middle
		var p: Vector3 = m.local(m.cans[up[0]].global_position)
		return Vector2(p.x, p.y)
	if m is BalloonDarts:
		var best := Vector2.INF
		for b: Node3D in m.balloons:
			if b.visible:
				var q: Vector2 = m.balloon_xy(b, BalloonDarts.FLIGHT + 0.06) - Vector2(0, 0.0)
				if absf(q.x) < 1.6 and q.distance_to(m.aim_xy()) < best.distance_to(m.aim_xy()):
					best = q
		return best if best != Vector2.INF else m.middle
	return m.middle


## The next free neck, from the front to the back (in the booth).
static func _neck(m: RingToss) -> Vector3:
	var order := [2, 7, 12, 11, 13, 6, 8, 1, 3]
	for i: int in order:
		if not m._ringed[i]:
			return m.local(m.bottles[i])
	return Vector3.ZERO


## On the machines: under the ball, under the lowest meteor, to the cherry.
static func _arcade(m: ArcadeGame, delta: float) -> void:
	if m is BricksMachine:
		_drag(Vector2(clampf((m.ball.x + sin(m._t * 1.7) * 9.0 - 120.0) / 103.0 - m.aim.at.x, -delta * 3.0, delta * 3.0), 0) / m.aim.per_px)
	elif m is AstroMachine:
		var goal := 120.0
		var low := -1.0
		for r: Dictionary in m.rocks:
			var p: Vector2 = r["pos"]
			if p.y > low and p.y < 158.0:
				low = p.y
				goal = p.x + (r["vel"] as Vector2).x * (160.0 - p.y) / 260.0
		_drag(Vector2(clampf((goal - 120.0) / 112.0 - m.aim.at.x, -delta * 3.0, delta * 3.0), 0) / m.aim.per_px)
	elif m is SnakeMachine and m._turns.is_empty():
		var best := ""
		var least := 1e9
		for w: Array in [["left", Vector2i(-1, 0)], ["right", Vector2i(1, 0)], ["up", Vector2i(0, -1)], ["down", Vector2i(0, 1)]]:
			var way: Vector2i = w[1]
			if way == -m.dir or m._blocked(m.body[0] + way):
				continue
			var d := Vector2(m.body[0] + way - m.food).abs()
			var free := 0      # not into a dead end
			for q: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				free += int(not m._blocked(m.body[0] + way + q))
			var cost := d.x + d.y + (0.0 if way == m.dir else 0.4) + (50.0 if free < 2 else 0.0)
			if cost < least:
				least = cost
				best = w[0]
		if best != "" and best != {Vector2i(-1, 0): "left", Vector2i(1, 0): "right", Vector2i(0, -1): "up", Vector2i(0, 1): "down"}[m.dir]:
			m.turned(best)


## At the wheel (or the pedals): full speed towards a place, easing off in a sharp turn.
static func _drive(_m: Minigame, car: Car, to: Vector2) -> void:
	var f := car.forward2()
	var v := to - car.pos2()
	var off := atan2(f.x * v.y - f.y * v.x, f.dot(v))
	for a: Array in [["move_forward", 1.0 if absf(off) < 1.3 else 0.4], ["move_right", clampf(off * 2.0, 0.0, 1.0)], ["move_left", clampf(-off * 2.0, 0.0, 1.0)]]:
		if float(a[1]) > 0.05:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


## To the next bottle, with four of them to the machine.
static func _bottles(m: BottleHuntGame) -> void:
	var a := m.actor
	var bag: int = a.inventory.get("empty_bottle", 0)
	var next: Node3D = null
	for v: Variant in m.spawned:
		if is_instance_valid(v) and (next == null or a.distance_to((v as Node3D).global_position) < a.distance_to(next.global_position)):
			next = v
	if bag >= 4 or next == null:
		if a.distance_to(m.world.bottle_machine) < 1.2:
			m.world.return_bottles(a)
		elif not a.is_moving():
			a.go_to(m.world.bottle_machine, true)
	elif a.distance_to(next.global_position) < 1.2:
		(next as Bottle).interact(a)
	elif not a.is_moving():
		a.go_to(next.global_position, true)


## Digs where one stands; then on to a place that all pennants allow, best beside a red one.
static func _treasure(m: SandDigGame) -> void:
	var here := m.cell_at(m.actor.global_position)
	var best := Vector2i(-1, -1)
	var best_s := INF
	for x in SandDigGame.COLS:
		for y in SandDigGame.ROWS:
			var c := Vector2i(x, y)
			if m.dug.has(c):
				continue
			var s := 0.1 * Vector2(c - here).length()
			for h: Vector2i in m.heat:
				var d := maxi(absi(h.x - x), absi(h.y - y))
				s += 100.0 if d < int(m.heat[h]) else (0.0 if d == int(m.heat[h]) else 1.0)
			if s < best_s:
				best_s = s
				best = c
	if best == here:
		m.dig()
	elif best.x >= 0:
		m.actor.go_to(m.cell_center(best), true)


static func hands_off() -> void:
	for a: String in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(a)
