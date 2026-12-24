class_name GameHud
extends Control
## What a minigame shows on the screen (Minigame.hud): as little as possible, the scene itself says
## what is going on (doc/minigames.md). At the top a slim panel with the state of play: the score, the
## tries as pips, the time; the game's title only for the first seconds. Under it the host's words. At
## the bottom the buttons, and above them one short line on how to play, which goes once the player
## has done it and comes back when nothing happens for a while. Numbers and words that belong to
## something in the scene pop up there (pop). Sizes are for a phone: 720 canvas pixels are 390 on
## its screen, so nothing that has to be read is smaller than 20.

const TITLE_SECS := 3.0
const HINT_IDLE := 9.0           # seconds without a press until the hint comes back
const HINT_PRESSES := 3          # so many presses and the hint goes, learned or not

var free_roam := false
var bare := false                # no panel: the game shows its state in its own way (ArcadeGame)
var column: VBoxContainer        # the panel and the host's words, centred at the top
var panel: PanelContainer
var title_label: Label
var score_label: Label
var info_label: Label
var pips: Pips
var bar: ProgressBar
var line_box: PanelContainer
var line_label: Label
var cue: Label                   # a big word (a countdown)
var hint_label: Label
var buttons: HBoxContainer       # choices, side by side in the middle
var corner: VBoxContainer        # the one main button, bottom right where the thumb is
var quit_button: Button
var main: Button                 # the main button, if the game has one
var pops: Pops
var bubbles: Bubbles             # what people want (bubble)
## The panel sits in the top left corner instead of the middle: somebody's face is there.
var aside := false:
	set(v):
		aside = v
		_place_column()
var _bottom: VBoxContainer
var _bar_fill: StyleBoxFlat
var _title_t := 0.0
var _hint := ""
var _hint_on := false
var _idle := 0.0
var _presses := 0
var _line_left := 0.0


func _init(title := "", roaming := false) -> void:
	free_roam = roaming
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubbles = Bubbles.new()
	add_child(bubbles)
	pops = Pops.new()
	add_child(pops)
	column = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_TOP)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	panel = _panel(column, 0.78 if not free_roam else 0.9)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	title_label = _label(v, 26, UiTheme.ACCENT)
	title_label.text = title
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	pips = Pips.new()
	pips.visible = false
	row.add_child(pips)
	score_label = _label(row, 24 if not free_roam else 21, UiTheme.CREAM)
	info_label = _label(v, 20, Color(UiTheme.CREAM, 0.9))
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(420, 0)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(300, 10)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.visible = false
	bar.step = 0.01
	_bar_fill = StyleBoxFlat.new()
	_bar_fill.bg_color = UiTheme.ACCENT
	_bar_fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", _bar_fill)
	v.add_child(bar)
	line_box = _panel(column, 0.66)
	line_label = _label(line_box, 21, UiTheme.GOLD)
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.custom_minimum_size = Vector2(420 if free_roam else 480, 0)
	line_box.visible = false
	line_label.visible = false
	cue = UiTheme.label("", 58, UiTheme.GOLD)
	cue.name = "Cue"
	cue.set_anchors_preset(Control.PRESET_CENTER)
	cue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cue.grow_vertical = Control.GROW_DIRECTION_BOTH
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue.add_theme_constant_override("outline_size", 12)
	cue.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.visible = false
	add_child(cue)
	_bottom = VBoxContainer.new()
	_bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.offset_bottom = -24
	_bottom.offset_top = -24
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_theme_constant_override("separation", 10)
	add_child(_bottom)
	hint_label = _label(_bottom, 25, UiTheme.CREAM)
	hint_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pill := UiTheme.panel(Color(UiTheme.BG, 0.6), 12)      # to be read on bright sand, too
	pill.set_border_width_all(0)
	pill.content_margin_left = 18
	pill.content_margin_right = 18
	pill.content_margin_top = 5
	pill.content_margin_bottom = 6
	hint_label.add_theme_stylebox_override("normal", pill)
	hint_label.modulate.a = 0.0
	hint_label.visible = false
	buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(buttons)
	corner = VBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -34
	corner.offset_left = -34
	corner.offset_bottom = -30
	corner.offset_top = -30
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	column.resized.connect(_place_column)
	resized.connect(_place_column)
	Controls.touch_mode_changed.connect(_show_keys)


func _panel(to: Control, alpha: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiTheme.panel(Color(UiTheme.BG, alpha), 12)
	sb.set_border_width_all(0)
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	to.add_child(p)
	return p


func _label(to: Control, size_px: int, col: Color) -> Label:
	var l := UiTheme.label("", size_px, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visible = false
	to.add_child(l)
	return l


func _ready() -> void:
	title_label.visible = title_label.text != ""
	_place_column.call_deferred()


func _place_column() -> void:
	if not is_inside_tree():
		return
	var y := 12.0
	var x := 14.0 if aside else (size.x - column.size.x) * 0.5
	if free_roam and UI.hud:
		# The normal HUD stays: between its panels, or below both when the screen is too narrow.
		var lo := UI.hud.left_panel.get_global_rect().end.x + 10.0
		var hi := minf(UI.hud.right_panel.get_global_rect().position.x, UI.hud.menu_buttons.get_global_rect().position.x) - 10.0
		if hi - lo >= column.size.x:
			x = lo + (hi - lo - column.size.x) * 0.5
		else:
			y = maxf(UI.hud.left_panel.get_global_rect().end.y, UI.hud.menu_buttons.get_global_rect().end.y) + 10.0
	if column.position != Vector2(x, y):
		column.position = Vector2(x, y)
	UI.place_toasts()


## Where the panel (with the host's words) ends, for what else hangs from the top.
func top_rect() -> Rect2:
	return column.get_global_rect()


func _process(delta: float) -> void:
	# The title goes after a few seconds: the player knows what they started.
	if title_label.visible:
		_title_t += delta
		if _title_t > TITLE_SECS and not free_roam and (score_label.visible or pips.visible or bar.visible or info_label.visible):
			title_label.visible = false
			column.reset_size()
	panel.visible = not bare and (title_label.visible or score_label.visible or pips.visible or bar.visible or info_label.visible)
	if _line_left > 0.0:
		_line_left -= delta
		if _line_left <= 0.0:
			hush()
	_idle = 0.0 if Input.get_vector("move_left", "move_right", "move_back", "move_forward") != Vector2.ZERO else _idle + delta
	if _hint != "" and not _hint_on and _idle > HINT_IDLE:
		_hint_on = true
	var can := main == null or not is_instance_valid(main) or not main.disabled      # no advice while it is not the player's turn
	var a := move_toward(hint_label.modulate.a, 1.0 if _hint_on and _hint != "" and can else 0.0, delta * 3.0)
	hint_label.modulate.a = a
	hint_label.visible = a > 0.01


# --- What the games write ----------------------------------------------------------------

func set_score(text: String) -> void:
	if score_label.text != text:
		score_label.text = text
		score_label.visible = text != ""


func set_info(text: String) -> void:
	info_label.text = text
	info_label.visible = text != ""
	info_label.custom_minimum_size.x = 0 if text.length() < 46 else 420
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF if text.length() < 46 else TextServer.AUTOWRAP_WORD_SMART
	column.reset_size()


## How to play, in one short line; shown until the player has done it (learned) or pressed a few times.
func set_hint(text: String) -> void:
	_hint = text
	_hint_on = text != ""
	_presses = 0
	_idle = 0.0
	if text != "":
		hint_label.text = text


func learned() -> void:
	_hint_on = false
	_idle = 0.0


## The player does not get along (several misses): shows the hint again.
func remind() -> void:
	if _hint != "":
		_hint_on = true
		_presses = 0
		_idle = 0.0


## The main action was pressed.
func pressed() -> void:
	_idle = 0.0
	_presses += 1
	if _presses >= HINT_PRESSES:
		_hint_on = false


## The player is aiming or steering: no reminder now.
func busy() -> void:
	_idle = 0.0


## Somebody's words under the panel for `secs` (0: until hush).
func say(text: String, secs := 0.0) -> void:
	_line_left = secs
	line_label.text = text
	var short := text.length() < 52
	line_label.autowrap_mode = TextServer.AUTOWRAP_OFF if short else TextServer.AUTOWRAP_WORD_SMART
	line_label.custom_minimum_size.x = 0 if short else (420 if free_roam else 480)
	line_label.visible = true
	line_box.visible = true
	column.reset_size()


func hush() -> void:
	line_label.visible = false
	line_box.visible = false
	column.reset_size()


## A bar under the score (0..1): the way of a ride, the time left (Minigame.show_time). Below 0 hides it.
func set_bar(value: float, hot := false) -> void:
	if bar.visible != (value >= 0.0):
		bar.visible = value >= 0.0
		column.reset_size()
	bar.value = value * 100.0
	_bar_fill.bg_color = UiTheme.RED if hot else UiTheme.ACCENT


func set_cue(text: String, colour: Color, x: float, y: float) -> void:
	var fresh := cue.text != text
	cue.text = text
	cue.visible = text != ""
	if text == "":
		return
	cue.add_theme_color_override("font_color", colour)
	cue.reset_size()
	cue.pivot_offset = cue.size * 0.5
	cue.position = Vector2(clampf(size.x * x - cue.size.x * 0.5, 8.0, size.x - cue.size.x - 8.0), maxf(size.y * y, top_rect().end.y + 10.0))
	if fresh:
		cue.scale = Vector2.ONE * 1.35
		create_tween().tween_property(cue, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT)


## A word or number that rises where something happened: `at` is a place in the world (Vector3) or on
## the screen (Vector2).
func pop(text: String, at: Variant, colour := UiTheme.CREAM, size_px := 40) -> void:
	pops.add(text, at, colour, size_px)


## What somebody wants: a bubble over their head with the icons of things (ItemIcons). `at` gives the place in the world
## each frame; `left` (0..1) is how much patience they have, below 0: no matter. The same `key` changes it.
func bubble(key: Variant, at: Callable, items: Array, left := -1.0) -> void:
	bubbles.show_bubble(key, at, items, left)


func unbubble(key: Variant) -> void:
	bubbles.drop(key)


# --- Buttons --------------------------------------------------------------------------------

## A button that works the moment it is touched. `key` is shown on it where there is a keyboard.
func add_button(text: String, cb: Callable, width := 150, key := "", main := false) -> Button:
	var b := UiTheme.button_node(text, cb, 26 if main else 23)
	b.custom_minimum_size = Vector2(width, 104 if main else 72)
	b.focus_mode = Control.FOCUS_NONE
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	if main:
		for state: String in ["normal", "hover", "pressed"]:
			var sb := UiTheme.button(state).duplicate() as StyleBoxFlat
			sb.bg_color = {"normal": UiTheme.ACCENT, "hover": UiTheme.ACCENT.lightened(0.12), "pressed": UiTheme.ACCENT.darkened(0.2)}[state]
			sb.set_corner_radius_all(26)
			sb.shadow_color = Color(0, 0, 0, 0.28)
			sb.shadow_size = 7
			b.add_theme_stylebox_override(state, sb)
	if key != "":
		var k := UiTheme.label(key, 14, Color("1f3a2e", 0.65))
		k.name = "Key"
		k.position = Vector2(16, 7) if main else Vector2(10, 4)
		k.visible = not Controls.touch_mode
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(k)
	(corner if main else buttons).add_child(b)
	if main:
		self.main = b
	return b


## A picture beside the word on a button (ItemIcons).
static func picture(b: Button, id: String) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		sb.content_margin_left = 62.0
		b.add_theme_stylebox_override(state, sb)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(9, 11)
	c.size = Vector2(50, 50)
	c.draw.connect(func() -> void: ItemIcons.draw(c, id, Rect2(Vector2.ZERO, c.size)))
	b.add_child(c)


func _show_keys(touch: bool) -> void:
	for b in buttons.get_children() + corner.get_children():
		var k := b.get_node_or_null("Key") as Label
		if k:
			k.visible = not touch


func clear_buttons() -> void:
	for c in buttons.get_children() + corner.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()


## The tries of a game as a row of dots: still to come, a hit, a miss, a perfect one.
class Pips extends Control:
	enum {LEFT, HIT, MISS, PERFECT}
	const R := 9.0
	const GAP := 9.0
	var states: Array[int] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func show_states(s: Array[int]) -> void:
		if s == states and visible:
			return
		states = s.duplicate()
		visible = not s.is_empty()
		custom_minimum_size = Vector2(maxf(0.0, s.size() * (R * 2.0 + GAP) - GAP), R * 2.0 + 2.0)
		queue_redraw()

	func _draw() -> void:
		for i in states.size():
			var c := Vector2(R + i * (R * 2.0 + GAP), size.y * 0.5)
			match states[i]:
				LEFT:
					draw_arc(c, R - 1.5, 0, TAU, 24, Color(UiTheme.CREAM, 0.6), 2.5, true)
				HIT:
					draw_circle(c, R, UiTheme.GREEN)
				PERFECT:
					draw_circle(c, R + 1.0, UiTheme.GOLD)
					draw_circle(c, R * 0.4, Color(1, 1, 1, 0.9))
				MISS:
					draw_circle(c, R, Color(UiTheme.RED, 0.85))
					for s: float in [1.0, -1.0]:
						draw_line(c + Vector2(-3.5, -3.5 * s), c + Vector2(3.5, 3.5 * s), Color(1, 1, 1, 0.9), 2.5)


## Bubbles over people's (and ducks') heads with what they want.
class Bubbles extends Control:
	var icon := 46.0             # how large the pictures are
	var list := {}

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_bubble(key: Variant, at: Callable, items: Array, left: float) -> void:
		if not list.has(key):
			list[key] = {"t": 0.0}
		list[key].merge({"at": at, "items": items, "left": left}, true)

	func drop(key: Variant) -> void:
		list.erase(key)
		queue_redraw()

	func _process(delta: float) -> void:
		if list.is_empty():
			return
		for b: Dictionary in list.values():
			b["t"] += delta
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		for key: Variant in list:
			var b: Dictionary = list[key]
			if not (b["at"] as Callable).is_valid():
				continue
			var p: Vector3 = b["at"].call()
			if p == Vector3.INF or cam.is_position_behind(p):
				continue
			var q := cam.unproject_position(p)
			if not Rect2(-60, -20, size.x + 120, size.y + 100).has_point(q):
				continue
			var items: Array = b["items"]
			var grow := 1.0 - pow(1.0 - minf(b["t"] / 0.25, 1.0), 3.0)
			var s := grow * (1.0 + 0.04 * sin(b["t"] * 5.0))
			var w := (items.size() * (icon + 4.0) + 18.0) * s
			var h := (icon + 18.0) * s
			var box := Rect2(clampf(q.x - w * 0.5, 6.0, size.x - w - 6.0), maxf(q.y - h - 16.0 * s, 70.0), w, h)
			draw_colored_polygon(PackedVector2Array([Vector2(q.x - 9 * s, box.end.y - 2), Vector2(q.x + 9 * s, box.end.y - 2), Vector2(q.x, box.end.y + 14 * s)]), Color("fffdf4"))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("fffdf4")
			sb.set_corner_radius_all(int(16 * s))
			sb.shadow_color = Color(0, 0, 0, 0.25)
			sb.shadow_size = 5
			draw_style_box(sb, box)
			for i in items.size():
				ItemIcons.draw(self, items[i], Rect2(box.position + Vector2(11.0 + i * (icon + 4.0), 9.0) * s, Vector2(icon, icon) * s))
			var left: float = b["left"]
			if left >= 0.0:
				var bar := Rect2(box.position + Vector2(12, h - 8), Vector2((w - 24) * clampf(left, 0.0, 1.0), 4))
				draw_rect(bar, UiTheme.ACCENT if left > 0.25 else UiTheme.RED)


## Words and numbers that rise and fade where something happened.
class Pops extends Control:
	const LIFE := 1.15
	var list: Array[Dictionary] = []

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func add(text: String, at: Variant, colour: Color, size_px: int) -> void:
		for p in list:      # two at the same place: the older one moves up
			if typeof(p["at"]) == typeof(at) and p["t"] < 0.4 and p["at"].distance_to(at) < (0.4 if at is Vector3 else 60.0):
				p["lift"] += 46.0
		list.append({"text": text, "at": at, "colour": colour, "size": size_px, "t": 0.0, "lift": 0.0})
		queue_redraw()

	func _process(delta: float) -> void:
		if list.is_empty():
			return
		for p in list:
			p["t"] += delta
		list = list.filter(func(p: Dictionary) -> bool: return p["t"] < LIFE)
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		var f := get_theme_default_font()
		for p in list:
			var q: Vector2
			if p["at"] is Vector3:
				if cam == null or cam.is_position_behind(p["at"]):
					continue
				q = cam.unproject_position(p["at"])
			else:
				q = p["at"]
			var k: float = p["t"] / LIFE
			var a := clampf(1.0 - (k - 0.65) / 0.35, 0.0, 1.0)
			var grow := 1.0 + 0.35 * maxf(0.0, 1.0 - k * 7.0)
			var px := int(p["size"] * grow)
			var y := q.y - 26.0 * (1.0 - pow(1.0 - k, 3.0)) - float(p["lift"])
			for line: String in (p["text"] as String).split("\n"):
				var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				var at := Vector2(clampf(q.x - w * 0.5, 10.0, size.x - w - 10.0), clampf(y, 70.0, size.y - 20.0))
				draw_string_outline(f, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(6, px / 5), Color(0.03, 0.06, 0.05, 0.8 * a))
				draw_string(f, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(p["colour"], a))
				y += px * 1.1
