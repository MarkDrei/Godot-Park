class_name HumanRig
extends Rig
## Procedurally modelled and animated person.
##
## Appearance keys (all optional):
##   height (m), girth, child, skin, hair, hair_color, beard, glasses, hat, hat_color,
##   top, top_color, top_color2, bottom, bottom_color, shoes, extras (Array of strings)

const SKIN_TONES := [Color("f5d0b5"), Color("eac09c"), Color("d9a77e"), Color("b47d57"), Color("8d5a3b"), Color("5e3a26")]
const HAIR_COLORS := [Color("2b1d14"), Color("4a2f1e"), Color("7a4a26"), Color("c9a25c"), Color("e8d39a"), Color("b0442a"), Color("9a9a9a"), Color("e8e8e8")]

## How things are held. "up": upright in the fist whatever the arm does (the thing's origin lies so
## far from the fist); "body": before the chest or the mouth in both hands, placed on the standing
## body; everything else goes with the hand.
const GRIP := {
	"umbrella": ["up", Vector3(0, 0.8, 0)], "balloon": ["up", Vector3(0, -0.02, 0)], "icecream": ["up", Vector3(0, 0.05, 0)],
	"candyfloss": ["up", Vector3(0, 0.09, 0)], "almond_cone": ["up", Vector3(0, 0.03, 0)], "crepe": ["up", Vector3(0, 0.0, 0)],
	"fries": ["up", Vector3(0, 0.04, 0)], "flower": ["up", Vector3(0, -0.08, 0)], "basket": ["up", Vector3(0, 0.1, 0)],
	"bag": ["up", Vector3.ZERO], "briefcase": ["up", Vector3(0, 0.03, 0)],
	"newspaper": ["body", Vector3(0, 1.31, 0.33), Vector3(-0.45, 0, 0)], "map": ["body", Vector3(0, 1.31, 0.34), Vector3(-0.5, 0, 0)],
	"guitar": ["body", Vector3(-0.09, 1.1, 0.2), Vector3(-0.12, 0, -1.2)],
}
## Seated without a seat height given: how far the seat lies above the person's origin.
const SEATED := 0.46
## Things that go with the hand but were made for the wrist: no shift into the fist.
const AT_WRIST := ["bow", "arrow", "lance"]

var look := {}
var s := 1.0          # body scale (height / 1.75)
var wide := 1.0       # … of the widths: small people are not as narrow as they are short
var head_s := 1.0     # extra head scale (children have big heads)
var arm_x := []       # how far out shoulder, elbow and hand are
var leg_x := []       # … hip and knee
var swing_legs := -1.0    # on a swing: 0 folded under … 1 stretched out (SwingGame), below 0 on their own
var _blink := 2.0
var _closed := false
var _mood_mouth := 1  # 1 happy, 0 neutral, -1 sad


func build(appearance: Dictionary) -> void:
	look = appearance
	var child: bool = look.get("child", false)
	var h: float = look.get("height", 1.15 if child else 1.75)
	s = h / 1.75
	head_s = 1.3 * 1.05 if child else 1.1
	height = h + 0.05 + (head_s - 1.0) * 0.25 * s
	var g: float = look.get("girth", 1.0)
	wide = lerpf(s, 1.0, 0.45)
	var rb := RigBuilder.new()
	rb.bone("root", "", Vector3.ZERO)
	rb.bone("hips", "root", Vector3(0, 0.93 * s, 0))
	rb.bone("spine", "hips", Vector3(0, 1.08 * s, 0))
	rb.bone("chest", "spine", Vector3(0, 1.3 * s, 0))
	rb.bone("neck", "chest", Vector3(0, 1.52 * s, 0))
	rb.bone("head", "neck", Vector3(0, 1.6 * s, 0))
	var head_c := Vector3(0, 1.6 * s + 0.12 * head_s * s, 0)
	_head_c = head_c
	rb.bone("eyes", "head", head_c + Vector3(0, 0.02, 0.1) * head_s * s)
	rb.bone("mouth_happy", "head", head_c + Vector3(0, -0.055, 0.115) * head_s * s)
	rb.bone("mouth_sad", "head", head_c + Vector3(0, -0.06, 0.115) * head_s * s)
	# Stout people carry their arms further out.
	var out := maxf(g - 1.0, -0.1)
	arm_x = [(0.192 + out * 0.13) * wide, (0.222 + out * 0.2) * wide, (0.232 + out * 0.2) * wide]
	leg_x = [(0.09 + out * 0.04) * wide, (0.098 + out * 0.04) * wide]
	for side: String in ["l", "r"]:
		var x := 1.0 if side == "l" else -1.0
		rb.bone("upper_arm_" + side, "chest", Vector3(arm_x[0] * x, 1.45 * s, 0))
		rb.bone("forearm_" + side, "upper_arm_" + side, Vector3(arm_x[1] * x, 1.18 * s, 0))
		rb.bone("hand_" + side, "forearm_" + side, Vector3(arm_x[2] * x, 0.93 * s, 0.02))
		rb.bone("fingers_" + side, "hand_" + side, Vector3((arm_x[2] + 0.004) * x, 0.93 * s - 0.062 * wide, 0.02))
		rb.bone("thigh_" + side, "hips", Vector3(leg_x[0] * x, 0.9 * s, 0))
		rb.bone("shin_" + side, "thigh_" + side, Vector3(leg_x[1] * x, 0.5 * s, 0))
	if look.get("top", "") in ["dress", "robe"] or look.get("bottom", "") == "skirt":
		rb.bone("skirt", "hips", Vector3(0, 0.93 * s, 0))   # its back: swings with the rear leg, tucked in when sitting
	var b := BodyKit.new(rb.bones)
	HumanBody.new(self, b).build(head_c)
	_init_skeleton(rb.finish(b.commit("character")))
	set_bone_scale("mouth_sad", Vector3.ZERO)


func _c(key: String, fallback: Color) -> Color:
	var v = look.get(key, fallback)
	return v if v is Color else Color(v)


## The mouth's colour, with contrast to the skin: lighter on dark skin, deeper on medium skin.
func _mouth_color(col: Color) -> Color:
	var lum := _c("skin", SKIN_TONES[1]).get_luminance()
	if lum < 0.45:
		return Color("d88a78") if col == Color("8a3a32") else Color("c07868")
	if lum < 0.62:
		return Color("5a1a18") if col == Color("8a3a32") else Color("4a1814")
	return col


# --- Animation -------------------------------------------------------------------------

func set_mood(joy: float) -> void:
	var m := 1 if joy >= 45.0 else (0 if joy >= 25.0 else -1)
	if m == _mood_mouth:
		return
	_mood_mouth = m
	set_bone_scale("mouth_happy", Vector3.ONE if m == 1 else (Vector3(0.8, 0.3, 1.0) if m == 0 else Vector3.ZERO))
	set_bone_scale("mouth_sad", Vector3.ONE if m == -1 else Vector3.ZERO)


func pose(delta: float, st: Dictionary) -> void:
	var anim: String = st.get("anim", "idle")
	var speed: float = st.get("speed", 0.0)
	var sad: bool = st.get("sad", false)
	var tired: bool = st.get("tired", false)
	# Blinking.
	_blink -= delta
	var asleep := anim == "sleep"
	if _blink <= 0.0 and not _closed:
		_closed = true
		_blink = 0.13
	elif _blink <= 0.0:
		_closed = false
		_blink = randf_range(2.0, 5.0)
	set_bone_scale("eyes", Vector3(1, 0.12, 1) if (_closed or asleep) else Vector3.ONE)

	var moving := speed > 0.15 and anim in ["idle", "walk", "run", "phone", "eat", "photo", "look_map", "sad", "mime", "hold", "dog_walk", "carry"]
	if moving:
		_walk(delta, speed, anim)
	else:
		_idle(delta)
	var seated := anim in ["sit", "sleep", "swing", "blanket", "chess", "read", "slide", "ride"]
	set_bone_scale("skirt", Vector3(1.0, 0.1, 0.6) if seated else Vector3.ONE)
	if anim != "idle" and anim != "walk" and anim != "run":
		_act(anim, st, moving)
	_fingers(anim)
	_overlays(st, sad, tired, asleep)


## What somebody does besides standing and walking.
func _act(anim: String, st: Dictionary, moving: bool) -> void:
	match anim:
		"sit", "sleep", "swing", "blanket", "chess", "read", "slide", "ride":
			_sit(st, anim)
		"climb":
			# Hands and feet take turns on the rungs.
			var c := sin(time * 7.0)
			rot("upper_arm_r", Vector3(-2.5 - c * 0.4, 0, -0.15))
			rot("upper_arm_l", Vector3(-2.5 + c * 0.4, 0, 0.15))
			rot("forearm_r", Vector3(-0.3, 0, 0))
			rot("forearm_l", Vector3(-0.3, 0, 0))
			rot("thigh_r", Vector3(-0.9 - c * 0.5, 0, 0))
			rot("thigh_l", Vector3(-0.9 + c * 0.5, 0, 0))
			rot("shin_r", Vector3(1.1 + c * 0.3, 0, 0))
			rot("shin_l", Vector3(1.1 - c * 0.3, 0, 0))
			rot("chest", Vector3(0.15, 0, 0))
		"bounce":
			# On the trampoline: arms fly up, the knees tuck at the top.
			var b := absf(sin(time * 4.5))
			rot("upper_arm_r", Vector3(0, 0, -1.2 - b * 1.3))
			rot("upper_arm_l", Vector3(0, 0, 1.2 + b * 1.3))
			rot("thigh_r", Vector3(-0.6 * b, 0, 0))
			rot("thigh_l", Vector3(-0.6 * b, 0, 0))
			rot("shin_r", Vector3(1.0 * b, 0, 0))
			rot("shin_l", Vector3(1.0 * b, 0, 0))
		"balance":
			var w := sin(time * 2.3)
			rot("upper_arm_r", Vector3(0, 0, -1.5 + w * 0.25))
			rot("upper_arm_l", Vector3(0, 0, 1.5 + w * 0.25))
			rot("chest", Vector3(0, 0, w * 0.12))
			rot("head", Vector3(0.25, 0, -w * 0.1))
		"eat":
			_to_mouth(1.8)
		"drink":
			_to_mouth(2.4)
		"tug":
			# Pulling a rope: arms forward and low, leaning back, one foot ahead.
			var pull := sin(time * 7.0) * 0.06
			rot("upper_arm_r", Vector3(-1.1, 0, 0.15))
			rot("upper_arm_l", Vector3(-1.1, 0, -0.15))
			rot("forearm_r", Vector3(-0.2, 0, 0))
			rot("forearm_l", Vector3(-0.2, 0, 0))
			rot("chest", Vector3(-0.3 + pull, 0, 0))
			rot("spine", Vector3(-0.15, 0, 0))
			rot("thigh_l", Vector3(-0.35, 0, 0))
			rot("thigh_r", Vector3(0.25, 0, 0))
		"phone":
			_reach("r", _head_c + Vector3(-0.155, -0.02, 0.035) * head_s * s, Vector3(0.9, -0.8, 0.2))
			rot("head", Vector3(0.05, 0, -0.1))
			if not moving:
				rot("upper_arm_l", Vector3(-0.3 + sin(time * 2.0) * 0.3, 0, 0.2))
				rot("forearm_l", Vector3(-0.9, 0, 0))
		"photo":
			for side: String in ["l", "r"]:
				_reach(side, _head_c + Vector3(0.085 if side == "l" else -0.085, -0.02, 0.2) * head_s * s, Vector3(0.9, -1.0, 0.0))
			rot("head", Vector3(0.05, 0, 0))
		"look_map":
			_reach("r", _on_body(-0.2, 1.27, 0.33))
			_reach("l", _on_body(0.2, 1.27, 0.33))
			rot("head", Vector3(0.32, sin(time * 0.7) * 0.12, 0))
		"hold":
			# One hand before the chest (an umbrella, a balloon), both for what needs two.
			_reach("r", _on_body(-0.13, 1.24 + 0.006 * sin(time * 1.6), 0.27))
			if item_id in ["", "newspaper", "map"]:
				_reach("l", _on_body(0.2, 1.27, 0.33))
				rot("head", Vector3(0.3, sin(time * 0.7) * 0.2, 0))
		"wave":
			rot("upper_arm_r", Vector3(0, 0, -2.5))
			rot("forearm_r", Vector3(0, 0, -0.3 + sin(time * 9.0) * 0.45))
		"cheer":
			var j := absf(sin(time * 6.0))
			rot("upper_arm_r", Vector3(0, 0, -2.6 + j * 0.2))
			rot("upper_arm_l", Vector3(0, 0, 2.6 - j * 0.2))
			offset("hips", Vector3(0, j * 0.12, 0))
		"throw":
			# The arm goes back, comes over fast and swings out.
			var t := fmod(anim_time, 1.1)
			var back := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.18, 0.28, t))
			var through := smoothstep(0.18, 0.28, t) * (1.0 - smoothstep(0.4, 0.75, t))
			rot("upper_arm_r", Vector3(-2.7 * back - 0.9 * through, 0, -0.25 * back))
			rot("forearm_r", Vector3(-0.12 - 1.0 * back - 0.1 * through, 0, 0))
			rot("upper_arm_l", Vector3(-0.7 * back, 0, 0.2))
			rot("chest", Vector3(-0.12 * back + 0.25 * through, 0.35 * back - 0.3 * through, 0))
		"feed":
			var t2 := fmod(anim_time * 0.8, 1.0)
			rot("upper_arm_r", Vector3(-0.6 - sin(t2 * PI) * 0.6, 0, -0.15))
			rot("forearm_r", Vector3(-0.6, 0, 0))
			rot("chest", Vector3(0.15, 0, 0))
		"dance":
			var b := sin(time * 7.0)
			offset("hips", Vector3(b * 0.05, absf(b) * 0.06, 0))
			rot("hips", Vector3(0, 0, b * 0.15))
			rot("chest", Vector3(0, b * 0.3, -b * 0.15))
			rot("upper_arm_r", Vector3(0, 0, -1.8 - b * 0.6))
			rot("upper_arm_l", Vector3(0, 0, 1.8 - b * 0.6))
			rot("forearm_r", Vector3(-0.8, 0, 0))
			rot("forearm_l", Vector3(-0.8, 0, 0))
			rot("head", Vector3(0, 0, b * 0.2))
		"clap":
			var cl := absf(sin(time * 8.0))
			rot("upper_arm_r", Vector3(-1.0, 0, 0.2 + cl * 0.25))
			rot("upper_arm_l", Vector3(-1.0, 0, -0.2 - cl * 0.25))
			rot("forearm_r", Vector3(-0.9, 0, 0))
			rot("forearm_l", Vector3(-0.9, 0, 0))
		"point":
			rot("upper_arm_r", Vector3(-1.5, 0, -0.1))
		"talk":
			var tk := sin(time * 3.0)
			rot("upper_arm_r", Vector3(-0.5 - tk * 0.25, 0, -0.2))
			rot("forearm_r", Vector3(-0.9 + tk * 0.3, 0, 0))
			rot("upper_arm_l", Vector3(-0.3, 0, 0.15))
			rot("forearm_l", Vector3(-0.6 - tk * 0.2, 0, 0))
			rot("head", Vector3(sin(time * 2.1) * 0.08, 0, 0))
		"guitar":
			# The left hand wanders along the neck, the right one strums.
			_reach("l", _on_body(0.3 + 0.035 * signf(sin(time * 1.7)), 1.245, 0.235), Vector3(0.8, -1.0, 0.1))
			_reach("r", _on_body(-0.1, 1.09 + 0.045 * sin(time * 9.0), 0.27), Vector3(1.0, -0.4, -0.3))
			rot("head", Vector3(0.15 + sin(time * 2.0) * 0.08, 0.15, sin(time * 1.3) * 0.1))
		"trumpet":
			_reach("r", _head_c + Vector3(-0.012, -0.055, 0.3) * head_s * s, Vector3(0.9, -1.0, 0.0))
			_reach("l", _head_c + Vector3(0.02, -0.065, 0.36) * head_s * s, Vector3(0.9, -1.0, 0.0))
			rot("chest", Vector3(-0.1 + sin(time * 1.5) * 0.05, 0, 0))
		"sweep":
			var sw := sin(time * 3.0)
			rot("chest", Vector3(0.16, sw * 0.18, 0))
			var stick := _broom()
			_reach("l", stick * Vector3(0, 0.5, 0), Vector3(1.0, -0.6, 0.0))
			_reach("r", stick * Vector3(0, 0.1, 0), Vector3(1.0, -0.6, -0.2))
			rot("head", Vector3(0.25, 0, 0))
		"mime":
			var m := sin(time * 1.6)
			rot("upper_arm_r", Vector3(-1.4, 0, 0.1 + m * 0.2))
			rot("forearm_r", Vector3(-0.4, 0, 0))
			rot("upper_arm_l", Vector3(-1.4, 0, -0.1 + m * 0.2))
			rot("forearm_l", Vector3(-0.4, 0, 0))
			rot("hand_r", Vector3(-1.4, 0, 0))
			rot("hand_l", Vector3(-1.4, 0, 0))
			rot("head", Vector3(0, m * 0.4, 0))
		"stuck":
			var p := sin(time * 4.0)
			rot("upper_arm_r", Vector3(-1.5, 0, 0.3))
			rot("upper_arm_l", Vector3(-1.5, 0, -0.3))
			rot("forearm_r", Vector3(-0.2 + p * 0.1, 0, 0))
			rot("forearm_l", Vector3(-0.2 - p * 0.1, 0, 0))
			rot("hand_r", Vector3(-1.5, 0, 0))
			rot("hand_l", Vector3(-1.5, 0, 0))
			rot("chest", Vector3(0, p * 0.15, 0))
		"stretch":
			rot("thigh_l", Vector3(-0.7, 0, 0))
			rot("shin_l", Vector3(0.3, 0, 0))
			rot("thigh_r", Vector3(0.3, 0, 0))
			rot("chest", Vector3(0.4 + sin(time * 1.5) * 0.1, 0, 0))
			rot("upper_arm_r", Vector3(-1.0, 0, 0))
			rot("upper_arm_l", Vector3(-1.0, 0, 0))
			offset("hips", Vector3(0, -0.12, 0))
		"squat", "dig":
			rot("thigh_l", Vector3(-1.9, 0, 0.25))
			rot("thigh_r", Vector3(-1.9, 0, -0.25))
			rot("shin_l", Vector3(2.3, 0, 0))
			rot("shin_r", Vector3(2.3, 0, 0))
			offset("hips", Vector3(0, -0.45 * s, -0.12 * s))
			rot("chest", Vector3(0.35, 0, 0))
			if anim == "dig":
				rot("upper_arm_r", Vector3(-1.0 + sin(time * 5.0) * 0.4, 0, 0))
				rot("forearm_r", Vector3(-0.6, 0, 0))
		"juggle":
			var jg := sin(time * 6.0)
			rot("upper_arm_r", Vector3(-0.8 - jg * 0.3, 0, 0.1))
			rot("upper_arm_l", Vector3(-0.8 + jg * 0.3, 0, -0.1))
			rot("forearm_r", Vector3(-1.0, 0, 0))
			rot("forearm_l", Vector3(-1.0, 0, 0))
			rot("head", Vector3(-0.35, 0, 0))
		"lie":
			rot("root", Vector3(-PI / 2, 0, 0))
			offset("hips", Vector3(0, -0.75 * s, 0.0))
			rot("upper_arm_r", Vector3(0, 0, -0.3))
			rot("upper_arm_l", Vector3(0, 0, 0.3))
		"kick":
			var kk := fmod(anim_time * 1.5, 1.0)
			rot("thigh_r", Vector3(-1.4 * sin(kk * PI), 0, 0))
		"chop":
			# Both hands on the handle: raise, then strike down.
			var ct := fmod(anim_time * 1.6, 1.0)
			var up := smoothstep(0.0, 0.55, ct) * (1.0 - smoothstep(0.6, 0.72, ct))
			var arm := lerpf(-0.6, -2.9, up)
			rot("upper_arm_r", Vector3(arm, 0, 0.25))
			rot("upper_arm_l", Vector3(arm, 0, -0.25))
			rot("forearm_r", Vector3(-0.3, 0, 0))
			rot("forearm_l", Vector3(-0.3, 0, 0))
			rot("chest", Vector3(0.35 * (1.0 - up), 0, 0))
			offset("hips", Vector3(0, -0.05 * (1.0 - up), 0))
		"fish":
			var fb := sin(time * 1.2) * 0.012
			_reach("r", _on_body(-0.06, 1.16 + fb, 0.3))
			_reach("l", _on_body(0.02, 1.08 + fb, 0.2))
		"carry":
			_reach("r", _on_body(-0.13, 1.14, 0.31))
			_reach("l", _on_body(0.13, 1.14, 0.31))
		"dog_walk":
			rot("upper_arm_r", Vector3(-0.55, 0, -0.1))
			rot("forearm_r", Vector3(-0.3, 0, 0))
		"puppet":
			_puppet(st["puppet"])


## Hands on a wheel, the mood, the look.
func _overlays(st: Dictionary, sad: bool, tired: bool, asleep: bool) -> void:
	var hands: Array = st.get("hands", [])   # a steering wheel, oars (Car.hand_places)
	if hands.size() == 2:
		var ahead := ((hands[0] as Vector3).z + (hands[1] as Vector3).z) * 0.5
		rot("chest", Vector3(clampf((ahead - 0.36) * 0.9, -0.15, 0.4), 0, 0))   # leaning after the oars
		for i in 2:
			_hand_to("l" if i == 0 else "r", hands[i])
		rot("fingers_l", Vector3(0, 0, -1.2))
		rot("fingers_r", Vector3(0, 0, 1.2))
	# Mood overlays.
	if sad and not asleep:
		add_rot("chest", Vector3(0.3, 0, 0))
		add_rot("neck", Vector3(0.25, 0, 0))
		add_rot("head", Vector3(0.2, 0, 0))
	elif tired and not asleep:
		add_rot("chest", Vector3(0.14, 0, 0))
		add_rot("head", Vector3(0.1, 0, 0))
	var look_yaw: float = st.get("look_yaw", 0.0)
	if look_yaw != 0.0:
		add_rot("head", Vector3(0, clampf(look_yaw, -1.0, 1.0), 0))


## The body as a minigame wants it (Actor.puppet).
func _puppet(p: Dictionary) -> void:
	var crouch: float = clampf(p.get("crouch", 0.0), 0.0, 0.5) * s
	var knee := acos(clampf(1.0 - crouch / (0.86 * s), 0.2, 1.0))
	var stride: float = p.get("stride", 0.0)
	rot("thigh_l", Vector3(-knee - stride, 0, 0.05))
	rot("thigh_r", Vector3(-knee + stride * 0.8, 0, -0.05))
	rot("shin_l", Vector3(knee * 2.0 + maxf(stride, 0.0) * 0.4, 0, 0))
	rot("shin_r", Vector3(knee * 2.0 + maxf(stride, 0.0) * 0.5, 0, 0))
	offset("hips", Vector3(0, -crouch - absf(stride) * 0.07 * s, -crouch * 0.25))
	rot("root", Vector3(p.get("lean", 0.0), 0, 0))
	var bend: float = p.get("bend", 0.0)
	var twist: float = p.get("twist", 0.0)
	rot("hips", Vector3(bend * 0.3, twist * 0.25, 0))
	rot("spine", Vector3(bend * 0.35, twist * 0.35, float(p.get("side", 0.0)) * 0.5))
	rot("chest", Vector3(bend * 0.35 + sin(time * 1.6) * 0.012, twist * 0.4, float(p.get("side", 0.0)) * 0.5))
	rot("head", Vector3(float(p.get("head", 0.0)) - bend * 0.55, -twist * 0.7, 0))
	if p.has("ride"):    # in the saddle: the legs round the horse
		for side: String in ["l", "r"]:
			var x := 1.0 if side == "l" else -1.0
			rot("thigh_" + side, Vector3(-1.1, 0, 0.42 * x))
			rot("shin_" + side, Vector3(0.95, 0, -0.1 * x))
		offset("hips", Vector3(0, SEATED + 0.07 - 0.93 * s, -0.04))
	for side: String in ["l", "r"]:
		if p.has(side):
			_hand_to(side, p[side], p.get("elbow_" + side, Vector3(0.7, -1.0, -0.25)))
			rot("fingers_" + side, Vector3(0, 0, -1.2 if side == "l" else 1.2))


## The fist of an arm at a place given in the rig's own space, wherever the body bends.
func _hand_to(side: String, at: Vector3, elbow := Vector3(0.9, -0.9, -0.1)) -> void:
	var chest := skel.get_bone_global_pose(idx["chest"]).affine_inverse()
	_reach(side, chest * at + Vector3(0, 1.3 * s, 0), elbow)


func _walk(delta: float, speed: float, anim: String) -> void:
	var running := speed > 3.0
	var stride := 1.0 if not running else 1.5
	phase += delta * speed * (4.4 if not running else 3.3) / maxf(s, 0.6)
	var sp := sin(phase)
	var amp := clampf(speed / 1.4, 0.3, 1.0) * (0.55 if not running else 0.85) * stride * 0.75
	rot("thigh_l", Vector3(sp * amp, 0, 0))
	rot("thigh_r", Vector3(-sp * amp, 0, 0))
	if idx.has("skirt"):
		rot("skirt", Vector3(absf(sp) * amp * 0.9, 0, 0))
	rot("shin_l", Vector3(maxf(0.0, -cos(phase)) * amp * 1.3 + 0.05, 0, 0))
	rot("shin_r", Vector3(maxf(0.0, cos(phase)) * amp * 1.3 + 0.05, 0, 0))
	var arm := amp * (0.7 if not running else 1.0)
	rot("upper_arm_l", Vector3(-sp * arm, 0, 0.08))
	rot("upper_arm_r", Vector3(sp * arm, 0, -0.08))
	rot("forearm_l", Vector3(-0.25 - (0.9 if running else 0.0), 0, 0))
	rot("forearm_r", Vector3(-0.25 - (0.9 if running else 0.0), 0, 0))
	offset("hips", Vector3(0, absf(sp) * 0.035 * stride - 0.015, 0))
	rot("hips", Vector3(0, sp * 0.08, 0))
	rot("chest", Vector3(0.22 if running else 0.03, -sp * 0.1, 0))
	if anim == "dog_walk":
		rot("upper_arm_r", Vector3(-0.55, 0, -0.1))


func _idle(_delta: float) -> void:
	var b := sin(time * 1.6)
	rot("chest", Vector3(b * 0.015, 0, 0))
	rot("upper_arm_l", Vector3(0.02, 0, 0.09 + b * 0.01))
	rot("upper_arm_r", Vector3(0.02, 0, -0.09 - b * 0.01))
	rot("forearm_l", Vector3(-0.12, 0, 0))
	rot("forearm_r", Vector3(-0.12, 0, 0))
	rot("hips", Vector3(0, 0, sin(time * 0.4) * 0.025))
	rot("head", Vector3(0, sin(time * 0.37) * 0.25, 0))


func _sit(st: Dictionary, anim: String) -> void:
	var seat_h: float = st.get("seat_height", 0.47)
	if anim == "blanket":
		rot("thigh_l", Vector3(-1.45, 0.3, 0.35))
		rot("thigh_r", Vector3(-1.45, -0.3, -0.35))
		rot("shin_l", Vector3(2.3, 0, 0))
		rot("shin_r", Vector3(2.3, 0, 0))
	else:
		rot("thigh_l", Vector3(-1.5, 0, 0.06))
		rot("thigh_r", Vector3(-1.5, 0, -0.06))
		# On a low seat the legs are stretched out until the feet are on the floor.
		var bend := 1.45 - acos(clampf((float(st.get("leg_room", 0.47)) + 0.06) / (0.5 * s), 0.0, 1.0))
		rot("shin_l", Vector3(bend, 0, 0))
		rot("shin_r", Vector3(bend, 0, 0))
	offset("hips", Vector3(0, seat_h + 0.07 - 0.93 * s, -0.04))
	# The hands lie on the thighs.
	for side: String in ["l", "r"]:
		_reach(side, _on_body(0.115 if side == "l" else -0.115, 0.995, 0.27), Vector3(0.9, -0.5, -0.5))
	rot("chest", Vector3(-0.05, 0, 0))
	match anim:
		"sleep":
			rot("neck", Vector3(0.35, 0, 0.1))
			rot("head", Vector3(0.35, 0, 0.25))
			rot("chest", Vector3(0.12 + sin(time * 1.2) * 0.03, 0, 0))
		"swing":
			var sw := sin(time * 2.0)
			rot("shin_l", Vector3(1.45 - sw * 0.9, 0, 0))
			rot("shin_r", Vector3(1.45 - sw * 0.9, 0, 0))
			rot("upper_arm_l", Vector3(-2.6, 0, 0.1))
			rot("upper_arm_r", Vector3(-2.6, 0, -0.1))
			rot("forearm_l", Vector3(0.2, 0, 0))
			rot("forearm_r", Vector3(0.2, 0, 0))
			rot("chest", Vector3(sw * 0.2, 0, 0))
			if swing_legs >= 0.0:
				var out := swing_legs
				for side: String in ["l", "r"]:
					rot("thigh_" + side, Vector3(-1.5 - 0.22 * out, 0, 0.06 if side == "l" else -0.06))
					rot("shin_" + side, Vector3(2.0 * (1.0 - out) + 0.08, 0, 0))
				rot("chest", Vector3(0.3 - 0.75 * out, 0, 0))
				rot("head", Vector3(-0.15 + 0.35 * out, 0, 0))
				rot("upper_arm_l", Vector3(-2.75 + 0.75 * out, 0, 0.1))
				rot("upper_arm_r", Vector3(-2.75 + 0.75 * out, 0, -0.1))
		"chess":
			rot("chest", Vector3(0.35, 0, 0))
			rot("head", Vector3(0.3, 0, 0))
			rot("upper_arm_r", Vector3(-0.9, 0, -0.1))
			rot("forearm_r", Vector3(-1.0 + sin(time * 0.5) * 0.3, 0, 0))
			rot("upper_arm_l", Vector3(-0.5, 0, 0.1))
			rot("forearm_l", Vector3(-1.9, 0, 0))
		"read":
			_reach("r", _on_body(-0.165, 1.27, 0.32))
			_reach("l", _on_body(0.165, 1.27, 0.32))
			rot("head", Vector3(0.32, 0, 0))
		"slide":
			# Legs stretched out on the chute, arms up.
			rot("thigh_l", Vector3(-1.45, 0, 0.08))
			rot("thigh_r", Vector3(-1.45, 0, -0.08))
			rot("shin_l", Vector3(0.1, 0, 0))
			rot("shin_r", Vector3(0.1, 0, 0))
			rot("chest", Vector3(-0.25, 0, 0))
			rot("upper_arm_r", Vector3(0, 0, -2.6))
			rot("upper_arm_l", Vector3(0, 0, 2.6))
			rot("forearm_r", Vector3(0, 0, 0))
			rot("forearm_l", Vector3(0, 0, 0))
		"ride":
			# Holding the handles in front (seesaw, carousel, spring animal).
			rot("upper_arm_r", Vector3(-1.0, 0, 0.12))
			rot("upper_arm_l", Vector3(-1.0, 0, -0.12))
			rot("forearm_r", Vector3(-0.5, 0, 0))
			rot("forearm_l", Vector3(-0.5, 0, 0))
			rot("chest", Vector3(0.12 + sin(time * 3.0) * 0.05, 0, 0))


## Hand to mouth and down again; the higher something stands up from the fist, the lower the fist.
func _to_mouth(period: float) -> void:
	var t := fmod(time / period, 1.0)
	_lift = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.6, 0.85, t))
	var over: float = {"icecream": 0.1, "candyfloss": 0.14, "almond_cone": 0.08, "crepe": 0.09, "fries": 0.07, "bottle": 0.03}.get(item_id, 0.0)
	var mouth := _head_c + Vector3(-0.03, -0.062, 0.175) * head_s * s - Vector3(0, over, 0)
	_reach("r", _on_body(-0.13, 1.2, 0.27).lerp(mouth, _lift), Vector3(0.7, -1.0, 0.0))
	rot("head", Vector3(-0.12 * _lift if item_id == "bottle" else 0.06 * _lift, 0, 0))


# --- Hands -------------------------------------------------------------------------------------------

var _lift := 0.0              # how near the mouth the hand is, 0..1
var _head_c := Vector3.ZERO   # middle of the head on the standing body


## A place on the standing body, given for somebody of 1.75 m.
func _on_body(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * wide, y * s, z * lerpf(wide, 1.0, 0.3))


func _fist(side: String) -> Vector3:
	return Vector3((float(arm_x[2]) - 0.02 * wide) * (1.0 if side == "l" else -1.0), 0.93 * s - 0.066 * wide, 0.022)


## Bends an arm so that its fist is at `at` (a place on the standing body: the arms go along with
## the chest); the elbow points to `elbow` (x: outwards).
func _reach(side: String, at: Vector3, elbow := Vector3(0.7, -1.0, -0.25)) -> void:
	var x := 1.0 if side == "l" else -1.0
	var shoulder := Vector3(float(arm_x[0]) * x, 1.45 * s, 0)
	var joint := Vector3(float(arm_x[1]) * x, 1.18 * s, 0)
	var upper := joint - shoulder
	var fore := _fist(side) - joint
	var a := upper.length()
	var c := fore.length()
	var way := at - shoulder
	var d := clampf(way.length(), absf(a - c) + 0.02, a + c - 0.004)
	var ahead := way.normalized()
	var angle := acos(clampf((a * a + d * d - c * c) / (2.0 * a * d), -1.0, 1.0))
	var out := Vector3(elbow.x * x, elbow.y, elbow.z)
	out = (out - ahead * out.dot(ahead)).normalized()
	var bend := ahead * cos(angle) + out * sin(angle)
	var q := Quaternion(upper.normalized(), bend)
	var to := (ahead * d - bend * a).normalized()
	var r := q.inverse() * (Quaternion(q * fore.normalized(), to) * q)
	rot("upper_arm_" + side, q.get_euler())
	rot("forearm_" + side, r.get_euler())


func _fingers(anim: String) -> void:
	if anim == "puppet":
		return
	var left := 0.3                    # hanging loosely
	var right := 0.3 if item_id == "" else 1.25
	if anim in GRIPPING:
		left = 1.1
		right = 1.1
	elif anim in OPEN_HANDS:
		left = 0.05
		right = 0.05
	rot("fingers_l", Vector3(0, 0, -left))
	rot("fingers_r", Vector3(0, 0, right))


const GRIPPING := ["carry", "read", "look_map", "sweep", "fish", "tug", "climb", "chop", "guitar", "trumpet", "photo", "ride", "swing"]
const OPEN_HANDS := ["wave", "clap", "cheer", "mime", "stuck", "balance"]


## The broom's place while sweeping: standing on the ground before the feet, swinging.
func _broom() -> Transform3D:
	var sw := sin(time * 3.0)
	var foot := Vector3(0.05 + sw * 0.24, 0.02, 0.62) * Vector3(wide, 1, 1)
	var hand := _on_body(-0.06 + sw * 0.03, 1.2, 0.24)
	var up := (hand - foot).normalized()
	var right := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), foot + up * 1.1)


func set_item(id: String, _local := Transform3D.IDENTITY) -> void:
	super(id)
	_place_item()


func animate(delta: float, st: Dictionary) -> void:
	super(delta, st)
	if item_id != "" and lod < 2:
		_place_item(st.get("anim", "idle"))


## Where the thing in the hand is (as a child of the hand's bone).
func _place_item(anim := "") -> void:
	if item_id == "" or _held == null:
		return
	var hand := skel.get_bone_global_pose(idx[hand_bone])
	var fist := hand * (_fist("r") - _hand_rest())
	var how: Array = GRIP.get(item_id, ["hand"])
	var chest := skel.get_bone_global_pose(idx["chest"]) * Transform3D(Basis(), -Vector3(0, 1.3 * s, 0))
	var at := hand * Transform3D(Basis(), Vector3.ZERO if item_id in AT_WRIST else _fist("r") - _hand_rest())
	match how[0]:
		"up":
			at = Transform3D(Basis(), fist + (how[1] as Vector3))
		"body":
			at = chest * Transform3D(Basis.from_euler(how[2]), _on_body(how[1].x, how[1].y, how[1].z))
	match item_id:
		"bottle":   # upright in the hand, tipped at the mouth
			at = Transform3D(Basis(Vector3.RIGHT, -1.75 * _lift if anim == "drink" else 0.0), fist)
		"trumpet":
			if anim == "trumpet":
				at = chest * Transform3D(Basis(Vector3.RIGHT, -0.08), _head_c + Vector3(0, -0.058, 0.335) * head_s * s)
		"camera":
			if anim == "photo":
				at = chest * Transform3D(Basis(), _head_c + Vector3(0, 0.0, 0.2) * head_s * s)
		"broom":
			if anim == "sweep":
				at = chest * _broom()
		"rod":
			if anim == "fish":
				at = Transform3D(Basis(Vector3.RIGHT, -2.2), fist)
	_held.transform = hand.affine_inverse() * at


func _hand_rest() -> Vector3:
	return Vector3(-float(arm_x[2]), 0.93 * s, 0.02)
