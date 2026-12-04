## P3 part 2 checks (SPEC S3, S4): Drowned Belfry top-down camera, brazier order puzzle (wrong order resets, right
## order drains the water and drops the gate), satchel gated by the water, Cantor (ex Choir Moth) wake-up, phase 1 immunity +
## ember stun, phase 2 bell shockwave (hits on the floor, jump clears it), phase 3 floor collapse into the side-view
## shaft, death → flags, Mirela line, chapter-end card, quest log.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Save.path = "user://belfry_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel := scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	await frames(3)
	await get_tree().process_frame
	check("player at entrance", player.global_position.distance_to(bel.ENTRANCE) < 1.5)
	player.global_position = Vector3(0, 1, -8)
	await frames(50)
	check("top-down camera in the nave", player.camera_mode_name() == "top")
	check("3 braziers", bel.braziers.size() == 3)
	# satchel before draining
	bel.pick_up_satchel()
	check("satchel blocked by water", not Save.flag("belfry_satchel"))
	# wrong order
	bel.light(0)
	bel.light(2)
	check("wrong order puts all out", not bel.braziers[0]["lit"] and not bel.braziers[2]["lit"] and bel.next_brazier == 0)
	check("not drained yet", not bel.is_drained() and bel.gate.use_collision)
	# prompt + use by proximity
	player.global_position = bel.BRAZIERS[0] + Vector3(0, 1, 1.4)
	await get_tree().process_frame
	check("prompt near brazier I", bel.nearest_use() == "brazier0" and (bel.prompt.visible or bel._dialogue_busy()))
	bel.use(bel.nearest_use())
	bel.light(1)
	bel.light(2)
	check("right order drains", bel.is_drained() and not bel.gate.use_collision)
	await frames(160)
	check("water level down", bel.water.position.y < 0.0)
	bel.pick_up_satchel()
	check("satchel picked up", Save.flag("belfry_satchel") and not bel.satchel.visible)
	await frames(2)
	# walk up into the chamber -> boss
	player.global_position = Vector3(0, 1, -26)
	await frames(3)
	check("boss wakes in the chamber", bel.boss_started and is_instance_valid(bel.moth))
	var moth: ChoirMoth = bel.moth
	check("moth in boss group", moth.is_in_group("boss"))
	# art09 (Parvez msg 36992 "not a moth"): the boss is the Cantor; nothing the player reads at the intro says moth.
	check("boss is called Cantor", moth.display_name == "Cantor")
	var moth_text := ""
	for l in bel.LINES["boss"]:
		if str(l[1]).to_lower().contains("moth") or str(l[0]).to_lower().contains("moth"):
			moth_text = str(l[1])
	for n in get_tree().root.find_children("*", "Label", true, false) + get_tree().root.find_children("*", "RichTextLabel", true, false):
		var txt := str(n.get("text"))
		if txt.to_lower().contains("moth"):
			moth_text = txt
	check("no 'moth' in the boss intro text (%s)" % moth_text, moth_text == "")
	# art08 (eval 07 SHOULD 5a): the boss's name prints on the top edge beside the controls plate, not across the moth.
	var card := bel._card_ui.get_node_or_null("Card") as Label if is_instance_valid(bel._card_ui) else null
	check("the boss card sits on the top edge, clear of the moth and the controls plate", card != null and card.text == "The Cantor" and card.position.y < 40.0 and card.position.x >= 670.0 and card.get_theme_font_size("font_size") <= 30)
	await frames(10)
	check("camera back to orbit", player.camera_mode_name() == "orbit")
	await frames(3)
	check("the boss intro locks the camera on the moth by itself", player.lock_target == moth)
	# art10 (spec P4/P6): the openings' posts are 9 piers of their own under chamber/Piers; the lit horizon band exists
	# once the Cantor wakes; a pier between the camera and the boss fades, and comes back when the camera moves aside.
	var piers: Node = bel.chamber.get_node_or_null("Piers")
	check("9 bell-chamber piers under chamber/Piers", piers != null and piers.get_child_count() == 9)
	check("HorizonGlow round the chamber once the Cantor wakes", bel.get_node_or_null("HorizonGlow") != null)
	if piers != null and piers.get_child_count() > 3:
		var p3 := piers.get_node("Pier3") as GeometryInstance3D
		var ax: Vector3 = p3.get_meta("axis")
		var mp := moth.global_position
		var cam_in_line := Vector3(mp.x, 0, mp.z) + (Vector3(ax.x, 0, ax.z) - Vector3(mp.x, 0, mp.z)) * 1.5 + Vector3(0, 6, 0)
		for i in 3:
			bel.update_pier_fade(0.1, cam_in_line)
		check("pier between camera and boss fades (%.2f)" % p3.transparency, p3.transparency >= 0.7)
		var side := Vector3(ax.x - mp.x, 0, ax.z - mp.z).normalized().cross(Vector3.UP) * 3.0
		for i in 6:
			bel.update_pier_fade(0.1, cam_in_line + side)
		check("pier back to solid once the camera moves 3 m aside (%.2f)" % p3.transparency, p3.transparency == 0.0)
	# art11 (spec 11 P4b): the stair-head walls join the camera fade: a camera behind the east stair wall with the boss
	# beyond fades it to >= 0.7 within 0.3 s; moved clear (on the stair axis), it is solid again within 0.3 s.
	var east: GeometryInstance3D = null
	for n in get_tree().get_nodes_in_group("cam_fade"):
		var g := n as GeometryInstance3D
		if g and g.global_position.distance_to(Vector3(1.8, 1.5, -22)) < 0.1:
			east = g
	check("stair-head walls in group cam_fade (%d)" % get_tree().get_nodes_in_group("cam_fade").size(), east != null and get_tree().get_nodes_in_group("cam_fade").size() >= 4)
	if east:
		player.global_position = Vector3(0, 1, -26)
		player.velocity = Vector3.ZERO
		for i in 3:
			bel.update_pier_fade(0.1, Vector3(3.4, 1.5, -19.0))
		check("stair wall between camera and boss fades in 0.3 s (%.2f)" % east.transparency, east.transparency >= 0.7)
		# clear = in the chamber on the line from the stair gap to the boss, Teo further along it
		var gap := Vector3(0, 0, -22.0)
		var mxz := Vector3(moth.global_position.x, 0, moth.global_position.z)
		var dirb := (mxz - gap).normalized()
		player.global_position = gap + dirb * 7.5 + Vector3(0, 1, 0)
		var clear_cam := gap + dirb * 4.5 + Vector3(0, 1.5, 0) # in the chamber, between the walls and Teo
		for i in 3:
			bel.update_pier_fade(0.1, clear_cam)
		check("stair wall solid again 0.3 s after the camera is clear (%.2f, cam %s, boss %s)" % [east.transparency, str(clear_cam), str(moth.global_position)], east.transparency == 0.0)
		check("stair wall keeps its collider", (east as CSGBox3D).use_collision)
	# art05 (eval 04 MUST 2): locked on from the stairwell mouth and from inside the stairwell, the Choir Moth
	# (3.2 m up) stays inside the view instead of leaving the top of the frame behind Teo's back.
	for spot: Vector3 in [Vector3(0, 1, -26), Vector3(0, 1, -24.2)]:
		player.global_position = spot
		player.velocity = Vector3.ZERO
		player.cam_yaw.rotation.y = 0.0
		await frames(5)
		if not is_instance_valid(player.lock_target):
			player.toggle_lock()
		check("lock-on takes the moth (z %.1f)" % spot.z, player.lock_target == moth)
		var seen := 0
		var total := 0
		for i in 170:
			await frames(1)
			player.health.reset()
			if i >= 70:
				total += 1
				if _on_screen(player.view_cam, moth.global_position + Vector3(0, 0.6, 0)):
					seen += 1
		print("     lock from z %.1f: moth on screen %d/%d frames, arm %.2f of %.2f m, pitch %.2f, shoulder %.2f" % [spot.z, seen, total, player.arm.get_hit_length(), player.arm.spring_length, player.cam_pitch.rotation.x, player._lock_shoulder])
		check("locked from z %.1f: the moth stays on screen" % spot.z, seen == total)
	if is_instance_valid(player.lock_target):
		player.toggle_lock()
	player.global_position = Vector3(0, 1, -26)
	await frames(3)
	var hp0: float = moth.health.hp
	check("phase 1: sword can't reach it", not moth.hurtbox.take_hit(20.0, Vector3.ZERO, player, 1) and moth.health.hp == hp0)
	var ember := EmberShot.spawn(scene, moth.global_position + Vector3(0, 3, 0), Vector3.DOWN, null)
	moth._on_evaded(ember)
	check("ember stuns it", moth.is_stunned())
	check("stunned: hits land", moth.hurtbox.take_hit(20.0, Vector3.ZERO, player, 1) and moth.health.hp < hp0)
	await frames(30)
	check("stunned moth drops low", moth.global_position.y < bel.CHAMBER.y + 2.0)
	# push into phase 2
	moth.health.hurt(moth.health.hp - moth.health.max_hp * 0.6, player)
	check("phase 2", moth.phase == 2 and not moth.health.invulnerable)
	player.health.reset()
	player.iframes = 0.0
	player.global_position = bel.CHAMBER + Vector3(4, 1, 0)
	player.velocity = Vector3.ZERO
	moth.ring_bell()
	var hp_p: float = player.health.hp
	await frames(40)
	check("bell shockwave hits Teo on the floor", player.health.hp < hp_p)
	player.health.reset()
	player.iframes = 0.0
	player.global_position = bel.CHAMBER + Vector3(4, 1, 0)
	moth.ring_bell()
	moth.ring_cd = 99.0
	await frames(12)
	player.global_position.y = bel.CHAMBER.y + 3.0 # mid-jump as the wave passes
	player.velocity = Vector3.ZERO
	hp_p = player.health.hp
	await frames(8)
	check("jumping clears the shockwave", moth.waves.size() > 0 and not moth.waves[-1]["hit"])
	# phase 3: floor collapse
	moth.health.hurt(moth.health.hp - moth.health.max_hp * 0.3, player)
	check("phase 3", moth.phase == 3)
	await frames(80)
	check("Teo dropped into the shaft", bel.collapsed and player.global_position.y < bel.LANE.y + 3.0)
	check("side-view camera in the shaft", player.camera_mode_name() == "side")
	check("HorizonGlow freed with the floor", bel.get_node_or_null("HorizonGlow") == null)
	check("moth follows onto the lane", absf(moth.global_position.z - bel.LANE.z) < 0.1 and moth.global_position.y < bel.LANE.y + 5.0)
	# kill it
	var ended := []
	bel.chapter_ended.connect(func(): ended.append(true))
	moth.health.hurt(moth.health.hp + 1.0, player)
	await frames(3)
	check("moth down flag", Save.flag("belfry_moth_down") and Save.flag("mirela_joined"))
	check("Mirela's line plays", (get_tree().get_first_node_in_group("dialogue_box") as DialogueBox).panel.visible)
	await frames(400)
	check("chapter-end card", ended.size() == 1 and bel.end_card != null and Save.flag("chapter1_done"))
	var ql: PackedStringArray
	Save.set_flag("has_lantern")
	Save.set_flag("saltgrass_lit")
	ql = load("res://scripts/story/thistlecombe.gd").quest_lines()
	check("quest log: belfry cleared", "\n".join(ql).contains("Belfry cleared"))
	scene.queue_free()
	await get_tree().process_frame
	Save.delete()
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)

func _on_screen(cam: Camera3D, p: Vector3) -> bool:
	if cam == null or cam.is_position_behind(p):
		return false
	var vp := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(p)
	return sp.x > vp.x * 0.03 and sp.x < vp.x * 0.97 and sp.y > vp.y * 0.03 and sp.y < vp.y * 0.97
