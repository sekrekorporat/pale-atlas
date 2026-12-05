## art14 side b (spec 14 B2): dialogue that tells you where to go.
##   1. a press the box uses is consumed: F that closes the last line never also starts a talk (QA12-09), and the box
##      stays busy for its short grace after a press closed it
##   2. DialogueBox.ask -> chosen(index): up/down + confirm, W/S, cancel (Esc) = the last option; busy, no
##      auto-advance and Teo locked (player.input_locked, when the field exists) while the list is open
##   3. the answer per flag set: Wayfinder.target_for("hub", ...)["id"] -> mirela / west_gate / belfry_gate / done,
##      each person in their own words; Mirela's "_again" line follows the quest
##   4. in the hub: second talk with Oona -> her line, then the list; "Where should I go?" -> her answer
##   5. the Downs: at the lit waystone (no enemy, no dialogue) F rests: the save is written, Teo is mended to full
extends Node

var fails := 0
const TH := preload("res://scripts/story/thistlecombe.gd")

func _ready() -> void:
	Save.path = "user://dialogue_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	await get_tree().process_frame
	await run()
	Save.delete()
	print("PASS dialogue_test" if fails == 0 else "FAIL dialogue_test (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	get_viewport().push_input(up)

func _flags(lantern: bool, lit: bool, done: bool) -> void:
	Save.data = Save._fresh()
	Save.data["flags"] = {"has_lantern": lantern, "saltgrass_lit": lit, "chapter1_done": done}

func run() -> void:
	# --- 3. answers per flag set (pure) ---
	_flags(false, false, false)
	check("no lantern -> Mirela's shop", TH.where_id() == "mirela")
	check("Oona sends you to Mirela under the map sign", str(TH.answer_lines("Oona", TH.ASK_WHERE)[0][1]).contains("map sign"))
	_flags(true, false, false)
	check("lantern -> west gate", TH.where_id() == "west_gate")
	var mw: Array = TH.answer_lines("Mirela", TH.ASK_WHERE)
	check("Mirela: west gate, washing lines, cart track, dead lamp", str(mw[0][1]).contains("west gate") and str(mw[0][1]).contains("washing") and str(mw[1][1]).contains("dead lamp"))
	check("Mirela's again line: west gate before the stone is lit", TH.again_key("Mirela") == "Mirela_again")
	_flags(true, true, false)
	check("stone lit -> belfry gate", TH.where_id() == "belfry_gate")
	check("children: the tower in the water", str(TH.answer_lines("Children", TH.ASK_WHERE)[0][1]).contains("tower in the water"))
	check("art19: Oona keeps her old again line before the Belfry", TH.again_key("Oona") == "Oona_again")
	check("Mirela's again line follows the quest once lit", TH.again_key("Mirela") == "Mirela_again_lit" and not str(TH.TALK["Mirela_again_lit"][0][1]).contains("West gate"))
	_flags(true, true, true)
	check("chapter done -> closing line", TH.where_id() == "done" and TH.again_key("Mirela") == "Mirela_again_done")
	check("art19 P1h: Oona and the children have a closing line after the Belfry", TH.again_key("Oona") == "Oona_again_done" and TH.again_key("Children") == "Children_again_done" and TH.TALK.has("Oona_again_done") and TH.TALK.has("Children_again_done"))
	check("waystone answer: piece of the map, remembers your road, mends you", str(TH.answer_lines("Mirela", TH.ASK_WAYSTONE)[0][1]).contains("piece of the map") and str(TH.answer_lines("Mirela", TH.ASK_WAYSTONE)[1][1]).contains("remembers your road"))
	check("never mind -> nothing said", TH.answer_lines("Oona", TH.ASK_BYE).is_empty())
	for who in ["Mirela", "Oona", "Children"]:
		for id in ["mirela", "west_gate", "belfry_gate", "done"]:
			for l in TH.WHERE[who][id]:
				check("%s/%s line ≤ 110 chars" % [who, id], str(l[1]).length() <= 110)

	# --- hub scene for 1, 2, 4 ---
	_flags(true, false, false)
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	await _wait(4)
	var talks := [0]
	hub.talked.connect(func(_n): talks[0] += 1)
	var oona: Node3D = hub.npcs["Oona"]
	player.global_position = oona.global_position + Vector3(0.0, 1.0, 1.6)
	player.velocity = Vector3.ZERO
	await _wait(10)
	check("Teo is in talk range of Oona", hub.nearest_npc() == "Oona")

	# 1. first talk; F finishes the typing, F again closes the last line -> no new talk on the same press
	press("interact")
	await _wait(2)
	check("F starts the first talk", talks[0] == 1)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	check("the box is up", box != null and box.panel.visible)
	var guard := 0
	while box.queue.size() > 0 and guard < 10:
		box._next()
		guard += 1
	box.text_label.visible_characters = -1
	press("interact") # closes the last line
	await _wait(1)
	check("the closing press is consumed: no new talk", talks[0] == 1)
	check("the box stays busy for its grace after a press closed it", box.is_busy() and box.panel.modulate.a == 0.0)
	press("interact") # still inside the grace / the hub's 0.25 s guard
	await _wait(2)
	check("a second press inside the grace starts nothing", talks[0] == 1)
	await _wait(30)
	check("the box is shut after the grace", not box.panel.visible)

	# 4 + 2. second talk: her "_again" line, then the list
	press("interact")
	await _wait(2)
	check("F starts the second talk", talks[0] == 2)
	check("Oona's again line first", box.current_speaker == "Oona" and box.text_label.text.contains("heron"))
	box._next() # past her line
	await _wait(1)
	check("the choice list opens after her line", box.choosing and box.choice_plate.visible and box.options.size() == 2)
	check("first option: Where should I go?", box.options.size() > 0 and box.options[0] == TH.ASK_WHERE)
	check("busy while choosing", box.is_busy())
	if "input_locked" in player:
		check("Teo is locked while choosing", bool(player.get("input_locked")))
	else:
		print("     (player.input_locked not in player.gd yet: MAIN 14 adds it)")
	await _wait(300) # 5 s: nothing auto-advances
	check("no auto-advance while choosing (5 s)", box.choosing)
	check("the list sits above the box", box.choice_plate.position.y + box.choice_plate.size.y <= box.panel.position.y)
	press("move_back")
	await _wait(1)
	check("S moves the selection down", box.selected == 1)
	press("ui_up")
	await _wait(1)
	check("up moves it back", box.selected == 0)
	var got := [-1]
	box.chosen.connect(func(i): got[0] = i, CONNECT_ONE_SHOT)
	press("interact")
	await _wait(2)
	check("confirm -> chosen(0)", got[0] == 0)
	check("the confirm press starts no new talk", talks[0] == 2)
	check("Oona answers where to go (west gate, cart track)", box.panel.visible and box.current_speaker == "Oona" and box.text_label.text.contains("west gate"))
	if "input_locked" in player:
		check("Teo is free again", not bool(player.get("input_locked")))
	guard = 0
	while box.panel.visible and guard < 20:
		box._next()
		guard += 1
	await _wait(30)

	# 2. cancel picks the last option
	var b2 := DialogueBox.ask(get_tree(), "Pip", PackedStringArray(["A", "B", "Bye"]))
	await _wait(1)
	check("ask with nothing queued opens at once", b2.choosing and b2.panel.visible and b2.name_label.text == "Pip")
	got[0] = -1
	b2.chosen.connect(func(i): got[0] = i, CONNECT_ONE_SHOT)
	press("pause")
	await _wait(1)
	check("Esc picks the last option", got[0] == 2 and not b2.choosing)
	check("Esc did not open the pause card", not get_tree().paused)
	await _wait(30)
	check("box shut after a silent pick", not b2.panel.visible)
	var b3 := DialogueBox.ask(get_tree(), "Wren", PackedStringArray(["one", "two", "three", "four", "five"]))
	await _wait(1)
	check("at most 4 options", b3.options.size() == 4)
	got[0] = -1
	b3.chosen.connect(func(i): got[0] = i, CONNECT_ONE_SHOT)
	press("ui_down")
	press("ui_down")
	press("ui_down")
	press("ui_down") # wraps to 0
	press("ui_down")
	press("ui_accept")
	await _wait(1)
	check("down x5 wraps, ui_accept confirms -> chosen(1)", got[0] == 1)
	await _wait(30)
	hub_scene.queue_free()
	await _wait(4)

	# --- 5. rest at the lit waystone ---
	_flags(true, true, false)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	await _wait(8)
	var pro := main.get_node("Prologue")
	var teo := main.get_node("Player") as Player
	var stone := get_tree().get_first_node_in_group("waystones") as Node3D
	teo.global_position = Vector3(stone.global_position.x + 1.4, 1.0, stone.global_position.z + 1.4)
	teo.velocity = Vector3.ZERO
	await _wait(20)
	var db := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	guard = 0
	while db != null and db.panel.visible and guard < 20:
		db._next()
		guard += 1
	await _wait(30)
	teo.health.hp = teo.health.max_hp * 0.4
	check("rest offered at the lit stone", pro.can_rest() and pro.rest_prompt.visible)
	check("the prompt reads [F]  rest at the waystone", pro.rest_prompt.text == "[F]  rest at the waystone")
	if FileAccess.file_exists(Save.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path))
	press("interact")
	await _wait(2)
	check("F rests once", pro.rests == 1)
	check("rest writes the save", FileAccess.file_exists(Save.path))
	check("rest mends Teo to full", is_equal_approx(teo.health.hp, teo.health.max_hp))
	teo.global_position = Vector3(stone.global_position.x + 6.0, 1.0, stone.global_position.z + 6.0)
	await _wait(10)
	check("no rest prompt 6 m away", not pro.can_rest() and not pro.rest_prompt.visible)
	main.queue_free()
	await _wait(3)
	_flags(true, false, false)
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	main2.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main2)
	await _wait(8)
	check("no rest at a cold stone", not main2.get_node("Prologue").can_rest())
	main2.queue_free()
	await _wait(3)
