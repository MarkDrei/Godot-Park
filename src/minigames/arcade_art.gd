class_name ArcadeArt
extends RefCounted
## Pixels for the machines of the arcade hall (ArcadeGame): blocks, sprites from rows of letters, rocks, and a tiny font
## of 3 × 5 pixels. Places count in the screen's own pixels (240 × 180); `s` is how large one of them is.

## Five rows of three pixels a letter, a digit 0–7 each (4 is the left one).
const FONT := {
	"0": "75557", "1": "26227", "2": "71747", "3": "71317", "4": "55711", "5": "74717", "6": "74757", "7": "71122", "8": "75757", "9": "75717",
	"A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644", "G": "34553", "H": "55755", "I": "72227", "J": "11152",
	"K": "55655", "L": "44447", "M": "57755", "N": "65555", "O": "25552", "P": "65644", "Q": "25563", "R": "65655", "S": "34216", "T": "72222",
	"U": "55557", "V": "55522", "W": "55775", "X": "55255", "Y": "55222", "Z": "71247", "Ä": "52575", "Ö": "50757", "Ü": "50557",
	"-": "00700", ".": "00002", ":": "02020", "!": "22202", "?": "71202", ">": "42124", "+": "02720", ",": "00024", " ": "00000",
}
const PALETTE := {
	"r": "ff3a4a", "R": "b81e34", "w": "ffffff", "g": "3f8f34", "L": "5fd84f", "y": "ffd84a", "o": "ff8a2a", "c": "4ff3ff", "C": "2a9ac0", "b": "2456a8",
	"d": "1a3a6a", "k": "101018", "G": "9aa4b8", "D": "5a6478",
}
const SPRITES := {
	"cherry": ["......LLL..", ".....gLLLL.", "....g.g....", "...g...g...", "..rrr...g..", ".rrrrr.rrr.", ".rwrrRrrrrr", ".rrrRRrwrrr", "..RRR.rrrrR", ".......RRR."],
	"gold": ["......LLL..", ".....gLLLL.", "....g.g....", "...g...g...", "..yyy...g..", ".yyyyy.yyy.", ".ywyyoyyyyy", ".yyyooywyyy", "..ooo.yyyyo", ".......ooo."],
	"ship": [".......w.......", ".......c.......", "......ccc......", "......cwc......", "..c..ccwcc..c..", "..c..cbbbc..c..", "..cccccccccccc.", ".ccccbbbbbcccc.", "cccccccccccccCC", "CDDCDDDDDDDCDDC", "..oo.......oo.."],
	"heart": [".rr.rr.", "rwrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."],
	"ball": [".www.", "wwwww", "wwwwG", "wwwGG", ".GGG."],
	"duck": ["....yyy.y.y.....", "....yyyyyyy.....", ".....bbbb.......", "....bbbbbb......", "....bbkbbbbo....", "....bbbbbboo....", ".....bbbb.......", "..bbbbbbbbb.....", ".bbbbbbbbbbbb...",
		".bbbbbbbbbbbb...", "..bbbbbbbbbb....", "...bbbbbbbb.....", "...GGGGGGGG.....", "..GGGGGGGGGG...."],
}
static var _tex := {}


static func block(c: Control, s: float, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(x * s, y * s, w * s, h * s), col)


## As the machine writes it: capitals only.
static func caps(line: String) -> String:
	return line.replace("ß", "ss").to_upper()


static func width(line: String, size := 1.0) -> float:
	return (caps(line).length() * 4 - 1) * size


## A line of text; `x` is its left end, or its middle if `centred`.
static func text(c: Control, s: float, x: float, y: float, line: String, col: Color, size := 1.0, centred := false) -> void:
	line = caps(line)
	if centred:
		x -= width(line, size) * 0.5
	for i in line.length():
		var rows: String = FONT.get(line[i], FONT["?"])
		for r in 5:
			var bits := int(rows[r])
			var k := 0
			while k < 3:
				if bits & (4 >> k):
					var n := 1
					while k + n < 3 and bits & (4 >> (k + n)):
						n += 1
					block(c, s, x + (i * 4 + k) * size, y + r * size, n * size, size, col)
					k += n
				k += 1


## A sprite with its middle at (x, y), `size` screen pixels a dot.
static func sprite(c: Control, s: float, x: float, y: float, id: String, size := 1.0) -> void:
	var t := texture(id)
	var d := t.get_size() * size * s
	c.draw_texture_rect(t, Rect2(Vector2(x, y) * s - d * 0.5, d), false)


static func texture(id: String) -> ImageTexture:
	if not _tex.has(id):
		var rows: Array = SPRITES[id]
		var img := Image.create(String(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in String(rows[y]).length():
				var ch: String = rows[y][x]
				if PALETTE.has(ch):
					img.set_pixel(x, y, Color(PALETTE[ch]))
		_tex[id] = ImageTexture.create_from_image(img)
	return _tex[id]


## A rock of `r` pixels with craters, lit from the upper left; four shapes.
static func rock(r: int, kind: int) -> ImageTexture:
	var id := "rock_%d_%d" % [r, kind]
	if not _tex.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = kind * 7 + r
		var n := r * 2 + 2
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var holes := []
		for k in 3 + r / 4:
			var a := rng.randf() * TAU
			holes.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.1, 0.65) * r, r * rng.randf_range(0.14, 0.27)])
		var bumps := [rng.randf() * TAU, rng.randf() * TAU]
		for y in n:
			for x in n:
				var p := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5)
				var a := p.angle()
				if p.length() > r * (0.9 + 0.07 * sin(a * 3.0 + bumps[0]) + 0.05 * sin(a * 5.0 + bumps[1])):
					continue
				var tone := 1 + int(p.dot(Vector2(0.7, 0.72)) > r * 0.28) - int(p.dot(Vector2(0.7, 0.72)) < -r * 0.42)
				for h: Array in holes:
					var q: Vector2 = p - h[0]
					if q.length() < h[1]:
						tone = 3 if q.x + q.y < 0.0 else 2
				img.set_pixel(x, y, [Color("e0a070"), Color("b07850"), Color("805038"), Color("5a3428")][tone])
		_tex[id] = ImageTexture.create_from_image(img)
	return _tex[id]
