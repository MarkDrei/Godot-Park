extends SceneTree
## Packs the recorded voice lines into a file of their own (Voice.PACK). They are nine tenths of the
## game's data, so on the web the page loads without them and fetches them once the game is running.
##   scripts/godot.sh --headless --path . -s tools/pack_voices.gd -- <folder>/voices.pck
## Run by scripts/export.sh and the Dockerfile after the web export; the clips have to be imported.


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var pack := PCKPacker.new()
	var err := pack.pck_start(out)
	var clips := 0
	var dirs := DirAccess.get_directories_at("res://assets/voice")
	dirs.sort()
	for speaker in dirs:
		var dir := "res://assets/voice/" + speaker
		var files := DirAccess.get_files_at(dir)
		files.sort()
		for f in files:
			if err != OK or not f.ends_with(".mp3.import"):
				continue
			var settings := ConfigFile.new()
			settings.load(dir.path_join(f))
			var imported: String = settings.get_value("remap", "path")
			for path: String in [dir.path_join(f), imported]:
				err = pack.add_file(path, path) if err == OK else err
			clips += 1
	if err == OK:
		err = pack.flush()
	print("VOICES %d clips -> %s: %s" % [clips, out, error_string(err)])
	quit(0 if err == OK and clips > 0 else 1)
