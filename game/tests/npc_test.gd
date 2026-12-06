## Art pass iteration 3 ("People"): everyone Teo can talk to is a rigged human, not a capsule. Checks the cast in
## the hub and at the waystone: model + clip, size, triangle budget, body turn + head look toward Teo, talk clip
## while their own line is on screen, props, and that no greybox body is left under a talk spot.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var m: ArrayMesh = n.mesh
		for s in m.get_surface_count():
			t += m.surface_get_array_index_len(s) / 3
	for c in n.get_children():
		t += _tris(c)
	return t

func _has_greybox(n: Node) -> bool:
	if n is CSGShape3D:
		return true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is CapsuleMesh:
		return true
	for c in n.get_children():
		if _has_greybox(c):
			return true
	return false

func _yaw_error(h: Npc, to: Vector3) -> float:
	var d := to - h.global_position
	return absf(rad_to_deg(angle_difference(h.global_rotation.y, atan2(d.x, d.z))))

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _ready() -> void:
	Save.path = "user://npc_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	for who in ["Mirela", "Oona", "Pip", "Wren"]:
		check("%s has a character file" % who, Npc.has(who))

	# --- hub ---
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	await _wait(3)
	var humans := get_tree().get_nodes_in_group("humans")
	check("4 cast + the townsfolk in the hub (art20 P2)", humans.size() == 4 + hub.FOLK.size())
	for spot in hub.npcs:
		check("no greybox body under %s" % spot, not _has_greybox(hub.npcs[spot]))
		check("%s spot has people" % spot, (hub.people[spot] as Array).size() >= 1)
	var mirela: Npc = hub.people["Mirela"][0]
	var oona: Npc = hub.people["Oona"][0]
	var pip: Npc = hub.people["Children"][0]
	var wren: Npc = hub.people["Children"][1]
	for h: Npc in [mirela, oona, pip, wren]:
		check("%s: skeleton with 65 bones" % h.who, h.human.skeleton != null and h.human.skeleton.get_bone_count() == 65)
		check("%s: idle clip playing" % h.who, h.human.anim.is_playing() and h.human.current == Npc.CAST[h.who]["idle"])
		var t := _tris(h.human)
		print("     %s: %d triangles, %.2f m tall" % [h.who, t, h.height()])
		check("%s: at most ~15k triangles (hair, brows and eyes included)" % h.who, t > 5000 and t <= 15200)
		check("%s: stands on the ground" % h.who, absf(h.global_position.y) < 0.05)
	check("adults are adult height", mirela.height() > 1.55 and mirela.height() < 1.8 and oona.height() > 1.5)
	check("children are clearly shorter", pip.height() < mirela.height() * 0.82 and wren.height() < oona.height() * 0.82)
	check("children have bigger heads for their size", pip.human.skeleton.get_bone_pose_scale(pip.human.skeleton.find_bone("Head")).x > 1.25)
	check("Mirela wears her eye patch", mirela.human.skeleton.find_child("EyePatch", true, false) != null)
	check("Mirela carries her satchel", mirela.human.skeleton.find_child("Satchel", true, false) != null)
	check("Pip and Wren face each other", _yaw_error(pip, wren.global_position) < 25.0 and _yaw_error(wren, pip.global_position) < 25.0)

	# --- head look: Teo walks up beside Mirela, she follows him with her head, not her feet ---
	var home := mirela.global_rotation.y
	var fwd := Vector3(sin(home), 0, cos(home))
	var side := Vector3(cos(home), 0, -sin(home))
	player.global_position = mirela.global_position + fwd * 2.0 + side * 1.6 + Vector3(0, 1, 0)
	await _wait(50)
	check("head turns toward Teo when he is near", absf(mirela.look.yaw) > deg_to_rad(15))
	check("the head turn is limited", absf(mirela.look.yaw) <= HeadLook.MAX_YAW + 0.01)
	check("body stays put until spoken to", absf(angle_difference(mirela.global_rotation.y, home)) < deg_to_rad(3))
	check("the turn is applied to the skeleton every frame", mirela.look.applied_frames > 20)
	var want := atan2((mirela.human.skeleton.global_transform.affine_inverse() * player.global_position).x, (mirela.human.skeleton.global_transform.affine_inverse() * player.global_position).z)
	check("and it turns the right way (toward Teo's side)", signf(mirela.look.yaw) == signf(want))

	# --- talk: she turns to him, talk clip on her lines, idle on Teo's line ---
	player.global_position = mirela.global_position - fwd * 1.2 + side * 1.4 + Vector3(0, 1, 0) # behind her shoulder
	await _wait(5)
	check("Teo starts behind her", _yaw_error(mirela, player.global_position) > 90.0)
	hub.talk("Mirela")
	await _wait(8)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	check("Mirela's line is on screen", box != null and box.panel.visible and box.current_speaker == "Mirela")
	check("talk clip while she speaks", mirela.talking and mirela.human.current == "Idle_Talking")
	check("Oona keeps her idle meanwhile", not oona.talking and oona.human.current == Npc.CAST["Oona"]["idle"])
	await _wait(70)
	check("she has turned to face Teo", _yaw_error(mirela, player.global_position) < 15.0)
	var to_her := mirela.global_position - player.global_position
	check("Teo has turned to her", absf(rad_to_deg(angle_difference(player.body.global_rotation.y, atan2(to_her.x, to_her.z)))) < 15.0)
	# --- two-shot camera (art04): off to one side and closer, both of them in frame, name tag out of the way ---
	var cam := player.camera
	var cam_fwd := -cam.global_transform.basis.z
	var off := absf(rad_to_deg(angle_difference(atan2(cam_fwd.x, cam_fwd.z), atan2(to_her.x, to_her.z))))
	print("     two-shot: camera %.0f deg off the Teo-Mirela line, arm %.2f m" % [off, player.arm.spring_length])
	var base0 := atan2(-to_her.x, -to_her.z)
	print("     sides: + ", player.talk_spot_report(base0 + Player.TALK_ANGLE), " | - ", player.talk_spot_report(base0 - Player.TALK_ANGLE))
	check("camera swings off the line between them (two-shot)", off > 25.0 and off < 80.0)
	check("camera moves in for the talk", player.arm.spring_length < 3.6)
	var vp := get_viewport().get_visible_rect().size
	var ok_frame := true
	for p: Vector3 in [player.global_position + Vector3(0, 0.6, 0), mirela.global_position + Vector3(0, 1.5, 0)]:
		var sp := cam.unproject_position(p)
		ok_frame = ok_frame and not cam.is_position_behind(p) and sp.x > vp.x * 0.05 and sp.x < vp.x * 0.95 and sp.y > 0.0 and sp.y < vp.y
	check("Teo and Mirela are both in frame", ok_frame)
	var s_teo := cam.unproject_position(player.global_position + Vector3(0, 0.6, 0))
	var s_her := cam.unproject_position(mirela.global_position + Vector3(0, 1.5, 0))
	check("and she is not behind his head", absf(s_teo.x - s_her.x) > vp.x * 0.1)
	var tags := mirela.get_parent().find_children("*", "NameTag", true, false)
	check("Mirela has a name tag", tags.size() == 1)
	if tags.size() == 1:
		check("the name tag is hidden while she talks", not (tags[0] as NameTag).visible)
	var guard := 0
	while box.panel.visible and box.current_speaker != "Teo" and guard < 40:
		box._next()
		guard += 1
		await _wait(2)
	if box.panel.visible and box.current_speaker == "Teo":
		await _wait(4)
		check("back to her idle while Teo speaks", not mirela.talking and mirela.human.current == "Idle_FoldArms")
		check("still facing him during his line", _yaw_error(mirela, player.global_position) < 15.0)
	guard = 0
	while box.panel.visible and guard < 40:
		box._next()
		guard += 1
		await _wait(1)
	player.global_position = mirela.global_position + Vector3(30, 1, 30)
	await _wait(90)
	check("after he leaves she turns back to her spot", absf(angle_difference(mirela.global_rotation.y, home)) < deg_to_rad(12))
	check("camera is back at its normal distance", absf(player.arm.spring_length - 5.0) < 0.05 and player.talk_focus == null)
	if tags.size() == 1:
		check("the name tag shows again from a distance", (tags[0] as NameTag).visible and (tags[0] as NameTag).modulate.a > 0.5)
	check("and stops looking", absf(mirela.look.yaw) < deg_to_rad(6))

	# --- two-shot beside a wall: the camera must take the free side instead of pressing into Teo's head ---
	var spot_ok := false
	for cand: Vector3 in [Vector3(0, 0, 7), Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(0, 0, 8), Vector3(7, 0, 0), Vector3(-7, 0, 0)]: # not the well itself (art05: it is a real well now)
		player.global_position = cand + Vector3(0, 1, 0)
		player.velocity = Vector3.ZERO
		await _wait(25)
		if player.is_on_floor() and player._talk_room(Player.TALK_ANGLE) > 3.2 and player._talk_room(-Player.TALK_ANGLE) > 3.2:
			spot_ok = true
			break
	check("found open ground in the hub for the wall test", spot_ok)
	if spot_ok:
		var dummy := Node3D.new()
		hub_scene.add_child(dummy)
		dummy.global_position = player.global_position + Vector3(0, 0, -1.5) # base yaw 0
		player.cam_yaw.rotation.y = 0.3 # the camera starts on the + side...
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.bit(Layers.WORLD)
		var wall_shape := CollisionShape3D.new()
		var wall_box := BoxShape3D.new()
		wall_box.size = Vector3(1.2, 4.0, 1.2)
		wall_shape.shape = wall_box
		wall.add_child(wall_shape)
		hub_scene.add_child(wall)
		wall.global_position = player.arm.global_position + Vector3(sin(Player.TALK_ANGLE), 0.1, cos(Player.TALK_ANGLE)) * 2.2 # ...which is walled off
		await _wait(3)
		player.set_talk_focus(dummy)
		await _wait(90)
		var cam_dist := player.camera.global_position.distance_to(player.arm.global_position)
		print("     two-shot beside a wall: side %.0f, camera %.2f m from Teo at %s | + %s | - %s" % [player._talk_side, cam_dist, str(player.global_position), player.talk_spot_report(Player.TALK_ANGLE), player.talk_spot_report(-Player.TALK_ANGLE)])
		check("two-shot takes the free side when a wall is beside Teo", player._talk_side == -1.0)
		check("and the camera keeps its distance", cam_dist > 2.4)
		player.set_talk_focus(null)
		wall.queue_free()
		dummy.queue_free()
		await _wait(70)

	# --- children: each one talks on their own line ---
	player.global_position = pip.global_position + Vector3(0.5, 1, 1.6)
	hub.talk("Children")
	await _wait(6)
	check("Pip talks on his line", box.current_speaker == "Pip" and pip.talking and not wren.talking)
	box._next()
	await _wait(6)
	check("Wren answers on hers", box.current_speaker == "Wren" and wren.talking and not pip.talking)
	guard = 0
	while box.panel.visible and guard < 40:
		box._next()
		guard += 1
		await _wait(1)
	hub_scene.queue_free()
	await _wait(3)

	# --- field: Mirela at the waystone is the same human ---
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	await _wait(6)
	for i in 3: # the prologue adds her after a process frame (run without --fixed-fps the 6 physics frames can all fall in one)
		await get_tree().process_frame
	var m := main.get_node_or_null("Mirela")
	check("Mirela placed at the waystone", m != null)
	if m:
		check("field Mirela is a human", m.get_node_or_null("Mirela") is Npc and not _has_greybox(m))
		# art05 (eval 04 MUST 1): at the waystone the camera must keep Mirela in the picture on every one of her
		# lines, also when Teo walks about or swings while she talks, and never sit against the stone.
		var teo := main.get_node("Player") as Player
		var stone := get_tree().get_first_node_in_group("waystones") as Node3D
		teo.global_position = Vector3(stone.global_position.x, 1.0, stone.global_position.z + 3.0)
		teo.velocity = Vector3.ZERO
		await _wait(40)
		var fbox := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		check("the waystone talk starts", fbox != null and fbox.panel.visible and fbox.current_speaker == "Mirela")
		var moves := ["", "move_left", "move_back", "move_right", "move_forward"]
		var line := 0
		while fbox != null and fbox.panel.visible and line < 8:
			if fbox.current_speaker == "Mirela":
				var act: String = moves[line % moves.size()]
				if act != "":
					Input.action_press(act)
					await _wait(40)
					Input.action_release(act)
					teo.press("light")
				await _wait(110)
				var head: Vector3 = m.global_position + Vector3(0, 1.5, 0)
				var cam2 := teo.view_cam
				var sp2 := cam2.unproject_position(head)
				var vp2 := get_viewport().get_visible_rect().size
				var seen2 := not cam2.is_position_behind(head) and sp2.x > vp2.x * 0.04 and sp2.x < vp2.x * 0.96 and sp2.y > 0.0 and sp2.y < vp2.y * 0.8
				var flat := cam2.global_position - stone.global_position
				flat.y = 0.0
				print("     d %.1f off-axis %.2f vp %s fov %.0f " % [teo.global_position.distance_to(m.global_position), teo.talk_off_axis(), vp2, cam2.fov], teo.talk_spot_report(teo.cam_yaw.rotation.y))
				print("     waystone line %d (%s): Mirela at %.0f,%.0f px, camera %.2f m from the stone, side %.0f, sees her %s" % [line, act, sp2.x, sp2.y, flat.length(), teo._talk_side, teo._sees_talker(cam2.global_position)])
				check("waystone line %d: Mirela is in the picture" % line, seen2)
				check("waystone line %d: nothing between the camera and her" % line, teo._sees_talker(cam2.global_position))
				check("waystone line %d: camera at least 1 m off the stone" % line, flat.length() >= 1.0)
			fbox._next()
			line += 1
			await _wait(4)
	if m and m.get_node_or_null("Mirela") is Npc:
		# art05: a camera passing through a person must not show the inside of the body
		var mir := m.get_node("Mirela") as Npc
		var probe := Camera3D.new()
		add_child(probe)
		probe.global_position = mir.global_position + Vector3(0.2, 1.4, 0.2)
		probe.make_current()
		await _wait(3)
		check("a camera inside Mirela hides her model", not mir.human.visible)
		probe.global_position = mir.global_position + Vector3(0.0, 1.6, 3.0)
		await _wait(3)
		check("she is back when the camera leaves", mir.human.visible)
		probe.queue_free()
		await _wait(2)
	main.queue_free()
	Save.delete()
	await _wait(2)
	if fails.is_empty():
		print("PASS npc_test")
	else:
		print("FAILED npc_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
