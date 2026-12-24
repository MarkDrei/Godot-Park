class_name AstroMachine
extends ArcadeGame
## Astro-Abwehr: meteors fall on the town; move the cannon and shoot them. Big ones break in
## two. Three lives; a meteor on the ground or on the cannon costs one.

var ship_x := 120.0
var shots: Array[Vector2] = []
var rocks: Array[Dictionary] = []    # {pos, vel, r}
var lives := 3
var _cool := 0.0
var _spawn := 1.0
var _time := 0.0
var _ruins := {}                     # houses a meteor has hit
var _back := 0.0                     # the cannon's recoil


func _init() -> void:
	super()
	title = "Astro-Abwehr"
	machine = "astro"
	colour = Color("4ff3ff")


func describe() -> String:
	return "Automat in der Spielhalle: Schieß die Meteore ab, bevor sie landen. 50 Cent, Tickets nach Punkten."


func reset_game() -> void:
	ship_x = SCREEN.x * 0.5
	shots.clear()
	rocks.clear()
	lives = 3
	_cool = 0.0
	_spawn = 0.4
	_time = 0.0
	_ruins.clear()


func started() -> void:
	_main.text = "Feuer"


func stick() -> Vector2:
	return Vector2(clampf((120.0 + aim.at.x * 112.0 - ship_x) * 0.2, -1.0, 1.0), 0)


func step(dt: float) -> void:
	_time += dt
	ship_x = move_toward(ship_x, 120.0 + aim.at.x * 112.0, 340.0 * dt)
	_cool -= dt
	_back = maxf(0.0, _back - dt * 9.0)
	if keys["fire"] and _cool <= 0.0:
		_cool = 0.24
		_back = 1.0
		shots.append(Vector2(ship_x, SCREEN.y - 32.0))
		Sound.play("zap8", null, -16.0, 1.4)
		learned()
	for i in range(shots.size() - 1, -1, -1):
		shots[i].y -= 240.0 * dt
		if shots[i].y < 4.0:
			shots.remove_at(i)
	_spawn -= dt
	if _spawn <= 0.0:
		_spawn = maxf(0.45, 1.4 - _time * 0.012)
		var big := rng.randf() < 0.35
		rocks.append({"pos": Vector2(rng.randf_range(12.0, SCREEN.x - 12.0), -10.0), "kind": rng.randi() % 4,
			"vel": Vector2(rng.randf_range(-15.0, 15.0), rng.randf_range(22.0, 34.0) + _time * 0.4), "r": 9.0 if big else 5.0})
	for i in range(rocks.size() - 1, -1, -1):
		var rk: Dictionary = rocks[i]
		rk["pos"] += rk["vel"] * dt
		var p: Vector2 = rk["pos"]
		if p.x < 4.0 and rk["vel"].x < 0.0 or p.x > SCREEN.x - 4.0 and rk["vel"].x > 0.0:
			rk["vel"].x = -rk["vel"].x
		var hit := -1
		for j in shots.size():
			if shots[j].distance_to(p) < rk["r"] + 3.0:
				hit = j
		if hit >= 0:
			shots.remove_at(hit)
			rocks.remove_at(i)
			var gain := 50 if rk["r"] > 6.0 else 30
			score += gain
			points(p, gain, Color("ffe04f"))
			sparks(p, Color("ffd84a"), 8, 80.0, 2.4)
			sparks(p, Color("b07850"), 8, 55.0, 2.8, 60.0)
			Sound.play("boom8", null, -11.0, 1.25 if rk["r"] < 6.0 else 0.95)
			if rk["r"] > 6.0:
				for s: float in [-1.0, 1.0]:
					rocks.append({"pos": p + Vector2(s * 4.0, 0), "vel": Vector2(s * 28.0, rk["vel"].y * 0.8), "r": 5.0, "kind": rng.randi() % 4})
			continue
		var at_ship := absf(p.x - ship_x) < 10.0 and p.y > SCREEN.y - 28.0
		if p.y > SCREEN.y - 12.0 or at_ship:
			rocks.remove_at(i)
			lives -= 1
			_ruins[clampi(int(p.x / 20.0), 0, 11)] = _time
			jolt(1.0)
			sparks(Vector2(p.x, SCREEN.y - 12.0), Color("ff8a2a"), 16, 95.0, 3.2, 110.0)
			sparks(Vector2(p.x, SCREEN.y - 12.0), Color("ffe04f"), 8, 60.0, 2.4, 110.0)
			Sound.play("boom8", null, -3.0, 0.7)
			if lives <= 0:
				over = true
				return


func draw_screen(c: Control, s: float) -> void:
	for k in 12:      # the night sky, lighter towards the town
		ArcadeArt.block(c, s, 0, k * 15.0, SCREEN.x, 15.2, Color("060618").lerp(Color("3a1f5a"), pow(k / 11.0, 1.7)))
	for i in 44:
		var sx := fmod(i * 73.0, SCREEN.x)
		var sy := fmod(i * 41.0 + _time * 5.0 * (1 + i % 3), SCREEN.y - 20.0)
		ArcadeArt.block(c, s, sx, sy, 2.0 if i % 7 == 0 else 1.0, 1, Color(0.85, 0.87, 1.0, 0.45 + 0.4 * sin(_t * 3.0 + i)))
	c.draw_circle(Vector2(196, 34) * s, 12.0 * s, Color("f4eec8"))
	c.draw_circle(Vector2(191, 31) * s, 11.0 * s, Color("0c0a24"))
	# The town on the ground: lit windows, a hit house burns.
	for i in 12:
		var hh := 7.0 + float((i * 7) % 5) * 2.0
		var x := i * 20.0 + 1.5
		if _ruins.has(i):
			hh *= 0.4
		ArcadeArt.block(c, s, x, SCREEN.y - 6.0 - hh, 17, hh, Color("2b3766") if i % 2 else Color("35437a"))
		if _ruins.has(i):
			for k in 3:
				var f := 3.0 + 3.0 * absf(sin(_t * 9.0 + k * 1.9 + i))
				ArcadeArt.block(c, s, x + 2 + k * 5, SCREEN.y - 6.0 - hh - f, 3, f, [Color("ff8a2a"), Color("ffd84a"), Color("ff4f2a")][k])
			continue
		for wx in 3:
			for wy in int((hh - 2.0) / 4.0):
				if (i * 5 + wx * 3 + wy * 7) % 4:
					ArcadeArt.block(c, s, x + 2.5 + wx * 5.0, SCREEN.y - 4.0 - hh + wy * 4.0 + 0.5, 2, 2, Color("ffd878"))
	ArcadeArt.block(c, s, 0, SCREEN.y - 6.0, SCREEN.x, 6, Color("2f4a2a"))
	ArcadeArt.block(c, s, 0, SCREEN.y - 6.0, SCREEN.x, 1, Color("5a8a4a"))
	for sh in shots:
		ArcadeArt.block(c, s, sh.x - 2.0, sh.y - 5.0, 4, 11, Color(0.4, 0.95, 1.0, 0.28))
		ArcadeArt.block(c, s, sh.x - 0.9, sh.y - 5.0, 1.8, 9, Color("eaffff"))
	for rk: Dictionary in rocks:
		var p: Vector2 = rk["pos"]
		var r: float = rk["r"]
		var back := -(rk["vel"] as Vector2).normalized()
		for k in 5:      # fire behind it
			var q := p + back * r * (0.5 + k * 0.42) + Vector2(sin(_t * 30.0 + k * 2.0 + p.x), 0) * r * 0.1
			c.draw_circle(q * s, r * (0.78 - k * 0.13) * s, Color([Color("ffe04f"), Color("ffb03a"), Color("ff8a2a"), Color("ff5a2a"), Color("a0303a")][k], 0.75 - k * 0.12))
		var t := ArcadeArt.rock(int(r), rk.get("kind", 0))
		var d := t.get_size() * s
		c.draw_texture_rect(t, Rect2(p * s - d * 0.5, d), false)
	if state != "over":
		var sy := SCREEN.y - 21.0 + _back * 1.5
		for k in 3:      # its jets
			c.draw_circle(Vector2(ship_x + (k - 1) * 6.0, sy + 8.5 + (1.0 if k == 1 else 0.0)) * s, (2.6 + 0.8 * sin(_t * 40.0 + k)) * s, Color(1.0, 0.6, 0.2, 0.55))
		ArcadeArt.sprite(c, s, ship_x, sy, "ship", 1.35)
		if _back > 0.6:
			c.draw_circle(Vector2(ship_x, sy - 9.0) * s, 4.0 * s, Color(1, 1, 0.8, 0.85))
	for i in lives:
		ArcadeArt.sprite(c, s, 9.0 + i * 9.0, 16.0, "heart", 1.0)


func help_text() -> String:
	return "Ziehen bewegt die Kanone, Halten feuert"


func score_tickets() -> int:
	return score / 150
