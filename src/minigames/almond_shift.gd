class_name AlmondShift
extends Minigame
## Der müde Budenbesitzer: Mandel-Manni is tired in the afternoon; the player takes over his stand and sees it from
## behind the counter. Over every customer hangs what they want: a small or a big bag, some with a cinnamon stick. Take
## the bag, sprinkle cinnamon or not, hand it over. Eight customers, none of them waits for ever. Manni naps on a
## bench meanwhile.

const CUSTOMERS := 8
const PATIENCE := 11.0       # seconds the first one waits; the last one a third less
const PAY := 150             # per right order (cents)
## What the customer says to the right and to a wrong bag (VoiceLines: the crowd has these lines).
const RIGHT_LINES := ["Danke!", "Lecker!", "Genau so!"]
const WRONG_LINES := ["Das wollte ich nicht …", "Hm, na gut.", "Falsche Tüte!"]

## Where they stand in line, on the counter's own grid (+Z towards them, +X is on the left of the picture).
const LINE := [Vector3(0.0, 0, 1.72), Vector3(-0.85, 0, 2.75), Vector3(-1.6, 0, 3.75), Vector3(-2.2, 0, 4.85)]

var served := 0
var right := 0
var _order := {}             # {"size": "klein"|"groß", "cinnamon": bool}
var _pick := {}              # what is in the hand
var _left := PATIENCE
var _customer: GameExtra     # the one at the counter
var _voice := ""             # … and how they sound
var _line: Array[GameExtra] = []
var _voices: Array[String] = []
var _came := 0               # how many have joined the line so far
var _pips: Array[int] = []
var _bags := {}              # size -> the bag in the hand
var _cinnamon: Node3D        # the shaker
var _shake := 0.0
var _hand := 0.0             # the bag's way into the picture, 0..1
var _give := -1.0            # … and over the counter
var _origin := Transform3D() # the counter: +Z towards the customer
var _buttons := {}
var _brown: MeshInstance3D   # cinnamon on the almonds
var _fist: MeshInstance3D


func _init() -> void:
	title = "Schicht am Mandelstand"
	host_id = "manni"
	tap_anywhere = false


func describe() -> String:
	return "Mandel-Manni ist nachmittags müde: Übernimm seinen Stand und bediene acht Kunden richtig. Lohn: Geld und Tickets."


func goal_done() -> bool:
	return GameState.stat("shift_best") >= 6


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Sie sehen müde aus. Soll ich übernehmen?"


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.fair != null and tired_now()


func host_available() -> bool:
	return super() and tired_now()


## Manni is tired between three and six in the afternoon (once a day).
static func tired_now() -> bool:
	var h := Clock.hour()
	return h >= 15.0 and h < 18.0 and not GameState.done_today("shift_day")


func begin() -> void:
	served = 0
	right = 0
	_give = -1.0
	_hand = 0.0
	_pips.assign([0, 0, 0, 0, 0, 0, 0, 0])
	GameState.mark_today("shift_day")
	var b: Dictionary = world.fair.booths["almonds"]
	var vendor: Vector3 = b["vendor"]
	var counter: Vector3 = b["pos"]
	actor.teleport(vendor)
	actor.face(counter, true)
	actor.visible = false
	var h := host()
	if h:
		var seat := world.find_free_seat(counter, h, 40.0)
		if seat:
			h.teleport(seat.approach_point())
			h.sit_on(seat)
			h.anim = "sleep"
	var out := counter - vendor
	out.y = 0.0
	out = out.normalized()
	# The stand's pan is in the way of whoever looks over the counter: the game sets its own things out.
	var deco: Node3D = world.fair.booth_deco.get("almonds")
	if deco:
		deco.visible = false
	_origin = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(counter.x, world.map.height_at(counter.x, counter.z), counter.z) - out * 0.95)
	look(_origin * Vector3(0, 1.72, -1.25), _origin * Vector3(0, 1.22, 1.2))
	zoom(56.0)
	lamp(_origin * Vector3(-0.7, 2.4, -0.5), 1.7, 4.2, Color("ffdcaa"))
	_set_out()
	keep_clear(_origin * Vector3(-0.6, 0, 3.0), 3.2)
	_customer = null
	_line.clear()
	_voices.clear()
	_came = 0
	for i in LINE.size():
		_join(_origin * LINE[i])
	_buttons = {
		"klein": add_button("Klein", func() -> void: take("klein"), 156, "1"),
		"groß": add_button("Groß", func() -> void: take("groß"), 156, "2"),
		"zimt": add_button("Zimt", func() -> void: sprinkle(), 156, "3")}
	GameHud.picture(_buttons["klein"], "bag_small")
	GameHud.picture(_buttons["groß"], "bag_big")
	GameHud.picture(_buttons["zimt"], "cinnamon")
	main_button("Reichen")
	hud.bubbles.icon = 62.0
	hint("Was über dem Kopf steht, kommt in die Tüte")
	_next_customer()


## Somebody joins the line's end (from `at`).
func _join(at: Vector3) -> void:
	if _came >= CUSTOMERS:
		return
	var def := Cast.city_kid(rng.randi() % 8, rng) if _came % 4 == 2 else Cast.visitor(rng.randi() % 40, rng)
	_came += 1
	var who := GameExtra.new(def["look"])
	scene.add_child(who)
	who.place(at, _origin.basis.get_euler().y + PI)
	_line.append(who)
	_voices.append(def["voice"])
	_move_up()


## Everybody to their place in the line.
func _move_up() -> void:
	for i in _line.size():
		var goal: Vector3 = _origin * (LINE[mini(i, LINE.size() - 1)] as Vector3)
		if _line[i].global_position.distance_to(goal) > 0.05:
			_line[i].go(goal, _origin.basis.get_euler().y + PI, 1.9)


## On the counter: the copper pan full of almonds, two stacks of paper bags, the cinnamon shaker.
func _set_out() -> void:
	var kit := MeshKit.new()
	kit.use("nosnow")
	kit.smooth = true
	var pan := Vector3(-0.92, 1.12, -0.28)
	kit.use("lacquer", 0.3)
	kit.translate(pan)
	kit.lathe(PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.3, 0.03), Vector2(0.4, 0.13), Vector2(0.43, 0.24), Vector2(0.45, 0.245), Vector2(0.44, 0.22), Vector2(0.41, 0.12), Vector2(0.3, 0.05), Vector2(0.0, 0.04)]), 34, Color("d88a4a"))
	kit.use("nosnow")
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for k in 110:
		var a := k * 2.4
		var d := 0.37 * sqrt((k + 0.5) / 110.0)
		kit.push(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.7, 0.7)), Vector3(cos(a) * d, 0.2 + 0.07 * (1.0 - d / 0.37) + r.randf() * 0.02, sin(a) * d)))
		kit.sphere(Vector3.ZERO, Vector3(0.027, 0.019, 0.042), [Color("8a4a22"), Color("a05a2a"), Color("7a3c1a"), Color("b06c34")][k % 4], 4, 7)
		kit.pop()
	kit.pop()
	put(kit.commit(), _origin)
	for e: Array in [["klein", 0.5, 0.85], ["groß", 0.86, 1.35]]:      # empty ones, one stuck on the other
		var stack := MeshKit.new()
		stack.use("nosnow")
		for k in 7:
			stack.push(Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3.ONE * float(e[2])), Vector3(e[1], 1.12 + 0.3 * float(e[2]) + k * 0.022, -0.12)))
			_bag_into(stack, false)
			stack.pop()
		put(stack.commit(), _origin)
	_cinnamon = Node3D.new()
	scene.add_child(_cinnamon)
	var sk := MeshKit.new()
	sk.smooth = true
	sk.use("lacquer", 0.3)
	sk.cylinder(Vector3.ZERO, 0.17, 0.05, 0.045, 18, Color("d4d9de"))
	sk.use("nosnow")
	sk.cylinder(Vector3(0, 0.03, 0), 0.08, 0.0515, 0.0495, 18, Color("a85a28"), false)
	sk.use("lacquer", 0.3)
	sk.lathe(PackedVector2Array([Vector2(0.048, 0.17), Vector2(0.046, 0.19), Vector2(0.03, 0.212), Vector2(0.0, 0.22)]), 18, Color("c0c6cc"))
	sk.use("nosnow")
	for k in 7:
		var a := TAU * k / 6.0
		sk.sphere(Vector3(cos(a) * 0.018 if k else 0.0, 0.2165, sin(a) * 0.018 if k else 0.0), Vector3(0.004, 0.003, 0.004), Color("2a1a10"), 3, 6)
	var sm := MeshInstance3D.new()
	sm.mesh = sk.commit()
	_cinnamon.add_child(sm)
	_bags.clear()
	for size: String in ["klein", "groß"]:
		var bk := MeshKit.new()
		bk.use("nosnow")
		_bag_into(bk, true)
		_bags[size] = put(bk.commit())
	var pk := MeshKit.new()
	pk.use("nosnow")
	pk.smooth = true
	for k in 26:
		var a := k * 2.4
		var d := 0.085 * sqrt((k + 0.5) / 26.0)
		pk.sphere(Vector3(cos(a) * d, 0.335 + 0.03 * (1.0 - d / 0.085), sin(a) * d), Vector3(0.009, 0.004, 0.009), Color("5a2408"), 3, 5)
	_brown = put(pk.commit())
	var rig := actor.rig as HumanRig
	_fist = put(GameHand.fist(rig._c("skin", HumanRig.SKIN_TONES[1]) if rig else HumanRig.SKIN_TONES[1], rig._c("top_color", Color.GRAY) if rig and rig.look.get("top", "") in ["jacket", "hoodie", "suit", "shirt", "striped"] else Color(0, 0, 0, 0)))


## A pointed paper bag, red stripes, `full` of almonds: its tip at the origin.
func _bag_into(kit: MeshKit, full: bool) -> void:
	var n := 18
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var top := 0.3
		var low := 0.0
		var ra := 0.105
		var col := Color("e8442e") if i % 3 == 0 else Color("fffaf0")
		var pa := Vector3(cos(a) * ra, top, sin(a) * ra)
		var pb := Vector3(cos(b) * ra, top, sin(b) * ra)
		kit.tri(Vector3(0, low, 0), pa, pb, col)
		kit.tri(Vector3(0, low, 0), pb, pa, Color("e8e0d0"))
	if full:
		kit.smooth = true
		for k in 24:
			var a := k * 2.4
			var d := 0.088 * sqrt((k + 0.5) / 24.0)
			kit.push(Transform3D(Basis(Vector3.UP, k * 1.7) * Basis(Vector3.RIGHT, 0.4 * (k % 3 - 1)), Vector3(cos(a) * d, 0.3 + 0.045 * (1.0 - d / 0.09), sin(a) * d)))
			kit.sphere(Vector3.ZERO, Vector3(0.02, 0.014, 0.031), [Color("8a4a22"), Color("a05a2a"), Color("b06c34")][k % 3], 4, 7)
			kit.pop()
		kit.smooth = false


## The next one steps up to the counter.
func _next_customer() -> void:
	_customer = null
	_pick = {}
	_hand = 0.0
	if served >= CUSTOMERS:
		_finish()
		return
	_order = {"size": ["klein", "groß"][rng.randi() % 2], "cinnamon": rng.randf() < 0.5}
	_left = patience()
	_customer = _line[0]
	_voice = _voices[0]
	_update()


func patience() -> float:
	return PATIENCE * lerpf(1.0, 0.62, float(served) / (CUSTOMERS - 1))


## What the customer wants, over their head.
func _show_order() -> void:
	if _customer == null or _customer.way != Vector3.INF:      # still on the way to the counter
		return
	var c := _customer
	var items := ["bag_small" if _order["size"] == "klein" else "bag_big"]
	if _order["cinnamon"]:
		items.append("cinnamon")
	hud.bubble(c, func() -> Vector3: return c.global_position + Vector3(0, c.rig.height + 0.02, 0) if is_instance_valid(c) else Vector3.INF, items, clampf(_left / patience(), 0.0, 1.0))


## A filled bag in the hand; another size replaces it.
func take(size: String) -> void:
	if not active or _give >= 0.0 or served >= CUSTOMERS:
		return
	hud.pressed()
	if _pick.get("size", "") != size:
		_hand = 0.0
	_pick["size"] = size
	Sound.play("sand", null, -6.0, 1.4)
	GameFx.burst(scene, "crumbs", _origin * Vector3(-0.7, 1.4, -0.25), Vector3.UP, 0.7, Color("a05a2a"), 0.8)
	_update()


## Cinnamon on it (or a fresh bag without).
func sprinkle() -> void:
	if not active or _give >= 0.0 or served >= CUSTOMERS:
		return
	if not _pick.has("size"):
		remind()
		return
	hud.pressed()
	if _pick.get("cinnamon", false):
		_pick["cinnamon"] = false
		_hand = 0.0
	else:
		_pick["cinnamon"] = true
		_shake = 1.0
		Sound.play("foam", null, -10.0, 1.8)
	_update()


func act() -> void:
	serve()


## Over the counter with it.
func serve() -> void:
	if not active or _customer == null or _customer.way != Vector3.INF or _give >= 0.0:
		return
	if not _pick.has("size"):
		remind()
		return
	_give = 0.0
	Sound.play("whoosh", null, -14.0, 1.2)


func _judge(ok: bool, too_late := false) -> void:
	_pips[served] = GameHud.Pips.HIT if ok else GameHud.Pips.MISS
	served += 1
	var c := _customer
	var at := c.global_position + Vector3(0, c.rig.height + 0.45, 0)
	hud.unbubble(c)
	if ok:
		right += 1
		learned()
		Sound.play("coin", null, -4.0)
		pop("+%s" % GameState.format_money(PAY), at, UiTheme.GOLD, 48)
		c.rig.emote("happy")
		Voice.say(c, _voice, RIGHT_LINES[rng.randi() % RIGHT_LINES.size()])
	else:
		Sound.play("fail", null, -8.0)
		c.rig.emote("sad")
		if too_late:
			pop("Zu lange gewartet", at, UiTheme.CREAM, 36)
		else:
			pop("Falsche Tüte", at, UiTheme.CREAM, 38)
			Voice.say(c, _voice, WRONG_LINES[rng.randi() % WRONG_LINES.size()])
		remind()
	if not too_late:
		c.rig.set_item("almond_cone")
		c.anim = "eat" if ok else "hold"
	# Off to the left with it, the others move up, somebody new comes.
	_line.pop_front()
	_voices.pop_front()
	_customer = null
	_pick = {}
	later(0.35, func() -> void:
		c.go(_origin * Vector3(4.6, 0, 2.6), 0.0, 1.7)
		_move_up()
		_next_customer())
	later(0.9, func() -> void: _join(_origin * Vector3(-4.6, 0, 5.4)))
	later(3.6, func() -> void:
		if is_instance_valid(c):
			c.queue_free())
	_update()


func _process(delta: float) -> void:
	if not active:
		return
	_shake = move_toward(_shake, 0.0, delta * 1.9)
	_hand = move_toward(_hand, 1.0 if _pick.has("size") else 0.0, delta * 5.0)
	if _give >= 0.0:
		_give += delta / 0.32
		if _give >= 1.0:
			_give = -1.0
			_judge(_pick.get("size") == _order["size"] and bool(_pick.get("cinnamon", false)) == bool(_order["cinnamon"]))
	elif _customer and served < CUSTOMERS and _customer.way == Vector3.INF:
		_left -= delta
		_show_order()
		if _left <= 0.0:
			_judge(false, true)
	_draw()


## The bag before the player, the shaker over it, both on their ways.
func _draw() -> void:
	var up := 1.0 - pow(1.0 - _hand, 3.0)
	var at := Vector3(-0.62, 0.98, -0.3).lerp(Vector3(0.0, 1.17, -0.34), up)      # out of the pan
	if _give >= 0.0:
		at = at.lerp(Vector3(0, 1.36, 0.95), smoothstep(0.0, 1.0, _give))
	for size: String in _bags:
		var m: MeshInstance3D = _bags[size]
		m.visible = _pick.get("size", "") == size and _hand > 0.0
		var k := 0.85 if size == "klein" else 1.35
		m.global_transform = _origin * Transform3D(Basis(Vector3.RIGHT, 0.12).scaled(Vector3(k, k, k)), at)
		if m.visible:
			_brown.global_transform = m.global_transform
			_fist.global_transform = _origin * Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 1.12), at + Vector3(0, 0.1 * k, 0.012 * k))
	_fist.visible = _pick.has("size") and _hand > 0.0
	_brown.visible = _pick.get("cinnamon", false) and _pick.has("size") and _shake < 0.5
	var home := Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.14, 1.12, -0.12))
	var over := Transform3D(Basis(Vector3.BACK, 2.5) * Basis(Vector3.RIGHT, 0.2), at + Vector3(0.12, 0.72 + 0.03 * sin(_shake * 40.0), 0))
	var k := sin(clampf(_shake, 0.0, 1.0) * PI)
	_cinnamon.global_transform = _origin * Transform3D(Basis(Quaternion(home.basis).slerp(Quaternion(over.basis), k)), home.origin.lerp(over.origin, k))
	if _shake > 0.3 and _shake < 0.7 and Engine.get_process_frames() % 4 == 0:
		GameFx.burst(scene, "earth", _origin * (at + Vector3(0.05, 0.6, 0)), Vector3.DOWN, 0.5, Color("8a4a1a"), 0.35)


func _update() -> void:
	set_pips(_pips)
	set_score("")
	for k: String in _buttons:
		var b: Button = _buttons[k]
		var on: bool = _pick.get("size", "") == k or k == "zimt" and _pick.get("cinnamon", false)
		b.modulate = Color(1.0, 0.86, 0.45) if on else Color.WHITE
	_main.disabled = not _pick.has("size")


func _finish() -> void:
	var money := right * PAY
	var tickets := right
	if right == CUSTOMERS:
		tickets += 5
	GameState.add_tickets(tickets, "Schicht am Mandelstand")
	GameState.set_stat_max("shift_best", right)
	var text := "%d von %d Kunden richtig bedient." % [right, CUSTOMERS]
	text += " Mandel-Manni wacht auf: „Was, schon vorbei? Danke dir!“" if right >= 5 else " Mandel-Manni gähnt: „Naja … Hauptsache, die Mandeln sind noch da.“"
	end_after(0.8, {"won": right >= 5, "money": money, "joy": 15.0 + right, "text": text})


func cleanup() -> void:
	_customer = null
	_line.clear()
	_buttons.clear()
	_bags.clear()
	var deco: Node3D = world.fair.booth_deco.get("almonds")
	if deco:
		deco.visible = true
	var h := host()
	if h:
		if h.seat:
			h.stand_up()
		h.anim = "idle"
	actor.visible = true
	var counter: Vector3 = world.fair.booths["almonds"]["pos"]
	actor.teleport(counter + (counter - world.fair.booths["almonds"]["vendor"]).normalized() * 0.6)


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		match k.keycode:
			KEY_1: take("klein")
			KEY_2: take("groß")
			KEY_3: sprinkle()
