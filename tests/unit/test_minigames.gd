extends TestCase
## What every minigame keeps to (doc/minigames.md, .claude/skills/minigame-design/SKILL.md): no text tells the player
## to press now, hints are short and name no keys, every sound exists and is clean, what a game shows beforehand is
## what happens.

const DIRS := ["res://src/minigames", "res://src/game", "res://src/interact"]
const HINT_MAX := 56


func _source() -> Dictionary:
	var out := {}
	for dir: String in DIRS:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				out[f] = FileAccess.get_file_as_string(dir.path_join(f))
	return out


## The moment is seen in the scene: nobody calls it out.
func test_no_text_says_press_now() -> void:
	var calls := RegEx.create_from_string("(?i)jetzt!|drück jetzt|jetzt drück|schnell (aktion|drück|einholen|tippen)|los, drück|wenn .{0,30} (grün|rot) (leucht|glüh)")
	for f: String in _source():
		var n := 0
		for line: String in (_source()[f] as String).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#") or not line.contains("\""):
				continue
			var hit := calls.search(line)
			check(hit == null, "%s:%d calls out the moment: %s" % [f, n, line.strip_edges().left(110)])


## One short line that fits a phone, without keys (they stand on the buttons).
func test_hints_are_short_and_name_no_keys() -> void:
	var hints := RegEx.create_from_string("\\bhint\\((.*)\\)")
	var texts := RegEx.create_from_string("\"([^\"]+)\"")
	var keys := RegEx.create_from_string("Leertaste|„Aktion“|\\[E\\]|W/A|A/D|Taste [A-Z]\\b|drück")
	var seen := 0
	for f: String in _source():
		for h in hints.search_all(_source()[f]):
			for t in texts.search_all(h.get_string(1)):
				var text := t.get_string(1)
				seen += 1
				check(text.length() <= HINT_MAX, "%s: the hint is short (%d): %s" % [f, text.length(), text])
				check(keys.search(text) == null, "%s: the hint names no key: %s" % [f, text])
	check(seen >= 25, "%d hints checked" % seen)


## Every game says on the notebook and in dialogs what it is about, in the player's words.
func test_every_game_describes_itself() -> void:
	var seen := 0
	for f in DirAccess.get_files_at("res://src/minigames"):
		if not f.ends_with(".gd"):
			continue
		var script := load("res://src/minigames".path_join(f)) as GDScript
		var up := script
		while up and up.get_global_name() != "Minigame":
			up = up.get_base_script()
		if up == null:
			continue
		var m := script.new() as Minigame
		var text := m.describe()
		if text != "":      # the shared bases (Lookout, BoothGame …) have none
			check(text.length() > 20 and text.length() < 260, "%s is described in a sentence or two (%d)" % [m.title, text.length()])
			seen += 1
		m.free()
	check(seen >= 50, "%d games describe themselves" % seen)


## Every sound that is asked for by name exists, is not silent and does not clip.
func test_sounds_exist_and_are_clean() -> void:
	var plays := RegEx.create_from_string("Sound\\.(?:play|note)\\(\"([a-z_0-9]+)\"")
	var names := {}
	for f: String in _source():
		for m in plays.search_all(_source()[f]):
			names[m.get_string(1)] = f
	check(names.size() > 40, "%d sounds" % names.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for name: String in names:
		var made := GameSounds.make(name, rng)
		if made.is_empty():      # one of Sound's own
			check(Sound._stream(name) != null, "%s plays a sound that exists: %s" % [names[name], name])
			continue
		var peak := 0.0
		var sum := 0.0
		for v in made:
			peak = maxf(peak, absf(v))
			sum += v
		check(is_finite(sum), "%s is a sound" % name)
		check(peak > 0.08, "%s can be heard (%.2f)" % [name, peak])
		check(peak <= 1.05, "%s does not clip (%.2f)" % [name, peak])
		check(absf(made[-1]) < 0.12, "%s fades out (%.2f)" % [name, made[-1]])


## The line and the ring before a throw or a putt show where the ball will really lie.
func test_the_ball_goes_where_the_ring_was() -> void:
	for way: Vector2 in [Vector2(1, 0), Vector2(0.8, 0.6), Vector2(0.3, 1.0)]:
		for metres: float in [1.2, 2.6, 4.0]:
			var shown := BallSim.new()
			shown.add_box_walls(Vector2(1.5, 0.5), Vector2(4.0, 3.0))
			var path := shown.trace(Vector2.ZERO, way, metres, 0.03)
			var ring := path[-1]
			var friction := 2.0
			var b := shown.add_ball(Vector2.ZERO, 0.03, friction)
			b.v = way.normalized() * sqrt(2.0 * friction * metres)
			for i in 900:
				shown.step(1.0 / 120.0)
				if b.v.length() < 0.01:
					break
			check(b.p.distance_to(ring) < 0.12, "%.1f m along %s (%d walls): %.2f m beside the ring" % [metres, way, path.size() - 2, b.p.distance_to(ring)])


## The arcade machines can write everything they have to.
func test_arcade_letters() -> void:
	var words := "0123456789+-.!:"
	for m: String in ArcadeGame.TABLE:
		for e: Array in ArcadeGame.TABLE[m]:
			words += e[0]
	for g: ArcadeGame in [SnakeMachine.new(), AstroMachine.new(), BricksMachine.new()]:
		words += g.title
		g.free()
	for ch in ArcadeArt.caps(words + "Highscore Tippen zum Start Knopf Neuer Rekord Game over Punkte Quak Geheimcode Du"):
		check(ArcadeArt.FONT.has(ch), "a letter for „%s“" % ch)
	for id: String in ArcadeArt.SPRITES:
		var rows: Array = ArcadeArt.SPRITES[id]
		for r: String in rows:
			check_eq(r.length(), String(rows[0]).length(), "sprite %s has even rows" % id)


## The drive-in's film: every reel has its music, all notes are ones a piano has, and the titles fit on the screen.
func test_the_silent_film() -> void:
	check(CinemaFilm.length() > 45.0 and CinemaFilm.length() < 90.0, "%.0f seconds" % CinemaFilm.length())
	var t := 0.0
	for r: Array in CinemaFilm.REELS:
		check_eq(CinemaFilm.start_of(r[1]), t, "%s starts" % r[1])
		check_eq(CinemaFilm.reel_at(t + 0.5)[0], r[1], "%s runs" % r[1])
		var notes := 0
		var piano := CinemaPiano.new()
		for k in int(r[0] * 60.0):
			for n: float in piano.notes_at(t + k / 60.0):
				notes += 1
				check(n >= -36.0 and n <= 36.0, "a note the piano has (%s %.0f)" % [r[1], n])
		check(notes > 8, "%s has music (%d notes)" % [r[1], notes])
		t += r[0]
	var font := ThemeDB.fallback_font
	for id: String in CinemaFilm.CARDS:
		var w := font.get_string_size(CinemaFilm.CARDS[id][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x * 1.12
		check(w < CinemaFilm.SIZE.x - 90.0, "%s fits into its frame (%.0f)" % [id, w])
	for n: Array in Cinema.NOISES:
		check(CinemaFilm.REELS.any(func(r: Array) -> bool: return r[1] == n[0] and n[1] < r[0]), "%s sounds within its reel" % str(n))
