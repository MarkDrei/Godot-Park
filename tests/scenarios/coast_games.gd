extends Scenario
## The Möwenbucht's games (doc/moewenbucht.md, phase 3), played as a player sees them (GamePlayers) and as somebody
## plays who gets it wrong: the pedal boat race, stone skipping, the lighthouse, the coin telescope, the sandcastle,
## volleyball, the gulls, the fishing contest.


func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, world.map.walk_height(p.x, p.y), p.y)


## Steers the player's boat towards p for a moment with real input (gas, left/right).
func _steer_to(p: Vector2, secs := 0.25) -> void:
	var b: Car = player().vehicle
	var f := b.forward2()
	var to := p - b.pos2()
	var alpha := atan2(f.x * to.y - f.y * to.x, f.dot(to))
	await drive(1.0 if absf(alpha) < 1.4 else 0.4, secs, clampf(alpha * 2.5, -1.0, 1.0))


## Ole's race: start at the boat rental, the countdown, then round the buoys 1, 2, 3 (the next one with the light
## pillar and a blinking lamp) and back through the finish.
func test_boat_race() -> void:
	Clock.set_time(11.0)
	await coast()
	var m: CoastBoatRace = Gameplay.minigames["coast_race"]
	var ole := hold_npc("ole", (world.coast.posts["boat_rental"] as Array)[0])
	await put_player(minigame_spot("coast_race"), ole.global_position)
	await wait(0.3)
	check(prompt().begins_with("Tretbootrennen"), "prompt at the boat rental (%s)" % prompt())
	GameState.money = 1000
	await press("interact")
	check(m.active and player().vehicle != null and player().vehicle.kind == "pedalo", "in a pedal boat at the start")
	check(await wait_until(func() -> bool: return m.countdown > 0.0 and m._cue.text == "3", 2.0), "the countdown shows 3")
	check(GameState.is_unlocked("cast_off") and not is_instance_valid(UI._achievement) and UI._achievement_queue.has("cast_off"),
		"„Leinen los!“ waits until the race is over (not over the countdown)")
	# Pedalling before the start does nothing (and once broke the paddle wheel: 0 / 0).
	await drive(1.0, 0.5, 0.4)
	check(m.boats[0].oars.all(func(o: Node3D) -> bool: return o.transform.is_finite()), "the paddle wheel is whole")
	check(await wait_until(func() -> bool: return m.countdown <= 0.0, 5.0), "and then goes")
	check(await wait_until(func() -> bool: return m._lamps[0].visible, 2.0) and not m._lamps[1].visible, "buoy 1 blinks")
	check(not UI.hud.left_panel.visible and not UI.hud.menu_buttons.visible, "only stick and pedals during the race")
	check(m.target == CoastBoatRace.BUOYS[0], "the light pillar stands on buoy 1")
	var others := [m.boats[1], m.boats[2]]
	var starts := others.map(func(o: Car) -> Vector2: return o.pos2())
	var seen := []
	var t := 0.0
	while m.active and t < 200.0:
		var n: int = m.next[m.boats[0]]
		if not seen.has(n):
			seen.append(n)
			if n < 3:
				check(m.target == CoastBoatRace.BUOYS[n], "the pillar moves to buoy %d" % (n + 1))
		await _steer_to(m.target)
		t += 0.25
	check(seen.size() == 4, "round all three buoys and into the finish (%s)" % str(seen))
	for i in 2:
		var o: Car = others[i]
		check(o.pos2().distance_to(starts[i]) > 30.0 or m.next.get(o, 0) > 0, "the other boat %d races too" % (i + 1))
	check(not m.active and dialog_text().contains("Platz"), "the result says the place (%s)" % dialog_text())
	check(GameState.stat("boat_races") >= 1, "counted")
	check(UI.hud.left_panel.visible and UI.hud.menu_buttons.visible, "the panels are back")
	check(await wait_until(func() -> bool: return is_instance_valid(UI._achievement), 2.0), "then the achievement shows")
	UI.close_dialog("")


## A buoy out of turn counts nothing: buoy 2 before buoy 1 leaves the player at buoy 1.
func test_boat_race_buoys_in_turn() -> void:
	Clock.set_time(11.0)
	await coast()
	var m: CoastBoatRace = Gameplay.minigames["coast_race"]
	hold_npc("ole", (world.coast.posts["boat_rental"] as Array)[0])
	m.try_start(player())
	await wait_until(func() -> bool: return m.countdown <= 0.0, 6.0)
	var me := m.boats[0]
	me.place(CoastBoatRace.BUOYS[1] + Vector2(3, 0), 0.0)
	await wait(0.5)
	check_eq(m.next[me], 0, "buoy 2 first: still on buoy 1")
	check(m.target == CoastBoatRace.BUOYS[0], "the pillar stays on buoy 1")
	check(m.pointer.text.begins_with("Boje 1") and absf(m.pointer.angle) > 1.5, "the arrow points back to buoy 1 (%s, %.1f)" % [m.pointer.text, m.pointer.angle])
	await shot("coast_race_buoys")
	m.quit()
	UI.close_dialog("")


## Stone skipping: held until the rings on the water reach far out, the stone skips just as often as there were rings; let
## go at once it was no throw; thrown steeply it plops in; the best counts.
func test_stone_skipping() -> void:
	await coast()
	var m: CoastSkipping = Gameplay.minigames["coast_skipping"]
	await put_player(minigame_spot("coast_skipping"))
	await wait(0.3)
	check(prompt() == "Steine flitschen", "prompt at the water's edge (%s)" % prompt())
	await press("interact")
	check(m.active and m.state == "aim", "a stone in the hand")
	check(CoastSkipping.skips_for(CoastSkipping.BEST) == CoastSkipping.MOST and CoastSkipping.skips_for(28.0) == 0 and CoastSkipping.skips_for(1.0) < 5,
		"flat skips, steep and too flat do not")
	# A mere tap throws nothing away.
	await frames(4)
	m.press_down()
	await frames(1)
	m.let_up()
	check_eq(m.throws, 0, "a tap is no throw")
	# 1: as many rings as possible.
	m.pace = 0.4
	m.press_down()
	check(await wait_until(func() -> bool: return m._rings[0].visible and not m._rings[1].visible, 3.0), "steep: one ring close by")
	check(await wait_until(func() -> bool: return m._rings.filter(func(r: MeshInstance3D) -> bool: return r.visible).size() >= 8, 8.0), "the flatter, the more rings")
	var rings := m._rings.filter(func(r: MeshInstance3D) -> bool: return r.visible).size()
	m.set_process(false)
	await shot("coast_skipping_rings")
	m.set_process(true)
	m.let_up()
	check(m.last >= rings - 1 and m.last <= rings + 1, "%d rings, %d skips" % [rings, m.last])
	check(await wait_until(func() -> bool: return m.state == "landed", 10.0), "the stone sinks")
	check(await wait_until(func() -> bool: return m.state == "aim", 4.0), "the next stone")
	# 2: let go at once, steep.
	m.press_down()
	check(await wait_until(func() -> bool: return m.held > CoastSkipping.TAP * m.pace, 2.0), "held for a moment")
	m.let_up()
	check_eq(m.last, 0, "too steep: it plops in")
	check(await wait_until(func() -> bool: return m.state == "aim", 6.0), "the last stone")
	m.pace = 1.0
	check(await play_game(m, 20.0), "three throws, the end")
	check(dialog_text().contains("Sprünge"), "the result names the best throw (%s)" % dialog_text())
	check(GameState.stat("skips_best") >= 7, "the best throw counted (%d)" % GameState.stat("skips_best"))
	check(player().visible and player().puppet.is_empty() and not player().custom_motion, "walking again")
	UI.close_dialog("")


## The lighthouse with Hinnerk: up to the gallery and once round, the view counted.
func test_lighthouse() -> void:
	Clock.set_time(11.0)
	await coast()
	var m: CoastLighthouse = Gameplay.minigames["coast_lighthouse"]
	hold_npc("hinnerk", (world.coast.posts["lighthouse"] as Array)[0])
	await put_player(minigame_spot("coast_lighthouse"))
	await wait(0.3)
	check(prompt().begins_with("Auf den Leuchtturm"), "prompt at the lighthouse (%s)" % prompt())
	GameState.money = 500
	await press("interact")
	check(m.active, "climbing")
	await wait(6.0)
	check(game.camera.global_position.y > CoastLayout.MOLE_Y + 15.0, "the view from the gallery (%.1f m)" % game.camera.global_position.y)
	await shot("coast_lighthouse_view")
	check(await wait_until(func() -> bool: return not m.active, 20.0), "down again")
	check(GameState.stat("lighthouse_view") == 1, "counted")
	UI.close_dialog("")


## The coin telescope on the pier head: a narrow round view near the seals, dragging turns it, what gets into the glass is
## named and counted, "Fertig" ends it.
func test_telescope() -> void:
	await coast()
	var m: CoastTelescope = Gameplay.minigames["coast_telescope"]
	await put_player(minigame_spot("coast_telescope"))
	await wait(0.3)
	check(prompt().begins_with("Durchs Münzfernrohr"), "prompt at the telescope (%s)" % prompt())
	var fov := game.camera.fov
	await press("interact")
	await frames(2)
	check(m.active and game.camera.fov < 20.0, "a narrow view (%.0f°)" % game.camera.fov)
	var yaw := m.yaw
	await drag(Vector2(-200, 0), 8)
	await frames(2)
	check(absf(angle_difference(m.yaw, yaw)) > 0.12, "dragging turns the telescope")
	await drag(Vector2(200, 0), 8)
	check(await play_game(m, 30.0, func() -> bool: return m.sights[0][3]), "the seals are found")
	await wait(0.4)
	check_eq(m._mask.words, "Robben auf der Sandbank", "and named")
	await shot("coast_telescope")
	check(await play_game(m, 38.0, func() -> bool: return m.sights.all(func(s: Array) -> bool: return s[3])), "all five sights in time")
	check(await click_button("Fertig"), "Fertig")
	check(not m.active and absf(game.camera.fov - fov) < 0.1, "the view is back")
	check(dialog_text().contains("Alles entdeckt"), "the result tells it (%s)" % dialog_text())
	UI.close_dialog("")


## Sandcastle with Opa Fietje: the bucket comes down where it is and the storey stays there; beside the one below it
## slides off and takes the top along; far beside it only sand is lost; the tide ends it and the storeys count.
func test_sandcastle() -> void:
	Clock.set_time(11.0)
	await coast()
	var m: CoastSandcastle = Gameplay.minigames["coast_sandcastle"]
	hold_npc("fietje", (world.coast.posts["sandcastles"] as Array)[0])
	await put_player(minigame_spot("coast_sandcastle"))
	await wait(0.3)
	check(prompt() == "Sandburg bauen", "prompt at the sandcastles (%s)" % prompt())
	await press("interact")
	check(m.active, "building")
	m.pace = 0.35
	check(await play_game(m, 30.0, func() -> bool: return m.storeys == 3 and m.state == "swing"), "three storeys, each when the bucket is over the last")
	check(m.tops.size() == 4 and absf(m.tops[3] - m.tops[2]) <= CoastSandcastle.HIT, "each stands where it came down")
	m.set_process(false)
	await shot("coast_sandcastle_tower")
	m.set_process(true)
	# Beside the last one: it slides off with the top.
	check(await wait_until(func() -> bool: return absf(m.beside()) > 0.22 and absf(m.beside()) < 0.33, 10.0), "the bucket hangs over the edge")
	m.press_down()
	m.let_up()
	await wait_until(func() -> bool: return m.state == "swing", 3.0)
	check_eq(m.storeys, 2, "it slides off and takes the top along")
	# Far beside it: only sand.
	check(await wait_until(func() -> bool: return absf(m.beside()) > 0.48, 10.0), "the bucket far beside the castle")
	m.press_down()
	m.let_up()
	await wait_until(func() -> bool: return m.state == "swing", 3.0)
	check_eq(m.storeys, 2, "far beside it nothing breaks")
	m.t = CoastSandcastle.DURATION - 0.1
	check(await wait_until(func() -> bool: return m.state == "done", 2.0), "the tide is there")
	check(m.tide.global_position.y > m.castle.y, "the water reaches the castle")
	check(await wait_until(func() -> bool: return not m.active, 6.0), "and ends it")
	check(dialog_text().contains("2 Stockwerke"), "the result counts the storeys (%s)" % dialog_text())
	UI.close_dialog("")


## Beachvolleyball against Piet: a ball played down at the arms goes back over the net (clean); a swing too early is one
## into the air; a ball nobody plays lands and is Piet's point; first to five.
func test_volleyball() -> void:
	Clock.set_time(14.0)
	await coast()
	var m: CoastVolleyball = Gameplay.minigames["coast_volleyball"]
	hold_npc("piet")
	await put_player(minigame_spot("coast_volleyball"))
	await wait(0.3)
	check(prompt() == "Beachvolleyball spielen", "prompt at the court (%s)" % prompt())
	await press("interact")
	check(m.active, "playing")
	m.pace = 0.5
	check(await wait_until(func() -> bool: return m.state == "in" and m.marker.visible, 5.0), "the ball comes, its ring shows where it lands")
	check(await wait_until(func() -> bool: return m._t / m._dur > 0.5 and m._ball_height(m._t) < CoastVolleyball.ARMS + 0.2, 6.0), "down at the arms")
	check(Vector2(player().global_position.x - m._to.x, player().global_position.z - m._to.z).length() < 0.8, "the player stands where it lands")
	m.press_down()
	m.let_up()
	check(m.state == "out" and m.clean, "played back cleanly")
	# Too early: into the air, and the arms are not ready again at once.
	check(await wait_until(func() -> bool: return m.state == "in" and m._t / m._dur > 0.42, 12.0), "the next ball high above")
	var points := m.me + m.piet
	m.press_down()
	m.let_up()
	check(m.state == "in" and m._busy > 0.0 and m.me + m.piet == points, "a swing into the air costs time, not the point")
	# Not at all.
	check(await wait_until(func() -> bool: return m.state == "point", 8.0), "nobody plays it")
	check_eq(m.piet, 1, "a point for Piet")
	await shot("coast_volleyball_point")
	m.pace = 1.0
	check(await play_game(m, 240.0), "played to the end")
	check(dialog_text().contains(":"), "the result shows the score (%s)" % dialog_text())
	check(player().visible and not player().custom_motion and player().puppet.is_empty(), "walking again")
	UI.close_dialog("")


## Möwenalarm at Uwe's: the towel scares a gull that is near its roll, not one far away; a gull nobody scares takes the
## roll; the rolls left count.
func test_gull_alarm() -> void:
	Clock.set_time(14.0)
	await coast()
	var m: CoastGulls = Gameplay.minigames["coast_gulls"]
	hold_npc("uwe")
	await put_player(minigame_spot("coast_gulls"))
	await wait(0.3)
	check(prompt() == "Auf die Fischbrötchen aufpassen", "prompt at the fish stand (%s)" % prompt())
	await press("interact")
	check(m.active and m.rolls.size() == 3, "on guard over three rolls")
	m.pace = 0.6
	check(await wait_until(func() -> bool: return not m.gulls.is_empty(), 6.0), "a gull comes")
	var g: Dictionary = m.gulls[0]
	check(m.along(g) < CoastGulls.SCARE, "from far away")
	await click_at(game.camera.unproject_position(m.roll_pos(g["roll"])))
	check(m.shooed == 0 and m._side == g["roll"] and g["state"] == "dive", "too far: the towel waves in the air")
	check(await wait_until(func() -> bool: return m.along(g) > 0.75, 6.0), "it is near")
	m.set_process(false)
	await shot("coast_gulls_near")
	m.set_process(true)
	await click_at(game.camera.unproject_position((g["node"] as Node3D).global_position))
	check(m.shooed == 1 and g["state"] == "away", "a tap on the gull scares it off")
	# One gull left alone takes its roll with it.
	check(await wait_until(func() -> bool: return m.gulls.any(func(o: Dictionary) -> bool: return o["state"] == "dive"), 8.0), "the next gull")
	var i: int = m.gulls.filter(func(o: Dictionary) -> bool: return o["state"] == "dive")[0]["roll"]
	check(await wait_until(func() -> bool: return not m.alive[i], 8.0), "unguarded, it takes the roll")
	check(m.rolls[i].get_parent().get_parent() is GameGull, "and carries it away in its beak")
	# With the keys: from roll to roll, the main action flicks.
	var j := (i + 1) % 3
	m.shoo(j)
	check(m._side == j, "the towel goes to roll %d" % j)
	m.pace = 1.0
	check(await play_game(m, 70.0), "to the end")
	check(dialog_text().contains("von 3"), "the rolls left count (%s)" % dialog_text())
	check(player().visible and not player().custom_motion, "back before the stand")
	check(get_tree().get_nodes_in_group("fish_goods").all(func(n: Node) -> bool: return (n as Node3D).visible), "Uwe's goods are back on the counter")
	UI.close_dialog("")


## Angelwettbewerb with Gesche: needs a rod; on the pier head 90 s (shortened here), the catches
## counted, Gesche's too; leaving the pier head ends it.
func test_fishing_contest() -> void:
	Clock.set_time(11.0)
	await coast()
	var m: CoastFishingContest = Gameplay.minigames["coast_contest"]
	hold_npc("gesche", (world.coast.posts["cutter"] as Array)[0])
	await put_player(minigame_spot("coast_contest"))
	await wait(0.3)
	check(prompt().contains("erst eine Angel"), "without a rod (%s)" % prompt())
	player().add_item("sea_rod")
	GameState.money = 500
	await wait(0.3)
	await press("interact")
	check(m.active and player().ground_pos().distance_to(CoastFishingContest.SPOT) < 1.0, "on the pier head at a fishing place")
	m.duration = 40.0
	check(is_instance_valid(m._her_line), "Gesche's float is out, too")
	for k in 5:
		if m.mine >= 2:
			break      # (an old boot is no fish)
		await press("interact")
		if await wait_until(func() -> bool: return float(Gameplay.gathering.fishing.get("bite_left", 0.0)) > 0.0, 8.0):
			await press("interact")
		await wait(0.4)
	check(m.mine >= 2, "the catches counted (%d)" % m.mine)
	check(m.host().ground_pos().distance_to(CoastFishingContest.GESCHE_SPOT) < 0.5 and m.host().anim == "fish", "Gesche fishes beside the player")
	await shot("coast_contest")
	m._her_next = 0.0
	await wait(CoastFishingContest.HER_BITE + 0.4)
	check(m.hers >= 1, "Gesche's catch counted")
	check(await wait_until(func() -> bool: return not m.active, 45.0), "the time runs out")
	check(dialog_text().contains("Fische gegen"), "the result (%s)" % dialog_text())
	UI.close_dialog("")
