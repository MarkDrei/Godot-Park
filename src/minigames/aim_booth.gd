class_name AimBooth
extends BoothGame
## A booth where something is thrown at what stands at the back. Dragging (mouse, keys) moves a ring over the targets;
## held, the arm goes back and grows calm, after a while it begins to tremble; let go and it flies there. With one
## finger that is one move: touch, drag, let go.

const CALM := 0.55                # seconds until the arm is back
const TIRED := 2.6                # … until it trembles again

var aim := GameAim.new()          # metres right of and above `middle`
var middle := Vector2(0, 1.5)     # what the ring lies on first (x, y in the booth)
var plane := -0.4                 # the targets' z
var trembling := 0.05             # how far the ring wanders without holding (metres)
var hand: GameHand
var tries := 3
var throwing := false             # something is in the air: no aiming
var _ring: MeshInstance3D
var _held := 0.0
var _t := 0.0


## Hand, ring, button. `thing` as GameHand wants it.
func aim_begin(thing: Mesh, at: Transform3D, count: int, ring := 0.1) -> void:
	tries = count
	throwing = false
	_held = 0.0
	_t = rng.randf() * 10.0
	hand = GameHand.new(actor, thing, at)
	game.camera.add_child(hand)
	hand.take()
	_ring = GameFx.spot(scene, ring, Color(1, 0.98, 0.9, 0.95), 0.14)
	_ring.basis = Basis(right(), fwd(), -Vector3.UP).scaled(Vector3.ONE * ring)
	(_ring.material_override as ShaderMaterial).render_priority = 2
	aim.at = Vector2(rng.randf_range(0.25, 0.5) * (1.0 if rng.randf() < 0.5 else -1.0), 0.3)
	aim.limits = Rect2(-1.7, -0.8, 3.4, 1.8)
	aim.per_px = 0.0028
	aim.mouse_px = 0.0026
	aim.key_speed = 0.8
	hint("%s zielt, Halten beruhigt, Loslassen wirft" % ("Ziehen" if Controls.touch_mode else "Maus"))
	main_button("Werfen")


## How calm the arm is, 0..1.
func calm() -> float:
	return smoothstep(0.0, CALM, _held) * (1.0 - 0.85 * smoothstep(TIRED, TIRED + 1.6, _held))


## Where it would go now (in the booth: x, y).
func aim_xy() -> Vector2:
	var w := trembling * lerpf(1.0, 0.16, calm())
	return middle + aim.at + Vector2(sin(_t * 1.9) + 0.5 * sin(_t * 4.3 + 1.0), sin(_t * 2.4 + 0.7) + 0.5 * sin(_t * 5.1)) * w


func act() -> void:
	if not throwing and tries > 0:
		_held = 0.0


func let_go() -> void:
	if throwing or tries <= 0:
		return
	if _held < 0.16:
		remind()
		return
	learned()
	tries -= 1
	throwing = true
	throw_at(aim_xy(), hand.throw_it().origin)


## Override: it leaves the hand at `from` (world) for `to` (x, y in the booth).
func throw_at(_to: Vector2, _from: Vector3) -> void:
	pass


## The next one in the hand.
func next_throw() -> void:
	throwing = false
	_held = 0.0
	if tries > 0:
		hand.take()


func game_input(event: InputEvent) -> void:
	if not throwing:
		aim.feed(event, hud.size)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta * pace
	if not throwing:
		aim.tick(delta)
		if holding:
			_held += delta
	hand.back = move_toward(hand.back, 0.75 * smoothstep(0.0, CALM, _held) if holding and not throwing else 0.0, delta * 5.0)
	var q := aim_xy()
	_ring.visible = not throwing and tries > 0
	_ring.global_position = lp(q.x, q.y, plane + 0.2)
	hand.lean = aim.at
	var cam := camera()
	var turn := right() * aim.at.x * 0.3 + Vector3.UP * aim.at.y * 0.25
	glide(cam[0], (cam[1] as Vector3) + turn, delta, 8.0)
	booth_tick(delta)


## Override: per frame.
func booth_tick(_delta: float) -> void:
	pass


func booth_end() -> void:
	if is_instance_valid(hand):
		hand.queue_free()
