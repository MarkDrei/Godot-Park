extends RefCounted
## Films of the minigames for scripts/gallery.py film: a game is started as in play and played by
## GamePlayers; every so often a picture is taken, all of them come on one sheet in phone format. The game runs
## with a fixed frame time and draws only the pictures, so what they show does not depend on the machine.
##
## spec: {"game": "burg_rings", "from": 0.5, "every": 0.6, "count": 12, "cols": 3, "play": true, "who": "jens",
## "size": [1688, 780], "touch": true, "time": 14.5, "season": 1, "quality": "medium", "until": ""}

const AREAS := {"burg_": "burg", "coast_": "coast", "ride_": "fair", "booth_": "fair", "arcade_": "fair"}
const DRIVE := {"taxi": "taxi", "tow": "tow", "delivery": "delivery", "icevan": "icecream", "garbage": "garbage", "rally": "oldtimer", "fuel": "small", "wash": "small", "cinema": "small"}

var _down := false


func take(game: Game, spec: Dictionary, out: String) -> void:
	var tree := game.get_tree()
	var id: String = spec["game"]
	var m: Minigame = Gameplay.minigames[id]
	var size: Array = spec.get("size", [1688, 780])
	game.get_window().size = Vector2i(int(size[0]), int(size[1]))
	GameState.settings["quality"] = str(spec.get("quality", "medium"))
	game.apply_quality()
	var season := int(spec.get("season", 1))
	Clock.day = season * Clock.DAYS_PER_SEASON + int(0.4 * Clock.DAYS_PER_SEASON)
	Clock.set_season(season)
	Clock.set_time(float(spec.get("time", 14.5)))
	Clock.set_weather(int(spec.get("weather", 0)), 100000.0)
	game.world.env.settle()
	var area := Gameplay.area_of_game(id)
	if area not in ["park", "forest"] and not game.world.area(area).is_built():
		await game.world.load_area(area)
	if game.world.burg and game.world.burg.show_t >= 0.0:
		game.world.burg.end_show()
	var who := str(spec.get("who", "jens"))
	if game.player.actor == null or game.player.actor.actor_id != who:
		game._start_with(who)
	UI.root.visible = true
	UI.show_hud(true)
	Controls.set_touch_mode(spec.get("touch", true))
	game.camera.end_override()
	for o: Minigame in Gameplay.minigames.values():
		if o.active:
			o.quit()
	UI.close_dialog("")
	UI._achievement_queue.clear()
	for c in UI._toasts.get_children():
		c.queue_free()
	GameState.money = 4000
	GameState.tickets = 0
	seed(int(spec.get("seed", 7)))
	var a := game.player.actor
	a._override_time = 0.0
	var h := m.host()
	if h:
		h.inside = false
		h.visible = true
	if id == "coast_contest":
		a.add_item("sea_rod")
	if DRIVE.has(id):
		var c: Car = null
		for k: Car in game.world.city.cars:
			if k.kind == DRIVE[id]:
				c = k
				break
		if id == "fuel":
			c.place(Vector2(176.0, -125.0), 0.0)
		elif id == "wash":
			c.place(CarWash.ENTRY, 0.0)
		elif id == "cinema":
			var row: Dictionary = CityBuilder.cinema_spots()[3]
			c.place(row["pos"], row["yaw"])
		game.player.enter_car(c)
	if spec.has("set"):
		for k: String in spec["set"]:
			m.set(k, spec["set"][k])
	if id == "bottles":
		var from := game.world.bottle_machine + Vector3(-2.5, 0, -3.0)     # beside the kiosk, looking into the park
		a.teleport(from)
		a.face(Vector3.ZERO, true)
		game.camera.yaw = atan2(from.x, from.z)
	m.start(a)
	_down = false
	var snaps := []
	for i in int(spec.get("count", 12)):
		snaps.append(float(spec.get("from", 0.5)) + i * float(spec.get("every", 0.6)))
	var images: Array[Image] = []
	var t := 0.0
	RenderingServer.render_loop_enabled = false
	while not snaps.is_empty() and t < 400.0:
		await tree.process_frame
		t += tree.root.get_process_delta_time()
		if m.active and spec.get("play", true) and t > 0.25:
			_play(m, tree.root.get_process_delta_time())
		if t >= float(snaps[0]):
			snaps.pop_front()
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := game.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if spec.get("full", false):
				img.save_png(out.path_join("film_%s_%02d.png" % [str(spec.get("name", id)), images.size()]))
			var w := int(spec.get("w", 844))
			img.resize(w, int(w * img.get_height() / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
			images.append(img)
			RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true
	_hold(false)
	GamePlayers.hands_off()
	var cols := int(spec.get("cols", 3))
	var w := images[0].get_width()
	var hh := images[0].get_height()
	var sheet := Image.create(w * cols + 4 * (cols - 1), hh * ceili(float(images.size()) / cols) + 4 * (ceili(float(images.size()) / cols) - 1), false, Image.FORMAT_RGB8)
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(0, 0, w, hh), Vector2i((i % cols) * (w + 4), (i / cols) * (hh + 4)))
	DirAccess.make_dir_recursive_absolute(out)
	sheet.save_png(out.path_join("film_%s.png" % str(spec.get("name", id))))
	print("GALLERY film %s: %d pictures over %.1f s, %s" % [id, images.size(), t, "still running" if m.active else "over: " + _result()])
	if m.active:
		m.quit()
	await tree.process_frame
	UI.close_dialog("")
	UI.close_screens()
	if a.vehicle:
		game.player.exit_car(true)


func _result() -> String:
	if not UI.is_dialog_open():
		return "-"
	var out := ""
	for l in UI._dialog.find_children("*", "Label", true, false):
		if not l.get_parent() is Button:
			out += (l as Label).text.replace("\n", " ") + " "
	return out


func _play(m: Minigame, delta: float) -> void:
	GamePlayers.others(m, delta)
	_hold(GamePlayers.wants(m))


func _hold(down: bool) -> void:
	if down == _down:
		return
	_down = down
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = down
	ev.strength = 1.0 if down else 0.0
	Input.parse_input_event(ev)
