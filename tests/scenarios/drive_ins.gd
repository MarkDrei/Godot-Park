extends Scenario
## The two drive-ins of the Oststadt: the drive-in burger "Zum Durchfahrer" (order at the
## post, pick up at the window, family order as a memory game) and the drive-in cinema.


## Chooses the option whose text ends with `name` (the menu's "(Burger, Pommes, Cola)" contains
## other names too).
func _answer(name: String) -> bool:
	for b: Button in UI._dialog_buttons:
		if is_instance_valid(b) and b.text.ends_with(name):
			b.pressed.emit()
			await frames(2)
			return true
	return false


func _at_order_post() -> Car:
	var p: Vector2 = CityBuilder.drive_in_points()["order_car"]
	var car := await in_car("small", p, 0.0)
	await wait(0.4)
	return car


func _to_window(car: Car) -> void:
	car.place(CityBuilder.drive_in_points()["window_car"], 0.0)
	await wait(0.4)


func test_order_and_pick_up() -> void:
	var car := await _at_order_post()
	check(prompt() == "Bestellen", "prompt at the order post (%s)" % prompt())
	await shot("drive_in_order", {"car": car.global_position + Vector3(0, 1, 0)})
	await press("interact")
	check(await choose("Cheeseburger"), "menu with a cheeseburger (%s)" % str(dialog_options()))
	check(prompt().contains("Abholfenster"), "sent on to the window (%s)" % prompt())
	await _to_window(car)
	check(prompt() == "Bestellung abholen", "prompt at the window (%s)" % prompt())
	player().needs.hunger = 70.0
	var money := GameState.money
	await press("interact")
	check_eq(money - GameState.money, 390, "paid 3,90 €")
	check(player().needs.hunger < 30.0, "eaten in the car (hunger %.0f)" % player().needs.hunger)
	check_eq(GameState.stat("drive_in_orders"), 1, "order counted")


## The way there by driving: down the lane, brake at the post.
func test_reach_the_order_post_by_driving() -> void:
	var car := await in_car("small", Vector2(160.3, -80.0), 0.0)
	Input.action_press("move_forward")
	await wait_until(func() -> bool: return car.pos2().y > -71.5, 10.0)
	_release_all()
	check(await brake_to_stop(), "stopped")
	await wait(0.4)
	check(prompt() == "Bestellen", "stopped at the order post (z %.1f, prompt %s)" % [car.pos2().y, prompt()])


func test_family_order_memory_game() -> void:
	var car := await _at_order_post()
	await press("interact")
	check_eq(Voice.last_played, Voice.path("bodo", "Knister … Herzlich willkommen! Was darf's sein?"), "Bodo speaks from the intercom")
	check(await choose("Familienbestellung"), "family order offered")
	var text := dialog_text()
	var dw: DriveIn = world.city.drive_in
	check(dw.family.size() >= 3, "the family calls out at least three dishes")
	var first: Array = dw.family[0]
	check_eq(Voice.last_played, Voice.path(DriveIn.FAMILY_VOICES[first[0]], DriveIn.order_line(first[1])), "%s calls it out with their voice" % first[0])
	check(Voice.is_speaking(), "the others call out after")
	check(text.contains(dw.family[0][0]), "the dialog lists who wants what")
	var wanted: Array = dw.family.duplicate(true)
	await choose("gemerkt")
	await _to_window(car)
	var money := GameState.money
	await press("interact")
	for f: Array in wanted:
		check(dialog_text().contains(f[0]), "asks what %s wanted" % f[0])
		check(await _answer(Food.ITEMS[f[1]]["name"]), "answer %s" % Food.ITEMS[f[1]]["name"])
	check(GameState.money > money, "tip for the perfect order")
	check_eq(GameState.stat("family_orders_perfect"), 1, "perfect order counted")


func test_family_order_wrong_answer() -> void:
	var car := await _at_order_post()
	await press("interact")
	await choose("Familienbestellung")
	var dw: DriveIn = world.city.drive_in
	var right: String = dw.family[0][1]
	await choose("gemerkt")
	await _to_window(car)
	await press("interact")
	var wrong := ""
	for f: String in Food.DRIVE_IN:
		if f != right and dialog_options().any(func(o: String) -> bool: return o.ends_with(Food.ITEMS[f]["name"])):
			wrong = Food.ITEMS[f]["name"]
			break
	check(await _answer(wrong), "a wrong answer offered")
	check(dw.family.is_empty(), "the order is over after a wrong answer")
	check(toasted("Falsch"), "told what was wrong")
	check_eq(GameState.stat("family_orders_perfect"), 0, "not counted")


func test_no_order_on_foot() -> void:
	await city()
	var p: Vector2 = CityBuilder.drive_in_points()["order_car"]
	await put_player(Vector3(p.x, 0, p.y), Vector3(p.x + 3, 0, p.y))
	await wait(0.4)
	check(prompt().contains("nur im Auto"), "on foot: orders only from a car (%s)" % prompt())


func test_drive_in_closed_at_night() -> void:
	await _at_order_post()
	Clock.set_time(3.0)
	await wait(0.4)
	check(prompt().contains("geschlossen"), "closed at 3:00 (%s)" % prompt())


# --- Cinema ---------------------------------------------------------------------------

func _cinema_spot() -> Dictionary:
	return CityBuilder.cinema_spots()[3]


func test_film_in_the_evening() -> void:
	await city()
	Clock.set_time(20.0)
	var cin: Cinema = world.city.cinema
	var karla := hold_npc("karla")
	karla.teleport(Vector3(185.3, 0, -173.5))
	var car := await in_car("small", Vector2(179.5, -170.5), PI)
	await wait(0.4)
	check(prompt().begins_with("Ticket kaufen"), "ticket at the booth (%s)" % prompt())
	var money := GameState.money
	await press("interact")
	check_eq(money - GameState.money, Cinema.PRICE, "paid the ticket")
	check(cin.has_ticket(), "has a ticket")
	var s := _cinema_spot()
	car.place(s["pos"], s["yaw"])
	await wait(0.4)
	check(prompt() == "Film schauen", "parked facing the screen (%s)" % prompt())
	player().needs.joy = 40.0
	await press("interact")
	check(cin.active, "the film runs")
	await wait(2.0)
	check(is_instance_valid(cin._cab) and not car.visible and not player().visible, "in the driver's seat, one's own car is not in the way")
	check(game.camera.global_position.distance_to(cin.screen.global_position) < 24.0, "close to the screen")
	for reel: Array in [["park", 6.2], ["chase", 6.9], ["race", 10.6], ["end", 5.0]]:
		cin.film_t = CinemaFilm.start_of(reel[0]) + float(reel[1])
		await wait(0.3)
		check_eq(CinemaFilm.reel_at(cin.film_t)[0], reel[0], "the reel")
		await shot("cinema_" + str(reel[0]), {"screen": cin.screen.global_position})
	check(await wait_until(func() -> bool: return not cin.active, 30.0), "film over")
	check(car.visible and player().visible, "the car is back")
	UI.close_dialog("")
	check(player().needs.joy > 58.0, "joy rose, though only parts were seen (%.0f)" % player().needs.joy)
	check_eq(GameState.stat("films_watched"), 1, "film counted")
	check(player().vehicle == car, "still in the car")
	(karla.brain as HumanBrain).think = 1.0


func test_popcorn_during_the_film() -> void:
	await city()
	Clock.set_time(21.0)
	var cin: Cinema = world.city.cinema
	var s := _cinema_spot()
	var car := await in_car("small", s["pos"], s["yaw"])
	GameState.mark_today("cinema_ticket", Cinema.show_day())
	await wait(0.3)
	await press("interact")
	check(cin.active, "the film runs")
	player().needs.hunger = 50.0
	var money := GameState.money
	check(await click_button("Popcorn"), "popcorn button")
	check_eq(money - GameState.money, 200, "paid the popcorn")
	check(player().needs.hunger < 40.0, "popcorn eaten")
	await wait(0.2)
	check(cin._tub.visible and cin.popcorn > 0.8, "a tub on the dashboard")
	money = GameState.money
	await click_button("Popcorn")
	check_eq(GameState.money, money, "no second tub while there is some left")
	# One claps with the horn, the others answer.
	await press("interact")
	check(cin.honks == 1, "honked")
	check(await wait_until(func() -> bool: return cin._beams.any(func(b: float) -> bool: return b > 0.0), 3.0), "somebody honks back, headlights on the screen")
	cin.quit()
	UI.close_dialog("")
	check(car != null, "car")


func test_no_film_by_day() -> void:
	await city()
	Clock.set_time(14.0)
	await in_car("small", Vector2(179.5, -170.5), PI)
	await wait(0.4)
	check(prompt().contains("ab 19 Uhr"), "booth closed by day (%s)" % prompt())


func test_must_face_the_screen() -> void:
	await city()
	Clock.set_time(20.0)
	GameState.mark_today("cinema_ticket", Cinema.show_day())
	var s := _cinema_spot()
	await in_car("small", s["pos"], 0.0)
	await wait(0.4)
	check(prompt().contains("Parkbucht"), "facing away: park properly first (%s)" % prompt())


## In the car "Aktion" is for the drive-in (also stopped a car's length off the post), getting
## out is "Ansprechen" (T); on touch the drive-in has its own button named after it.
func test_order_from_the_car_and_get_out_apart() -> void:
	var p: Vector2 = CityBuilder.drive_in_points()["order_car"]
	var car := await in_car("small", p + Vector2(0, -3.8), 0.0)
	await wait(0.4)
	check(prompt() == "Bestellen" and talk_prompt() == "Aussteigen", "Aktion orders, Ansprechen gets out (%s / %s)" % [prompt(), talk_prompt()])
	check(UI.hud.prompt_label.text.contains("[E]  Bestellen") and UI.hud.prompt_label.text.contains("[T]  Aussteigen"),
		"HUD (%s)" % UI.hud.prompt_label.text)
	await press("interact")
	check(player().vehicle == car and dialog_options().any(func(t: String) -> bool: return t.contains("Cheeseburger")),
		"E opens the menu, still in the car (%s)" % str(dialog_options()))
	UI.close_dialog("")
	await wait(0.2)
	# Rolling: E waits for the stop instead of getting out.
	car.speed = 2.0
	await press("interact")
	check(player().vehicle == car, "E while rolling: still in the car")
	await brake_to_stop()
	await wait(0.3)
	# Touch: a button named after the drive-in left of the pedals; "Aussteigen" gets out.
	Controls.set_touch_mode(true)
	await wait(0.3)
	var b: Button = UI.touch._car_action
	check(b.visible and b.text == "Bestellen", "drive-in button (%s, visible %s)" % [b.text, b.visible])
	check(not UI.hud.prompt_panel.visible, "no prompt panel over the driving buttons")
	for screen in screens():
		await set_screen(screen)
		check_layout("drive-in buttons " + screen)
	await set_screen("desktop")
	check(await tap_button("Bestellen"), "tap Bestellen")
	check(dialog_options().any(func(t: String) -> bool: return t.contains("Cheeseburger")), "menu (%s)" % str(dialog_options()))
	UI.close_dialog("")
	await wait(0.2)
	check(await tap_button("Aussteigen"), "tap Aussteigen")
	await wait(0.2)
	check(player().vehicle == null, "out of the car at the drive-in")
	Controls.set_touch_mode(false)
	# Keyboard: T gets out next to the post too.
	game.player.enter_car(car)
	await wait(0.4)
	await press("talk")
	await wait(0.2)
	check(player().vehicle == null, "T gets out")
