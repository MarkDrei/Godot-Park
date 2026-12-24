class_name BurgBet
extends Minigame
## Wetten at Wettmeister Gernot (doc/burg.md): bet 1, 2 or 5 € on Ritter Eckhard (the favourite, 1,5 ×) or Knappe
## Till (3 ×), then watch them fight in the sword ring: who first lands three hits wins. Cheering for one's
## fighter gives him a little heart. Three won bets: "Glückliches Händchen".

const ODDS := {"eckhard": 1.5, "till": 3.0}
const FAVOUR := 0.62            # Eckhard's chance of landing a hit
const HEART := 0.05             # … shifted by this much at most when the player cheers
const BLOW := 0.78              # seconds per blow
const REST := 0.9               # … and between two rounds
const WINS := 3
const REACH := 0.78             # metres from the middle to each fighter

var pick := ""
var stake := 0
var hits := {"eckhard": 0, "till": 0}
var state := "pick"             # pick, stake, fight, done
var t := 0.0
var ring := Vector3.ZERO
var fighters := {}
var pace := 1.0
var spirit := 0.0               # how loud the player cheers, 0..1
var _root: Node3D
var _swords := {}
var _shields := {}
var _crowd: Array[GameExtra] = []
var _blows: Array = []          # this round: [who strikes, whether it lands]
var _blow := -1
var _rest := 0.0
var _struck := false
var _back := {"eckhard": 0.0, "till": 0.0}     # staggering back, 1 … 0
var _turn := 0.0
var _winner := ""


func _init() -> void:
	title = "Schwertkampf-Wette"
	host_id = "gernot"


func describe() -> String:
	return "Wette bei Gernot auf Eckhard oder Till und feuere ihn im Ring an."


func goal_done() -> bool:
	return GameState.stat("bets_won") >= 3


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Auf den Schwertkampf wetten"


func begin() -> void:
	var p := BurgLayout.place("sword_ring")
	ring = Vector3(p.x, world.map.walk_height(p.x, p.y), p.y)
	pick = ""
	stake = 0
	hits = {"eckhard": 0, "till": 0}
	state = "pick"
	t = 0.0
	spirit = 0.0
	_blows = []
	_blow = -1
	_winner = ""
	_back = {"eckhard": 0.0, "till": 0.0}
	_root = Node3D.new()
	add_child(_root)
	for id: String in ["eckhard", "till"]:
		var f := world.find_actor(id)
		f.inside = false
		f.visible = true
		if f.brain:
			f.brain.suspend()
		f.set_item("")
		f.stop_moving()
		f.custom_motion = true
		fighters[id] = f
		var col: Color = BurgModels.RED if id == "eckhard" else BurgModels.BLUE
		_swords[id] = _thing(BurgModels.sword())
		_shields[id] = _thing(BurgModels.heater_shield(col, Color("f1ede2")))
	# People at the fence behind the ring, the player among them.
	_crowd.clear()
	var who := RandomNumberGenerator.new()
	who.seed = 11
	for k in 6:
		var a := -PI / 2 + (k - 2.5) * 0.24 + (0.12 if k > 2 else -0.12)
		var x := GameExtra.new(GameExtra.somebody(who, true))
		_root.add_child(x)
		var at := ring + Vector3(cos(a) * 6.75, 0, sin(a) * 6.75)
		at.y = world.map.walk_height(at.x, at.z)
		x.place(at, atan2(ring.x - at.x, ring.z - at.z))
		_crowd.append(x)
	actor.teleport(ring + Vector3(0, 0, -6.75))
	actor.face(ring, true)
	look(ring + Vector3(0, 1.55, 5.6), ring + Vector3(0, 1.0, 0))
	zoom(36.0)
	host_say("Wer gewinnt heute? Eckhard ist Favorit, aber Till hat Herz.", 4.0)
	set_info("Auf wen setzt du?")
	add_button("Eckhard\nzahlt 1,5-fach", func() -> void: choose("eckhard"), 250, "1")
	add_button("Till\nzahlt 3-fach", func() -> void: choose("till"), 250, "2")
	hud.buttons.add_theme_constant_override("separation", 90)
	_pose(0.0)


func _thing(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_root.add_child(mi)
	return mi


func choose(id: String) -> void:
	if state != "pick":
		return
	pick = id
	state = "stake"
	clear_buttons()
	hud.buttons.add_theme_constant_override("separation", 14)
	set_info("Wie viel auf %s?" % _short(id))
	Sound.play("heave", (fighters[id] as Actor).global_position, 0.0, 1.0 if id == "eckhard" else 1.25)
	for cents: int in [100, 200, 500]:
		add_button(GameState.format_money(cents), func() -> void: bet(cents), 150, str([100, 200, 500].find(cents) + 1))


func _short(id: String) -> String:
	return "Eckhard" if id == "eckhard" else "Till"


func bet(cents: int) -> void:
	if state != "stake":
		return
	if not GameState.spend(cents):
		return
	stake = cents
	state = "fight"
	t = 0.0
	_rest = 1.0
	clear_buttons()
	set_info("")
	host_say("Die Wetten sind geschlossen!", 2.0)
	main_button("Los, %s!" % _short(pick))
	hint("Anfeuern macht %s Mut" % _short(pick))
	_update_score()


func _update_score() -> void:
	set_score("Eckhard %d : %d Till" % [hits["eckhard"], hits["till"]])


func act() -> void:
	if state != "fight":
		return
	spirit = minf(spirit + 0.3, 1.0)
	actor.play_anim("cheer", 0.7)
	Sound.play("cheer", actor.global_position, -10.0 + 6.0 * spirit, 1.15)
	for x in _crowd:
		if rng.randf() < 0.3 + 0.5 * spirit:
			x.anim = "clap" if rng.randf() < 0.5 else "cheer"
	_calm = 1.0


var _calm := 0.0


## A round: two or three blows, the last of them lands.
func _next_round() -> void:
	var p := FAVOUR + HEART * spirit * (1.0 if pick == "eckhard" else -1.0)
	var winner := "eckhard" if rng.randf() < p else "till"
	var other := "till" if winner == "eckhard" else "eckhard"
	_blows = [[winner, true]]
	for k in rng.randi_range(1, 2):
		_blows.push_front([other if k % 2 == 0 else winner, false])
	_blow = 0
	_struck = false
	t = 0.0


func _process(delta: float) -> void:
	if not active:
		return
	spirit = move_toward(spirit, 0.0, delta * 0.22)
	_calm -= delta
	if _calm <= 0.0 and _calm > -delta * 1.5:
		for x in _crowd:
			x.anim = "idle"
	for id: String in _back:
		_back[id] = move_toward(_back[id], 0.0, delta * 1.1)
	if state == "fight":
		if _blow < 0:
			_rest -= delta * pace
			if _rest <= 0.0:
				_next_round()
		else:
			t += delta * pace / BLOW
			if t >= 0.58 and not _struck:
				_struck = true
				_strike(_blows[_blow][0], _blows[_blow][1])
			if t >= 1.0:
				t = 0.0
				_struck = false
				_blow += 1
				if _blow >= _blows.size():
					_blow = -1
					_rest = REST
					if hits["eckhard"] >= WINS or hits["till"] >= WINS:
						_decide()
	_turn += delta
	_pose(delta)


## The blade comes down: on the other's shield, or on his helmet.
func _strike(who: String, lands: bool) -> void:
	var other := "till" if who == "eckhard" else "eckhard"
	var victim: Actor = fighters[other]
	var at := ring + Vector3(0, 1.42, 0)
	if not lands:
		Sound.play("clang", at, 0.0, rng.randf_range(0.9, 1.15))
		GameFx.burst(world, "spark", at, Vector3.UP, 1.0)
		return
	at = victim.global_position + Vector3(0, 1.75, 0)
	hits[who] += 1
	_back[other] = 1.0
	Sound.play("clang", at, 2.0, 0.7)
	Sound.play("bump", at, 0.0)
	GameFx.burst(world, "star", at, Vector3.UP, 1.1)
	GameFx.burst(world, "dust", victim.global_position + Vector3(0, 0.05, 0), Vector3.UP, 0.8)
	pop("%d" % hits[who], (fighters[who] as Actor).global_position + Vector3(0, 2.15, 0), UiTheme.GOLD if who == pick else UiTheme.CREAM, 56)
	kick(0.12)
	_update_score()
	var mine := who == pick
	Sound.play("cheer" if mine else "aww", ring, -5.0 if mine else -9.0)
	for x in _crowd:
		x.anim = "cheer" if rng.randf() < 0.5 else "clap"
	_calm = 1.1
	if mine:
		actor.play_anim("cheer", 1.0)


func _decide() -> void:
	state = "done"
	_winner = "eckhard" if hits["eckhard"] >= WINS else "till"
	var loser := "till" if _winner == "eckhard" else "eckhard"
	var won := _winner == pick
	var pay := int(round(stake * float(ODDS[pick]))) if won else 0
	clear_buttons()
	hint("")
	if won:
		GameState.add_stat("bets_won")
		GameFx.burst(world, "confetti", (fighters[_winner] as Actor).global_position + Vector3(0, 2.4, 0))
	for x in _crowd:
		x.anim = "cheer"
	_calm = 3.0
	Sound.play("cheer", ring, -2.0)
	if won:
		actor.play_anim("cheer", 2.0)
	end_after(1.8, {"won": won, "money": pay, "joy": 18.0 if won else 6.0,
		"text": "%s gewinnt %d : %d! %s" % [(fighters[_winner] as Actor).display_name, WINS, hits[loser],
			("Gernot zahlt dir %s aus." % GameState.format_money(pay)) if won else "Dein Einsatz bleibt bei Gernot. „Beim nächsten Mal!“"]})


## Where the fighters stand and what their arms do at this moment.
func _pose(delta: float) -> void:
	var fighting := state == "fight" or state == "done"
	var phi := sin(_turn * 0.55) * 0.42
	for id: String in fighters:
		var f: Actor = fighters[id]
		var s := -1.0 if id == "eckhard" else 1.0
		var other: String = "till" if id == "eckhard" else "eckhard"
		var out := Vector3(cos(phi) * s, 0, sin(phi) * s)
		var at: Vector3 = ring + out * (REACH + 0.55 * float(_back[id]) + (0.0 if _blow >= 0 else 0.22))
		var yaw := atan2(-out.x, -out.z)
		if not fighting:      # side by side, facing the bettor
			at = ring + Vector3(s * 1.05, 0, 0.6)
			yaw = s * -0.16
		f.yaw = yaw
		f.velocity = Vector3.ZERO
		f.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
		var breath := sin(_turn * 2.4 + s) * 0.02
		# At rest: sword before the body, shield half up.
		var hand := Vector3(-0.3, 1.08 + breath, 0.3)
		var dir := Vector3(0.28, 0.85, 0.45)
		var guard := Vector3(0.3, 1.12 + breath, 0.32)
		var pose := {"crouch": 0.07, "stride": 0.28, "bend": 0.1, "twist": 0.0, "head": 0.0}
		if state == "stake" and id == pick or state == "done" and id == _winner:
			hand = Vector3(-0.32, 1.98, 0.08)
			dir = Vector3(0.05, 1, 0.12)
			pose["stride"] = 0.1
		elif state == "done" and id != _winner:
			hand = Vector3(-0.3, 0.75, 0.3)
			dir = Vector3(-0.1, -0.7, 0.7)
			guard = Vector3(0.34, 0.8, 0.2)
			pose.merge({"crouch": 0.3, "bend": 0.45, "stride": 0.45}, true)
		elif _blow >= 0:
			var striker: bool = _blows[_blow][0] == id
			var lands: bool = _blows[_blow][1]
			if striker:
				var up := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.46, 0.58, t))
				var hit := smoothstep(0.46, 0.58, t) * (1.0 - smoothstep(0.66, 1.0, t))
				hand = hand.lerp(Vector3(-0.27, 1.86, -0.08), up).lerp(Vector3(-0.12, 1.52, 0.56), hit)
				dir = dir.lerp(Vector3(0.0, 0.5, -0.9), up).lerp(Vector3(0.12, 0.05 if not lands else 0.2, 1.0), hit)
				pose["bend"] = 0.1 - 0.22 * up + 0.3 * hit
				pose["twist"] = -0.35 * up + 0.4 * hit
				pose["stride"] = 0.28 + 0.2 * hit
			else:
				var raise := smoothstep(0.25, 0.52, t) * (1.0 - smoothstep(0.72, 1.0, t)) * (1.0 if not lands else 0.25)
				guard = guard.lerp(Vector3(0.05, 1.55, 0.5), raise)
				pose["crouch"] = 0.07 + 0.12 * raise
		var stagger: float = _back[id]
		if stagger > 0.0:
			var k := sin(minf(stagger, 1.0) * PI)
			pose["lean"] = -0.3 * k
			pose["head"] = -0.25 * k
			hand += Vector3(-0.2, 0.1, -0.1) * k
			guard += Vector3(0.2, -0.1, -0.1) * k
		pose["r"] = f.global_transform * hand
		pose["l"] = f.global_transform * guard
		f.puppet = pose
		(_swords[id] as Node3D).global_transform = _aimed(pose["r"], f.global_basis * dir)
		(_shields[id] as Node3D).global_transform = Transform3D(f.global_basis * Basis(Vector3.UP, 0.12), (pose["l"] as Vector3) + f.global_basis * Vector3(0, 0, 0.06))
	if state == "fight" or state == "done":
		glide(ring + Vector3(0.0, 1.5, 4.9), ring + Vector3(0, 1.06, 0), maxf(delta, 0.001), 3.0)
		zoom(33.0, maxf(delta, 0.001), 3.0)


## Something long held at `at`, pointing along `dir` (its own +Z).
static func _aimed(at: Vector3, dir: Vector3) -> Transform3D:
	var z := dir.normalized()
	var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.BACK).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at)


func game_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var i := [KEY_1, KEY_2, KEY_3].find(k.keycode)
	if i < 0:
		return
	if state == "pick" and i < 2:
		choose(["eckhard", "till"][i])
	elif state == "stake":
		bet([100, 200, 500][i])


func cleanup() -> void:
	for id: String in fighters:
		var f: Actor = fighters[id]
		if is_instance_valid(f):
			f.puppet = {}
			f.custom_motion = false
			if f.brain:
				f.brain.resume()
	fighters.clear()
	_swords.clear()
	_shields.clear()
	_crowd.clear()
	if is_instance_valid(_root):
		_root.queue_free()
	actor.teleport(ring + Vector3(0, 0, -7.6))
