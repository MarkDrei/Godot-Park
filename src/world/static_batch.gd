class_name StaticBatch
extends RefCounted
## Melts scenery that never moves into few large meshes (doc/performance.md): one per square of
## land, material and reach. A draw call costs the browser as much as a thousand vertices cost the
## GPU, and what lies next to each other is seen together anyway. What casts shadows gets one more
## mesh per square with nothing but its shape, whatever it is made of.
##
## CUSTOM0 keeps what melting takes away from the shaders: where a plant stands, relative to the
## middle of the square (plant.gdshader, wild_flowers.gdshader), and where a corner lies on its own
## thing, for patterns that follow the thing (planks, boards: surface.gdshader, fair.gdshader).

## Their shaders move the corners or cut holes, so they cast their own shadows, or none.
const OWN_SHADOW := ["plant"]
const NO_SHADOW := ["wildflower", "flame", "water", "sea", "surf", "puff", "glow", "bulbs"]
const ROOTED := ["plant", "wildflower"]
## Leaves, panes and flames are cards already; flat ground must keep its tiles.
const NO_LODS := ["plant", "wildflower", "flame", "window", "facade", "water", "ground", "paved", "rings", "gravel", "earth", "asphalt", "curb"]
const PATTERNED := ["planks", "cobbles", "masonry", "bark", "boards", "canvas"]
## The metres of a square for shadows: they reach 45 m (medium) or 80 m.
const SHADOW_SQUARE := 32.0
## A shadow may be off by so many metres (a point of the shadow map covers more).
const SHADOW_ERROR := 0.045

## Versions for the distance: what they may be off by (metres). The engine takes the lightest that is
## off by less than a pixel.
const LEVELS := [0.008, 0.025, 0.07, 0.2, 0.5]

## Things vanish at one of these distances (metres; the next one up to what they ask for), else each
## distance would need its own mesh. Measured to the middle of the square, 45 m from its corners.
const REACHES := [62.0, 75.0, 105.0, 155.0, 260.0]

static var _pots := {}         # node -> the StaticBatch that is being filled for it (of, finish)
static var _shapes := {}       # mesh -> Piece: only the shape of what casts shadows, or null

var square: float
var _parts := {}               # key -> Part
var _dark := {}                # square -> Heap of the shapes there


class Part extends RefCounted:
	var material: String
	var middle: Vector3
	var reach: float
	var casts: bool
	var heap := MeshKit.Heap.new()
	var lighter: Array[PackedVector3Array] = []      # the triangles for the distance, one list per LEVELS
	var root := PackedColorArray()      # four floats per vertex (ROOTED)
	var own := PackedVector3Array()     # the corners on their own thing (PATTERNED)


func _init(metres := 64.0) -> void:
	square = metres


## The one for everything that belongs to `root`, until finish(root).
static func of(root: Node3D) -> StaticBatch:
	if not _pots.has(root):
		_pots[root] = StaticBatch.new()
	return _pots[root]


## Everything of `root` is there: makes its meshes.
static func finish(root: Node3D) -> void:
	if _pots.has(root):
		var node := Node3D.new()
		node.name = "Melted"
		root.add_child(node)
		(_pots[root] as StaticBatch).build(node)
		_pots.erase(root)


static func _class_of(reach: float) -> float:
	if reach > 0.0:
		for r: float in REACHES:
			if reach + 11.0 <= r:
				return r
	return 0.0


## A copy of `mesh` at `xf`; seen up to `reach` metres (0: always).
func add(mesh: Mesh, xf: Transform3D, shadow := true, reach := 0.0) -> void:
	var middle := xf * mesh.get_aabb().get_center()
	var at := Vector2i(floori(middle.x / square), floori(middle.z / square))
	reach = _class_of(reach)
	var turn := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
	var size := xf.basis.get_scale().abs()
	var most := maxf(size.x, maxf(size.y, size.z))
	for p: MeshKit.Piece in MeshKit.pieces(mesh):
		var own := shadow and p.material in OWN_SHADOW
		var key := "%s|%d|%d|%d|%s" % [p.material, at.x, at.y, int(reach), own]
		var part: Part = _parts.get(key)
		if part and part.heap.v.size() + p.v.size() > 65536:
			_parts["%s|%d" % [key, _parts.size()]] = part      # full
			part = null
		if part == null:
			part = Part.new()
			part.material = p.material
			part.middle = Vector3((at.x + 0.5) * square, 0.0, (at.y + 0.5) * square)
			part.reach = reach
			part.casts = own
			if not p.material in NO_LODS:
				for level in LEVELS:
					part.lighter.append(PackedVector3Array())
			_parts[key] = part
		if not part.lighter.is_empty():
			var from := float(part.heap.v.size())
			var onward := Transform3D(Basis(), Vector3(from, from, from))
			for k in LEVELS.size():
				part.lighter[k].append_array(onward * MeshKit.lighter_piece(p, LEVELS[k] / most))
		part.heap.add(p, Transform3D(xf.basis, xf.origin - part.middle), turn)
		if p.material in ROOTED:
			var root := PackedColorArray()
			root.resize(p.v.size())
			root.fill(Color(xf.origin.x - part.middle.x, xf.origin.y, xf.origin.z - part.middle.z, 0.0))
			part.root.append_array(root)
		elif p.material in PATTERNED:
			# (Never quite 0: that means "not melted" to the shaders.)
			part.own.append_array(Transform3D(Basis(), Vector3(1e-4, 1e-4, 1e-4)) * p.v)
	if shadow:
		var shape := _shape(mesh)
		if shape:
			var s := Vector2i(floori(middle.x / SHADOW_SQUARE), floori(middle.z / SHADOW_SQUARE))
			if not _dark.has(s):
				_dark[s] = MeshKit.Heap.new()
			middle = Vector3((s.x + 0.5) * SHADOW_SQUARE, 0.0, (s.y + 0.5) * SHADOW_SQUARE)
			(_dark[s] as MeshKit.Heap).add(shape, Transform3D(xf.basis, xf.origin - middle), Transform3D())


## The shape of everything on a mesh that casts plain shadows: only corners, melted together.
static func _shape(mesh: Mesh) -> MeshKit.Piece:
	if _shapes.has(mesh):
		return _shapes[mesh]
	var heap := MeshKit.Heap.new()
	for p: MeshKit.Piece in MeshKit.pieces(mesh):
		if not p.material in OWN_SHADOW and not p.material in NO_SHADOW:
			var bare := MeshKit.Piece.new()
			bare.v = p.v
			bare.i = p.i
			heap.add(bare, Transform3D(), Transform3D())
	var out: MeshKit.Piece = null
	if not heap.v.is_empty():
		var st := SurfaceTool.new()
		st.create_from_arrays(heap.arrays(true))
		st.deindex()
		st.index()
		var a := st.commit_to_arrays()
		var up := PackedVector3Array()
		up.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		up.fill(Vector3.UP)
		a[Mesh.ARRAY_NORMAL] = up         # (lods asks for some; the same everywhere: only the shape counts)
		var lighter := MeshKit.lods(a)
		for off: float in lighter:
			if off < SHADOW_ERROR:
				a[Mesh.ARRAY_INDEX] = lighter[off]
		a[Mesh.ARRAY_NORMAL] = null
		# Without the corners the lighter shape does not need.
		st.create_from_arrays(a)
		st.deindex()
		st.index()
		out = MeshKit.piece("shape", st.commit_to_arrays())
		out.c = PackedColorArray()
	_shapes[mesh] = out
	return out


static func forget() -> void:
	_shapes.clear()
	MeshKit.forget_pieces()


## Makes the meshes and hangs them under `root`.
func build(root: Node3D) -> void:
	for p: Part in _parts.values():
		var arrays := p.heap.arrays()
		var lighter := {}
		var last := p.heap.i.size()
		for k in p.lighter.size():
			if p.lighter[k].size() < last * 0.8:      # else not worth its place
				last = p.lighter[k].size()
				lighter[LEVELS[k]] = p.lighter[k].to_byte_array().to_int32_array()
		var flags := 0
		if not p.root.is_empty():
			arrays[Mesh.ARRAY_CUSTOM0] = p.root.to_byte_array().to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		elif not p.own.is_empty():
			arrays[Mesh.ARRAY_CUSTOM0] = p.own.to_byte_array().to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var mi := _node(root, arrays, p.material, p.middle, flags, lighter)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if p.casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if p.reach > 0.0:
			mi.visibility_range_end = p.reach
			mi.visibility_range_end_margin = 8.0
	for s: Vector2i in _dark:
		var mi := _node(root, (_dark[s] as MeshKit.Heap).arrays(), "shape", Vector3((s.x + 0.5) * SHADOW_SQUARE, 0.0, (s.y + 0.5) * SHADOW_SQUARE))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_parts.clear()
	_dark.clear()


static func _node(root: Node3D, arrays: Array, material: String, at: Vector3, flags := 0, lighter := {}) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	MeshKit.add_surface(mesh, arrays, material, flags, lighter)
	var mi := MeshInstance3D.new()
	mi.name = "Melted_" + material
	mi.mesh = mesh
	mi.position = at
	root.add_child(mi, true)
	return mi
