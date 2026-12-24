class_name BurgHorseGame
extends Minigame
## The tournament's riding games at the Ritterburg (doc/burg.md): the player rides one of the castle's
## horses down the lists with a lance. The horses are the paddock's (Cast.BURG_ANIMALS), taken out of their
## brains while the game uses them ("ridden") and put back after. Both games have the same grip on the
## lance: held, it rises; let go, it sinks under its weight (steer_lance). The lance is a mesh the
## game points from under the right arm, so what the player sees is what counts.

## The lanes either side of the tilt (z) and the ends of the lists (x).
const LANE_S := -116.4
const LANE_N := -119.6
const X0 := -320.0
const X1 := -256.0
## Where the rider's feet go above the horse's (sit poses lower the hips to the saddle).
const SADDLE := 1.15

## The lance's length from the grip to the tip (BurgModels.lance).
const LANCE := 3.0
## How fast the lance answers: rising while held, sinking when let go (radians per second).
const RISE := 0.62
const SINK := 0.56
const PITCH := Vector2(-0.34, 0.4)      # as far as it goes down and up

## Each horse's tournament colours.
const COLOURS := {"blitz": [Color("2f5fa8"), Color("f1e6cc")], "wolke": [Color("3f7a45"), Color("f1e6cc")], "donner": [Color("b8322a"), Color("e8bc3a")]}

var _horses: Array[Actor] = []
var _riders: Array[Actor] = []
var _lances := {}               # rider -> MeshInstance3D
var _helmets: Array[Node3D] = []
var _hoof := {}                 # horse -> the stride's beat that sounded last
var pitch := 0.0                # the player's lance: its angle, up is positive
var pitch_v := 0.0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null and world.burg.show_t < 0.0


func host_available() -> bool:
	return world.burg != null and super()


func blocked_text(a: Actor) -> String:
	return "gleich, die Ritter reiten gerade" if world.burg and world.burg.show_t >= 0.0 else super(a)


func lane(x: float, z: float) -> Vector3:
	return Vector3(x, world.map.walk_height(x, z), z)


## Takes a horse out of the paddock for the game, in its tournament dress.
func take_horse(id: String) -> Actor:
	var h := world.find_actor(id)
	if h == null:
		return null
	h.inside = false
	h.visible = true
	h.stop_moving()
	h.custom_motion = true
	h.anim = "idle"
	(h.brain as AnimalBrain).state = "ridden"
	if h.rig is HorseRig:
		(h.rig as HorseRig).set_tack(true, COLOURS[id][0], COLOURS[id][1])
	_horses.append(h)
	return h


## The horse and its rider at p, facing yaw, going `speed` m/s (the legs follow the speed).
func ride(rider: Actor, h: Actor, p: Vector3, yaw: float, speed: float) -> void:
	h.global_position = p
	h.yaw = yaw
	h.rotation.y = yaw
	h.velocity = Vector3(sin(yaw), 0, cos(yaw)) * speed
	var m := (h.rig as HorseRig).seat_motion() if h.rig is HorseRig else Vector2.ZERO
	if rider:
		if not rider in _riders:
			_riders.append(rider)
		rider.custom_motion = true
		rider.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, m.y * 0.6), p + Vector3(0, SADDLE + m.x, 0))
		rider.yaw = yaw
		rider.velocity = Vector3.ZERO
		rider.puppet = {"ride": true, "bend": 0.12 - m.y * 0.8, "l": rider.global_position + _ahead(yaw) * 0.42 + Vector3(0, 0.74, 0)}
		if _lances.has(rider):
			rider.puppet["r"] = lance_grip(rider)
			rider.puppet["elbow_r"] = Vector3(1.0, -0.5, -0.8)


func _ahead(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


## To the right of somebody facing yaw.
func _right(yaw: float) -> Vector3:
	return Vector3(-cos(yaw), 0, sin(yaw))


## Hoofbeats and dust under a galloping horse.
func gallop(h: Actor, speed: float) -> void:
	if speed < 1.0 or not h.rig is HorseRig:
		return
	var beat := int(floor((h.rig as HorseRig).phase / TAU * 3.0))
	if beat == int(_hoof.get(h, -1)):
		return
	_hoof[h] = beat
	Sound.play("hoof", h.global_position, -7.0 + 1.5 * float(beat % 3 == 0), 0.95 + 0.1 * float(beat % 3))
	if beat % 3 == 0:
		GameFx.burst(world, "dust", h.global_position - _ahead(h.yaw) * 0.8 + Vector3(0, 0.12, 0), Vector3(0, 0.4, 0) - _ahead(h.yaw) * 0.5, 0.7)


## Gives the rider a lance the game points (point_lance); takes the hand item away.
func give_lance(rider: Actor, a := Color("2f5fa8"), c := Color("f1e6cc")) -> MeshInstance3D:
	rider.set_item("")
	var mi := MeshInstance3D.new()
	mi.name = "Lance"
	mi.mesh = BurgModels.lance(a, c, LANCE)
	mi.set_meta("colours", [a, c])
	add_child(mi)
	_lances[rider] = mi
	return mi


## The rider's lance is whole again, or splintered after a hit.
func break_lance(rider: Actor, broken: bool) -> void:
	var mi: MeshInstance3D = _lances.get(rider)
	if mi:
		var c: Array = mi.get_meta("colours")
		mi.mesh = BurgModels.lance(c[0], c[1], LANCE, broken)


## A knight's helmet for the player, in the colour of the horse's cloth.
func give_helmet(rider: Actor, col: Color) -> void:
	var r := rider.rig as HumanRig
	if r == null:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = "head"
	r.skel.add_child(at)
	var mi := MeshInstance3D.new()
	mi.mesh = BurgModels.helmet(col)
	mi.position = Vector3(0, 0.12 * r.head_s * r.s, 0)
	mi.scale = Vector3.ONE * r.head_s * r.s * 1.06
	at.add_child(mi)
	_helmets.append(at)


## Where the rider holds the lance: under the right arm, in front of the saddle.
func lance_grip(rider: Actor) -> Vector3:
	return rider.global_position + Vector3(0, 0.98, 0) + _ahead(rider.yaw) * 0.2 + _right(rider.yaw) * 0.27


## Points the rider's lance from the grip at `target`. Returns the tip.
func point_lance(rider: Actor, target: Vector3) -> Vector3:
	var mi: MeshInstance3D = _lances.get(rider)
	var grip := lance_grip(rider)
	var dir := (target - grip).normalized()
	if mi:
		mi.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), grip)
	return grip + dir * LANCE


## The player's hand on the lance: up while the button is held, down by its weight when not. It
## answers softly, so short presses hold it level.
func steer_lance(delta: float) -> void:
	var want := RISE if holding else -SINK
	pitch_v += (want - pitch_v) * (1.0 - exp(-delta * 7.0))
	pitch += pitch_v * delta
	if pitch < PITCH.x or pitch > PITCH.y:
		pitch = clampf(pitch, PITCH.x, PITCH.y)
		pitch_v = 0.0


func drop_lances() -> void:
	for mi: MeshInstance3D in _lances.values():
		if is_instance_valid(mi):
			mi.queue_free()
	_lances.clear()
	for h in _helmets:
		if is_instance_valid(h):
			h.queue_free()
	_helmets.clear()


## Back to the paddock: the horses graze again, the riders stand beside the lists.
func release_horses() -> void:
	for h in _horses:
		if not is_instance_valid(h):
			continue
		if h.rig is HorseRig:
			(h.rig as HorseRig).set_tack(false)
		h.custom_motion = false
		h.velocity = Vector3.ZERO
		(h.brain as AnimalBrain).state = "idle"
		var home: Array = h.def.get("home", [])
		if home.size() == 2:
			h.teleport(Vector3(home[0], world.map.walk_height(home[0], home[1]), home[1]))
	_horses.clear()
	_riders.clear()
	_hoof.clear()


func dismount(rider: Actor, at: Vector3) -> void:
	if not is_instance_valid(rider):
		return
	rider.custom_motion = false
	rider.puppet = {}
	rider.anim = "idle"
	rider.set_item("")
	rider.rotation = Vector3(0, rider.yaw, 0)
	rider.teleport(at)
