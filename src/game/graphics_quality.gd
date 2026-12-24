class_name GraphicsQuality
extends Node
## The graphics level (setting "Grafik"): low for slow phones, medium for phones, high for PCs.
## With "auto" it starts with a guess for the device and then watches the frame rate, on the title
## screen and while playing: a device that can't keep up gets a coarser 3D picture first, then a
## lower level; one with room to spare goes up again, but not back to what was too much for it
## (each start tries one step more: perhaps it was only hot). Where less does not help, because the
## browser caps the frames or the processor is the brake, the picture stays as it was.
## What it found is kept in the settings, so the next start begins there.
##
## What the levels switch: EnvironmentController.set_quality (shadows, glow, mirrors in the water,
## how much falls and flies), TreeField, GrassField, the shaders (grade.w) and below.

const LEVELS := ["low", "medium", "high"]
## At most this many lines of the 3D picture (the interface stays sharp): phones have far more
## pixels than their GPU can shade.
const LINES := {"low": 576.0, "medium": 800.0, "high": 1440.0}
## Frames per second below which it steps down (a phone saving battery draws 30, that is fine), and
## seconds it watches before deciding.
const TOO_SLOW := {"phone": 27.0, "pc": 43.0}
const WATCH := 4.0
## Steps of the picture's size within a level.
const SCALES := [1.0, 0.85, 0.7]

var game: Game
var level := "high"
var step := 0                 # index in SCALES
var _time := 0.0
var _frames := 0
var _good := 0                # quiet windows in a row
var _settle := 3.0            # seconds not counted after a change (shaders compile, meshes load)
## The lowest level and step that proved too slow (as a number, _rank); not tried again.
var _ceiling := 99
## Where the way down began, and the frame rate there (0: not on the way down).
var _from_rank := 0
var _from_fps := 0.0
var _gave_up := false         # less did not help: leaves the picture alone until the next start
var _hitches := 0             # very long frames in a row


static func is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func setup(g: Game) -> void:
	game = g
	name = "GraphicsQuality"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(_resolution)


## Applies the setting: a fixed level, or the one found for this device.
func apply() -> void:
	var wish: String = GameState.settings.get("quality", "auto")
	step = 0
	if wish == "auto":
		_ceiling = int(GameState.settings.get("auto_ceiling", 99)) + 1
		var found := int(GameState.settings.get("auto_rank", -1))
		_set_rank(found if found >= 0 else _rank("medium" if is_phone() else "high", 0))
	else:
		level = wish
	_switch()


## Levels and steps in one row: 0 is the least (low, coarsest picture).
func _rank(l: String, s: int) -> int:
	return LEVELS.find(l) * SCALES.size() + SCALES.size() - 1 - s


func _set_rank(r: int) -> void:
	r = clampi(r, 0, _rank("medium" if is_phone() else "high", 0))
	level = LEVELS[r / SCALES.size()]
	step = SCALES.size() - 1 - r % SCALES.size()


func _switch() -> void:
	_time = 0.0
	_frames = 0
	_good = 0
	_settle = 3.0
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X if level == "high" else (Viewport.MSAA_2X if level == "medium" and not is_phone() else Viewport.MSAA_DISABLED)
	_resolution()
	game.world.env.set_quality(level)
	if game.camera:
		game.camera.far = 400.0 if level == "low" else 900.0
		game.camera.sensitivity = GameState.settings.get("camera_sensitivity", 1.0)


func _resolution() -> void:
	var size := get_window().size
	var lines := float(mini(size.x, size.y))
	get_viewport().scaling_3d_scale = clampf(LINES[level] / maxf(lines, 1.0), 0.3, 1.0) * SCALES[step]


## Only for players: a test or a screenshot keeps the level it started with.
func _watches() -> bool:
	return GameState.settings.get("quality", "auto") == "auto" and not _gave_up and DisplayServer.get_name() != "headless" \
		and game.dev.gallery == "" and game.dev.scenario == "" and game.dev.cam.is_empty() and not game.dev.freeze_time and not game.dev.autotest


func _process(delta: float) -> void:
	if not _watches():
		return
	# Only what the player sees moving counts: not the loading screen, a menu, another tab.
	if get_tree().paused or game.world.loading() or game.world.switching or UI.is_loading() or not get_window().has_focus():
		_settle = maxf(_settle, 1.0)
		return
	if _settle > 0.0:
		_settle -= minf(delta, 0.1)
		return
	if delta > 0.3:
		_hitches += 1
		if _hitches >= 6:   # one hitch says nothing about the frame rate, one after the other does
			_hitches = 0
			judge(1.0 / delta)
		return
	_hitches = 0
	_time += delta
	_frames += 1
	if _time < WATCH:
		return
	var fps := _frames / _time
	_time = 0.0
	_frames = 0
	judge(fps)


## Decides after a window with `fps` frames per second.
func judge(fps: float) -> void:
	var rank := _rank(level, step)
	if fps < float(TOO_SLOW["phone" if is_phone() else "pc"]):
		if _from_fps == 0.0:
			_from_rank = rank
			_from_fps = fps
		elif _from_rank - rank >= SCALES.size() and fps < _from_fps * 1.1:
			_gave_up = true   # a whole level less and hardly faster
			_ceiling = 99
			_go(_from_rank)
			return
		if rank > 0:
			_ceiling = rank
			_go(rank - 1)
		return
	_from_fps = 0.0
	_good = _good + 1 if fps > 55.0 else 0
	var top := _rank("medium" if is_phone() else "high", 0)
	if _good >= 3 and rank < top and rank + 1 < _ceiling:
		_go(rank + 1)


func _go(rank: int) -> void:
	_set_rank(rank)
	GameState.settings["auto_rank"] = rank
	GameState.settings["auto_ceiling"] = _ceiling
	GameState.save_settings()
	_switch()
	print("BANKFREI graphics: %s, picture %d %%" % [level, int(SCALES[step] * 100)])
