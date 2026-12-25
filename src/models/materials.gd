class_name Materials
extends RefCounted
## Shared materials, keyed by MeshKit surface name.

const SOLID := preload("res://src/shaders/solid.gdshader")
const PLANT := preload("res://src/shaders/plant.gdshader")
const PLANT_NEAR := preload("res://src/shaders/plant_near.gdshader")
const PLANT_FAR := preload("res://src/shaders/plant_far.gdshader")
const WILD_FLOWERS := preload("res://src/shaders/wild_flowers.gdshader")
const GROUND := preload("res://src/shaders/ground.gdshader")
const GLOW := preload("res://src/shaders/glow.gdshader")
const WATER := preload("res://src/shaders/water.gdshader")
const WATER_MIRROR := preload("res://src/shaders/water_mirror.gdshader")
const SURFACE := preload("res://src/shaders/surface.gdshader")
const WINDOW := preload("res://src/shaders/window.gdshader")
const ROOF := preload("res://src/shaders/roof.gdshader")
const ROCK := preload("res://src/shaders/rock.gdshader")
const FLAME := preload("res://src/shaders/flame.gdshader")
const FAIR := preload("res://src/shaders/fair.gdshader")
const FAIR_LIGHTS := preload("res://src/shaders/fair_lights.gdshader")
const CAR := preload("res://src/shaders/car.gdshader")
const CHARACTER := preload("res://src/shaders/character.gdshader")
const SEA := preload("res://src/shaders/sea.gdshader")
const SEA_MIRROR := preload("res://src/shaders/sea_mirror.gdshader")
const SURF := preload("res://src/shaders/surf.gdshader")
const MARK := preload("res://src/shaders/mark.gdshader")
const CHIPS := preload("res://src/shaders/chips.gdshader")
const PUFF := preload("res://src/shaders/puff.gdshader")
const RIPPLE := preload("res://src/shaders/ripple.gdshader")
const TRAIL := preload("res://src/shaders/trail.gdshader")
const CROWD := preload("res://src/shaders/crowd.gdshader")
const HAUNTED := preload("res://src/shaders/haunted.gdshader")
## Surface patterns of the surface shader (paths, curbs, bridges).
const PATTERNS := ["paved", "gravel", "earth", "curb", "planks", "cobbles", "masonry", "rings", "bark", "asphalt"]
## Finishes of the fair shader (booths, rides): painted boards, canvas (flutters where the vertex
## alpha is below 1) and lacquer (metal where the vertex alpha is 0) with a sky reflection.
const FAIR_FINISHES := ["boards", "canvas", "lacquer"]

## What is drawn before the rest (-) or after it (+): big surfaces that lie behind everything come
## last, so nothing is worked out that something in front covers (the phones' GPUs notice).
const ORDER := {"character": -8, "fur": -8, "car": -7, "fair": -6, "solid": -5, "plant_near": -3, "plant": -2, "wildflower": 1,
	"rock": 2, "roof": 2, "window": 2, "facade": 3, "plant_far": 4, "masonry": 5, "cobbles": 6, "paved": 7, "rings": 7, "gravel": 7,
	"earth": 7, "curb": 7, "asphalt": 8, "ground": 10}

static var _cache := {}
## High quality: water mirrors what stands around it (set_mirrors).
static var _mirrors := false


## Switches the water between the plain and the mirroring shaders.
static func set_mirrors(on: bool) -> void:
	_mirrors = on
	(get_material("water") as ShaderMaterial).shader = WATER_MIRROR if on else WATER
	(get_material("sea") as ShaderMaterial).shader = SEA_MIRROR if on else SEA


static func get_material(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var mat: Material
	match name:
		"solid":
			mat = _shader(SOLID)
		"snow":
			mat = _shader(SOLID, {"all_snow": true})
		"nosnow":
			mat = _shader(SOLID, {"snow_factor": 0.0})
		"plant":
			mat = _shader(PLANT)
		"plant_near":     # trees round the camera (TreeField)
			mat = _shader(PLANT_NEAR)
		"plant_far":      # … and further away
			mat = _shader(PLANT_FAR)
		"wildflower":
			mat = _shader(WILD_FLOWERS, {"placed": true, "flowers_tex": preload("res://assets/textures/flowers.png")})
		"ground":
			mat = _shader(GROUND)
		"window":
			mat = _shader(WINDOW)
		"facade":
			mat = _shader(WINDOW, {"facade": true})
		"rock":
			mat = _shader(ROCK)
		"flame":
			mat = _shader(FLAME)
		"roof":
			mat = _shader(ROOF)
		"glow":
			mat = _shader(GLOW)
		"haunted":
			mat = _shader(HAUNTED)
		"water":
			mat = _shader(WATER)
		"sea":
			mat = _shader(SEA)
		"surf":
			mat = _shader(SURF)
		"bulbs":
			mat = _shader(FAIR_LIGHTS)
		"car":
			mat = _shader(CAR)
		"character":
			mat = _shader(CHARACTER)
		"fur":
			mat = _shader(CHARACTER, {"fur": 1.0})
		"unshaded":
			mat = _shader(MARK)
		"shape":          # only casts shadows (StaticBatch)
			mat = StandardMaterial3D.new()
		"chips":
			mat = _shader(CHIPS)
		"confetti":
			mat = _shader(CHIPS, {"spin": 16.0, "shine": 1.0})
		"puff":
			mat = _shader(PUFF)
		"ripple":
			mat = _shader(RIPPLE)
		"trail":
			mat = _shader(TRAIL)
		"crowd":
			mat = _shader(CROWD)
		_ when name in PATTERNS:
			mat = _shader(SURFACE, {"pattern": PATTERNS.find(name)})
			if name == "asphalt":
				(mat as ShaderMaterial).set_shader_parameter("streets", _streets())
		_ when name in FAIR_FINISHES:
			mat = _shader(FAIR, {"pattern": FAIR_FINISHES.find(name)})
		_:
			push_warning("Unknown material '%s', using solid" % name)
			mat = _shader(SOLID)
	mat.render_priority = ORDER.get(name, 0)
	_cache[name] = mat
	return mat


## The town's streets for the tyre tracks in the snow (surface.gdshader).
static func _streets() -> PackedVector4Array:
	var out := PackedVector4Array()
	for s: Dictionary in CityLayout.X_STREETS:
		out.append(Vector4(s["x"], 0.0, s.get("median", 0.0), CityLayout.lanes(s)))
	for s: Dictionary in CityLayout.Z_STREETS:
		out.append(Vector4(s["z"], 1.0, 0.0, 1.0))
	out.resize(16)
	return out


static func _shader(shader: Shader, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m
