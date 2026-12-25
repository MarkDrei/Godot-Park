class_name Navigator
extends RefCounted
## Path queries on the ParkMap grids, with cost-aware string pulling so that
## people still prefer paths while not walking in staircase patterns.

var map: ParkMap

## Path searches of the current physics tick (busy): a search in the town can take tens of ms
## in the browser, and a crowd deciding at once stalled the game for a few hundred.
const TICK_BUDGET_US := 4000
## Scenario tests (DevOptions scenario=) count searches instead of timing them: the wall clock
## depends on the machine's load, and with three test jobs at once the brains waited other ticks
## than alone, so the same seed played differently. One search per tick is what the time budget
## allows natively (a search takes ~4–5 ms). (Godot keeps --fixed-fps out of get_cmdline_args.)
const TICK_BUDGET_SEARCHES := 1
static var counted := false
static var _tick := -1
static var _tick_us := 0
static var _tick_n := 0


## This physics tick's path searches used the budget already: brains wait a tick.
static func busy() -> bool:
	if _tick != Engine.get_physics_frames():
		return false
	return _tick_n >= TICK_BUDGET_SEARCHES if counted else _tick_us >= TICK_BUDGET_US


func _init(park_map: ParkMap) -> void:
	map = park_map


## Returns world-space waypoints (y = walk height) from `from` to `to`, or empty.
func find_path(from: Vector3, to: Vector3, nav := ParkMap.Nav.HUMAN) -> PackedVector3Array:
	var t0 := Time.get_ticks_usec()
	var out := _find_path(from, to, nav)
	var tick := Engine.get_physics_frames()
	if tick != _tick:
		_tick = tick
		_tick_us = 0
		_tick_n = 0
	_tick_us += Time.get_ticks_usec() - t0
	_tick_n += 1
	return out


func _find_path(from: Vector3, to: Vector3, nav: int) -> PackedVector3Array:
	var grid := map.grid(nav)
	var a := nearest_open(Vector2(from.x, from.z), nav)
	var b := nearest_open(Vector2(to.x, to.z), nav)
	if a.x < 0 or b.x < 0:
		return PackedVector3Array()
	var cells := grid.get_id_path(a, b)
	if cells.is_empty():
		return PackedVector3Array()
	var pts := PackedVector2Array()
	for c in cells:
		pts.append(ParkMap.cell_center(c))
	pts[pts.size() - 1] = Vector2(to.x, to.z) if not map.is_solid(Vector2(to.x, to.z), nav) else pts[pts.size() - 1]
	pts = _smooth(pts, nav)
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, map.walk_height(p.x, p.y), p.y))
	return out


## Closest non-solid cell (spiral search), or (-1, -1).
func nearest_open(p: Vector2, nav := ParkMap.Nav.HUMAN, max_radius := 8) -> Vector2i:
	var grid := map.grid(nav)
	var c := ParkMap.to_cell(p)
	if not grid.is_point_solid(c):
		return c
	for r in range(1, max_radius + 1):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= ParkMap.W or q.y >= ParkMap.H:
					continue
				if grid.is_point_solid(q):
					continue
				var d := ParkMap.cell_center(q).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## String pulling: from each waypoint, jump to (nearly) the farthest of the next 24 that a
## straight line reaches without costing more than walking along the cells (_shortcut_ok).
## This was the cost of a path (~95 %, A* itself is native): long paths in the town took
## 25 ms and more natively, several times that in the browser. The samples therefore read the
## map's arrays directly (_open_at, walk_cost) instead of calling is_solid.
func _smooth(pts: PackedVector2Array, nav: int) -> PackedVector2Array:
	if pts.size() <= 2:
		return pts
	_begin(nav)
	# Cost of walking along the cells up to each waypoint: a shortcut's alternative is the
	# difference of two of these.
	var along := PackedFloat64Array([0.0])
	for k in pts.size() - 1:
		along.append(along[k] + (_walk_cost[_cell_index(pts[k + 1])] if _human else 1.0) * pts[k].distance_to(pts[k + 1]))
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		# The farthest shortcut first; else a binary search between the next waypoint (always
		# fine) and the farthest that failed: ~5 tests instead of up to 23 (a path of the town
		# took ~4 ms natively). Not always the farthest one that works, nearly as straight.
		var best := i + 1
		var bad := mini(pts.size() - 1, i + 24)
		if bad > best and _shortcut_ok(pts[i], pts[bad], (along[bad] - along[i]) * 1.02, nav):
			best = bad
		else:
			while bad - best > 1:
				var j := (best + bad) / 2
				if _shortcut_ok(pts[i], pts[j], (along[j] - along[i]) * 1.02, nav):
					best = j
				else:
					bad = j
		out.append(pts[best])
		i = best
	return out


## A straight line from a to b is clear (with room on both sides) and costs at most `limit`.
## Hot loop: where there is room all round a cell (_look_round, once per cell) one look at it is
## enough, only beside obstacles the line is followed closely.
func _shortcut_ok(a: Vector2, b: Vector2, limit: float, nav: int) -> bool:
	var length := a.distance_to(b)
	var steps := int(length / 0.5) + 1
	var step_len := length / steps
	var way := (b - a) / steps
	var p := a + way * 0.5 - ParkMap.ORIGIN
	var direct := 0.0
	for s in steps:
		var idx := int(p.y) * ParkMap.W + int(p.x)
		# The cost only grows: stop as soon as walking along the cells is cheaper.
		direct += step_len * _walk_cost[idx] if _human else step_len
		if direct > limit:
			return false
		var room := _room_people[idx] if _human else (_room_animals[idx] if nav == ParkMap.Nav.ANIMAL else TIGHT)
		if room != ROOMY and (room == TIGHT or not _look_round(idx)):
			if not _passes(p + ParkMap.ORIGIN - way * 0.25, way, nav) or not _passes(p + ParkMap.ORIGIN + way * 0.25, way, nav):
				return false
		p += way
	return true


## Walkers switch to the next waypoint before reaching the corner and cut it by up to ~0.6 m: a
## shortcut needs that much room on both sides (Sabine at the playground).
func _passes(p: Vector2, way: Vector2, nav: int) -> bool:
	var side := way.normalized().orthogonal() * 0.65
	return _open_at(p, _cell_index(p), nav) and _open_at(p + side, _cell_index(p + side), nav) and _open_at(p - side, _cell_index(p - side), nav)


const ROOMY := 1       # the cell and all round it is free
const TIGHT := 2
var _room_people := PackedByteArray()     # per cell, 0: not looked at yet
var _room_animals := PackedByteArray()
var _solid_version := -1


func _look_round(idx: int) -> bool:
	var zone := _zones[idx]
	var free := zone != ParkMap.Zone.EDGE and _zone_open[zone] == 1
	var i := idx - ParkMap.W - 1
	for dz in 3:
		if not free:
			break
		for dx in 3:
			if _zones[i + dx] != zone or _ground[i + dx] == ParkMap.Ground.WATER or (_solid[i + dx] & _block) != 0:
				free = false
				break
		i += ParkMap.W
	if _human:
		_room_people[idx] = ROOMY if free else TIGHT
	else:
		_room_animals[idx] = ROOMY if free else TIGHT
	return free


# --- Fast map lookups for _smooth (same answers as ParkMap.is_solid) ---------

var _zones: PackedByteArray          # ParkMap.Zone per cell
var _zone_open: PackedByteArray
var _ground: PackedByteArray
var _solid: PackedByteArray
var _walk_cost: PackedFloat32Array
var _block := 0
var _human := true


func _begin(nav: int) -> void:
	if map.solid_version != _solid_version:
		_solid_version = map.solid_version
		for a: PackedByteArray in [_room_people, _room_animals]:
			a.resize(ParkMap.W * ParkMap.H)
			a.fill(0)
		_zones = map._zones
	_zone_open = map._zone_open
	_ground = map.ground
	_solid = map.solid
	_walk_cost = map.walk_cost
	_human = nav == ParkMap.Nav.HUMAN
	_block = ParkMap.BLOCK_ANIMALS if nav == ParkMap.Nav.ANIMAL else ParkMap.BLOCK_PEOPLE


static func _cell_index(p: Vector2) -> int:
	return clampi(int(floor(p.y - ParkMap.ORIGIN.y)), 0, ParkMap.H - 1) * ParkMap.W \
		+ clampi(int(floor(p.x - ParkMap.ORIGIN.x)), 0, ParkMap.W - 1)


## not map.is_solid(p, nav), p in cell idx.
func _open_at(p: Vector2, idx: int, nav: int) -> bool:
	var zone := _zones[idx]
	if zone == ParkMap.Zone.EDGE:
		return not map.is_solid(p, nav)
	if _zone_open[zone] == 0:
		return false
	var kind := _ground[idx]
	if nav == ParkMap.Nav.WATER:
		return kind == ParkMap.Ground.WATER
	return kind != ParkMap.Ground.WATER and (_solid[idx] & _block) == 0


## Straight line free of obstacles?
func line_clear(a: Vector2, b: Vector2, nav := ParkMap.Nav.HUMAN) -> bool:
	var steps := int(a.distance_to(b) / 0.5) + 1
	for s in steps + 1:
		if map.is_solid(a.lerp(b, float(s) / steps), nav):
			return false
	return true


## Random walkable point within `radius` of `center`.
func random_point_near(center: Vector2, radius: float, rng: RandomNumberGenerator, nav := ParkMap.Nav.HUMAN) -> Vector2:
	for i in 20:
		var p := center + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius))
		if not map.is_solid(p, nav):
			return p
	return center
