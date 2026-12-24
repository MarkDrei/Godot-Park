class_name BricksMachine
extends ArcadeGame
## Ziegelbrecher: keep the ball in play with the paddle and break all the bricks. Three balls;
## a cleared wall brings a new, faster one.

const COLS := 10
const ROWS := 5
const HALF := 17.0             # half the paddle
const TOP := 24.0              # where the wall begins
const TONES := [Color("ff4f6a"), Color("ff9a30"), Color("ffe04f"), Color("5fe05f"), Color("4fd3ff")]
var paddle_x := 120.0
var ball := Vector2.ZERO
var vel := Vector2.ZERO
var bricks: Array[bool] = []
var balls := 3
var level := 1
var _stuck := true             # the ball waits on the paddle
var _trail: Array[Vector2] = []
var _bump := 0.0               # the paddle was hit a moment ago
var _come := 0.0               # a new wall falls into its place
var _row := 0                  # bricks since the paddle: the sound climbs


func _init() -> void:
	super()
	title = "Ziegelbrecher"
	machine = "bricks"
	colour = Color("ffb03a")


func describe() -> String:
	return "Automat in der Spielhalle: Halt den Ball im Spiel und brich alle Ziegel. 50 Cent, Tickets nach Punkten."


func reset_game() -> void:
	balls = 3
	level = 1
	_new_wall()


func started() -> void:
	_main.text = "Los"


func _new_wall() -> void:
	bricks.clear()
	for i in COLS * ROWS:
		bricks.append(true)
	_come = 0.0
	_serve()


func _serve() -> void:
	_stuck = true
	_trail.clear()
	_row = 0
	ball = Vector2(paddle_x, SCREEN.y - 18.0)
	vel = Vector2.ZERO


func fire() -> void:
	if _stuck:
		_stuck = false
		var sp := 110.0 + level * 15.0
		vel = Vector2(sp * 0.45 * (1.0 if rng.randf() < 0.5 else -1.0), -sp)
		Sound.play("zap8", null, -14.0, 0.8)
		learned()


func stick() -> Vector2:
	return Vector2(clampf((aim.at.x * 103.0 + 120.0 - paddle_x) * 0.2, -1.0, 1.0), 0)


func brick(i: int) -> Rect2:
	var bw := (SCREEN.x - 8.0) / COLS
	return Rect2(4.0 + (i % COLS) * bw + 0.75, TOP + (i / COLS) * 10.0, bw - 1.5, 8.5)


func step(dt: float) -> void:
	paddle_x = move_toward(paddle_x, 120.0 + aim.at.x * 103.0, 620.0 * dt)
	_bump = maxf(0.0, _bump - dt * 5.0)
	_come = minf(1.0, _come + dt * 1.8)
	if _stuck:
		ball = Vector2(paddle_x, SCREEN.y - 18.0)
		if holding:
			fire()
		return
	_trail.push_front(ball)
	if _trail.size() > 9:
		_trail.pop_back()
	ball += vel * dt
	if ball.x < 3.0 or ball.x > SCREEN.x - 3.0:
		vel.x = -vel.x
		ball.x = clampf(ball.x, 3.0, SCREEN.x - 3.0)
		Sound.play("blip8", null, -20.0, 0.7)
	if ball.y < 12.0:
		vel.y = absf(vel.y)
		Sound.play("blip8", null, -20.0, 0.7)
	# Paddle: where it hits sets the angle.
	if vel.y > 0.0 and ball.y > SCREEN.y - 16.5 and ball.y < SCREEN.y - 9.0 and absf(ball.x - paddle_x) < HALF + 2.0:
		var k := clampf((ball.x - paddle_x) / HALF, -1.0, 1.0)
		var sp := vel.length()
		vel = Vector2(k * sp * 0.8, -sqrt(maxf(sp * sp - (k * sp * 0.8) * (k * sp * 0.8), 100.0)))
		ball.y = SCREEN.y - 16.5
		_bump = 1.0
		_row = 0
		sparks(ball + Vector2(0, 2), Color("ffffff"), 4, 40.0, 1.5)
		Sound.play("blip8", null, -10.0)
	if ball.y > SCREEN.y + 4.0:
		balls -= 1
		jolt(0.7)
		Sound.play("lose8", null, -7.0)
		if balls <= 0:
			over = true
			return
		_serve()
		return
	for i in bricks.size():
		if not bricks[i]:
			continue
		var r := brick(i)
		if r.grow(2.0).has_point(ball):
			bricks[i] = false
			var gain := 10 * (ROWS - i / COLS)
			score += gain
			_row += 1
			var tone: Color = TONES[i / COLS]
			sparks(r.get_center(), tone, 9, 70.0, 2.6, 190.0)
			sparks(r.get_center(), tone.lightened(0.4), 4, 40.0, 1.6, 190.0)
			points(r.get_center(), gain, tone.lightened(0.5))
			Sound.play("zap8", null, -10.0, 1.0 + minf(_row, 14) * 0.06)
			if absf(ball.y - r.get_center().y) > 3.6:
				vel.y = -vel.y
			else:
				vel.x = -vel.x
			break
	if not bricks.has(true):
		level += 1
		score += 200
		points(Vector2(120, 90), 200, Color("ffd84a"))
		Sound.play("success", null, -8.0)
		_new_wall()


func draw_screen(c: Control, s: float) -> void:
	ArcadeArt.block(c, s, 0, 0, SCREEN.x, SCREEN.y, Color("0d0a22"))
	for k in 12:      # a slanting pattern far behind
		var x := fposmod(k * 26.0 - _t * 5.0, 312.0) - 60.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, 0) * s, Vector2(x + 11, 0) * s, Vector2(x + 71, 180) * s, Vector2(x + 60, 180) * s]), Color(0.16, 0.12, 0.36, 0.35))
	for i in bricks.size():
		if not bricks[i]:
			continue
		var r := brick(i)
		var tone: Color = TONES[i / COLS]
		var fall := 1.0 - smoothstep(0.0, 1.0, _come * 1.8 - (ROWS - 1 - i / COLS) * 0.2)
		var y := r.position.y - fall * 90.0
		ArcadeArt.block(c, s, r.position.x + 1, y + 1.4, r.size.x, r.size.y, Color(0, 0, 0, 0.35))
		ArcadeArt.block(c, s, r.position.x, y, r.size.x, r.size.y, tone.darkened(0.28))
		ArcadeArt.block(c, s, r.position.x, y, r.size.x - 1.2, r.size.y - 1.4, tone)
		ArcadeArt.block(c, s, r.position.x, y, r.size.x - 1.2, 1.2, tone.lightened(0.45))
	# The paddle, the ball with its trail, the balls left.
	var py := SCREEN.y - 13.0 + _bump * 1.4
	c.draw_circle(Vector2(paddle_x - HALF + 3, py + 3) * s, 3.0 * s, Color("ff4f6a"))
	c.draw_circle(Vector2(paddle_x + HALF - 3, py + 3) * s, 3.0 * s, Color("ff4f6a"))
	ArcadeArt.block(c, s, paddle_x - HALF + 4, py, HALF * 2 - 8, 6, Color("9aa4b8"))
	ArcadeArt.block(c, s, paddle_x - HALF + 4, py, HALF * 2 - 8, 2, Color("eef2fa"))
	for k in _trail.size():
		c.draw_circle(_trail[k] * s, (2.4 - k * 0.22) * s, Color(colour, 0.34 - k * 0.035))
	ArcadeArt.sprite(c, s, ball.x, ball.y, "ball", 1.0)
	for i in balls - 1:
		ArcadeArt.sprite(c, s, 8.0 + i * 8.0, 15.0, "ball", 0.9)


func help_text() -> String:
	return "Der Schläger folgt dem Finger, Tippen spielt den Ball" if Controls.touch_mode else "Ziehen oder Pfeile bewegen den Schläger"


func score_tickets() -> int:
	return score / 200
