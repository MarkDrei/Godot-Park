class_name EnvironmentController
extends Node3D
## Sun, moon, sky, haze, weather particles, seasons and the night-time lamp light pool.
## Drives the global shader parameters every frame (light and air: src/shaders/air.gdshaderinc).

const SKY_SHADER := preload("res://src/shaders/sky.gdshader")
const LIGHT_POOL := 6

## The light by the height of the sun over the horizon (degrees), blended in between. Colours as
## seen on a screen, each with its strength: the sun, light from the sky, light from the ground;
## then the haze at the horizon, the zenith, and the glow round the sun with its strength.
const LIGHT := [
	[-18.0, "000000", 0.0, "5f79c0", 0.30, "34406a", 0.2, "22315a", "071030", "000000", 0.0],
	[-9.0, "000000", 0.0, "6a7cbc", 0.36, "424a6c", 0.25, "42507e", "0f1c4a", "8a4a58", 0.25],
	[-2.5, "ff7a3c", 0.0, "8c86b0", 0.42, "6a5a62", 0.3, "b08a94", "2a4588", "ff7a3c", 0.7],
	[2.0, "ff8440", 0.75, "9a92b4", 0.46, "86695c", 0.36, "eab088", "3c62a8", "ff8a3a", 0.8],
	[9.0, "ffae66", 1.25, "a0a8c8", 0.5, "98805c", 0.4, "f0cfa4", "3f74c0", "ffae5c", 0.55],
	[20.0, "ffdcae", 1.5, "a4b8de", 0.52, "94906a", 0.42, "d0e0ea", "3a7ad4", "ffe0a8", 0.3],
	[45.0, "fff1da", 1.55, "a8c0ea", 0.52, "94986c", 0.42, "bfd9f0", "2f74d8", "fff0cc", 0.2],
	[70.0, "fff6e6", 1.6, "acc4ee", 0.52, "98a070", 0.42, "b8d6f0", "2a70da", "fff4d8", 0.18],
]
## The middle of the day (hour), half the length of a day and the height of the noon sun
## (degrees): in the middle of spring and autumn, and how much summer adds and winter takes.
const NOON := 12.8
const HALF_DAY := [6.9, 1.3]
const NOON_SUN := [42.0, 18.0]

var world: World
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var drift: Drift                     # rain, snow, leaves, petals, fireflies … round the camera
var lamp_lights: Array[OmniLight3D] = []
var follow_target: Node3D            # camera; the lamp lights follow it
var grass: GrassField
var blobs: BlobShadows
var halos: LampHalos
var sky_life: SkyLife

# Smoothed weather state.
var _wet := 0.0
var _snow := 0.0
var _wet_now := 0.0      # how hard it rains and snows right now (the ground stays wet longer)
var _snow_now := 0.0
var _cloud := 0.3
var _fog := 0.0
var _storm_timer := 5.0
var _flash := 0.0
var _lamp_timer := 0.0
var quality := "high"
## 0 by day, 1 at night: follows the sun, so winter evenings are dark earlier (Clock.daylight,
## which the game's rules use, does not know the season).
var night := 0.0


func setup(w: World) -> void:
	world = w
	name = "Environment"
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	# Tone curve and haze are the shaders' own (air.gdshaderinc); the ambient colour is for the
	# few plain materials (signs, markers).
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.96
	env.glow_hdr_scale = 0.35
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.4
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.2
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_blur = 1.0
	sun.shadow_normal_bias = 2.0
	sun.light_specular = 1.0   # (for the few things with a plain material)
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.shadow_enabled = false
	moon.light_specular = 0.5
	add_child(moon)

	drift = Drift.new()
	add_child(drift)
	halos = LampHalos.new()
	add_child(halos)
	sky_life = SkyLife.new()
	add_child(sky_life)
	relight()
	world.area_loaded.connect(func(_id: String) -> void: relight())
	blobs = BlobShadows.new()
	add_child(blobs)
	blobs.setup(w)
	grass = GrassField.new()
	grass.name = "Grass"
	add_child(grass)
	for i in LIGHT_POOL:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.55)
		l.omni_range = 11.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		lamp_lights.append(l)
	Clock.season_changed.connect(_on_season_changed)
	_on_season_changed(Clock.season)
	settle()


## The lamps' light pools and halos, again when an area brought new lamps.
func relight() -> void:
	world.land.light_up(world.lamps, world.fires)
	halos.rebuild(world.lamps, world.fires)


## low: no shadows, no extras; medium: phones; high: PCs (sharper shadows, glow, soft contact
## shadows in corners).
func set_quality(q: String) -> void:
	quality = q
	_step_wait = 0.0
	sun.shadow_enabled = q != "low"
	sun.directional_shadow_max_distance = 45.0 if q == "medium" else 80.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if q == "high" else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q == "high"
		else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	grass.set_quality(q)
	Materials.set_mirrors(q == "high")
	TreeField.near_radius = {"low": 26.0, "medium": 34.0}.get(q, 60.0)
	TreeField.full = q != "low"
	RenderingServer.global_shader_parameter_set("now", Vector4(year(), _wind, TreeField.near_radius, _snow))
	env.glow_enabled = q == "high"
	env.ssao_enabled = q == "high"
	blobs.visible = q == "low"
	drift.set_share({"low": 0.35, "medium": 0.6}.get(q, 1.0))


func _process(delta: float) -> void:
	var h := Clock.hour()
	var w := Clock.weather
	# --- Weather targets ---
	var rain_target := 1.0 if Clock.is_raining() else 0.0
	var snow_falling := w == Clock.Weather.SNOW
	var cloud_target: float = {Clock.Weather.SUNNY: 0.25, Clock.Weather.CLOUDY: 0.62, Clock.Weather.RAIN: 0.85,
		Clock.Weather.FOG: 0.5, Clock.Weather.SNOW: 0.8, Clock.Weather.STORM: 0.95}[w]
	var fog_target := 1.0 if w == Clock.Weather.FOG else (0.35 if rain_target > 0.0 or snow_falling else 0.0)
	_cloud = move_toward(_cloud, cloud_target, delta * 0.05)
	_fog = move_toward(_fog, fog_target, delta * 0.1)
	_wet = move_toward(_wet, rain_target, delta * (0.03 if rain_target > _wet else 0.006))
	_wet_now = move_toward(_wet_now, rain_target, delta * 0.25)
	_snow_now = move_toward(_snow_now, 1.0 if snow_falling else 0.0, delta * 0.2)
	var winter := Clock.season == Clock.Season.WINTER
	if winter:
		_snow = move_toward(_snow, 1.0 if snow_falling else 0.7, delta * 0.01)
	else:
		_snow = move_toward(_snow, 0.0, delta * 0.05)
	# The light and what falls and flies change slowly: a few times a second (flashes and time that
	# races: at once).
	_step_wait -= delta
	var racing := absf(h - _step_hour) > 0.012
	if _step_wait <= 0.0 or _flash > 0.0 or racing:
		_step_wait = 0.2
		_step_hour = h
		_update_light(h)
		_update_air(w, rain_target, snow_falling)
	var at := world.focus
	var player: Actor = UI.game.player.actor if UI.game and UI.game.player else null
	RenderingServer.global_shader_parameter_set("walker", Vector4(at.x, at.y, at.z, player.rig.height if player else 1.7))
	sky_life.update(delta, _calm and night < 0.35 and w != Clock.Weather.FOG and _cloud < 0.75, world.focus, _wind)
	# --- Storm lightning ---
	_flash = maxf(0.0, _flash - delta * 3.0)
	if w == Clock.Weather.STORM:
		_storm_timer -= delta
		if _storm_timer <= 0.0:
			_storm_timer = randf_range(6.0, 16.0)
			_flash = 1.0
			Sound.play("thunder", null, -4.0)
	# --- Lamp light pool (fires flicker) ---
	if night > 0.35:
		for i in lamp_lights.size():
			var l := lamp_lights[i]
			if l.visible and l.get_meta("fire", false):
				var beat := Time.get_ticks_msec() * 0.001 + i * 7.0
				l.light_energy = 1.7 * clampf((night - 0.35) * 3.0, 0.0, 1.0) * (0.86 + 0.09 * sin(beat * 9.0) + 0.07 * sin(beat * 23.0 + 1.3))
	_lamp_timer -= delta
	if _lamp_timer <= 0.0:
		_lamp_timer = 0.5
		_update_lamps(night)


var _step_wait := 0.0
var _step_hour := -1.0
var _next_step := 0           # the frame from which on the next season may be prepared further
var _wind := 0.3
var _calm := true


## The wind, the ice and how much falls and flies round the camera.
func _update_air(w: int, rain_target: float, snow_falling: bool) -> void:
	_wind = {Clock.Weather.SUNNY: 0.3, Clock.Weather.CLOUDY: 0.6, Clock.Weather.RAIN: 0.9, Clock.Weather.FOG: 0.15,
		Clock.Weather.SNOW: 0.5, Clock.Weather.STORM: 1.8}[w]
	RenderingServer.global_shader_parameter_set("wind_strength", _wind)
	_freeze()
	var t := Clock.season_progress()
	if t > 0.6 and Engine.get_process_frames() > _next_step:
		_next_step = Engine.get_process_frames() + 90
		world.seasons.prepare((Clock.season + 1) % 4)
	var calm := rain_target == 0.0 and not snow_falling
	_calm = calm
	drift.set_amount("rain", _wet_now * (1.0 if w == Clock.Weather.STORM else 0.7))
	drift.set_amount("splash", _wet_now)
	drift.set_amount("snow", _snow_now)
	drift.set_amount("leaves", 0.0 if snow_falling else {Clock.Season.AUTUMN: 0.25 + 0.75 * smoothstep(0.1, 0.6, t), Clock.Season.WINTER: 0.12 * smoothstep(0.3, 0.0, t)}.get(Clock.season, 0.0))
	drift.set_amount("petals", smoothstep(0.75, 0.45, t) if Clock.season == Clock.Season.SPRING and not snow_falling else 0.0)
	var warm := Clock.season in [Clock.Season.SPRING, Clock.Season.SUMMER]
	drift.set_amount("pollen", (1.0 - night) * (1.0 - smoothstep(0.4, 0.8, _cloud)) if warm and calm else 0.0)
	drift.set_amount("butterflies", smoothstep(0.35, 0.0, night) * (1.0 - smoothstep(0.5, 0.8, _cloud)) * (1.0 if Clock.season == Clock.Season.SUMMER else 0.55) if warm and calm else 0.0)
	drift.set_amount("fireflies", smoothstep(0.55, 0.9, night) if Clock.season == Clock.Season.SUMMER and calm else 0.0)
	drift.set_amount("birds", smoothstep(0.5, 0.1, night) if calm and w != Clock.Weather.FOG and quality != "low" else 0.0)
	halos.visible = night > 0.12


## Direction to the sun at hour `h`: up in the east, over the south, down in the west; summer days
## are longer and the sun stands higher.
func sun_direction(h: float) -> Vector3:
	var summer := cos((year() - 1.5) * PI / 2.0)   # 1 in midsummer, -1 in midwinter
	var half := HALF_DAY[0] + HALF_DAY[1] * summer as float
	var noon := deg_to_rad(NOON_SUN[0] + NOON_SUN[1] * summer)
	var t := fposmod(h - NOON + 12.0, 24.0) - 12.0
	var a := t / half * PI / 2.0 if absf(t) <= half else signf(t) * (PI / 2.0 + (absf(t) - half) / (12.0 - half) * PI / 2.0)
	return Vector3(-sin(a), cos(a) * sin(noon), cos(a) * cos(noon)).normalized()


## The season (spring 0) plus its progress, 0..4.
func year() -> float:
	return Clock.season + Clock.season_progress()


## The row of LIGHT for a sun `height` degrees over the horizon: linear colours times strength.
static func light_at(height: float) -> Array[Color]:
	var i := 0
	while i < LIGHT.size() - 2 and height > LIGHT[i + 1][0]:
		i += 1
	var a: Array = LIGHT[i]
	var b: Array = LIGHT[i + 1]
	var t := clampf((height - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var out: Array[Color] = []
	for k: Array in [[1, 2], [3, 4], [5, 6], [7, -1], [8, -1], [9, 10]]:
		var ca := Color(a[k[0]] as String).srgb_to_linear() * (float(a[k[1]]) if k[1] > 0 else 1.0)
		var cb := Color(b[k[0]] as String).srgb_to_linear() * (float(b[k[1]]) if k[1] > 0 else 1.0)
		out.append(ca.lerp(cb, t))
	return out


func _update_light(h: float) -> void:
	var to_sun := sun_direction(h)
	var height := rad_to_deg(asin(to_sun.y))
	var c := light_at(height)
	var sun_c := c[0]
	var sky_c := c[1]
	var ground_c := c[2]
	var haze_c := c[3]
	var zenith := c[4]
	var glow := c[5]
	var day := smoothstep(-9.0, 3.0, height)
	night = 1.0 - day
	# The season tints the light: golden autumn, pale winter, clear spring.
	var golden := maxf(0.0, 1.0 - absf(year() - 2.5) / 0.8) * day
	var wintry := maxf(0.0, 1.0 - minf(absf(year() - 3.5), absf(year() + 0.5)) / 0.8) * day
	sun_c = sun_c.lerp(sun_c * Color(1.06, 0.92, 0.72), golden)
	haze_c = haze_c.lerp(haze_c * Color(1.12, 1.0, 0.84), golden).lerp(haze_c * Color(1.08, 1.06, 1.04), wintry)
	zenith = zenith.lerp(zenith * Color(1.0, 1.0, 0.9), golden).lerp(zenith * Color(1.5, 1.15, 0.95), wintry)
	# Clouds: grey light from everywhere instead of the sun.
	var grey := smoothstep(0.4, 0.85, _cloud)
	var dark := 1.0 - 0.45 * smoothstep(0.85, 0.95, _cloud)
	var lum := lerpf(0.05, 1.0, day)
	sun_c = sun_c * lerpf(1.0, 0.09, grey)
	sky_c = sky_c.lerp(Color(0.46, 0.5, 0.56) * lum, grey * 0.9) * dark
	ground_c = ground_c.lerp(Color(0.29, 0.3, 0.29) * lum, grey * 0.9) * dark
	haze_c = haze_c.lerp(Color(0.56, 0.61, 0.67) * lum, grey * 0.92) * dark
	zenith = zenith.lerp(Color(0.3, 0.35, 0.42) * lum, grey * 0.95) * dark
	glow = glow * lerpf(1.0, 0.12, grey)
	# Fog swallows the sky too.
	var white := Color(0.68, 0.72, 0.76) * lum
	haze_c = haze_c.lerp(white, _fog * 0.8)
	zenith = zenith.lerp(white * 0.85, _fog * 0.75)
	if _flash > 0.0:
		var bolt := Color(0.8, 0.85, 1.0)
		sky_c = sky_c.lerp(bolt, _flash * 0.8)
		haze_c = haze_c.lerp(bolt, _flash * 0.7)
		zenith = zenith.lerp(bolt, _flash * 0.6)
	# --- The lights ---
	_point_light(sun, -to_sun)
	var power := maxf(sun_c.r, maxf(sun_c.g, sun_c.b))
	sun.light_energy = power
	if power > 0.001:
		sun.light_color = (sun_c / power).linear_to_srgb()
	sun.visible = power > 0.01 and height > 0.3
	sun.shadow_enabled = quality != "low" and power > 0.12
	var to_moon := Vector3(-to_sun.x, maxf(-to_sun.y, 0.25), to_sun.z * 0.6 + 0.35).normalized()
	_point_light(moon, -to_moon)
	moon.light_energy = 0.24 * smoothstep(-2.0, -10.0, height) * (1.0 - grey * 0.75)
	moon.visible = not sun.visible   # there is always one main light, however faint: it calls light() (light.gdshaderinc)
	# --- Sky ---
	var cloud_lit := (Color(1.05, 1.02, 0.98) * lerpf(0.02, 1.0, day)).lerp(sun_c * 0.62 + haze_c * 0.35, smoothstep(22.0, 2.0, height) * day)
	var cloud_dark := sky_c * 1.05 + haze_c * 0.18
	sky_mat.set_shader_parameter("zenith", _rgb(zenith))
	sky_mat.set_shader_parameter("cloud_lit", _rgb(cloud_lit.lerp(cloud_dark * 1.35, grey)))
	sky_mat.set_shader_parameter("cloud_dark", _rgb(cloud_dark.lerp(cloud_dark * 0.8, grey)))
	sky_mat.set_shader_parameter("sun_disc", _rgb(sun_c) * (0.7 if grey < 0.5 else 0.0))
	sky_mat.set_shader_parameter("cloud_amount", _cloud)
	sky_mat.set_shader_parameter("star_amount", smoothstep(0.55, 1.0, night) * (1.0 - grey))
	sky_mat.set_shader_parameter("moon_amount", smoothstep(0.35, 0.9, night) * (1.0 - grey))
	sky_mat.set_shader_parameter("moon_dir", to_moon)
	# After the rain, while everything is still wet and the sun is back (it stands low enough for a bow).
	sky_mat.set_shader_parameter("rainbow", smoothstep(0.25, 0.6, _wet) * (1.0 - _wet_now) * (1.0 - grey) * day * smoothstep(43.0, 34.0, height))
	env.ambient_light_color = sky_c.linear_to_srgb()
	env.ambient_light_energy = 1.0
	# --- Globals for the shaders ---
	# Mist over the ground on spring and autumn mornings.
	var misty := maxf(smoothstep(0.75, 0.2, absf(year() - 2.6)), 0.5 * smoothstep(0.5, 0.1, absf(year() - 0.3)))
	var mist := misty * smoothstep(14.0, 4.0, height) * smoothstep(-9.0, 0.0, height) * (1.0 if h < 12.0 else 0.25) * 0.006 + _fog * 0.012
	var set_param := RenderingServer.global_shader_parameter_set
	set_param.call("night_amount", night)
	set_param.call("wetness", _wet)
	set_param.call("snow_amount", _snow)
	set_param.call("year", year())
	set_param.call("now", Vector4(year(), _wind, TreeField.near_radius, _snow))
	set_param.call("sky_light", _vec4(sky_c, 0.0))
	set_param.call("bounce_light", _vec4(ground_c, 0.0))
	set_param.call("haze", _vec4(haze_c, 0.0021 + 0.0035 * _fog + 0.0006 * grey))
	set_param.call("haze_sun", _vec4(glow, mist))
	set_param.call("sun_dir", Vector4(to_sun.x, to_sun.y, to_sun.z, 1.0 if sun.visible and sun.shadow_enabled else 0.0))
	var main := to_sun if sun.visible else to_moon
	set_param.call("main_dir", Vector4(main.x, main.y, main.z, 0.0))
	set_param.call("main_light", _vec4(sun_c if sun.visible else moon.light_color.srgb_to_linear() * moon.light_energy, 0.0))
	var level := 2.0 if quality == "high" else (1.0 if quality == "medium" else 0.0)
	set_param.call("grade", Vector4(lerpf(1.0, 1.25, night), 1.08, 0.42 * (1.0 - grey) * day, level))


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _vec4(c: Color, w: float) -> Vector4:
	return Vector4(c.r, c.g, c.b, w)


func _point_light(light: DirectionalLight3D, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD
	light.global_transform = Transform3D(Basis.looking_at(dir, up), Vector3.ZERO)


func _update_lamps(night: float) -> void:
	var active := night > 0.35 and quality != "low"
	if not active or follow_target == null:
		for l in lamp_lights:
			l.visible = false
		return
	var c := follow_target.global_position
	var sorted := world.lamps.duplicate()
	sorted.append_array(world.fires)
	sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(c) < b.distance_squared_to(c))
	var count := LIGHT_POOL if quality == "high" else 3
	for i in lamp_lights.size():
		var l := lamp_lights[i]
		if i < mini(count, sorted.size()):
			var fire := world.fires.has(sorted[i])
			l.visible = true
			l.set_meta("fire", fire)
			l.global_position = sorted[i] - Vector3(0, 0.0 if fire else 0.3, 0)
			l.light_color = Color(1.0, 0.6, 0.28) if fire else Color(1.0, 0.82, 0.55)
			l.omni_range = 13.0 if fire else 11.0
			l.light_energy = (1.7 if fire else 1.1) * clampf((night - 0.35) * 3.0, 0.0, 1.0)
		else:
			l.visible = false


# --- Seasons ---------------------------------------------------------------------

## Jump weather state to its target (after loading or when forcing a season).
func settle() -> void:
	_step_wait = 0.0
	_snow = 0.75 if Clock.season == Clock.Season.WINTER else 0.0
	_wet = 1.0 if Clock.is_raining() else 0.0
	_wet_now = _wet
	_snow_now = 1.0 if Clock.weather == Clock.Weather.SNOW else 0.0
	_cloud = {Clock.Weather.SUNNY: 0.25, Clock.Weather.CLOUDY: 0.62, Clock.Weather.RAIN: 0.85,
		Clock.Weather.FOG: 0.5, Clock.Weather.SNOW: 0.8, Clock.Weather.STORM: 0.95}[Clock.weather]
	_fog = 1.0 if Clock.weather == Clock.Weather.FOG else (0.35 if Clock.is_raining() or Clock.weather == Clock.Weather.SNOW else 0.0)


func _on_season_changed(season: int) -> void:
	GameState.add_to_set("seasons", str(season))
	world.seasons.make(season)
	for s in 4:
		for n in get_tree().get_nodes_in_group("season_%d" % s):
			(n as Node3D).visible = s == season


## The pond is frozen in winter (`ice_amount` in the water shaders, `world.ice` for the game).
func _freeze() -> void:
	var t := Clock.season_progress()
	var ice := smoothstep(0.1, 0.35, t) * (1.0 - smoothstep(0.8, 1.0, t)) if Clock.season == Clock.Season.WINTER else 0.0
	RenderingServer.global_shader_parameter_set("ice_amount", ice)
	world.ice = ice
