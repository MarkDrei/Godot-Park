class_name SnakeMachine
extends ArcadeGame
## Schlangenfraß: steer the snake to the cherries; it grows with every one and gets faster.
## Walls and its own tail end the game (a turn may come a moment late).

const GRID := Vector2i(22, 15)
const CELL := 10.0
const ORIGIN := Vector2(10, 20)      # the garden inside its hedge
const LATE := 0.17                   # seconds before a wall in which a turn still saves the snake
const START := 5.6                   # cells per second
var body: Array[Vector2i] = []
var dir := Vector2i(1, 0)
var _turns: Array[Vector2i] = []     # the next turns: two quick ones are not lost
var food := Vector2i.ZERO
var _move := 0.0
var _speed := START
var _tail := Vector2i.ZERO           # where the tail's end was a step ago
var _stopped := 0.0
var _gulps: Array[float] = []        # cherries on their way through the snake
var _eaten := 0


func _init() -> void:
	super()
	title = "Schlangenfraß"
	machine = "snake"
	colour = Color("8cff5a")


func describe() -> String:
	return "Automat in der Spielhalle: Lenk die Schlange zu den Kirschen. 50 Cent, Tickets nach Punkten."


func reset_game() -> void:
	body = [Vector2i(8, 9), Vector2i(7, 9), Vector2i(6, 9)]
	dir = Vector2i(1, 0)
	_turns.clear()
	_speed = START
	_move = 0.0
	_stopped = 0.0
	_tail = Vector2i(5, 9)
	_gulps.clear()
	_eaten = 0
	_place_food()


func started() -> void:
	_main.visible = false


func _place_food() -> void:
	for i in 200:
		var f := Vector2i(rng.randi_range(0, GRID.x - 1), rng.randi_range(0, GRID.y - 1))
		if not f in body:
			food = f
			return


func steer(d: Vector2i) -> void:
	var last: Vector2i = _turns[-1] if not _turns.is_empty() else dir
	if d != -last and d != last and _turns.size() < 3:
		_turns.append(d)


func turned(way: String) -> void:
	if state == "title":
		play()
	steer({"left": Vector2i(-1, 0), "right": Vector2i(1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}[way])


func stick() -> Vector2:
	return Vector2(dir.x, -dir.y)


func _blocked(head: Vector2i) -> bool:
	return head.x < 0 or head.y < 0 or head.x >= GRID.x or head.y >= GRID.y or head in body.slice(0, body.size() - 1)


func step(dt: float) -> void:
	for i in range(_gulps.size() - 1, -1, -1):
		_gulps[i] += dt * 11.0
		if _gulps[i] > body.size():
			_gulps.remove_at(i)
	_move += dt * _speed
	if _move < 1.0:
		return
	var way: Vector2i = _turns[0] if not _turns.is_empty() else dir
	var head := body[0] + way
	if _blocked(head):
		_move = 1.0
		_stopped += dt
		if _stopped > LATE:
			over = true
			jolt(1.0)
			sparks(_at(body[0]), Color("9cff6a"), 16, 70.0, 3.0)
			Sound.play("boom8", null, -6.0)
		elif not _turns.is_empty():
			_turns.pop_front()
		return
	_stopped = 0.0
	if not _turns.is_empty():
		_turns.pop_front()
	_move -= 1.0
	dir = way
	_tail = body[-1]
	body.push_front(head)
	if head == food:
		score += 10
		_eaten += 1
		_speed = minf(_speed + 0.22, 12.0)
		_gulps.append(0.0)
		sparks(_at(head), Color("ff3a4a"), 10, 55.0)
		points(_at(head) - Vector2(0, 8), 10, Color("ffd84a"))
		Sound.play("eat8", null, -8.0, 1.0 + minf(_eaten, 20) * 0.02)
		learned()
		_place_food()
	else:
		body.pop_back()


func _at(cell: Vector2) -> Vector2:
	return ORIGIN + (cell + Vector2(0.5, 0.5)) * CELL


func draw_screen(c: Control, s: float) -> void:
	# A lawn in squares inside a hedge.
	ArcadeArt.block(c, s, 0, 0, SCREEN.x, SCREEN.y, Color("0b2410"))
	for x in GRID.x + 2:
		for y: int in [0, GRID.y + 1]:
			_hedge(c, s, x, y)
	for y in range(1, GRID.y + 1):
		for x: int in [0, GRID.x + 1]:
			_hedge(c, s, x, y)
	for y in GRID.y:
		for x in GRID.x:
			ArcadeArt.block(c, s, ORIGIN.x + x * CELL, ORIGIN.y + y * CELL, CELL, CELL, Color("1f5a2a") if (x + y) % 2 else Color("256632"))
	var f := _at(food)
	c.draw_circle((f + Vector2(1, 4)) * s, 4.0 * s, Color(0, 0, 0, 0.25))
	ArcadeArt.sprite(c, s, f.x, f.y - 1.0 + 0.8 * sin(_t * 5.0), "cherry", 0.95)
	# The snake in one piece, gliding from cell to cell.
	var k := clampf(_move, 0.0, 1.0)
	var pts := PackedVector2Array([_at(Vector2(body[1]).lerp(Vector2(body[0]), k)) * s])
	for i in range(1, body.size()):
		pts.append(_at(body[i]) * s)
	pts.append(_at(Vector2(_tail).lerp(Vector2(body[-1]), k)) * s)
	for lay: Array in [[Vector2(1.2, 1.8), 8.0, Color(0, 0, 0, 0.28)], [Vector2.ZERO, 8.6, Color("2a8a2e")], [Vector2(-0.3, -0.5), 6.4, Color("6be04f")], [Vector2(-0.5, -1.2), 2.4, Color("b8ff8a")]]:
		var moved := PackedVector2Array()
		for p in pts:
			moved.append(p + (lay[0] as Vector2) * s)
		var w: float = lay[1] * s
		c.draw_polyline(moved, lay[2], w)
		for p in moved:
			c.draw_circle(p, w * 0.5, lay[2])
	for g in _gulps:
		var i := mini(int(g), pts.size() - 2)
		c.draw_circle(pts[i].lerp(pts[i + 1], g - floorf(g)), 5.8 * s, Color("6be04f"))
	# The head: eyes ahead, a tongue now and then.
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	var h := pts[0]
	if fmod(_t, 1.4) < 0.35 and state != "over":
		var tip := h + d * (9.5 + 1.5 * sin(_t * 40.0)) * s
		c.draw_line(h + d * 4.0 * s, tip, Color("ff4f6a"), 1.3 * s)
		c.draw_line(tip, tip + (d + side) * 2.0 * s, Color("ff4f6a"), 1.1 * s)
		c.draw_line(tip, tip + (d - side) * 2.0 * s, Color("ff4f6a"), 1.1 * s)
	c.draw_circle(h, 5.6 * s, Color("2a8a2e"))
	c.draw_circle(h - Vector2(0.2, 0.4) * s, 4.8 * s, Color("7df05c"))
	for q: float in [-1.0, 1.0]:
		var e := h + (d * 1.6 + side * 2.5 * q) * s
		c.draw_circle(e, 1.9 * s, Color.WHITE)
		c.draw_circle(e + d * 0.7 * s, 1.0 * s, Color("101018"))


func _hedge(c: Control, s: float, x: int, y: int) -> void:
	var p := ORIGIN + Vector2(x - 1, y - 1) * CELL
	ArcadeArt.block(c, s, p.x, p.y, CELL, CELL, Color("143a18"))
	for k in 4:
		var q := p + Vector2(2.2 + (k % 2) * 5.0, 2.2 + (k / 2) * 5.0)
		c.draw_circle(q * s, 2.7 * s, [Color("2f7a35"), Color("3a9040"), Color("2a6e30"), Color("358a3a")][(k + x * 3 + y) % 4])


func help_text() -> String:
	return "Wischen lenkt die Schlange zu den Kirschen" if Controls.touch_mode else "Pfeile lenken die Schlange zu den Kirschen"


func score_tickets() -> int:
	return score / 30
