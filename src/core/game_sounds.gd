class_name GameSounds
extends RefCounted
## The sounds of the minigames, synthesised like the others (Sound._stream asks here for names it
## does not know): a drum, hooves, steel balls, tin cans, glass, an arrow in straw, a crowd …
## Each is a short recipe: struck things are a few decaying partials (metal and glass: high and
## out of tune; wood: low and short), rubbing and air are filtered noise, a crowd is many voices.

const RATE := 22050


## The samples of sound `name`, empty if it is not one of these.
static func make(name: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"whoosh": return _air(rng, 0.26, 0.05, 0.42, 0.5)
		"thunk": return _mix([_partials([[178.0, 1.0, 22.0], [262.0, 0.4, 30.0], [121.0, 0.7, 16.0]], 0.2, 0.62), _noise(rng, 0.05, 0.44, 0.35)])
		"straw": return _mix([_noise(rng, 0.16, 0.55, 0.22), _partials([[96.0, 1.0, 26.0]], 0.14, 0.6)])
		"chop": return _mix([_noise(rng, 0.09, 0.7, 0.5), _partials([[146.0, 1.0, 18.0], [318.0, 0.6, 34.0], [505.0, 0.3, 50.0]], 0.24, 0.64)])
		"clang": return _partials([[523.0, 0.8, 5.0], [1187.0, 0.9, 7.0], [1874.0, 0.6, 9.0], [2731.0, 0.5, 12.0], [3920.0, 0.3, 18.0]], 0.7, 0.42)
		"ring": return _partials([[2093.0, 1.0, 9.0], [3322.0, 0.7, 12.0], [5236.0, 0.4, 20.0]], 0.4, 0.38)
		"glass": return _partials([[2460.0, 1.0, 16.0], [4115.0, 0.7, 22.0], [6020.0, 0.3, 30.0]], 0.22, 0.4)
		"clack": return _mix([_partials([[1720.0, 1.0, 46.0], [2690.0, 0.8, 60.0], [4300.0, 0.4, 80.0]], 0.12, 0.42), _noise(rng, 0.012, 0.5, 0.9)])
		"putt": return _mix([_partials([[640.0, 1.0, 60.0], [1310.0, 0.5, 80.0]], 0.08, 0.5), _noise(rng, 0.01, 0.3, 0.8)])
		"cup": return _taps(rng, [[0.0, 520.0], [0.09, 430.0], [0.16, 470.0], [0.21, 440.0]], 0.05, 0.4)
		"crack": return _crack(rng, 7, 0.34)
		"splinter": return _crack(rng, 4, 0.16)
		"pop": return _mix([_noise(rng, 0.05, 0.66, 0.95), _partials([[140.0, 1.0, 40.0]], 0.09, 0.45)])
		"tin": return _clatter(rng, 7, 0.55, 900.0, 2600.0)
		"tin_one": return _clatter(rng, 2, 0.14, 1100.0, 2100.0)
		"drum": return _mix([_glide(104.0, 62.0, 0.42, 0.84, 7.0), _noise(rng, 0.045, 0.32, 0.3)])
		"hoof": return _mix([_partials([[92.0, 1.0, 40.0], [188.0, 0.4, 60.0]], 0.09, 0.7), _noise(rng, 0.03, 0.35, 0.25)])
		"plop": return _mix([_glide(260.0, 820.0, 0.13, 0.5, 14.0), _late(_noise(rng, 0.22, 0.3, 0.3), 0.07)])
		"skip": return _mix([_glide(700.0, 1300.0, 0.06, 0.25, 30.0), _noise(rng, 0.14, 0.4, 0.45)])
		"dice": return _louder(_clatter(rng, 11, 0.5, 700.0, 1500.0, 90.0), 1.8)
		"die": return _louder(_clatter(rng, 1, 0.06, 800.0, 1300.0, 90.0), 1.8)
		"tick": return _partials([[1450.0, 1.0, 180.0], [2600.0, 0.6, 220.0]], 0.03, 0.5)
		"boing": return _boing()
		"creak": return _louder(_creak(rng), 1.8)
		"sand": return _air(rng, 0.2, 0.3, 0.16, 0.7)
		"dig": return _mix([_air(rng, 0.22, 0.12, 0.3, 0.55), _noise(rng, 0.05, 0.3, 0.2)])
		"heave": return _voices(rng, 1, [[118.0, 96.0]], 0.34, 0.5)
		"cheer": return _crowd(rng, 1.7, 1.0)
		"aww": return _crowd(rng, 1.0, -1.0)
		"chime": return _partials([[392.0, 1.0, 5.0], [784.0, 0.5, 6.5], [1176.0, 0.25, 9.0], [2352.0, 0.12, 14.0]], 0.75, 0.42)
		"piano": return _mix([_partials([[261.6, 1.0, 3.6], [262.9, 0.55, 3.9], [523.6, 0.5, 5.2], [785.9, 0.3, 7.0], [1049.0, 0.16, 9.5], [1313.0, 0.1, 12.0], [2110.0, 0.05, 20.0]], 0.85, 0.42),
			_noise(rng, 0.012, 0.1, 0.4)])
		"foam": return _air(rng, 0.5, 0.25, 0.6, 0.35)
		"brush": return _air(rng, 0.45, 0.2, 0.12, 0.9)
		"gust": return _air(rng, 1.1, 0.4, 0.08, 0.8)
		"pour": return _taps(rng, range(14).map(func(i: int) -> Array: return [i * 0.028 + rng.randf() * 0.02, rng.randf_range(900.0, 1900.0)]), 0.03, 0.22)
		"honk": return _partials([[311.0, 1.0, 3.0], [392.0, 0.9, 3.0], [622.0, 0.4, 5.0]], 0.4, 0.3)
		"blip8": return _square(520.0, 520.0, 0.05, 0.62)
		"zap8": return _square(1500.0, 420.0, 0.11, 0.56)
		"eat8": return _mix([_square(520.0, 540.0, 0.06, 0.6), _late(_square(780.0, 800.0, 0.09, 0.6), 0.06)])
		"lose8": return _square(620.0, 120.0, 0.42, 0.6)
		"boom8": return _mix([_steps(rng, 0.34, 1.0), _square(180.0, 50.0, 0.26, 0.4)])
	return PackedFloat32Array()


# --- Recipes ---------------------------------------------------------------------------

## Something struck: [[frequency, loudness, decay per second], …].
static func _partials(list: Array, len: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var sum := 0.0
	for p: Array in list:
		sum += p[1]
	for i in out.size():
		var t := float(i) / RATE
		var v := 0.0
		for p: Array in list:
			v += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		out[i] = v / sum * vol * minf(1.0, i / 24.0) * minf(1.0, (len - t) * 60.0)
	return out


## A burst of noise that dies away; `bright` 0..1 (the low-pass).
static func _noise(rng: RandomNumberGenerator, len: float, vol: float, bright: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var y := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		y += (rng.randf_range(-1.0, 1.0) - y) * bright
		out[i] = y * exp(-k * 5.0) * vol / sqrt(bright)
	return out


## Air or something rubbing: noise that swells to its peak at `peak` (0..1) and fades.
static func _air(rng: RandomNumberGenerator, len: float, peak: float, bright: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var y := 0.0
	var z := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		var e := smoothstep(0.0, peak, k) * (1.0 - smoothstep(peak, 1.0, k))
		y += (rng.randf_range(-1.0, 1.0) - y) * bright * (0.4 + 0.6 * e)
		z += (y - z) * 0.03
		out[i] = (y - z) * e * vol / sqrt(bright)
	return out


static func _glide(f0: float, f1: float, len: float, vol: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(f0, f1, 1.0 - exp(-t * 14.0)) / RATE
		out[i] = sin(phase) * exp(-t * decay) * vol * minf(1.0, i / 20.0) * minf(1.0, (len - t) * 60.0)
	return out


## The square wave of an old games machine, sliding from f0 to f1.
static func _square(f0: float, f1: float, len: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var phase := 0.0
	for i in out.size():
		var u := float(i) / out.size()
		phase += lerpf(f0, f1, sqrt(u)) / RATE
		out[i] = (0.5 if fposmod(phase, 1.0) < 0.5 else -0.5) * vol * minf(1.0, i / 30.0) * (1.0 - u * u)
	return out


## … and its explosion: noise held for a few samples.
static func _steps(rng: RandomNumberGenerator, len: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	var now := 0.0
	for i in out.size():
		var u := float(i) / out.size()
		if i % (6 + int(u * 22.0)) == 0:
			now = rng.randf_range(-0.5, 0.5)
		out[i] = now * vol * (1.0 - u) * (1.0 - u)
	return out


static func _louder(data: PackedFloat32Array, by: float) -> PackedFloat32Array:
	for i in data.size():
		data[i] *= by
	return data


static func _mix(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p: PackedFloat32Array in parts:
		if p.size() > out.size():
			out.resize(p.size())
		for i in p.size():
			out[i] += p[i]
	return out


static func _late(data: PackedFloat32Array, secs: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(secs * RATE))
	out.append_array(data)
	return out


## Single light knocks: [[time, frequency], …].
static func _taps(rng: RandomNumberGenerator, list: Array, len: float, vol: float) -> PackedFloat32Array:
	var parts := []
	for e: Array in list:
		parts.append(_late(_partials([[e[1], 1.0, 70.0], [e[1] * 2.76, 0.4, 100.0]], len, vol * rng.randf_range(0.7, 1.0)), e[0]))
	return _mix(parts)


## Several hard things falling over each other.
static func _clatter(rng: RandomNumberGenerator, n: int, len: float, f0: float, f1: float, decay := 26.0) -> PackedFloat32Array:
	var parts := []
	for k in n:
		var f := rng.randf_range(f0, f1)
		var t := 0.0 if k == 0 else len * pow(rng.randf(), 0.8)
		parts.append(_late(_partials([[f, 1.0, decay], [f * 1.51, 0.7, decay * 1.3], [f * 2.63, 0.4, decay * 1.8]], 0.16, 0.34 * rng.randf_range(0.5, 1.0)), t))
	return _mix(parts)


## Wood that breaks: sharp cracks, close together at first.
static func _crack(rng: RandomNumberGenerator, n: int, len: float) -> PackedFloat32Array:
	var parts := []
	for k in n:
		var t := len * pow(float(k) / n, 1.4)
		var f := rng.randf_range(420.0, 1100.0)
		parts.append(_late(_mix([_noise(rng, 0.035, 0.7, 0.8), _partials([[f, 1.0, 70.0], [f * 0.4, 0.8, 40.0]], 0.07, 0.5)]), t))
	return _mix(parts)


static func _boing() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.42 * RATE))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var f := 128.0 + 90.0 * (1.0 - exp(-t * 9.0)) + 16.0 * sin(TAU * 17.0 * t) * exp(-t * 6.0)
		phase += TAU * f / RATE
		out[i] = (sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)) * exp(-t * 7.0) * 0.5 * minf(1.0, i / 40.0)
	return out


## A chain or a rope under load.
static func _creak(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.34 * RATE))
	var phase := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		phase += lerpf(38.0, 74.0, k) * rng.randf_range(0.8, 1.2) / RATE
		var pulse := exp(-fposmod(phase, 1.0) * 9.0)
		out[i] = pulse * sin(TAU * 560.0 * i / RATE) * sin(k * PI) * 0.22
	return out


## `n` voices gliding between the given pitches ([[from, to], …]): "ho!".
static func _voices(rng: RandomNumberGenerator, n: int, glides: Array, len: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	for v in n:
		var g: Array = glides[v % glides.size()]
		var detune := rng.randf_range(0.97, 1.03) if n > 1 else 1.0
		var phase := rng.randf()
		for i in out.size():
			var k := float(i) / out.size()
			phase += lerpf(g[0], g[1], k) * detune / RATE
			var saw := 2.0 * fposmod(phase, 1.0) - 1.0
			out[i] += (sin(TAU * phase) + 0.45 * sin(TAU * phase * 2.0) + 0.3 * sin(TAU * phase * 4.0) + saw * 0.12) * sin(k * PI) * vol / n
	return out


## People watching: a cheer (mood 1: voices rise, whistles) or a groan (mood -1: they sink).
static func _crowd(rng: RandomNumberGenerator, len: float, mood: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(len * RATE))
	for v in 16:
		var start := rng.randf_range(0.0, 0.25) * len
		var dur := rng.randf_range(0.45, 0.8) * (len - start)
		var f := rng.randf_range(150.0, 210.0) if v % 2 == 0 else rng.randf_range(250.0, 370.0)
		var phase := rng.randf()
		var vowel := rng.randf_range(620.0, 820.0)
		var s := int(start * RATE)
		var n := int(dur * RATE)
		for i in n:
			if s + i >= out.size():
				break
			var k := float(i) / n
			var pitch := f * (1.0 + mood * 0.22 * smoothstep(0.0, 0.35, k) + 0.02 * sin(k * 60.0 + v))
			phase += pitch / RATE
			var tone := sin(TAU * phase) * 0.5
			for h in [2, 3, 4, 5]:
				var near := 1.0 / (1.0 + pow((pitch * h - vowel) / 260.0, 2.0))
				tone += sin(TAU * phase * h) * near * 0.6
			out[s + i] += tone * sin(k * PI) * 0.075
	var y := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		y += (rng.randf_range(-1.0, 1.0) - y) * 0.22
		out[i] += y * sin(k * PI) * 0.16
	if mood > 0.0:
		out = _mix([out, _late(_glide(1500.0, 2300.0, 0.3, 0.07, 3.0), len * 0.3), _late(_glide(1350.0, 2100.0, 0.34, 0.06, 3.0), len * 0.52)])
	return out
