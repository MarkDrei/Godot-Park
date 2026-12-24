class_name CinemaFilm
extends SubViewport
## "Der Bankräuber vom Stadtpark", the silent film of the drive-in cinema (Cinema): a shadow play in the tinted
## colours of the old films, drawn anew sixteen times a second. Somebody steals a park bench, the duck has seen it,
## the police come running, and a donut decides it. By day the screen shows the poster.

const SIZE := Vector2(880, 396)      # what is drawn …
const FINE := 1.5                    # … and how much finer the picture is, for smooth edges
const PICTURES := 16.0               # a second, like the old films
## [seconds, what], one after the other.
const REELS := [[6.5, "title"], [3.0, "card1"], [12.5, "park"], [3.0, "card2"], [12.5, "chase"], [3.0, "card3"], [13.0, "race"], [9.0, "end"]]
const CARDS := {"card1": ["1. KAPITEL", "Die Ente, die zu viel wusste"], "card2": ["2. KAPITEL", "Verfolgungsjagd im Mondschein"],
	"card3": ["3. KAPITEL", "Rasante Fahrt durch die Oststadt"]}
const CREAM := Color("f6ecd2")
const GROUND := 322.0                # the feet stand here

var _c: Control
var _shown := -2
var _at := -1.0
var _ink := Color("120a08")
var _font: Font
var _base := Transform2D.IDENTITY    # what is drawn now is moved and scaled by this


func _init() -> void:
	size = Vector2i(SIZE * FINE)
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_c = Control.new()
	_c.size = SIZE
	_c.scale = Vector2.ONE * FINE
	_c.draw.connect(_draw_picture)
	add_child(_c)


static func length() -> float:
	var s := 0.0
	for r: Array in REELS:
		s += r[0]
	return s


## What runs at second `t`: [name of the reel, seconds into it, its length].
static func reel_at(t: float) -> Array:
	for r: Array in REELS:
		if t < r[0]:
			return [r[1], t, r[0]]
		t -= r[0]
	return ["end", REELS[-1][0], REELS[-1][0]]


## When a reel starts.
static func start_of(reel: String) -> float:
	var s := 0.0
	for r: Array in REELS:
		if r[1] == reel:
			return s
		s += r[0]
	return 0.0


## The light the picture throws into the cars.
static func tint(reel: String) -> Color:
	return {"park": Color("ffb060"), "chase": Color("88b0ff"), "race": Color("f08ab8"), "end": Color("ffd0a8")}.get(reel, Color("cfc2a4"))


## Shows the picture of second `t` (below 0: the poster).
func show_at(t: float) -> void:
	var k := int(t * PICTURES) if t >= 0.0 else -1
	if k == _shown:
		return
	_shown = k
	_at = k / PICTURES if k >= 0 else -1.0
	_c.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_picture() -> void:
	if _font == null:
		var f := FontVariation.new()
		f.base_font = _c.get_theme_default_font()
		f.variation_embolden = 0.7
		f.spacing_glyph = 2
		_font = f
	if _at < 0.0:
		_poster()
		return
	var r := reel_at(_at)
	var u: float = r[1]
	match r[0]:
		"title": _title(u)
		"park": _park(u)
		"chase": _chase(u)
		"race": _race(u)
		"end": _ending(u)
		_: _card(CARDS[r[0]], u, r[2])


# --- The reels ---------------------------------------------------------------------------

func _poster() -> void:
	_ink = Color("2a1210")
	_sky(Color("e8683a"), Color("ffd98c"))
	_rays(Vector2(440, 300), Color(1, 0.95, 0.75, 0.16), 0.1)
	_hills(330, 26, 40.0, _ink)
	_c.draw_rect(Rect2(0, GROUND, SIZE.x, 80), _ink)
	_person(Vector2(660, GROUND), 1.35, -1.0, 0.8, {"who": "robber", "arms": "carry", "stride": 0.7})
	_bench(Vector2(660, GROUND - 158), 0.06, 1.15)
	_duck(Vector2(800, GROUND), 1.35, -1.0, 0.6, {"wing": 0.7})
	_text("HEUTE AB 19 UHR", 280, 66, 26, _ink)
	_text("DER BANKRÄUBER", 280, 136, 50, CREAM, true)
	_text("VOM STADTPARK", 280, 194, 50, CREAM, true)
	_text("Ein Stummfilm mit Ente", 280, 240, 24, _ink)


func _title(u: float) -> void:
	_frame()
	_text("Autokino Oststadt zeigt", 440, 84, 22, Color(CREAM, _in(u, 1.6)))
	_text("DER BANKRÄUBER", 440, 172, 58, Color(CREAM, _in(u, 2.1)))
	_text("VOM STADTPARK", 440, 242, 58, Color(CREAM, _in(u, 2.6)))
	_text("Ein Stummfilm in drei Kapiteln", 440, 306, 24, Color(CREAM, _in(u, 3.4)))
	# The curtain opens.
	var open := smoothstep(0.5, 2.2, u)
	for s: float in [-1.0, 1.0]:
		for k in 9:
			var w := 52.0 * (1.0 - open * 0.82)
			var x := 440.0 + s * (440.0 - w * (k + 1)) - (0.0 if s > 0 else w) + s * w
			var shade := 0.62 + 0.38 * absf(sin(k * 1.9 + 0.7))
			_c.draw_rect(Rect2(x - (w if s > 0 else 0.0), 0, w + 1.0, SIZE.y - 10 + 6 * sin(k * 2.0 + u * 2.0)), Color(0.62 * shade, 0.08 * shade, 0.1 * shade))
	_c.draw_rect(Rect2(0, 0, SIZE.x, 22), Color("5a0a10"))
	for k in 23:
		_dot(Vector2(k * 40.0, 22), 20, Color("7a1016"))
		_dot(Vector2(k * 40.0, 38), 4, Color("e8bc5a"))


func _card(lines: Array, u: float, secs: float) -> void:
	_frame()
	var a := _in(u, 0.15) * (1.0 - smoothstep(secs - 0.3, secs, u))
	_text(lines[0], 440, 152, 30, Color("e8bc5a", a))
	_text(lines[1], 440, 226, 42, Color(CREAM, a))
	_curl(Vector2(440, 268), Color(CREAM, a * 0.8))


## At sunset somebody tiptoes into the park, looks round and leaves with the bench. The duck cannot believe it.
func _park(u: float) -> void:
	_ink = Color("1d0b07")
	_sky(Color("8a2f14"), Color("ffc458"))
	var sun := Vector2(610, 196 + u * 5.0)
	for k in 5:
		_dot(sun, 74 + k * 22, Color(1, 0.86, 0.5, 0.11))
	_dot(sun, 70, Color("fff0b4"))
	_hills(292, 34, 120.0, Color("6a2a16"))
	for t: Array in [[60, 0.75, 0], [150, 0.5, 1], [742, 0.55, 1], [820, 0.8, 0]]:
		_tree(Vector2(t[0], 306), t[1], t[2], Color("4a1c10"))
	_c.draw_rect(Rect2(0, 304, SIZE.x, 100), _ink)
	_lantern(Vector2(250, 308), 1.0, true)
	# The pond with the sun in it.
	_oval(Vector2(716, 350), Vector2(176, 36), Color("f09c44"))
	for k in 6:
		var w := 26.0 + 9.0 * (k % 3)
		_c.draw_line(Vector2(600 + k * 44 - w + 8 * sin(u + k), 336 + (k * 11) % 34), Vector2(600 + k * 44 + w + 8 * sin(u + k), 336 + (k * 11) % 34), Color("ffd890"), 2.0)
	_tree(Vector2(-6, 330), 1.5, 0, _ink)
	# The bench: first on its feet, then up over his head.
	var x := lerpf(-60.0, 372.0, minf(u / 4.0, 1.0))
	var lift := smoothstep(5.6, 6.6, u)
	if u > 7.0:
		x = 372.0 + (u - 7.0) * 120.0
	var looks := 1.0
	if u > 4.0 and u < 5.4:
		looks = -1.0 if int((u - 4.0) / 0.45) % 2 == 0 else 1.0
	var bench := Vector2(lerpf(440.0, x, lift), GROUND - 106.0 * lift - (6.0 * absf(sin(u * 7.0)) if u > 7.0 else 0.0))
	var man := {"who": "robber", "stride": 0.62, "crouch": 0.28, "lean": 0.2, "arms": "sneak"}
	var step := u * 4.6
	if u > 4.0 and u < 5.5:
		man = {"who": "robber", "stride": 0.0, "crouch": 0.1, "arms": "sneak"}
	elif u >= 5.5 and u < 7.0:
		man = {"who": "robber", "stride": 0.25, "crouch": 0.7 * (1.0 - lift), "lean": 0.5 * (1.0 - lift), "arms": "carry" if lift > 0.3 else "reach"}
		step = 0.4
	elif u >= 7.0:
		man = {"who": "robber", "stride": 0.75, "crouch": 0.12, "arms": "carry"}
		step = u * 8.0
	_person(Vector2(x, GROUND), 1.0, looks, step, man)
	_bench(bench, 0.05 * sin(u * 9.0) * lift, 1.0)
	# Where it stood: four marks in the grass.
	if lift > 0.5:
		for k: float in [-54.0, -40.0, 40.0, 54.0]:
			_oval(Vector2(440 + k, GROUND + 4), Vector2(7, 2.5), Color("7a3418"))
	# The duck.
	var run := maxf(0.0, u - 10.3)
	var shock := smoothstep(5.7, 5.9, u) * (1.0 - smoothstep(9.8, 10.0, u))
	var at := Vector2(724 + run * 120.0, 366 - 12.0 * absf(sin(u * 9.0)) * shock * float(u < 7.4) + 1.5 * sin(u * 2.0))
	if run > 0.0:
		for k in 5:
			_c.draw_line(at + Vector2(-30 - k * 13, 0), at + Vector2(-36 - k * 15, -14 * absf(sin(u * 14.0 + k))), Color("ffe6b0"), 3.0, true)
	_duck(at, 1.1, -1.0 if u < 9.0 else 1.0, u * 18.0 if run > 0.0 else 0.0, {"wing": absf(sin(u * 16.0)) if (shock > 0.0 and u < 7.4) or run > 0.0 else 0.0,
		"stride": 0.8 if run > 0.0 else 0.0, "blink": fmod(u, 2.3) < 0.12})
	if shock > 0.0:
		_text("!", at.x - 24, at.y - 86 - 6 * absf(sin(u * 9.0)) * float(u < 7.4), 70, CREAM, true)
	_iris(at + Vector2(8, -34), u, 11.4, 12.4)
	_iris_in(Vector2(250, 220), u)


## Over the hills before a moon that watches: he with the bench, the duck, a policeman. All take the fence, one does not.
func _chase(u: float) -> void:
	_ink = Color("050a18")
	_sky(Color("0a1838"), Color("5a8ccc"))
	for k in 34:
		var p := Vector2(fmod(k * 137.5, 880.0), fmod(k * 61.7, 210.0))
		_dot(p, 1.2 + 1.0 * absf(sin(u * 2.0 + k)), Color(1, 1, 0.9, 0.8))
	var trip := u > 6.45 and u < 8.0
	_moon(Vector2(470, 142), 104, (0.0 if u < 1.5 else (-0.5 if trip else 0.25 * sin(u))), "o" if trip else ("grin" if u > 8.0 else "smile"), u > 11.2)
	var way := u * 190.0
	_hills(286, 40, way * 0.25, Color("1c3868"))
	for k in 4:
		var x := fposmod(k * 290.0 - way * 0.45, 1160.0) - 140.0
		_tree(Vector2(x, 300), 0.6 + 0.16 * float(k % 3), k % 2, Color("234a80"))
	_c.draw_rect(Rect2(0, 304, SIZE.x, 100), _ink)
	for k in 26:
		var gx := fposmod(k * 36.0 - way, 936.0) - 28.0
		for b in 3:
			_c.draw_line(Vector2(gx + b * 5, 306), Vector2(gx + b * 5 - 5 + b * 4, 296 - (k * 7 + b * 5) % 9), _ink, 2.5)
	# The fence comes towards them.
	var fence := 610.0 + (4.4 - u) * 190.0
	if fence > -60 and fence < 940:
		for k in 5:
			_c.draw_rect(Rect2(fence - 34 + k * 15, 272, 7, 42), _ink)
			_c.draw_colored_polygon(PackedVector2Array([Vector2(fence - 34 + k * 15, 272), Vector2(fence - 27 + k * 15, 272), Vector2(fence - 30.5 + k * 15, 264)]), _ink)
		_c.draw_rect(Rect2(fence - 40, 282, 82, 5), _ink)
	var hop := _hop(u, 4.4, 0.42) * 62.0
	var man := Vector2(610, GROUND - hop)
	_person(man, 1.0, 1.0 if u < 9.2 or u > 9.9 else -1.0, u * 12.0, {"who": "robber", "stride": 1.0, "lean": 0.12, "arms": "carry"})
	_bench(man + Vector2(0, -110 - 5 * absf(sin(u * 12.0))), 0.09 * sin(u * 12.0) + 0.25 * _hop(u, 4.4, 0.42), 1.0)
	var flutter := _hop(u, 5.45, 0.5) * 78.0
	_duck(Vector2(408, GROUND - flutter), 1.15, 1.0, u * 21.0, {"wing": absf(sin(u * 19.0)), "stride": 1.0})
	# The policeman: over his own feet at the fence, a somersault, on he goes.
	var px := lerpf(-90.0, 205.0, smoothstep(0.8, 2.6, u)) - 70.0 * smoothstep(6.6, 7.4, u) * (1.0 - smoothstep(8.4, 10.6, u))
	if u > 6.45 and u < 7.45:
		var k := (u - 6.45) / 1.0
		_scaled(Transform2D(k * TAU, Vector2(px, GROUND - 44 - 70 * sin(k * PI))))
		_person(Vector2(0, 52), 1.0, 1.0, 1.0, {"who": "police", "stride": 1.1, "arms": "fly"})
		_scaled()
	else:
		_person(Vector2(px, GROUND), 1.0, 1.0, u * 11.0, {"who": "police", "stride": 1.0, "lean": 0.18, "arms": "baton"})
		if u >= 7.45 and u < 9.6:
			for k in 4:
				_star(Vector2(px + 14 + 30 * cos(u * 6.0 + k * PI / 2), GROUND - 142 + 8 * sin(u * 6.0 + k * PI / 2)), 7, Color("ffe89a"))
	_iris(Vector2(470, 142), u, 11.5, 12.4)
	_iris_in(Vector2(470, 142), u)


## Through the town: his roadster with the bench on the back and the duck on the bench, the police wagon behind, a
## washing line, and a donut as large as a wheel.
func _race(u: float) -> void:
	_ink = Color("12060f")
	_sky(Color("341448"), Color("f0849a"))
	var stopped := smoothstep(9.8, 11.0, u)
	var way := minf(u, 9.8) + (0.6 * (1.0 - (1.0 - stopped) * (1.0 - stopped)))
	_houses(way * 46.0, 300, 90, 200, 86, Color("a04c86"), Color(1, 0.85, 0.7, 0.4))
	_houses(way * 130.0 + 300.0, 306, 100, 210, 138, Color("6c2f6c"), Color("ffe09a"))
	_c.draw_rect(Rect2(0, 304, SIZE.x, 100), _ink)
	for k in 9:
		var x := fposmod(k * 120.0 - way * 420.0, 1080.0) - 100.0
		_c.draw_rect(Rect2(x, 362, 66, 5), Color("d888a0"))
	for k in 3:
		var x := fposmod(k * 420.0 - way * 330.0, 1260.0) - 190.0
		_lantern(Vector2(x, 308), 1.1, true)
	var caught := u > 9.8
	var shake := 1.0 - stopped
	# The washing line, and what becomes of the sheet.
	var line := 720.0 + (4.6 - u) * 330.0
	if line > -300 and line < 1200:
		for s: float in [-1.0, 1.0]:
			_c.draw_line(Vector2(line + s * 150, 306), Vector2(line + s * 150, 128), _ink, 5.0)
		var pts := PackedVector2Array()
		for k in 13:
			pts.append(Vector2(line - 150 + k * 25.0, 134 + 16 * sin(k / 12.0 * PI)))
		_c.draw_polyline(pts, _ink, 2.5, true)
		_cloth(Vector2(line - 112, 141), "shirt", u)
		if line > 270:
			_cloth(Vector2(line - 24, 149), "sheet", u)
		_cloth(Vector2(line + 86, 142), "pants", u)
	# The police wagon.
	var wx := lerpf(-240.0, 190.0, smoothstep(0.6, 2.2, u)) + 26.0 * sin(u * 0.9) * shake
	_scaled(Transform2D(0.0, Vector2.ONE * 1.3, 0.0, Vector2(wx, GROUND + 14)))
	_wagon(Vector2(0, -3 * absf(sin(u * 11.0)) * shake), u, u > 5.95 and u < 8.6, shake)
	_scaled()
	# The roadster: the donut takes its driver out of it.
	var car := Vector2(610 + 22 * sin(u * 0.8), GROUND + 14 - 3 * absf(sin(u * 13.0)))
	if caught:
		car.x += 500.0 * (u - 9.8) * (u - 9.8) + 220.0 * (u - 9.8)
	_scaled(Transform2D(0.0, Vector2.ONE * 1.3, 0.0, car))
	_roadster(Vector2.ZERO, way * 9.0 if not caught else u * 14.0, u, not caught, u > 4.2 and u < 5.0)
	if not caught:
		_duck(Vector2(-84, -96 - 4 * absf(sin(u * 9.0))), 0.86, 1.0, 0.0, {"wing": absf(sin(u * 14.0)) if fmod(u, 2.6) < 0.7 else 0.0})
	_scaled()
	# The donut comes rolling.
	var dx := 580.0 + maxf(0.0, 9.8 - u) * 330.0
	if u > 8.4:
		var spin := -(9.8 - minf(u, 9.8)) * 5.0
		var sag := 5.0 * sin((u - 9.8) * 14.0) * exp(-(u - 9.8) * 3.0) if caught else 0.0
		var d := Vector2(dx, GROUND - 84 + sag)
		if caught:
			_stuck(d, u)
		_donut(d, 82, 46, spin, false)
		if caught:
			var fly := clampf((u - 9.8) / 1.0, 0.0, 1.0)
			_duck(Vector2(500, 200).lerp(d + Vector2(-4, -104), smoothstep(0.0, 1.0, fly)) + Vector2(0, -50 * sin(fly * PI)), 1.1, 1.0, 0.0,
				{"wing": absf(sin(u * 18.0)) if fly < 1.0 else 0.0, "blink": fmod(u, 1.7) < 0.12})
	if caught and u < 10.3:
		for k in 8:
			_star(Vector2(dx, GROUND - 70) + Vector2.RIGHT.rotated(k * TAU / 8 + 0.3) * (90 + 190 * (u - 9.8)), 11, Color("ffe89a"))
	_iris(Vector2(dx + 8, GROUND - 230), u, 12.0, 12.9)
	_iris_in(Vector2(560, 250), u)


## Morning. The bench stands where it belongs; the three on it watch the sun, seen from behind, share the donut, and one
## place is free.
func _ending(u: float) -> void:
	_ink = Color("2c1016")
	_sky(Color("ee8878"), Color("fff0b8"))
	var sun := Vector2(452, 262 - 8.0 * u)
	_rays(sun, Color(1, 1, 0.85, 0.2), u * 0.1)
	for k in 3:
		_dot(sun, 176 - k * 22, Color(1, 0.98, 0.8, 0.22))
	_dot(sun, 112, Color("fffbe0"))
	_hills(300, 26, 60.0, Color("c86a58"))
	_tree(Vector2(56, 318), 1.25, 0, _ink)
	_tree(Vector2(846, 316), 0.7, 1, _ink)
	_c.draw_rect(Rect2(0, 312, SIZE.x, 90), _ink)
	_lantern(Vector2(176, 318), 1.1, false)
	var seat := 284.0
	var lean := 5.0 * sin(u * 1.3)
	var left := fmod(u, 3.6) < 1.8                    # whose turn it is to have a bite taken
	# The policeman, the robber, both with an arm for the duck between them.
	for m: Array in [["police", 336.0, 1.0], ["robber", 492.0, -1.0]]:
		var x: float = m[1] + lean * m[2] * 0.6
		var d: float = m[2]
		var chest := Vector2(0, -58)
		_limb(Vector2(m[1], seat), Vector2(x, seat - 58), 44)
		_limb(Vector2(x - 17, seat - 52), Vector2(x + 17, seat - 52), 26)
		var head := Vector2(x, seat - 92)
		_limb(Vector2(x, seat - 58), head, 15)
		_dot(head, 21, _ink)
		_dot(head + Vector2(d * 21, 4), 6, _ink)
		if m[0] == "police":
			_c.draw_colored_polygon(_at_points(head, Vector2(d, 1) * 1.5, Vector2.ZERO, [Vector2(-20, -7), Vector2(-14, -10), Vector2(-12, -26), Vector2(-4, -35), Vector2(5, -35), Vector2(13, -25), Vector2(15, -9), Vector2(22, -5)]), _ink)
		else:
			_c.draw_colored_polygon(_at_points(head, Vector2(d, 1) * 1.5, Vector2.ZERO, [Vector2(-16, -5), Vector2(-14, -14), Vector2(-2, -19), Vector2(12, -15), Vector2(25, -7), Vector2(24, -4)]), _ink)
		var up := 1.0 if left == (m[0] == "police") else 0.25
		var hand := Vector2(x + d * 46, seat - 66 - 34 * up)
		_limb(Vector2(x + d * 18, seat - 50), Vector2(x + d * 38, seat - 40), 13)
		_limb(Vector2(x + d * 38, seat - 40), hand, 11)
		_donut(hand + Vector2(d * 4, -14), 12, 11, 1.0 if d > 0 else 3.4, true)
	_duck(Vector2(414, seat + 6), 1.75, -1.0 if left else 1.0, 0.0, {"nod": 5.0 * absf(sin(u * 5.0)), "blink": fmod(u, 2.1) < 0.12})
	_bench(Vector2(452, GROUND + 12), 0.0, 2.35, 0.7)
	if u > 3.4:      # the free place
		var glint := 0.5 + 0.5 * sin(u * 4.0)
		_star(Vector2(568, seat - 88), 9 + 6 * glint, Color(1, 1, 0.92, 0.95 * _in(u, 3.4)))
	for k in 6:
		var h := fmod(u * 0.3 + k * 0.167, 1.0)
		_heart(Vector2(414 + 46 * sin(k * 2.4) + 12 * sin(u * 2.0 + k), 130 - 120 * h), 8 + 4 * sin(k * 1.7), Color(0.86, 0.16, 0.28, sin(h * PI)))
	_text("ENDE", 716, 112, 72, Color(_ink, _in(u, 0.8)))
	_text("Bank frei!", 716, 158, 34, Color("8a2430", _in(u, 3.4)))
	_iris(Vector2(420, 190), u, 7.7, 8.7)
	_iris_in(Vector2(440, 230), u)


# --- Who is in it ------------------------------------------------------------------------

## Somebody on two legs, feet at `p`, about 120 high. d: looks right (1) or left (-1); `step`: the walk's phase.
func _person(p: Vector2, s: float, d: float, step: float, o: Dictionary) -> void:
	var stride: float = o.get("stride", 0.6)
	var crouch: float = o.get("crouch", 0.0)
	var lean: float = o.get("lean", 0.0)
	var k := Vector2(d, 1.0) * s
	var hip := Vector2(0, -52 + crouch * 16 - 3.0 * absf(sin(step)) * minf(stride * 2.0, 1.0))
	for i in 2:
		var a := sin(step + i * PI) * stride * 0.85 + crouch * 0.8
		var bend := maxf(0.0, -cos(step + i * PI)) * stride * 1.5 + crouch * 1.5
		if stride < 0.05:
			a = 0.1 - 0.2 * i + crouch * 0.8
		var knee := hip + Vector2(sin(a), cos(a)) * 26.0
		var foot := knee + Vector2(sin(a - bend), cos(a - bend)) * 26.0
		foot.y = minf(foot.y, 0.0)
		_limb(p + hip * k, p + knee * k, 12 * s)
		_limb(p + knee * k, p + foot * k, 9 * s)
		_limb(p + foot * k, p + (foot + Vector2(11, 0)) * k, 8 * s)
	var chest := hip + Vector2(sin(lean), -cos(lean)) * 36.0
	_limb(p + hip * k, p + chest * k, 25 * s)
	_head_and_arms(p, k, s, hip, chest, step, o)


func _head_and_arms(p: Vector2, k: Vector2, s: float, hip: Vector2, chest: Vector2, step: float, o: Dictionary) -> void:
	var head := chest + Vector2(4, -26)
	_dot(p + head * k, 14 * s, _ink)
	_dot(p + (head + Vector2(15, 3)) * k, 4.5 * s, _ink)
	_limb(p + chest * k, p + head * k, 9 * s)
	var sh := chest + Vector2(0, -4)
	match o.get("arms", "swing"):
		"carry":
			for x: float in [-15.0, 17.0]:
				_limb(p + sh * k, p + (sh + Vector2(x, -16)) * k, 8 * s)
				_limb(p + (sh + Vector2(x, -16)) * k, p + (sh + Vector2(x * 0.9, -46)) * k, 7 * s)
		"sneak":
			for i in 2:
				var h := sh + Vector2(27 - i * 9, -5 + 4 * sin(step * 2.0 + i))
				_limb(p + sh * k, p + (sh + Vector2(14 - i * 6, 7)) * k, 8 * s)
				_limb(p + (sh + Vector2(14 - i * 6, 7)) * k, p + h * k, 7 * s)
				_limb(p + h * k, p + (h + Vector2(3, 9)) * k, 6 * s)
		"reach":
			_limb(p + sh * k, p + (sh + Vector2(30, 22)) * k, 8 * s)
			_limb(p + sh * k, p + (sh + Vector2(22, 30)) * k, 8 * s)
		"baton":
			var a := sin(step * 1.0) * 0.5
			var hand := sh + Vector2(20, -26 + 6 * a)
			_limb(p + sh * k, p + (sh + Vector2(17, -6)) * k, 8 * s)
			_limb(p + (sh + Vector2(17, -6)) * k, p + hand * k, 7 * s)
			_limb(p + hand * k, p + (hand + Vector2(16 * cos(a - 0.9), 24 * sin(a - 0.9))) * k, 5 * s)
			_limb(p + sh * k, p + (sh + Vector2(-16, 14 - 10 * a)) * k, 8 * s)
		"fly":
			_limb(p + sh * k, p + (sh + Vector2(30, -20)) * k, 8 * s)
			_limb(p + sh * k, p + (sh + Vector2(-28, -22)) * k, 8 * s)
		_:
			for i in 2:
				var a := sin(step + i * PI) * 0.8
				_limb(p + sh * k, p + (sh + Vector2(sin(a) * 26, cos(a) * 26)) * k, 8 * s)
	_dress(p, k, s, hip, chest, head, o.get("who", ""))


## What tells them apart in the shadows: cap, mask and striped shirt; helmet, buttons and moustache.
func _dress(p: Vector2, k: Vector2, s: float, hip: Vector2, chest: Vector2, head: Vector2, who: String) -> void:
	if who == "robber":
		_c.draw_colored_polygon(_at_points(p, k, head, [Vector2(-16, -5), Vector2(-14, -14), Vector2(-2, -19), Vector2(12, -15), Vector2(25, -7), Vector2(24, -4)]), _ink)
		_c.draw_line(p + (head + Vector2(0, -1)) * k, p + (head + Vector2(13, 0)) * k, CREAM, 5.0 * s)
		_dot(p + (head + Vector2(8, -0.5)) * k, 2.0 * s, _ink)
		for i in 3:
			var c := hip.lerp(chest, 0.25 + i * 0.3)
			_c.draw_line(p + (c + Vector2(-11, 0)) * k, p + (c + Vector2(11, 1)) * k, Color(CREAM, 0.85), 3.0 * s)
	elif who == "police":
		_c.draw_colored_polygon(_at_points(p, k, head, [Vector2(-20, -7), Vector2(-14, -10), Vector2(-12, -26), Vector2(-4, -35), Vector2(5, -35), Vector2(13, -25), Vector2(15, -9), Vector2(22, -5)]), _ink)
		_star(p + (head + Vector2(5, -20)) * k, 5.5 * s, CREAM)
		_dot(p + (head + Vector2(9, -1)) * k, 2.2 * s, CREAM)
		_limb(p + (head + Vector2(12, 8)) * k, p + (head + Vector2(22, 10)) * k, 4 * s)
		_dot(p + hip.lerp(chest, 0.45) * k + Vector2(5, 0) * k, 16 * s, _ink)
		for i in 3:
			_dot(p + (hip.lerp(chest, 0.15 + i * 0.32) + Vector2(12, 0)) * k, 2.0 * s, CREAM)


## The duck, feet at `p`: ring round the neck, an eye for everything.
func _duck(p: Vector2, s: float, d: float, step: float, o: Dictionary) -> void:
	var k := Vector2(d, 1.0) * s
	var stride: float = o.get("stride", 0.0)
	var wing: float = o.get("wing", 0.0)
	var nod := Vector2(o.get("nod", 0.0), o.get("nod", 0.0) * 0.8)
	for i in 2:
		var a := sin(step + i * PI) * stride
		var hip := Vector2(-2 + i * 7, -14)
		var foot := hip + Vector2(sin(a) * 15, 14 - maxf(0.0, cos(a * 1.4 + 0.2)) * 0.0 - absf(sin(a)) * 3.0)
		_limb(p + hip * k, p + foot * k, 3.5 * s)
		_limb(p + foot * k, p + (foot + Vector2(9, 0)) * k, 4 * s)
	var body := PackedVector2Array()
	for v: Vector2 in [Vector2(-40, -44), Vector2(-28, -36), Vector2(-14, -39), Vector2(4, -39), Vector2(18, -36), Vector2(26, -27), Vector2(23, -16), Vector2(10, -9), Vector2(-12, -9), Vector2(-26, -17), Vector2(-33, -30)]:
		body.append(p + v * k)
	_c.draw_colored_polygon(body, _ink)
	_limb(p + Vector2(17, -30) * k, p + (Vector2(20, -50) + nod) * k, 11 * s)
	var head := Vector2(22, -57) + nod
	_dot(p + head * k, 10.5 * s, _ink)
	_c.draw_colored_polygon(_at_points(p, k, head, [Vector2(8, -5), Vector2(25, 0), Vector2(24, 4), Vector2(8, 6)]), _ink)
	_c.draw_line(p + (Vector2(13, -44) + nod * 0.6) * k, p + (Vector2(25, -43) + nod * 0.6) * k, CREAM, 2.6 * s)
	if not o.get("blink", false):
		_dot(p + (head + Vector2(3, -3)) * k, 2.6 * s, CREAM)
	if wing > 0.02:
		_c.draw_colored_polygon(_at_points(p, k, Vector2(0, -32), [Vector2(12, 2), Vector2(-14, 4), Vector2(-34, -10 - 44 * wing), Vector2(-20, -8 - 40 * wing), Vector2(-14, -14 - 44 * wing), Vector2(-4, -6 - 30 * wing)]), _ink)
	else:
		_c.draw_polyline(PackedVector2Array([p + Vector2(12, -29) * k, p + Vector2(2, -20) * k, p + Vector2(-14, -20) * k, p + Vector2(-25, -28) * k]), Color(CREAM, 0.55), 1.8 * s, true)


## The moon takes sides.
func _moon(p: Vector2, r: float, look: float, mouth: String, wink: bool) -> void:
	for k in 4:
		_dot(p, r + 12 + k * 14, Color(0.85, 0.92, 1.0, 0.07))
	_dot(p, r, Color("f3ecca"))
	for c: Array in [[-52, -42, 15], [48, -58, 11], [62, 22, 13], [-68, 30, 9], [6, 76, 12]]:
		_dot(p + Vector2(c[0], c[1]) * r / 104.0, c[2] * r / 104.0, Color("dcd2a4"))
	for s: float in [-1.0, 1.0]:
		var e := p + Vector2(s * 30, -16) * r / 104.0
		if wink and s > 0:
			_c.draw_arc(e, 11, 0.2, PI - 0.2, 10, Color("4a4030"), 4.0, true)
		else:
			_oval(e, Vector2(11, 14), Color("fffdf0"))
			_dot(e + Vector2(look * 14, 3), 5.5, Color("2a2418"))
		_c.draw_line(e + Vector2(-13, -22 - (6 if mouth == "o" else 0)), e + Vector2(13, -22 - (6 if mouth == "o" else 0) + s * -3), Color("8a7c50"), 4.0)
	_limb_in(p + Vector2(0, -4), p + Vector2(4, 14), 9, Color("dcd2a4"))
	match mouth:
		"o": _oval(p + Vector2(0, 44), Vector2(10, 14), Color("5a3a30"))
		"grin":
			var pts := PackedVector2Array()
			for i in 13:
				pts.append(p + Vector2(-38 + i * 6.33, 32 + 24 * sin(i / 12.0 * PI)))
			_c.draw_colored_polygon(pts, Color("5a3a30"))
			_c.draw_line(p + Vector2(-30, 36), p + Vector2(30, 36), Color("fffdf0"), 6.0)
		_: _c.draw_arc(p + Vector2(0, 22), 30, 0.5, PI - 0.5, 16, Color("5a3a30"), 5.0, true)


# --- Things ------------------------------------------------------------------------------

## A park bench, the middle of its feet at `p`.
func _bench(p: Vector2, rot: float, s: float, low := 1.0) -> void:
	_c.draw_set_transform_matrix(_base * Transform2D(rot, Vector2(s, s * low), 0.0, p))
	for i in 3:
		_c.draw_rect(Rect2(-63, -70 + i * 12, 126, 8), _ink)
	_c.draw_rect(Rect2(-65, -30, 130, 8), _ink)
	for x: float in [-50.0, 50.0]:
		_c.draw_line(Vector2(x, -70), Vector2(x, 0), _ink, 6.0)
		_c.draw_line(Vector2(x * 1.02, -26), Vector2(x * 1.16, 0), _ink, 5.0)
		_c.draw_arc(Vector2(x * 1.08, -40), 9, PI, TAU + 0.8, 12, _ink, 4.5)
	_c.draw_set_transform_matrix(_base)


func _tree(p: Vector2, s: float, kind: int, col: Color) -> void:
	_c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 4) * s, p + Vector2(-5, -70) * s, p + Vector2(5, -70) * s, p + Vector2(10, 4) * s]), col)
	if kind == 1:
		for i in 4:
			var y := -34.0 - i * 34.0
			var w := 46.0 - i * 9.0
			_c.draw_colored_polygon(PackedVector2Array([p + Vector2(-w, y) * s, p + Vector2(0, y - 58) * s, p + Vector2(w, y) * s]), col)
		return
	_c.draw_line(p + Vector2(0, -56) * s, p + Vector2(-26, -92) * s, col, 6 * s)
	_c.draw_line(p + Vector2(0, -60) * s, p + Vector2(24, -98) * s, col, 6 * s)
	for c: Array in [[0, -120, 40], [-34, -100, 30], [35, -104, 31], [-20, -146, 30], [22, -148, 28], [-52, -118, 19], [54, -122, 18], [2, -170, 20]]:
		_dot(p + Vector2(c[0], c[1]) * s, c[2] * s, col)


func _lantern(p: Vector2, s: float, lit: bool) -> void:
	if lit:
		for k in 4:
			_dot(p + Vector2(0, -146) * s, (58 - k * 13) * s, Color(1, 0.92, 0.62, 0.12))
	_c.draw_line(p, p + Vector2(0, -132) * s, _ink, 6 * s)
	_c.draw_line(p + Vector2(-10, 0) * s, p + Vector2(10, 0) * s, _ink, 9 * s)
	_c.draw_line(p + Vector2(-13, -128) * s, p + Vector2(13, -128) * s, _ink, 4 * s)
	_c.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, -130) * s, p + Vector2(-13, -158) * s, p + Vector2(13, -158) * s, p + Vector2(8, -130) * s]), Color("fff2b8") if lit else _ink)
	_c.draw_colored_polygon(PackedVector2Array([p + Vector2(-17, -157) * s, p + Vector2(0, -172) * s, p + Vector2(17, -157) * s]), _ink)


## Houses that pass by, the same ones at the same place.
func _houses(shift: float, y: float, low: float, high: float, w: float, col: Color, lit: Color) -> void:
	var first := floori(shift / w)
	for i in int(SIZE.x / w) + 2:
		var n := first + i
		var x := n * w - shift
		var h := lerpf(low, high, _hash(n * 1.7))
		_c.draw_rect(Rect2(x, y - h, w - 5, h), col)
		var top := y - h
		match int(_hash(n * 3.1) * 3.0):
			0: _c.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, top + 1), Vector2(x + w * 0.5 - 2, top - w * 0.4), Vector2(x + w - 1, top + 1)]), col)
			1:
				for k in 3:
					_c.draw_rect(Rect2(x + k * w * 0.13, top - (k + 1) * w * 0.1, w - 5 - k * w * 0.26, w * 0.11), col)
			_: _c.draw_rect(Rect2(x + w * 0.62, top - 16, w * 0.13, 18), col)
		var cols := maxi(2, int(w / 30.0))
		for r in int(h / 34.0):
			for c in cols:
				if _hash(n * 13.0 + r * 5.3 + c * 2.9) > 0.45:
					_c.draw_rect(Rect2(x + (c + 0.5) * (w - 5) / cols - 6, top + 12 + r * 34, 12, 17), lit)


## His roadster, the middle between the wheels at `p`; `spin`: how far the wheels have turned.
func _roadster(p: Vector2, spin: float, u: float, driven: bool, ducks: bool) -> void:
	_c.draw_polygon(PackedVector2Array([p + Vector2(98, -48), p + Vector2(330, -74), p + Vector2(330, 0)]),
		PackedColorArray([Color(1, 0.95, 0.7, 0.55), Color(1, 0.95, 0.7, 0.0), Color(1, 0.95, 0.7, 0.0)]))
	if driven:
		_bench(p + Vector2(-84, -54), -0.06 + 0.03 * sin(u * 13.0), 0.62)
		var low := 14.0 if ducks else 0.0
		var hip := Vector2(-22, -46)
		var chest := Vector2(-20, -78 + low)
		_limb(p + hip, p + chest, 25)
		_dress_bust(p, hip, chest, "robber")
		_limb(p + chest + Vector2(2, 0), p + Vector2(4, -66), 8)
		_limb(p + Vector2(4, -66), p + Vector2(14, -70), 7)
		var scarf := PackedVector2Array()
		for i in 9:
			scarf.append(p + chest + Vector2(-2 - i * 10, -8 - i * 1.5 + (2.0 + i) * sin(u * 15.0 - i * 0.9)))
		_c.draw_polyline(scarf, Color(CREAM, 0.9), 7.0, true)
	var body := PackedVector2Array()
	for v: Vector2 in [Vector2(-104, -20), Vector2(-112, -38), Vector2(-100, -54), Vector2(-54, -56), Vector2(-44, -44), Vector2(8, -44), Vector2(20, -60), Vector2(30, -58), Vector2(34, -50), Vector2(92, -48), Vector2(100, -40), Vector2(100, -18)]:
		body.append(p + v)
	_c.draw_colored_polygon(body, _ink)
	_c.draw_line(p + Vector2(24, -56), p + Vector2(15, -88), _ink, 4.0, true)
	_c.draw_arc(p + Vector2(8, -70), 9, 0, TAU, 14, _ink, 3.0, true)
	_dot(p + Vector2(102, -48), 9, _ink)
	_dot(p + Vector2(105, -48), 6, Color("fff2b8"))
	_c.draw_line(p + Vector2(-46, -36), p + Vector2(84, -36), Color(CREAM, 0.35), 2.0)
	for x: float in [-70.0, 66.0]:
		_c.draw_arc(p + Vector2(x, -18), 29, PI + 0.2, TAU - 0.1, 16, _ink, 8.0, true)
		_wheel(p + Vector2(x, -20), 20, spin)


## The police wagon: an open box full of policemen; for a while they drive under a bed sheet.
func _wagon(p: Vector2, u: float, blind: bool, shake: float) -> void:
	_c.draw_polygon(PackedVector2Array([p + Vector2(96, -46), p + Vector2(300, -70), p + Vector2(300, 0)]),
		PackedColorArray([Color(1, 0.95, 0.7, 0.4), Color(1, 0.95, 0.7, 0.0), Color(1, 0.95, 0.7, 0.0)]))
	for i in 4:
		var at := Vector2(-74 + i * 36, -58 - (6 + i % 2 * 4) * absf(sin(u * 10.0 + i * 1.3)) * shake)
		var hip := at + Vector2(0, 22)
		_limb(p + hip, p + at + Vector2(0, -14), 23)
		_dress_bust(p, hip, at + Vector2(0, -14), "police")
		if i == 3:
			var a := sin(u * 12.0) * 0.5 * (shake + 0.3)
			_limb(p + at + Vector2(4, -14), p + at + Vector2(30, -34), 8)
			_limb(p + at + Vector2(30, -34), p + at + Vector2(30 + 26 * cos(a - 1.0), -34 + 26 * sin(a - 1.0)), 5)
	if blind:
		var pts := PackedVector2Array([p + Vector2(-104, -40)])
		for i in 13:
			pts.append(p + Vector2(-104 + i * 13.5, -108 - 20 * absf(sin(i * 0.55 + 0.4)) - 5 * sin(u * 12.0 + i)))
		pts.append(p + Vector2(62, -40 + 6 * sin(u * 9.0)))
		pts.append(p + Vector2(20, -48))
		pts.append(p + Vector2(-30, -38 + 5 * sin(u * 8.0)))
		_c.draw_colored_polygon(pts, Color("f6dcd8"))
	var body := PackedVector2Array()
	for v: Vector2 in [Vector2(-112, -18), Vector2(-112, -56), Vector2(54, -56), Vector2(60, -44), Vector2(92, -44), Vector2(98, -36), Vector2(98, -18)]:
		body.append(p + v)
	_c.draw_colored_polygon(body, _ink)
	_text("POLIZEI", p.x - 4, p.y - 37, 17, Color(CREAM, 0.9))
	_dot(p + Vector2(98, -46), 7, Color("fff2b8"))
	for x: float in [-72.0, 66.0]:
		_wheel(p + Vector2(x, -18), 20, u * 14.0 * shake)


func _dress_bust(p: Vector2, hip: Vector2, chest: Vector2, who: String) -> void:
	var head := chest + Vector2(4, -26)
	_dot(p + head, 14, _ink)
	_dot(p + head + Vector2(15, 3), 4.5, _ink)
	_limb(p + chest, p + head, 9)
	_dress(p, Vector2.ONE, 1.0, hip, chest, head, who)


func _wheel(p: Vector2, r: float, spin: float) -> void:
	_dot(p, r, _ink)
	_c.draw_arc(p, r * 0.7, 0, TAU, 20, Color(CREAM, 0.6), 2.0, true)
	for k in 3:
		var v := Vector2.RIGHT.rotated(spin + k * PI / 3) * r * 0.66
		_c.draw_line(p - v, p + v, Color(CREAM, 0.5), 1.8, true)


func _donut(p: Vector2, r: float, thick: float, spin: float, bitten: bool) -> void:
	var from := 0.7 if bitten else 0.0
	_c.draw_arc(p, r, from, TAU, 48, _ink, thick, true)
	_c.draw_arc(p, r, from + 0.08, TAU - 0.08 if bitten else TAU, 48, Color("f7a8c0"), thick * 0.62, true)
	for k in int(8 + r / 5.0):
		var a := spin + k * 2.4
		if bitten and fposmod(a, TAU) < 0.9:
			continue
		var q := p + Vector2.RIGHT.rotated(a) * (r + thick * 0.2 * sin(k * 1.9))
		_c.draw_line(q, q + Vector2.RIGHT.rotated(k * 1.3) * thick * 0.17, [CREAM, Color("ffe07a"), Color("c8485a")][k % 3], maxf(1.5, thick * 0.09), true)


## In the hole of the donut: his legs kick on one side, the head looks out on the other.
func _stuck(d: Vector2, u: float) -> void:
	var tired := exp(-(u - 9.8) * 0.5)
	for i in 2:
		var a := sin(u * 15.0 * tired + i * 2.0) * 0.5
		var hip := d + Vector2(-60, 6)
		var knee := hip + Vector2(-54, 4 - i * 6 + 26 * a)
		var foot := knee + Vector2(-34, 22 * cos(a * 3.0) - 6)
		_limb(hip, knee, 14)
		_limb(knee, foot, 11)
		_limb(foot, foot + Vector2(2, -12), 9)
	_limb(d + Vector2(-62, 6), d + Vector2(92, -8), 32)
	for i in 5:
		_c.draw_line(d + Vector2(-30 + i * 14, -18 - i), d + Vector2(-28 + i * 14, 16 - i), Color(CREAM, 0.85), 3.5)
	var head := d + Vector2(130, -20 + 3 * sin(u * 9.0))
	_limb(d + Vector2(96, -10), head, 12)
	_dot(head, 14, _ink)
	_dot(head + Vector2(15, 3), 4.5, _ink)
	_dress(Vector2.ZERO, Vector2.ONE, 1.0, Vector2(-900, 0), Vector2(-900, 0), head, "robber")
	for i in 2:
		_limb(d + Vector2(108, -4), d + Vector2(128 + i * 8, 26 + i * 6 + 9 * sin(u * 13.0 * tired + i * 2.0)), 9)


func _cloth(p: Vector2, what: String, u: float) -> void:
	var w := sin(u * 5.0 + p.x * 0.01) * 6.0
	match what:
		"sheet": _c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(62, 2), p + Vector2(60 + w, 62), p + Vector2(28 + w, 56), p + Vector2(-2 + w, 62)]), Color("f6dcd8"))
		"shirt": _c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(40, 0), p + Vector2(56 + w, 30), p + Vector2(44 + w, 34), p + Vector2(38, 16), p + Vector2(38 + w, 48), p + Vector2(2 + w, 48),
			p + Vector2(2, 16), p + Vector2(-6 + w, 34), p + Vector2(-16 + w, 30)]), Color("e8b8c0"))
		"pants": _c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(38, 0), p + Vector2(42 + w, 58), p + Vector2(28 + w, 58), p + Vector2(19, 20), p + Vector2(10 + w, 58), p + Vector2(-4 + w, 58)]), Color("f6dcd8"))


# --- Drawing -------------------------------------------------------------------------------

func _scaled(by := Transform2D.IDENTITY) -> void:
	_base = by
	_c.draw_set_transform_matrix(by)


func _sky(top: Color, low: Color) -> void:
	_c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]), PackedColorArray([top, top, low, low]))


func _hills(y: float, h: float, shift: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, SIZE.y)])
	for i in 45:
		var x := i * 20.0 + shift
		pts.append(Vector2(i * 20.0, y - h * (0.5 + 0.5 * sin(x * 0.0075)) - h * 0.3 * sin(x * 0.019 + 1.0)))
	pts.append(SIZE)
	_c.draw_colored_polygon(pts, col)


func _rays(p: Vector2, col: Color, turn: float) -> void:
	for k in 14:
		var a := turn + k * TAU / 14.0
		_c.draw_colored_polygon(PackedVector2Array([p, p + Vector2.RIGHT.rotated(a) * 700.0, p + Vector2.RIGHT.rotated(a + 0.2) * 700.0]), col)


func _dot(p: Vector2, r: float, col: Color) -> void:
	_c.draw_circle(p, r, col, true, -1.0, true)


func _oval(p: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		pts.append(p + Vector2(cos(k * TAU / 28.0) * r.x, sin(k * TAU / 28.0) * r.y))
	_c.draw_colored_polygon(pts, col)


func _limb(a: Vector2, b: Vector2, w: float) -> void:
	_limb_in(a, b, w, _ink)


func _limb_in(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	_c.draw_line(a, b, col, w, true)
	_dot(a, w * 0.5, col)
	_dot(b, w * 0.5, col)


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		pts.append(p + Vector2.UP.rotated(k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
	_c.draw_colored_polygon(pts, col)


func _heart(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := k * TAU / 24.0
		pts.append(p + Vector2(16 * pow(sin(a), 3), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))) * r / 16.0)
	_c.draw_colored_polygon(pts, col)


func _at_points(p: Vector2, k: Vector2, o: Vector2, list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in list:
		out.append(p + (o + v) * k)
	return out


func _text(line: String, x: float, y: float, height: float, col: Color, shade := false) -> void:
	if col.a <= 0.01:
		return
	var px := maxi(8, int(height))
	var w := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if shade:
		_c.draw_string(_font, Vector2(x - w * 0.5 + 3, y + 3), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(_ink, col.a))
	_c.draw_string(_font, Vector2(x - w * 0.5, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## The black card with its frame.
func _frame() -> void:
	_c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color("120b08"))
	_c.draw_rect(Rect2(34, 26, SIZE.x - 68, SIZE.y - 52), Color(CREAM, 0.75), false, 3.0)
	_c.draw_rect(Rect2(43, 35, SIZE.x - 86, SIZE.y - 70), Color(CREAM, 0.4), false, 1.5)
	for x: float in [34.0, SIZE.x - 34.0]:
		for y: float in [26.0, SIZE.y - 26.0]:
			_dot(Vector2(x, y), 15, Color("120b08"))
			_c.draw_arc(Vector2(x, y), 15, 0, TAU, 24, Color(CREAM, 0.75), 2.5, true)
			_star(Vector2(x, y), 8, Color("e8bc5a"))


func _curl(p: Vector2, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for k in 22:
			var a := k / 21.0
			pts.append(p + Vector2(s * (12 + a * 90), 9 * sin(a * PI * 2.0) * (1.0 - a)))
		_c.draw_polyline(pts, col, 2.5, true)
	_star(p, 8, col)


## The picture closes round `p` between the seconds `from` and `to`.
func _iris(p: Vector2, u: float, from: float, to: float) -> void:
	if u >= from:
		_hole(p, 540.0 * (1.0 - smoothstep(from, to, u)))


func _iris_in(p: Vector2, u: float) -> void:
	if u < 0.9:
		_hole(p, 760.0 * smoothstep(0.0, 0.9, u))


func _hole(p: Vector2, r: float) -> void:
	if r < 2.0:
		_c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color.BLACK)
	else:
		_c.draw_arc(p, r + 600.0, 0, TAU, 72, Color.BLACK, 1200.0)


static func _in(u: float, from: float) -> float:
	return smoothstep(from, from + 0.5, u)


## A jump round second `at`, `half` its half length: 0 … 1 … 0.
static func _hop(u: float, at: float, half: float) -> float:
	return maxf(0.0, 1.0 - pow((u - at) / half, 2.0))


static func _hash(n: float) -> float:
	return fposmod(sin(n * 127.1) * 43758.5453, 1.0)
