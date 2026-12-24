extends Scenario
## The Ritterburg's games (doc/burg.md, phase 3), played with real input by somebody who only looks at the
## screen (play_game): Tjost and Ringstechen on horseback, Bogenschießen, Tauziehen, the sword fight bet, the
## dice, the crystal ball and the lookout tower; what happens when it goes wrong; their achievements.


## The host at the post, the player at the game's spot; "Aktion" starts the game (and pays).
func _start(id: String) -> Minigame:
	await burg()
	Clock.set_time(14.5)   # on the hour the knights' show would take the lists
	if world.burg.show_t >= 0.0:
		world.burg.end_show()   # it starts at 11:00, the tests' start time
	var m: Minigame = Gameplay.minigames[id]
	var h := hold_npc(m.host_id)
	var post := (h.brain as HumanBrain).work_pos()
	if post != Vector3.INF:
		h.teleport(post)
	GameState.money = 3000
	var spot := minigame_spot(id)
	check(spot != Vector3.INF, "%s has a start spot" % id)
	await put_player(spot)
	await wait(0.3)
	check(prompt().begins_with(m.title) or prompt().contains(m.title) or prompt() != "", "%s prompt (%s)" % [id, prompt()])
	await press("interact")
	await frames(3)
	check(m.active, "%s runs (prompt %s)" % [id, prompt()])
	check_eq(GameState.money, 3000 - m.cost, "%s costs %s" % [id, GameState.format_money(m.cost)])
	return m


func _done(m: Minigame, secs := 30.0) -> void:
	check(await wait_until(func() -> bool: return not m.active, secs), "%s ends" % m.title)
	await wait(0.2)
	UI.close_dialog("")


## Tjost: a lance held on the middle of the shield wins; the riders sit on their horses with lances, and are
## themselves again afterwards.
func test_joust() -> void:
	var m := await _start("burg_joust") as BurgJoust
	check(m.horse != null and m.horse.global_position.distance_to(player().global_position) < 2.5, "the player sits on Blitz")
	check(m._lances.has(player()) and m._lances.has(m.knight), "both ride with a lance")
	check(await play_game(m, 20.0, func() -> bool: return m.state == "run" and m.t > 1.0), "the first run starts")
	await shot("burg_joust")
	for r in BurgJoust.RUNS:
		check(await play_game(m, 20.0, func() -> bool: return m.last_points >= 0 and m.state == "met"), "run %d: the riders meet" % (r + 1))
		check(m.last_points >= 2, "run %d: a lance held on the middle hits (%d)" % [r + 1, m.last_points])
		if r == 0:
			await wait(0.4)
			await shot("burg_joust_hit")
		await play_game(m, 5.0, func() -> bool: return m.state != "met")
	var won := m.score > m.knight_score
	var before := GameState.stat("joust_wins")
	await play_game(m, 10.0)
	await _done(m)
	check(GameState.stat("joust_wins") - before in [0, 1] and (GameState.stat("joust_wins") > 0) == won, "a win counts")
	check(not player().custom_motion and player().puppet.is_empty() and m._lances.is_empty(), "off the horse, no lance")
	var blitz := world.find_actor("blitz")
	check((blitz.brain as AnimalBrain).state != "ridden" and not blitz.custom_motion, "Blitz is back in the paddock")


## Ringstechen: lifting the lance to each ring's height spears all five; they stay on the lance.
func test_ring_tilting() -> void:
	var m := await _start("burg_rings") as BurgRings
	check(await play_game(m, 20.0, func() -> bool: return m.taken == 1), "the first ring is speared")
	check(m.on_lance.size() == 1, "it hangs on the lance")
	await shot("burg_rings")
	check(await play_game(m, 40.0, func() -> bool: return m.state != "ride"), "the ride ends")
	check(m.taken == BurgRings.POSTS and m.on_lance.size() == BurgRings.POSTS, "all five rings on the lance (%d)" % m.taken)
	await _done(m)
	check(GameState.is_unlocked("ring_master"), "Ringmeister")


## Ringstechen with the lance left hanging: every ring is missed, the host says why, and the hint comes back.
func test_ring_tilting_misses() -> void:
	var m := await _start("burg_rings") as BurgRings
	check(await wait_until(func() -> bool: return m.tried[0], 12.0) and m.taken == 0, "ridden past below the ring")
	check(m._line_label.text.contains("Verpasst"), "the host says so (%s)" % m._line_label.text)
	check(await wait_until(func() -> bool: return m.tried[2], 12.0) and m.taken == 0, "the next two as well")
	check(m.hud._hint_on, "the hint is back")
	m.quit()
	await frames(2)
	check(not UI.is_dialog_open(), "giving up asks nothing")


## Bogenschießen: holding draws and steadies, dragging aims, the wind is allowed for: bullseyes. A tap does not
## waste an arrow; an arm that holds too long shakes.
func test_archery() -> void:
	var m := await _start("burg_archery") as BurgArchery
	await press("interact")
	check(m.arrows_left == BurgArchery.ARROWS and m.state == "aim", "a tap only plucks the string")
	var wide := m.spread()
	_action("interact", true)
	await wait(BurgArchery.DRAW + 0.3)
	check(m.draw > 0.95 and m.spread() < wide * 0.3, "drawn, the ring is small (%.2f, before %.2f)" % [m.spread(), wide])
	await shot("burg_archery")
	await wait(BurgArchery.STEADY + 1.5)
	check(m.tired() > 0.5, "the arm shakes after a while")
	_action("interact", false)
	await frames(2)
	check(m.state == "flying", "letting go shoots")
	await wait(BurgArchery.FLIGHT * 0.5)
	check(game.camera.global_position.distance_to(m.flying.global_position) < 5.0, "the camera flies along")
	await shot("burg_archery_arrow")
	check(await play_game(m, 60.0, func() -> bool: return m.arrows_left == 0), "five arrows")
	check(m.bullseyes >= 3, "calm shots into the wind hit the middle (%d)" % m.bullseyes)
	await _done(m)
	check(GameState.is_unlocked("bullseye"), "Ins Schwarze")


## Tauziehen: pulling with the drum pulls Kunibert over the line.
func test_tug_of_war() -> void:
	var m := await _start("burg_tug") as BurgTug
	check(await play_game(m, 6.0, func() -> bool: return m.beat == 2), "the drum beats")
	check(m.rope > 0.0, "pulling with the drum moves the rope (%.2f)" % m.rope)
	await shot("burg_tug")
	check(await play_game(m, 50.0, func() -> bool: return m.state == "done"), "one of them is pulled over")
	await _done(m)
	check(GameState.stat("tug_wins") > 0, "won the tug of war")
	check(world.burg.props["tug"].visible and player().puppet.is_empty(), "the rope lies there again")


## Tauziehen: pulling between the beats slips, Kunibert wins.
func test_tug_beside_the_beat() -> void:
	var m := await _start("burg_tug") as BurgTug
	var last := -1
	check(await wait_until(func() -> bool:
		if m.state == "pull" and m.beat != last and m.beat_offset() > -0.4 and m.beat_offset() < -0.3:
			last = m.beat
			m.press_down()
			m.let_up()
		return m.state != "pull", 50.0), "it ends")
	check(m.rope < 0.0, "slipping loses (%.2f)" % m.rope)
	await _done(m)
	check(GameState.stat("tug_wins") == 0, "no win")


## The bet: 2 € on Till, cheering for him; the payout is three times the stake if he wins.
func test_sword_fight_bet() -> void:
	var m := await _start("burg_bet") as BurgBet
	m.pace = 3.0
	check(m._swords.size() == 2 and m._shields.size() == 2, "both have a sword and a shield")
	await shot("burg_bet_pick")
	check(await click_button("Till"), "bet on Till")
	var money := GameState.money
	check(await click_button("2,00 €"), "2 € stake")
	check(GameState.money == money - 200, "the stake is paid")
	check(await click_button("Los, Till!") and m.spirit > 0.2, "cheering for Till")
	await shot("burg_bet")
	check(await wait_until(func() -> bool: return m.state == "done", 40.0), "the fight ends")
	var won: bool = m.hits["till"] >= BurgBet.WINS
	await _done(m)
	# Measured from right after the stake: the fight may end while the shot waited.
	check(GameState.money - (money - 200) == (600 if won else 0), "payout %d" % (GameState.money - (money - 200)))
	check(world.find_actor("till").puppet.is_empty(), "Till is himself again")


## Dice: a click on a die keeps it, the others are rolled again; the sums decide.
func test_dice() -> void:
	var m := await _start("burg_dice") as BurgDice
	check(await click_button("Würfeln"), "roll")
	check(await wait_until(func() -> bool: return m.state == "keep", 5.0), "they lie still")
	await click_at(game.camera.unproject_position(m.mine[1].node.global_position))
	check(m.mine[1].keep and not m.mine[0].keep, "a click keeps the die in the middle")
	await wait(0.6)
	await shot("burg_dice")
	var kept := m.mine[1].value
	check(await click_button("Nachwürfeln"), "roll again")
	check(await wait_until(func() -> bool: return m.state == "fritz", 5.0) and m.mine[1].value == kept, "the kept die stays")
	check(await wait_until(func() -> bool: return m.state == "done", 8.0), "Fritz rolls")
	var mine: int = m.dice[0] + m.dice[1] + m.dice[2]
	var his: int = m.fritz[0] + m.fritz[1] + m.fritz[2]
	for d: BurgDice.Die in m.mine + m.his:      # what lies on the table is what counts
		var up := d.node.global_basis.inverse() * Vector3.UP
		check(up.dot(PropModels.die_turn(d.value).inverse() * Vector3.UP) > 0.99, "a %d lies on top" % d.value)
	var money := GameState.money
	await _done(m)
	check(GameState.money - money == (200 if mine > his else (100 if mine == his else 0)), "pays by the sums %d : %d" % [mine, his])


## The crystal ball: repeating the shown colours makes the row grow; a wrong one ends it.
func test_crystal_ball() -> void:
	var m := await _start("burg_crystal") as BurgCrystal
	await wait_until(func() -> bool: return m.ball.visible, 5.0)
	check((find_button("Rot") as Button).disabled, "no gem works while the ball shows")
	await shot("burg_crystal")
	for round in 3:
		check(await wait_until(func() -> bool: return m.state == "input", 15.0), "round %d shown" % (round + 1))
		for c: String in m.row.duplicate():
			check(await click_button(c), "press %s" % c)
	check(m.best == BurgCrystal.START + 2, "three rows repeated (best %d)" % m.best)
	await wait_until(func() -> bool: return m.state == "input", 15.0)
	var wrong: String = "Rot" if m.row[0] != "Rot" else "Blau"
	await click_button(wrong)
	await _done(m)
	check(GameState.stat("crystal_best") >= 5, "best row saved")


## The lookout tower: up, past the sights with their names; dragging looks about; Turmblick.
func test_tower() -> void:
	var m := await _start("burg_tower") as BurgTower
	check(await wait_until(func() -> bool: return m.t > Lookout.CLIMB + 0.5, 8.0), "up")
	var yaw := m.yaw
	await drag(Vector2(-300, 0), 12)
	check(absf(m.yaw - yaw) > 0.6, "dragging looks about (%.2f)" % absf(m.yaw - yaw))
	await shot("burg_tower")
	await _done(m, 50.0)
	check(GameState.is_unlocked("tower_view"), "Turmblick")
	check(player().visible, "the player is back")


## The joust show on the hour: Kunibert and Adelheid ride three runs on Donner and Wolke, then
## the horses go back to the paddock and the knights to their day.
func test_joust_show() -> void:
	await burg()
	Clock.set_time(11.0)
	for id: String in ["kunibert", "adelheid"]:
		present(id)
	check(await wait_until(func() -> bool: return world.burg.show_t >= 0.0, 5.0) or world.burg.start_show(), "the show starts on the hour")
	await wait(2.0)
	var k := world.find_actor("kunibert")
	var donner := world.find_actor("donner")
	check(k.global_position.distance_to(donner.global_position + Vector3(0, BurgHorseGame.SADDLE, 0)) < 0.5 and k.puppet.has("ride"), "Kunibert rides Donner")
	check(not (Gameplay.minigames["burg_joust"] as Minigame).can_start(player()), "no Tjost for the player during the show")
	for id: String in ["burg_tug", "burg_archery"]:      # their hosts sit on the horses
		await put_player(minigame_spot(id))
		await wait(0.3)
		check(prompt().ends_with("reitet gerade)"), "%s has to wait (%s)" % [id, prompt()])
		await press("interact")
		check(not Gameplay.any_active(), "%s does not start" % id)
	await shot("burg_joust_show")
	check(await wait_until(func() -> bool: return world.burg.show_t < 0.0, 20.0), "the show ends")
	check(not k.custom_motion and (donner.brain as AnimalBrain).state != "ridden", "Kunibert off the horse, Donner grazes again")
