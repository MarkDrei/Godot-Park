class_name SeasonPalette
extends RefCounted
## The colours of the year. Every kind of plant has its own course from the first leaves in spring
## to the bare branches in winter, drawn as a small texture the shaders read (`palette`: across the
## year, down the kinds, two rows each): the darker and the lighter colour of its leaves, in the
## alpha of the first row the share of leaves on the plant, in the second the share in blossom.
## Each tree reads it a little earlier or later (plant.gdshader), so a wood turns bit by bit.

const WIDTH := 128
const ROWS := 32          # kinds that fit (rows of the shader: KINDS index)

const KINDS := ["oak", "maple", "chestnut", "birch", "cherry", "willow", "fir", "pine", "bush", "flower_bush",
	"hedge", "reed", "fern", "grass", "apple", "litter", "petals", "herb", "marram"]

## Per kind: [year (0 spring, 1 summer, 2 autumn, 3 winter), dark colour, light colour, leaves, blossom].
const COURSE := {
	"oak": [[0.0, "7f9a3c", "b9c65a", 0.55, 0.0], [0.3, "5f9a34", "a3c64e", 1.0, 0.0], [1.0, "3c7a2c", "76ac40", 1.0, 0.0],
		[1.9, "44762c", "86a53e", 1.0, 0.0], [2.2, "8a7f2a", "cfa53a", 1.0, 0.0], [2.5, "a9601f", "e0962f", 0.95, 0.0],
		[2.8, "8a4c20", "c27a30", 0.6, 0.0], [3.05, "6e4424", "9a6434", 0.12, 0.0], [3.3, "6e4424", "9a6434", 0.0, 0.0],
		[3.8, "7f9a3c", "b9c65a", 0.0, 0.0]],
	"maple": [[0.0, "8a9a3c", "c6c860", 0.5, 0.0], [0.3, "62a036", "a9cc52", 1.0, 0.0], [1.0, "458a30", "82b846", 1.0, 0.0],
		[1.85, "4c8a30", "90b444", 1.0, 0.0], [2.15, "b8781f", "f0b03a", 1.0, 0.0], [2.45, "bf3a1a", "f5742c", 1.0, 0.0],
		[2.75, "9a2618", "d84e28", 0.6, 0.0], [3.0, "7a2a1c", "a8482a", 0.06, 0.0], [3.2, "7a2a1c", "a8482a", 0.0, 0.0],
		[3.8, "8a9a3c", "c6c860", 0.0, 0.0]],
	"chestnut": [[0.0, "6f9c3a", "a8c456", 0.7, 0.05], [0.25, "4f922f", "8cbc48", 1.0, 0.22], [0.75, "3f822c", "74aa3e", 1.0, 0.12],
		[1.0, "38782a", "6ba23a", 1.0, 0.0], [1.8, "4a7a2a", "88a23a", 1.0, 0.0], [2.1, "9a8a28", "d8b83e", 1.0, 0.0],
		[2.4, "b4761e", "e8ae3a", 0.95, 0.0], [2.7, "9a5a20", "cf8a34", 0.45, 0.0], [2.95, "7a4a24", "a87038", 0.03, 0.0],
		[3.1, "7a4a24", "a87038", 0.0, 0.0], [3.8, "6f9c3a", "a8c456", 0.0, 0.05]],
	"birch": [[0.0, "8ab040", "c6d868", 0.65, 0.0], [0.3, "76aa3c", "b4d45c", 1.0, 0.0], [1.0, "5f9a38", "9cc452", 1.0, 0.0],
		[1.85, "6f9c36", "aec04c", 1.0, 0.0], [2.15, "c0a42a", "f0d048", 1.0, 0.0], [2.5, "dca01c", "ffdc46", 0.95, 0.0],
		[2.8, "c4841c", "eebc3c", 0.4, 0.0], [3.0, "a8742c", "cf9c44", 0.03, 0.0], [3.15, "a8742c", "cf9c44", 0.0, 0.0],
		[3.8, "8ab040", "c6d868", 0.0, 0.0]],
	"cherry": [[0.0, "8a7a3c", "b8b058", 0.92, 1.0], [0.42, "7a9a3c", "b0c45a", 1.0, 0.92], [0.7, "5a9838", "98c452", 1.0, 0.25],
		[0.9, "4f9034", "8abc4a", 1.0, 0.0], [1.9, "548a32", "98b046", 1.0, 0.0], [2.15, "b86a28", "f0a444", 1.0, 0.0],
		[2.45, "b83c26", "f07c40", 0.95, 0.0], [2.75, "8f2e22", "cc5834", 0.4, 0.0], [2.95, "7a2e24", "a84a34", 0.03, 0.0],
		[3.1, "7a2e24", "a84a34", 0.0, 0.0], [3.82, "8a7a3c", "b8b058", 0.0, 1.0], [3.98, "8a7a3c", "b8b058", 0.75, 1.0]],
	"willow": [[0.0, "a0b448", "d8e07c", 0.85, 0.0], [0.3, "86ae44", "c6dc70", 1.0, 0.0], [1.0, "6fa03e", "aece60", 1.0, 0.0],
		[2.1, "86a23e", "c4c858", 1.0, 0.0], [2.5, "c4ac34", "f2dc60", 1.0, 0.0], [2.85, "b8963a", "e2c05a", 0.6, 0.0],
		[3.05, "a8884a", "ccac68", 0.12, 0.0], [3.3, "b09a4c", "d8c478", 0.0, 0.0], [3.75, "b8b04c", "e0dc80", 0.0, 0.0],
		[3.95, "a8b44a", "dce07c", 0.6, 0.0]],
	"fir": [[0.0, "38704a", "7cb464", 1.0, 0.0], [0.35, "3c7648", "9cc868", 1.0, 0.0], [1.2, "34694a", "6ea45c", 1.0, 0.0],
		[2.5, "346444", "6a9a56", 1.0, 0.0], [3.3, "325f4c", "62946a", 1.0, 0.0]],
	"pine": [[0.0, "40704a", "7ca462", 1.0, 0.0], [1.2, "3c6a42", "749c58", 1.0, 0.0], [2.5, "42683e", "7c9854", 1.0, 0.0],
		[3.3, "38644a", "688e5e", 1.0, 0.0]],
	"bush": [[0.0, "6a9a3c", "a8c858", 0.7, 0.0], [0.3, "569234", "94c04c", 1.0, 0.0], [1.0, "42802e", "78ac40", 1.0, 0.0],
		[1.95, "4c7c2e", "8aa840", 1.0, 0.0], [2.25, "a07a28", "d8ac3c", 1.0, 0.0], [2.5, "a84a22", "e08a34", 0.9, 0.0],
		[2.8, "803a22", "b86a34", 0.4, 0.0], [3.0, "6e4a2c", "96683c", 0.08, 0.0], [3.2, "6e4a2c", "96683c", 0.0, 0.0],
		[3.85, "6a9a3c", "a8c858", 0.0, 0.0]],
	"flower_bush": [[0.0, "6a9a3c", "a8c858", 0.75, 0.3], [0.3, "569234", "94c04c", 1.0, 0.7], [1.0, "42802e", "78ac40", 1.0, 0.8],
		[1.7, "447e2e", "7cac40", 1.0, 0.6], [2.1, "6a7c2c", "a4a83c", 1.0, 0.25], [2.5, "a8542a", "e08e3c", 0.9, 0.0],
		[2.8, "803a22", "b86a34", 0.4, 0.0], [3.0, "6e4a2c", "96683c", 0.08, 0.0], [3.2, "6e4a2c", "96683c", 0.0, 0.0],
		[3.85, "6a9a3c", "a8c858", 0.0, 0.0]],
	"hedge": [[0.0, "467e34", "84b04a", 1.0, 0.0], [0.4, "427c32", "8cb84c", 1.0, 0.0], [1.2, "38702e", "6a9c3e", 1.0, 0.0],
		[2.5, "42702e", "7a963c", 1.0, 0.0], [3.3, "3c6436", "647f46", 1.0, 0.0]],
	"reed": [[0.0, "8aa048", "c8c870", 1.0, 0.0], [0.5, "6a9a3e", "aac45c", 1.0, 0.0], [1.6, "6c943c", "b0bc58", 1.0, 0.0],
		[2.3, "a89444", "d8c070", 1.0, 0.0], [2.8, "b49a58", "dcc488", 1.0, 0.0], [3.5, "ac9664", "d2bc8c", 1.0, 0.0]],
	"fern": [[0.0, "7aa63c", "bcd462", 0.6, 0.0], [0.35, "569832", "a0cc50", 1.0, 0.0], [1.2, "44842e", "84b444", 1.0, 0.0],
		[2.1, "76842e", "bcaa44", 1.0, 0.0], [2.5, "a86c28", "dca040", 1.0, 0.0], [2.9, "8a5a2c", "b88444", 0.5, 0.0],
		[3.1, "7a5430", "a07848", 0.0, 0.0], [3.85, "7aa63c", "bcd462", 0.0, 0.0]],
	"grass": [[0.0, "5c9438", "a0c454", 1.0, 0.0], [0.4, "4e9232", "90c84c", 1.0, 0.0], [1.0, "468a2e", "84be46", 1.0, 0.0],
		[1.6, "5a8c30", "a2b84c", 1.0, 0.0], [2.1, "648832", "b0b04e", 1.0, 0.0], [2.6, "707c36", "b89c50", 0.9, 0.0],
		[3.0, "7c7a48", "b4a068", 0.7, 0.0], [3.6, "7e7c50", "b0a470", 0.7, 0.0], [3.9, "6c8a40", "a8b85c", 0.8, 0.0]],
	"apple": [[0.0, "7a8c3c", "b4bc58", 0.9, 0.95], [0.4, "6a983a", "a4c456", 1.0, 0.85], [0.7, "549236", "90c04c", 1.0, 0.15],
		[1.0, "46862f", "7eb242", 1.0, 0.0], [2.0, "5c8630", "a2ac44", 1.0, 0.0], [2.4, "b08a2c", "e8bc44", 1.0, 0.0],
		[2.75, "94602a", "c48a3c", 0.45, 0.0], [2.95, "7a5030", "a47444", 0.04, 0.0], [3.1, "7a5030", "a47444", 0.0, 0.0],
		[3.8, "7a8c3c", "b4bc58", 0.0, 0.9]],
	# Fallen leaves on the ground (leaves: how many lie there) and blossom petals under the cherries.
	"litter": [[0.0, "7a5a34", "9c7a48", 0.12, 0.0], [0.35, "7a5a34", "9c7a48", 0.0, 0.0], [1.85, "b88a2c", "e8b840", 0.0, 0.0], [2.05, "b88a2c", "e8b840", 0.05, 0.0],
		[2.4, "b45a22", "f0b03c", 0.5, 0.0], [2.8, "9a4a20", "dc9436", 0.85, 0.0], [3.1, "7a4a28", "b07a3c", 0.7, 0.0],
		[3.6, "6e4a2e", "946a40", 0.4, 0.0]],
	"petals": [[0.0, "f0a8c4", "ffe4ee", 0.35, 0.0], [0.35, "f0a8c4", "ffe4ee", 0.7, 0.0], [0.7, "eaa4be", "fcdce8", 0.75, 0.0],
		[1.0, "d8a8b0", "f0d0d4", 0.0, 0.0], [3.9, "f0a8c4", "ffe4ee", 0.0, 0.0]],
	"herb": [[0.0, "5f9a3c", "9cc858", 1.0, 0.0], [2.0, "5c8c36", "98b04c", 1.0, 0.0], [2.8, "6c8a3c", "a4a854", 1.0, 0.0],
		[3.4, "64804a", "98a068", 1.0, 0.0]],
	"marram": [[0.0, "667a3c", "a0aa64", 1.0, 0.0], [0.6, "587a38", "96ac60", 1.0, 0.0], [1.6, "687a3c", "a6a868", 1.0, 0.0],
		[2.6, "80703c", "b49e68", 1.0, 0.0], [3.4, "7e7048", "a6966a", 1.0, 0.0]],
}

static var _texture: ImageTexture


static func row(kind: String) -> int:
	return KINDS.find(kind)


## The palette as a texture (WIDTH x ROWS * 2, linear colours).
static func texture() -> ImageTexture:
	if _texture == null:
		var img := Image.create(WIDTH, ROWS * 2, false, Image.FORMAT_RGBAH)
		for kind: String in COURSE:
			var r := row(kind)
			for x in WIDTH:
				var c := at(kind, (x + 0.5) / WIDTH * 4.0)
				img.set_pixel(x, r * 2, c[0])
				img.set_pixel(x, r * 2 + 1, c[1])
		_texture = ImageTexture.create_from_image(img)
	return _texture


## The two colours of `kind` at `year` (linear; alpha: share of leaves, share in blossom).
static func at(kind: String, year: float) -> Array[Color]:
	var keys: Array = COURSE[kind]
	var n := keys.size()
	var i := n - 1
	for k in n:
		if float(keys[k][0]) > year:
			i = k - 1
			break
	var a: Array = keys[(i + n) % n]
	var b: Array = keys[(i + 1) % n]
	var y0 := float(a[0]) - (4.0 if i < 0 else 0.0)
	var y1 := float(b[0]) + (4.0 if i == n - 1 else 0.0)
	var t := smoothstep(0.0, 1.0, clampf((year - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0))
	var dark := Color(a[1] as String).srgb_to_linear().lerp(Color(b[1] as String).srgb_to_linear(), t)
	var light := Color(a[2] as String).srgb_to_linear().lerp(Color(b[2] as String).srgb_to_linear(), t)
	dark.a = lerpf(a[3], b[3], t)
	light.a = lerpf(a[4], b[4], t)
	return [dark, light]
