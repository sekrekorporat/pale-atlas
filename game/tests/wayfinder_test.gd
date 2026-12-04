## Wayfinding checks (art loop 13, side a; owner playtest 5 Dec 01:51): objective table, compass bearing maths on a live
## hub camera, distance text, when the overlay hides (dialogue, title, boss fight), the paper map on the "map" action
## (opens, blocks play, closes; refused on the title and in dialogue), the waystone glyph state, and the quest box on
## the hub, the Downs and the Belfry. Headless, run with --fixed-fps 60 (tools/check.sh does).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func press_map() -> void:
	var k := InputEventKey.new()
	k.physical_keycode = KEY_M
	k.keycode = KEY_M
	k.pressed = true
	Input.parse_input_event(k)
	await frames(2)
	var up := k.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)

func _ready() -> void:
	Save.path = "user://wayfinder_test_save.json"
	Save.delete()
	Save.data = Save._fresh()

	# --- 1. objective table (spec 13 A1) ---
	var T := Wayfinder.target_for
	check("hub, no lantern -> Mirela's map shop at (6,0,-7)", T.call("hub", {}).get("id") == "mirela" and T.call("hub", {})["pos"] == Vector3(6, 0, -7))
	check("hub, lantern -> West gate · Saltgrass Downs at (-30,0,0)", T.call("hub", {"has_lantern": true}).get("label") == "West gate · Saltgrass Downs" and T.call("hub", {"has_lantern": true})["pos"] == Vector3(-30, 0, 0))
	check("Downs, unlit -> Saltgrass waystone (group waystones)", T.call("downs", {"has_lantern": true}).get("label") == "Saltgrass waystone" and T.call("downs", {}).get("group") == "waystones")
	check("Downs, lit, waves over -> North road · Drowned Belfry at (0,0,-56)", T.call("downs", {"saltgrass_lit": true, "waves_over": true}).get("label") == "North road · Drowned Belfry" and T.call("downs", {"saltgrass_lit": true, "waves_over": true})["pos"] == Vector3(0, 0, -56))
	check("Downs, lit, a wave still up -> no marker", T.call("downs", {"saltgrass_lit": true, "waves_over": false}).is_empty())
	check("hub, lit -> West gate · to the Belfry", T.call("hub", {"has_lantern": true, "saltgrass_lit": true}).get("label") == "West gate · to the Belfry")
	check("belfry + chapter done -> none; hub done -> none", T.call("belfry", {"saltgrass_lit": true, "chapter1_done": true}).is_empty() and T.call("hub", {"has_lantern": true, "saltgrass_lit": true, "chapter1_done": true}).is_empty())
	check("title -> none", T.call("title", {"has_lantern": true}).is_empty())
	check("quest lines live in Wayfinder (thistlecombe.gd wraps them)", Wayfinder.quest_lines()[0] == "QUESTS" and load("res://scripts/story/thistlecombe.gd").quest_lines() == Wayfinder.quest_lines())
	check("scene keys", Wayfinder.key_for_path(Save.HUB) == "hub" and Wayfinder.key_for_path(Save.FIELD) == "downs" and Wayfinder.key_for_path(Save.BELFRY) == "belfry" and Wayfinder.key_for_path(Save.TITLE) == "title")

	# --- 2. pure bearing maths ---
	check("bearing: -Z north 0, +X east 90, -X west -90", is_equal_approx(Wayfinder.bearing_of(Vector3(0, 0, -1)), 0.0) and is_equal_approx(Wayfinder.bearing_of(Vector3(1, 0, 0)), 90.0) and is_equal_approx(Wayfinder.bearing_of(Vector3(-1, 0, 0)), -90.0))
	check("strip: 2.857 px per degree, wraps", absf(Wayfinder.strip_offset(0.0, -90.0) + 257.14) < 0.1 and absf(Wayfinder.strip_offset(170.0, -170.0) - 57.14) < 0.1)
	check("xz metres ignore height", Wayfinder.xz_metres(Vector3(0, 5, 0), Vector3(-30, 0, 0)) == 30)

	# --- 3. hub: live camera, strip, distance, quest box, hiding, map ---
	Save.set_flag("has_lantern")
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	var hud := hub_scene.get_node("HUD")
	await frames(3)
	var wf: Wayfinder = hud.wayfinder
	check("hud made a Wayfinder for the hub", wf != null and wf.scene_key == "hub")
	player.global_position = Vector3(-15, 1, 0)
	player.velocity = Vector3.ZERO
	player.cam_yaw.rotation.y = 0.0 # camera faces north (-Z)
	await frames(240) # area card (3.2 s) + camera blend
	player.global_position = Vector3(-15, player.global_position.y, 0)
	await frames(2)
	var cx := wf._size().x * 0.5
	print("     facing north: shown %s (%s), heading %.1f, strip x %.1f (centre %.1f), clamped %s, marker %s clamped %s" % [wf.shown, wf.hide_reason(), wf.heading, wf.strip_x, cx, wf.strip_clamped, wf.marker_pos, wf.marker_clamped])
	check("overlay shown in the hub after the card", wf.shown)
	check("camera north, target due west -> strip diamond clamped at the left end", wf.strip_clamped and wf.strip_x < cx - 180.0)
	check("camera north, target due west -> world marker clamped at the left edge", wf.marker_clamped and wf.marker_pos.x < 70.0)
	player.cam_yaw.rotation.y = deg_to_rad(90.0) # camera faces west (-X)
	await frames(60)
	player.global_position = Vector3(-15, player.global_position.y, 0)
	await frames(2)
	print("     facing west: Teo %s, heading %.1f, strip x %.1f, marker %s clamped %s" % [player.global_position, wf.heading, wf.strip_x, wf.marker_pos, wf.marker_clamped])
	check("camera west -> strip diamond within 2 px of the centre", not wf.strip_clamped and absf(wf.strip_x - cx) <= 2.0)
	check("camera west -> marker on screen near the middle", not wf.marker_clamped and absf(wf.marker_pos.x - cx) < 60.0)
	check("distance text: 15 m to the west gate", wf.target_line() == "› West gate · Saltgrass Downs · 15 m" and wf.distance_m == 15)
	check("quest box under the HUD with the ember target line", hud.quest_box.visible and hud.quest_label.text.contains("QUESTS") and hud.quest_label.text.contains("(west gate)") and hud.target_label.visible and hud.target_label.text.ends_with("15 m"))
	check("hub's hidden quest log mirror still follows the flags", hub.quest_log.text.contains("Saltgrass"))
	check("map hint plate shown", hud.map_hint.visible)
	# within 6 m the marker dims, within 2.5 m it goes
	player.global_position = Vector3(-26, player.global_position.y, 0)
	await frames(2)
	check("marker alpha 0.35 within 6 m", is_equal_approx(wf.marker_alpha, 0.35))
	player.global_position = Vector3(-28.5, player.global_position.y, 0)
	await frames(2)
	check("marker hidden within 2.5 m", wf.marker_alpha == 0.0)
	player.global_position = Vector3(-15, player.global_position.y, 0)
	await frames(2)
	# Mirela's next-step dot: gone once Teo has the lantern, there before
	check("no ember dot over Mirela once the lantern is taken", not (hub.tags["Mirela"] as NameTag).marked)
	# hidden in dialogue
	var box := DialogueBox.say(get_tree(), [["Mirela", "test line"]])
	await frames(2)
	check("hidden while a DialogueBox is open", not wf.shown and wf.hide_reason() == "dialogue")
	check("quest box hidden while someone talks (the quest line shows after the explanation)", not hud.quest_box.visible)
	check("map refused in dialogue", not wf.open_map() and not wf.map_open)
	await press_map()
	check("M in dialogue does nothing", not wf.map_open)
	box.queue.clear()
	box._next()
	await frames(2)
	check("shown again after the dialogue", wf.shown)
	# map on the real key
	await press_map()
	check("M opens the map", wf.map_open and wf.map.visible)
	check("the map blocks play (tree paused, no pause card)", get_tree().paused and not hud.pause_card.visible)
	check("overlay and quest box hidden under the map", not wf.shown and not hud.quest_box.visible)
	await press_map()
	check("M closes the map", not wf.map_open and not wf.map.visible and not get_tree().paused)
	await press_map()
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(3)
	check("Esc closes the map (and does not open the pause card)", not wf.map_open and not hud.pause_card.visible and not get_tree().paused)
	# boss fight hides it and refuses the map
	var gs := GDScript.new() # a stand-in for the Cantor: group "boss" with a living Health
	gs.source_code = "extends Node3D\nvar health: Health\nfunc _ready():\n\tadd_to_group(\"boss\")\n\thealth = Health.new()\n\tadd_child(health)\n"
	gs.reload()
	var fake := Node3D.new()
	fake.set_script(gs)
	add_child(fake)
	await frames(2)
	check("hidden during the boss fight", not wf.shown and wf.hide_reason() == "boss")
	check("map refused during the boss fight", not wf.open_map())
	check("quest box, map hint and controls card hidden during the boss fight", not hud.quest_box.visible and not hud.map_hint.visible and hud.info.modulate.a == 0.0)
	fake.queue_free()
	await frames(2)
	check("quest box back after the fight", hud.quest_box.visible)
	# QA12-09: the F that closes the last line must not start the next talk in the same press
	hub._box_shut_t = 0.0
	check("talk blocked right after the box shut", hub._talk_blocked())
	await frames(20)
	check("talk free again 0.25 s later", not hub._talk_blocked())
	hub_scene.queue_free()
	await frames(3)

	# --- 4. title: hidden, no map ---
	var lone := Node.new()
	add_child(lone)
	var twf := Wayfinder.new()
	lone.add_child(twf)
	await frames(2)
	twf.scene_key = "title"
	await frames(2)
	check("hidden on the title", not twf.shown and twf.hide_reason() == "title")
	check("map refused on the title", not twf.open_map())
	lone.queue_free()

	# --- 5. map glyph state + inking ---
	check("waystone glyph hollow while unlit", MapScreen.waystone_glyph({"has_lantern": true}) == "hollow")
	check("waystone glyph ember once lit", MapScreen.waystone_glyph({"saltgrass_lit": true}) == "ember")
	check("inking: Downs with the lantern, Belfry once lit", MapScreen.inked({}) == {"hub": true, "downs": false, "belfry": false} and MapScreen.inked({"has_lantern": true})["downs"] and MapScreen.inked({"saltgrass_lit": true})["belfry"])
	check("hub map maps x -30 to the west road start", MapScreen.map_point("hub", Vector3(-30, 0, 0)).distance_to(Vector2(860, 380)) < 0.5)

	# --- 6. quest box on the Downs and in the Belfry ---
	var downs: Node = load("res://scenes/main.tscn").instantiate()
	add_child(downs)
	(downs.get_node("Arena") as Arena).autostart = false
	await frames(20)
	var dh := downs.get_node("HUD")
	check("Downs: quest box present with the quest", dh.quest_box != null and dh.quest_box.visible and dh.quest_label.text.contains("Saltgrass waystone"))
	check("Downs: target is the waystone, ember line under the quest box", dh.wayfinder.target.get("id") == "waystone" and dh.target_label.text.begins_with("› Saltgrass waystone"))
	check("Downs: waystone name tag until lit", downs.get_node("Prologue").waystone_tag != null)
	check("Downs: area card shows", get_tree().get_first_node_in_group("area_card") != null or downs.get_node_or_null("Prologue/AreaCard") != null)
	downs.queue_free()
	await frames(3)
	Save.set_flag("saltgrass_lit")
	var bel: Node = load("res://scenes/belfry.tscn").instantiate()
	add_child(bel)
	await frames(20)
	var bh := bel.get_node("HUD")
	var bbox := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if bbox != null and bbox.panel.visible: # the Belfry opens with Teo's line; the quest box waits for it
		check("Belfry: quest box waits while the arrival line is open", not bh.quest_box.visible)
		bbox.queue.clear()
		bbox._next()
		await frames(2)
	check("Belfry: quest box present with the Belfry line", bh.quest_box != null and bh.quest_box.visible and bh.quest_label.text.contains("Climb the Drowned Belfry"))
	check("Belfry: no marker yet (round 14), no ember line", bh.wayfinder.target.is_empty() and not bh.target_label.visible)
	bel.queue_free()
	await frames(3)

	Save.delete()
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
