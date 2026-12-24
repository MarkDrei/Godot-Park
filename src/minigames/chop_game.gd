class_name ChopGame
extends Minigame
## Wood chopping duel against Holzfäller Holger: 30 seconds at the chopping block. Held, the axe goes up over the
## head; let go, it comes down as hard as it was high. Thin logs fall apart from half the height, thick ones want
## the whole swing or a second blow in the crack. The halves pile up beside the block. Whoever splits more logs
## wins; you keep some of the firewood.

const DURATION := 30.0
const RAISE := 0.62               # seconds until the axe is right up
const STRIKE := 0.11              # … until it is down again
const NEXT := 0.3                 # … until the next log stands there
## Logs: radius, how hard they are (a blow from right up is 1).
const LOGS := [[0.12, 0.42], [0.165, 0.72], [0.215, 1.2]]
const LEAST := 0.33               # lower than this it is only set down again (a tap)
const HOLGER_PAUSE := 0.42        # Holger takes his time between two logs

## One of the two at their block.
class Chopper:
	var who: Actor
	var block := Vector3.ZERO
	var axe: MeshInstance3D
	var halves: Array[MeshInstance3D] = [null, null]
	var kind := 1
	var left := 1.0              # what is left to split
	var lift := 0.0              # the axe: 0 down on the log … 1 right up
	var holding := false
	var power := 0.0             # of the blow that is coming down
	var striking := false
	var wait := 0.0              # until the next log stands there
	var splits := 0
	var pile: MultiMesh
	var stacked := 0


var me: Chopper
var him: Chopper
var time_left := DURATION
var state := "play"
var flying: Array = []           # halves on their way to a pile: [node, from, to, chopper, t, turn]
var splits: int:
	get: return me.splits if me else 0
var holger_splits: int:
	get: return him.splits if him else 0
var _his_goal := 0.6
var _his_pause := 0.0


func _init() -> void:
	title = "Holzhacken gegen Holger"
	host_id = "holger"


func describe() -> String:
	return "30 Sekunden Holzhacken im Holzfällerlager: Spalte mehr Scheite als Holger!"


func goal_done() -> bool:
	return GameState.stat("chop_wins") > 0


func begin() -> void:
	var b := Vector2(-31, -158)
	for n in get_tree().get_nodes_in_group("chopping_block"):
		(n as Node3D).visible = false
	flying.clear()
	me = _chopper(actor, Vector3(b.x, world.map.height_at(b.x, b.y), b.y))
	him = _chopper(host(), Vector3(b.x + 2.9, world.map.height_at(b.x + 2.9, b.y), b.y))
	time_left = DURATION
	state = "play"
	_his_goal = 0.6
	_his_pause = 0.9
	host_say("Wer mehr Scheite schafft, gewinnt. Los!", 3.0)
	hint("Halten hebt die Axt, Loslassen schlägt zu")
	main_button("Hacken")
	_update_score()
	var mid := (me.block + him.block) * 0.5
	look(mid + Vector3(0, 1.75, 4.6), mid + Vector3(0, 1.12, -0.3))
	zoom(38.0)
	_pose(me)
	_pose(him)


func _chopper(who: Actor, block: Vector3) -> Chopper:
	var c := Chopper.new()
	c.who = who
	c.block = block
	who.stop_moving()
	who.set_item("")
	who.custom_motion = true
	who.yaw = 0.0
	who.global_transform = Transform3D(Basis(), block + Vector3(0, 0, -0.92))
	put(ForestModels.chop_block(), Transform3D(Basis(), block))
	c.axe = put(PropModels.item("axe"))
	var mm := MultiMeshInstance3D.new()
	c.pile = MultiMesh.new()
	c.pile.transform_format = MultiMesh.TRANSFORM_3D
	c.pile.mesh = ForestModels.half_log()
	c.pile.instance_count = 120
	c.pile.visible_instance_count = 0
	mm.multimesh = c.pile
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mm)
	_next_log(c)
	return c


func _next_log(c: Chopper) -> void:
	c.kind = rng.randi() % LOGS.size() if c.splits > 0 else 1
	c.left = LOGS[c.kind][1]
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		c.halves[i] = put(ForestModels.half_log(LOGS[c.kind][0]), Transform3D(Basis(Vector3.UP, 0.0 if i == 0 else PI), c.block + Vector3(0.002 * side, 0.5, 0)))


func _update_score() -> void:
	set_score("Du %d : %d Holger" % [splits, holger_splits])


func act() -> void:
	if state == "play" and not me.striking:
		me.holding = true


func let_go() -> void:
	if state == "play" and me.holding:
		me.holding = false
		_blow(me)


func _blow(c: Chopper) -> void:
	c.power = c.lift
	c.striking = true
	if c.power > 0.25:
		Sound.play("whoosh", c.block, -8.0 + 6.0 * c.power, 0.9)


func _process(delta: float) -> void:
	if not active:
		return
	if state == "play":
		time_left -= delta
		show_time(time_left, DURATION)
		_holger(delta)
		for c: Chopper in [me, him]:
			_swing(c, delta)
		if time_left <= 0.0:
			_finish()
	for c: Chopper in [me, him]:
		_pose(c)
	for f: Array in flying.duplicate():
		_fly(f, delta)


## Holger's rhythm: as high as the log needs, then down.
func _holger(delta: float) -> void:
	if him.striking or him.wait > 0.0:
		return
	if not him.holding:
		_his_pause -= delta
		if _his_pause <= 0.0:
			him.holding = true
			_his_goal = clampf(him.left + rng.randf_range(0.02, 0.2), 0.45, 0.99)
	elif him.lift >= _his_goal:
		him.holding = false
		_his_pause = HOLGER_PAUSE * rng.randf_range(0.7, 1.3)
		_blow(him)


func _swing(c: Chopper, delta: float) -> void:
	if c.wait > 0.0:
		c.wait -= delta
		if c.wait <= 0.0 and state == "play":
			_next_log(c)
	if c.striking:
		c.lift -= delta / STRIKE
		if c.lift <= 0.0:
			c.lift = 0.0
			c.striking = false
			_hit(c)
	elif c.holding:
		c.lift = minf(c.lift + delta / RAISE * (1.25 - 0.45 * c.lift), 1.0)


## The axe meets the log.
func _hit(c: Chopper) -> void:
	var top := c.block + Vector3(0, 0.98, 0)
	if c.wait > 0.0 or c.halves[0] == null:
		return
	if c.power < LEAST:
		if c == me:
			remind()
		return
	c.left -= c.power
	if c.left > 0.02:
		# Stuck in the crack: the next blow finishes it.
		Sound.play("thunk", top, 0.0 if c == me else -7.0, 1.2)
		GameFx.burst(world, "wood", top, Vector3.UP, 0.5)
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			c.halves[i].global_transform = Transform3D(Basis(Vector3.BACK, -side * 0.09) * Basis(Vector3.UP, 0.0 if i == 0 else PI), c.block + Vector3(0.03 * side, 0.5, 0))
		return
	c.splits += 1
	c.wait = NEXT
	Sound.play("chop", top, 3.0 if c == me else -5.0, rng.randf_range(0.92, 1.1))
	GameFx.burst(world, "wood", top, Vector3.UP, 1.1)
	if c == me:
		kick(0.07)
		learned()
		pop(str(c.splits), top + Vector3(0, 0.45, 0), UiTheme.GOLD if c.splits > holger_splits else UiTheme.CREAM, 46)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		flying.append([c.halves[i], c.halves[i].global_transform, _slot(c, side, c.stacked), c, 0.0])
		c.halves[i] = null
	c.stacked += 1
	_update_score()


## Where the k-th half comes to lie on the pile at `side` of the block: a row of four, then the next on top.
func _slot(c: Chopper, side: float, k: int) -> Transform3D:
	var row := k % 4
	var layer := k / 4
	var x := side * (0.74 + row * 0.25 + (layer % 2) * 0.1)
	var at := Vector3(c.block.x + x, 0, c.block.z + 0.32 + 0.05 * ((k * 7) % 3 - 1))
	at.y = world.map.height_at(at.x, at.z) + 0.02 + layer * 0.15
	# Lying down, the split face up.
	var lie := Basis(Vector3.UP, ((k * 5) % 7 - 3) * 0.05) * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, -PI / 2)
	return Transform3D(lie, at + Vector3(0, 0.0, 0.23))


func _fly(f: Array, delta: float) -> void:
	f[4] += delta / 0.55
	var k := minf(f[4], 1.0)
	var a: Transform3D = f[1]
	var b: Transform3D = f[2]
	var node: MeshInstance3D = f[0]
	var pos := a.origin.lerp(b.origin, k) + Vector3(0, sin(k * PI) * 0.55, 0)
	var turn := Quaternion(a.basis.orthonormalized()).slerp(Quaternion(b.basis.orthonormalized()), minf(k * 1.4, 1.0))
	node.global_transform = Transform3D(Basis(turn), pos)
	if k >= 1.0:
		flying.erase(f)
		var c: Chopper = f[3]
		var n := c.pile.visible_instance_count
		if n < c.pile.instance_count:
			c.pile.set_instance_transform(n, b)
			c.pile.visible_instance_count = n + 1
		node.queue_free()
		if c == me:
			Sound.play("clack", b.origin, -9.0, 0.8)


## Body and axe for how high it is.
func _pose(c: Chopper) -> void:
	if state == "done":
		return
	var u := c.lift
	var ease_u := u if c.striking else smoothstep(0.0, 1.0, u)
	var s := (c.who.rig as HumanRig).s if c.who.rig is HumanRig else 1.0
	var up := lerpf(-0.72, 1.75, ease_u)            # the arms: from down in front to over the head
	var tip := lerpf(0.02, 2.45, ease_u)            # the axe: flat ahead to back over the head
	var hands := c.who.global_position + Vector3(0, 1.36 * s + sin(up) * 0.5 - 0.02, 0.1 + cos(up) * 0.46)
	var dir := Vector3(0, sin(tip), cos(tip))
	c.who.velocity = Vector3.ZERO
	c.who.puppet = {"bend": 0.38 - 0.5 * ease_u, "crouch": 0.12 - 0.08 * ease_u, "stride": 0.05, "side": 0.0, "head": -0.1 - 0.15 * ease_u,
		"r": hands + dir * 0.2 + Vector3(-0.01, 0, 0), "l": hands + Vector3(0.01, 0, 0), "elbow_l": Vector3(1.0, -0.5, 0.1), "elbow_r": Vector3(1.0, -0.5, 0.1)}
	# The axe's head hangs at its -Y, the edge at +Z: it comes down edge first.
	var y := -dir
	var x := Vector3.RIGHT
	c.axe.global_transform = Transform3D(Basis(x, y, x.cross(y)), hands + dir * 0.07)


func _finish() -> void:
	state = "done"
	GameState.set_stat_max("chop_best", splits)
	var won := splits > holger_splits
	if won:
		GameState.add_stat("chop_wins")
	for c: Chopper in [me, him]:
		c.axe.visible = false
		c.who.puppet = {}
		c.who.anim = "idle"
	(actor if won else host()).play_anim("cheer", 1.6)
	var logs := splits / 4
	if logs > 0:
		actor.add_item("log", logs)
	host_say("Respekt!" if won else "Ha! Der Wald gehört mir!", 2.5)
	crowd(won)
	end_after(1.6, {"won": won, "money": 300 if won else 0, "joy": 22.0 if won else 10.0,
		"text": "Du: %d Scheite, Holger: %d. %s%s" % [splits, holger_splits, "Gewonnen – 3 € Siegprämie!" if won else "Holger war schneller.",
			" Du darfst %d Holzscheite mitnehmen." % logs if logs > 0 else ""]})


func cleanup() -> void:
	flying.clear()
	for c: Chopper in [me, him]:
		if c and is_instance_valid(c.who):
			c.who.puppet = {}
			c.who.anim = "idle"
			c.who.custom_motion = false
	for n in get_tree().get_nodes_in_group("chopping_block"):
		(n as Node3D).visible = true
	go_home()
