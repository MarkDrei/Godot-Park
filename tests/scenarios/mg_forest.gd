extends Scenario
## The Nordwald minigames with real input: axe throwing and wood chopping with Holger,
## the switchman game with Thrain; reaching them at their spots.


## Throwing a little before the target swings to the chalk line hits it; the axes stay in it.
func test_axe_throw_full_game() -> void:
	var m: AxeThrowGame = await in_minigame("axes")
	check(m.active and m.hand.held.visible and not player().visible, "the axe in the hand, through the player's eyes")
	await shot("axes_aim", {"target": m.center})
	check(await play_game(m, 30.0, func() -> bool: return m.last_points > 0 and m.state == "stuck"), "the first throw hits")
	check(m.disc.get_child_count() > 0, "the axe swings with the target")
	await shot("axes_hit", {"target": m.center})
	check(await play_game(m, 60.0), "five throws")
	check(m.score >= AxeThrowGame.GOAL, "a good thrower makes %d points (%d)" % [AxeThrowGame.GOAL, m.score])
	check(result.get("won", false), "won")
	check(GameState.stat("axe_best") == m.score, "best score saved")
	check(Gameplay.minigames["axes"].goal_done(), "goal reached")
	check(m.disc.rotation == Vector3.ZERO and player().visible, "the target hangs still again, the player is back")


## Thrown while the target is far out, the axe goes into the wall on the line.
func test_axe_miss_scores_nothing() -> void:
	var m: AxeThrowGame = await in_minigame("axes")
	check_eq(m.points_for(Vector2(0.05, 0.0)), 10, "bull's eye")
	check_eq(m.points_for(Vector2(0.5, 0.0)), 4, "outer ring")
	check_eq(m.points_for(Vector2(0.9, 0.2)), 0, "off the disc")
	m.phase = 0.0
	m.throws_left = 1     # the widest swing
	await wait_until(func() -> bool: return m.swing_in(AxeThrowGame.FLIGHT) > 0.97, 20.0)
	await press("interact")
	check(await wait_until(func() -> bool: return m.state == "stuck", 5.0) and m.last_points == 0, "past the target")
	check(m.hud._hint_on, "the hint is back")
	m.quit()


## The duel: raising the axe as high as the log needs beats Holger; the halves pile up.
func test_chop_duel() -> void:
	var m: ChopGame = await in_minigame("chopping")
	check(await play_game(m, 10.0, func() -> bool: return m.splits == 3), "three logs")
	await shot("chopping", {"block": m.me.block, "player": head(player())})
	check(await play_game(m, 60.0), "30 seconds")
	check(m.splits > m.holger_splits, "beats Holger with good strokes (%d vs %d)" % [m.splits, m.holger_splits])
	check(m.me.pile.visible_instance_count >= m.splits * 2 - 4, "the halves lie on the pile (%d)" % m.me.pile.visible_instance_count)
	check(result.get("won", false), "won")
	check(player().has_item("log"), "takes some firewood home")
	check(player().puppet.is_empty() and not player().custom_motion, "themselves again")


## A blow from low down sticks in the log, the next one finishes it; a tap does nothing.
func test_chop_weak_blow() -> void:
	var m: ChopGame = await in_minigame("chopping")
	m.me.left = 0.9
	m.press_down()
	await frames(1)
	m.let_up()
	await wait(0.3)
	check(m.splits == 0 and m.me.left == 0.9, "a tap does not chop")
	for k in 2:
		_action("interact", true)
		await wait_until(func() -> bool: return m.me.lift > 0.5, 2.0)
		_action("interact", false)
		await wait(0.3)
		if k == 0:
			check(m.splits == 0 and m.me.left < 0.5, "stuck in the crack (%.2f left)" % m.me.left)
	check_eq(m.splits, 1, "the second blow splits it")
	m.quit()


func test_switchman() -> void:
	var m: SwitchGame = await in_minigame("switch")
	check(await play_game(m, 10.0, func() -> bool: return m.correct >= 1), "the first cart arrives")
	await shot("switch", {"junction": m.junction, "player": head(player())})
	check(await play_game(m, 400.0), "the shift ends")
	check(m.mistakes == 0 and m.correct >= 15, "every cart on the right track (%d)" % m.correct)
	check(result.get("won", false), "won")
	check(GameState.stat("switch_best") >= 15, "enough for Thrain's job")


## Left and right set the switch directly; carts on the wrong track end the shift.
func test_switch_mistakes_end_shift() -> void:
	var m: SwitchGame = await in_minigame("switch")
	await press("move_left")
	check(not m.switch_right, "left key")
	await press("move_right")
	check(m.switch_right, "right key")
	check(await play_game_wrong(m), "it ends")
	check_eq(m.mistakes, SwitchGame.MISTAKES, "three wrong carts end the shift")
	check(not result.get("won", true), "lost")


func play_game_wrong(m: SwitchGame) -> bool:
	result = await play_until_done(m, func() -> void:
		var c := m.next_cart()
		if not c.is_empty():
			m.set_switch(not SwitchGame.wants_right(c["kind"])), 200.0)
	return not m.active


## The game spots: walk up and start with Action.
func test_reach_forest_games() -> void:
	GameState.money = 500
	for id: String in ["axes", "chopping", "switch"]:
		var m: Minigame = Gameplay.minigames[id]
		var h := m.host()
		h.inside = false
		h.visible = true
		h.brain.suspend()
		var spot := minigame_spot(id)
		check(spot != Vector3.INF, "%s has a start spot" % id)
		await put_player(spot)
		await wait(0.3)
		check(prompt() != "" and not prompt().contains("nicht da"), "%s prompt (%s)" % [id, prompt()])
		await press("interact")
		await wait(0.5)
		check(m.active, "%s starts" % id)
		m.quit()
		UI.close_dialog("")
		await wait(0.3)
	check_eq(GameState.money, 400, "axe throwing costs 1 €, the others nothing")
