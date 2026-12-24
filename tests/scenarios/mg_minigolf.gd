extends Scenario
## Minigolf: aiming by dragging and with keys, holding for the strength, the ring where the ball stops, the cup, the
## windmill's sails, the water; a whole round played by somebody who looks at the ring; result and money.


func _golf() -> MinigolfGame:
	var m := await in_minigame("minigolf") as MinigolfGame
	await wait_until(func() -> bool: return m.state == "aim", 5.0)
	return m


func test_aim_by_dragging_and_keys() -> void:
	var m := await _golf()
	var a0 := m.aim.at.x
	await drag(Vector2(-100, 0))
	check(m.aim.at.x < a0 - 5.0, "dragging left turns left (%.1f -> %.1f)" % [a0, m.aim.at.x])
	var a1 := m.aim.at.x
	await hold("move_right", 0.6)
	check(m.aim.at.x > a1 + 3.0, "the right key turns right")


## The ball stops where the ring was when the button came up.
func test_ball_stops_at_the_ring() -> void:
	var m := await _golf()
	m.aim.at.x = 0.0
	_action("interact", true)
	await wait_until(func() -> bool: return m.reach() > 3.0 and m._ring.visible, 5.0)
	await shot("minigolf_hold", {"ring": m._ring.global_position})
	_action("interact", false)
	await wait_until(func() -> bool: return m.state == "stroke", 1.0)
	var ring := m._ring.global_position
	check(await wait_until(func() -> bool: return m.state == "rolling", 2.0) and m.strokes == 1, "the stroke")
	check(await wait_until(func() -> bool: return m.state != "rolling", 30.0), "the ball stops")
	check(Vector2(ring.x, ring.z).distance_to(m.ball.p) < 0.3, "at the ring (%.2f m off)" % Vector2(ring.x, ring.z).distance_to(m.ball.p))
	check(m.state == "aim" and not m._main.disabled, "next stroke")


func test_tap_does_not_count() -> void:
	var m := await _golf()
	m.press_down()
	await frames(1)
	m.let_up()
	await frames(2)
	check(m.strokes == 0 and m.state == "aim", "a tap is no stroke")


func test_hole_in_one_counts() -> void:
	var m := await _golf()
	m.strokes = 1  # start state: ball about to drop on the first stroke
	m._holed()
	check(GameState.is_unlocked("hole_in_one"), "Ass! unlocked")


## A slow ball drops, a fast one runs over the cup.
func test_cup_catches_slow_balls() -> void:
	var m := await _golf()
	m.aim.at.x = 0.0
	m.stroke(MinigolfGame.speed_for(11.0))
	await wait_until(func() -> bool: return m.ball.p.x > m.cup_world.x + 0.12 or m.state == "between", 10.0)
	check(m.state != "between", "too fast: over the cup")
	m._start_hole()
	await wait_until(func() -> bool: return m.state == "aim", 30.0)
	m.ball.p = m.cup_world - Vector2(2, 0)
	m._turn_to_ball(false)
	m.aim.at.x = 0.0
	m.stroke(MinigolfGame.speed_for(2.6))
	check(await wait_until(func() -> bool: return m.state == "between", 10.0), "a slow one drops")


## The sails stop the ball where they are seen, and leave gaps to pass.
func test_windmill_sails() -> void:
	var m := await _golf()
	m.hole = 2
	m._start_hole()
	var mill := GolfCourse.mill
	mill.set_process(false)
	for down: bool in [true, false]:
		mill.angle = 0.0 if down else PI / 4
		mill.rotation.x = mill.angle
		await wait_until(func() -> bool: return m.state == "aim", 5.0)
		m.ball.p = m.center + (GolfCourse.HOLES[2]["windmill"] as Vector2) + Vector2(-2, 0)
		m.aim.at.x = 0.0
		m.facing = 0.0
		m.stroke(MinigolfGame.speed_for(4.5))
		await wait_until(func() -> bool: return m.state in ["aim", "between"], 20.0)
		var beyond: float = m.ball.p.x - (m.center + (GolfCourse.HOLES[2]["windmill"] as Vector2)).x
		check(beyond < 0.0 if down else beyond > 0.0, "sail %s: the ball ends %.1f m beyond" % ["down" if down else "aside", beyond])
	mill.set_process(true)


func test_water_costs_a_stroke() -> void:
	var m := await _golf()
	m.hole = 5
	m._start_hole()
	await wait_until(func() -> bool: return m.state == "aim", 5.0)
	m.ball.p = m.center + Vector2(7.6, 4.5)
	m._safe = m.ball.p
	m.facing = 0.35
	m.aim.at.x = 0.0
	m.stroke(MinigolfGame.speed_for(5.0))
	check(await wait_until(func() -> bool: return m.state == "aim" and m.strokes == 2, 10.0), "in the water: two strokes (%d)" % m.strokes)
	check(m.ball.p.distance_to(m._safe) < 0.01, "back where it was")


func test_full_round() -> void:
	var m := await _golf()
	check(await play_game(m, 900.0), "round over")
	check_eq(m.hole_scores.size(), 6, "six holes played")
	check(m.total <= 16, "somebody who looks at the ring plays about par (%d, %s)" % [m.total, str(m.hole_scores)])
	check(dialog_text().contains("Runde beendet"), "result dialog")
	check(player().puppet.is_empty() and player().visible, "the player walks again")


func test_under_par_pays_and_unlocks_pro() -> void:
	var m := await _golf()
	m.total = 12  # start state: last hole done with 12 strokes
	var money := GameState.money
	m._finish()
	check(GameState.is_unlocked("minigolf_pro"), "Minigolf-Profi")
	check(GameState.money - money >= 400 + 200, "4 under par: 4 € + 2 € bonus")
