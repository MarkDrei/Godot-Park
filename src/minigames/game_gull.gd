class_name GameGull
extends Node3D
## A big cheeky gull for a game (CoastGulls): glides, flaps, screams with its beak open, and may carry something in it.
## It flies along -Z.

var flap := 0.0                  # how hard it beats its wings, 0 (glides) … 1
var scream := 0.0                # seconds its beak stays open
var beak: Node3D                 # what it carries hangs here
var _wings: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _jaw: Node3D
var _legs: Node3D
var _t := 0.0


func _init() -> void:
	_t = randf() * 6.0
	_part(self, _body(), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		var inner := _part(self, _wing(s, false), Vector3(0.1 * s, 0.06, -0.02))
		_wings.append(inner)
		_tips.append(_part(inner, _wing(s, true), Vector3(0.42 * s, 0.0, 0.0)))
	_jaw = _part(self, _lower_beak(), Vector3(0, 0.07, -0.47))
	_legs = _part(self, _feet(), Vector3(0, -0.08, 0.1))
	beak = Node3D.new()
	beak.position = Vector3(0, 0.02, -0.62)
	add_child(beak)


func _part(to: Node3D, mesh: Mesh, at: Vector3) -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	to.add_child(n)
	return n


func _process(delta: float) -> void:
	_t += delta * lerpf(2.2, 15.0, flap)
	scream = maxf(0.0, scream - delta)
	var beat := sin(_t)
	var size := lerpf(0.1, 0.75, flap)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_wings[i].rotation = Vector3(0, 0, s * (0.16 + beat * size))
		_tips[i].rotation = Vector3(0, 0, s * (-0.2 + sin(_t - 0.9) * size * 0.8))
	_jaw.rotation.x = 0.55 * (0.6 + 0.4 * sin(_t * 4.0)) if scream > 0.0 else 0.0
	_legs.rotation.x = lerpf(-1.1, 0.35, flap)


static func _body() -> Mesh:
	return NatureModels.cached("game_gull_body", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		var white := Color("fbfaf4")
		kit.sphere(Vector3.ZERO, Vector3(0.145, 0.135, 0.33), white, 14, 20)
		kit.sphere(Vector3(0, 0.05, 0.02), Vector3(0.13, 0.1, 0.27), Color("a8b2bd"), 10, 18)      # the grey back
		kit.rod(Vector3(0, 0.04, -0.2), Vector3(0, 0.1, -0.36), 0.115, 0.095, 14, white)
		kit.sphere(Vector3(0, 0.115, -0.38), Vector3(0.105, 0.105, 0.12), white, 12, 18)
		# A yellow beak with the red spot, wide eyes under cross brows.
		kit.rod(Vector3(0, 0.105, -0.47), Vector3(0, 0.085, -0.62), 0.042, 0.02, 10, Color("ffc52a"))
		kit.rod(Vector3(0, 0.085, -0.62), Vector3(0, 0.045, -0.655), 0.02, 0.006, 8, Color("f0a81e"))
		for s: float in [-1.0, 1.0]:
			kit.sphere(Vector3(0.066 * s, 0.155, -0.44), Vector3(0.036, 0.042, 0.032), Color("ffffff"), 9, 14)
			kit.sphere(Vector3(0.075 * s, 0.153, -0.464), Vector3(0.017, 0.022, 0.015), Color("16161a"), 7, 10)
			kit.rod(Vector3(0.03 * s, 0.178, -0.478), Vector3(0.105 * s, 0.205, -0.44), 0.009, 0.007, 6, Color("4a5058"))
		# The tail fan.
		for k in 5:
			var a := (k - 2) * 0.2
			kit.push(Transform3D(Basis(Vector3.UP, a), Vector3(0, 0.02, 0.28)))
			kit.sphere(Vector3(0, 0, 0.12), Vector3(0.036, 0.01, 0.15), white if k % 2 else Color("eceae2"), 6, 9)
			kit.pop()
		return kit.commit())


## A wing's inner half with the coverts, or its tip with black feathers.
static func _wing(s: float, tip: bool) -> Mesh:
	return NatureModels.cached("game_gull_wing_%d_%s" % [int(s), tip], func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		if not tip:
			kit.rod(Vector3.ZERO, Vector3(0.43 * s, 0.0, -0.05), 0.036, 0.026, 9, Color("c4ccd4"))
			for k in 8:
				var x := (0.03 + k * 0.055) * s
				kit.sphere(Vector3(x, -0.004, 0.1), Vector3(0.042, 0.011, 0.15), Color("9aa6b2") if k % 2 else Color("aab4be"), 6, 9)
				kit.sphere(Vector3(x, 0.008, 0.03), Vector3(0.042, 0.013, 0.09), Color("c4ccd4"), 6, 9)
			return kit.commit()
		kit.rod(Vector3.ZERO, Vector3(0.34 * s, 0.0, 0.03), 0.026, 0.01, 8, Color("c4ccd4"))
		for k in 7:
			var u := k / 6.0
			kit.push(Transform3D(Basis(Vector3.UP, s * (0.12 + u * 0.95)), Vector3((0.02 + u * 0.3) * s, -0.004, 0.0)))
			kit.sphere(Vector3(0, 0, 0.12), Vector3(0.036, 0.01, 0.15), Color("9aa6b2"), 6, 9)
			kit.sphere(Vector3(0, 0.001, 0.22), Vector3(0.031, 0.0105, 0.075), Color("22242a"), 6, 9)
			kit.sphere(Vector3(0, 0.004, 0.275), Vector3(0.013, 0.009, 0.013), Color("ffffff"), 5, 7)
			kit.pop()
		return kit.commit())


static func _lower_beak() -> Mesh:
	return NatureModels.cached("game_gull_jaw", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		kit.rod(Vector3.ZERO, Vector3(0, -0.012, -0.13), 0.026, 0.01, 8, Color("f0b01e"))
		kit.sphere(Vector3(0, -0.022, -0.1), Vector3(0.012, 0.012, 0.018), Color("e23a2a"), 6, 8)
		return kit.commit())


static func _feet() -> Mesh:
	return NatureModels.cached("game_gull_feet", func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		var pink := Color("f0a08a")
		for s: float in [-1.0, 1.0]:
			kit.rod(Vector3(0.05 * s, 0.02, 0), Vector3(0.055 * s, -0.15, 0.02), 0.013, 0.01, 7, pink)
			for k in 3:
				kit.rod(Vector3(0.055 * s, -0.15, 0.02), Vector3((0.055 + (k - 1) * 0.035) * s, -0.16, -0.06), 0.01, 0.007, 6, pink)
		return kit.commit())
