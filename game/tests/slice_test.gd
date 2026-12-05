## P3 part 1 checks (SPEC S1, S2, S5): save/load round trip, title screen buttons, Thistlecombe NPCs + dialogue +
## quest flags + west-road gate, field waystone colour flood and the loaded-game "already lit" state.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _ready() -> void:
	Save.path = "user://slice_test_save.json"
	Save.delete()
	# --- save/load ---
	check("no save at start", not Save.has_save())
	Save.new_game()
	Save.set_flag("has_lantern")
	Save.enter_area(Save.FIELD)
	check("save written", Save.has_save())
	Save.data = {}
	check("save read", Save.read())
	check("flag survives", Save.flag("has_lantern") == true)
	check("area survives", Save.data["scene"] == Save.FIELD)
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string("{broken")
	f = null
	check("broken save ignored", not Save.read())
	Save.delete()
	Save.data = Save._fresh()

	# --- title ---
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	check("title has 3 buttons", title.new_btn != null and title.cont_btn != null and title.opt_btn != null)
	check("continue disabled without save", title.cont_btn.disabled)
	title.queue_free()

	# --- hub ---
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	await get_tree().physics_frame
	await get_tree().process_frame
	check("3 NPCs", get_tree().get_nodes_in_group("npcs").size() == 3)
	player.global_position = hub.npcs["Mirela"].global_position + Vector3(0, 1, 1.5)
	await get_tree().process_frame
	check("nearest is Mirela", hub.nearest_npc() == "Mirela")
	check("prompt shown", hub.prompt.visible)
	var exits := []
	hub.exit_requested.connect(func(t): exits.append(t))
	player.global_position = Vector3(-31, 1, 0)
	await get_tree().process_frame
	check("west road closed without lantern", exits.is_empty() and player.global_position.x > -30.0)
	hub.talk("Mirela")
	check("dialogue opens", (get_tree().get_first_node_in_group("dialogue_box") as DialogueBox).panel.visible)
	check("lantern flag", Save.flag("has_lantern"))
	check("quest log updated", hub.quest_log.text.contains("Saltgrass"))
	hub.talk("Oona")
	check("bell quest", Save.flag("bell_quest") and hub.quest_log.text.contains("bell"))
	player.global_position = Vector3(-31, 1, 0)
	await get_tree().process_frame
	check("west road opens with lantern", exits.size() >= 1 and exits[0] == Save.FIELD)
	hub_scene.queue_free()
	await get_tree().process_frame

	# --- field waystone lighting ---
	Save.data = Save._fresh()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var pro := main.get_node("Prologue")
	check("field starts washed out", pro.saturation() < 0.5)
	# art05: the roads are worn tracks with finger posts, no flat white wedge and no floating road text
	var roads := main.get_node_or_null("Roads")
	check("field roads: two tracks and two finger posts", roads != null and roads.find_children("Track*", "MeshInstance3D", true, false).size() == 2 and roads.find_children("SignPost*", "Node3D", true, false).size() == 2)
	var flat := 0
	for c in main.find_children("*", "CSGBox3D", true, false):
		var b := c as CSGBox3D
		if b.size.y < 0.05 and b.size.z >= 30.0 and b.size.x < 6.0:
			flat += 1
	check("no flat road slab left on the Downs", flat == 0)
	pro.beat("waystone")
	check("lit flag saved", Save.flag("saltgrass_lit"))
	for i in 240:
		await get_tree().process_frame
	check("colour restored", pro.saturation() > 0.8) # art23: lit saturation 0.85 (spec 23 ADDENDUM 1)
	main.queue_free()
	await get_tree().process_frame
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	main2.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame
	var pro2 := main2.get_node("Prologue")
	check("loaded game: already lit", pro2.saturation() > 0.8 and pro2.done.has("waystone"))
	Save.delete()
	print("PASS" if fails.is_empty() else "FAIL %s" % [fails])
	get_tree().quit()
