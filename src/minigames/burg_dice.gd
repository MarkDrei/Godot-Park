class_name BurgDice
extends Minigame
## "Hoch hinaus" with Würfel-Fritz (doc/burg.md): three dice roll over the felt. A tap on a die keeps it (it moves
## to the front), the others are rolled once more; then Fritz rolls his red ones and tries again with everything
## below four. The higher sum wins 2 €, a tie gives the stake back. Five wins: "Würfelglück".

const SIZE := 0.135
const ROLL := 0.85              # seconds the dice roll
const FELT := 1.115             # height of the felt above the ground

## One die on the table.
class Die:
	var node: MeshInstance3D
	var value := 1
	var keep := false
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var spin := Vector3.RIGHT
	var turns := 0.0
	var yaw := 0.0
	var t := 1.0                 # 0 thrown … 1 lies still
	var delay := 0.0
	var shade: MeshInstance3D    # its shadow on the felt


var mine: Array[Die] = []
var his: Array[Die] = []
var dice: Array[int]:            # the values, left to right
	get:
		var out: Array[int] = []
		for d in mine:
			out.append(d.value)
		return out
var fritz: Array[int]:
	get:
		var out: Array[int] = []
		for d in his:
			out.append(d.value)
		return out
var state := "roll"              # roll, rolling, keep, again, fritz, done
var table := Vector3.ZERO        # the middle of the felt
var _front := Vector3.BACK       # towards the player
var _side := Vector3.RIGHT       # the player's right
var _root: Node3D
var _marks: Array[MeshInstance3D] = []
var _step := 0                   # Fritz's turn: how far


func _init() -> void:
	title = "Würfelspiel"
	host_id = "wuerfelfritz"
	cost = 100
	tap_anywhere = false


func describe() -> String:
	return "„Hoch hinaus“ mit Würfel-Fritz: drei Würfel, einmal nachwürfeln, die höhere Summe gewinnt. Einsatz 1 €."


func goal_done() -> bool:
	return GameState.stat("dice_wins") >= 5


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "„Hoch hinaus“ würfeln (%s)" % GameState.format_money(cost)


func begin() -> void:
	# The counter between Fritz (behind it) and the customer's spot in front.
	var customer: Vector3 = world.burg.spots.get("dice", Vector3.ZERO)
	var behind: Vector3 = world.burg.posts["dice"][0]
	_front = customer - behind
	_front.y = 0.0
	_front = _front.normalized()
	_side = Vector3.UP.cross(_front)
	table = behind + _front * 1.0
	table.y = behind.y + FELT
	actor.teleport(customer + _front * 0.3)
	actor.face(table, true)
	actor.visible = false        # the table is seen through the player's eyes
	var h := host()
	if h:
		h.teleport(behind + _front * 0.12)
		h.face(table, true)
	_root = Node3D.new()
	add_child(_root)
	var mi := MeshInstance3D.new()
	mi.mesh = BurgModels.dice_board(false)
	mi.transform = Transform3D(Basis(_side, Vector3.UP, _front), table)
	_root.add_child(mi)
	world.burg.props["dice"].visible = false
	# A lantern over the board: the stall's canvas keeps the sun away.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffe2b0")
	lamp.light_energy = 1.7
	lamp.omni_range = 3.0
	_root.add_child(lamp)
	lamp.position = table + Vector3(0, 1.15, 0) + _front * 0.45 - _side * 0.35
	mine.clear()
	his.clear()
	_marks.clear()
	for i in 3:
		mine.append(_die(Color("f4efe2"), Color("26241f"), _place(i, 0.14)))
		his.append(_die(Color("a82e28"), Color("f4efe2"), _place(i, -0.42)))
		his[i].node.visible = false
		var mark := GameFx.spot(_root, 0.115, Color("ffd76a", 0.95), 0.16, 0.35)
		mark.visible = false
		_marks.append(mark)
	state = "roll"
	_step = 0
	look(table + _front * 1.06 + Vector3(0, 0.86, 0), table - _front * 0.22 + Vector3(0, 0.1, 0))
	zoom(50.0)
	hud.aside = true             # Fritz's face is in the middle
	host_say("Hoch hinaus! Drei Würfel, einmal nachwürfeln.", 3.0)
	main_button("Würfeln")
	_show()


## Where die i of a row lies: `z` towards the player.
func _place(i: int, z: float) -> Vector3:
	return table + _side * ((i - 1) * 0.27) + _front * z + Vector3(0, SIZE * 0.5, 0)


func _die(col: Color, pip: Color, at: Vector3) -> Die:
	var d := Die.new()
	d.node = MeshInstance3D.new()
	d.node.mesh = PropModels.die(col, pip, SIZE)
	_root.add_child(d.node)
	d.shade = GameFx.shadow(d.node, SIZE * 0.95)
	d.shade.top_level = true
	d.to = at
	d.value = rng.randi_range(1, 6)
	d.yaw = rng.randf_range(-0.4, 0.4)
	d.node.global_transform = Transform3D(Basis(Vector3.UP, d.yaw) * PropModels.die_turn(d.value), at)
	return d


func sum(of: Array[Die]) -> int:
	var n := 0
	for d in of:
		n += d.value
	return n


func _show() -> void:
	if state == "roll":
		set_score("")
	elif his[0].node.visible and _step >= 2:
		set_score("Du %d : %d Fritz" % [sum(mine), sum(his)])
	else:
		set_score("Du %d" % sum(mine))
	for i in 3:
		_marks[i].visible = mine[i].keep and state in ["keep"]


## Throws the given dice; they roll across the felt and come to lie at their places.
func _throw(which: Array[Die], z: float, from_front: float) -> void:
	for i in 3:
		var d: Die = which[i]
		d.node.visible = true
		d.value = rng.randi_range(1, 6)
		d.from = table + _side * rng.randf_range(-0.12, 0.12) + _front * from_front + Vector3(0, 0.34, 0)
		d.to = _place(i, z) + _side * rng.randf_range(-0.03, 0.03) + _front * rng.randf_range(-0.03, 0.03)
		d.spin = (_side + _front * rng.randf_range(-0.6, 0.6) + Vector3.UP * rng.randf_range(-0.4, 0.4)).normalized()
		d.turns = rng.randf_range(9.0, 13.0) * (-1.0 if from_front > 0.0 else 1.0)
		d.yaw = rng.randf_range(-0.5, 0.5)
		d.delay = i * 0.06
		d.t = 0.0
	Sound.play("dice", table, 4.0)


func act() -> void:
	match state:
		"roll":
			state = "rolling"
			_main.disabled = true
			_throw(mine, 0.14, 0.55)
		"keep":
			if mine.all(func(d: Die) -> bool: return d.keep):
				done()
				return
			learned()
			state = "again"
			_main.disabled = true
			_show()
			for i in 3:
				var d := mine[i]
				if not d.keep:
					var v := d.value
					_throw_one(i)
					d.value = rng.randi_range(1, 6)
					if d.value == v:
						d.value = rng.randi_range(1, 6)
			Sound.play("dice", table, 2.0)


func _throw_one(i: int) -> void:
	var d := mine[i]
	d.from = table + _side * rng.randf_range(-0.1, 0.1) + _front * 0.55 + Vector3(0, 0.34, 0)
	d.to = _place(i, 0.14) + _side * rng.randf_range(-0.03, 0.03)
	d.spin = (_side + _front * rng.randf_range(-0.6, 0.6)).normalized()
	d.turns = -rng.randf_range(9.0, 13.0)
	d.yaw = rng.randf_range(-0.5, 0.5)
	d.delay = i * 0.06
	d.t = 0.0


## Keeps die i, or lets it go again.
func toggle(i: int) -> void:
	if state != "keep":
		return
	var d := mine[i]
	d.keep = not d.keep
	d.from = d.node.global_position
	d.to = _place(i, 0.25 if d.keep else 0.14)
	d.turns = 0.0
	d.delay = 0.0
	d.t = 0.4
	Sound.play("die", table, 0.0, 1.2 if d.keep else 0.9)
	_main.text = "So lassen" if mine.all(func(q: Die) -> bool: return q.keep) else "Nachwürfeln"
	_show()


## The player's dice stand; Fritz's turn.
func done() -> void:
	state = "fritz"
	_step = 0
	for d in mine:
		d.keep = false
	clear_buttons()
	_show()
	pop("%d" % sum(mine), _place(1, 0.14) + Vector3(0, 0.12, 0), UiTheme.CREAM, 52)
	later(0.8, _fritz_rolls)


func _fritz_rolls() -> void:
	_step = 1
	var h := host()
	if h:
		h.play_anim("throw", 0.7)
	_throw(his, -0.17, -0.42)
	later(ROLL + 0.55, func() -> void:
		var low: Array[Die] = his.filter(func(d: Die) -> bool: return d.value < 4)
		for d in low:
			d.from = table - _front * 0.42 + Vector3(0, 0.3, 0) + _side * rng.randf_range(-0.1, 0.1)
			d.spin = (_side + _front * rng.randf_range(-0.6, 0.6)).normalized()
			d.turns = rng.randf_range(8.0, 12.0)
			d.delay = 0.0
			d.t = 0.0
			d.value = rng.randi_range(1, 6)
		if not low.is_empty():
			Sound.play("dice", table, 2.0)
			if h:
				h.play_anim("throw", 0.7)
		later((ROLL + 0.35) if not low.is_empty() else 0.05, _decide))


func _decide() -> void:
	_step = 2
	state = "done"
	_show()
	var a := sum(mine)
	var b := sum(his)
	var won := a > b
	pop("%d" % b, _place(1, -0.17) + Vector3(0, 0.12, 0), Color("f08a7a"), 52)
	if won:
		GameState.add_stat("dice_wins")
		GameFx.burst(world, "star", table + Vector3(0, 0.2, 0), Vector3.UP, 1.2, Color(0, 0, 0, 0), 0.4)
		Sound.play("coin", table)
	host_say("Ich hab %d, %d und %d – macht %d!" % [his[0].value, his[1].value, his[2].value, b], 3.0)
	var h := host()
	if h:
		h.play_anim("stretch" if won else "cheer", 1.6)
	end_after(1.9, {"won": won, "money": 200 if won else (100 if a == b else 0), "joy": 14.0 if won else 6.0,
		"text": "Du %d, Fritz %d. %s" % [a, b, "Gewonnen! Fritz zahlt 2 €." if won else ("Gleichstand – den Einsatz bekommst du zurück." if a == b else "Fritz gewinnt. „Das Glück ist ein Würfel!“")]})


func _process(delta: float) -> void:
	if not active:
		return
	var rolling := false
	for d: Die in mine + his:
		if d.delay > 0.0:
			d.delay -= delta
			rolling = true
			continue
		if d.t < 1.0:
			var before := d.t
			d.t = minf(d.t + delta / ROLL, 1.0)
			rolling = rolling or d.turns != 0.0
			var k := 1.0 - pow(1.0 - d.t, 2.2)
			var hop := absf(cos(d.t * PI * 2.5)) * 0.2 * pow(1.0 - d.t, 1.6) if d.turns != 0.0 else 0.0
			var at := d.from.lerp(d.to, k)
			at.y = lerpf(d.from.y, d.to.y, minf(d.t * 3.0, 1.0)) + hop
			var rest := Basis(Vector3.UP, atan2(_front.x, _front.z) + d.yaw) * PropModels.die_turn(d.value)
			d.node.global_transform = Transform3D(Basis(d.spin, d.turns * (1.0 - k)) * rest, at)
			if d.turns != 0.0 and int(before * 5.0) != int(d.t * 5.0) and d.t < 0.8:
				Sound.play("die", at, -4.0 - 8.0 * d.t)
	for d: Die in mine + his:
		var p := d.node.global_position
		var high := clampf((p.y - table.y - SIZE * 0.5) * 3.0, 0.0, 1.0)
		d.shade.visible = d.node.visible
		d.shade.global_transform = Transform3D(Basis().scaled(Vector3.ONE * SIZE * (0.95 + high)), Vector3(p.x, table.y + 0.003, p.z))
	for i in 3:
		_marks[i].global_position = Vector3(mine[i].node.global_position.x, table.y + 0.005, mine[i].node.global_position.z)
	if state == "rolling" and not rolling:
		state = "keep"
		_main.disabled = false
		_main.text = "Nachwürfeln"
		hint("Tippe Würfel an, die du behalten willst" if Controls.touch_mode else "Klicke Würfel an, die du behalten willst (1, 2, 3)")
		_show()
	elif state == "again" and not rolling:
		done()


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		var i := [KEY_1, KEY_2, KEY_3].find(k.keycode)
		if i >= 0:
			toggle(i)
	elif clicked(event):
		var pos := (event as InputEventMouseButton).position
		var best := -1
		var best_d := 95.0
		for i in 3:
			var d := game.camera.unproject_position(mine[i].node.global_position).distance_to(pos)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			toggle(best)


func cleanup() -> void:
	actor.visible = true
	if is_instance_valid(_root):
		_root.queue_free()
	world.burg.props["dice"].visible = true
	mine.clear()
	his.clear()
