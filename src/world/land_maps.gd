class_name LandMaps
extends RefCounted
## What the shaders know about the land: textures over the whole grid of ParkMap (one texel per
## square metre), filled per area when it is built.
##  height_map  the heights (grass and flowers stand on them, water knows how deep it is)
##  land_map    R how high grass grows (0 on paths, plazas, sand, under obstacles; short along the
##              ways), G shade of the tree crowns above, B closeness of walls and things (soft dark corners), A the hue of
##              the leaves that fall there (0 yellow birch .. 1 red cherry, whose petals fall in spring)
##  lamp_map    the light of all lamps and fires at night: R how bright, G how high they hang (/ 32 m)

## Leaf hue per tree (A) and the crown's radius at scale 1.
const CROWNS := {
	"birch": [0.1, 2.0], "willow": [0.15, 4.0], "chestnut": [0.35, 4.2], "apple": [0.4, 2.2], "oak": [0.5, 4.0],
	"maple": [0.7, 3.0], "cherry": [1.0, 3.0], "fir": [0.5, 2.6], "pine": [0.5, 2.6],
}

const SHORT := 70

static var current: LandMaps

var _land := PackedByteArray()
var _mown := {}                      # cell index -> true: grass kept short (mow)
const PATCH := 16                    # metres
var _lawns := {}                     # patch of land -> whether grass grows somewhere in it (lawn_near)
var _lamps := PackedByteArray()
var _height_tex: ImageTexture
var _lamp_tex: ImageTexture
var _land_tex: ImageTexture


func _init() -> void:
	current = self
	_land.resize(ParkMap.W * ParkMap.H * 4)
	_lamps.resize(ParkMap.W * ParkMap.H * 2)


## The crown of a tree at p: shade and fallen leaves on the ground. Call before refresh().
func add_crown(kind: String, p: Vector2, scale := 1.0) -> void:
	var c: Array = CROWNS.get(kind, CROWNS["oak"])
	var r: float = c[1] * scale * 1.2
	var evergreen := kind in ["fir", "pine"]
	var x0 := maxi(0, floori(p.x - r - ParkMap.ORIGIN.x))
	var x1 := mini(ParkMap.W - 1, ceili(p.x + r - ParkMap.ORIGIN.x))
	var z0 := maxi(0, floori(p.y - r - ParkMap.ORIGIN.y))
	var z1 := mini(ParkMap.H - 1, ceili(p.y + r - ParkMap.ORIGIN.y))
	var hue := int(float(c[0]) * 255.0)
	for z in range(z0, z1 + 1):
		var dz := ParkMap.ORIGIN.y + z + 0.5 - p.y
		for x in range(x0, x1 + 1):
			var dx := ParkMap.ORIGIN.x + x + 0.5 - p.x
			var d := sqrt(dx * dx + dz * dz) / r
			if d >= 1.0:
				continue
			var v := int((1.0 - d * d) * 255.0)
			var i := (z * ParkMap.W + x) * 4
			if v > _land[i + 1]:
				_land[i + 1] = v
				if not evergreen:
					_land[i + 3] = hue


## Draws the light pools of lamps (World.lamps, World.fires) and hands them to the shaders. Every
## surface near one is lit by it (light.gdshaderinc), without a light source of its own.
func light_up(lamps: Array[Vector3], fires: Array[Vector3]) -> void:
	_lamps.fill(0)
	var w := ParkMap.W
	for kind in 2:
		for l: Vector3 in [lamps, fires][kind]:
			var r := 4.5 + 1.25 * clampf(l.y - ParkMap.current.height_at(l.x, l.z), 2.0, 6.0) if kind == 0 else 10.0   # high lamps reach further
			var x0 := maxi(0, floori(l.x - r - ParkMap.ORIGIN.x))
			var x1 := mini(w - 1, ceili(l.x + r - ParkMap.ORIGIN.x))
			var z0 := maxi(0, floori(l.z - r - ParkMap.ORIGIN.y))
			var z1 := mini(ParkMap.H - 1, ceili(l.z + r - ParkMap.ORIGIN.y))
			var high := clampi(int((l.y + 1.0) / 32.0 * 255.0), 0, 255)
			for z in range(z0, z1 + 1):
				var dz := ParkMap.ORIGIN.y + z + 0.5 - l.z
				for x in range(x0, x1 + 1):
					var dx := ParkMap.ORIGIN.x + x + 0.5 - l.x
					var k := 1.0 - sqrt(dx * dx + dz * dz) / r
					if k <= 0.0:
						continue
					var i := (z * w + x) * 2
					var v := int(k * k * (3.0 - 2.0 * k) * (200.0 if kind == 0 else 255.0))
					_lamps[i] = mini(255, _lamps[i] + v)
					_lamps[i + 1] = maxi(_lamps[i + 1], high)
	var img := Image.create_from_data(w, ParkMap.H, false, Image.FORMAT_RG8, _lamps)
	if _lamp_tex == null:
		_lamp_tex = ImageTexture.create_from_image(img)
		RenderingServer.global_shader_parameter_set("lamp_map", _lamp_tex)
	else:
		_lamp_tex.update(img)


## How high grass grows at p, and how bright the lamps light it at night (0..1; for tests).
func grass_at(p: Vector2) -> float:
	return _land[_index(p) * 4] / 255.0


## Whether any grass grows within about `reach` metres of p.
func lawn_near(p: Vector2, reach: float) -> bool:
	var lo := (p - Vector2(reach, reach) - ParkMap.ORIGIN) / PATCH
	var hi := (p + Vector2(reach, reach) - ParkMap.ORIGIN) / PATCH
	for z in range(maxi(floori(lo.y), 0), mini(floori(hi.y), (ParkMap.H - 1) / PATCH) + 1):
		for x in range(maxi(floori(lo.x), 0), mini(floori(hi.x), (ParkMap.W - 1) / PATCH) + 1):
			var k := Vector2i(x, z)
			if not _lawns.has(k):
				_lawns[k] = _has_lawn(k)
			if _lawns[k]:
				return true
	return false


func _has_lawn(patch: Vector2i) -> bool:
	for z in range(patch.y * PATCH, mini((patch.y + 1) * PATCH, ParkMap.H)):
		for x in range(patch.x * PATCH, mini((patch.x + 1) * PATCH, ParkMap.W)):
			if _land[(z * ParkMap.W + x) * 4] > 20:       # (the shader draws none below)
				return true
	return false


func light_at(p: Vector2) -> float:
	return _lamps[_index(p) * 2] / 255.0


static func _index(p: Vector2) -> int:
	return clampi(floori(p.y - ParkMap.ORIGIN.y), 0, ParkMap.H - 1) * ParkMap.W + clampi(floori(p.x - ParkMap.ORIGIN.x), 0, ParkMap.W - 1)


## Keeps the grass within `r` of p short, where something small lies on the ground. After
## refresh() call upload() once.
func mow(p: Vector2, r: float) -> void:
	for z in range(maxi(0, floori(p.y - r - ParkMap.ORIGIN.y)), mini(ParkMap.H - 1, floori(p.y + r - ParkMap.ORIGIN.y)) + 1):
		for x in range(maxi(0, floori(p.x - r - ParkMap.ORIGIN.x)), mini(ParkMap.W - 1, floori(p.x + r - ParkMap.ORIGIN.x)) + 1):
			var i := z * ParkMap.W + x
			_mown[i] = true
			_land[i * 4] = mini(_land[i * 4], SHORT)


## Fills the maps from ParkMap for the cells of columns x0..x1 and rows z0..z1 and hands them to
## the shaders.
func refresh(map: ParkMap, x0: int, x1: int, z0: int, z1: int) -> void:
	var ground := map.ground
	var solid := map.solid
	var dist := map.path_dist
	var w := ParkMap.W
	var grows := PackedByteArray()
	grows.resize(32)
	grows[ParkMap.Ground.GRASS] = 255
	grows[ParkMap.Ground.BANK] = 150
	var cw := x1 - x0
	_lawns.clear()
	var near := PackedByteArray()
	near.resize(cw * (z1 - z0))
	for z in range(z0, z1):
		var row := z * w
		for x in range(x0, x1):
			var i := row + x
			var g := grows[ground[i]]
			if g > 0 and dist[i] < 7.0:   # mown short along the ways
				g = 0 if dist[i] < 0.15 else int(g * (0.3 + 0.1 * dist[i]))
			if solid[i] != 0:
				near[(z - z0) * cw + x - x0] = 255
				g = 0
			_land[i * 4] = g
	# Soft dark corners: the cells taken by things, blurred by scaling down and up again.
	var blur := Image.create_from_data(cw, z1 - z0, false, Image.FORMAT_L8, near)
	blur.resize(cw / 2, (z1 - z0) / 2, Image.INTERPOLATE_BILINEAR)
	blur.resize(cw, z1 - z0, Image.INTERPOLATE_CUBIC)
	var soft := blur.get_data()
	for z in range(z0, z1):
		for x in range(x0, x1):
			_land[(z * w + x) * 4 + 2] = soft[(z - z0) * cw + x - x0]
	for i: int in _mown:
		_land[i * 4] = mini(_land[i * 4], SHORT)
	var heights := Image.create_from_data(w + 1, ParkMap.H + 1, false, Image.FORMAT_RF, map.heights.to_byte_array())
	heights.convert(Image.FORMAT_RH)
	if _height_tex == null:
		_height_tex = ImageTexture.create_from_image(heights)
		RenderingServer.global_shader_parameter_set("height_map", _height_tex)
	else:
		_height_tex.update(heights)
	upload()


## Hands the land map to the shaders.
func upload() -> void:
	var land := Image.create_from_data(ParkMap.W, ParkMap.H, false, Image.FORMAT_RGBA8, _land)
	if _land_tex == null:
		_land_tex = ImageTexture.create_from_image(land)
		RenderingServer.global_shader_parameter_set("land_map", _land_tex)
	else:
		_land_tex.update(land)
