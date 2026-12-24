extends Scenario
## The booths of the Kirmes (doc/kirmes.md, phase 4): seven booth games played with real
## input, tickets as the second currency, Los-Lothar's lottery tickets, the prize counter.

const HOSTS := {"booth_cans": "cans", "booth_ducks": "ducks", "booth_rings": "rings", "booth_darts": "darts",
	"booth_moles": "moles", "booth_wheel": "wheel", "booth_striker": "striker"}


## The host at the post, the player at the booth; "Aktion" starts the game (and pays).
func _start(id: String) -> BoothGame:
	await fair()
	Clock.set_time(14.0)
	var m: BoothGame = Gameplay.minigames[id]
	var h := hold_npc(m.host_id)
	h.teleport(world.fair.posts[HOSTS[id]][0])
	GameState.money = 2000
	var spot := minigame_spot(id)
	await put_player(spot)
	await wait(0.3)
	check(prompt().contains(m.title), "%s prompt (%s)" % [id, prompt()])
	await press("interact")
	await frames(3)
	check(m.active, "%s runs" % id)
	check_eq(GameState.money, 2000 - m.cost, "%s costs %s" % [id, GameState.format_money(m.cost)])
	return m


func _done(m: BoothGame) -> void:
	check(await wait_until(func() -> bool: return not m.active, 20.0), "%s ends" % m.title)
	await wait(0.2)
	UI.close_dialog("")
	check(FairPass.has(m.booth), "%s stamped" % m.title)


## Balls knock over real cans: hit well, most of the pyramid comes down; the whole one with one ball: Dosenkönig.
func test_can_throw() -> void:
	var m := await _start("booth_cans") as CanThrow
	Engine.time_scale = 1.0      # the cans are rigid bodies: they need fine steps
	await shot("booth_cans", {"cans": m.lp(0, 1.5, -0.4)})
	check(await play_game(m, 20.0, func() -> bool: return m.tries == 2 and not m.throwing or not m.active), "the first ball")
	check(m.knocked >= 3, "a ball at the foot of the pyramid brings down most of it (%d)" % m.knocked)
	for i in 6:
		check(m._down[i] == m.fallen(m.cans[i]) or m._down[i], "can %d counts as it stands or lies" % i)
	await play_game(m, 40.0, func() -> bool: return m.tries == 0 or m.knocked == 6)
	check(await wait_until(func() -> bool: return not m.throwing or not m.active, 5.0), "the last ball")
	var down := m.knocked
	await _done(m)
	Engine.time_scale = Scenario.TIME_SCALE
	check_eq(GameState.tickets, down + (5 if GameState.stat("can_king") > 0 else 0), "a ticket per can")


## All six with one ball: five extra and the achievement; a ball past them all brings nothing.
func test_can_king_and_miss() -> void:
	var m := await _start("booth_cans") as CanThrow
	Engine.time_scale = 1.0
	await frames(5)
	check(m.cans.all(func(c: RigidBody3D) -> bool: return not m.fallen(c)), "the pyramid stands")
	m.tries = 2
	m.throwing = true
	m.throw_at(Vector2(1.4, 1.9), m.lp(0.3, 1.5, 1.6))
	check(await wait_until(func() -> bool: return not m.throwing, 5.0) and m.knocked == 0, "past them all: they still stand (%d)" % m.knocked)
	for c in m.cans:       # swept off the stand
		c.freeze = true
		c.global_position = m.lp(0.8, 0.2, -0.4)
	m.tries = 2
	m.throwing = true
	m._seen = CanThrow.WATCH
	check(await wait_until(func() -> bool: return m.knocked == 6, 3.0), "all down")
	await wait(0.6)
	check_eq(m.tickets, 11, "six cans plus five extra, counted once")
	check(m._pips[0] == GameHud.Pips.PERFECT and not m.throwing and m.tries == 0, "a perfect throw, and the round is over")
	Engine.time_scale = Scenario.TIME_SCALE
	await _done(m)
	check(GameState.is_unlocked("can_king"), "Dosenkönig")


## The hook dips where its shadow is; a duck whose ring passes just then hangs on it and shows its number.
func test_duck_fishing() -> void:
	var m := await _start("booth_ducks") as DuckFishing
	Engine.time_scale = 1.0
	await shot("booth_ducks", {"shadow": m.hook_at()})
	check(await play_game(m, 20.0, func() -> bool: return m.state == "lift" or m.tries == 3), "a try")
	check(m.caught == 1 and m._lift >= 0, "a duck on the hook")
	var worth: int = m.values[m._lift]
	await wait(0.8)
	check(m.tickets == worth, "worth what stands under it (%d)" % worth)
	Engine.time_scale = Scenario.TIME_SCALE
	await play_game(m, 60.0, func() -> bool: return m.tries == 0)
	await _done(m)
	check(GameState.tickets >= m.caught, "tickets for the ducks (%d)" % GameState.tickets)


func test_duck_fishing_misses() -> void:
	var m := await _start("booth_ducks") as DuckFishing
	m.aim.at = Vector2(0, 0)       # over the island
	await press("interact")
	check(await wait_until(func() -> bool: return m.tries == 4 and m.state == "wait", 5.0), "a try gone")
	check(m.caught == 0 and m._pips[0] == GameHud.Pips.MISS, "nothing on the hook")
	await drag(Vector2(200, 100))
	check(m.aim.at.x > 0.3 and m.aim.at.y < -0.1, "dragging moves the hook")
	m.quit()


## Held until the outline lies round a neck, the ring lands on the bottle.
func test_ring_toss() -> void:
	var m := await _start("booth_rings") as RingToss
	Engine.time_scale = 2.0
	check(await play_game(m, 30.0, func() -> bool: return m.ringed == 1), "the first ring sits")
	await shot("booth_rings", {"bottle": m.bottles[2]})
	await play_game(m, 60.0, func() -> bool: return m.rings == 0 and not (m.throwing and m._ring != null))
	Engine.time_scale = Scenario.TIME_SCALE
	check(m.ringed >= 4, "rings on bottles (%d)" % m.ringed)
	await _done(m)
	check(GameState.tickets >= m.ringed * 3, "three tickets per ring and more at the back (%d)" % GameState.tickets)


## Let go beside the bottles: it clinks off, no tickets.
func test_ring_toss_misses() -> void:
	var m := await _start("booth_rings") as RingToss
	m.aim.at.x = 0.35
	m._held = 0.2
	m.holding = true
	m.let_go()
	check(m.rings == 4 and m.throwing, "a ring in the air")
	check(await wait_until(func() -> bool: return not m.throwing, 5.0), "it lands")
	check(m.ringed == 0 and m.tickets == 0 and m._pips[0] == GameHud.Pips.MISS, "between the bottles")
	m.quit()


## During a booth game the host steps out of the booth (in it they stood between the camera
## and the targets) and goes back to the counter afterwards.
func test_host_steps_aside() -> void:
	for id: String in ["booth_rings", "booth_moles", "booth_striker"]:
		var m := await _start(id)
		var h := m.host()
		var post: Vector3 = world.fair.posts[HOSTS[id]][0]
		var eye: Vector3 = game.camera.global_position
		var to_target: Vector3 = (m.lp(0, 1.2, -0.6) - eye).normalized()
		var to_host := (h.global_position + Vector3.UP - eye).normalized()
		check(h.global_position.distance_to(post) > 2.0, "%s: the host stepped aside" % id)
		check(to_host.angle_to(to_target) > deg_to_rad(30.0) or id == "booth_striker", "%s: not in the picture" % id)
		await shot("host_aside_" + id.substr(6))
		m.quit()
		await wait(0.2)
		UI.close_dialog("")
		check(h.global_position.distance_to(post) < 0.5, "%s: back at the counter" % id)


## The strings of balloons draw past; thrown at where a balloon will be, the dart pops it.
func test_balloon_darts() -> void:
	var m := await _start("booth_darts") as BalloonDarts
	Engine.time_scale = 1.0
	var x0 := m.balloon_xy(m.balloons[0]).x
	await wait(0.4)
	check(absf(m.balloon_xy(m.balloons[0]).x - x0) > 0.05, "the balloons move")
	check(await play_game(m, 20.0, func() -> bool: return m.popped == 1), "one pops")
	await shot("booth_darts")
	Engine.time_scale = 2.0
	await play_game(m, 60.0, func() -> bool: return m.tries == 0 and not m.throwing or not m.active)
	Engine.time_scale = Scenario.TIME_SCALE
	var n := m.popped
	check(n >= 4, "balloons popped (%d)" % n)
	await _done(m)
	check_eq(GameState.tickets, n * 2 + (5 if n == 5 else 0), "two tickets each, five extra for all")


func test_whack_a_mole() -> void:
	var m := await _start("booth_moles") as WhackAMole
	Engine.time_scale = 2.0
	check(await play_game(m, 20.0, func() -> bool: return m.score >= 2), "two moles")
	await shot("booth_moles", {"hole": m.hole(4)})
	var before := m.score
	var empty := range(WhackAMole.HOLES).filter(func(i: int) -> bool: return m._rise[i] <= 0.0)
	await key(WhackAMole.KEYS[empty[0]])
	check(m.score == before, "an empty hole brings nothing")
	check(await wait_until(func() -> bool: return m._rise.any(func(r: float) -> bool: return r > 0.8), 5.0), "the next one comes up")
	var i := m._rise.find(m._rise.max())
	await click_at(game.camera.unproject_position(m.hole(i) + Vector3.UP * 0.2))
	check(m.score > before, "a click hits it")
	check(await play_game(m, 60.0), "the time is up")
	Engine.time_scale = Scenario.TIME_SCALE
	UI.close_dialog("")
	check(GameState.stat("moles_best") >= 15, "moles whacked (%d)" % GameState.stat("moles_best"))
	check(GameState.stat("moles_hit") >= 15, "counted for Maulwurf-Jäger")
	check_eq(GameState.tickets, GameState.stat("moles_best") / 2, "a ticket for two")
	check(FairPass.has("moles"), "stamped")


## The field under the pointer is the one that counts.
func test_wheel_of_fortune() -> void:
	var m := await _start("booth_wheel") as WheelOfFortune
	await shot("booth_wheel", {"wheel": m.hub()})
	await key(KEY_1)
	check_eq(m.choice, "Rot", "set on red")
	check(m._spin > 5.0, "it spins")
	check(await wait_until(func() -> bool: return m.result != "", 30.0), "it stops")
	var top := m._wheel.global_transform.affine_inverse() * (m.hub() + Vector3(0, 0.5, 0))
	check_eq(WheelOfFortune.field(int(fposmod(atan2(top.x, top.y), TAU) / (TAU / 12.0))), m.result, "what is seen under the pointer")
	await _done(m)
	var expect := 25 if m.result == "Gold" else (6 if m.result == "Rot" else 0)
	check_eq(GameState.tickets, expect, "the wheel stopped on %s" % m.result)


## Let go when the mallet is right up: the bell. Too early or held for too long: less.
func test_high_striker() -> void:
	check(HighStriker.power_after(0.4) < 0.4 and HighStriker.power_after(3.0) < 0.6, "too early or too late is weak")
	check(HighStriker.power_after(HighStriker.RAISE + 0.1) > HighStriker.BELL, "right up is strong")
	var m := await _start("booth_striker") as HighStriker
	Engine.time_scale = 1.0
	check(await play_game(m, 10.0, func() -> bool: return m._rung), "the bell rings")
	await shot("booth_striker")
	Engine.time_scale = Scenario.TIME_SCALE
	check(await wait_until(func() -> bool: return m.state == "ready", 5.0), "the next strike")
	m.act()
	m._held = 0.3
	m.let_go()
	check(await wait_until(func() -> bool: return m.state == "ready", 8.0), "a weak one")
	check(m.tickets < 14 and m.strikes == 1, "brings little (%d)" % m.tickets)
	await play_game(m, 20.0, func() -> bool: return m.strikes == 0)
	await _done(m)
	check(GameState.stat("bells_rung") >= 1, "counted")
	check(GameState.tickets >= 12, "tickets (%d)" % GameState.tickets)
	check(player().puppet.is_empty() and not player().custom_motion, "the mallet is put down")


## Lottery tickets from Los-Lothar; tickets into the bag at the prize counter; the biggest prize.
func test_lots_and_prizes() -> void:
	var f := await fair()
	Clock.set_time(14.0)
	for id: String in ["lothar", "sascha"]:
		var h := hold_npc(id)
		h.teleport(f.posts["lots" if id == "lothar" else "prizes"][0])
	GameState.money = 1000
	await put_player(f.booths["lots"]["pos"])
	await wait(0.3)
	check(prompt().begins_with("Los kaufen"), "lottery prompt (%s)" % prompt())
	for i in 4:
		await press("interact")
		await wait(0.2)
	check_eq(GameState.money, 1000 - 4 * FairTrade.LOT_PRICE, "four lottery tickets")
	check(FairPass.has("lots"), "stamped")
	GameState.tickets = 0
	GameState.add_tickets(220)
	await put_player(f.booths["prizes"]["pos"])
	await wait(0.3)
	check(prompt().begins_with("Gewinnausgabe"), "prize counter prompt (%s)" % prompt())
	await press("interact")
	await wait(0.2)
	check(await choose("Edelstein – 60 Tickets"), "a gem")
	check(player().has_item("gem") and GameState.tickets == 160, "gem in the bag, 160 tickets left (%d)" % GameState.tickets)
	await press("interact")
	await wait(0.2)
	check(await choose("Bauchladen – 150 Tickets"), "the Bauchladen")
	check(GameState.is_unlocked("grand_prize"), "Hauptgewinn")
	check_eq(player().bag_slots(), Items.BAG_SLOTS + 6, "six more bag slots")
	await press("interact")
	await wait(0.2)
	check(await choose("Edelstein – 60 Tickets"), "another gem")
	check(toasted("Nicht genug Tickets"), "not enough tickets")
	UI.close_dialog("")


## Tickets show in the HUD and are saved.
func test_tickets_saved_and_shown() -> void:
	GameState.add_tickets(7, "Test")
	await frames(2)
	check(UI.hud.tickets_label.visible and UI.hud.tickets_label.text == "7 Tickets", "HUD (%s)" % UI.hud.tickets_label.text)
	GameState.save_game()
	GameState.tickets = 0
	GameState.load_game()
	check_eq(GameState.tickets, 7, "tickets saved")
