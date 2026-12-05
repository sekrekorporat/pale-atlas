## Wayfinding checks (art loop 13 side a, converted in round 14 side a to the real games' layout): objective table
## incl. the Belfry stair (QA13-04), quest lines per Belfry state, heading-up minimap maths, the minimap on a live hub
## camera (shown after the card, goal blob on the west side, hidden in dialogue / under the map / in the boss intro,
## red frame in the boss fight), the paper map on the "map" action (pages MAP + QUESTS), the waystone glyph state,
## and the round-13 overlay being gone (no compass strip, no world marker, no quest box, no "M map" plate).
## Headless, run with --fixed-fps 60 (tools/check.sh does).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func press_key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = true
	Input.parse_input_event(k)
	await frames(2)
	var up := k.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)

func fake_boss(hold: bool) -> Node3D:
	var gs := GDScript.new() # a stand-in for the Cantor: group "boss" with a living Health
	gs.source_code = "extends Node3D\nvar health: Health\nvar hold := %s\nvar display_name := \"Cantor\"\nfunc _ready():\n\tadd_to_group(\"boss\")\n\thealth = Health.new()\n\thealth.max_hp = 600.0\n\tadd_child(health)\n" % ("true" if hold else "false")
	gs.reload()
	var fake := Node3D.new()
	fake.set_script(gs)
	add_child(fake)
	return fake

func _ready() -> void:
	Save.path = "user://wayfinder_test_save.json"
	Save.delete()
	Save.data = Save._fresh()

	# --- 1. objective table (spec 13 A1 + spec 14 A2 Belfry) ---
	var T := Wayfinder.target_for
	check("hub, no lantern -> Mirela's map shop at (6,0,-7)", T.call("hub", {}).get("id") == "mirela" and T.call("hub", {})["pos"] == Vector3(6, 0, -7))
	check("hub, lantern -> west_gate at (-30,0,0)", T.call("hub", {"has_lantern": true}).get("id") == "west_gate" and T.call("hub", {"has_lantern": true})["pos"] == Vector3(-30, 0, 0))
	check("Downs, unlit -> waystone (group waystones)", T.call("downs", {"has_lantern": true}).get("id") == "waystone" and T.call("downs", {}).get("group") == "waystones")
	check("Downs, lit, waves over -> north_road at (0,0,-56)", T.call("downs", {"saltgrass_lit": true, "waves_over": true}).get("id") == "north_road" and T.call("downs", {"saltgrass_lit": true, "waves_over": true})["pos"] == Vector3(0, 0, -56))
	check("Downs, lit, a wave still up -> still north_road (art15 P1b, QA14-02: fights don't move the goal)", T.call("downs", {"saltgrass_lit": true, "waves_over": false}).get("id") == "north_road")
	check("hub, lit -> belfry_gate", T.call("hub", {"has_lantern": true, "saltgrass_lit": true}).get("id") == "belfry_gate")
	check("Belfry before the boss -> bell_stair at (0,0,-22)", T.call("belfry", {"saltgrass_lit": true}).get("id") == "bell_stair" and T.call("belfry", {"saltgrass_lit": true})["pos"] == Vector3(0, 0, -22))
	check("Belfry during the boss -> none; chapter done -> none", T.call("belfry", {"saltgrass_lit": true, "boss": true}).is_empty() and T.call("belfry", {"saltgrass_lit": true, "chapter1_done": true}).is_empty() and T.call("hub", {"has_lantern": true, "saltgrass_lit": true, "chapter1_done": true}).is_empty())
	check("title -> none", T.call("title", {"has_lantern": true}).is_empty())
	check("quest lines live in Wayfinder (thistlecombe.gd wraps them)", Wayfinder.quest_lines()[0] == "QUESTS" and load("res://scripts/story/thistlecombe.gd").quest_lines() == Wayfinder.quest_lines())
	check("scene keys", Wayfinder.key_for_path(Save.HUB) == "hub" and Wayfinder.key_for_path(Save.FIELD) == "downs" and Wayfinder.key_for_path(Save.BELFRY) == "belfry" and Wayfinder.key_for_path(Save.TITLE) == "title")
	# Belfry quest lines from the scene state
	Save.set_flag("has_lantern")
	Save.set_flag("saltgrass_lit")
	var ql := Wayfinder.quest_lines
	check("Belfry, not drained -> 'Light the three braziers in order (I, II, III)'", ql.call({"belfry": true}).has("· Light the three braziers in order (I, II, III)"))
	check("Belfry, drained -> 'Climb to the bell chamber'", ql.call({"belfry": true, "drained": true}).has("· Climb to the bell chamber"))
	check("Belfry, boss -> no open Belfry line", not ql.call({"belfry": true, "drained": true, "boss": true}).has("· Climb to the bell chamber"))
	check("outside the Belfry -> the north-road line", ql.call().has("· Climb the Drowned Belfry (north road, past the waystone)"))
	# art15 P1b: while a Downs wave is up the fight is the first quest line, the Belfry line under it
	var wl: PackedStringArray = ql.call({"wave_up": true})
	check("P1b: wave up -> first line 'Drive the Pale-born off the waystone', Belfry line under it", wl[1] == Wayfinder.WAVE_LINE and wl.find("· Climb the Drowned Belfry (north road, past the waystone)") > 1)
	check("P1b: no wave -> no fight line", not ql.call().has(Wayfinder.WAVE_LINE))
	# art15 P1c: Tamsin's bell is a later-chapter note, last, marked later
	Save.set_flag("bell_quest")
	var dl: Array = Wayfinder.quest_details()
	check("P1c: the bell is the last entry, marked later", dl[dl.size() - 1].get("later", false) and String(dl[dl.size() - 1]["name"]).contains("Tamsin"))
	check("P1c: the bell is never the minimap goal", T.call("hub", {"has_lantern": true}).get("id") == "west_gate")
	Save.data["flags"].erase("bell_quest")
	var det: Array = Wayfinder.quest_details()
	check("quest details: open first, each one sentence with a landmark", not det[0]["done"] and det[0]["name"] == "Climb the Drowned Belfry" and String(det[0]["detail"]).contains("north road") and det[det.size() - 1]["done"])
	Save.data = Save._fresh()

	# --- 2. maths ---
	check("bearing: -Z north 0, +X east 90, -X west -90", is_equal_approx(Wayfinder.bearing_of(Vector3(0, 0, -1)), 0.0) and is_equal_approx(Wayfinder.bearing_of(Vector3(1, 0, 0)), 90.0) and is_equal_approx(Wayfinder.bearing_of(Vector3(-1, 0, 0)), -90.0))
	check("xz metres ignore height", Wayfinder.xz_metres(Vector3(0, 5, 0), Vector3(-30, 0, 0)) == 30)
	check("minimap 2 px/m, north up when facing north", Minimap.to_map(Vector2(0, -10), 0.0).distance_to(Vector2(0, -20)) < 0.01)
	check("minimap heading-up: facing east, a point 10 m east is 20 px up", Minimap.to_map(Vector2(10, 0), 90.0).distance_to(Vector2(0, -20)) < 0.01)
	check("minimap heading-up: facing west, a point 10 m west is 20 px up", Minimap.to_map(Vector2(-10, 0), -90.0).distance_to(Vector2(0, -20)) < 0.01)
	var cl: Array = Minimap.clamp_square(Vector2(400, 0), 8.0)
	check("goal 200 m away clamps to the frame (inset 8 px)", not cl[1] and (cl[0] as Vector2).distance_to(Vector2(Minimap.SIZE * 0.5 - 8.0, 0)) < 0.01)
	check("goal inside stays put", Minimap.clamp_square(Vector2(30, -20), 8.0)[1])

	# --- 3. hub: live camera, minimap, hiding, map ---
	Save.set_flag("has_lantern")
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	var hud := hub_scene.get_node("HUD")
	await frames(3)
	var wf: Wayfinder = hud.wayfinder
	check("hud made a Wayfinder + Minimap for the hub", wf != null and wf.scene_key == "hub" and wf.minimap != null)
	check("round-13 overlay gone: no quest box, no map plate, no strip/marker fields", hud.get("quest_box") == null and hud.get("map_hint") == null and wf.get("strip_x") == null and wf.get("marker_pos") == null)
	player.global_position = Vector3(-15, 1, 0)
	player.velocity = Vector3.ZERO
	player.cam_yaw.rotation.y = 0.0 # camera faces north (-Z)
	await frames(290) # area card (art15: 4.0 s) + camera blend + fade
	player.global_position = Vector3(-15, player.global_position.y, 0)
	await frames(4)
	var mm: Minimap = wf.minimap
	var rect := mm.get_global_rect()
	print("     minimap rect %s, shown %s (%s), heading %.1f, goal %s inside %s, alpha %.2f" % [rect, wf.shown, wf.hide_reason(), wf.heading, mm.goal_local, mm.goal_inside, mm.modulate.a])
	var vis := get_viewport().get_visible_rect().size # 1280x720 in the web shots (= x 1090-1260, y 530-700); stretch "expand" can make it taller headless
	check("minimap 132 px (art17b B1, was 170), 20 px from the right and bottom edges (x 1128-1260, y 568-700 at 1280x720)", rect.end.distance_to(vis - Vector2(20, 20)) < 1.0 and rect.size.distance_to(Vector2(132, 132)) < 1.0)
	check("minimap shown in the hub after the card", wf.shown and mm.visible and mm.modulate.a > 0.95)
	check("camera north, west gate 15 m west -> goal blob on the map's left side", mm.goal_inside and mm.goal_local.x < Minimap.SIZE * 0.5 - 25.0 and absf(mm.goal_local.y - Minimap.SIZE * 0.5) < 6.0)
	player.cam_yaw.rotation.y = deg_to_rad(90.0) # camera faces west (-X)
	await frames(60)
	player.global_position = Vector3(-15, player.global_position.y, 0)
	await frames(4)
	check("camera west -> the goal is straight up on the map (heading-up)", mm.goal_inside and absf(mm.goal_local.x - Minimap.SIZE * 0.5) < 6.0 and mm.goal_local.y < Minimap.SIZE * 0.5 - 25.0)
	check("no ember dot over Mirela once the lantern is taken", not (hub.tags["Mirela"] as NameTag).marked)
	# hidden in dialogue
	player.input_locked = true # art18 QA17-03: a HELD conversation (input locked) hides it; a strip line never does
	var box := DialogueBox.say(get_tree(), [["Mirela", "test line"]])
	await frames(2)
	check("hidden while a held DialogueBox is open", not wf.shown and wf.hide_reason() == "dialogue")
	check("map refused in dialogue", not wf.open_map() and not wf.map_open)
	await press_key(KEY_M)
	check("M in dialogue does nothing", not wf.map_open)
	box.queue.clear()
	box._next()
	player.input_locked = false
	await frames(2)
	check("shown again after the dialogue", wf.shown)
	# art16 P4g (QA15-10): a narration line in a fight (a living enemy within 20 m) keeps the minimap
	var foe := Node3D.new()
	foe.add_to_group("enemies")
	hub_scene.add_child(foe)
	foe.global_position = player.global_position + Vector3(6, 0, 0)
	var line := DialogueBox.say(get_tree(), [["Teo", "fight line"]])
	await frames(2)
	check("P4g: a line with an enemy 6 m away keeps the minimap (hide '%s')" % wf.hide_reason(), wf.shown and wf.hide_reason() == "")
	foe.global_position = player.global_position + Vector3(30, 0, 0)
	await frames(2)
	check("QA17-03: same strip line, enemy 30 m away -> the minimap stays (hide '%s')" % wf.hide_reason(), wf.hide_reason() == "")
	foe.queue_free()
	line.queue.clear()
	line._next()
	await frames(2)
	# map on the real key, pages
	await press_key(KEY_M)
	check("M opens the map on the MAP page", wf.map_open and wf.map.visible and wf.map.page == "map")
	check("the map blocks play (tree paused, no pause card), minimap hidden", get_tree().paused and not hud.pause_card.visible and not wf.shown)
	await press_key(KEY_D)
	check("D -> QUESTS page", wf.map.page == "quests")
	await press_key(KEY_LEFT)
	check("Left -> MAP page", wf.map.page == "map")
	await press_key(KEY_M)
	check("M closes the map", not wf.map_open and not wf.map.visible and not get_tree().paused)
	await press_key(KEY_M)
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(3)
	check("Esc closes the map (and does not open the pause card)", not wf.map_open and not hud.pause_card.visible and not get_tree().paused)
	# pause card Quests button -> the map on QUESTS; closing it returns to the card
	hud.open_menu()
	await frames(3)
	check("pause card has Map and Quests buttons", hud.map_btn != null and hud.quests_btn != null and hud.pause_card.visible)
	hud.quests_btn.pressed.emit()
	await frames(3)
	check("Quests button opens the map on the QUESTS page", wf.map_open and wf.map.page == "quests" and not hud.pause_card.visible)
	wf.close_map()
	await frames(3)
	check("closing the map returns to the pause card", hud.pause_card.visible and get_tree().paused)
	hud.resume()
	await frames(3)
	# boss: hidden in the intro (hold), shown with a red frame once let go
	var fake := fake_boss(true)
	await frames(3)
	check("hidden during the boss intro (alive + hold)", not wf.shown and wf.hide_reason() == "boss intro")
	check("map refused during the boss fight", not wf.open_map())
	fake.set("hold", false)
	await frames(3)
	check("shown in the boss fight, locked (red frame)", wf.shown and mm.locked)
	fake.set("hold", true)
	await frames(3)
	check("a later hold (phase beat) keeps it shown", wf.shown)
	fake.queue_free()
	await frames(3)
	check("unlocked after the fight", not mm.locked)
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
	check("Belfry you-are-here moves with Teo inside the tower box", MapScreen.map_point("belfry", Vector3(0, 0, 0)) != MapScreen.map_point("belfry", Vector3(0, 0, -33)))

	# --- 6. Downs and Belfry ---
	var downs: Node = load("res://scenes/main.tscn").instantiate()
	add_child(downs)
	(downs.get_node("Arena") as Arena).autostart = false
	await frames(20)
	var dh := downs.get_node("HUD")
	check("Downs: goal is the waystone", dh.wayfinder.target.get("id") == "waystone" and dh.wayfinder.minimap != null)
	check("Downs: waystone name tag until lit", downs.get_node("Prologue").waystone_tag != null)
	downs.queue_free()
	await frames(3)
	Save.set_flag("saltgrass_lit")
	var bel: Node = load("res://scenes/belfry.tscn").instantiate()
	add_child(bel)
	await frames(20)
	var bwf: Wayfinder = bel.get_node("HUD").wayfinder
	check("Belfry: story node found, goal = bell_stair", bwf.belfry_node() != null and bwf.target.get("id") == "bell_stair")
	check("Belfry: quest line = light the braziers", bwf.lines().has("· Light the three braziers in order (I, II, III)"))
	check("Belfry: brazier lit list has 3 entries, all dark", bwf.brazier_lit() == [false, false, false])
	bwf._age = 10.0 # past CARD_TIME: only the Belfry's own card layer (belfry.gd _card_ui, no group) is left to hide it
	await frames(2)
	var card_up: bool = is_instance_valid(bwf.belfry_node().get("_card_ui"))
	check("Belfry: its own area card layer counts as an area card (minimap hidden)", not card_up or (bwf.area_card_showing() and not bwf.shown))
	print("     Belfry card up %s, hide_reason '%s'" % [card_up, bwf.hide_reason()])
	bel.queue_free()
	await frames(3)

	Save.delete()
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
