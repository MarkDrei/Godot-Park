extends Scenario
## Futterchaos at the pier: bread flies where one taps, the hungry ducks have a bubble with bread, the goose
## steals, time runs out, result.


func _ducks() -> DuckFeedingGame:
	return await in_minigame("ducks") as DuckFeedingGame


func test_tap_throws_there() -> void:
	var m := await _ducks()
	check(m.hungry.size() == 3 and m.hud.bubbles.list.size() == 3, "three hungry ducks think of bread")
	await shot("ducks_bubbles")
	var landed := [Vector3.INF]
	world.child_entered_tree.connect(func(n: Node) -> void:
		if n is Projectile:
			(n as Projectile).landed_at.connect(func(p: Vector3) -> void: landed[0] = p))
	var at := m.pier_end + Vector3(1.5, 0, -4.0)
	at.y = ParkLayout.WATER_Y
	await click_at(game.camera.unproject_position(at))
	check(await wait_until(func() -> bool: return landed[0] != Vector3.INF, 2.0), "a piece of bread lands")
	check(Vector2(landed[0].x - at.x, landed[0].z - at.z).length() < 0.6, "where the tap was (%.2f m off)" % Vector2(landed[0].x - at.x, landed[0].z - at.z).length())
	var t0 := m.target
	await hold("move_left", 0.5)
	check(m.target.x < t0.x - 1.0 and m._marker.visible, "the arrow keys move a ring")


func test_feeding_hungry_ducks_scores() -> void:
	var m := await _ducks()
	check(await play_game(m, 50.0, func() -> bool: return m.score >= 2), "two hungry ducks fed (%d)" % m.score)


func test_goose_takes_one_away() -> void:
	var m := await _ducks()
	m.score = 3
	var goose := world.find_actor("gustav")
	check(goose != null, "Gustav is there")
	m._on_eaten(goose, player())
	check_eq(m.score, 2, "what the goose gets costs one")


func test_time_runs_out() -> void:
	var m := await _ducks()
	m.time_left = 1.0
	m.score = 9
	var money := GameState.money
	check(await wait_until(func() -> bool: return not m.active, 5.0), "game ends when time is up")
	check_eq(GameState.stat("duck_game_best"), 9, "best score saved")
	check_eq(GameState.money - money, 180, "20 ct per duck")
	check(dialog_text().contains("9 hungrige Enten"), "result dialog")


func test_bread_inventory_untouched() -> void:
	player().add_item("bread", 2)
	var m := await _ducks()
	for i in 3:
		await press("interact")
		await wait(0.6)
	m.quit()
	check_eq(player().inventory.get("bread", 0), 2, "own bread untouched by the game")
