class_name CoastFishingContest
extends Minigame
## Angelwettbewerb with Fischerin Gesche (doc/moewenbucht.md): 90 seconds on the pier head, who catches more? One
## fishes as always (Gathering: the float goes under when a fish bites; the surf rod bites sooner), Gesche beside the
## player with a float of her own, both floats in view. The player keeps moving (free roam); leaving the pier head
## ends it.

const DURATION := 90.0
const SPOT := Vector2(-7.6, 251.2)       # the player's place (a fishing place of CoastSpots)
const GESCHE_SPOT := Vector2(-5.1, 251.2)
const OUT := Vector2(-2.0, 4.0)          # both cast that way
const HER_BITE := 0.9                    # seconds until she pulls

var t := 0.0
var duration := DURATION
var mine := 0
var hers := 0
var _start_count := 0
var _her_next := 0.0
var _her_line: FishingLine
var _her_pull := -1.0
var done := false


func _init() -> void:
	title = "Angelwettbewerb"
	host_id = "gesche"
	cost = 100
	free_roam = true
	host_stays = true
	slim = true


func describe() -> String:
	return "Wettangeln gegen Fischerin Gesche auf dem Brückenkopf: anderthalb Minuten, wer fängt mehr? Angel mitbringen, 1 €."


func goal_done() -> bool:
	return GameState.stat("fishing_contest_wins") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func blocked_text(a: Actor) -> String:
	if Items.tool_tier(a.inventory, "rod") == 0:
		return "erst eine Angel besorgen"
	return "" if host_available() else unavailable_text()


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Wettangeln auf der Seebrücke (%s)" % GameState.format_money(cost)


func begin() -> void:
	t = 0.0
	done = false
	duration = DURATION if duration <= 0.0 else duration
	hers = 0
	mine = 0
	_start_count = GameState.stat("fish_caught")
	_her_next = rng.randf_range(9.0, 15.0)
	_her_pull = -1.0
	var y := CoastLayout.PIER_Y
	actor.teleport(Vector3(SPOT.x, y, SPOT.y))
	actor.face(Vector3(SPOT.x + OUT.x, 0, SPOT.y + OUT.y), true)
	game.camera.look_along(actor.yaw, 0.5, 30.0)
	var h := host()
	if h:
		h.teleport(Vector3(GESCHE_SPOT.x, y, GESCHE_SPOT.y))
		h.face(Vector3(GESCHE_SPOT.x + OUT.x, 0, GESCHE_SPOT.y + OUT.y), true)
		h.set_item("rod")
		h.anim = "fish"
		_cast_hers()
	host_say("Anderthalb Minuten! Wer mehr fängt, gewinnt. Los geht's!", 3.0)
	_update_score()


func _cast_hers() -> void:
	var h := host()
	if h:
		_her_line = FishingLine.cast(h, Vector3(GESCHE_SPOT.x + OUT.x, 0, GESCHE_SPOT.y + OUT.y), world)


func _update_score() -> void:
	set_score("Du %d : %d Gesche" % [mine, hers])


func _process(delta: float) -> void:
	if not active or done:
		return
	t += delta
	show_time(maxf(duration - t, 0.0), duration)
	var caught := GameState.stat("fish_caught") - _start_count
	if caught > mine:
		pop("+1", actor.global_position + Vector3(0, 2.4, 0), UiTheme.GOLD, 52)
	mine = caught
	_her_next -= delta
	if _her_next <= 0.0 and _her_pull < 0.0:
		_her_pull = 0.0
		if is_instance_valid(_her_line):
			_her_line.bite()
	if _her_pull >= 0.0:
		_her_pull += delta
		if _her_pull >= HER_BITE:
			_her_catch()
	_update_score()
	var p := actor.ground_pos()
	if p.distance_to(CoastLayout.PIER_HEAD) > 12.0:
		done = true
		end({"won": false, "joy": 2.0, "text": "Du hast den Brückenkopf verlassen – das Wettangeln ist vorbei."})
		return
	if t >= duration:
		_finish()


func _her_catch() -> void:
	hers += 1
	_her_pull = -1.0
	_her_next = rng.randf_range(11.0, 18.0)
	var h := host()
	if h:
		h.play_anim("throw", 0.6)
		pop("+1", h.global_position + Vector3(0, 2.4, 0), UiTheme.CREAM, 46)
	if is_instance_valid(_her_line):
		_her_line.pull_out(["herring", "mackerel", "plaice", "cod"][rng.randi() % 4])
	later(1.4, func() -> void:
		if not done:
			_cast_hers())


func _finish() -> void:
	done = true
	var won := mine > hers
	if won:
		GameState.add_stat("fishing_contest_wins")
		crowd(true)
	end_after(0.8, {"won": won, "money": 300 if won else 0, "joy": 20.0 if won else 10.0,
		"text": "%d Fische gegen %d.\n\nGesche: „%s“" % [mine, hers, "Na sowas! Du angelst ja wie eine Fischerin." if won
			else ("Unentschieden – noch eine Runde?" if mine == hers else "Übung macht den Fischer. Komm wieder!")]})


func cleanup() -> void:
	if is_instance_valid(_her_line):
		_her_line.queue_free()
	_her_line = null
	var h := host()
	if h:
		h.set_item("")
		h.anim = "idle"
