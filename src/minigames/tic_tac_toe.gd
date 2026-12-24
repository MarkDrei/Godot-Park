class_name TicTacToeGame
extends Minigame
## Giant tic-tac-toe against Boris (who claims chess is too tiring today): tap a field and a cross as big as a stool
## drops there; Boris walks up and thinks. He plays minimax but gets distracted now and then.

const CELL := 1.4
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]

var board: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0]   # 0 empty, 1 player (X), 2 Boris (O)
var marks := {}                  # field -> its cross or ring
var center := Vector3.ZERO
var turn := 1
var pick := GamePick.new()
var _wait := 0.0
var _over := false
var _ghost: MeshInstance3D       # where the mouse or the keys are: a faint cross
var _hover := -1
var _t := 0.0


func _init() -> void:
	title = "Riesen-Tic-Tac-Toe gegen Boris"
	host_id = "boris"
	tap_anywhere = false


func describe() -> String:
	return "Boris ist heute zu müde für Schach. Schlag ihn im Tic-Tac-Toe auf dem Riesenbrett in der Schachecke!"


func goal_done() -> bool:
	return GameState.stat("ttt_wins") > 0


func cell_pos(i: int) -> Vector3:
	return center + Vector3((i % 3 - 1) * CELL, 0, (i / 3 - 1) * CELL)


func begin() -> void:
	center = world.giant_board
	board = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	marks.clear()
	_over = false
	_t = 0.0
	_hover = -1
	pick = GamePick.new()
	actor.teleport(center + Vector3(-2.9, 0, 0.5))
	actor.face(center, true)
	var h := host()
	if h:
		h.teleport(center + Vector3(2.9, 0, 0.5))
		h.face(center, true)
		host_say("Tic-Tac-Toe? Na gut. Du fängst an.", 3.0)
	keep_clear(center, 4.2)
	hide_signs(center, 7.0)
	look(center + Vector3(0, 6.3, 4.4), center + Vector3(0, 0, 0.12))
	zoom(48.0)
	turn = 1
	_ghost = GameFx.spot(scene, 0.62, Color(1, 1, 1, 0.75), 0.1, 0.35)
	_ghost.visible = false
	hint("Drei Kreuze in eine Reihe: Tippe ein Feld an" if Controls.touch_mode else "Drei Kreuze in eine Reihe: Klicke ein Feld an")
	set_score("Du bist dran")


func _place(i: int, who: int) -> void:
	board[i] = who
	var m := put(PropModels.giant_mark(who == 1), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), cell_pos(i) + Vector3(0, 2.2, 0)))
	marks[i] = m
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", cell_pos(i), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Sound.play("thunk", cell_pos(i), 2.0, 0.8 if who == 1 else 0.95)
		GameFx.burst(world, "dust", cell_pos(i) + Vector3(0, 0.08, 0), Vector3.UP, 1.0)
		kick(0.08))
	tw.tween_property(m, "global_position", cell_pos(i) + Vector3(0, 0.14, 0), 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "global_position", cell_pos(i), 0.09).set_ease(Tween.EASE_IN)


static func winner(b: Array) -> int:
	for l: Array in LINES:
		if b[l[0]] != 0 and b[l[0]] == b[l[1]] and b[l[1]] == b[l[2]]:
			return b[l[0]]
	if not b.has(0):
		return 3
	return 0


static func minimax(b: Array, who: int) -> Array:
	var w := winner(b)
	if w == 2:
		return [10, -1]
	if w == 1:
		return [-10, -1]
	if w == 3:
		return [0, -1]
	var best := [-100 if who == 2 else 100, -1]
	for i in 9:
		if b[i] != 0:
			continue
		b[i] = who
		var r: Array = minimax(b, 3 - who)
		b[i] = 0
		var score: int = r[0]
		if who == 2 and score > best[0] or who == 1 and score < best[0]:
			best = [score, i]
	return best


func _player_move(i: int) -> void:
	if _over or turn != 1 or i < 0 or i > 8 or board[i] != 0:
		return
	learned()
	_place(i, 1)
	if _check():
		return
	turn = 2
	_wait = rng.randf_range(1.1, 1.7)
	set_score("Boris überlegt …")
	var h := host()
	if h:
		h.play_anim("talk", _wait)


func _boris_move() -> void:
	var free: Array[int] = []
	for i in 9:
		if board[i] == 0:
			free.append(i)
	var choice: int
	if rng.randf() < 0.28:
		choice = free[rng.randi() % free.size()]
		host_say(["Hmm, war das klug?", "Ich bin heute nicht in Form.", "Ups."][rng.randi() % 3], 2.0)
	else:
		choice = minimax(board.duplicate(), 2)[1]
	var h := host()
	if h:
		h.play_anim("throw", 0.8)
	_place(choice, 2)
	if not _check():
		turn = 1
		set_score("Du bist dran")


func _check() -> bool:
	var w := winner(board)
	if w == 0:
		return false
	_over = true
	set_score("")
	_end_game(w)
	return true


func _end_game(w: int) -> void:
	# The three in a row hop one after the other.
	later(0.55, func() -> void:
		for l: Array in LINES:
			if w == 3 or board[l[0]] != w or board[l[1]] != w or board[l[2]] != w:
				continue
			for k in 3:
				var m: MeshInstance3D = marks.get(l[k])
				if m == null:
					continue
				var tw := m.create_tween()
				tw.tween_interval(k * 0.16)
				tw.tween_property(m, "global_position", cell_pos(l[k]) + Vector3(0, 0.75, 0), 0.18).set_ease(Tween.EASE_OUT)
				tw.tween_property(m, "global_position", cell_pos(l[k]), 0.16).set_ease(Tween.EASE_IN)
				later(k * 0.16 + 0.1, func() -> void:
					Sound.play("chime", cell_pos(l[k]), -2.0, [1.0, 1.26, 1.5][k] if w == 1 else [1.0, 0.89, 0.75][k])
					GameFx.ripple(world, cell_pos(l[k]) + Vector3(0, 0.03, 0), 1.0, Color("ffd76a") if w == 1 else Color("8ab8f0"), 0.7)))
	var h := host()
	if w == 1:
		GameState.add_stat("ttt_wins")
		later(1.2, func() -> void: host_say("Unmöglich! Revanche!", 3.0))
		end_after(2.2, {"won": true, "money": 400, "joy": 30.0, "text": "Drei in einer Reihe – du hast Boris geschlagen!"})
	elif w == 2:
		later(1.1, func() -> void:
			host_say("Seit 1983 ungeschlagen!", 3.0)
			if h:
				h.play_anim("cheer", 2.0))
		end_after(2.2, {"won": false, "joy": 12.0, "text": "Boris gewinnt. Er wirkt sehr zufrieden mit sich."})
	else:
		host_say("Remis. Respekt.", 3.0)
		end_after(1.6, {"won": false, "money": 100, "joy": 20.0, "text": "Unentschieden! Boris nickt anerkennend."})


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	var on := pick.at if pick.at >= 0 else _hover
	_ghost.visible = turn == 1 and not _over and on >= 0 and board[on] == 0
	if _ghost.visible:
		_ghost.global_position = cell_pos(on) + Vector3(0, 0.03, 0)
	if turn == 2 and not _over:
		_wait -= delta
		if _wait <= 0.0:
			_boris_move()


func game_input(event: InputEvent) -> void:
	if turn != 1 or _over:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var map := {KEY_1: 6, KEY_2: 7, KEY_3: 8, KEY_4: 3, KEY_5: 4, KEY_6: 5, KEY_7: 0, KEY_8: 1, KEY_9: 2,
			KEY_KP_1: 6, KEY_KP_2: 7, KEY_KP_3: 8, KEY_KP_4: 3, KEY_KP_5: 4, KEY_KP_6: 5, KEY_KP_7: 0, KEY_KP_8: 1, KEY_KP_9: 2}
		if map.has(key.keycode):
			_player_move(map[key.keycode])
			return
	var places := []
	for i in 9:
		places.append(cell_pos(i))
	if event is InputEventMouseMotion and not Controls.touch_mode:
		_hover = pick.nearest((event as InputEventMouseMotion).position, places, game.camera)
		pick.at = -1
	var i := pick.feed(event, places, game.camera)
	if i >= 0:
		_player_move(i)


func cleanup() -> void:
	marks.clear()
	go_home()
