## Builds the music resource pack: godot --headless --path game -s res://dev/pack_music.gd -- <out.pck>
## Every stem (res://audio/music/*.ogg) goes in as its .import file + the imported stream, the same two files the
## normal export would have written into the main pack (the Web preset excludes them: export_presets.cfg).
extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "music.pck"
	var pck := PCKPacker.new()
	if pck.pck_start(out) != OK:
		push_error("pack_music: cannot write " + out)
		quit(1)
		return
	var n := 0
	var dir := "res://audio/music/"
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".ogg"):
			continue
		var cf := ConfigFile.new()
		if cf.load(dir + f + ".import") != OK:
			push_error("pack_music: no import for " + f)
			quit(1)
			return
		var imported := str(cf.get_value("remap", "path", ""))
		if imported == "" or not FileAccess.file_exists(imported):
			push_error("pack_music: not imported: " + f)
			quit(1)
			return
		pck.add_file(dir + f + ".import", ProjectSettings.globalize_path(dir + f + ".import"))
		pck.add_file(imported, ProjectSettings.globalize_path(imported))
		n += 1
	pck.flush()
	print("pack_music: %d stems -> %s" % [n, out])
	quit(0)
