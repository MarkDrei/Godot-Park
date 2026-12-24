class_name SwitchGame
extends Minigame
## Switchman at the dwarves' mine with Zwerg Thrain: carts roll out of the mountain to a switch. Rust-red ore and
## glittering gems belong into the smelting furnace on the right, grey rock on the dump on the left. The lever
## throws the switch; arrows on the open track show where the next cart goes. What a cart does at the end
## of its track counts: the furnace flares up or belches black smoke. Three wrong carts end the shift.

const MISTAKES := 3
const MAX_CARTS := 40
## Track from the mine portal to the switch, and the two branches after it (the rails: ForestDecorator.RAILS).
const IN := [Vector2(74, -251.0), Vector2(73, -243)]
const LEFT := [Vector2(73, -243), Vector2(69.4, -240.6), Vector2(66.4, -240.0)]   # dump (rock)
const RIGHT := [Vector2(73, -243), Vector2(77.6, -244.4), Vector2(82.4, -244.6)]  # smelter (ore, gems)
const FURNACE := Vector2(85.0, -244.6)
const DUMP := Vector2(63.7, -239.5)

var switch_right := true
var carts: Array[Dictionary] = []    # {node, kind, d (metres along), branch ("" until the switch), tip}
var spawn_in := 1.0
var spawned := 0
var correct := 0
var mistakes := 0
var speed := 2.4
var state := "play"
var junction := Vector3.ZERO
var lever: Node3D
var _blades: Node3D
var _arrows := {}                    # branch -> its arrows
var _throw := 1.0                    # where the lever stands: -1 left … 1 right
var _t := 0.0
var _pips: Array[int] = []


func _init() -> void:
	title = "Stellwerk mit Thrain"
	host_id = "thrain"


func describe() -> String:
	return "Stell die Weiche: Erz und Edelsteine in die Schmelze (rechts), Geröll auf die Halde (links). Thrain wartet am Stellwerk."


func goal_done() -> bool:
	return GameState.stat("switch_best") >= 15


func _h(p: Vector2) -> Vector3:
	return Vector3(p.x, world.map.height_at(p.x, p.y) + 0.1, p.y)


func begin() -> void:
	junction = _h(IN[1])
	for n in get_tree().get_nodes_in_group("decor_carts"):
		(n as Node3D).visible = false
	_build()
	var at := junction + Vector3(1.75, 0, 2.7)
	actor.teleport(_h(Vector2(at.x, at.z)))
	actor.face(junction, true)
	actor.custom_motion = true
	var h := host()
	if h:
		h.teleport(_h(Vector2(at.x + 1.7, at.z + 0.2)))
		h.face(junction, true)
		host_say("Erz nach rechts, Geröll nach links. Glück auf!", 3.5)
	look(Vector3(73.8, junction.y + 8.3, -230.4), Vector3(73.8, junction.y + 0.7, -242.4))
	zoom(43.0)
	hud.aside = true             # the mine is in the middle
	switch_right = true
	_throw = 1.0
	carts.clear()
	spawn_in = 0.4
	spawned = 0
	correct = 0
	mistakes = 0
	speed = 2.4
	state = "play"
	_pips.assign([0, 0, 0])
	hint("Tippen stellt die Weiche um" if Controls.touch_mode else "Der Hebel stellt die Weiche um")
	main_button("Weiche")
	_update_score()
	_pose()


func _build() -> void:
	# The signs over the two ends.
	_sign("SCHMELZE", _h(FURNACE) + Vector3(-1.2, 0, 2.9), Color("ffb04a"))
	_sign("HALDE", _h(DUMP) + Vector3(1.5, 0, 2.7), Color("c8c4ba"))
	# The switch: two blades that turn to the open track, a stand with the lever.
	_blades = Node3D.new()
	scene.add_child(_blades)
	_blades.global_position = junction
	var kit := MeshKit.new()
	for s: float in [-0.45, 0.45]:
		kit.box(Vector3(s, 0.12, 1.15), Vector3(0.1, 0.11, 2.3), Color("e8c860"))
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	_blades.add_child(mi)
	var foot := junction + Vector3(1.75, 0, 1.75)
	foot.y = world.map.height_at(foot.x, foot.z)
	var fk := MeshKit.new()
	fk.box(Vector3(0, 0.12, 0), Vector3(0.7, 0.24, 0.5), ForestModels.LOG_DARK)
	fk.box(Vector3(0, 0.27, 0), Vector3(0.46, 0.08, 0.3), ForestModels.IRON)
	put(fk.commit(), Transform3D(Basis(), foot))
	lever = put(ForestModels.switch_lever(), Transform3D(Basis(), foot + Vector3(0, 0.28, 0)))
	# Arrows on both tracks; the open one's glow.
	_arrows.clear()
	for side: String in ["left", "right"]:
		var track: Array = LEFT if side == "left" else RIGHT
		var node := Node3D.new()
		scene.add_child(node)
		_arrows[side] = node
		for k in 3:
			var p := _along(track, 2.9 + k * 1.35)
			var q := _along(track, 3.1 + k * 1.35)
			var ak := MeshKit.new()
			ak.use("glow")
			for s: float in [-1.0, 1.0]:
				ak.quad(Vector3(s * 0.62, 0, -0.32), Vector3(0, 0, 0.3), Vector3(0, 0, 0.66), Vector3(s * 0.62, 0, 0.04), Color("ffd84a"))
				ak.quad(Vector3(0, 0, 0.3), Vector3(s * 0.62, 0, -0.32), Vector3(s * 0.62, 0, 0.04), Vector3(0, 0, 0.66), Color("ffd84a"))
			var a := MeshInstance3D.new()
			a.mesh = ak.commit()
			a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(a)
			a.global_transform = Transform3D(Basis(Vector3.UP, atan2(q.x - p.x, q.y - p.y)), _h(p) + Vector3(0, 0.17, 0))


## A wooden board on a post, its face to the camera.
func _sign(text: String, at: Vector3, col: Color) -> void:
	var kit := MeshKit.new()
	kit.rod(Vector3(0, -0.3, -0.06), Vector3(0, 1.7, -0.06), 0.07, 0.06, 8, ForestModels.LOG_DARK)
	kit.box(Vector3(0, 1.75, 0), Vector3(2.7, 0.72, 0.1), Color("4a3020"), Color("6a4a30"))
	kit.box(Vector3(0, 1.75, 0.03), Vector3(2.54, 0.56, 0.08), Color("6b4830"))
	var board := put(kit.commit(), Transform3D(Basis(Vector3.RIGHT, -0.35), at))
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.0046
	l.outline_size = 14
	l.modulate = col
	l.position = Vector3(0, 1.75, 0.09)
	board.add_child(l)


func act() -> void:
	flip()


func flip() -> void:
	set_switch(not switch_right)


func set_switch(right: bool) -> void:
	if not active or state != "play" or right == switch_right:
		return
	switch_right = right
	Sound.play("clack", junction, 2.0, 0.7)
	Sound.play("clang", junction, -12.0, 0.6)


func game_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left"):
		set_switch(false)
	elif event.is_action_pressed("move_right"):
		set_switch(true)


func _update_score() -> void:
	set_score("%d Loren" % correct if correct != 1 else "1 Lore")
	set_pips(_pips)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_throw = move_toward(_throw, 1.0 if switch_right else -1.0, delta * 9.0)
	_pose()
	if state != "play":
		return
	spawn_in -= delta
	if spawn_in <= 0.0 and spawned < MAX_CARTS:
		_spawn()
		spawn_in = maxf(1.45, 3.6 - spawned * 0.085)
		speed = minf(4.8, 2.4 + spawned * 0.06)
	for c: Dictionary in carts.duplicate():
		_roll(c, delta)
	if (mistakes >= MISTAKES or (spawned >= MAX_CARTS and carts.is_empty())) and state == "play":
		_finish()


## Lever, blades and arrows as the switch stands; the player's hands on the lever.
func _pose() -> void:
	var tilt := -_throw * 0.5
	lever.rotation = Vector3(0, 0, tilt)
	var yaw := lerp_angle(atan2(LEFT[1].x - LEFT[0].x, LEFT[1].y - LEFT[0].y), atan2(RIGHT[1].x - RIGHT[0].x, RIGHT[1].y - RIGHT[0].y), _throw * 0.5 + 0.5)
	_blades.rotation = Vector3(0, yaw, 0)
	for side: String in _arrows:
		var open: bool = (side == "right") == switch_right
		var kids: Array = (_arrows[side] as Node3D).get_children()
		for k in kids.size():
			var a: MeshInstance3D = kids[k]
			a.visible = open
			a.scale = Vector3.ONE * (1.0 + 0.16 * maxf(0.0, sin(_t * 6.0 - k * 1.1)))
	var knob := lever.global_transform * Vector3(0, 1.08, 0)
	actor.velocity = Vector3.ZERO
	actor.puppet = {"r": knob + Vector3(0.05, 0, 0.05), "l": knob + Vector3(-0.05, -0.03, 0.05), "bend": 0.22, "crouch": 0.05, "stride": 0.18, "side": _throw * 0.2}


func _roll(c: Dictionary, delta: float) -> void:
	var node: Node3D = c["node"]
	var path := _path(c)
	var long := _length(path)
	if c["d"] < long:
		c["d"] = minf(c["d"] + speed * delta, long)
		if c["branch"] == "" and c["d"] >= _length(IN):
			c["branch"] = "right" if switch_right else "left"
			Sound.play("clack", junction, -6.0, 1.3)
		var pos := _along(path, c["d"])
		var ahead := _along(path, c["d"] + 0.6)
		var back := _along(path, maxf(0.0, c["d"] - 0.6))
		node.global_position = _h(pos)
		var yaw := atan2(ahead.x - back.x, ahead.y - back.y)
		node.rotation = Vector3(0, yaw, sin(c["d"] * 7.0) * 0.012)
		if c["d"] >= long:
			_arrive(c)
	else:
		# Tipped over the end of the track, then gone.
		c["tip"] += delta
		node.rotation.x = 0.85 * smoothstep(0.0, 0.3, c["tip"])
		if c["tip"] > 0.55:
			node.queue_free()
			carts.erase(c)


func _path(c: Dictionary) -> Array:
	var p: Array = IN.duplicate()
	var branch: String = c["branch"]
	if branch == "":
		branch = "right" if switch_right else "left"
	p.append_array((RIGHT if branch == "right" else LEFT).slice(1))
	return p


static func _length(pts: Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += (pts[i] as Vector2).distance_to(pts[i - 1])
	return l


static func _along(pts: Array, d: float) -> Vector2:
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var l := a.distance_to(b)
		if d <= l:
			return a.lerp(b, d / l)
		d -= l
	var z: Vector2 = pts[pts.size() - 1]
	return z + (z - (pts[pts.size() - 2] as Vector2)).normalized() * d


func _spawn() -> void:
	var r := rng.randf()
	var kind := "gems" if r < 0.1 else ("ore" if r < 0.55 else "rock")
	var node := put(ForestModels.mine_cart(kind), Transform3D(Basis(), _h(IN[0])))
	node.scale = Vector3.ONE * 1.12
	carts.append({"node": node, "kind": kind, "d": 0.0, "branch": "", "tip": 0.0})
	spawned += 1
	Sound.play("clack", _h(IN[0]), -4.0, 0.8)


## The cart that comes next to the switch (for tests and the film).
func next_cart() -> Dictionary:
	var best := {}
	for c: Dictionary in carts:
		if c["branch"] == "" and (best.is_empty() or c["d"] > best["d"]):
			best = c
	return best


static func wants_right(kind: String) -> bool:
	return kind != "rock"


## A cart tips its load out at the end of its track.
func _arrive(c: Dictionary) -> void:
	var right: bool = c["branch"] == "right"
	var ok: bool = right == wants_right(c["kind"])
	var at := (_h(FURNACE) + Vector3(-1.7, 1.0, 0)) if right else (_h(DUMP) + Vector3(0, 0.5, 0))
	if ok:
		var worth := 2 if c["kind"] == "gems" else 1
		correct += worth
		if right:
			Sound.play("clang", at, -6.0, 0.8)
			GameFx.burst(world, "spark", at, Vector3(-0.6, 1, 0), 1.6, Color(0, 0, 0, 0), 2.0)
			if c["kind"] == "gems":
				GameFx.burst(world, "star", at, Vector3(-0.4, 1, 0), 1.4, Color(0, 0, 0, 0), 2.0)
		else:
			Sound.play("dig", at, 3.0, 0.7)
			GameFx.burst(world, "stone", at, Vector3(-0.4, 1, 0.6), 1.3, Color(0, 0, 0, 0), 2.0)
			GameFx.burst(world, "dust", at, Vector3.UP, 1.4)
		Sound.play("coin", null, -10.0)
		pop("+%d" % worth, at + Vector3(0, 1.2, 0), UiTheme.GOLD if worth > 1 else UiTheme.CREAM, 44)
		learned()
		if c["kind"] == "gems":
			host_say("Edelsteine! Prima!", 1.5)
	else:
		_pips[mini(mistakes, MISTAKES - 1)] = GameHud.Pips.MISS
		mistakes += 1
		Sound.play("fail", null, -6.0)
		Sound.play("bump", at, 2.0)
		GameFx.burst(world, "smoke", at + Vector3(0, 0.8, 0), Vector3.UP, 2.0, Color("3a3634") if right else Color(0, 0, 0, 0), 2.2)
		pop("Falsch", at + Vector3(0, 1.4, 0), Color("ff8a7a"), 40)
		kick(0.15)
		host_say("Geröll in der Schmelze?!" if right else "Das Erz landet auf der Halde!", 2.0)
		remind()
	_update_score()


func _finish() -> void:
	state = "done"
	GameState.set_stat_max("switch_best", correct)
	var won := correct >= 15
	end_after(1.2, {"won": won, "money": correct * 15, "joy": 20.0 if won else 10.0,
		"text": "%d Loren richtig verteilt! %s" % [correct, "Thrain nickt anerkennend." if won else "Thrain: „Das üben wir noch.“"]})


func cleanup() -> void:
	carts.clear()
	go_home()
	for n in get_tree().get_nodes_in_group("decor_carts"):
		(n as Node3D).visible = true
