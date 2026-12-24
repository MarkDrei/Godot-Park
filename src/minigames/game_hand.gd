class_name GameHand
extends Node3D
## The player's right hand before the camera with something to throw in it (axe, ball, dart, ring): it waits, draws
## back (`back`), throws (throw_it) and comes up again with the next one (take). It keeps its size on the
## screen whatever the lens, and stays in the lower right corner, away from what is aimed at.

const HOME := Vector3(0.36, -0.33, -0.86)
const SWING := 0.2                # seconds a throw takes

var held: Node3D                  # what it holds, at the fist's grip
var back := 0.0                   # drawn back, 0..1
var lean := Vector2.ZERO          # turns a little towards where the player aims (-1..1)
var home := HOME
var overarm := true               # swings from above (axe, ball, dart) or flat from the side (ring)
var _swing := 1.0                 # 0 … 1 while it throws
var _up := 0.0                    # 0 below the picture … 1 ready
var _empty := false
var _fist: MeshInstance3D
var _pivot: Node3D
var _t := 0.0


## `who`: whose skin the hand has; `thing` as it lies in a fist (the grip along +Y); it hangs on the camera.
func _init(who: Actor, thing: Mesh, at := Transform3D.IDENTITY) -> void:
	var skin: Color = HumanRig.SKIN_TONES[1]
	var sleeve := Color(0, 0, 0, 0)
	var rig := who.rig as HumanRig if who else null
	if rig:
		skin = rig._c("skin", skin)
		if rig.look.get("top", "") in ["jacket", "hoodie", "suit", "robe", "shirt", "striped", "armor"]:
			sleeve = rig._c("top_color", Color("8a8a8a"))
	_pivot = Node3D.new()
	add_child(_pivot)
	_fist = MeshInstance3D.new()
	_fist.mesh = fist(skin, sleeve)
	_fist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_fist)
	held = Node3D.new()
	held.transform = at
	_pivot.add_child(held)
	var mi := MeshInstance3D.new()
	mi.mesh = thing
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	held.add_child(mi)


## A right fist round a grip along +Y, the arm coming from the lower right behind.
static func fist(skin: Color, sleeve := Color(0, 0, 0, 0)) -> Mesh:
	return NatureModels.cached("fist_%s_%s" % [skin.to_html(), sleeve.to_html()], func() -> Mesh:
		var kit := MeshKit.new()
		kit.use("nosnow")
		kit.smooth = true
		kit.sphere(Vector3(0.022, 0.0, 0.028), Vector3(0.04, 0.05, 0.036), skin, 9, 14)
		for f in 4:
			var y := 0.036 - f * 0.024
			var pts := [Vector3(0.03, y, -0.012), Vector3(0.004, y, -0.03), Vector3(-0.022, y - 0.001, -0.022), Vector3(-0.026, y - 0.002, 0.006)]
			for k in 3:
				kit.rod(pts[k], pts[k + 1], 0.0125, 0.012, 8, skin.darkened(0.02 * f))
				kit.sphere(pts[k + 1], Vector3(0.0125, 0.0125, 0.0125), skin.darkened(0.02 * f), 5, 8)
		kit.rod(Vector3(0.0, 0.03, 0.03), Vector3(-0.026, 0.052, 0.002), 0.014, 0.012, 8, skin)
		kit.sphere(Vector3(-0.026, 0.052, 0.002), Vector3(0.013, 0.013, 0.013), skin, 5, 8)
		var wrist := Vector3(0.05, -0.04, 0.07)
		var elbow := Vector3(0.36, -0.56, 0.6)
		kit.rod(Vector3(0.026, -0.008, 0.035), wrist, 0.034, 0.029, 12, skin)
		kit.rod(wrist, elbow, 0.029, 0.062, 14, skin)
		if sleeve.a > 0.0:
			var from := wrist.lerp(elbow, 0.12)
			kit.rod(from, elbow, 0.046, 0.078, 14, sleeve)
			kit.torus(from, 0.042, 0.008, 14, 5, sleeve.darkened(0.15))
		return kit.commit())


## Throws: the arm swings forward, the thing is gone from the hand. Returns where it leaves it (world).
func throw_it() -> Transform3D:
	_swing = 0.0
	_empty = true
	held.visible = false
	var out := held.global_transform
	return Transform3D(out.basis.orthonormalized(), out.origin)


## Comes up again with the next thing.
func take() -> void:
	_empty = false
	_up = 0.0
	held.visible = true


func _process(delta: float) -> void:
	_t += delta
	_swing = minf(_swing + delta / SWING, 1.0)
	_up = move_toward(_up, 0.0 if _empty and _swing >= 1.0 else 1.0, delta * 3.4)
	var cam := get_parent() as Camera3D
	if cam:      # as large on the screen under every lens
		scale = Vector3(1, 1, tan(deg_to_rad(31.0)) / tan(deg_to_rad(cam.fov * 0.5)))
	var ease_up := 1.0 - pow(1.0 - _up, 3.0)
	var sway := Vector3(sin(_t * 1.3) * 0.004, sin(_t * 2.1) * 0.005, 0)
	var through := sin(_swing * PI) if _swing < 1.0 else 0.0
	var p := home + sway + Vector3(lean.x * 0.05, lean.y * 0.03, 0) + Vector3(0, -0.45 * (1.0 - ease_up), 0)
	var turn := Vector3.ZERO
	if overarm:
		p += Vector3(0.02, 0.13, 0.2) * back + Vector3(-0.14, 0.1, -0.22) * through
		turn = Vector3(0.75 * back - 0.6 * through, 0.1 * through, 0.0)
	else:
		p += Vector3(-0.1, 0.02, 0.16) * back + Vector3(-0.1, 0.1, -0.36) * through
		turn = Vector3(-0.35 * through, -0.5 * back + 0.5 * through, 0.0)
	_pivot.transform = Transform3D(Basis.from_euler(turn), p)
