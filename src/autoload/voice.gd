extends Node
## Recorded voice lines (doc/voices.md). scripts/voices.py makes them with ElevenLabs from
## tools/voices/voices.json: one clip per speaker and line, res://assets/voice/<speaker>/<key>.mp3,
## key = the first 12 hex digits of the md5 of the line without its „“ quotes. Lines without
## a clip stay silent, so voicing is per line and can grow character by character.
## - Dialogs (UI.dialog): the speaker is found by the dialog's title (the display name); every
##   quoted part („…“) of the text is played in turn, a text without quotes as a whole. Closing
##   the dialog stops it.
## - Speech bubbles (Actor.say): played at the speaker, quieter with distance; beyond HEAR
##   from the camera there is no bubble either. Anonymous people speak with a crowd voice
##   (VoiceLines.crowd).
## - Radio (DriveJob.radio, passenger_line): a driving job's host or the passenger speaks
##   wherever they are, as loud as a dialog, one line after the other, after a bubble that is
##   speaking.
##
## On the web the clips are not in the game's package but in one of their own (PACK,
## tools/pack_voices.gd), fetched while the world is built and the title screen shows: they are nine
## tenths of the data, and nobody should have to wait for them. Until they are there, lines are read.

const DIR := "res://assets/voice"
const PACK := "voices.pck"
const QUOTES := "„“”\" \n\t"
## Speakers that are not Cast people: the ghosts, the drive-in's intercom (Burger-Bodo), little
## Fiete's message in a bottle (a boy's crowd voice reads it).
const SPEAKERS := {"Kirmesgeist Gisbert": "gisbert", "Burggespenst Hedwig": "hedwig", "Drive-in „Zum Durchfahrer“": "bodo",
	"Flaschenpost": "volk_junge"}
const HEAR := 40.0               # metres from the camera: farther, a bubble is neither shown nor heard

var last_played := ""            # path of the last clip that started (tests)
var _player: AudioStreamPlayer   # dialog lines, one after the other
var _queue: Array[String] = []
var _speaker_ids := {}           # display name -> actor id
var _crowd_names := {}           # display name -> crowd voice of an anonymous person (register)
var _bubbles: Array = []         # AudioStreamPlayer3D, freed with their speaker


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.finished.connect(_next)
	add_child(_player)
	if OS.has_feature("web") and not DirAccess.dir_exists_absolute(DIR):
		_fetch(3)


## Gets the pack from beside the page (the browser keeps it for the next visit) into the page's memory,
## where the game's own package lies, too. The page does it, not an HTTPRequest: that one takes a
## small piece per frame.
func _fetch(tries: int) -> void:
	var t0 := Time.get_ticks_msec()
	JavaScriptBridge.eval("""
		window.bankfreiVoices = 0;
		fetch('%s').then((answer) => answer.ok ? answer.arrayBuffer() : Promise.reject(answer.status))
			.then((data) => { engine.copyToFS('/tmp/%s', data); window.bankfreiVoices = 1; })
			.catch((error) => { console.log('voices: ' + error); window.bankfreiVoices = -1; });
	""" % [PACK, PACK], true)
	var state := 0
	while state == 0:
		await get_tree().create_timer(0.5).timeout
		state = JavaScriptBridge.eval("window.bankfreiVoices", true)
	if state > 0 and ProjectSettings.load_resource_pack("/tmp/" + PACK):
		print("BANKFREI voices in %d ms" % (Time.get_ticks_msec() - t0))
	elif tries > 1:
		await get_tree().create_timer(20.0).timeout
		_fetch(tries - 1)
	else:
		print("BANKFREI no voices")


## Clip path of a line (whether it exists or not).
static func path(speaker: String, text: String) -> String:
	return "%s/%s/%s.mp3" % [DIR, speaker, text.strip_edges().lstrip(QUOTES).rstrip(QUOTES).md5_text().substr(0, 12)]


static func has_clip(speaker: String, text: String) -> bool:
	return speaker != "" and ResourceLoader.exists(path(speaker, text))


func volume_db() -> float:
	var v: float = GameState.settings.get("volume", 0.8) * GameState.settings.get("voice", 1.0)
	return linear_to_db(maxf(v, 0.0001))


func apply_volume() -> void:
	_player.volume_db = volume_db()


func muted() -> bool:
	return GameState.settings.get("volume", 0.8) * GameState.settings.get("voice", 1.0) <= 0.01


## Whether a speech bubble of `a` is in hearing (the player's own always is).
func in_hearing(a: Node3D) -> bool:
	var cam := a.get_viewport().get_camera_3d() if a.is_inside_tree() else null
	return cam == null or cam.global_position.distance_to(a.global_position) <= HEAR


func speaker_of(display_name: String) -> String:
	if _speaker_ids.is_empty():
		_speaker_ids = SPEAKERS.duplicate()
		for list: Array in [Cast.PEOPLE, Cast.FOREST, Cast.CITY, Cast.FAIR, Cast.BURG, Cast.COAST]:
			for d: Dictionary in list:
				_speaker_ids[d["name"]] = d["id"]
	return _speaker_ids.get(display_name, _crowd_names.get(display_name, ""))


## An anonymous person (no Cast entry) with a crowd voice: dialogs with their name as the
## title (Kind Lia's teddy) speak with that voice.
func register(display_name: String, voice: String) -> void:
	if voice != "" and voice.begins_with("volk_"):
		_crowd_names[display_name] = voice


## A dialog opened: speak its lines if the speaker (the person named by the title, or
## `speaker`, e.g. a minigame's host) has clips for them. `quoted_only`: a narrated text
## (a minigame's result) speaks only the quoted words.
func dialog(title: String, text: String, speaker := "", quoted_only := false) -> void:
	stop()
	if speaker == "":
		speaker = speaker_of(title)
	if OS.has_environment("VOICE_LOG"):  # scripts/voices.py quests collects dialog lines from this
		print("VOICE_DIALOG\t%s\t%s" % [speaker, JSON.stringify(text if not quoted_only or "„" in text else "")])
	if speaker == "" or muted():
		return
	for p in VoiceLines.parts(text, quoted_only):
		if has_clip(speaker, p):
			_queue.append(path(speaker, p))
	if not _queue.is_empty():
		_stop_bubbles()
		_next()


## A radio line waits for a bubble that is speaking (the taxi passenger's goodbye).
func _process(_delta: float) -> void:
	if not _queue.is_empty() and not _player.playing and not _bubble_speaking():
		_next()


func _bubble_speaking() -> bool:
	_bubbles = _bubbles.filter(func(a: Variant) -> bool: return is_instance_valid(a) and (a as AudioStreamPlayer3D).playing)
	return not _bubbles.is_empty()


func stop() -> void:
	_queue.clear()
	_player.stop()


func is_speaking() -> bool:
	return _player.playing or not _queue.is_empty()


func _next() -> void:
	if _queue.is_empty():
		return
	var p: String = _queue.pop_front()
	_player.stream = load(p)
	_player.volume_db = volume_db()
	_player.play()
	last_played = p


## Lines of several speakers, one after the other ([speaker, text] pairs), after what is
## queued: the family on the drive-in's back seat calling out their orders.
func lines(pairs: Array) -> void:
	for pair: Array in pairs:
		if OS.has_environment("VOICE_LOG"):
			print("VOICE_DIALOG\t%s\t%s" % [pair[0], JSON.stringify("„%s“" % pair[1])])
		if not muted() and has_clip(pair[0], pair[1]):
			_queue.append(path(pair[0], pair[1]))
	if not _queue.is_empty() and not _player.playing:
		_stop_bubbles()
		_next()


## A line over the radio (a driving job's host, DriveJob.radio): as loud as a dialog, after the
## line before it.
func radio(speaker: String, text: String) -> void:
	if OS.has_environment("VOICE_LOG"):
		print("VOICE_DIALOG\t%s\t%s" % [speaker, JSON.stringify("„%s“" % text)])
	if muted() or not has_clip(speaker, text):
		return
	_queue.append(path(speaker, text))
	if not _player.playing and not _bubble_speaking():
		_next()


## A minigame's host (Minigame.host_say): at once, instead of what they are still saying; in a game
## a line that waits for its turn comes too late.
func host(speaker: String, text: String) -> void:
	if OS.has_environment("VOICE_LOG"):
		print("VOICE_DIALOG\t%s\t%s" % [speaker, JSON.stringify("„%s“" % text)])
	if muted() or not has_clip(speaker, text):
		return
	_stop_bubbles()
	_queue.clear()
	_queue.append(path(speaker, text))
	_next()


## A speech bubble: play the line at the speaker (not over a dialog that is speaking).
func say(actor: Node3D, speaker: String, text: String) -> void:
	if OS.has_environment("VOICE_SAY_LOG"):   # every bubble: who, has a clip, a dialog speaking, metres, text
		var cam := actor.get_viewport().get_camera_3d()
		print("VOICE_SAY\t%s\t%s\t%s\t%.0f\t%s" % [speaker, has_clip(speaker, text), is_speaking(), cam.global_position.distance_to(actor.global_position) if cam else -1.0, text])
	if is_speaking() or muted() or not has_clip(speaker, text):
		return
	var p := path(speaker, text)
	var a := AudioStreamPlayer3D.new()
	a.stream = load(p)
	a.volume_db = volume_db()
	a.unit_size = 10.0
	a.max_distance = HEAR
	a.finished.connect(func() -> void:
		_bubbles.erase(a)
		a.queue_free())
	actor.add_child(a)
	a.play()
	_bubbles.append(a)
	last_played = p


func _stop_bubbles() -> void:
	for a in _bubbles:
		if is_instance_valid(a):
			a.queue_free()
	_bubbles.clear()
