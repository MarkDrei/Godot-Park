class_name SkyLife
extends Node3D
## Things in the sky one can look at for a while: hot-air balloons drifting along the horizon on
## fine days from spring to early autumn, kites over the great meadow in autumn.

const BALLOONS := 4
const KITES := 4
const COLOURS := [[Color("e8574a"), Color("f8f0dc")], [Color("f2b22e"), Color("2f6fb0")], [Color("3f9a6a"), Color("f2d34f")], [Color("8e5fc8"), Color("f8b8cc")]]

var _balloons: Array[MeshInstance3D] = []
var _kites: Array[Node3D] = []
var _time := 0.0
var _up := 0.0        # how high the kites have risen, 0..1


func _init() -> void:
	name = "SkyLife"
	for i in BALLOONS:
		var mi := MeshInstance3D.new()
		mi.mesh = _balloon(i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_balloons.append(mi)
	for i in KITES:
		var kite := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _kite(i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kite.add_child(mi)
		kite.visible = false
		add_child(kite)
		_kites.append(kite)


## `fine`: daylight without rain, storm or fog; `centre`: what the balloons drift round.
func update(delta: float, fine: bool, centre: Vector3, wind: float) -> void:
	_time += delta
	if Engine.get_process_frames() % 3 != 0:
		return      # they float slowly, far away
	delta *= 3.0
	var balloons := fine and Clock.season != Clock.Season.WINTER and not (Clock.season == Clock.Season.AUTUMN and Clock.season_progress() > 0.5)
	for i in _balloons.size():
		var b := _balloons[i]
		b.visible = balloons
		if balloons:
			var a := _time * 0.0032 * (1.0 + 0.2 * i) + i * TAU / BALLOONS + 0.6
			var r := 190.0 + 55.0 * i
			b.position = Vector3(centre.x + sin(a) * r, 52.0 + 16.0 * (i % 3) + 4.0 * sin(_time * 0.11 + i), centre.z + cos(a) * r)
			b.rotation.y = _time * 0.02 + i
	var kites := fine and Clock.season == Clock.Season.AUTUMN and wind > 0.2
	_up = move_toward(_up, 1.0 if kites else 0.0, delta * 0.12)
	for i in _kites.size():
		var k := _kites[i]
		k.visible = _up > 0.02
		if k.visible:
			var sway := Vector3(sin(_time * 0.7 + i * 2.1), 0.5 * sin(_time * 1.1 + i), cos(_time * 0.5 + i * 1.3)) * (1.2 + wind)
			var hand := Vector3(26.0 + i * 7.0, 1.6, -34.0 - (i % 2) * 9.0)
			var high := hand + Vector3(9.0 + i * 2.0, 17.0 + 4.0 * i, 6.0) * _up + sway * _up
			k.position = high
			k.rotation = Vector3(-0.5 + 0.14 * sin(_time * 1.7 + i), 0.9 + 0.3 * sin(_time * 0.6 + i), 0.24 * sin(_time * 2.1 + i * 1.7))


static func _balloon(v: int) -> Mesh:
	return NatureModels.cached("balloon_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		kit.smooth = true
		var c: Array = COLOURS[v % COLOURS.size()]
		kit.use("canvas", 1.0)
		var profile: Array[Vector2] = [Vector2(1.2, -8.6), Vector2(2.6, -6.6), Vector2(4.8, -3.8), Vector2(6.5, -0.6), Vector2(6.9, 2.2), Vector2(6.0, 4.9), Vector2(3.8, 6.9), Vector2(1.4, 7.8), Vector2(0.0, 8.0)]
		var gores := 16
		for g in gores:
			var a0 := TAU * g / gores
			var a1 := TAU * (g + 1) / gores
			for i in profile.size() - 1:
				var col: Color = c[(g / 2) % 2] if i not in [3] else (c[1] as Color).lerp(Color.WHITE, 0.3)
				var p := profile[i]
				var q := profile[i + 1]
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
				var n0 := Vector3(d0.x * slope.x, slope.y, d0.z * slope.x)
				var n1 := Vector3(d1.x * slope.x, slope.y, d1.z * slope.x)
				kit.quad_n(d0 * p.x + Vector3(0, p.y, 0), d0 * q.x + Vector3(0, q.y, 0), d1 * q.x + Vector3(0, q.y, 0), d1 * p.x + Vector3(0, p.y, 0), n0, n0, n1, n1, col)
		# The basket on the same surface: a balloon is one draw call.
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			kit.rod(Vector3(s.x * 0.7, -11.4, s.y * 0.7), Vector3(s.x * 0.85, -8.5, s.y * 0.85), 0.04, 0.04, 4, Color("4a3a2a"), false)
		kit.box(Vector3(0, -12.0, 0), Vector3(1.6, 1.2, 1.6), Color("9a6a3a"), Color("6a4a2a"))
		kit.box(Vector3(0, -10.9, 0), Vector3(0.5, 0.5, 0.5), Color("ffb050"))
		return kit.commit())


static func _kite(v: int) -> Mesh:
	return NatureModels.cached("kite_%d" % v, func() -> Mesh:
		var kit := MeshKit.new()
		var c: Array = COLOURS[v % COLOURS.size()]
		kit.use("canvas", 1.0)
		var top := Vector3(0, 0.75, 0)
		var low := Vector3(0, -0.95, 0)
		var l := Vector3(-0.62, 0.2, -0.08)
		var r := Vector3(0.62, 0.2, -0.08)
		var m := Vector3(0, 0.2, 0.1)
		for t: Array in [[top, l, m, c[0]], [top, m, r, c[1]], [low, m, l, c[1]], [low, r, m, c[0]]]:
			kit.tri(t[0], t[1], t[2], t[3])
			kit.tri(t[0], t[2], t[1], (t[3] as Color).darkened(0.12))
		for i in 7:   # the tail with its bows
			var p := low + Vector3(0.16 * sin(i * 1.1), -0.34 * i, 0.0)
			var q := low + Vector3(0.16 * sin((i + 1) * 1.1), -0.34 * (i + 1), 0.0)
			kit.rod(p, q, 0.01, 0.01, 3, Color("f4f0e6"), false)
			kit.box(q, Vector3(0.24, 0.09, 0.02), COLOURS[(v + i) % 4][0])
		return kit.commit())
