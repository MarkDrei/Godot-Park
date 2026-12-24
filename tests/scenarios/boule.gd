extends Scenario
## Boule with Monsieur Jacques: reaching the game, aiming, throwing, camera, full game.


func _boule() -> BouleGame:
	return Gameplay.minigames["boule"] as BouleGame


## Reach: walk to the boule court and start the game with "Aktion" at the start spot.
func test_reach_by_walking_to_the_court() -> void:
	present("jacques")
	var spot := minigame_spot("boule")
	check(await walk_to(spot, 180.0), "walked to the boule court")
	await wait(0.4)
	check(prompt().contains("Boule"), "prompt offers boule (got '%s')" % prompt())
	await press("interact")
	await wait(0.5)
	check(_boule().active, "Aktion at the court starts boule")


## Reach: talk to Jacques and pick "Spielen: Boule …" in the dialog.
func test_reach_by_talking_to_jacques() -> void:
	var jacques := present("jacques")
	jacques.brain.suspend()
	await next_to("jacques")
	await press("talk")   # he stands at the boule spot: "Aktion" would start the game itself
	await wait(0.3)
	check(UI.is_dialog_open(), "talking opens a dialog")
	check(await choose("Boule"), "dialog offers boule (options %s)" % str(dialog_options()))
	await wait(0.5)
	check(_boule().active, "choosing starts boule")


func _turn() -> BouleGame:
	var m := await in_minigame("boule") as BouleGame
	check(await wait_until(func() -> bool: return m.turn == "player", 20.0), "player's turn comes")
	return m


func test_aim_by_dragging_and_keys() -> void:
	var m := await _turn()
	var a0 := m.aim.at.x
	await drag(Vector2(-120, 0))
	check(m.aim.at.x < a0 - 3.0, "dragging left turns left (%.1f -> %.1f)" % [a0, m.aim.at.x])
	await hold("move_right", 10.0)
	check(m.aim.at.x <= 22.0 and m.aim.at.x > 20.0, "the right key turns right, up to a limit (%.1f)" % m.aim.at.x)


## The boule comes to rest at the ring, give or take a hand's breadth.
func test_boule_stops_at_the_ring() -> void:
	var m := await _turn()
	m.jack.p.y += 1.5 if m.jack.p.y < m.court_c.y else -1.5     # out of the way
	m.press_down()
	await frames(1)
	m.let_up()
	check(m.player_left == BouleGame.BALLS and m.turn == "player", "a tap throws nothing")
	_action("interact", true)
	await wait_until(func() -> bool: return m.held > 0.6 and m._ring.visible, 5.0)
	await shot("boule_hold", {"jack": Vector3(m.jack.p.x, m.court_y, m.jack.p.y)})
	_action("interact", false)
	await wait_until(func() -> bool: return m.turn == "wait", 1.0)
	var ring := m.ring_at()
	check(m.player_left == BouleGame.BALLS - 1 and m._main.disabled, "one boule used, the button waits")
	check(await wait_until(func() -> bool: return m.flying.is_empty() and m.sim.resting(), 10.0), "it rolls and stops")
	check(m._last.p.distance_to(ring) < 0.3, "at the ring (%.2f m off)" % m._last.p.distance_to(ring))


## Passers-by do not walk through the picture; afterwards they are there again.
func test_court_is_kept_clear() -> void:
	var lena := hold_npc("lena")
	var m := await _turn()
	lena.teleport(Vector3(m.jack.p.x, m.court_y, m.jack.p.y))
	await wait(0.6)
	check(not lena.visible, "nobody stands on the jack")
	check(m.host().visible, "Jacques is there")
	m.quit()
	await frames(2)
	check(lena.visible, "Lena is back")


## Somebody who looks at the ring gets close to the jack and usually wins; the result pays.
func test_full_game() -> void:
	var m := await in_minigame("boule") as BouleGame
	var money := GameState.money
	check(await play_game(m, 240.0, func() -> bool: return m.turn == "done"), "six boules are thrown")
	check(m.closest("player") < 0.8, "close to the jack (%.2f m)" % m.closest("player"))
	await shot("boule_end")
	await play_game(m, 5.0)
	check(UI.is_dialog_open(), "result dialog shown")
	check((GameState.money > money) == bool(result.get("won", false)), "a win pays money")
	UI.close_dialog("")
	check(game.player.input_enabled, "player input back after the game")


func test_quit_with_pause() -> void:
	var m := await in_minigame("boule")
	await press("pause")
	check(not m.active, "Esc ends the game")
	check(not UI.is_dialog_open(), "without a dialog")
	check(game.player.input_enabled, "player can walk again")
