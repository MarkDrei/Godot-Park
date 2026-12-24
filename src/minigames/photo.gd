class_name PhotoGame
extends Minigame
## A holiday photo of Peggy in front of a landmark, seen through the camera: she and the landmark have to be on it,
## and she should smile. Peggy fidgets, looks about, straightens her hat; now and then she throws up her arms and
## beams. Three shots; the print shows what was good about it. The best counts.

const SHOTS := 3
const NEAR := 26.0                # the zoom's ends (opening angle)
const FAR := 72.0

var tourist: Actor
var landmark := {}
var eye := Vector3.ZERO
var aim := GameAim.new()          # radians: to the right, up
var facing := 0.0                 # where the view first points
var fov := 58.0
var smile := false
var smile_t := 0.0
var shots := 0
var best := 0
var _busy := false
var _finder: Finder
var _print: Control
var _flash: ColorRect
var _pips: Array[int] = []


func _init() -> void:
	title = "Foto für Peggy"
	host_id = "peggy"


func describe() -> String:
	return "Touristin Peggy möchte ein Urlaubsfoto vor einer Sehenswürdigkeit. Sie mit aufs Bild – und warte, bis sie lächelt!"


func goal_done() -> bool:
	return GameState.stat("perfect_photos") > 0


## Peggy's wish: "Mach ein Foto von mir vor dem Brunnen!" (voiced for these places).
const PLACES := {"pavilion": "dem Musikpavillon", "fountain": "dem Brunnen", "statue": "dem Entendenkmal",
	"donut": "dem Riesendonut", "pier": "dem Bootssteg", "bridge_Steinbrücke": "der Steinbrücke"}


static func ask_line(id: String, place_name: String) -> String:
	return "Mach ein Foto von mir vor %s!" % PLACES.get(id, "dem Ort %s" % place_name)


func begin() -> void:
	tourist = host()
	shots = 0
	best = 0
	_busy = false
	_print = null
	_pips.assign([0, 0, 0])
	var options := []
	for l in world.landmarks:
		if l["id"] in ["pavilion", "fountain", "statue", "donut", "pier"] or (l["id"] as String).begins_with("bridge_Stein"):
			options.append(l)
	landmark = options[rng.randi() % options.size()]
	var focus: Vector3 = landmark["pos"]
	# Peggy stands a few metres in front of the landmark, the player further out.
	# … where nothing grows between them or hangs into the picture.
	var dir := Vector3(1, 0, 0)
	var least := INF
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf() * 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var bad := rng.randf() * 2.0
		for k in 28:
			var q := focus + d * lerpf(4.8, 10.5, minf(k / 14.0, 1.0)) + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.5 if k < 14 else 3.0)
			if world.map.is_solid(Vector2(q.x, q.z)):
				bad += 4.0 if k < 14 else 1.0
		if bad < least:
			least = bad
			dir = d
	var side := dir.cross(Vector3.UP)
	var peggy_pos := focus + dir * 5.5 + side * rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	tourist.teleport(peggy_pos)
	tourist.face(peggy_pos + dir, true)
	tourist.set_item("")
	actor.teleport(focus + dir * 10.5)
	actor.face(peggy_pos, true)
	actor.visible = false
	eye = actor.global_position + Vector3(0, actor.rig.height - 0.12, 0)
	var to := peggy_pos + Vector3(0, 1.0, 0) - eye
	facing = atan2(to.x, to.z)
	keep_clear(peggy_pos.lerp(eye, 0.5), 3.2)
	keep_clear(eye, 2.6)
	aim.at = Vector2(rng.randf_range(0.16, 0.3) * (1.0 if rng.randf() < 0.5 else -1.0), 0.05)
	aim.limits = Rect2(-0.8, -0.42, 1.6, 0.84)
	aim.per_px = 0.0011
	aim.mouse_px = 0.0011
	aim.key_speed = 0.55
	fov = 58.0
	smile = false
	smile_t = 2.2
	tap_anywhere = not Controls.touch_mode      # a finger drags the view, the button takes the picture
	host_say(ask_line(landmark["id"], landmark["name"]), 4.0)
	hud.aside = true
	_finder = Finder.new()
	hud.add_child(_finder)
	hud.move_child(_finder, 0)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	hud.add_child(_flash)
	hint("%s richtet die Kamera, Peggy soll lächeln" % ("Ziehen" if Controls.touch_mode else "Die Maus"))
	add_button("−", func() -> void: fov = clampf(fov + 7.0, NEAR, FAR), 84)
	add_button("+", func() -> void: fov = clampf(fov - 7.0, NEAR, FAR), 84)
	main_button("Auslösen")
	set_pips(_pips)
	_view(0.0)


func _view(delta: float) -> void:
	var a := facing - aim.at.x
	var b := aim.at.y
	look(eye, eye + Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)) * 10.0)
	zoom(fov, delta if delta > 0.0 else -1.0, 9.0)


func _process(delta: float) -> void:
	if not active:
		return
	if not _busy:
		aim.tick(delta)
	_view(delta)
	# Peggy's smile comes and goes.
	smile_t -= delta
	if smile_t <= 0.0 and not _busy:
		smile = not smile
		smile_t = rng.randf_range(1.3, 1.9) if smile else rng.randf_range(1.4, 3.0)
		if smile:
			Voice.host(tourist.voice(), "Cheese!")
			tourist.play_anim("cheer", smile_t)
		else:
			tourist.play_anim(["phone", "stretch", "talk", "look_map"][rng.randi() % 4], smile_t)
	(tourist.rig as HumanRig).set_mood(90.0 if smile else 35.0)


func _in_frame(p: Vector3, margin := 0.08) -> bool:
	var cam: Camera3D = game.camera
	if cam.is_position_behind(p):
		return false
	var sp := cam.unproject_position(p)
	var s := get_viewport().get_visible_rect().size
	return sp.x > s.x * margin and sp.x < s.x * (1.0 - margin) and sp.y > s.y * margin and sp.y < s.y * (1.0 - margin)


func act() -> void:
	_shoot()


## What is right about a picture taken now: [[text, whether, points], …].
func judge() -> Array:
	var cam: Camera3D = game.camera
	var head := tourist.global_position + Vector3(0, tourist.rig.height, 0)
	var feet := tourist.global_position + Vector3(0, 0.1, 0)
	var whole := _in_frame(head, 0.04) and _in_frame(feet, 0.04)
	var part := _in_frame(head, 0.04) or _in_frame(feet, 0.04)
	var tall := absf(cam.unproject_position(feet).y - cam.unproject_position(head).y) / get_viewport().get_visible_rect().size.y
	var out := [["Peggy von Kopf bis Fuß" if whole or not part else "Peggy ganz im Bild", whole, 40 if whole else (15 if part else 0)],
		["Peggy groß genug", part and tall > 0.24, 20],
		[landmark["name"], _in_frame(landmark["pos"], 0.03), 25],
		["Peggys Lächeln", part and smile, 15]]
	return out


func _shoot() -> void:
	if _busy or shots >= SHOTS or not active:
		return
	_busy = true
	learned()
	var checks := judge()
	var score := 0
	for c: Array in checks:
		score += int(c[2]) if c[1] or c == checks[0] else 0
	shots += 1
	best = maxi(best, score)
	_pips[shots - 1] = GameHud.Pips.PERFECT if score >= 90 else (GameHud.Pips.HIT if score >= 60 else GameHud.Pips.MISS)
	Sound.play("clack", null, 0.0, 1.5)
	Sound.play("click", null, -4.0)
	var img: Image
	if DisplayServer.get_name() == "headless":
		# No rendering in headless test runs (frame_post_draw never comes): a blank print.
		img = Image.create(64, 36, false, Image.FORMAT_RGB8)
	else:
		hud.visible = false       # nothing but the world on the photo
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
		if not is_instance_valid(hud):
			return
		hud.visible = true
	_flash.color.a = 0.95
	_flash.create_tween().tween_property(_flash, "color:a", 0.0, 0.45)
	set_pips(_pips)
	_print = Print.new(img, checks, score)
	hud.add_child(_print)
	Sound.play("success" if score >= 90 else ("coin" if score >= 60 else "click"), null, -6.0)
	later(3.0, func() -> void:
		if is_instance_valid(_print):
			_print.queue_free()
		_busy = false
		if shots >= SHOTS or score >= 90:
			_finish())


func _finish() -> void:
	var text := "Peggy schaut sich die Fotos an."
	var money := 100
	if best >= 90:
		GameState.add_stat("perfect_photos")
		text += "\n„Oh my God, das ist PERFEKT! Das kommt an meinen Kühlschrank!“"
		money = 300
	elif best >= 60:
		text += "\n„Wonderful, danke schön!“"
		money = 200
	else:
		text += "\n„Naja … danke trotzdem.“"
	end({"won": best >= 60, "money": money, "joy": 20.0, "text": text})


func game_input(event: InputEvent) -> void:
	if _busy:
		return
	if aim.feed(event, hud.size):
		return
	var mb := event as InputEventMouseButton
	var k := event as InputEventKey
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		fov = clampf(fov + (-3.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0), NEAR, FAR)
	elif k and k.pressed and k.keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL]:
		fov = clampf(fov - 7.0, NEAR, FAR)
	elif k and k.pressed and k.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		fov = clampf(fov + 7.0, NEAR, FAR)


func cleanup() -> void:
	if tourist:
		tourist.look_target = Vector3.INF
	go_home()


## The camera's view finder: corners, thirds, a small ring in the middle.
class Finder extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var m := Vector2(size.x * 0.06, size.y * 0.08)
		var col := Color(1, 1, 1, 0.9)
		var l := 52.0
		for c: Vector2 in [m, Vector2(size.x - m.x, m.y), Vector2(m.x, size.y - m.y), size - m]:
			var sx := 1.0 if c.x < size.x * 0.5 else -1.0
			var sy := 1.0 if c.y < size.y * 0.5 else -1.0
			draw_polyline(PackedVector2Array([c + Vector2(l * sx, 0), c, c + Vector2(0, l * sy)]), Color(0, 0, 0, 0.35), 7.0)
			draw_polyline(PackedVector2Array([c + Vector2(l * sx, 0), c, c + Vector2(0, l * sy)]), col, 4.0)
		for k in [1, 2]:
			draw_line(Vector2(size.x * k / 3.0, m.y), Vector2(size.x * k / 3.0, size.y - m.y), Color(1, 1, 1, 0.13), 1.5)
			draw_line(Vector2(m.x, size.y * k / 3.0), Vector2(size.x - m.x, size.y * k / 3.0), Color(1, 1, 1, 0.13), 1.5)
		draw_arc(size * 0.5, 16.0, 0, TAU, 24, Color(1, 1, 1, 0.7), 2.0, true)


## The print that slides out: the picture, a word, and what was good about it.
class Print extends PanelContainer:
	func _init(img: Image, checks: Array, score: int) -> void:
		var sb := UiTheme.panel(Color("faf6ec"), 6)
		sb.set_content_margin_all(14)
		add_theme_stylebox_override("panel", sb)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		add_child(row)
		var w := 520
		var h := int(w * img.get_height() / float(img.get_width()))
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		var tex := TextureRect.new()
		tex.texture = ImageTexture.create_from_image(img)
		tex.custom_minimum_size = Vector2(w, h)
		row.add_child(tex)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 8)
		row.add_child(v)
		v.add_child(UiTheme.label("Perfekt!" if score >= 90 else ("Schön!" if score >= 60 else ("Geht so." if score >= 30 else "Hm …")), 38, Color("1f3a2e")))
		for c: Array in checks:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			line.add_child(Mark.new(c[1]))
			line.add_child(UiTheme.label(c[0], 23, Color("1f3a2e") if c[1] else Color("9a6a50")))
			v.add_child(line)

	func _ready() -> void:
		reset_size()
		var s := (get_parent() as Control).size
		pivot_offset = size * 0.5
		var to := (s - size) * 0.5
		position = to + Vector2(0, s.y * 0.7)
		rotation = 0.12
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "position", to, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(self, "rotation", -0.035, 0.35).set_ease(Tween.EASE_OUT)


## A tick or a cross.
class Mark extends Control:
	var good := false

	func _init(ok: bool) -> void:
		good = ok
		custom_minimum_size = Vector2(26, 26)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		if good:
			draw_polyline(PackedVector2Array([Vector2(3, 14), Vector2(10, 22), Vector2(24, 4)]), Color("3f9a4a"), 5.0, true)
		else:
			draw_line(Vector2(5, 5), Vector2(21, 21), Color("c8563a"), 4.5, true)
			draw_line(Vector2(21, 5), Vector2(5, 21), Color("c8563a"), 4.5, true)
