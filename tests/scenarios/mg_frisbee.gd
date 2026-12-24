extends Scenario
## Frisbee with Balu: as a human aim, hold and throw, Balu runs and catches what he gets to in time; as Balu catch the
## disc yourself.


func test_throw_and_balu_catches() -> void:
	var m := await in_minigame("frisbee") as FrisbeeGame
	check_eq(m.state, "aim", "aiming")
	var a0 := m.aim.at.x
	await drag(Vector2(100, 0))
	check(m.aim.at.x > a0 + 3.0, "dragging right turns right")
	m.press_down()
	await frames(1)
	m.let_up()
	check(m.throws == 0 and m.state == "aim", "a tap throws nothing")
	check(await play_game(m, 20.0, func() -> bool: return m.state == "flying"), "the disc flies")
	check_eq(m.throws, 1, "one throw")
	check(await wait_until(func() -> bool: return m.dog.velocity.length() > 3.0, 2.0), "Balu runs after it")
	await shot("frisbee_flying")
	check(await play_game(m, 10.0, func() -> bool: return m.state == "result"), "it comes down")
	check(m.catches == 1 and m.last_metres > 8, "towards him and not too far: caught (%d m)" % m.last_metres)
	check(m.dog.item == "frisbee", "the disc is in his mouth")


## Far out on the side where Balu is not, he comes too late.
func test_too_far_away_from_balu() -> void:
	var m := await in_minigame("frisbee") as FrisbeeGame
	await wait_until(func() -> bool: return m.dog.global_position.distance_to(m._spot) < 0.3, 5.0)
	m.aim.at.x = -38.0 * signf(GamePlayers._balu(m))
	_action("interact", true)
	await wait_until(func() -> bool: return m.held > FrisbeeGame.PACE * 0.95, 5.0)
	check(not m.catchable(m.ring_at()), "he would not get there")
	_action("interact", false)
	check(await wait_until(func() -> bool: return m.state == "result", 10.0) and m.catches == 0, "it lands in the grass")
	check(m._pips[0] == GameHud.Pips.MISS and m.hud._hint_on, "a miss, and the hint is back")
	m.quit()


func test_five_throws_end_the_game() -> void:
	var m := await in_minigame("frisbee") as FrisbeeGame
	check(await play_game(m, 200.0), "the game ends")
	check_eq(m.throws, 5, "five throws")
	check(result.get("won", false), "somebody who looks at Balu wins (%d catches)" % m.catches)
	check_eq(GameState.stat("frisbee_catches"), m.catches, "catches saved")
	check(not m.dog.custom_motion and m.dog.item == "", "Balu is himself again")


func test_play_as_balu_and_catch() -> void:
	await reset("balu")
	present("lukas").brain.suspend()
	await next_to("lukas")
	await press("interact")
	await wait(0.2)
	check(await choose("Frisbee"), "Lukas offers frisbee to Balu (%s)" % str(dialog_options()))
	var m: FrisbeeGame = Gameplay.minigames["frisbee"]
	check(m.active and m.as_dog, "dog mode")
	check(game.player.input_enabled, "Balu can run")
	check(await wait_until(func() -> bool: return m.state == "flying", 10.0), "Lukas throws")
	await frames(2)
	check(m._ring.visible and m._ring.global_position.distance_to(m.land) < 0.6, "a ring lies where it comes down")
	player().go_to(m.land, true)
	check(await wait_until(func() -> bool: return m.state == "result", 10.0), "disc lands")
	check_eq(m.catches, 1, "Balu caught it")
	m.quit()
