class_name BurgTug
extends Minigame
## Tauziehen against Ritter Kunibert (doc/burg.md) to the beat of a drum: both dig in their heels, on every
## beat the drummer's mallet comes down and Kunibert heaves; whoever pulls with it moves the rope, whoever pulls
## beside it slips. The red ribbon on the rope over one's own flag wins, 3 €. "Stärker als ein Ritter".

const BEAT := 0.92              # seconds between beats at the start …
const FASTER := 0.78            # … and at the end
const WINDOW := 0.2             # seconds either side of a beat that count
const PULL := 0.105             # metres the rope moves for a pull right on the beat
const KNIGHT := 0.042           # what Kunibert pulls on every beat
const SLIP := 0.05              # … and more when the player slips
const EDGE := 1.0               # metres from the middle to each flag
const TIME := 45.0
const GRIP := 1.45              # metres from the ribbon to the front hands

var rope := 0.0                 # the ribbon's way to the player's side (metres, negative: Kunibert's)
var t := 0.0
var beat := 0                   # the beat that is on or comes next
var beat_at := 1.8              # when it sounds
var pulled := false             # pulled (or slipped) at this beat
var struck := false             # this beat has sounded
var state := "pull"
var knight: Actor
var pitch := Vector3.ZERO
var drummer: GameExtra
var _root: Node3D
var _rope_mesh: MeshInstance3D
var _ribbon: Node3D
var _drum: Node3D
var _mallets: Array[Node3D] = []
var _shown := 0.0               # the rope as drawn (follows `rope`)
var _mine := 0.0                # how far the player leans into it right now, 0..1
var _his := 0.0
var _slip := 0.0


func _init() -> void:
	title = "Tauziehen"
	host_id = "kunibert"


func describe() -> String:
	return "Zieh Ritter Kunibert über die Linie: im Takt der Trommel ziehen! 3 € für den Sieg."


func goal_done() -> bool:
	return GameState.stat("tug_wins") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Tauziehen gegen Kunibert"


func begin() -> void:
	var p := BurgLayout.place("tug")
	pitch = Vector3(p.x, world.map.walk_height(p.x, p.y), p.y)
	knight = host()
	rope = 0.0
	_shown = 0.0
	t = 0.0
	beat = 0
	beat_at = 1.8
	pulled = false
	struck = false
	state = "pull"
	_root = Node3D.new()
	add_child(_root)
	world.burg.props["tug"].visible = false
	_build()
	for a: Actor in [actor, knight]:
		a.stop_moving()
		a.custom_motion = true
	_place(0.0)
	host_say("Dann zieh mal, wenn du kannst!", 3.0)
	hint("Mit jedem Trommelschlag ziehen")
	main_button("Hau ruck!")
	show_time(TIME, TIME)


func _build() -> void:
	# Chalk line in the middle, a flag on either side.
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.015, 0), Vector3(0.09, 0.02, 2.6), Color("f4f1e6"))
	for s: float in [-1.0, 1.0]:
		var col: Color = BurgModels.BLUE if s > 0 else BurgModels.RED
		kit.box(Vector3(s * EDGE, 0.015, 0), Vector3(0.07, 0.02, 1.9), col)
		kit.rod(Vector3(s * EDGE, 0, -0.95), Vector3(s * EDGE, 0.95, -0.95), 0.02, 0.016, 6, BurgModels.WOOD_DARK)
		kit.use("canvas")
		var q := [Vector3(s * EDGE, 0.93, -0.95), Vector3(s * EDGE + s * 0.42, 0.8, -0.95), Vector3(s * EDGE, 0.66, -0.95)]
		kit.tri_c(q[0], q[1], q[2], Color(col, 1), Color(col, 0.3), Color(col, 1))
		kit.tri_c(q[0], q[2], q[1], Color(col, 1), Color(col, 1), Color(col, 0.3))
		kit.use("solid")
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.position = pitch
	_root.add_child(mi)
	_rope_mesh = MeshInstance3D.new()
	var rk := MeshKit.new()
	rk.smooth = true
	# Taut between the hands, behind them the ends hang down and trail on the ground.
	var pts: Array[Vector3] = []
	for k in 97:
		var x := lerpf(-3.9, 3.9, k / 96.0)
		var u := maxf(0.0, absf(x) - GRIP - 0.3)
		pts.append(Vector3(signf(x) * (GRIP + 0.3 + u * (0.45 + 0.25 * u)) if u > 0.0 else x, -minf(0.95, u * 1.15 + u * u * 0.4), 0.1 * sin(u * 2.4)))
	for k in 96:
		rk.rod(pts[k], pts[k + 1], 0.036, 0.033, 8, Color("d2b273") if k % 2 == 0 else Color("bd9a5c"), false)
	_rope_mesh.mesh = rk.commit()
	_root.add_child(_rope_mesh)
	_ribbon = Node3D.new()
	var bk := MeshKit.new()
	bk.smooth = true
	bk.rod(Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), 0.055, 0.055, 10, BurgModels.RED)
	for s: float in [-1.0, 1.0]:
		bk.quad(Vector3(-0.05, -0.02, 0.05), Vector3(0.03, -0.02, 0.05), Vector3(0.06 * s + 0.03, -0.42, 0.06), Vector3(0.06 * s - 0.05, -0.4, 0.06), BurgModels.RED)
		bk.quad(Vector3(0.03, -0.02, 0.045), Vector3(-0.05, -0.02, 0.045), Vector3(0.06 * s - 0.05, -0.4, 0.055), Vector3(0.06 * s + 0.03, -0.42, 0.055), BurgModels.RED.darkened(0.2))
	var rmi := MeshInstance3D.new()
	rmi.mesh = bk.commit()
	_ribbon.add_child(rmi)
	_root.add_child(_ribbon)
	# The drummer behind the rope.
	drummer = GameExtra.new({"height": 1.62, "skin": Color("eac09c"), "hair": "short", "hair_color": Color("7a4a26"), "hat": "cap", "hat_color": Color("d9b44a"),
		"top": "shirt", "top_color": Color("3f7a45"), "bottom": "pants", "bottom_color": Color("5a3e26"), "shoes": Color("3a2a1e")})
	_root.add_child(drummer)
	drummer.place(pitch + Vector3(0, 0, -2.3), 0.0)
	_drum = Node3D.new()
	_drum.position = pitch + Vector3(0, 0, -1.7)
	var dk := MeshKit.new()
	dk.smooth = true
	dk.cylinder(Vector3(0, 0.12, 0), 0.66, 0.42, 0.42, 20, Color("a8432e"), false)
	dk.cylinder(Vector3(0, 0.76, 0), 0.03, 0.43, 0.43, 20, Color("efe4c8"))
	for y: float in [0.13, 0.75]:
		dk.torus(Vector3(0, y, 0), 0.43, 0.026, 20, 6, Color("d9b44a"))
	for k in 10:
		var a0 := TAU * k / 10
		var a1 := TAU * (k + 0.5) / 10
		dk.rod(Vector3(cos(a0) * 0.43, 0.74, sin(a0) * 0.43), Vector3(cos(a1) * 0.43, 0.15, sin(a1) * 0.43), 0.008, 0.008, 4, Color("f1e6cc"))
		dk.rod(Vector3(cos(a1) * 0.43, 0.15, sin(a1) * 0.43), Vector3(cos(a0 + TAU / 10) * 0.43, 0.74, sin(a0 + TAU / 10) * 0.43), 0.008, 0.008, 4, Color("f1e6cc"))
	var dmi := MeshInstance3D.new()
	dmi.mesh = dk.commit()
	_drum.add_child(dmi)
	_root.add_child(_drum)
	_mallets.clear()
	for k in 2:
		var mk := MeshKit.new()
		mk.smooth = true
		mk.rod(Vector3(0, 0, 0), Vector3(0, 0, 0.34), 0.014, 0.012, 6, BurgModels.WOOD)
		mk.sphere(Vector3(0, 0, 0.37), Vector3(0.05, 0.05, 0.055), Color("f1e6cc"), 5, 8)
		var m := MeshInstance3D.new()
		m.mesh = mk.commit()
		_root.add_child(m)
		_mallets.append(m)


func spacing() -> float:
	return lerpf(BEAT, FASTER, clampf(t / 25.0, 0.0, 1.0))


## Seconds to the nearest beat (negative before it).
func beat_offset() -> float:
	return t - beat_at


func act() -> void:
	if state != "pull" or pulled:
		return
	pulled = true
	var off := absf(beat_offset())
	if off <= WINDOW:
		var good := off <= 0.09
		rope += PULL * (1.0 if good else 0.78)
		_mine = 1.0
		Sound.play("heave", actor.global_position, 0.0, 1.0 if good else 0.92)
		GameFx.burst(world, "dust", actor.global_position + Vector3(-0.3, 0.05, 0.1), Vector3(-0.4, 0.5, 0.3), 0.7 if good else 0.45)
		if good:
			learned()
	else:
		_slip = 1.0
		rope -= SLIP
		Sound.play("sand", actor.global_position, 2.0)
		GameFx.burst(world, "sand", actor.global_position + Vector3(-0.35, 0.05, 0), Vector3(-1, 0.6, 0), 0.7)
		_misses += 1
		if _misses % 3 == 0:
			remind()


var _misses := 0


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	if state == "pull":
		if not struck and t >= beat_at:
			struck = true
			_his = 1.0
			rope -= KNIGHT
			Sound.play("drum", _drum.position + Vector3(0, 0.8, 0), 6.0, 1.0 if beat % 4 else 0.88)
			GameFx.ripple(_root, _drum.position + Vector3(0, 0.8, 0), 0.62, Color(1, 0.95, 0.8, 0.8), 0.35)
			GameFx.ripple(_root, _drum.position + Vector3(0, 0.04, 0), 1.7, Color(1, 0.95, 0.8, 0.35), 0.5)
		if t > beat_at + spacing() * 0.5:
			beat += 1
			beat_at += spacing()
			pulled = false
			struck = false
		show_time(TIME - t, TIME)
		if absf(rope) >= EDGE or t >= TIME:
			_decide()
	_mine = move_toward(_mine, 0.0, delta * 2.4)
	_his = move_toward(_his, 0.0, delta * 2.4)
	_slip = move_toward(_slip, 0.0, delta * 1.8)
	_shown = lerpf(_shown, rope, 1.0 - exp(-delta * 11.0))
	_place(delta)


## Everybody and the rope for this moment.
func _place(delta: float) -> void:
	var h := 0.98
	var mid := pitch + Vector3(_shown, h, 0)
	_rope_mesh.global_position = mid
	_ribbon.global_position = mid
	_ribbon.rotation.z = (_mine - _his) * 0.25
	var fall := smoothstep(0.0, 0.5, t - _over) if state == "done" else 0.0
	for a: Actor in [actor, knight]:
		var s := 1.0 if a == actor else -1.0
		var pull := _mine if a == actor else _his
		var lost: bool = state == "done" and (rope > 0.0) != (a == actor)
		var lean := 0.24 + 0.17 * pull - (0.3 * _slip if a == actor else 0.0)
		var front := mid + Vector3(s * GRIP, 0, 0)
		if state == "done":
			lean = lerpf(lean, -0.75 if lost else 0.0, fall)
		a.yaw = -PI / 2 * s
		a.global_transform = Transform3D(Basis(Vector3.UP, a.yaw), Vector3(pitch.x + _shown + s * (GRIP + 0.36 + 0.1 * pull), pitch.y, pitch.z))
		a.velocity = Vector3.ZERO
		if state == "done" and not lost:
			a.puppet = {}
			a.anim = "cheer"
			continue
		a.puppet = {"lean": -lean, "bend": 0.12 - 0.2 * pull + (0.9 * fall if lost else 0.0), "crouch": 0.16 + 0.05 * pull + (0.24 * fall if lost else 0.0), "stride": 0.42, "head": 0.12,
			"r": front, "l": front + Vector3(s * 0.24, 0.0, 0.02), "elbow_l": Vector3(0.9, -0.7, -0.3), "elbow_r": Vector3(0.9, -0.7, -0.3)}
	# The mallets rise between the beats and come down on them, right and left in turn.
	var to_beat := clampf((t - beat_at) / spacing() + 0.5, 0.0, 1.0) if state == "pull" else 0.5
	var hands := []
	for k in 2:
		var mine := (beat % 2) == k
		var up: float
		if mine:
			up = smoothstep(0.0, 0.3, to_beat) * (1.0 - smoothstep(0.36, 0.5, to_beat)) if to_beat < 0.5 else 0.0
		else:
			up = 0.12
		var x := -0.17 if k == 0 else 0.17
		var hand := _drum.position + Vector3(x * 1.5, 0.93 + up * 0.62, -0.3)
		hands.append(hand)
		var head := _drum.position + Vector3(x * 0.5, 0.81 + up * 0.86, 0.02)
		_mallets[k].global_transform = Transform3D(Basis.looking_at(-(head - hand).normalized(), Vector3.UP), hand)
	drummer.puppet = {"r": hands[0], "l": hands[1], "bend": 0.1, "head": 0.1, "crouch": 0.03}
	glide(pitch + Vector3(_shown * 0.55, 1.62, 4.75), pitch + Vector3(_shown * 0.55, 0.98, -0.6), maxf(delta, 0.001), 5.0)
	zoom(41.0)


var _over := 0.0


func _decide() -> void:
	state = "done"
	_over = t
	var won := rope > 0.0
	if won:
		GameState.add_stat("tug_wins")
		crowd(true, pitch)
	Sound.play("bump", pitch, 0.0)
	var down := pitch + Vector3(rope + (-GRIP if won else GRIP), 0.1, 0)
	later(0.45, func() -> void:
		GameFx.burst(world, "dust", down, Vector3.UP, 1.6)
		GameFx.burst(world, "sand", down, Vector3.UP, 1.2))
	end_after(1.9, {"won": won, "money": 300 if won else 0, "joy": 20.0 if won else 8.0,
		"text": "Kunibert landet im Sand! „Du bist stärker als ein Ritter!“" if won else "Kunibert zieht dich über die Linie. „Nicht schlecht für einen Bürger!“"})


func cleanup() -> void:
	for a: Actor in [actor, knight]:
		if is_instance_valid(a):
			a.puppet = {}
			a.anim = "idle"
			a.custom_motion = false
			a.rotation = Vector3(0, a.yaw, 0)
	_misses = 0
	if is_instance_valid(_root):
		_root.queue_free()
	if world.burg:
		world.burg.props["tug"].visible = true
