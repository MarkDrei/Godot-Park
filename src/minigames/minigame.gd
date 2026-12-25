class_name Minigame
extends Node3D
## Base class for minigames (doc/minigames.md): start and end, rewards, the camera, the one main
## action, the HUD (GameHud) and what the world answers with (GameFx). How to design one:
## .claude/skills/minigame-design/SKILL.md.

signal finished(result: Dictionary)

var game: Game
var world: World
var actor: Actor
var title := "Minispiel"
var host_id := ""            # NPC who offers the game ("" = none)
var host_needed := true      # false: the game goes without its host (who only speaks in it)
var host_near := 0.0         # > 0: the host must be this close to the start spot
var start_pos := Vector3.INF # the start spot (Gameplay._spot), if the game has one
var cost := 0                # entry fee in cents
var replay := true           # the result offers another round
## The games that are on: mostly none, or one.
static var running: Array[Minigame] = []
var active := false:
	set(on):
		active = on
		running.erase(self)
		if on:
			running.append(self)
		_doze()
var free_roam := false        # player keeps walking around (no camera takeover)
var host_stays := false        # free roam, but the host has a part in it and goes nowhere
var slim := false             # … or drives in a small field: only stick and pedals, no panels of the open world
var hud: GameHud
var scene: Node3D             # what a game puts into the world for one round goes in here: gone at its end
var session := 0              # counts starts; delayed callbacks check it (see end_after)
## The game's random numbers: seeded from the global RNG at every start, so a game follows the
## dev option seed=N (and the scenario tests' seed per test).
var rng := RandomNumberGenerator.new()
## The main action (main_button) is held down right now.
var holding := false
## A tap or click anywhere into the view is the main action too. False where it means something
## else (a cup, a field, a mole).
var tap_anywhere := true
var _home := Vector3.INF      # where the player stood at the start (go_home)
var _clear := []              # [place, radius, who may stay]: nobody else is seen there (keep_clear)
var _sent_off: Array[Actor] = []
var _signs: Array[Label3D] = []      # signs put away (hide_signs)
var _main: Button
var _start_frame := -100      # the key press that started the game must not count in it
var _tick := -1               # last second counted down aloud (show_time)
var _view_from := Vector3.INF       # the camera's place and target (look, glide)
var _view_at := Vector3.ZERO
var _fov := 62.0

# The HUD's parts under their old names (tests and the driving jobs read them).
var _cue: Label:
	get: return hud.cue if is_instance_valid(hud) else null
var _info_label: Label:
	get: return hud.info_label if is_instance_valid(hud) else null
var _line_label: Label:
	get: return hud.line_label if is_instance_valid(hud) else null


## Works also while nobody plays it (the cinema shows its film every evening).
var never_rests := false


## Sixty games that wait for a player cost nothing in a frame.
func _doze() -> void:
	set_process(active or never_rests)
	set_physics_process(active)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		running.erase(self)
	elif what == NOTIFICATION_READY:
		_doze()


func setup(g: Game) -> void:
	game = g
	world = g.world
	world.add_child(self)


## Override: description for the task board / dialogs.
func describe() -> String:
	return ""


## Override: the game's notebook goal is reached (task board, no more blue quest ring).
func goal_done() -> bool:
	return false


## What the host offers when talked to: the game itself by default.
func host_options(player: Actor, npc: Actor) -> Array:
	if not can_start(player):
		return []
	return [{"text": talk_option(player, npc), "action": func() -> void: try_start(player)}]


## The option the host offers when talked to (with the price). Override for another line.
func talk_option(_player: Actor, _npc: Actor) -> String:
	if cost > 0:
		return "Spielen: %s (%s)" % [title, GameState.format_money(cost)]
	return "Spielen: %s" % title


func host() -> Actor:
	return world.find_actor(host_id) if host_id != "" else null


## The host speaks. When the game takes over the camera, the host's head is near the top
## of the picture or outside it, where a speech bubble would be cut off: the line goes under the
## game's panel instead.
func host_say(text: String, duration := 3.0) -> void:
	var h := host()
	if h == null:
		return
	if free_roam or not is_instance_valid(hud):
		h.say(text, duration)
		return
	h.last_said = text
	hud.say("%s: „%s“" % [h.display_name, text], duration)
	Voice.host(h.voice(), text)


## Host present (near the start spot for host_near) and not controlled by the player?
func host_available() -> bool:
	if host_id == "" or not host_needed:
		return true
	var h := host()
	if h == null or h.inside or not h.visible or h.controlled or (world.burg and world.burg.in_show(h)):
		return false
	return host_near <= 0.0 or start_pos == Vector3.INF \
		or h.ground_pos().distance_to(Vector2(start_pos.x, start_pos.z)) < host_near


## Why the game can't start now (shown with its start spot).
func unavailable_text() -> String:
	var h := host()
	if h and world.burg and world.burg.in_show(h):
		return "%s reitet gerade" % h.display_name
	return "%s ist nicht da" % (h.display_name if h else "niemand")


## Why `a` can't start the game here ("" = nothing in the way); shown with its start spot.
func blocked_text(_a: Actor) -> String:
	return "" if host_available() else unavailable_text()


func can_start(a: Actor) -> bool:
	return a.is_human() and not active


func try_start(a: Actor) -> void:
	if active:
		return
	if cost > 0 and not GameState.spend(cost):
		return
	start(a)


func start(a: Actor) -> void:
	actor = a
	active = true
	session += 1
	rng.seed = randi()
	holding = false
	_main = null
	_tick = -1
	_view_from = Vector3.INF
	_start_frame = Engine.get_process_frames()
	if a.seat:
		a.stand_up()
	a.stop_moving()
	_home = a.global_position
	_clear = []
	if not free_roam:
		game.player.input_enabled = false
		UI.set_modal("minigame")
		UI.show_hud(false)
		_fov = game.camera.fov
		for o in world.actors:
			if o.rig and o.rig.is_speaking():
				o.rig.hush()
	scene = Node3D.new()
	add_child(scene)
	if slim:
		UI.slim_hud(true)
	hud = GameHud.new(title, free_roam and not slim)
	hud.theme = UI.theme
	UI.minigame_root.add_child(hud)
	hud.quit_button = UiTheme.button_node("Beenden", func() -> void: quit(), 17)
	hud.quit_button.focus_mode = Control.FOCUS_NONE
	if free_roam and not slim:
		hud.buttons.add_child(hud.quit_button)   # the clock panel takes the top right corner
	else:
		hud.quit_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		hud.quit_button.position = Vector2(-122, 14)
		hud.add_child(hud.quit_button)
	UI.place_achievement()
	var h := host()
	if h and h.brain and host_needed:   # a host who is only on the radio goes on with their day
		h.brain.suspend()
	begin()


## Ends the game after a short pause (to show the outcome), unless it was quit or
## restarted meanwhile: a stale timer must not end the next game.
func end_after(secs: float, result: Dictionary) -> void:
	var s := session
	await get_tree().create_timer(secs, false).timeout
	if active and session == s:
		end(result)


## True while the game started in session `s` is still running.
func still_running(s: int) -> bool:
	return active and session == s


## Runs `what` in `secs` seconds if the same round is still going on.
func later(secs: float, what: Callable) -> void:
	var s := session
	get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		if still_running(s):
			what.call())


## Override: game-specific setup.
func begin() -> void:
	pass


## Ends the game. result: {"won": bool, "money": cents, "joy": float, "text": String, "quit": bool}
func end(result: Dictionary) -> void:
	if not active:
		return
	active = false
	holding = false
	cleanup()
	_clear = []
	_let_back()
	for l in _signs:
		if is_instance_valid(l):
			l.visible = true
	_signs.clear()
	if is_instance_valid(scene):
		scene.queue_free()
	if hud:
		hud.queue_free()
		hud = null
	_main = null
	if not free_roam:
		game.camera.end_override()
		game.camera.fov = _fov
		game.player.input_enabled = true
		UI.clear_modal("minigame")
		UI.show_hud(true)
	if slim:
		UI.slim_hud(false)
	var h := host()
	if h and h.brain and host_needed:
		h.brain.resume()
	var money: int = result.get("money", 0)
	var won: bool = result.get("won", false)
	actor.needs.cheer(result.get("joy", 15.0))
	if not result.get("quit", false):
		actor.emote("happy" if won else "note")
		if won and actor.visible and actor.vehicle == null:
			actor.play_anim("cheer", 1.8)
			GameFx.burst(world, "confetti", actor.global_position + Vector3(0, 2.3, 0))
		Sound.play("success" if won else "click")
	if money > 0:
		GameState.add_money(money, title)
	if result.has("text"):
		var a := actor
		var options := [{"text": "Weiter", "id": "", "focus": true}]
		if replay and not free_roam and can_start(a) and blocked_text(a) == "" and GameState.money >= cost:
			options.append({"text": "Nochmal" + (" (%s)" % GameState.format_money(cost) if cost > 0 else ""), "id": "again"})
		UI.dialog(title, result["text"], options, func(id: String) -> void:
			if id == "again":
				_again.call_deferred(a))
		Voice.dialog(title, result["text"], host_id, true)   # only the host's quoted words
	finished.emit(result)


## "Nochmal" in the result: straight into the next round.
func _again(a: Actor) -> void:
	if a == game.player.actor and can_start(a) and blocked_text(a) == "" and not Gameplay.any_active():
		try_start(a)


## Override: remove game objects.
func cleanup() -> void:
	pass


## The player gives up: back to walking at once, no dialog.
func quit() -> void:
	end({"won": false, "joy": 3.0, "quit": true})


# --- The main action ------------------------------------------------------------------------
# Four gestures are enough for every game (doc/minigames.md): tap when two things meet; hold for
# strength and let go; hold to steer; drag (mouse, keys) to aim. All of them are this one button,
# E, the space bar, the gamepad's A, or a finger anywhere in the view.

## The game's big button. act() runs when it goes down, let_go() when it comes up.
func main_button(text: String, width := 240) -> Button:
	_main = hud.add_button(text, func() -> void: pass, width, "E", true)
	_main.button_down.connect(press_down)
	_main.button_up.connect(let_up)
	return _main


func press_down() -> void:
	if not active or holding or Engine.get_process_frames() - _start_frame < 3:
		return
	holding = true
	hud.pressed()
	act()


func let_up() -> void:
	if not holding:
		return
	holding = false
	if active:
		let_go()


## Override: the main action went down.
func act() -> void:
	pass


## Override: the main action came up again.
func let_go() -> void:
	pass


## The game's main button: "Aktion" (E / gamepad A) or the space bar, without key repeat.
static func primary_pressed(event: InputEvent) -> bool:
	if event.is_action_pressed("interact"):
		return true
	var k := event as InputEventKey
	return k != null and k.pressed and not k.echo and k.keycode == KEY_SPACE


static func primary_released(event: InputEvent) -> bool:
	if event.is_action_released("interact"):
		return true
	var k := event as InputEventKey
	return k != null and not k.pressed and k.keycode == KEY_SPACE


## A left click (or a tap) into the game's view, not on a button or panel.
static func clicked(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	return mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not UI.point_blocked(mb.position)


static func unclicked(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	return mb != null and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT


## How far a finger dragged (or the mouse with its button down), in canvas pixels.
static func dragged(event: InputEvent) -> Vector2:
	var sd := event as InputEventScreenDrag
	if sd:
		return sd.relative
	var mm := event as InputEventMouseMotion
	if mm and mm.device != InputEvent.DEVICE_ID_EMULATION and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return mm.relative
	return Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not active or free_roam:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		quit()
		return
	if Engine.get_process_frames() - _start_frame < 3:
		return   # still the press that started the game
	if _main:
		if primary_pressed(event) or (tap_anywhere and clicked(event)):
			press_down()
		elif primary_released(event) or (tap_anywhere and unclicked(event)):
			let_up()
		if not active:
			return
	if dragged(event) != Vector2.ZERO:
		hud.busy()
	game_input(event)


## Override for further keyboard/mouse/touch input during the game.
func game_input(_event: InputEvent) -> void:
	pass


# --- HUD ------------------------------------------------------------------------------

func set_score(text: String) -> void:
	if is_instance_valid(hud):
		hud.set_score(text)


## A line in the panel that stays (where to drive, what the customer wants). How to play goes
## into hint().
func set_info(text: String) -> void:
	if is_instance_valid(hud):
		hud.set_info(text)


## How to play: one short line above the button ("Halten hebt die Lanze"), gone once the player
## has done it (learned()). No keys (they are on the button) and never "press now".
func hint(text: String) -> void:
	if is_instance_valid(hud):
		hud.set_hint(text)


func learned() -> void:
	if is_instance_valid(hud):
		hud.learned()


func remind() -> void:
	if is_instance_valid(hud):
		hud.remind()


## The tries as dots (GameHud.Pips.LEFT, HIT, MISS, PERFECT).
func set_pips(states: Array[int]) -> void:
	if is_instance_valid(hud):
		hud.pips.show_states(states)


## A word or number where it happened: a place in the world or on the screen.
func pop(text: String, at: Variant, colour := UiTheme.CREAM, size := 40) -> void:
	if is_instance_valid(hud):
		hud.pop(text, at, colour, size)


## A big word: a countdown, the end. Never "now!": the moment has to be seen in the scene.
func set_cue(text: String, colour := UiTheme.GOLD, x := 0.5, y := 0.3) -> void:
	if is_instance_valid(hud):
		hud.set_cue(text, colour, x, y)


## How much of a ride is done (0..1), below 0: no bar.
func show_progress(value: float) -> void:
	if is_instance_valid(hud):
		hud.set_bar(value)


## The time left as a bar; it turns red and ticks at the end.
func show_time(left: float, total: float) -> void:
	if not is_instance_valid(hud):
		return
	hud.set_bar(clampf(left / total, 0.0, 1.0), left < 5.5)
	var s := ceili(left)
	if s != _tick:
		_tick = s
		if s > 0 and s <= 5:
			Sound.play("tick", null, -8.0)


## Another button; returns it. `key` is shown on it where there is a keyboard.
func add_button(text: String, cb: Callable, width := 150, key := "") -> Button:
	return hud.add_button(text, cb, width, key)


## A button that is held (steering a crane, turning a telescope).
func hold_button(text: String, down: Callable, up: Callable, width := 110, key := "") -> Button:
	var b := hud.add_button(text, func() -> void: pass, width, key)
	b.button_down.connect(down)
	b.button_up.connect(up)
	return b


func clear_buttons() -> void:
	if is_instance_valid(hud):
		hud.clear_buttons()
	_main = null


# --- Camera -------------------------------------------------------------------------------

## The camera at `from` looking at `at`, at once.
func look(from: Vector3, at: Vector3) -> void:
	_view_from = from
	_view_at = at
	game.camera.set_override(Transform3D(Basis(), from).looking_at(at, Vector3.UP))


## The camera moves towards that view (call it every frame); the first call jumps there.
func glide(from: Vector3, at: Vector3, delta: float, rate := 4.0) -> void:
	if _view_from == Vector3.INF:
		look(from, at)
		return
	var k := 1.0 - exp(-delta * rate)
	look(_view_from.lerp(from, k), _view_at.lerp(at, k))


## The camera's opening angle (62 is normal, smaller is a telephoto lens); back to normal at the end.
func zoom(fov: float, delta := -1.0, rate := 5.0) -> void:
	game.camera.fov = fov if delta < 0.0 else lerpf(game.camera.fov, fov, 1.0 - exp(-delta * rate))


## A jolt: something hit hard.
func kick(amount := 0.25) -> void:
	game.camera.shake(amount)


# --- Shared helpers ---------------------------------------------------------------

## Nobody strolls through the picture: passers-by within `radius` of `at` are not to be seen until the game ends. The
## player, the host and `cast` stay.
func keep_clear(at: Vector3, radius: float, cast: Array[Actor] = []) -> void:
	_clear.append([at, radius, cast])
	_send_off()


## The world's signs near `at` are put away until the game ends (seen from above they lie on what one plays with).
func hide_signs(at: Vector3, radius: float) -> void:
	for n in world.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.visible and l.global_position.distance_to(at) < radius:
			l.visible = false
			_signs.append(l)


func _send_off() -> void:
	for c: Array in _clear:
		for a in world.actors_near(c[0], c[1]):
			if a.visible and a != actor and a.actor_id != host_id and a not in (c[2] as Array) and a.vehicle == null:
				a.visible = false
				_sent_off.append(a)


## Those who have walked on (or all, once the game is over) are seen again.
func _let_back() -> void:
	for a in _sent_off.duplicate():
		var inside := false
		if is_instance_valid(a):
			for c: Array in _clear:
				inside = inside or a.global_position.distance_to(c[0]) < float(c[1]) + 0.6
			if not inside and not a.inside:
				a.visible = true
		if not inside:
			_sent_off.erase(a)


func _physics_process(_delta: float) -> void:
	if active and not _clear.is_empty() and Engine.get_physics_frames() % 12 == 0:
		_let_back()
		_send_off()


## The player back where the game was started, themselves again: visible, walking, nothing in the hand.
func go_home() -> void:
	actor.puppet = {}
	actor.custom_motion = false
	actor.visible = true
	if _home != Vector3.INF:
		actor.teleport(_home)


## Puts a mesh on the scene.
func put(mesh: Mesh, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	scene.add_child(mi)
	mi.global_transform = at
	return mi


## A light over the game for a place in the shade.
func lamp(at: Vector3, energy := 1.4, reach := 4.0, colour := Color("ffe9c4")) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	scene.add_child(l)
	l.global_position = at
	return l


## The people around react to what happened: they clap and cheer, or groan.
func crowd(good: bool, at := Vector3.INF, radius := 16.0) -> void:
	var p := actor.global_position if at == Vector3.INF else at
	Sound.play("cheer" if good else "aww", p, -4.0 if good else -8.0)
	for a in world.actors_near(p, radius):
		if a != actor and a.is_human() and not a.inside and a.visible and not a.custom_motion and not a.is_moving() and a.seat == null:
			a.play_anim("cheer" if good and rng.randf() < 0.5 else ("clap" if good else "idle"), 1.6)


## From 0 to 1 in `secs` seconds and back again, over and over.
static func there_and_back(t: float, secs: float) -> float:
	return pingpong(t / secs, 1.0)
