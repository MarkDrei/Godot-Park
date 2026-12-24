class_name SandDigGame
extends Minigame
## Schatzsuche im Sandkasten with Mika (doc/playground.md): three things are buried in the
## big sandbox. Walk about in it and dig (Aktion) where you stand, a ring in the sand shows the place; eight tries.
## Mika says how close you are: heiß (next to it), warm (two away), kalt; a pennant in every hole remembers it.
## Until it has been found, one of
## the three is always the old rusty key with the troll's face (Bruno's chest,
## PlaygroundQuests).

const COLS := 5
const ROWS := 4
const TRIES := 8
## [what you found, toast]; the key comes first while it is still in the sand.
const FINDS := ["eine Glasmurmel", "einen Plastik-Dino", "einen Kronkorken", "einen Kaugummi-Ring", "eine alte 50-Cent-Münze"]

var hidden := {}               # Vector2i -> find (index into FINDS, or -1 for the key)
var dug := {}                  # Vector2i -> true
var found: Array[String] = []
var tries := TRIES
var spot: FunctionSpot
var marks: Array[Node3D] = []
var heat := {}                 # Vector2i -> how far the next thing is (the pennants)
var _ring: MeshInstance3D
var state := "play"


func _init() -> void:
	title = "Schatzsuche mit Mika"
	host_id = "mika"
	free_roam = true
	host_stays = true


func describe() -> String:
	return "Auf dem Spielplatz im Stadtpark: Grab im Sandkasten nach drei vergrabenen Schätzen. Mika sagt dir, ob es heiß oder kalt ist."


func goal_done() -> bool:
	return GameState.stat("dig_best") >= 3


func can_start(a: Actor) -> bool:
	return super(a) and world.playground != null


static func key_in_sand() -> bool:
	return PlaygroundQuests.troll_step() == 0 and GameState.stat("rusty_key_found") == 0


func cell_size() -> Vector2:
	return Vector2((Playground.SANDBOX_SIZE.x - 0.6) / COLS, (Playground.SANDBOX_SIZE.y - 0.6) / ROWS)


## The cell under `p` (world), or (-1, -1) outside the sand.
func cell_at(p: Vector3) -> Vector2i:
	var local := Vector2(p.x, p.z) - (Playground.SANDBOX - (Playground.SANDBOX_SIZE - Vector2(0.6, 0.6)) * 0.5)
	var c := Vector2i(floori(local.x / cell_size().x), floori(local.y / cell_size().y))
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
		return Vector2i(-1, -1)
	return c


func cell_center(c: Vector2i) -> Vector3:
	var o := Playground.SANDBOX - (Playground.SANDBOX_SIZE - Vector2(0.6, 0.6)) * 0.5
	return world.playground.ground(o + (Vector2(c) + Vector2(0.5, 0.5)) * cell_size())


func begin() -> void:
	hidden.clear()
	dug.clear()
	found.clear()
	heat.clear()
	tries = TRIES
	state = "play"
	var cells: Array[Vector2i] = []
	for x in COLS:
		for y in ROWS:
			cells.append(Vector2i(x, y))
	cells.shuffle()
	var pool := range(FINDS.size())
	pool.shuffle()
	for i in 3:
		hidden[cells[i]] = -1 if i == 0 and key_in_sand() else pool[i]
	actor.teleport(cell_center(Vector2i(COLS / 2, ROWS - 1)))
	spot = FunctionSpot.new()
	spot.name = "SandDigSpot"
	spot.position = world.playground.ground(Playground.SANDBOX)
	spot.radius = Playground.SANDBOX_SIZE.length() * 0.5
	spot.users = "human"
	spot.prompt_fn = func(a: Actor) -> String:
		if a != actor or state != "play":
			return ""
		var c := cell_at(a.global_position)
		if c.x < 0:
			return "Zurück in den Sandkasten"
		return "Hier graben" if not dug.has(c) else ""
	spot.available_fn = func(a: Actor) -> bool: return a == actor and state == "play" and cell_at(a.global_position).x >= 0 and not dug.has(cell_at(a.global_position))
	spot.action_fn = func(_a: Actor) -> void: dig()
	world.add_child(spot)
	var h := host()
	if h:
		world.playground.stop(h)
		if h.seat:
			h.stand_up()
		h.teleport(world.playground.ground(Playground.SANDBOX + Vector2(-Playground.SANDBOX_SIZE.x * 0.5 - 0.8, 0.5)))
		h.face(spot.position, true)
		host_say("Drei Schätze sind hier drin. Ich sag dir, ob's heiß oder kalt ist!", 3.5)
	set_info("Lauf herum und grab, wo du stehst")
	later(8.0, func() -> void: set_info(""))
	_ring = GameFx.spot(world, minf(cell_size().x, cell_size().y) * 0.5, Color(0.36, 0.2, 0.06, 0.7), 0.09, 0.22)
	_update_score()


## The ring lies where one would dig.
func _process(_delta: float) -> void:
	if not active or not is_instance_valid(_ring):
		return
	var h := host()
	if h:
		h.face(actor.global_position)
	var c := cell_at(actor.global_position)
	_ring.visible = state == "play" and c.x >= 0 and not dug.has(c)
	if _ring.visible:
		_ring.global_position = cell_center(c) + Vector3(0, 0.15, 0)      # on the sand in the box


func _update_score() -> void:
	set_score("%d von 3 Schätzen" % found.size())
	var dots: Array[int] = []
	for i in TRIES:
		dots.append(GameHud.Pips.HIT if i < TRIES - tries else GameHud.Pips.LEFT)
	set_pips(dots)


func dig() -> void:
	if not active or state != "play" or tries <= 0:
		return
	var c := cell_at(actor.global_position)
	if c.x < 0:
		host_say("Hier im Sandkasten!", 2.0)
		return
	if dug.has(c):
		Sound.play("click", actor.global_position)
		return
	dug[c] = true
	tries -= 1
	actor.face(cell_center(c) + Vector3(0, 0, 1), true)
	actor.play_anim("dig", 1.2)
	Sound.play("dig", actor.global_position, 2.0)
	GameFx.burst(world, "sand", cell_center(c) + Vector3(0, 0.2, 0), Vector3.UP, 1.2)
	_mark(c)
	if hidden.has(c):
		var what: int = hidden[c]
		hidden.erase(c)
		if what < 0:
			found.append("einen rostigen Schlüssel mit Trollgesicht")
			GameState.set_stat("rusty_key_found", 1)
			actor.add_item("rusty_key")
			GameState.toast.emit("Ein rostiger Schlüssel mit einem kleinen Trollgesicht! Wem der wohl gehört?", "info")
			host_say("Ein Trollschlüssel! Den kennt bestimmt Bruno unter der Steinbrücke!", 3.5)
		else:
			found.append(FINDS[what])
			if FINDS[what].ends_with("Münze"):
				GameState.add_money(50, "Schatzsuche")
			GameState.toast.emit("Gefunden: %s!" % FINDS[what], "info")
			host_say("Juhu, ein Schatz!", 2.0)
		actor.emote("happy")
		Sound.play("coin", actor.global_position)
		GameFx.burst(world, "star", cell_center(c) + Vector3(0, 0.4, 0), Vector3.UP, 1.4)
		pop("Ein Schatz!", cell_center(c) + Vector3(0, 1.2, 0), UiTheme.GOLD, 52)
	else:
		var d := 99
		for h: Vector2i in hidden:
			d = mini(d, maxi(absi(h.x - c.x), absi(h.y - c.y)))
		host_say("Heiß! Ganz nah!" if d <= 1 else ("Warm …" if d == 2 else "Kalt, eiskalt."), 2.5)
		pop("heiß" if d <= 1 else ("warm" if d == 2 else "kalt"), cell_center(c) + Vector3(0, 1.2, 0), heat_colour(d), 52)
		_heat(c, d)
	_update_score()
	if hidden.is_empty() or tries <= 0:
		_finish()


## The hole somebody dug, with the sand thrown up round it.
func _mark(c: Vector2i) -> void:
	var kit := MeshKit.new()
	kit.smooth = true
	kit.lathe(PackedVector2Array([Vector2(0.5, 0.1), Vector2(0.42, 0.15), Vector2(0.34, 0.185), Vector2(0.27, 0.17)]), 22, PlaygroundModels.SAND)
	kit.lathe(PackedVector2Array([Vector2(0.27, 0.17), Vector2(0.2, 0.135), Vector2(0.0, 0.125)]), 22, PlaygroundModels.SAND_DARK.darkened(0.28))
	kit.sphere(Vector3(0.42, 0.12, 0.22), Vector3(0.24, 0.13, 0.2), PlaygroundModels.SAND, 8, 16)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.rotation.y = rng.randf() * TAU
	mi.position = cell_center(c)
	world.add_child(mi)
	marks.append(mi)


## A little pennant in every hole: red where it is hot, yellow for warm, blue for cold, so one remembers.
func _heat(c: Vector2i, d: int) -> void:
	heat[c] = d
	var col := heat_colour(d)
	var kit := MeshKit.new()
	kit.rod(Vector3.ZERO, Vector3(0, 0.62, 0), 0.012, 0.01, 6, Color("d2ac78"))
	kit.use("canvas")
	kit.tri_c(Vector3(0, 0.61, 0), Vector3(0, 0.4, 0), Vector3(0.3, 0.5, 0), Color(col, 1), Color(col, 1), Color(col, 0.3))
	kit.tri_c(Vector3(0, 0.61, 0), Vector3(0.3, 0.5, 0), Vector3(0, 0.4, 0), Color(col, 1), Color(col, 0.3), Color(col, 1))
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	world.add_child(mi)
	mi.global_position = cell_center(c) + Vector3(-0.1, 0.1, -0.05)
	marks.append(mi)


static func heat_colour(d: int) -> Color:
	return Color("ff5a3c") if d <= 1 else (Color("ffc24a") if d == 2 else Color("6ab8ff"))


func _finish() -> void:
	state = "done"
	GameState.set_stat_max("dig_best", found.size())
	var won := found.size() >= 2
	var list := ", ".join(found) if not found.is_empty() else "nichts"
	end_after(1.8, {"won": won, "joy": 22.0 if won else 10.0,
		"text": "Du hast %s gefunden. %s" % [list, "Ein echter Schatzsucher!" if won else "Beim nächsten Mal klappt's!"]})


func cleanup() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	if is_instance_valid(spot):
		spot.queue_free()
	for m in marks:
		if is_instance_valid(m):
			m.queue_free()
	marks.clear()
