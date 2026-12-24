class_name ShellGame
extends Minigame
## Hütchenspiel with Hütchen-Harry: he shows the nut, then his hands push the cups about; tap the one with the nut.
## 2 € stake, 4 € back. With every win in a row he gets quicker.

const GAP := 0.3                      # between the cups (metres)

var cups: Array[MeshInstance3D] = []
var slots: Array[int] = [0, 1, 2]     # cup index at slot position (left to right)
var nut_cup := 0
var nut_node: MeshInstance3D
var table_pos := Vector3.ZERO
var table_yaw := 0.0
var state := "show"                   # show, shuffle, pick, reveal
var t := 0.0
var swaps_left := 0
var swap_a := -1
var swap_b := -1
var swap_t := 0.0
var swap_dur := 0.5
var picked := -1
var pick := GamePick.new()
var _fwd := Vector3.BACK              # from the table to the player
var _right := Vector3.RIGHT           # the player's right
var _shadows: Array[MeshInstance3D] = []
var _mark: MeshInstance3D
var _hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # Harry's left and right


func _init() -> void:
	title = "Hütchenspiel"
	host_id = "harry"
	cost = 200
	tap_anywhere = false


func describe() -> String:
	return "Finde die Nuss unter dem richtigen Becher. Einsatz 2 €, Gewinn 4 €. Hütchen-Harry steht am Südtor."


func goal_done() -> bool:
	return GameState.stat("shell_streak") > 0


func _slot_pos(slot: int) -> Vector3:
	return table_pos + _right * (slot - 1) * GAP


func begin() -> void:
	table_pos = world.shell_table["pos"]
	table_yaw = world.shell_table["yaw"]
	_fwd = Vector3(sin(table_yaw), 0, cos(table_yaw))
	_right = Vector3(cos(table_yaw), 0, -sin(table_yaw))
	actor.teleport(table_pos + _fwd * 1.0)
	actor.face(table_pos, true)
	actor.visible = false              # seen through the player's eyes
	var h := host()
	if h:
		h.teleport(table_pos - _fwd * 0.62)
		h.face(table_pos, true)
		h.custom_motion = true
	keep_clear(table_pos - _fwd * 2.2, 2.4)
	hud.aside = true
	look(table_pos + _fwd * 1.02 + Vector3(0, 0.62, 0), table_pos - _fwd * 0.12 + Vector3(0, 0.25, 0))
	zoom(58.0)
	lamp(table_pos + _fwd * 0.7 + _right * 0.5 + Vector3(0, 1.5, 0), 1.5, 3.4)
	cups.clear()
	_shadows.clear()
	for i in 3:
		cups.append(put(PropModels.cup()))
		_shadows.append(GameFx.shadow(scene, 0.17))
	nut_node = put(PropModels.item("nut"))
	nut_node.scale = Vector3.ONE * 1.3
	_mark = GameFx.spot(scene, 0.18, Color("ffd76a"), 0.12)
	_mark.visible = false
	pick = GamePick.new()
	var streak := GameState.stat("shell_streak_now")
	slots = [0, 1, 2]
	nut_cup = rng.randi() % 3
	state = "show"
	t = 0.0
	picked = -1
	swaps_left = mini(7 + streak, 12)
	swap_dur = maxf(0.24, 0.5 - streak * 0.045)
	host_say("Pass gut auf! Wo ist die Nuss?", 3.0)
	if streak > 0:
		set_score("%d in Folge" % streak)
	for i in 3:
		cups[i].global_position = _slot_pos(i)
	_pose(0.0)


## Where a hand lies on the cup at a slot.
func _grip(slot: int) -> Vector3:
	return cups[slots[slot]].global_position + Vector3(0, 0.2, 0) - _fwd * 0.04


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	var lift := [0.0, 0.0, 0.0]        # how high each slot's cup is
	match state:
		"show":
			lift[slots.find(nut_cup)] = smoothstep(0.25, 0.6, t) * (1.0 - smoothstep(1.35, 1.7, t))
			if t > 1.9:
				state = "shuffle"
				_next_swap()
		"shuffle":
			swap_t += delta / swap_dur
			if swap_t >= 1.0:
				var ca := slots[swap_a]
				slots[swap_a] = slots[swap_b]
				slots[swap_b] = ca
				swaps_left -= 1
				if swaps_left <= 0:
					state = "pick"
					t = 0.0
					hint("Tippe den Becher mit der Nuss an" if Controls.touch_mode else "Klicke den Becher mit der Nuss an")
				else:
					_next_swap()
		"reveal":
			lift[picked] = smoothstep(0.0, 0.3, t)
			if slots[picked] != nut_cup:
				lift[slots.find(nut_cup)] = smoothstep(0.7, 1.0, t)
	for slot in 3:
		var at := _slot_pos(slot)
		if state == "shuffle" and slot in [swap_a, swap_b]:
			var k := smoothstep(0.0, 1.0, swap_t)
			var to := swap_b if slot == swap_a else swap_a
			var side := 1.0 if slot == swap_a else -1.0      # one passes in front, one behind
			at = at.lerp(_slot_pos(to), k) + _fwd * sin(k * PI) * 0.16 * side
		var cup := cups[slots[slot]]
		cup.global_transform = Transform3D(Basis(_right, -0.5 * float(lift[slot])), at + Vector3(0, 0.24 * float(lift[slot]), 0) - _fwd * 0.05 * float(lift[slot]))
		_shadows[slot].global_position = at + Vector3(0, 0.004, 0)
	var nut := slots.find(nut_cup)
	nut_node.visible = float(lift[nut]) > 0.02
	nut_node.global_position = _slot_pos(nut) + Vector3(0, 0.04, 0)
	_mark.visible = state == "pick" and pick.at >= 0
	if _mark.visible:
		_mark.global_position = _slot_pos(pick.at) + Vector3(0, 0.006, 0)
	_pose(delta)


## Harry's hands: on the cups he moves, off the table when the player chooses.
func _pose(delta: float) -> void:
	var h := host()
	if h == null:
		return
	var want: Array[Vector3] = [_grip(2), _grip(0)]
	match state:
		"show":
			var n := slots.find(nut_cup)
			want[0 if n >= 1 else 1] = _grip(n)
		"shuffle":
			var a := cups[slots[swap_a]].global_position
			var b := cups[slots[swap_b]].global_position
			var up := Vector3(0, 0.2, 0) - _fwd * 0.04
			# His left hand is on the player's right.
			var a_first := (a - b).dot(_right) > 0.0
			want[0] = (a if a_first else b) + up
			want[1] = (b if a_first else a) + up
		"pick", "reveal":
			var s := (h.rig as HumanRig).s if h.rig is HumanRig else 1.0
			want = [h.global_position + Vector3(0, 1.12 * s, 0) + _right * 0.42 + _fwd * 0.2, h.global_position + Vector3(0, 1.12 * s, 0) - _right * 0.42 + _fwd * 0.2]
	var k := 1.0 - exp(-delta * (30.0 if state == "shuffle" else 9.0)) if delta > 0.0 else 1.0
	for i in 2:
		_hands[i] = _hands[i].lerp(want[i], k)
	h.puppet = {"bend": 0.3 if state != "pick" and state != "reveal" else 0.08, "head": 0.18 if state == "shuffle" else 0.0,
		"l": _hands[0], "r": _hands[1], "elbow_l": Vector3(1.0, -0.5, 0.0), "elbow_r": Vector3(1.0, -0.5, 0.0)}


func _next_swap() -> void:
	swap_a = rng.randi() % 3
	swap_b = (swap_a + 1 + rng.randi() % 2) % 3
	swap_t = 0.0
	Sound.play("sand", table_pos, -9.0, 1.5)


func _pick(slot: int) -> void:
	if state != "pick":
		return
	picked = slot
	state = "reveal"
	t = 0.0
	learned()
	var won := slots[slot] == nut_cup
	var h := host()
	var at := _slot_pos(slots.find(nut_cup))
	if won:
		GameState.set_stat("shell_streak_now", GameState.stat("shell_streak_now") + 1)
		GameState.set_stat_max("shell_streak", GameState.stat("shell_streak_now"))
		later(0.3, func() -> void:
			Sound.play("coin", at)
			GameFx.burst(world, "star", at + Vector3(0, 0.12, 0), Vector3.UP, 1.3, Color(0, 0, 0, 0), 0.35)
			pop("+4 €", at + Vector3(0, 0.36, 0), UiTheme.GOLD, 56)
			host_say(["Was?! Glück gehabt!", "Na gut, na gut …", "Du hast Adleraugen!"][rng.randi() % 3], 2.5))
		end_after(1.9, {"won": true, "money": 400, "joy": 25.0, "text": "Richtig! Die Nuss war unter dem Becher. Du gewinnst 4 €!"})
	else:
		GameState.set_stat("shell_streak_now", 0)
		later(0.35, func() -> void:
			Sound.play("fail", null, -8.0)
			host_say(["Haha! Nächstes Mal!", "Zu langsam, Freundchen!", "Die Hand ist schneller als das Auge!"][rng.randi() % 3], 2.5)
			if h:
				h.puppet = {})
		end_after(2.3, {"won": false, "joy": 8.0, "text": "Leider daneben – die Nuss war woanders. Harry grinst."})


func game_input(event: InputEvent) -> void:
	if state != "pick":
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		var n := [KEY_1, KEY_2, KEY_3].find(k.keycode)
		if n >= 0:
			_pick(n)
			return
	var i := pick.feed(event, [_slot_pos(0) + Vector3(0, 0.1, 0), _slot_pos(1) + Vector3(0, 0.1, 0), _slot_pos(2) + Vector3(0, 0.1, 0)], game.camera)
	if i >= 0:
		_pick(i)


func cleanup() -> void:
	cups.clear()
	_shadows.clear()
	var h := host()
	if h:
		h.puppet = {}
		h.custom_motion = false
	go_home()
