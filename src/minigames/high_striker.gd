class_name HighStriker
extends BoothGame
## Hau den Lukas with Muskel-Max: held, the mallet goes up over the head; right up, on tiptoe, there is the most
## behind the blow, but nobody holds a mallet that heavy for long: the arms sink and tremble. Let go and it comes down
## on the pad; the puck shoots up the pole, the eye with it, and at the very top the bell rings. Three strikes.

const POLE_LO := 0.72
const POLE_HI := 6.35
const BELL := 0.94             # power that rings the bell
const RAISE := 0.95            # seconds until the mallet is right up
const HOLD := 0.35             # … it stays there
const SINK := 1.6              # … and then sinks to half
const STRIKE := 0.13

var strikes := 3
var state := "ready"           # ready, lift, strike, fly, fall
var _puck: Node3D
var _mallet: MeshInstance3D
var _held := 0.0
var _up := 0.0                 # how high the mallet is, 0..1
var _t := 0.0
var _target := 0.0
var _best := 0.0
var _peak := 0.0
var _rung := false
var _pips: Array[int] = []


func _init() -> void:
	title = "Hau den Lukas"
	host_id = "max"
	booth = "striker"
	cost = 100


func describe() -> String:
	return "Hau den Lukas: Hol weit aus und schlag zu, bevor die Arme schwer werden. Die Glocke bringt zwölf Tickets. 1 € bei Muskel-Max im Westpark."


## The striker is no booth: its own spot and frame.
func center() -> Vector3:
	var p := FairLayout.place("high_striker")
	return Vector3(p.x, 0, p.y)


func fwd() -> Vector3:
	return Vector3(0, 0, 1)


func right() -> Vector3:
	return Vector3(1, 0, 0)


func basis() -> Basis:
	return Basis()


func begin() -> void:
	tickets = 0
	_root = scene
	pace = 1.0
	move_host_aside()
	keep_clear(lp(0, 0, 2.5), 4.0)
	for n in get_tree().get_nodes_in_group("striker_things"):
		(n as Node3D).visible = false
	_puck = Node3D.new()
	scene.add_child(_puck)
	var mi := MeshInstance3D.new()
	mi.mesh = FairModels.striker_puck()
	_puck.add_child(mi)
	_puck.global_position = lp(0, POLE_LO, 0.24)
	_mallet = put(FairModels.striker_mallet())
	actor.custom_motion = true
	strikes = 3
	_best = 0.0
	_held = 0.0
	_up = 0.0
	_t = 0.0
	state = "ready"
	_pips.assign([0, 0, 0])
	hint("Halten holt aus, Loslassen schlägt zu")
	main_button("Ausholen")
	host_say("Nur die Starken läuten die Glocke!")
	set_pips(_pips)
	show_tickets()
	_pose()
	look(lp(2.7, 1.75, 5.2), lp(-0.05, 1.45, 0.9))
	zoom(40.0)


func host_spot() -> Vector3:
	return lp(-3.1, 0, -0.5)


## The power of a blow after holding so long: growing, full for a moment, then weaker.
static func power_after(secs: float) -> float:
	if secs < RAISE:
		return pow(secs / RAISE, 1.5)
	if secs < RAISE + HOLD:
		return 1.0
	return maxf(0.45, 1.0 - (secs - RAISE - HOLD) / SINK * 0.55)


func act() -> void:
	if state == "ready" and strikes > 0:
		state = "lift"
		_held = 0.0


func let_go() -> void:
	if state != "lift":
		return
	if _held < 0.2:
		state = "ready"
		remind()
		return
	state = "strike"
	_t = 0.0
	strikes -= 1
	_target = clampf(power_after(_held) * (1.0 - 0.02 * rng.randf()), 0.05, 1.0)
	Sound.play("heave", null, -2.0, 0.9)
	Sound.play("whoosh", null, -4.0, 0.7)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	match state:
		"ready":
			_up = move_toward(_up, 0.0, delta * 3.0)
		"lift":
			_held += delta * pace
			_up = power_after(_held)
		"strike":
			_up = maxf(0.0, _up - delta / STRIKE)
			if _up <= 0.0:
				_hit()
		"fly":
			# Up with a rush, slower and slower.
			var secs := 0.35 + 0.5 * _target
			var k := minf(_t / secs, 1.0)
			_peak = lerpf(POLE_LO, POLE_HI, _target)
			_puck.global_position = lp(0, lerpf(POLE_LO, _peak, 1.0 - pow(1.0 - k, 2.2)), 0.24)
			if k >= 1.0:
				_top()
		"fall":
			var h := maxf(POLE_LO, _peak - 0.5 * 9.0 * _t * _t)
			_puck.global_position = lp(0, h, 0.24)
			if _t > 1.15:
				if strikes > 0:
					state = "ready"
				else:
					state = "done"
					var bell := _best >= BELL
					finish_round("Die Glocke hat geläutet! Muskel-Max ist beeindruckt." if bell else "Bester Schlag: %d von 100." % int(_best * 100), bell, 0.3)
	_pose()
	# The eye follows the puck up the pole.
	var y: float = _puck.global_position.y - lp(0, 0, 0).y
	var follow := state == "fly" or state == "fall" and _t < 0.55
	var eye := lp(2.7, 1.75, 5.2) if not follow else lp(2.2, maxf(1.6, y - 0.9), 5.0)
	var at := lp(-0.05, 1.45, 0.9) if not follow else lp(0, y + 0.1, 0.1)
	glide(eye, at, delta, 9.0 if follow else 4.0)


func _hit() -> void:
	state = "fly"
	_t = 0.0
	_best = maxf(_best, _target)
	_rung = false
	var at := lp(0, 0.5, 0.9)
	Sound.play("bump", null, 2.0, 0.8)
	Sound.play("thunk", null, 2.0, 0.7)
	GameFx.burst(world, "dust", at, Vector3.UP, 1.4)
	GameFx.ripple(world, at, 1.0, Color(1, 0.95, 0.8, 0.8), 0.4)
	kick(0.1 + 0.25 * _target)


func _top() -> void:
	state = "fall"
	_t = 0.0
	var won := 12 if _target >= BELL else int(_target * 8.0)
	var at := lp(0.55, (_peak if _target < BELL else POLE_HI + 0.2), 0.3)
	var n := 2 - strikes
	if _target >= BELL:
		_rung = true
		GameState.add_stat("bells_rung")
		Sound.play("achievement", null, 0.0)
		Sound.play("clang", null, 0.0, 1.6)
		GameFx.burst(world, "confetti", lp(0, 6.9, 0.3), Vector3.UP, 1.4)
		GameFx.ripple(world, lp(0, 6.75, 0.2), 1.3, Color(1, 0.9, 0.5, 0.9), 0.6, fwd())
		host_say("DING! Die Glocke!", 2.5)
		crowd(true, lp(0, 0, 3), 14.0)
		learned()
		_pips[n] = GameHud.Pips.PERFECT
	else:
		host_say(["Mehr Kraft!", "Nicht schlecht!", "Fast oben!"][mini(int(_target * 3.0), 2)], 2.0)
		_pips[n] = GameHud.Pips.HIT if _target > 0.5 else GameHud.Pips.MISS
		if _target < 0.6:
			remind()
	if won > 0:
		win_tickets(won, at, won == 12)
	set_pips(_pips)


## The player at the pad, the mallet in both hands: down in front, over the head, on tiptoe.
func _pose() -> void:
	var s := (actor.rig as HumanRig).s if actor.rig is HumanRig else 1.0
	var tired := state == "lift" and _held > RAISE + HOLD
	var u := smoothstep(0.0, 1.0, _up) if state != "strike" else _up
	var shake := sin(_t * 47.0) * 0.02 * clampf((_held - RAISE - HOLD) * 1.5, 0.0, 1.0) if tired else 0.0
	var tip := 0.05 * smoothstep(0.85, 1.0, _up)      # on tiptoe
	var feet := lp(-0.05, 0, 1.95)
	actor.velocity = Vector3.ZERO
	actor.yaw = PI
	actor.global_transform = Transform3D(Basis(Vector3.UP, PI), feet + Vector3(0, tip, 0))
	var up := lerpf(-0.75, 1.72, u) + shake
	var tilt := lerpf(-0.12, 2.35, u) + shake * 2.0
	var ahead := Vector3(0, 0, -1)
	var hands := feet + Vector3(0, 1.36 * s + sin(up) * 0.5 + tip, 0) + ahead * (0.1 + cos(up) * 0.46)
	var dir := Vector3(0, sin(tilt), 0) + ahead * cos(tilt)
	actor.puppet = {"bend": 0.42 - 0.6 * u, "crouch": 0.13 * (1.0 - u), "stride": 0.12, "head": -0.1 - 0.2 * u,
		"r": hands + dir * 0.2, "l": hands, "elbow_l": Vector3(1.0, -0.5, 0.1), "elbow_r": Vector3(1.0, -0.5, 0.1)}
	var y := -dir
	var x := Vector3.RIGHT
	_mallet.global_transform = Transform3D(Basis(x, y, x.cross(y)), hands + dir * -0.02)


func cleanup() -> void:
	for n in get_tree().get_nodes_in_group("striker_things"):
		(n as Node3D).visible = true
	_host_back()
	go_home()
