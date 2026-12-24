extends RefCounted
## Looks for holes in the ground: from above, with a pink sky, once per loaded area.
##   scripts/gallery.py start && scripts/gallery.py run tools/find_holes.gd
## Prints how many pink pixels each view has and where; pictures of those go to build/gallery.

const PINK := Color(1, 0, 1)
const HEIGHT := 330.0      # metres a picture shows from top to bottom


func run(game: Game) -> void:
	var w := game.world
	var e: Environment = w.env.env
	var mode := e.background_mode
	Clock.set_season(Clock.Season.SUMMER)
	Clock.set_time(12.0)
	w.env.settle()
	e.background_mode = Environment.BG_COLOR
	e.background_color = PINK
	e.glow_enabled = false
	e.ssao_enabled = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = HEIGHT
	cam.near = 1.0
	cam.far = 400.0
	game.add_child(cam)
	cam.current = true
	for state: String in ["", "city", "fair", "burg", "coast"]:
		if state != "" and not w.area(state).is_built():
			await w.load_area(state)
		for id: String in ["city", "fair", "burg", "coast"]:
			if w.area(id).is_built():
				w.area(id).set_awake(id == state)
		for cz: float in [-150.0, 150.0]:
			for cx: float in [-240.0, 280.0]:
				# Not higher: some backdrops only show within 300 m.
				cam.global_transform = Transform3D(Basis(), Vector3(cx, 110, cz)).looking_at(Vector3(cx, 0, cz), Vector3(0, 0, -1))
				for i in 4:
					await RenderingServer.frame_post_draw
				_count(game.get_viewport().get_texture().get_image(), Vector2(cx, cz), state if state else "park")
	cam.queue_free()
	e.background_mode = mode


func _count(img: Image, centre: Vector2, state: String) -> void:
	img.convert(Image.FORMAT_RGB8)
	var data := img.get_data()
	var size := Vector2(img.get_width(), img.get_height())
	var n := 0
	var box := Rect2()
	for i in range(0, data.size(), 3):
		if data[i] > 200 and data[i + 1] < 60 and data[i + 2] > 200:
			var px := Vector2((i / 3) % int(size.x), (i / 3) / int(size.x))
			var p := centre + (px - size * 0.5) * HEIGHT / size.y
			box = Rect2(p, Vector2.ZERO) if n == 0 else box.expand(p)
			n += 1
	print("GALLERY holes %s (%.0f, %.0f): %d pixels%s" % [state, centre.x, centre.y, n, " in %s" % box if n > 0 else ""])
	if n > 0:
		img.save_png("res://build/gallery/hole_%s_%d_%d.png" % [state, centre.x, centre.y])
