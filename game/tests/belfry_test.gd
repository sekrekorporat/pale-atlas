## check-frames: 6000
## P3 part 2 checks (SPEC S3, S4): Drowned Belfry top-down camera, brazier order puzzle (wrong order resets, right
## order drains the water and drops the gate), satchel gated by the water, Cantor (ex Choir Moth) wake-up, phase 1 immunity +
## ember stun, phase 2 bell shockwave (hits on the floor, jump clears it), phase 3 floor collapse into the side-view
## shaft, death → flags, Mirela line, chapter-end card, quest log.
extends Node

var fails: Array[String] = []

const CHAMBER_C := Vector3(0, 0, -33) # belfry.gd CHAMBER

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
	# art17 P1 (spec 17 MAIN P1, msg 37243 point 1): the camera of a top-down room.
	check("P1a: TOP view pitch 80 +- 1 deg (%.1f)" % bel.top_pitch_deg(), absf(bel.top_pitch_deg() - 80.0) <= 1.0)
	var zone := player.cam_zone
	var fx_ok := true
	for x: float in [-7.0, -4.0, 0.0, 3.0, 6.0]:
		fx_ok = fx_ok and zone != null and is_equal_approx(zone.top_focus(Vector3(x, 0.9, -8)).x, 0.0)
	check("P1b: focus x fixed at 0 in the nave for Teo x -7..+6", fx_ok)
	check("P1b: vestry focus x 8 (%.2f), focus z clamped -16.5..-1.35 (%.2f / %.2f)" % [zone.top_focus(Vector3(11, 0.9, -9)).x,
			zone.top_focus(Vector3(0, 0.9, 1.6)).z, zone.top_focus(Vector3(0, 0.9, -19.6)).z],
			is_equal_approx(zone.top_focus(Vector3(11, 0.9, -9)).x, 8.0) and is_equal_approx(zone.top_focus(Vector3(0, 0.9, 1.6)).z, -1.35)
			and is_equal_approx(zone.top_focus(Vector3(0, 0.9, -19.6)).z, -16.5))
	# Teo inside the 1280x720 frame at the nave's four corners, the vestry's far corner and both doors (pinhole maths of
	# the zone's own view_transform, the view camera's FOV, keep-height): feet and body centre >= 100 px from every edge,
	# head top >= 40 px. art17 call: 100 px for the head is out of reach at the side walls with the focus x fixed (his
	# head is ~7.8 m under the camera there, 96 px from the edge even mid-nave: belfry geometry, see dev.md).
	var fov := player.view_cam.fov if player.view_cam else 65.0
	var fpx := 360.0 / tan(deg_to_rad(fov * 0.5))
	var p1_body := 1e9
	var p1_head := 1e9
	var p1_worst_at := ""
	for q: Vector3 in [Vector3(-7.6, 0.9, -19.6), Vector3(7.6, 0.9, -19.6), Vector3(-7.6, 0.9, 1.6), Vector3(7.6, 0.9, 1.6),
			Vector3(13.6, 0.9, -11.6), Vector3(0, 0.9, 1.8), Vector3(0, 0.9, -19.8)]:
		var xf: Transform3D = zone.view_transform(q)
		for h: float in [-0.9, 0.0, 0.75]:
			var d: Vector3 = xf.affine_inverse() * (q + Vector3(0, h, 0))
			var sx := 640.0 + d.x / -d.z * fpx
			var sy := 360.0 - d.y / -d.z * fpx
			var m := minf(minf(sx, 1280.0 - sx), minf(sy, 720.0 - sy))
			if h > 0.5:
				p1_head = minf(p1_head, m)
			elif m < p1_body:
				p1_body = m
				p1_worst_at = "%s h %.1f" % [str(q), h]
	check("P1b: Teo's feet + body >= 100 px inside every frame edge at 7 test points (worst %.0f px at %s), head >= 40 (%.0f)" % [p1_body, p1_worst_at, p1_head],
			p1_body >= 100.0 and p1_head >= 40.0)
	check("P1d: TopFill gone", bel.get_node_or_null("TopFill") == null)
	var pews := 0
	for c in bel.water.get_children():
		if c is CSGBox3D and is_equal_approx((c as CSGBox3D).size.x, 3.2):
			pews += 1
	check("P1e: no floating pews (%d)" % pews, pews == 0)
	# art13 (spec 13 P4 = QA11-11): a nave wall pier between the TOP camera and Teo fades to 0.8; clear, it is solid.
	var np5 := bel.find_child("NavePier5", true, false) as GeometryInstance3D
	check("nave piers are their own meshes (NavePier0..8, group nave_pier: %d)" % get_tree().get_nodes_in_group("nave_pier").size(), np5 != null and get_tree().get_nodes_in_group("nave_pier").size() >= 6)
	if np5:
		var keep := player.global_position
		player.global_position = Vector3(7.6, 0.9, -1.5)
		var pc: Vector3 = (np5.global_transform * np5.get_aabb()).get_center()
		var chest := player.global_position + Vector3(0, 1.2, 0)
		var ncam := pc + (pc - chest).normalized() * 6.0
		for i in 20:
			bel.update_nave_fade(1.0 / 60.0, ncam)
		check("nave pier between the TOP camera and Teo fades (CamFade %.2f)" % CamFade.current(np5), CamFade.current(np5) >= 0.7 and not CamFade.on_original(np5))
		for i in 20:
			bel.update_nave_fade(1.0 / 60.0, player.global_position + Vector3(0, 12, 0))
		check("nave pier solid again when clear (CamFade %.2f)" % CamFade.current(np5), CamFade.current(np5) == 0.0 and CamFade.on_original(np5))
		# art15 P2.1: the closer TOP camera (8.5 up, 6 back) looks through the south wall at Teo 1 m inside it.
		var sww := bel.get_node_or_null("SouthWallW") as GeometryInstance3D
		player.global_position = Vector3(-5, 0.9, 1.0)
		for i in 20:
			bel.update_nave_fade(1.0 / 60.0, player.global_position + Vector3(0, 8.5, 6.0))
		check("P2.1: south wall between the TOP camera and Teo fades (CamFade %.2f)" % (CamFade.current(sww) if sww else -1.0), sww != null and CamFade.current(sww) >= 0.7 and not CamFade.on_original(sww))
		player.global_position = Vector3(-5, 0.9, -9.0)
		for i in 20:
			bel.update_nave_fade(1.0 / 60.0, player.global_position + Vector3(0, 8.5, 6.0))
		check("art16 P4f (QA15-06): in the TOP view the south wall is off even with Teo mid-nave (CamFade %.2f), its collider stays" % (CamFade.current(sww) if sww else -1.0), sww != null and CamFade.current(sww) >= 0.99 and sww.get("use_collision") != false)
		var swe := bel.get_node_or_null("SouthWallE") as GeometryInstance3D
		check("art16 P4f: both halves (E %.2f)" % (CamFade.current(swe) if swe else -1.0), swe != null and CamFade.current(swe) >= 0.99)
		# art17 P1c: from solid to fully out in <= 0.3 s once the view is TOP (the near wall is never drawn in TOP)
		if sww:
			CamFade.set_fade(sww, 0.0)
			for i in 18:
				bel.update_nave_fade(1.0 / 60.0)
			check("P1c: south wall fully out within 0.3 s of TOP (CamFade %.2f)" % CamFade.current(sww), CamFade.current(sww) >= 0.99)
		player.global_position = keep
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
	# art13 (QA12-03): he waits while his intro line is on screen (released when it closes or after 2.5 s)
	# art16 P2a: the intro line now comes 3.4 s into the staged reveal; he holds while it runs (stage_test has the timeline)
	check("the Cantor holds during his reveal", moth.hold and bel.reveal_running())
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
	# art14 P3: with the HUD's boss bar (group boss_bar) the name lives on the bar; the corner card only without it
	# art15 P3: no boss name card at all (the bar names him); area cards are the small corner AreaCard
	var cantor_card := false
	for c in get_tree().get_nodes_in_group("area_card"):
		for lb in (c as Node).find_children("*", "Label", true, false):
			if str(lb.get("text")).to_lower().contains("cantor"):
				cantor_card = true
	check("no name card for the Cantor (the boss bar names him)", (card == null or card.text != "The Cantor") and not cantor_card)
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
		player.global_position = mp + Vector3(0.6, 0, 0.6) # art12: the fade also follows camera -> Teo; Teo by the boss
		for i in 3:
			bel.update_pier_fade(0.1, cam_in_line)
		check("pier between camera and boss fades (CamFade %.2f)" % CamFade.current(p3), CamFade.current(p3) >= 0.7 and not CamFade.on_original(p3))
		# art12: 4.5 m (was 3 m): the fade now tests the pier's whole box (capital + arch springer, 2.5 m deep), not its axis
		var side := Vector3(ax.x - mp.x, 0, ax.z - mp.z).normalized().cross(Vector3.UP) * 4.5
		for i in 6:
			bel.update_pier_fade(0.1, cam_in_line + side)
		check("pier back to solid once the camera moves 4.5 m aside (CamFade %.2f)" % CamFade.current(p3), CamFade.current(p3) == 0.0 and CamFade.on_original(p3))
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
		check("stair wall between camera and boss fades in 0.3 s (CamFade %.2f)" % CamFade.current(east), CamFade.current(east) >= 0.7)
		# clear = in the chamber on the line from the stair gap to the boss, Teo further along it
		var gap := Vector3(0, 0, -22.0)
		var mxz := Vector3(moth.global_position.x, 0, moth.global_position.z)
		var dirb := (mxz - gap).normalized()
		player.global_position = gap + dirb * 9.0 + Vector3(0, 1, 0)
		# art12: 6.0 m (was 4.5) so the camera is also clear of P3a's 2.0 m near fade round the stair-head walls
		var clear_cam := gap + dirb * 6.0 + Vector3(0, 1.5, 0) # in the chamber, between the walls and Teo
		for i in 3:
			bel.update_pier_fade(0.1, clear_cam)
		check("stair wall solid again 0.3 s after the camera is clear (CamFade %.2f, cam %s, boss %s)" % [CamFade.current(east), str(clear_cam), str(moth.global_position)], CamFade.current(east) == 0.0 and CamFade.on_original(east))
		check("stair wall keeps its collider", (east as CSGBox3D).use_collision)
		# art12 (spec 12 P3a): a camera 1.5 m from the stair-head wall (not in line with anything) thins it to 0.6.
		player.global_position = gap + dirb * 7.5 + Vector3(0, 1, 0)
		for i in 4:
			bel.update_pier_fade(0.1, Vector3(1.8 + 0.3 + 1.5, 1.5, -22.0))
		check("stair wall thins to 0.6 with the camera 1.5 m away (CamFade %.2f)" % CamFade.current(east), CamFade.current(east) >= 0.55)
	# art13 (spec 13 P3): during the fight EVERY cam_fade node thins to 0.6 with the camera within 3.0 m of it
	# (round 12's fight.png: the west stair tower filled the left third). A tower corner, camera 2.5 m off its side.
	var tower := bel.find_child("TowerStone0", true, false) as GeometryInstance3D
	if tower:
		var tb: AABB = tower.global_transform * tower.get_aabb()
		var tc := tb.get_center()
		var out := Vector3(tc.x - CHAMBER_C.x, 0, tc.z - CHAMBER_C.z).normalized()
		var tcam := tc + out * (maxf(tb.size.x, tb.size.z) * 0.5 + 2.5) + Vector3(0, 0.5, 0)
		for i in 4:
			bel.update_pier_fade(0.1, tcam)
		check("tower corner thins to 0.6 with the camera 2.5 m away (CamFade %.2f)" % CamFade.current(tower), CamFade.current(tower) >= 0.55)
		for i in 4:
			bel.update_pier_fade(0.1, CHAMBER_C + Vector3(0, 30, 0))
	else:
		check("TowerStone0 exists", false)
	# art12 (spec 12 P2): the fade is drawn by the material now (QA11-01: GeometryInstance3D.transparency is not drawn
	# by the Compatibility renderer). No fader uses the instance property; every cam_fade node has a fade copy; each one
	# reaches >= 0.7 within 0.3 s when it stands between the camera and the Cantor and is back on its own material
	# within 0.3 s once the camera is clear.
	var faders: Array[GeometryInstance3D] = []
	for n in get_tree().get_nodes_in_group("cam_fade"):
		# art13: nave piers join group cam_fade when CamFade registers them, but belfry.gd fades them by the TOP-view rule
		# (update_nave_fade, checked above), not by the boss-camera rule
		if n is GeometryInstance3D and bel.is_ancestor_of(n) and not n.is_in_group("nave_pier"):
			faders.append(n as GeometryInstance3D)
	var names := []
	for g in faders:
		names.append(String(g.name))
	check("cam_fade: 9 piers + 4 tower corners + 4 stair walls + 2 roof posts + beam (%d)" % faders.size(), faders.size() >= 20)
	var no_copy := []
	var never := []
	var stuck := []
	for g in faders:
		if not CamFade.register(g):
			no_copy.append(String(g.name))
			continue
		var c := (g.global_transform * g.get_aabb()).get_center()
		var tgt := moth.global_position + Vector3(0, 1.4, 0)
		var dir := (c - tgt).normalized()
		var ext := (g.global_transform * g.get_aabb()).size.length() * 0.5
		var cam := c + dir * (ext + 0.6)
		player.global_position = moth.global_position + Vector3(0.6, 0, 0.6)
		for i in 3:
			bel.update_pier_fade(0.1, cam)
		if CamFade.current(g) < 0.7 or CamFade.on_original(g):
			never.append("%s %.2f" % [g.name, CamFade.current(g)])
		# art13: clear = 6 m past the Cantor on the line from the fader (the camera AT the Cantor was within the 3.0 m
		# near-fade radius of the piers/posts beside him)
		var clear := tgt + (tgt - c).normalized() * 6.0
		for i in 3:
			bel.update_pier_fade(0.1, clear)
		if CamFade.current(g) != 0.0 or not CamFade.on_original(g):
			stuck.append("%s %.2f" % [g.name, CamFade.current(g)])
	check("every fader has a fade copy (%s)" % str(no_copy), no_copy.is_empty())
	check("every fader reaches 0.7 in 0.3 s in line camera -> Cantor (%s)" % str(never), never.is_empty())
	check("every fader is back on its own material 0.3 s after (%s)" % str(stuck), stuck.is_empty())
	var tr_src := (load("res://scripts/story/belfry.gd") as GDScript).source_code + (load("res://scripts/world/belfry_set.gd") as GDScript).source_code
	check("no fade through GeometryInstance3D.transparency left in belfry*.gd", not tr_src.contains("gi.transparency") and not tr_src.contains(".transparency = move_toward"))
	var fade_mat := ((faders[0].get_meta("cam_fade") as Dictionary)["copy"]) as ShaderMaterial
	check("the fade copy is the world_surface CAM_FADE variant", fade_mat != null and fade_mat.shader.code.contains("#define CAM_FADE") and fade_mat.shader.code.contains("discard"))
	# art12 (spec 12 P2c, QA11-02): with the lock on and Teo 0.5 m from each parapet, the camera stays over the deck.
	check("fight: the camera arm sees CameraWalls", player.arm.collision_mask & Layers.bit(Layers.CAMERA_WALL) != 0)
	var walls := bel.get_node_or_null("CameraWalls") as StaticBody3D
	check("CameraWalls on the camera-wall layer only", walls != null and walls.collision_layer == Layers.bit(Layers.CAMERA_WALL) and walls.collision_mask == 0 and player.collision_mask & Layers.bit(Layers.CAMERA_WALL) == 0)
	var key := player.get_node_or_null("TeoKey") as OmniLight3D
	check("fight: Teo carries the warm key light", key != null and not key.shadow_enabled and key.omni_range > 4.0)
	var tl: Dictionary = bel.teo_look_info()
	check("art16 P3: no jacket lift (%d surfaces); key %.1f; sky-side rim %.1f on %d meshes, lighting only layer %d" % [tl["jackets"], tl["key"], tl["rim"], tl["rim_meshes"], bel.TEO_RIM_LAYER], tl["jackets"] == 0 and is_equal_approx(tl["key"], bel.TEO_KEY_ENERGY) and tl["rim"] > 0.0 and tl["rim_meshes"] >= 1 and tl["rim_mask"] == 1 << (bel.TEO_RIM_LAYER - 1))
	check("art17 P4: camera-side fill %.1f on layer %d only, between the view camera and Teo" % [tl["fill"], bel.TEO_RIM_LAYER], tl["fill"] > 0.0 and tl["fill_mask"] == 1 << (bel.TEO_RIM_LAYER - 1))
	# art14 P2 (QA13-02): stair-head side walls off the arm + hidden, arena sealed for Teo's body only, ember seal line
	var si: Dictionary = bel.seal_info()
	check("fight: arena seal + ember line on, stair-head side walls hidden", si["seal"] and si["line"] and si["side_hidden"])
	var seal := bel.get_node_or_null("ArenaSeal") as StaticBody3D
	check("seal: Teo's body collides with it, the camera arm does not", seal != null and seal.collision_layer == Layers.bit(Layers.STAIR_SIDE_LAYER) and seal.collision_mask == 0 and player.collision_mask & Layers.bit(Layers.STAIR_SIDE_LAYER) != 0 and player.arm.collision_mask & Layers.bit(Layers.STAIR_SIDE_LAYER) == 0)
	check("stair-head side walls on the seal layer during the fight", bel._stair_side.size() == 2 and bel._stair_side.all(func(w): return w.collision_layer == Layers.bit(Layers.STAIR_SIDE_LAYER)))
	moth.hold = true
	var mpos := moth.global_position
	moth.global_position = bel.CHAMBER + Vector3(0, 3.2, 0)
	var C: Vector3 = bel.CHAMBER
	for edge: Array in [["west", Vector3(-10.45, 1, 0)], ["east", Vector3(10.45, 1, 0)], ["north", Vector3(0, 1, -9.45)], ["south", Vector3(-3.0, 1, 9.45)],
			["north-east corner", Vector3(10.45, 1, -9.45)], ["south-west corner", Vector3(-10.45, 1, 9.45)]]:
		player.global_position = C + edge[1]
		player.velocity = Vector3.ZERO
		if not is_instance_valid(player.lock_target):
			player.toggle_lock()
		var worst := Vector2.ZERO
		var arm_min := 99.0
		var hid := false
		for i in 60:
			await frames(1)
			player.global_position = C + edge[1]
			player.velocity = Vector3.ZERO
			player.health.reset()
			if i >= 30:
				var cp := player.view_cam.global_position - C
				worst = Vector2(maxf(worst.x, absf(cp.x)), maxf(worst.y, absf(cp.z)))
				arm_min = minf(arm_min, player.view_cam.global_position.distance_to(player.head_point()))
				hid = hid or player.near_hidden
		# art13 (QA12-05): the camera walls stand 2 m out, so the lens may hang up to ~2 m past the parapet (13.0 / 12.0)
		# but never collapses into Teo's back
		check("lock-on, Teo 0.5 m from the %s parapet: camera near the deck (|x| %.2f <= 13.0, |z| %.2f <= 12.0)" % [edge[0], worst.x, worst.y], worst.x <= 13.0 and worst.y <= 12.0)
		check("lock-on at the %s parapet: camera >= 1.5 m from Teo's head (%.2f) and Teo drawn (QA12-05)" % [edge[0], arm_min], arm_min >= 1.5 and not hid)
	moth.global_position = mpos
	moth.hold = false
	# art12 (QA11-07): the north parapet has no gap: a ray at knee height from the deck northwards hits something
	# Teo collides with, at x -1.5 / 0 / 1.5 (the old 3.2 m gap) and at x -6 (the old pieces).
	var space := player.get_world_3d().direct_space_state
	var north_ok := true
	for x: float in [-6.0, -1.5, 0.0, 1.5]:
		var q := PhysicsRayQueryParameters3D.create(C + Vector3(x, 0.6, -8.0), C + Vector3(x, 0.6, -12.0), player.collision_mask)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit["position"] as Vector3).z < C.z - 10.6:
			north_ok = false
	check("north parapet closed: Teo cannot walk off the deck at x -1.6..1.6 (QA11-07)", north_ok)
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
	# art13 (spec 13 P1): one stun takes at most 50 damage and never skips a phase; the rest is "guarded"
	moth.health.hurt(200.0, player)
	check("per-stun cap: one stun takes at most 50 (hp %.0f of %.0f)" % [moth.health.hp, moth.health.max_hp], moth.health.max_hp == 600.0 and absf(moth.health.hp - 550.0) < 0.01 and moth.phase == 1)
	check("window spent: further cuts are refused", not moth.hurtbox.take_hit(20.0, Vector3.ZERO, player, 1) and moth.guarded > 0)
	# the pacing itself is boss_pace_test's job: from here on the phases are pushed by hand under the old rules
	moth.pacing = false
	moth.health.invulnerable = false # still stunned: the old rule leaves him open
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
	var db0 := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if db0 != null and db0.panel.visible: # the test rushes the fight: drop the lines a player would have read by now
		db0.queue.clear()
		db0._next()
	moth.health.hurt(moth.health.hp + 1.0, player)
	await frames(3)
	check("moth down flag", Save.flag("belfry_moth_down") and Save.flag("mirela_joined"))
	# art16 P2d: the death beat (~2.8 s real) runs before the fight-over clean-up
	var bw := 0
	while bel.beat_t >= 0.0 and bw < 400:
		await get_tree().process_frame
		bw += 1
	check("art16 death beat ends (%d frames)" % bw, bel.beat_t < 0.0 and Engine.time_scale == 1.0)
	await frames(3)
	check("fight over: the camera arm no longer sees CameraWalls, the key light is gone", player.arm.collision_mask & Layers.bit(Layers.CAMERA_WALL) == 0 and not is_instance_valid(bel._teo_key))
	check("fight over: jacket back on its own material, rim gone", bel.teo_look_info()["jackets"] == 0 and bel.teo_look_info()["rim"] == 0.0 and bel.teo_look_info()["rim_meshes"] == 0)
	check("art17 P4: fight over, the camera-side fill is gone too", bel.teo_look_info()["fill"] == 0.0)
	check("fight over: seal gone, stair-head side walls back on WORLD and visible", not bel.seal_info()["seal"] and bel._stair_side.all(func(w): return w.visible and w.collision_layer == Layers.bit(Layers.WORLD)) and player.collision_mask & Layers.bit(Layers.STAIR_SIDE_LAYER) == 0)
	check("Mirela's line plays", (get_tree().get_first_node_in_group("dialogue_box") as DialogueBox).panel.visible)
	# art19 P1d (replaces art13 QA12-13's card after the lines): the closing lines play out in full and NO card
	# comes by itself; the way out is the lit doorway (cut to the nave), then one step outside the south door.
	var dbox := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var last_read := false
	var n := 0
	while n < 1500 and bel.end_card == null:
		if dbox.panel.visible and dbox.text_label.text == "No. Don't." and (dbox.text_label.visible_characters == -1 or dbox.text_label.visible_characters >= dbox.text_label.text.length()):
			last_read = true
		await get_tree().process_frame
		n += 1
	check("art19 P1d: 'No. Don't.' read in full and no card by itself (%d frames)" % n, last_read and bel.end_card == null and not Save.flag("chapter1_done"))
	check("art19 P1b: the doorway is lit", bel.way_open and bel.door_k >= 1.0)
	player.global_position = Vector3(6.0, bel.DOOR_SILL + 0.95, bel.LANE.z)
	await frames(80)
	check("art19 P1e: the white cut put Teo in the nave (%s)" % [player.global_position], Save.flag("belfry_way_out") and absf(player.global_position.z - bel.NAVE_SPOT.z) < 0.5 and not player.input_locked)
	player.global_position = Vector3(0, 1.0, bel.EXIT_Z + 0.5)
	await frames(10)
	check("chapter-end card", ended.size() == 1 and bel.end_card != null and Save.flag("chapter1_done"))
	check("QA12-13: F does not leave while the card fades in", not bel._card_ready)
	await frames(220)
	check("QA12-13: F works once the card is up", bel._card_ready)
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
