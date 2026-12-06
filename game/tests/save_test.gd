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
	# art22 P2 (QA20-06): a round-19 save made on the chapter card (Belfry, chapter1_done) Continues at the hub with a
	# goal; a Belfry revisit after the hub (garrow_hello) stays in the Belfry
	_clean()
	_put("{\"scene\": \"%s\", \"flags\": {\"belfry_moth_down\": true, \"chapter1_done\": true, \"belfry_way_out\": true}}" % Save.BELFRY)
	check("QA20-06 r19 card save: read() ok, scene = hub, arrive_from belfry", Save.read() and Save.data["scene"] == Save.HUB and Save.flag("arrive_from") == "belfry")
	_clean()
	_put("{\"scene\": \"%s\", \"flags\": {\"chapter1_done\": true, \"garrow_hello\": true}}" % Save.BELFRY)
	check("QA20-06 a Belfry revisit after the hub stays in the Belfry", Save.read() and Save.data["scene"] == Save.BELFRY and str(Save.flag("arrive_from", "")) == "")
	# The title (side a's file, only read here) greys Continue out for a broken save.
	_clean()
	_put("[1,2,3]")
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	check("title: Continue disabled for a broken save", title.cont_btn.disabled)
	title.queue_free()
	await get_tree().process_frame
	# art17 = QA16-05, art19 P1i: a save made between the Cantor's death and the chapter card loads into the way out
	# (no card); a save made before the fight still starts it
	for mid in [true, false]:
		Save.data = Save._fresh()
		Save.set_flag("belfry_water_low")
		if mid:
			Save.set_flag("belfry_moth_down")
			Save.set_flag("mirela_joined")
		var bscene: Node = load("res://scenes/belfry.tscn").instantiate()
		var bel = bscene.get_node("Belfry")
		bel.spawn_enemies = false
		bel.travel_enabled = false
		add_child(bscene)
		for i in 10:
			await get_tree().physics_frame
		if mid:
			# art19 P1i (replaces QA16-05's card on load): no card; the drained nave, stair plugged, goal the south door
			var tp := (bscene.get_node("Player") as Node3D).global_position
			check("P1i: moth down without chapter1_done -> no card, Teo in the nave at z -19.5 (%s), way out set, not done" % [tp], bel.end_card == null and not Save.flag("chapter1_done") and Save.flag("belfry_way_out") and absf(tp.z + 19.5) < 0.4 and absf(tp.x) < 0.4 and bel.way_open and bel.get_node_or_null("StairPlug") != null)
		else:
			(bscene.get_node("Player") as Node3D).global_position = Vector3(0, 1, -26)
			for i in 10:
				await get_tree().physics_frame
			check("QA16-05: a save from before the fight still starts it (boss %s)" % bel.boss_started, bel.boss_started and bel.end_card == null)
		bscene.queue_free()
		for i in 3:
			await get_tree().process_frame
	Engine.time_scale = 1.0
	# art26 P0: stone salt carried survives a save -> load; an old save without the key has none
	_clean()
	Save.set_salt(2)
	Save.data = Save._fresh()
	Save.data = Save._load_valid()
	check("art26: salt 2 written and read back (%d)" % Save.salt(), Save.salt() == 2)
	_clean()
	_put("{\"version\": 1, \"scene\": \"res://scenes/main.tscn\", \"flags\": {}}")
	Save.data = Save._load_valid()
	check("art26: an old save without salt has 0 (%d)" % Save.salt(), Save.salt() == 0)
	_clean()
	Save.path = "user://pale_atlas_save.json"
	if fails.is_empty():
		print("PASS save_test")
	else:
		print("FAIL save_test: %d" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)
