class_name HumanBody
extends RefCounted
## The look of a person (HumanRig): body, clothes, face, hair and beard, built into one smooth
## mesh (BodyKit). Lengths are those of a grown-up of 1.75 m; `s` scales heights, `w` widths,
## `hs` the head. Angles round the body: 0 is the person's left, PI / 2 the front.
##
## Clothes lie a few millimetres over what they cover and end in a hem turned inwards; what sits on
## the trunk (pockets, lapels, aprons) is a cushion on its surface (_panel).

## The trunk from the crotch to the neck: height, half width, half depth, forward.
const TRUNK := [
	[0.84, 0.05, 0.05, 0.0], [0.86, 0.112, 0.09, -0.002], [0.89, 0.148, 0.108, -0.003], [0.93, 0.162, 0.115, -0.003],
	[0.98, 0.162, 0.113, -0.001], [1.04, 0.153, 0.107, 0.001], [1.10, 0.15, 0.106, 0.002], [1.17, 0.157, 0.11, 0.004],
	[1.24, 0.168, 0.116, 0.006], [1.31, 0.178, 0.12, 0.006], [1.37, 0.182, 0.119, 0.004], [1.42, 0.181, 0.111, 0.0],
	[1.46, 0.167, 0.097, -0.005], [1.488, 0.134, 0.08, -0.008], [1.514, 0.082, 0.065, -0.007], [1.54, 0.054, 0.053, -0.003],
]
## The arm from the shoulder down: height, inwards, half width, half depth, bones.
const ARM := [
	[1.496, 0.04, 0.004, 0.006, "chest", "upper_arm", 0.3], [1.49, 0.034, 0.027, 0.036, "chest", "upper_arm", 0.4],
	[1.472, 0.019, 0.047, 0.054, "chest", "upper_arm", 0.65], [1.442, 0.005, 0.057, 0.062, "chest", "upper_arm", 0.88],
	[1.4, 0.0, 0.058, 0.062, "upper_arm", "", 0.0], [1.35, 0.0, 0.054, 0.058, "upper_arm", "", 0.0],
	[1.28, 0.0, 0.048, 0.051, "upper_arm", "", 0.0], [1.225, 0.0, 0.044, 0.046, "upper_arm", "forearm", 0.15],
	[1.18, 0.0, 0.042, 0.044, "upper_arm", "forearm", 0.5], [1.135, 0.0, 0.043, 0.045, "upper_arm", "forearm", 0.85],
	[1.08, 0.0, 0.041, 0.043, "forearm", "", 0.0], [1.01, 0.0, 0.034, 0.036, "forearm", "", 0.0],
	[0.955, 0.0, 0.027, 0.031, "forearm", "hand", 0.4],
]
## The leg from the hip down: height, half width, half depth, forward, bones.
const LEG := [
	[0.965, 0.02, 0.02, 0.0, "hips", "thigh", 0.4], [0.95, 0.066, 0.08, -0.002, "hips", "thigh", 0.5], [0.89, 0.083, 0.098, -0.003, "hips", "thigh", 0.8],
	[0.82, 0.083, 0.094, 0.0, "thigh", "", 0.0], [0.72, 0.076, 0.085, 0.002, "thigh", "", 0.0], [0.62, 0.066, 0.073, 0.003, "thigh", "", 0.0],
	[0.555, 0.058, 0.063, 0.004, "thigh", "shin", 0.12], [0.505, 0.055, 0.06, 0.006, "thigh", "shin", 0.5], [0.455, 0.052, 0.056, 0.002, "thigh", "shin", 0.88],
	[0.37, 0.053, 0.06, -0.008, "shin", "", 0.0], [0.27, 0.046, 0.052, -0.009, "shin", "", 0.0], [0.17, 0.036, 0.041, -0.005, "shin", "", 0.0],
	[0.085, 0.032, 0.037, 0.0, "shin", "", 0.0],
]
## The head round its middle, chin to crown: height, half width, half depth, forward.
const HEAD := [
	[-0.137, 0.004, 0.004, 0.036], [-0.132, 0.03, 0.026, 0.036], [-0.117, 0.054, 0.05, 0.03], [-0.092, 0.079, 0.079, 0.018],
	[-0.058, 0.098, 0.101, 0.009], [-0.02, 0.109, 0.114, 0.003], [0.02, 0.115, 0.121, -0.001], [0.06, 0.114, 0.122, -0.004],
	[0.095, 0.1, 0.109, -0.006], [0.118, 0.075, 0.084, -0.007], [0.13, 0.042, 0.047, -0.007], [0.1335, 0.004, 0.005, -0.007],
]
const TRUNK_POWER := 2.25   # a little squarer than an ellipse (BodyKit.tube)
const FRONT := PI / 2.0
const LONG_SLEEVES := ["shirt", "suit", "hoodie", "striped", "jacket", "armor", "robe"]
const STEEL := Color("aab0b6")
const GOLD := Color("d9ab3c")

## The tables' numbers as (height, second, third, fourth column): see _between.
static var _trunk_rows := _rows(TRUNK, 1, 2, 3)
static var _arm_rows := _rows(ARM, 2, 3, 1)
static var _leg_rows := _rows(LEG, 1, 2, 3)
static var _head_rows := _rows(HEAD, 1, 2, 3)

var b: BodyKit
var rig: HumanRig
var look: Dictionary
var s: float
var w: float
var g: float           # girth
var hs: float
var c := Vector3.ZERO  # middle of the head
var top: String
var bottom: String
var extras: Array
var skin: Color        # painted (BodyKit.paint)
var top_col: Color
var top2: Color
var bottom_col: Color


func _init(r: HumanRig, kit: BodyKit) -> void:
	rig = r
	b = kit
	look = r.look
	s = r.s
	w = r.wide
	hs = r.head_s * r.s
	g = look.get("girth", 1.0)
	top = look.get("top", "tshirt")
	bottom = look.get("bottom", "pants")
	extras = look.get("extras", [])
	skin = BodyKit.paint(r._c("skin", HumanRig.SKIN_TONES[1]), BodyKit.SKIN)
	top_col = r._c("top_color", Color("4a7ab8"))
	top2 = r._c("top_color2", top_col.darkened(0.25))
	bottom_col = r._c("bottom_color", Color("3a4a5e"))


func build(head_middle: Vector3) -> void:
	c = head_middle
	_trunk()
	for side: String in ["l", "r"]:
		_arm(side)
		_leg(side)
	_dress_up()
	_wear_extras()
	_head()
	_hair(rig._c("hair_color", HumanRig.HAIR_COLORS[1]))
	_beard(rig._c("hair_color", HumanRig.HAIR_COLORS[1]))
	_glasses()
	_hat()


static func cloth(col: Color) -> Color:
	return BodyKit.paint(col, BodyKit.CLOTH)


static func gloss(col: Color) -> Color:
	return BodyKit.paint(col, BodyKit.GLOSS)


# --- Shapes --------------------------------------------------------------------------------

static func _rows(table: Array, a: int, z: int, more: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	for r: Array in table:
		out.append(Vector4(r[0], r[a], r[z], r[more]))
	return out


## A row of such a table at height y (its x), rising or falling.
static func _between(rows: PackedVector4Array, y: float) -> Vector4:
	var up := rows[-1].x > rows[0].x
	for i in range(1, rows.size()):
		var r := rows[i]
		if y <= r.x if up else y >= r.x:
			var before := rows[i - 1]
			return before.lerp(r, clampf((y - before.x) / (r.x - before.x), 0.0, 1.0))
	return rows[-1]


var _trunk_memo := {}  # height -> _trunk_at: a pocket asks for the same height again and again


## The trunk at height y: [middle, half width, half depth].
func _trunk_at(y: float) -> Array:
	if not _trunk_memo.has(y):
		var r := _between(_trunk_rows, y)
		var fat := lerpf(1.0, g, smoothstep(1.53, 1.4, y))
		var belly := maxf(g - 1.08, 0.0) * 0.3 * exp(-pow((y - 1.08) / 0.13, 2.0))
		_trunk_memo[y] = [Vector3(0, y * s, (r.w + belly * 0.6) * w), r.y * fat * w, (r.z * fat + belly * 0.7) * w]
	return _trunk_memo[y]


## A point on the trunk's surface at angle a: [point, outward].
func _on_trunk(a: float, y: float) -> Array:
	var r := _trunk_at(y)
	var up := _trunk_at(y + 0.02)
	var slope := (float(r[2]) - float(up[2]) + (r[0] as Vector3).z - (up[0] as Vector3).z) / (0.02 * s)
	var x := signf(cos(a)) * pow(absf(cos(a)), 2.0 / TRUNK_POWER)
	var z := signf(sin(a)) * pow(absf(sin(a)), 2.0 / TRUNK_POWER)
	return [(r[0] as Vector3) + Vector3(x * float(r[1]), 0, z * float(r[2])),
		Vector3(cos(a) * float(r[2]), clampf(slope, -1.0, 2.0) * float(r[2]) * maxf(sin(a), 0.0), sin(a) * float(r[1])).normalized()]


## … on what is worn there: a hem stands off further.
func _on_cloth(a: float, y: float) -> Array:
	var q := _on_trunk(a, y)
	q[0] = (q[0] as Vector3) + (q[1] as Vector3) * lerpf(0.013, 0.005, smoothstep(0.95, 1.0, y)) * w
	return q


func _trunk_hold(y: float) -> Array:
	if y < 1.0:
		return b.on("hips")
	if y < 1.12:
		return b.on("hips", "spine", smoothstep(1.0, 1.12, y))
	if y < 1.2:
		return b.on("spine")
	if y < 1.36:
		return b.on("spine", "chest", smoothstep(1.2, 1.36, y))
	return b.on("chest", "neck", 0.5 * smoothstep(1.49, 1.56, y))


## Cloth hanging from the hips goes along with the legs in front and with a bone of its own behind
## (HumanRig: what hung down there would hang through the bench).
func _skirt_hold(p: Vector3) -> Array:
	var down := smoothstep(0.98, 0.72, p.y / s) * 0.8
	var behind := smoothstep(0.02, -0.05, p.z) if b.has_bone("skirt") else 0.0
	if behind > 0.99:
		return b.on("hips", "skirt", minf(down * 1.25, 1.0))
	var left := smoothstep(-0.07, 0.07, p.x)
	var low := smoothstep(0.52, 0.3, p.y / s)
	var out := [["hips", 1.0 - down], ["skirt", down * behind]] if behind > 0.01 else [["hips", 1.0 - down]]
	for side: Array in [["l", left], ["r", 1.0 - left]]:
		var share: float = down * (1.0 - behind) * float(side[1])
		if share > 0.01:
			out.append(["thigh_" + str(side[0]), share * (1.0 - low)])
			if low > 0.01:
				out.append(["shin_" + str(side[0]), share * low])
	return b.hold(out)


## A tube round the trunk over the given heights, `over` metres above the skin.
func _round(ys: Array, over: Array, cols: Variant, sides := 16) -> void:
	var rings := []
	for i in ys.size():
		var r := _trunk_at(ys[i])
		var o: float = over[mini(i, over.size() - 1)] * w
		rings.append([r[0], float(r[1]) + o, float(r[2]) + o, _trunk_hold(ys[i])])
	b.tube(rings, sides, cols, TRUNK_POWER)


## A cushion on the trunk between two angles and two heights; `narrow` squeezes its lower end.
func _panel(a0: float, a1: float, y0: float, y1: float, lift: float, col: Color, nu := 5, nv := 5, narrow := 1.0) -> void:
	var mid := (a0 + a1) * 0.5
	b.patch(func(u: float, v: float) -> Array:
		var y := lerpf(y0, y1, v)
		return _on_cloth(mid + (lerpf(a0, a1, u) - mid) * lerpf(narrow, 1.0, v), y), nu, nv, lift * w, col,
		func(p: Vector3) -> Array: return _trunk_hold(p.y / s))


## A cord on the trunk through [angle, height] points.
func _seam(points: Array, radius: float, lift: float, col: Color, flat := 1.0) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var mid := 0.0
	for p: Array in points:
		var q := _on_cloth(p[0], p[1])
		pts.append((q[0] as Vector3) + (q[1] as Vector3) * lift * w)
		radii.append(radius * w)
		mid += float(p[1]) / points.size()
	b.cord(pts, radii, col, _trunk_hold(mid), 5, flat)


func _arm_x(y: float) -> float:
	if y >= 1.45:
		return rig.arm_x[0]
	if y >= 1.18:
		return lerpf(rig.arm_x[1], rig.arm_x[0], (y - 1.18) / 0.27)
	return lerpf(rig.arm_x[2], rig.arm_x[1], clampf((y - 0.95) / 0.23, 0.0, 1.0))


## A tube round an arm from height y0 down to y1. `over`: how far above the skin at the top and at
## the bottom; `hem` turns the edge in.
func _limb(side: String, y0: float, y1: float, over: Vector2, cols: Variant, hem := false) -> void:
	var x := 1.0 if side == "l" else -1.0
	var fat := w * lerpf(1.0, g, 0.45)
	var ys := [y0] if y0 < 1.49 else []
	for r: Array in ARM:
		if float(r[0]) <= y0 + 0.001 and float(r[0]) > y1 + 0.012 and (ys.is_empty() or float(r[0]) < y0 - 0.012):
			ys.append(r[0])
	ys.append(y1)
	var rings := []
	for i in ys.size():
		var y: float = ys[i]
		var r := _between(_arm_rows, y)
		var o := lerpf(over.x, over.y, float(i) / maxi(ys.size() - 1, 1)) * w * (0.0 if y > 1.493 else 1.0)
		rings.append([Vector3((_arm_x(y) - r.w * w) * x, y * s, 0.0 if y > 1.0 else 0.012 * (1.0 - (y - 0.95) / 0.05)),
			r.y * fat + o, r.z * fat + o, _limb_hold(ARM, y, side, 4)])
	if hem:
		var last: Array = rings[-1]
		rings.append([(last[0] as Vector3) + Vector3(0, 0.004, 0), float(last[1]) - 0.012 * w, float(last[2]) - 0.012 * w, last[3]])
	b.tube(rings, 10, cols)


## The bones of the table's row nearest to y (columns `at`, at + 1, at + 2).
func _limb_hold(table: Array, y: float, side: String, at: int) -> Array:
	var best: Array = table[0]
	for r: Array in table:
		if absf(float(r[0]) - y) < absf(float(best[0]) - y):
			best = r
	var second: String = best[at + 1]
	return b.on(_bone(best[at], side), _bone(second, side) if second != "" else "", best[at + 2])


static func _bone(name: String, side: String) -> String:
	return name if name in ["chest", "hips"] else name + "_" + side


func _leg_x(y: float) -> float:
	return lerpf(rig.leg_x[1], rig.leg_x[0], clampf((y - 0.5) / 0.4, 0.0, 1.0))


func _shank(side: String, y0: float, y1: float, over: Vector2, col: Variant, hem := false) -> void:
	var x := 1.0 if side == "l" else -1.0
	var ys := [y0] if y0 < 0.96 else []
	for r: Array in LEG:
		if float(r[0]) <= y0 + 0.001 and float(r[0]) > y1 + 0.012 and (ys.is_empty() or float(r[0]) < y0 - 0.012):
			ys.append(r[0])
	ys.append(y1)
	var rings := []
	for i in ys.size():
		var y: float = ys[i]
		var r := _between(_leg_rows, y)
		var fat := w * lerpf(1.0, g, 0.75 * smoothstep(0.4, 0.85, y) + 0.2)
		var o := lerpf(over.x, over.y, float(i) / maxi(ys.size() - 1, 1)) * w
		rings.append([Vector3(_leg_x(y) * x, y * s, r.w * w), r.y * fat + o, r.z * fat + o, _limb_hold(LEG, y, side, 4)])
	if hem:
		var last: Array = rings[-1]
		rings.append([(last[0] as Vector3) + Vector3(0, 0.004, 0), float(last[1]) - 0.014 * w, float(last[2]) - 0.014 * w, last[3]])
	b.tube(rings, 11, col)


# --- Body and clothes ------------------------------------------------------------------------

func _trunk() -> void:
	var long_dress := top in ["dress", "robe"]
	var t := cloth(top_col)
	if long_dress:
		var neck := 1.488 if top == "dress" else 1.512
		_round([1.02, 1.06, 1.12, 1.18, 1.25, 1.32, 1.38, 1.43, 1.465, neck, 1.525, 1.545], [0.004],
			[t, t, t, t, t, t, t, t, t, skin, skin])
		_skirt(1.05, 0.09 if top == "robe" else 0.5, t, 0.004)
		return
	if bottom == "skirt":
		_skirt(1.02, 0.55, cloth(bottom_col), 0.004)
	else:
		_round([0.84, 0.86, 0.89, 0.93, 0.975, 0.99], [0.003, 0.003, 0.003, 0.003, 0.003, -0.012], cloth(bottom_col))
	# The upper part, over the waistband (shirts are tucked in, with a belt).
	var tucked := top == "shirt"
	var hem: float = {"suit": 0.86, "jacket": 0.925, "hoodie": 0.92, "tank": 0.94}.get(top, 0.91)
	var neck := 1.505 if top != "tank" else 1.472
	var ys := [0.985, 1.0] if tucked else [hem + 0.012, hem, hem + 0.03]
	var over := [0.004] if tucked else [0.002, 0.013, 0.012]
	for y: float in [1.0, 1.05, 1.1, 1.16, 1.22, 1.28, 1.34, 1.39, 1.43, 1.465]:
		if y > float(ys[-1]) + 0.02 and y < neck - 0.005:
			ys.append(y)
			over.append(0.005)
	ys.append(neck)
	over.append(0.004)
	for y: float in [neck + 0.012, 1.525, 1.545]:
		if y > neck + 0.008:
			ys.append(y)
			over.append(0.0)
	var cols := []
	for i in ys.size() - 1:
		var y := (float(ys[i]) + float(ys[i + 1])) * 0.5
		var col := t
		if y > neck:
			col = skin
		elif top == "striped":
			col = t if i % 2 == 0 else cloth(_stripe())
		elif top in ["hoodie", "jacket"] and i == 1:
			col = cloth(top_col.darkened(0.14))   # the waistband's rib
		elif top == "armor":
			col = gloss(STEEL) if y > 1.06 else cloth(top2)
		cols.append(col)
	_round(ys, over, cols)
	if tucked:
		_round([0.968, 0.966, 0.996, 0.994], [0.002, 0.009, 0.009, 0.002], cloth(Color("4a3222")))
		_panel(FRONT - 0.13, FRONT + 0.13, 0.965, 0.997, 0.014, gloss(GOLD), 2, 2)


## The second colour of a striped shirt: what stands out.
func _stripe() -> Color:
	if look.has("top_color2"):
		return top2
	return Color("22242c") if top_col.get_luminance() > 0.4 else Color("f0eee8")


## Skirt or robe from the waist down to `end`, in soft folds.
func _skirt(start: float, end: float, col: Color, over: float) -> void:
	var rings := []
	var n := 8
	var full := 0.085 if end > 0.3 else 0.12
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(start, end, t)
		var r := _trunk_at(maxf(y, 0.93))
		var o := (over + full * pow(t, 0.8)) * w
		rings.append([(r[0] as Vector3) * Vector3(1, 0, 1) + Vector3(0, y * s, 0), float(r[1]) + o, float(r[2]) + o * 1.15, _skirt_hold, 0.055 * smoothstep(0.15, 1.0, t)])
	var last: Array = rings[-1]
	rings.append([(last[0] as Vector3) + Vector3(0, 0.006, 0), float(last[1]) - 0.02, float(last[2]) - 0.02, _skirt_hold, 0.055])
	rings.append([(last[0] as Vector3) + Vector3(0, 0.2 * (start - end) * s, 0), float(last[1]) * 0.8, float(last[2]) * 0.8, _skirt_hold, 0.05])
	b.tube(rings, 28, col)


func _arm(side: String) -> void:
	var x := 1.0 if side == "l" else -1.0
	var t := cloth(top_col)
	if top in LONG_SLEEVES:
		var cols: Variant = t
		if top == "striped":
			cols = range(13).map(func(i: int) -> Color: return t if i % 2 == 0 else cloth(_stripe()))
		elif top == "armor":
			cols = cloth(Color("5c6068"))
		if top == "robe":
			_limb(side, 1.507, 0.965, Vector2(0.008, 0.045), cols, true)
		else:
			_limb(side, 1.507, 0.962, Vector2(0.008, 0.007), cols, true)
			var cuff: Color = {"hoodie": top_col.darkened(0.14), "jacket": top_col.darkened(0.14), "shirt": top_col.lightened(0.12), "suit": Color("f2f0ea")}.get(top, top_col)
			_limb(side, 1.0 if top != "suit" else 0.968, 0.95, Vector2(0.009 if top != "suit" else 0.003, 0.008 if top != "suit" else 0.003), cloth(cuff), true)
		_limb(side, 1.0, 0.95, Vector2.ZERO, skin)
	else:
		var end: float = {"tank": 0.0, "dress": 1.4}.get(top, 1.315)
		if end > 0.0:
			_limb(side, 1.507, end, Vector2(0.007, 0.013), t, true)
			_limb(side, end + 0.04, 0.95, Vector2.ZERO, skin)
		else:
			_limb(side, 1.507, 0.95, Vector2.ZERO, skin)
	if top == "armor":
		b.ball(Vector3((rig.arm_x[0] + 0.006) * x, 1.462 * s, 0), Vector3(0.088, 0.07, 0.092) * w * lerpf(1.0, g, 0.5), gloss(STEEL), b.on("chest", "upper_arm_" + side, 0.5), 7, 12)
	_hand(side, x)


func _hand(side: String, x: float) -> void:
	var col := cloth(Color("f1efe9")) if "gloves" in extras else skin
	var h := w * 1.12
	var hand := b.on("hand_" + side)
	var hx: float = rig.arm_x[2]
	var y := 0.93 * s
	var at := func(dx: float, dy: float, dz: float) -> Vector3: return Vector3((hx + dx * h) * x, y + dy * h, 0.012 + dz * h)
	b.tube([[at.call(0.0, 0.022, 0.0), 0.024 * h, 0.028 * h, b.on("forearm_" + side, "hand_" + side, 0.5)], [at.call(0.001, 0.002, 0.003), 0.023 * h, 0.03 * h, hand],
		[at.call(0.003, -0.02, 0.006), 0.0195 * h, 0.036 * h, hand], [at.call(0.004, -0.042, 0.007), 0.0185 * h, 0.0395 * h, hand],
		[at.call(0.004, -0.06, 0.006), 0.0165 * h, 0.038 * h, hand], [at.call(0.003, -0.068, 0.006), 0.008 * h, 0.03 * h, hand]], 9, col, 2.4)
	var fingers := b.on("fingers_" + side)
	for i in 4:
		var z := -0.0275 + i * 0.0205
		var l: float = [0.05, 0.062, 0.066, 0.058][i]
		b.cord([at.call(0.004, -0.054, z + 0.006), at.call(0.0, -0.062 - l * 0.45, z + 0.006), at.call(-0.013, -0.062 - l, z + 0.007)] as Array[Vector3],
			[0.0105 * h, 0.0102 * h, 0.0075 * h] as Array[float], col, fingers, 5)
	b.cord([at.call(0.0, -0.014, 0.033), at.call(-0.006, -0.036, 0.05), at.call(-0.012, -0.063, 0.054)] as Array[Vector3],
		[0.0135 * h, 0.0125 * h, 0.0085 * h] as Array[float], col, hand, 6)


func _leg(side: String) -> void:
	var x := 1.0 if side == "l" else -1.0
	var trousers := cloth(bottom_col)
	var kind := "bare" if top in ["dress", "robe"] or bottom == "skirt" else bottom
	match kind:
		"shorts":
			_shank(side, 0.965, 0.6, Vector2(0.004, 0.016), trousers, true)
			_shank(side, 0.66, 0.06, Vector2.ZERO, skin)
			_shank(side, 0.17, 0.06, Vector2(0.004, 0.005), cloth(rig._c("socks", Color("f0eee8"))), false)
		"bare":
			_shank(side, 0.965, 0.06, Vector2.ZERO, BodyKit.paint(rig._c("socks", rig._c("skin", HumanRig.SKIN_TONES[1])), BodyKit.CLOTH if look.has("socks") else BodyKit.SKIN))
		_:
			_shank(side, 0.965, 0.075, Vector2(0.004, 0.017), trousers, true)
	_shoe(side, x)


func _shoe(side: String, x: float) -> void:
	var col := rig._c("shoes", Color("3a2a20"))
	var hold := b.on("shin_" + side)
	var cx := _leg_x(0.1) * x
	var f := lerpf(w, 1.0, 0.3)
	# White soles under coloured shoes, dark ones under leather.
	var sole := Color("e6e2d8") if col.s > 0.45 or col.v > 0.6 else col.darkened(0.45)
	var ring := func(y: float, rx: float, rz: float, z: float) -> Array: return [Vector3(cx + 0.004 * x, y * f, z * f), rx * f, rz * f, hold]
	b.tube([ring.call(0.001, 0.044, 0.122, 0.042), ring.call(0.006, 0.049, 0.129, 0.043), ring.call(0.026, 0.049, 0.128, 0.043), ring.call(0.029, 0.044, 0.12, 0.042)],
		14, cloth(sole), 2.5)
	b.tube([ring.call(0.024, 0.0455, 0.124, 0.042), ring.call(0.045, 0.046, 0.118, 0.038), ring.call(0.064, 0.044, 0.1, 0.027), ring.call(0.082, 0.042, 0.075, 0.012),
		ring.call(0.1, 0.041, 0.056, 0.0), ring.call(0.116, 0.042, 0.05, -0.004), ring.call(0.112, 0.034, 0.04, -0.004)], 14, BodyKit.paint(col, BodyKit.GLOSS if col.s < 0.5 and col.v < 0.45 else BodyKit.CLOTH), 2.2)
	if col.s > 0.45 or col.v > 0.6:   # laces on sports shoes
		for i in 3:
			var y := 0.072 + i * 0.012
			var z := 0.092 - i * 0.02
			b.cord([Vector3(cx - 0.02 * f, y * f, (z - 0.004) * f), Vector3(cx + 0.004 * x, (y + 0.005) * f, z * f), Vector3(cx + 0.026 * f * x, y * f, (z - 0.004) * f)] as Array[Vector3],
				[0.004 * f, 0.004 * f, 0.004 * f] as Array[float], cloth(Color("f4f2ec") if col.v < 0.8 else Color("8a8a90")), hold, 4)


## What belongs to a kind of top.
func _dress_up() -> void:
	var t := cloth(top_col)
	var dark := cloth(top_col.darkened(0.16))
	match top:
		"tshirt", "striped", "apron":
			_round([1.497, 1.502, 1.518, 1.516], [0.003, 0.009, 0.007, 0.001], dark, 14)   # the neckband
		"shirt":
			_collar(cloth(top_col.lightened(0.14)))
			_panel(FRONT - 0.075, FRONT + 0.075, 1.0, 1.48, 0.008, cloth(top_col.lightened(0.05)), 2, 8)
			for i in 5:
				_button(1.05 + i * 0.09, 0.011, Color("f4f2ec"))
		"suit":
			_suit()
		"hoodie":
			_hood()
		"jacket":
			_round([1.49, 1.5, 1.545, 1.54], [0.006, 0.016, 0.02, 0.008], dark, 14)
			_panel(FRONT - 0.035, FRONT + 0.035, 0.93, 1.53, 0.012, gloss(Color("c8ccd0")), 2, 9)
			for x: float in [-1.0, 1.0]:
				_seam([[FRONT + x * 0.62, 1.1], [FRONT + x * 0.42, 1.0]], 0.006, 0.006, cloth(top_col.darkened(0.4)))
		"armor":
			_round([1.48, 1.49, 1.535, 1.53], [0.01, 0.02, 0.022, 0.012], gloss(STEEL.darkened(0.1)), 14)
			for a: float in [FRONT, -FRONT]:
				_panel(a - 0.62, a + 0.62, 0.99, 1.36, 0.014, cloth(top2), 5, 6, 0.95)
			_flap(top2)
			var e := _on_trunk(FRONT, 1.25)
			b.ball((e[0] as Vector3) + Vector3(0, 0, 0.014), Vector3(0.045, 0.05, 0.008) * w, gloss(GOLD), _trunk_hold(1.25), 5, 4)
			_belt(1.03, Color("5a3a22"))
		"tank":
			for x: float in [-1.0, 1.0]:   # straps over the shoulders
				var pts: Array[Vector3] = []
				for q: Array in [[FRONT + x * 0.62, 1.455, 0.004], [FRONT + x * 0.66, 1.485, 0.006], [0.0, 0.0, 0.0], [-FRONT - x * 0.66, 1.485, 0.006], [-FRONT - x * 0.62, 1.455, 0.004]]:
					var p := _on_trunk(q[0], q[1])
					pts.append((p[0] as Vector3) + (p[1] as Vector3) * float(q[2]) * w if float(q[1]) > 0.0
						else Vector3(((_on_trunk(FRONT + x * 0.66, 1.485)[0] as Vector3).x), 1.509 * s, -0.008 * w))
				b.cord(pts, [0.022 * w, 0.023 * w, 0.023 * w, 0.023 * w, 0.022 * w] as Array[float], t, b.on("chest"), 7, 0.4)
		"robe":
			_belt(1.06, top2)
			_round([1.49, 1.5, 1.53, 1.527], [0.005, 0.014, 0.014, 0.003], cloth(top2), 14)
		"dress":
			_belt(1.06, top2)
	if top == "apron":
		_apron()


func _button(y: float, lift: float, col: Color) -> void:
	var p := _on_trunk(FRONT, y)
	b.ball((p[0] as Vector3) + (p[1] as Vector3) * lift * w, Vector3(0.0065, 0.0065, 0.003) * w, gloss(col), _trunk_hold(y), 4, 7)


func _collar(col: Color) -> void:
	_round([1.503, 1.505, 1.545, 1.54], [0.004, 0.012, 0.014, 0.004], col, 14)
	for x: float in [-1.0, 1.0]:
		_panel(FRONT + x * 0.1, FRONT + x * 0.62, 1.452, 1.522, 0.016, col, 3, 3, 0.55)


func _belt(y: float, col: Color) -> void:
	_round([y - 0.019, y - 0.018, y + 0.018, y + 0.019], [0.002, 0.014, 0.014, 0.002], cloth(col))
	_panel(FRONT - 0.14, FRONT + 0.14, y - 0.02, y + 0.02, 0.02, gloss(GOLD), 2, 2)


## White shirt and tie in the V of a jacket with lapels.
func _suit() -> void:
	var v := func(from: float, to: float, y0: float, lift: float, col: Color, nu: int) -> void:
		b.patch(func(u: float, t: float) -> Array:
			var y := lerpf(y0, 1.507, t)
			var open := lerpf(0.02, 0.46, pow(t, 0.9))
			return _on_cloth(FRONT + lerpf(from, to, u) * open, y), nu, 7, lift * w, col, func(p: Vector3) -> Array: return _trunk_hold(p.y / s))
	v.call(-1.0, 1.0, 1.17, 0.008, cloth(Color("f4f2ec")), 4)
	_tie(rig._c("tie", Color("a8322a")))
	for x: float in [-1.0, 1.0]:
		v.call(0.9 * x, 1.75 * x, 1.17, 0.014, cloth(top_col.darkened(0.12)), 3)
		_panel(FRONT + x * 0.75, FRONT + x * 1.05, 0.98, 1.0, 0.012, cloth(top_col.darkened(0.25)), 3, 2)
	_collar_ring(cloth(Color("f4f2ec")))
	for i in 2:
		_button(1.13 - i * 0.08, 0.012, Color("2a2622"))
	_seam([[FRONT, 1.17], [FRONT, 1.05], [FRONT + 0.04, 0.88]], 0.003, 0.007, cloth(top_col.darkened(0.45)))


func _collar_ring(col: Color) -> void:
	_round([1.503, 1.505, 1.54, 1.536], [0.004, 0.009, 0.01, 0.002], col, 14)


func _tie(col: Color) -> void:
	b.patch(func(u: float, t: float) -> Array:
		return _on_cloth(FRONT + lerpf(-1.0, 1.0, u) * lerpf(0.13, 0.06, smoothstep(0.05, 1.0, t)) * (1.0 if t > 0.08 else 0.35), lerpf(1.12, 1.49, t)),
		3, 7, 0.016 * w, cloth(col), func(p: Vector3) -> Array: return _trunk_hold(p.y / s))
	var k := _on_trunk(FRONT, 1.497)
	b.ball((k[0] as Vector3) + Vector3(0, 0, 0.012) * w, Vector3(0.017, 0.016, 0.012) * w, cloth(col.darkened(0.08)), _trunk_hold(1.49), 5, 8)


func _hood() -> void:
	var dark := cloth(top_col.darkened(0.1))
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for i in 11:
		var a := lerpf(FRONT + 0.55, FRONT + TAU - 0.55, i / 10.0)
		var back := 0.5 - 0.5 * sin(a)
		pts.append(Vector3(cos(a) * lerpf(0.075, 0.105, back), 0, sin(a) * lerpf(0.07, 0.1, back) - 0.01) * w + Vector3(0, (1.5 + 0.03 * back) * s, 0))
		radii.append(lerpf(0.018, 0.045, back * back) * w)
	b.cord(pts, radii, dark, b.on("chest", "neck", 0.25), 8)
	_panel(FRONT - 0.72, FRONT + 0.72, 0.985, 1.12, 0.014, dark, 6, 3, 1.15)
	for x: float in [-1.0, 1.0]:
		_seam([[FRONT + x * 0.32, 1.488], [FRONT + x * 0.24, 1.44], [FRONT + x * 0.26, 1.36]], 0.0045, 0.012, cloth(Color("f0ede4")))


## A cloth hanging down in front from the waist (tabard, apron).
func _flap(col: Color, end := 0.66, half := 0.75, y0 := 1.0) -> void:
	var full := 0.1 if bottom == "skirt" or top == "robe" else 0.03
	b.patch(func(u: float, v: float) -> Array:
		var y := lerpf(end, y0, v)
		var a := FRONT + lerpf(-half, half, u)
		var r := _trunk_at(maxf(y, 0.93))
		var o := (0.017 + full * pow(1.0 - v, 0.8)) * w
		return [(r[0] as Vector3) * Vector3(1, 0, 1) + Vector3(cos(a) * (float(r[1]) + o), y * s, sin(a) * (float(r[2]) + o)), Vector3(cos(a) * 0.6, 0.05, sin(a)).normalized()],
		7, 6, 0.004, cloth(col), _skirt_hold)


func _apron() -> void:
	var white := Color("f3f0e8")
	_panel(FRONT - 0.95, FRONT + 0.95, 0.98, 1.41, 0.013, cloth(white), 8, 6, 1.25)
	_flap(white, 0.6, 1.0, 1.02)
	_round([1.008, 1.01, 1.04, 1.042], [0.004, 0.026, 0.026, 0.004], cloth(white.darkened(0.06)))
	for x: float in [-1.0, 1.0]:
		_seam([[FRONT + x * 0.62, 1.4], [FRONT + x * 0.62, 1.45], [FRONT + x * 0.75, 1.495]], 0.01, 0.01, cloth(white.darkened(0.06)), 0.4)
		b.ball(Vector3(x * 0.035 * w, 1.03 * s, (_trunk_at(1.03)[0] as Vector3).z - float(_trunk_at(1.03)[2]) - 0.018), Vector3(0.034, 0.018, 0.012) * w, cloth(white), _trunk_hold(1.03), 5, 8)
	_panel(FRONT - 0.42, FRONT + 0.42, 1.06, 1.16, 0.019, cloth(white.darkened(0.05)), 4, 3)


func _wear_extras() -> void:
	if "tie" in extras:
		_tie(Color("2a4a8a"))
	if "bowtie" in extras:
		var p := (_on_trunk(FRONT, 1.5)[0] as Vector3) + Vector3(0, 0, 0.016) * w
		for x: float in [-1.0, 1.0]:
			b.ball(p + Vector3(x * 0.024 * w, 0, 0), Vector3(0.024, 0.017, 0.01) * w, cloth(Color("a8322a")), b.on("chest", "neck", 0.3), 5, 8)
		b.ball(p + Vector3(0, 0, 0.004), Vector3(0.009, 0.01, 0.01) * w, cloth(Color("7e2420")), b.on("chest", "neck", 0.3), 5, 7)
	if "scarf" in extras:
		var col := rig._c("scarf_color", Color("c0392b"))
		_round([1.475, 1.482, 1.505, 1.535, 1.555, 1.55], [0.0, 0.02, 0.032, 0.036, 0.026, 0.01], [cloth(col), cloth(col), cloth(col.lightened(0.18)), cloth(col), cloth(col)], 14)
		var pts: Array[Vector3] = []
		for q: Array in [[0.36, 1.5, 0.03], [0.3, 1.42, 0.03], [0.24, 1.33, 0.026], [0.26, 1.23, 0.022]]:
			var p := _on_trunk(FRONT - float(q[0]), q[1])
			pts.append((p[0] as Vector3) + (p[1] as Vector3) * float(q[2]) * w)
		b.cord(pts, [0.03 * w, 0.034 * w, 0.034 * w, 0.032 * w] as Array[float], cloth(col), b.on("chest"), 8, 0.35)
	if "necklace" in extras:
		var ring: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 17:
			var a := FRONT + TAU * i / 16.0
			var p := _on_trunk(a, 1.5 - 0.055 * pow(maxf(sin(a), 0.0), 2.0))
			ring.append((p[0] as Vector3) + (p[1] as Vector3) * 0.008 * w)
			radii.append(0.0045 * w)
		b.cord(ring, radii, gloss(GOLD), b.on("chest", "neck", 0.2), 5)
		var q := _on_trunk(FRONT, 1.44)
		b.ball((q[0] as Vector3) + Vector3(0, -0.006, 0.013), Vector3(0.012, 0.015, 0.006) * w, gloss(GOLD), b.on("chest"), 5, 8)
	if "vest" in extras:
		var y := cloth(Color("e4ec3a"))
		var band := gloss(Color("e8eaec"))
		_round([0.96, 0.965, 1.05, 1.09, 1.18, 1.22, 1.32, 1.4, 1.45, 1.452], [0.006, 0.018, 0.016, 0.016, 0.016, 0.016, 0.016, 0.015, 0.013, 0.003], [y, y, band, y, band, y, y, y, y])
		_seam([[FRONT, 0.97], [FRONT, 1.2], [FRONT, 1.44]], 0.003, 0.018, cloth(Color("8a9020")))
	if "backpack" in extras:
		_backpack(rig._c("backpack_color", Color("e0752d")))
	if "camera_strap" in extras:
		var p := (_on_trunk(FRONT, 1.22)[0] as Vector3) + Vector3(0, 0, 0.034)
		b.box(p, Vector3(0.115, 0.072, 0.045), gloss(Color("26262a")), b.on("chest"))
		b.box(p + Vector3(0, 0.042, 0), Vector3(0.045, 0.016, 0.035), gloss(Color("26262a")), b.on("chest"))
		b.ball(p + Vector3(0, -0.002, 0.026), Vector3(0.026, 0.026, 0.02), gloss(Color("3a3a42")), b.on("chest"), 6, 12)
		b.ball(p + Vector3(0, -0.002, 0.04), Vector3(0.017, 0.017, 0.008), gloss(Color("2a4a7a")), b.on("chest"), 5, 10)
		for x: float in [-1.0, 1.0]:
			_seam([[FRONT + x * 0.32, 1.25], [FRONT + x * 0.48, 1.36], [FRONT + x * 0.7, 1.46], [FRONT + x * 0.95, 1.5]], 0.008, 0.012, cloth(Color("3a3432")), 0.35)
	if "badge" in extras:
		var p := _on_trunk(FRONT - 0.5, 1.39)
		b.ball((p[0] as Vector3) + (p[1] as Vector3) * 0.012, Vector3(0.02, 0.024, 0.006), gloss(GOLD), b.on("chest"), 5, 6)
	if "cape" in extras:
		_cape(rig._c("cape_color", Color("8e1f2b")))


func _backpack(col: Color) -> void:
	var hold := b.on("chest", "spine", 0.3)
	var r := _trunk_at(1.3)
	var z := (r[0] as Vector3).z - float(r[2]) - 0.075 * w
	var sack := func(y: float, rx: float, rz: float, dz := 0.0) -> Array: return [Vector3(0, y * s, z + dz * w), rx * w, rz * w, hold]
	b.tube([sack.call(1.1, 0.09, 0.05), sack.call(1.11, 0.128, 0.076), sack.call(1.17, 0.138, 0.084), sack.call(1.32, 0.134, 0.08), sack.call(1.43, 0.12, 0.066), sack.call(1.475, 0.092, 0.044), sack.call(1.485, 0.03, 0.015)],
		14, cloth(col), 3.0)
	b.tube([sack.call(1.13, 0.07, 0.02, -0.075), sack.call(1.14, 0.095, 0.034, -0.075), sack.call(1.22, 0.095, 0.034, -0.072), sack.call(1.255, 0.085, 0.02, -0.07)], 12, cloth(col.darkened(0.14)), 3.0)
	b.cord([Vector3(-0.09 * w, 1.262 * s, z - 0.098 * w), Vector3(0, 1.266 * s, z - 0.1 * w), Vector3(0.09 * w, 1.262 * s, z - 0.098 * w)] as Array[Vector3], [0.004, 0.004, 0.004] as Array[float], gloss(Color("e8e2d2")), hold, 4)
	for x: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [Vector3(x * 0.075 * w, 1.46 * s, z + 0.05 * w)]
		for q: Array in [[0.95, 1.475], [0.78, 1.43], [0.7, 1.34], [0.8, 1.22], [1.15, 1.13]]:
			var p := _on_trunk(FRONT + x * -float(q[0]), q[1])
			pts.append((p[0] as Vector3) + (p[1] as Vector3) * 0.014 * w)
		b.cord(pts, [0.02 * w, 0.021 * w, 0.021 * w, 0.021 * w, 0.017 * w, 0.013 * w] as Array[float], cloth(col.darkened(0.3)), b.on("chest"), 6, 0.35)


func _cape(col: Color) -> void:
	for inside: bool in [false, true]:
		b.patch(func(u: float, v: float) -> Array:
			var y := lerpf(0.42, 1.485, v)
			var a := lerpf(-0.12, PI + 0.12, u) * -1.0
			var r := _trunk_at(maxf(y, 1.05))
			var o := (0.02 + (0.15 if top != "robe" else 0.27) * pow(1.0 - v, 0.8) + (1.0 - v) * 0.018 * sin(u * 25.0)) * w
			var n := Vector3(cos(a) * 0.7, 0.1, sin(a)).normalized()
			return [Vector3(cos(a) * (float(r[1]) + o), y * s, (r[0] as Vector3).z + sin(a) * (float(r[2]) + o)), -n if inside else n],
			14, 7, 0.0, cloth(col.darkened(0.35) if inside else col), _cape_hold)
	for x: float in [-1.0, 1.0]:
		b.ball((_on_trunk(FRONT + x * 0.75, 1.47)[0] as Vector3) + Vector3(0, 0, 0.012), Vector3(0.018, 0.018, 0.01), gloss(GOLD), b.on("chest"), 5, 8)


func _cape_hold(p: Vector3) -> Array:
	return b.on("chest", "skirt" if b.has_bone("skirt") else "hips", 0.85 * smoothstep(1.4, 0.9, p.y / s))


# --- Head ----------------------------------------------------------------------------------------

## A point on the head at angle a and height y (in head units): [point, outward].
func _on_head(a: float, y: float) -> Array:
	var r := _between(_head_rows, clampf(y, -0.136, 0.133))
	var up := _between(_head_rows, clampf(y + 0.01, -0.136, 0.133))
	var n := Vector3(cos(a) * r.z, (r.y - up.y) / 0.01 * r.y, sin(a) * r.y).normalized()
	return [c + Vector3(cos(a) * r.y, y, sin(a) * r.z + r.w) * hs, n]


## How far forward the face is at x, y (head units).
func _face(x: float, y: float) -> float:
	var r := _between(_head_rows, y)
	return r.w + r.z * sqrt(maxf(0.0, 1.0 - pow(x / r.y, 2.0)))


func _at(x: float, y: float, out := 0.0) -> Vector3:
	return c + Vector3(x, y, _face(x, y) + out) * hs


func _head() -> void:
	var head := b.on("head")
	b.tube([[Vector3(0, 1.485 * s, -0.004), 0.06 * w, 0.058 * w, b.on("chest", "neck", 0.3)], [Vector3(0, 1.535 * s, -0.002), 0.05 * w, 0.05 * w, b.on("neck")],
		[c + Vector3(0, -0.105 * hs, -0.004), 0.047 * w, 0.049 * w, b.on("neck", "head", 0.6)], [c + Vector3(0, -0.06 * hs, 0), 0.046 * w, 0.05 * w, head]], 10, skin)
	b.tube(HEAD.map(func(r: Array) -> Array: return [c + Vector3(0, r[0], r[3]) * hs, float(r[1]) * hs, float(r[2]) * hs, head]), 18, skin)
	var tone := rig._c("skin", HumanRig.SKIN_TONES[1])
	var flush := BodyKit.paint(tone.lerp(Color("e0685c"), 0.4 if look.get("blush", false) else 0.2), BodyKit.SKIN)
	var shade := BodyKit.paint(tone.darkened(0.1).lerp(Color("c86a50"), 0.12), BodyKit.SKIN)
	for x: float in [-1.0, 1.0]:
		var ear := Basis(Vector3.UP, x * 0.35)
		b.ball(c + Vector3(x * 0.112, 0.0, -0.008) * hs, Vector3(0.012, 0.031, 0.02) * hs, skin, head, 7, 10, ear)
		b.ball(c + Vector3(x * 0.119, 0.001, -0.005) * hs, Vector3(0.007, 0.019, 0.012) * hs, shade, head, 5, 8, ear)
		b.patch(func(u: float, v: float) -> Array:
			var q := Vector2(u, v) * 2.0 - Vector2.ONE
			q *= maxf(absf(q.x), absf(q.y)) / maxf(q.length(), 0.001)   # a round one
			return _on_head(FRONT - x * (0.64 + q.x * 0.3), -0.03 + q.y * 0.024), 6, 6, 0.0014 * hs, flush, head, skin)
	var nose: float = look.get("nose", 1.0) * 0.82
	b.ball(_at(0.0, 0.012, -0.001), Vector3(0.0095 * nose, 0.026, 0.009 * nose) * hs, skin, head, 6, 8)
	b.ball(_at(0.0, -0.014, 0.005 * nose), Vector3(0.0165, 0.0165, 0.0175) * hs * nose, BodyKit.paint(tone.lerp(Color("d8705c"), 0.14), BodyKit.SKIN), head, 7, 10)
	_eyes(head)
	_mouths()


func _eyes(head: Array) -> void:
	var brow := BodyKit.paint(rig._c("hair_color", HumanRig.HAIR_COLORS[1]).darkened(0.25), BodyKit.HAIR)
	var iris := rig._c("eye_color", Color("4a3018"))
	var eyes := b.on("eyes")
	for x: float in [-1.0, 1.0]:
		b.cord([_at(x * 0.022, 0.0605, 0.002), _at(x * 0.044, 0.0685, 0.002), _at(x * 0.069, 0.0625, 0.002)] as Array[Vector3], [0.0052 * hs, 0.0056 * hs, 0.0024 * hs] as Array[float], brow, head, 6, 0.7)
		var e := _at(x * 0.044, 0.021, -0.006)
		var turn := Basis(Vector3.UP, x * 0.34)
		b.ball(e, Vector3(0.0215, 0.0265, 0.0115) * hs, gloss(Color("fbfaf6")), eyes, 8, 14, turn)
		b.ball(e + turn * Vector3(x * -0.0025, -0.001, 0.0062) * hs, Vector3(0.0138, 0.0172, 0.0066) * hs, gloss(iris), eyes, 7, 12, turn)
		b.ball(e + turn * Vector3(x * -0.0025, -0.001, 0.0092) * hs, Vector3(0.0082, 0.0104, 0.0044) * hs, gloss(Color("0c0a0a")), eyes, 6, 10, turn)
		b.ball(e + turn * Vector3(0.0028, 0.0068, 0.0122) * hs, Vector3(0.0042, 0.0046, 0.002) * hs, gloss(Color.WHITE), eyes, 5, 8, turn)
		# The line of the upper lid.
		var lid: Array[Vector3] = []
		for i in 6:
			var a := lerpf(0.35, PI - 0.35, i / 5.0)
			lid.append(e + turn * Vector3(cos(a) * 0.0222, sin(a) * 0.0275 - 0.0005, 0.0035 + 0.0045 * sin(a)) * hs)
		b.cord(lid, [0.0012 * hs, 0.0026 * hs, 0.003 * hs, 0.003 * hs, 0.0026 * hs, 0.0012 * hs] as Array[float], BodyKit.paint(Color("2a1a14"), BodyKit.CLOTH), eyes, 5)


func _mouths() -> void:
	for kind: Array in [["mouth_happy", Color("8a3a32"), 0.037, -0.063, 0.017], ["mouth_sad", Color("6a2a22"), 0.029, -0.056, -0.013]]:
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 9:
			var t := (i - 4) / 4.0
			var x := t * float(kind[2])
			pts.append(_at(x, float(kind[3]) + float(kind[4]) * t * t, 0.0008))
			radii.append(lerpf(0.0042, 0.0016, t * t) * hs)
		b.cord(pts, radii, BodyKit.paint(rig._mouth_color(kind[1]), BodyKit.SKIN), b.on(kind[0]), 6)


## A cap of hair over the head down to `edge` (angle -> height in head units; below 0 it hangs),
## `volume` thick; `curl` makes it bumpy.
func _cap(edge: Callable, volume: float, col: Color, curl := 0.0, sides := 22, rows := 8) -> void:
	var head := b.on("head")
	var hair := absf(col.a - BodyKit.HAIR) < 0.01
	if hair and not look.get("hat", "") in ["", "crown", "duck"]:
		volume = minf(volume, 0.0085)   # flat under a hat
		curl *= 0.3
	var outer: Array[PackedVector3Array] = []
	for j in rows + 2:
		outer.append(PackedVector3Array())
	for k in sides:
		var a := TAU * k / sides
		var end: float = edge.call(a)
		var last := acos(clampf(end / 0.134, -1.0, 1.0)) if end >= 0.0 else PI / 2.0 - end / 0.134
		for j in rows + 1:
			var t := float(j) / rows
			var u := last * t
			var hang := maxf(u - PI / 2.0, 0.0)
			var r := _between(_head_rows, 0.1335 * cos(minf(u, PI / 2.0)))
			var out := 1.0 - 0.09 * hang * hang
			var p := Vector3(cos(a) * out * r.y, r.x - hang * 0.134, sin(a) * out * r.z + r.w)
			var n := Vector3(cos(a) * sin(minf(u, PI / 2.0)), cos(minf(u, PI / 2.0)), sin(a) * sin(minf(u, PI / 2.0)))
			var strand := 0.12 * sin(k * 2.7) + 0.06 * sin(k * 5.1 + 1.0) if hair else 0.0
			var lift := volume * (1.0 + strand + 0.25 * maxf(sin(a), 0.0) * (1.0 - t)) * lerpf(1.0, 0.72, smoothstep(0.75, 1.0, t))
			if curl > 0.0:
				lift = volume * (1.0 + curl * sin(k * 2.1 + j * 1.9) * cos(j * 2.6 - k * 1.3))
			outer[j].append(c + (p + n * lift) * hs)
			if j == rows:
				outer[rows + 1].append(c + (p - n * 0.006) * hs)
	b.sheet(outer, col, 0.2 if hair else 0.0, head)
	# Hair that hangs down is seen from inside too.
	var hanging := false
	for k in sides:
		hanging = hanging or float(edge.call(TAU * k / sides)) < -0.08
	if hanging:
		var inner: Array[PackedVector3Array] = []
		for j in range(rows + 1, rows / 2 - 1, -1):
			var line := PackedVector3Array()
			for k in sides:
				var p := outer[mini(j, rows)][k] - c
				line.append(c + Vector3(p.x * 0.93, p.y, p.z * 0.93))
			inner.append(line)
		b.sheet(inner, BodyKit.paint(rig._c("hair_color", HumanRig.HAIR_COLORS[1]).darkened(0.35), BodyKit.HAIR), 0.0, head, true)


## An edge that runs from the forehead over the ears to the neck.
static func _edge(front: float, side: float, back: float, part := 0.0) -> Callable:
	return func(a: float) -> float:
		var f := sin(a)
		if f > 0.0:
			return lerpf(side, front + part * cos(a), smoothstep(0.3, 0.62, f))
		return lerpf(side, back, smoothstep(0.1, 0.65, -f))


func _hair(natural: Color) -> void:
	var col := BodyKit.paint(natural, BodyKit.HAIR)
	var head := b.on("head")
	var band := cloth(rig._c("hat_color", Color("d8433a")))
	match look.get("hair", "short"):
		"short":
			_cap(_edge(0.072, 0.012, -0.07, 0.014), 0.0135, col)
		"spiky":
			_cap(_edge(0.074, 0.016, -0.06), 0.011, col)
			for i in 15:
				var ring := 0 if i == 0 else (1 if i < 6 else 2)
				var a := i * 2.4
				var tilt: float = [0.0, 0.45, 0.95][ring]
				var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
				if d.z > 0.72:
					continue
				var root := c + Vector3(d.x * 0.118, d.y * 0.134, d.z * 0.122 - 0.004) * hs
				b.cord([root, root + (d + Vector3(0, 0.25, 0)).normalized() * 0.034 * hs, root + (d + Vector3(0, 0.45, 0)).normalized() * 0.068 * hs] as Array[Vector3],
					[0.027 * hs, 0.017 * hs, 0.002 * hs] as Array[float], col, head, 6)
		"long":
			_cap(_edge(0.066, -0.17, -0.235, 0.012), 0.017, col, 0.0, 26, 11)
		"bob":
			_cap(_edge(0.05, -0.088, -0.1), 0.02, col, 0.0, 24, 9)
		"ponytail":
			_cap(_edge(0.074, 0.018, -0.045, 0.01), 0.011, col)
			_tail([Vector3(0, 0.05, -0.126), Vector3(0, 0.045, -0.165), Vector3(0, -0.02, -0.192), Vector3(0, -0.1, -0.19), Vector3(0, -0.175, -0.168)], [0.02, 0.033, 0.038, 0.03, 0.004], col, band)
		"bun":
			_cap(_edge(0.074, 0.018, -0.05), 0.0115, col)
			b.ball(c + Vector3(0, 0.122, -0.078) * hs, Vector3(0.052, 0.047, 0.05) * hs, col, head, 8, 12)
			b.ball(c + Vector3(0, 0.103, -0.063) * hs, Vector3(0.044, 0.014, 0.044) * hs, band, head, 5, 12, Basis(Vector3.RIGHT, -0.7))
		"curly":
			_cap(_edge(0.07, -0.004, -0.075), 0.034, col, 0.42, 24, 10)
		"pigtails":
			_cap(_edge(0.066, 0.016, -0.055, 0.0), 0.012, col)
			for x: float in [-1.0, 1.0]:
				_tail([Vector3(x * 0.112, 0.028, -0.035), Vector3(x * 0.148, 0.03, -0.04), Vector3(x * 0.172, -0.025, -0.036), Vector3(x * 0.168, -0.085, -0.026), Vector3(x * 0.16, -0.135, -0.018)], [0.016, 0.028, 0.032, 0.026, 0.004], col, band)
		"bald_ring":
			b.patch(func(u: float, v: float) -> Array: return _on_head(lerpf(-0.28, PI + 0.28, u) * -1.0, lerpf(-0.066, 0.034, v)), 16, 4, 0.014 * hs, col, head)
		"mohawk":
			_cap(_edge(0.08, 0.05, -0.02), 0.002, BodyKit.paint(natural.lerp(rig._c("skin", HumanRig.SKIN_TONES[1]), 0.6), BodyKit.HAIR), 0.0, 18, 6)
			for i in 9:
				var u := lerpf(-0.95, 1.55, i / 8.0)
				var d := Vector3(0, cos(u), -sin(u))
				var root := c + Vector3(0, d.y * 0.132, d.z * 0.12 - 0.004) * hs
				b.cord([root - d * 0.01 * hs, root + d * 0.05 * hs, root + (d + Vector3(0, 0.1, -0.35)).normalized() * 0.095 * hs] as Array[Vector3], [0.021 * hs, 0.019 * hs, 0.002 * hs] as Array[float], col, head, 6, 0.6)


## A tied tail of hair through the points (head units) with its band.
func _tail(points: Array, radii: Array, col: Color, band: Color) -> void:
	var pts: Array[Vector3] = []
	var rs: Array[float] = []
	for p: Vector3 in points:
		pts.append(c + p * hs)
	for r: float in radii:
		rs.append(r * hs)
	b.cord(pts, rs, col, b.on("head"), 9)
	var d := (pts[1] - pts[0]).normalized()
	b.cord([pts[0] + d * 0.012 * hs, pts[0] + d * 0.026 * hs] as Array[Vector3], [0.029 * hs, 0.029 * hs] as Array[float], band, b.on("head"), 9)


func _beard(natural: Color) -> void:
	var kind: String = look.get("beard", "")
	if kind == "":
		return
	var head := b.on("head")
	var col := BodyKit.paint(natural.darkened(0.04), BodyKit.HAIR)
	# From one ear along the jaw to the other: free round the mouth.
	var jaw := func(low: float, chin: float) -> Callable:
		return func(u: float, v: float) -> Array:
			var t := lerpf(-1.0, 1.0, u)
			var side := absf(t)
			var y_top := lerpf(-0.081, 0.0, smoothstep(0.2, 0.75, side)) + 0.02 * smoothstep(0.75, 1.0, side)
			var y_low := lerpf(low, -0.045, smoothstep(0.3, 1.0, side))
			var q := _on_head(FRONT + t * 1.62, lerpf(y_low, y_top, v))
			q[0] = (q[0] as Vector3) + Vector3(0, -0.35, 0.65) * chin * hs * (1.0 - smoothstep(0.0, 0.5, side)) * sin(v * PI)
			return q
	match kind:
		"full", "long":
			b.patch(jaw.call(-0.133, 0.022 if kind == "full" else 0.03), 18, 6, 0.0145 * hs, col, head)
			if kind == "long":
				b.cord([_at(0.0, -0.105, 0.0), c + Vector3(0, -0.165, 0.125) * hs, c + Vector3(0, -0.235, 0.12) * hs, c + Vector3(0, -0.29, 0.108) * hs] as Array[Vector3],
					[0.066 * hs, 0.062 * hs, 0.042 * hs, 0.005 * hs] as Array[float], col, head, 10, 0.55)
		"stubble":
			b.patch(jaw.call(-0.13, 0.0), 18, 6, 0.0018 * hs, BodyKit.paint(rig._c("skin", HumanRig.SKIN_TONES[1]).lerp(natural, 0.36), BodyKit.SKIN), head, skin)
		"goatee":
			b.patch(func(u: float, v: float) -> Array:
				var q := _on_head(FRONT + lerpf(-0.42, 0.42, u) * lerpf(0.75, 1.0, v), lerpf(-0.134, -0.084, v))
				q[0] = (q[0] as Vector3) + Vector3(0, -0.6, 0.35) * 0.02 * hs * sin(v * PI)
				return q, 6, 4, 0.013 * hs, col, head)
	if kind in ["mustache", "full", "long"]:
		var out := 0.052 if kind == "mustache" else 0.043
		for x: float in [-1.0, 1.0]:
			b.cord([_at(x * 0.001, -0.037, 0.005), _at(x * 0.016, -0.039, 0.0065), _at(x * 0.032, -0.045, 0.005), _at(x * out, -0.05 if kind == "mustache" else -0.06, 0.003)] as Array[Vector3],
				[0.0085 * hs, 0.0098 * hs, 0.0075 * hs, 0.0018 * hs] as Array[float], col, head, 7, 0.75)


func _glasses() -> void:
	var kind: String = look.get("glasses", "")
	if kind == "":
		return
	var head := b.on("head")
	var frame := gloss({"square": Color("5a3220"), "sun": Color("18181c")}.get(kind, Color("2c2c30")))
	for x: float in [-1.0, 1.0]:
		var m := _at(x * 0.044, 0.02, 0.0085)
		var turn := Basis(Vector3.UP, x * 0.3)
		if kind == "sun":
			b.ball(m, Vector3(0.033, 0.026, 0.0065) * hs, gloss(Color("14161c")), head, 7, 14, turn)
		var loop: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 17:
			var a := TAU * i / 16.0
			var px := cos(a)
			var py := sin(a)
			if kind == "square":
				px = signf(px) * pow(absf(px), 0.45)
				py = signf(py) * pow(absf(py), 0.45)
			var size := Vector2(0.0335, 0.0265) if kind == "sun" else (Vector2(0.0325, 0.0245) if kind == "square" else Vector2(0.0305, 0.0305))
			loop.append(m + turn * Vector3(px * size.x, py * size.y, 0.0) * hs)
			radii.append((0.0026 if kind != "round" else 0.0021) * hs)
		b.cord(loop, radii, frame, head, 5)
		b.cord([m + turn * Vector3(x * 0.032, 0.006, 0.0) * hs, c + Vector3(x * 0.108, 0.026, 0.045) * hs, c + Vector3(x * 0.121, 0.024, -0.005) * hs] as Array[Vector3], [0.0024 * hs, 0.0024 * hs, 0.0022 * hs] as Array[float], frame, head, 5)
	b.cord([_at(-0.0125, 0.025, 0.0115), _at(0.0, 0.0285, 0.012), _at(0.0125, 0.025, 0.0115)] as Array[Vector3], [0.0022 * hs, 0.0022 * hs, 0.0022 * hs] as Array[float], frame, head, 5)


# --- Hats ------------------------------------------------------------------------------------------

## A flat ring round the head: from radius r0 at height y0 out to r1 at y1 (head units), both sides.
func _brim(y0: float, r0: float, y1: float, r1: float, col: Color, long := 1.06, z := -0.004) -> void:
	var head := b.on("head")
	var ring := func(y: float, r: float) -> Array: return [c + Vector3(0, y, z) * hs, r * hs, r * long * hs, head]
	b.tube([ring.call(y0 - 0.006, r0), ring.call(lerpf(y0, y1, 0.5) - 0.008, lerpf(r0, r1, 0.55)), ring.call(y1 - 0.005, r1 - 0.004), ring.call(y1 + 0.001, r1),
		ring.call(y1 + 0.006, r1 - 0.004), ring.call(lerpf(y0, y1, 0.5) + 0.005, lerpf(r0, r1, 0.55)), ring.call(y0 + 0.008, r0)], 24, col)


## A crown of rings over the head: [height, radius, forward] from the brim up, closed at the top.
func _crown(rows: Array, col: Variant, sides := 18, long := 1.05) -> void:
	var rings := []
	for r: Array in rows:
		rings.append([c + Vector3(0, r[0], r[2] if r.size() > 2 else -0.004) * hs, float(r[1]) * hs, float(r[1]) * long * hs, b.on("head")])
	b.tube(rings, sides, col)


func _band(y: float, r: float, half: float, col: Color, tilt := 0.0) -> void:
	var rings := []
	for q: Array in [[-1.0, -0.004], [-0.95, 0.0], [0.95, 0.0], [1.0, -0.004]]:
		rings.append([c + Vector3(0, y + float(q[0]) * half, -0.004 + tilt) * hs, (r + float(q[1])) * hs, (r + float(q[1])) * 1.05 * hs, b.on("head")])
	b.tube(rings, 20, col)


func _bobble(p: Vector3, r: float, col: Color) -> void:
	b.ball(c + p * hs, Vector3(r, r, r) * hs, col, b.on("head"), 6, 10)


## A visor or peak: a rounded tongue in front of the forehead.
func _peak(y: float, half: float, length: float, droop: float, col: Color) -> void:
	for under: bool in [false, true]:
		b.patch(func(u: float, v: float) -> Array:
			var t := lerpf(-1.0, 1.0, u)
			var out := v * sqrt(maxf(0.0, 1.0 - pow(absf(t), 2.6)))
			var x := t * half
			var p := c + Vector3(x, y - droop * out * out - 0.022 * t * t + (0.0 if under else 0.006 * (1.0 - v)), 0.119 * sqrt(maxf(0.0, 1.0 - pow(x / 0.13, 2.0))) + length * out) * hs
			return [p, Vector3(t * 0.15, -1.0 if under else 1.0, 0.25).normalized()], 10, 4, 0.0, col, b.on("head"))


func _hat() -> void:
	var kind: String = look.get("hat", "")
	if kind == "":
		return
	var hue := rig._c("hat_color", Color("c0392b"))
	var col := cloth(hue)
	var dark := cloth(hue.darkened(0.2))
	var head := b.on("head")
	match kind:
		"cap":
			_cap(_edge(0.068, 0.05, 0.036), 0.0185, col)
			_band(0.056, 0.1345, 0.009, dark)
			_peak(0.063, 0.082, 0.078, 0.02, dark)
			_bobble(Vector3(0, 0.155, -0.006), 0.009, dark)
		"flatcap":
			_cap(_edge(0.07, 0.044, 0.022), 0.02, col)
			b.ball(c + Vector3(0, 0.098, 0.03) * hs, Vector3(0.122, 0.042, 0.122) * hs, col, head, 8, 16, Basis(Vector3.RIGHT, 0.16))
			_peak(0.068, 0.078, 0.042, 0.012, dark)
		"beret":
			_band(0.066, 0.13, 0.01, dark)
			b.ball(c + Vector3(0.022, 0.108, -0.012) * hs, Vector3(0.152, 0.043, 0.15) * hs, col, head, 9, 18, Basis(Vector3.BACK, -0.2))
			b.cord([c + Vector3(0.026, 0.145, -0.012) * hs, c + Vector3(0.03, 0.166, -0.012) * hs] as Array[Vector3], [0.004 * hs, 0.003 * hs] as Array[float], col, head, 5)
		"beanie":
			_cap(_edge(0.066, 0.03, 0.0), 0.0195, col)
			var cuff := []
			for q: Array in [[0.022, 0.127], [0.026, 0.139], [0.062, 0.1385], [0.07, 0.128]]:
				cuff.append([c + Vector3(0, q[0], -0.006) * hs, float(q[1]) * hs, float(q[1]) * 1.05 * hs, head])
			b.tube(cuff, 22, dark)
			_bobble(Vector3(0, 0.178, -0.008), 0.034, cloth(Color("f2efe8")))
		"headband":
			_band(0.066, 0.1285, 0.0135, col)
		"sunhat":
			_brim(0.07, 0.12, 0.05, 0.275, col)
			_crown([[0.066, 0.133], [0.12, 0.13], [0.148, 0.118], [0.16, 0.08], [0.163, 0.006]], col)
			_band(0.084, 0.137, 0.012, cloth(rig._c("hat_band", Color("e8574a"))))
		"bucket":
			_brim(0.062, 0.128, 0.02, 0.185, col)
			_crown([[0.058, 0.134], [0.11, 0.128], [0.146, 0.116], [0.157, 0.08], [0.16, 0.006]], col)
			_band(0.07, 0.136, 0.006, dark)
		"bowler", "tophat":
			var felt := cloth(hue if kind == "bowler" else Color("1e1e22"))
			_brim(0.07, 0.125, 0.078, 0.192, felt, 1.12)
			_crown([[0.066, 0.13], [0.11, 0.129], [0.15, 0.115], [0.176, 0.08], [0.186, 0.006]] if kind == "bowler"
				else [[0.066, 0.129], [0.15, 0.126], [0.27, 0.134], [0.285, 0.13], [0.288, 0.006]], felt)
			_band(0.09, 0.1335, 0.015, cloth(Color("a8322a") if kind == "tophat" else hue.darkened(0.35)))
		"chef":
			var white := cloth(Color("f6f4ee"))
			_band(0.1, 0.133, 0.038, white)
			for i in 7:
				var a := TAU * i / 7.0
				b.ball(c + Vector3(cos(a) * 0.075, 0.185, sin(a) * 0.078) * hs, Vector3(0.078, 0.064, 0.078) * hs, white, head, 6, 10)
			b.ball(c + Vector3(0, 0.215, 0) * hs, Vector3(0.1, 0.05, 0.1) * hs, white, head, 6, 12)
		"dwarf_helmet":
			_cap(_edge(0.07, 0.045, 0.03), 0.021, gloss(hue))
			_brim(0.052, 0.13, 0.042, 0.158, gloss(hue.darkened(0.1)))
			_seam_over(0.024, 0.012, gloss(hue.darkened(0.15)))
			b.ball(c + Vector3(0, 0.1, 0.135) * hs, Vector3(0.034, 0.034, 0.02) * hs, gloss(Color("5a5a60")), head, 6, 12)
			b.ball(c + Vector3(0, 0.1, 0.149) * hs, Vector3(0.026, 0.026, 0.012) * hs, gloss(Color("ffe9a8")), head, 6, 12)
		"dwarf_hood":
			_cap(_edge(0.07, -0.03, -0.09), 0.02, col, 0.0, 24, 9)
			b.cord([c + Vector3(0, 0.105, -0.012) * hs, c + Vector3(0, 0.17, -0.025) * hs, c + Vector3(0, 0.25, -0.06) * hs, c + Vector3(0, 0.3, -0.12) * hs] as Array[Vector3],
				[0.112 * hs, 0.078 * hs, 0.04 * hs, 0.008 * hs] as Array[float], col, head, 14)
			_trim(_edge(0.07, -0.03, -0.09), 0.026, 0.009, dark)
		"knight_helmet":
			var steel := gloss(STEEL)
			_cap(_edge(0.066, -0.1, -0.115), 0.021, steel, 0.0, 26, 9)
			_trim(_edge(0.066, -0.1, -0.115), 0.024, 0.0075, gloss(GOLD))
			_seam_over(0.026, 0.011, gloss(GOLD))
			var plume: Array[Vector3] = []
			for q: Vector2 in [Vector2(0.155, 0.03), Vector2(0.215, 0.0), Vector2(0.225, -0.07), Vector2(0.16, -0.15), Vector2(0.05, -0.19), Vector2(-0.05, -0.19)]:
				plume.append(c + Vector3(0, q.x, q.y) * hs)
			b.cord(plume, [0.018 * hs, 0.036 * hs, 0.048 * hs, 0.046 * hs, 0.034 * hs, 0.004 * hs] as Array[float], col, head, 9, 0.55)
		"witch_hat", "wizard_hat":
			var wide_brim := 0.262 if kind == "witch_hat" else 0.205
			_brim(0.07, 0.122, 0.058, wide_brim, col)
			b.cord([c + Vector3(0, 0.06, -0.004) * hs, c + Vector3(0, 0.15, -0.008) * hs, c + Vector3(0, 0.27, -0.028) * hs, c + Vector3(0.015, 0.36, -0.07) * hs, c + Vector3(0.03, 0.4, -0.13) * hs] as Array[Vector3],
				[0.133 * hs, 0.1 * hs, 0.056 * hs, 0.027 * hs, 0.004 * hs] as Array[float], col, head, 16)
			_band(0.082, 0.131, 0.014, cloth(Color("7a4a8a")) if kind == "witch_hat" else gloss(GOLD))
			if kind == "wizard_hat":
				for q: Array in [[0.5, 0.17], [2.2, 0.2], [3.9, 0.17], [5.2, 0.22], [1.4, 0.26], [4.6, 0.3]]:
					var r := lerpf(0.098, 0.045, (float(q[1]) - 0.15) / 0.15)
					b.ball(c + Vector3(cos(q[0]) * r, q[1], sin(q[0]) * r - 0.012) * hs, Vector3(0.013, 0.013, 0.013) * hs, gloss(GOLD), head, 2, 5)
		"hood":
			_cap(_edge(0.078, -0.12, -0.17), 0.028, col, 0.0, 26, 10)
			_trim(_edge(0.078, -0.12, -0.17), 0.03, 0.01, dark)
			b.cord([c + Vector3(0, 0.07, -0.08) * hs, c + Vector3(0, 0.08, -0.15) * hs, c + Vector3(0, 0.03, -0.215) * hs] as Array[Vector3], [0.085 * hs, 0.05 * hs, 0.006 * hs] as Array[float], col, head, 12)
		"jester":
			_cap(_edge(0.07, 0.02, -0.03), 0.019, col)
			var other := cloth(rig._c("top_color2", Color("e2c050")))
			for x: float in [-1.0, 1.0]:
				b.cord([c + Vector3(x * 0.03, 0.1, -0.005) * hs, c + Vector3(x * 0.105, 0.17, -0.005) * hs, c + Vector3(x * 0.19, 0.16, 0.0) * hs, c + Vector3(x * 0.225, 0.075, 0.01) * hs] as Array[Vector3],
					[0.09 * hs, 0.062 * hs, 0.036 * hs, 0.008 * hs] as Array[float], col if x < 0.0 else other, head, 12)
				b.ball(c + Vector3(x * 0.227, 0.052, 0.01) * hs, Vector3(0.024, 0.024, 0.024) * hs, gloss(GOLD), head, 6, 9)
			_trim(_edge(0.07, 0.02, -0.03), 0.024, 0.011, other)
		"crown":
			_band(0.092, 0.132, 0.02, gloss(GOLD))
			for i in 8:
				var a := TAU * (i + 0.25) / 8.0
				var p := Vector3(cos(a) * 0.131, 0.108, sin(a) * 0.138 - 0.004)
				b.cord([c + p * hs, c + (p + Vector3(cos(a) * 0.006, 0.05, sin(a) * 0.006)) * hs] as Array[Vector3], [0.02 * hs, 0.004 * hs] as Array[float], gloss(GOLD), head, 6, 0.4)
				_bobble(p + Vector3(cos(a) * 0.007, 0.055, sin(a) * 0.007), 0.0085, gloss(Color("c8323a") if i % 2 == 0 else Color("3a6ac8")))
		"duck":   # an easter egg: everybody gets a little duck on the head
			var yellow := cloth(Color("f4c430"))
			b.ball(c + Vector3(0, 0.185, -0.01) * hs, Vector3(0.075, 0.056, 0.095) * hs, yellow, head, 8, 14)
			b.ball(c + Vector3(0, 0.21, -0.105) * hs, Vector3(0.03, 0.022, 0.035) * hs, yellow, head, 6, 10, Basis(Vector3.RIGHT, -0.6))
			_bobble(Vector3(0, 0.262, 0.052), 0.046, yellow)
			b.ball(c + Vector3(0, 0.255, 0.105) * hs, Vector3(0.024, 0.009, 0.026) * hs, cloth(Color("f08a24")), head, 5, 10)
			for x: float in [-1.0, 1.0]:
				_bobble(Vector3(x * 0.026, 0.277, 0.087), 0.0075, gloss(Color("141418")))
				b.ball(c + Vector3(x * 0.07, 0.19, -0.02) * hs, Vector3(0.014, 0.035, 0.06) * hs, cloth(Color("e8b41c")), head, 6, 10)


## A cord along a hat's edge (the same edge as its _cap).
func _trim(edge: Callable, volume: float, radius: float, col: Color) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for k in 25:
		var a := TAU * k / 24.0
		var y: float = edge.call(a)
		var r := _between(_head_rows, maxf(y, 0.0))
		pts.append(c + Vector3(cos(a) * (r.y + volume * 0.8), y, sin(a) * (r.z + volume * 0.8) + r.w) * hs)
		radii.append(radius * hs)
	b.cord(pts, radii, col, b.on("head"), 6)


## A ridge over the head from the forehead to the neck.
func _seam_over(volume: float, radius: float, col: Color) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for i in 9:
		var u := lerpf(-1.0, 1.35, i / 8.0)
		var r := _between(_head_rows, 0.1335 * maxf(cos(u), 0.0))
		pts.append(c + Vector3(0, r.x + volume * cos(u), -signf(u) * (r.z + volume * absf(sin(u))) + r.w) * hs)
		radii.append(radius * hs)
	b.cord(pts, radii, col, b.on("head"), 7)
