extends Scenario
## Holiday photo for Peggy: look around, zoom, wait for her smile, three photos, the print that says what was good.


func test_look_zoom_and_shoot() -> void:
	var m := await in_minigame("photo") as PhotoGame
	var a0 := m.aim.at.x
	await drag(Vector2(-150, 0))
	check(m.aim.at.x < a0 - 0.1, "dragging turns the camera")
	await hold("move_right", 0.6)
	var f0 := m.fov
	check(await click_button("+"), "zoom button +")
	check(m.fov < f0, "+ zooms in")
	await shot("photo_finder")
	await press("interact")
	check_eq(m.shots, 1, "one photo taken")
	check(m._busy and is_instance_valid(m._print), "the print is shown")
	await shot("photo_print", {}, ["Auslösen", "+", "−"] as Array[String])
	await press("interact")
	check_eq(m.shots, 1, "no second photo while busy")


## Peggy whole, big enough, the landmark on it and a smile: perfect after one shot. She is seen smiling.
func test_perfect_photo() -> void:
	var m := await in_minigame("photo") as PhotoGame
	check(await play_game(m, 60.0, func() -> bool: return m.shots == 1), "a moment when everything is right comes")
	check(m.best >= 90, "worth %d points" % m.best)
	check(m.smile and player().visible == false, "Peggy beams")
	await play_game(m, 10.0)
	check(result.get("won", false) and GameState.stat("perfect_photos") == 1, "a perfect photo")


## Pressed at any moment: what is missing is said on the print; three photos end the game.
func test_three_photos_end_the_game() -> void:
	var m := await in_minigame("photo") as PhotoGame
	m.aim.at = Vector2(0.8, 0.4)       # past Peggy
	await frames(2)
	check(not m.judge()[0][1] and not m.judge()[3][1], "Peggy is not on it")
	var money := GameState.money
	result = await play_until_done(m, func() -> void:
		m.aim.at = Vector2(0.8, 0.4)
		if not m._busy:
			m.press_down()
			m.let_up(), 60.0)
	check(not m.active and m.shots == 3, "game over after three photos")
	check(GameState.money - money == 100, "1 € for bad ones (got %d ct)" % (GameState.money - money))
	check(result.has("won") and not result["won"], "result reported")


## Regression: shots were not reset, so a second game with Peggy could never end.
func test_play_twice() -> void:
	for round in 2:
		var m := await in_minigame("photo") as PhotoGame
		check_eq(m.shots, 0, "round %d starts with no photos" % round)
		await play_until_done(m, func() -> void:
			if not m._busy:
				m.press_down()
				m.let_up(), 60.0)
		check(not m.active, "round %d ends" % round)
		UI.close_dialog("")
