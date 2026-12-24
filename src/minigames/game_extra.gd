class_name GameExtra
extends Node3D
## Somebody who only belongs to a minigame's scene (a drummer, a customer): a person's body without a life of
## its own. `anim` as for an actor, or `puppet` (Actor.puppet) with the hands where the game wants them.

var rig: HumanRig
var anim := "idle"
var puppet := {}
var speed := 0.0
var kart: Car                    # the vehicle they drive: they sit in it, hands on the wheel
var jolt := 0.0                  # bumped: they are thrown about for a moment
var way := Vector3.INF           # where they are walking (go)
var _pace := 1.5
var _faces := INF                # which way they turn once there
var _in: Node3D                  # … or any thing they sit in (sit_in)
var _seat := Vector3.ZERO
var _wheel := Vector3.ZERO
var _wheel_r := 0.15
var _astride := false
var turned := 0.0                # how far they sit turned round in it


## How somebody from the crowd looks; `old_times`: dressed for the castle.
static func somebody(rng: RandomNumberGenerator, old_times := false) -> Dictionary:
	var woman := rng.randf() < 0.5
	var cloth := [Color("b8322a"), Color("2f5fa8"), Color("3f7a45"), Color("7a4a8a"), Color("c9862e"), Color("5a7a8a"), Color("a8564a"), Color("d0b070")]
	var look := {"height": rng.randf_range(1.6, 1.72) if woman else rng.randf_range(1.7, 1.86), "girth": rng.randf_range(0.95, 1.2),
		"skin": HumanRig.SKIN_TONES[rng.randi() % 5], "hair": (["long", "ponytail", "bun", "bob"] if woman else ["short", "curly", "bald_ring", "spiky"])[rng.randi() % 4],
		"hair_color": HumanRig.HAIR_COLORS[rng.randi() % 7], "top_color": cloth[rng.randi() % cloth.size()], "bottom": "pants",
		"bottom_color": [Color("3a4458"), Color("5a4632"), Color("4a4a50")][rng.randi() % 3], "shoes": Color("3a2a1e")}
	if old_times:
		look["top"] = "dress" if woman else ["shirt", "apron"][rng.randi() % 2]
		if rng.randf() < 0.4:
			look["hat"] = "cap" if not woman else "sunhat"
			look["hat_color"] = cloth[rng.randi() % cloth.size()]
	else:
		look["top"] = ["tshirt", "striped", "hoodie", "jacket"][rng.randi() % 4]
	return look


func _init(look := {}) -> void:
	rig = HumanRig.new()
	rig.build(look)
	add_child(rig)


func place(p: Vector3, yaw: float) -> void:
	global_position = p
	rotation.y = yaw


## Walks there and turns that way.
func go(p: Vector3, yaw: float, pace := 1.6) -> void:
	way = p
	_pace = pace
	_faces = yaw


func _walk(delta: float) -> void:
	speed = 0.0
	if way != Vector3.INF:
		var d := way - global_position
		d.y = 0.0
		if d.length() <= _pace * delta:
			global_position = way
			way = Vector3.INF
			return
		speed = _pace
		global_position += d.normalized() * _pace * delta
		rotation.y = rotate_toward(rotation.y, atan2(d.x, d.z), delta * 9.0)
	elif _faces != INF:
		rotation.y = rotate_toward(rotation.y, _faces, delta * 7.0)


func _process(delta: float) -> void:
	if way != Vector3.INF or _faces != INF:
		_walk(delta)
	var st := {"anim": anim, "speed": speed}
	if not puppet.is_empty():
		var pose := puppet.duplicate()
		for hand: String in ["l", "r"]:
			if pose.has(hand):
				pose[hand] = rig.to_local(pose[hand])
		st["anim"] = "puppet"
		st["puppet"] = pose
		st["sharpness"] = 26.0
	if is_instance_valid(_in):
		jolt = move_toward(jolt, 0.0, delta * 1.6)
		var xf := _in.global_transform
		global_transform = Transform3D(xf.basis.orthonormalized() * Basis(Vector3.UP, turned) * Basis(Vector3.BACK, 0.35 * jolt * sin(jolt * 14.0)), xf * (_seat - Vector3(0, HumanRig.SEATED, 0)))
		var apart := Vector3(_wheel_r, 0, 0).rotated(Vector3.UP, turned)
		var hands := [xf * (_wheel + apart), xf * (_wheel - apart)].map(func(p: Vector3) -> Vector3: return rig.to_local(p))
		st = {"anim": "sit", "speed": 0.0, "hands": hands}
		if _astride:
			st = {"anim": "puppet", "speed": 0.0, "puppet": {"ride": true, "l": hands[0], "r": hands[1]}, "sharpness": 26.0}
	elif is_instance_valid(kart):
		var at := kart.driver_place()
		global_transform = Transform3D(Basis(Vector3.UP, at[1]), at[0])
		st = {"anim": "sit", "speed": 0.0, "leg_room": kart.leg_room(), "hands": kart.hand_places().map(func(p: Vector3) -> Vector3: return rig.to_local(p))}
	rig.animate(delta, st)


## Sits in something that moves: the seat's top and the steering wheel (middle, radius) in its own frame.
## `astride`: like on a horse.
func sit_in(thing: Node3D, seat: Vector3, wheel: Vector3, radius := 0.15, astride := false) -> void:
	_astride = astride
	_in = thing
	_seat = seat
	_wheel = wheel
	_wheel_r = radius


## A racing helmet in a colour.
func helmet(col: Color) -> void:
	var at := BoneAttachment3D.new()
	at.bone_name = "head"
	rig.skel.add_child(at)
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.race_helmet(col)
	mi.position = Vector3(0, 0.12 * rig.head_s * rig.s, 0)
	mi.scale = Vector3.ONE * rig.head_s * rig.s
	at.add_child(mi)
