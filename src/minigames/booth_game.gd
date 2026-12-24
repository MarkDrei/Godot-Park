class_name BoothGame
extends Minigame
## A game at a booth of the Kirmes (doc/kirmes.md), seen by the player across the counter; the host waits beside the
## booth and calls out. It pays out tickets (the Kirmes's second currency, redeemed at the prize counter) and
## stamps the stamp card.

var booth := ""              # FairBuilder.BOOTHS kind (and stamp id)
var tickets := 0             # won in this round
var pace := 1.0              # how fast things move (tests slow them down)
var _root: Node3D            # the game's own things (the scene)
var _host_moved := false     # the host stepped aside for the game (back to the post after it)


func fair() -> Fair:
	return world.fair


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.fair != null


func host_available() -> bool:
	return Fair.open_now(world) and super()


func unavailable_text() -> String:
	return "geschlossen" if not Fair.open_now(world) else super()


func begin() -> void:
	tickets = 0
	pace = 1.0
	_root = scene
	actor.teleport(lp(0, 0, 2.3))
	actor.face(lp(0, 0, -1.0), true)
	actor.visible = false
	keep_clear(lp(0, 0, 2.6), 2.2)
	lamp(lp(0.9, 2.55, 1.3), 1.5, 5.0, Color(1.0, 0.9, 0.74))      # the wares stand in the awning's shade
	_show_deco(false)
	move_host_aside()
	var cam := camera()
	look(cam[0], cam[1])
	zoom(cam[2])
	booth_begin()


## [eye, target, lens] of the camera: the player's eyes at the counter.
func camera() -> Array:
	return [lp(0, 1.78, 2.35), lp(0, 1.5, -0.6), 48.0]


## Where the host waits during the game: outside beside the booth, out of the picture (in
## the booth they stood right between the player and the targets).
func host_spot() -> Vector3:
	return lp(3.4, 0, 2.3)


func move_host_aside() -> void:
	_host_moved = false
	var h := host()
	var post: Array = fair().posts.get(booth, [])
	if h == null or post.is_empty() or h.global_position.distance_to(post[0]) > 3.0:
		return
	h.stop_moving()
	h.teleport(host_spot())
	h.face(actor.global_position, true)
	_host_moved = true


func _host_back() -> void:
	var h := host()
	var post: Array = fair().posts.get(booth, []) if world.fair else []
	if not _host_moved or h == null or post.is_empty():
		return
	_host_moved = false
	var p: Vector3 = post[0]
	h.teleport(p)
	h.face(p + Vector3(sin(post[1]), 0, cos(post[1])), true)


## The booth's forward (towards the customer) and right, and a point in its own frame
## (x right, y up from the ground, z towards the customer; the counter is at z 1.4).
func fwd() -> Vector3:
	var yaw: float = fair().booths[booth]["yaw"]
	return Vector3(sin(yaw), 0, cos(yaw))


func right() -> Vector3:
	var yaw: float = fair().booths[booth]["yaw"]
	return Vector3(cos(yaw), 0, -sin(yaw))


func center() -> Vector3:
	var b: Dictionary = fair().booths[booth]
	return (b["pos"] as Vector3) - fwd() * 2.4


func lp(x: float, y: float, z: float) -> Vector3:
	var c := center()
	return Vector3(c.x, world.map.height_at(c.x, c.z), c.z) + right() * x + Vector3.UP * y + fwd() * z


## A world position in the booth's own frame.
func local(p: Vector3) -> Vector3:
	var d := p - lp(0, 0, 0)
	return Vector3(d.dot(right()), d.y, d.dot(fwd()))


func basis() -> Basis:
	var yaw: float = fair().booths[booth]["yaw"]
	return Basis(Vector3.UP, yaw)


func add_prop(mesh: Mesh, p: Vector3) -> MeshInstance3D:
	return put(mesh, Transform3D(basis(), p))


## The tickets so far, and what is left as dots.
func show_tickets() -> void:
	set_score("1 Ticket" if tickets == 1 else "%d Tickets" % tickets)


## Tickets won right now: they pop up where that happened.
func win_tickets(n: int, at: Vector3, big := false) -> void:
	tickets += n
	pop("+%d" % n if n < 100 else str(n), at, UiTheme.GOLD, 66 if big else 50)
	Sound.play("coin", null, -6.0)
	show_tickets()


## Ends the round after a moment: tickets, stamp, the result dialog.
func finish_round(text: String, won: bool, delay := 1.4) -> void:
	if tickets > 0:
		text += "\n\nDu gewinnst %d Ticket%s." % [tickets, "" if tickets == 1 else "s"]
	end_after(delay, {"won": won, "joy": 12.0 + tickets * 1.5, "text": text, "tickets": tickets})


func end(result: Dictionary) -> void:
	if active:
		var n: int = result.get("tickets", 0)
		if n > 0:
			GameState.add_tickets(n, title)
		if result.has("tickets"):
			FairPass.stamp(booth)
	super(result)


## The booth's own wares (the decoration) give way to the game's things.
func _show_deco(on: bool) -> void:
	var d: Node3D = fair().booth_deco.get(booth) if world.fair else null
	if d:
		d.visible = on


func cleanup() -> void:
	_show_deco(true)
	_host_back()
	booth_end()
	go_home()


# --- Override --------------------------------------------------------------------------

func booth_begin() -> void:
	pass


func booth_end() -> void:
	pass


func goal_done() -> bool:
	return FairPass.has(booth)
