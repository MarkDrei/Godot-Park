extends Scenario
## Pfandjagd: free roaming, bottles to pick up, return at the machine (25 ct each),
## time limit, "Beenden" button, Esc opens the pause menu instead of quitting.


func _hunt() -> BottleHuntGame:
	var m := await in_minigame("bottles") as BottleHuntGame
	return m


func test_collect_and_return_bottles() -> void:
	var m := await _hunt()
	check_eq(m.spawned.size(), BottleHuntGame.COUNT, "bottles spawned")
	check(game.player.input_enabled, "player walks freely")
	var collected := 0
	for v: Variant in m.spawned.slice(0, 3):
		if not is_instance_valid(v):
			continue   # picked up already (the nearest bottle is taken, maybe one further down the list)
		var b: Node3D = v
		check(await walk_to(b.global_position, 120.0, true, 1.0), "walked to a bottle")
		player().face(b.global_position, true)
		await wait(0.3)
		check(prompt() == "Pfandflasche aufheben", "bottle prompt (got '%s')" % prompt())
		await press("interact")
		collected += 1
	check_eq(player().inventory.get("empty_bottle", 0), collected, "bottles in the bag")
	var money := GameState.money
	check(await walk_to(world.bottle_machine, 120.0, true, 1.2), "walked to the machine")
	await wait(0.3)
	check(prompt().begins_with("Pfandflaschen einwerfen"), "machine prompt (got '%s')" % prompt())
	await press("interact")
	check_eq(GameState.money - money, 25 * collected, "25 ct per bottle")
	check_eq(m.start_returned + collected, GameState.stat("bottles"), "returned bottles counted")


## Most bottles stand by benches; every one that is brought back is followed by another; the ring before the machine
## lies there only with bottles in the bag.
func test_bottles_by_benches_and_more_of_them() -> void:
	var m := await _hunt()
	var by := 0
	for b: Node3D in m.spawned:
		for s in world.seats:
			if s.kind in ["bench", "table"] and s.approach_point().distance_to(b.global_position) < 2.4:
				by += 1
				break
	check(by >= BottleHuntGame.BY_BENCHES - 1, "by the benches (%d)" % by)
	check(not m._ring.visible, "nothing to bring yet")
	(m.spawned[0] as Bottle).interact(player())
	(m.spawned[1] as Bottle).interact(player())
	await wait(0.1)
	check(m._ring.visible and m._ring.global_position.distance_to(world.bottle_machine) < 1.0, "the ring before the machine")
	await shot("bottles_ring")
	world.return_bottles(player())
	await wait(0.1)
	check(not m._ring.visible, "all are in the machine")
	var there := m.spawned.filter(func(v: Variant) -> bool: return is_instance_valid(v)).size()
	check(there == BottleHuntGame.COUNT, "as many as before (%d)" % there)


## By the machine the camera stays out of the kiosk beside it.
func test_camera_stays_out_of_the_kiosk() -> void:
	await reset("jens")
	var kiosk := ParkLayout.place("kiosk")
	var court := ParkLayout.place("food_court")
	var cam := game.camera as CameraRig
	check(world.map.roof_at(kiosk) > 2.0, "the kiosk has a roof")
	for off: Vector2 in [Vector2(0, -3.4), Vector2(3.4, -2.0), Vector2(-3.6, 0.5), Vector2(0.5, 3.2)]:
		var p := kiosk + off
		await put_player(Vector3(p.x, world.map.walk_height(p.x, p.y), p.y))
		cam.yaw = atan2(-off.x, -off.y)       # looks away from the kiosk: it stands between
		cam.manual_timer = 5.0
		await wait(0.8)
		var c := cam.global_position
		var inside := ParkMap.in_rect(Vector2(c.x, c.z), kiosk, Vector2(4.1, 3.1), -(court - kiosk).angle_to(Vector2(0, 1)))
		check(not inside or c.y > 3.6, "from %s the camera is outside (%s)" % [off, c])


func test_esc_pauses_instead_of_quitting() -> void:
	var m := await _hunt()
	await press("pause")
	check(m.active, "game keeps running")
	check(UI._modal == "pause", "pause menu open")
	await click_button("Weiterspielen")


func test_beenden_button_and_timeout() -> void:
	var m := await _hunt()
	check(await click_button("Beenden"), "Beenden button")
	check(not m.active, "ended")
	UI.close_dialog("")
	m = await _hunt()
	m.time_left = 1.0
	check(await wait_until(func() -> bool: return not m.active, 5.0), "ends when time is up")
	check(dialog_text().contains("Zeit um"), "result dialog")
