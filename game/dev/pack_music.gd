## Builds a lazy resource pack: godot --headless --path game -s res://dev/pack_music.gd -- <out.pck> [dir] [prefix]
## Default = the music pack: every stem (res://audio/music/*.ogg). art20a (A2, QA19-03): the same script builds amb.pck
## with `-- amb.pck res://audio/amb/ amb_` (the ambience beds; the sting_*.ogg one-shots stay in the main pack).
## Each file goes in as its .import file + the imported stream, the same two files the normal export would have
## written into the main pack (the Web preset excludes them: export_presets.cfg).
extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "music.pck"
	var dir := args[1] if args.size() > 1 else "res://audio/music/"
	var prefix := args[2] if args.size() > 2 else ""
	if not dir.ends_with("/"):
		dir += "/"
	var pck := PCKPacker.new()
	if pck.pck_start(out) != OK:
		push_error("pack_music: cannot write " + out)
		quit(1)
		return
	var n := 0
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".ogg") or not f.begins_with(prefix):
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
	if n == 0:
		push_error("pack_music: no %s*.ogg in %s" % [prefix, dir])
		quit(1)
		return
	print("pack_music: %d files from %s%s* -> %s" % [n, dir, prefix, out])
	quit(0)
