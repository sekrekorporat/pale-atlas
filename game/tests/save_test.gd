## art12 (spec 12 P4, QA11-03 + QA11-04): broken saves. has_save() is what the title asks before it offers Continue;
## it must say false for every file Continue cannot load, and such a file is kept as .bad, never written over.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _put(txt: String) -> void:
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string(txt)
	f = null

func _put_bytes(b: PackedByteArray) -> void:
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_buffer(b)
	f = null

func _bad() -> String:
	return FileAccess.get_file_as_string(Save.path + ".bad") if FileAccess.file_exists(Save.path + ".bad") else "<none>"

func _clean() -> void:
	Save.delete()
	if FileAccess.file_exists(Save.path + ".bad"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path + ".bad"))
	Save.data = Save._fresh()

func _ready() -> void:
	Save.path = "user://save_test_save.json"
	_clean()
	# QA11-04: files that are not a save at all.
	for c: Array in [["empty", ""], ["corrupt", "{ broken"], ["array", "[1,2,3]"], ["flags array", "{\"scene\": 42, \"flags\": [1, 2]}"],
			["no scene", "{\"flags\": {}}"]]:
		_clean()
		_put(c[1])
		check("%s save: no Continue (has_save false)" % c[0], not Save.has_save())
		check("%s save: kept as .bad with the same bytes" % c[0], _bad() == c[1] and not FileAccess.file_exists(Save.path))
		check("%s save: read() false, data stays a fresh game" % c[0], not Save.read() and Save.data["scene"] == Save.HUB)
	_clean()
	_put_bytes(PackedByteArray([0, 159, 146, 150, 255, 1, 2, 3]))
	check("binary save: no Continue", not Save.has_save() and FileAccess.file_exists(Save.path + ".bad"))
	# The first write over a broken file (New game, or a ?qa= start that skips the title) moves it aside first.
	_clean()
	_put("{ broken")
	Save._checked_path = ""
	Save.new_game()
	check("New game over a broken save keeps it as .bad", _bad() == "{ broken" and Save.read())
	# QA11-03: a scene that is not a String (or is gone) falls back to the hub instead of a script error.
	for c: Array in [["null scene", "{\"scene\": null, \"flags\": {\"has_lantern\": true}}"],
			["int scene", "{\"scene\": 42, \"flags\": {\"has_lantern\": true}}"],
			["missing scene file", "{\"scene\": \"res://scenes/nope.tscn\", \"flags\": {\"has_lantern\": true}}"],
			# art13 (QA12-04): a save on the title made Continue reload the title forever
			["title scene", "{\"scene\": \"res://scenes/title.tscn\", \"flags\": {\"has_lantern\": true}}"],
			["test scene", "{\"scene\": \"res://tests/save_test.tscn\", \"flags\": {\"has_lantern\": true}}"]]:
		_clean()
		_put(c[1])
		check("%s: still a save (Continue offered)" % c[0], Save.has_save())
		check("%s: read() ok, scene = hub, flags kept" % c[0], Save.read() and Save.data["scene"] is String and Save.data["scene"] == Save.HUB and Save.flag("has_lantern") == true)
	# A good save is untouched.
	_clean()
	Save.new_game()
	Save.set_flag("has_lantern")
	Save.enter_area(Save.FIELD)
	Save.data = {}
	check("good save: has_save + read, area and flag survive, no .bad", Save.has_save() and Save.read() and Save.data["scene"] == Save.FIELD and Save.flag("has_lantern") == true and _bad() == "<none>")
	# The title (side a's file, only read here) greys Continue out for a broken save.
	_clean()
	_put("[1,2,3]")
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	check("title: Continue disabled for a broken save", title.cont_btn.disabled)
	title.queue_free()
	await get_tree().process_frame
	_clean()
	Save.path = "user://pale_atlas_save.json"
	if fails.is_empty():
		print("PASS save_test")
	else:
		print("FAIL save_test: %d" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)
