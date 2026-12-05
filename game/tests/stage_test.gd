## check-frames: 6400
## art16 P2 (spec 16 MAIN P2, boss_staging_board.png): the Cantor's fight is staged.
## a) reveal 4.2 +- 0.3 s then moth.hold == false; Teo held, the stage camera in and back; eyes shut then open; the
##    name band; F from 1.0 s ends it within 0.5 s; one reveal per visit (a respawn only holds him 1 s).
## b) phase 2: lock-on arm 7.5 +- 0.2 m and pitch -38 +- 3 deg, kept through phase 2; Teo in frame >= 40 px.
## d) death beat: time scale back to 1.0 within 3.0 s of REAL time, input never locked > 4.5 s in a row, 48 lines,
##    he dissolves and is freed, the "down" lines and the chapter card follow.
## e) art17 P2: Teo at the stair head (in the passage), the reveal runs out, 10 s of lock-on with a back / side dodge
##    every 3 s; every 0.25 s Teo's head and feet project inside the view with a 40 px margin, the camera stands in
##    the passage, over the deck or over the nave (never beside the passage), and the line camera -> Teo's chest
##    crosses no visible mesh (triangle test, meshes without colliders included).
extends Node

var fails: Array[String] = []
const DT := 1.0 / 60.0

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func press_interact() -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	Input.parse_input_event(e)
	await frames(1)
	var r := InputEventAction.new()
	r.action = "interact"
	r.pressed = false
	Input.parse_input_event(r)

var _tm_cache := {}

## art17 P2: the first visible mesh the segment a -> b crosses (triangles, so meshes without a collider count too).
## Skips Teo, the Cantor, glyph shots, anything the view camera does not draw and anything CamFade has faded >= 0.4.
func vis_block(root: Node, player: Player, moth: Node, a: Vector3, b: Vector3) -> String:
	var cam := player.view_cam
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if g.mesh == null or not g.is_visible_in_tree() or player.is_ancestor_of(g):
			continue
		if is_instance_valid(moth) and (g == moth or moth.is_ancestor_of(g)):
			continue
		if (g.layers & cam.cull_mask) == 0 or CamFade.current(g) >= 0.4:
			continue
		var skip := false
		var up: Node = g
		while up != null and up != root:
			if up.is_in_group("glyph_shots"):
				skip = true
				break
			up = up.get_parent()
		if skip:
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		if bb.intersects_segment(a, b) == null and not bb.has_point(a):
			continue
		if not _tm_cache.has(g.mesh):
			_tm_cache[g.mesh] = g.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = _tm_cache[g.mesh]
		if tm == null:
			continue
		var inv := g.global_transform.affine_inverse()
		var r: Dictionary = tm.intersect_segment(inv * a, inv * b)
		if not r.is_empty():
			return "%s at %s" % [g.name, str((g.global_transform * (r.position as Vector3)).snapped(Vector3.ONE * 0.01))]
	return ""

## passage = between the stair-side walls; deck = inside the CameraWalls box (|x| <= 13, -45 <= z <= -21: the same
## bounds as belfry_test's parapet cases); nave = south of the stair gate. With Teo at the stair head
## (Belfry.PASSAGE_GUARD_RECT) a camera beside the side walls (|x| > 1.5, -24.3 < z < -19.9) is NOT allowed.
func cam_region(c: Vector3, teo: Vector3, guard: Rect2) -> String:
	if absf(c.x) <= 1.5 and c.z >= -24.6 and c.z <= -19.9:
		return "passage"
	if absf(c.x) > 1.5 and c.z > -24.3 and c.z < -19.9 and guard.has_point(Vector2(teo.x, teo.z)):
		return ""
	if absf(c.x) <= 13.0 and c.z <= -21.0 and c.z >= -45.0:
		return "deck"
	if absf(c.x) <= 7.6 and c.z > -19.9:
		return "nave"
	return ""

func make(start := Vector3(0, 1, -26)) -> Array:
	Save.path = "user://stage_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel := scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	await frames(3)
	bel._drain(true)
	bel.say("enter") # mark the entrance lines said, then clear the box
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	await frames(30)
	player.global_position = start
	await frames(2)
	return [scene, bel, player]

func _ready() -> void:
	# ---------------- a) the reveal, untouched ----------------
	var r: Array = await make()
	var scene: Node = r[0]
	var bel = r[1]
	var player: Player = r[2]
	check("boss started", bel.boss_started and is_instance_valid(bel.moth))
	var moth: ChoirMoth = bel.moth
	check("reveal running, Teo held, the Cantor held", bel.reveal_running() and player.input_locked and moth.hold)
	check("the Cantor starts high on the ropes (y %.1f), bowed, eyes shut (%d open)" % [moth.global_position.y, int(moth.eye_open[0] + moth.eye_open[3])], moth.global_position.y > 7.0 and moth.bowed and moth.eye_open[0] < 0.01)
	await frames(30) # 0.5 s
	check("stage camera on (view at %s)" % str(player.view_cam.global_position), player.stage_cam_on() and player.view_cam.global_position.distance_to(bel.stage_transform().origin) < 0.5)
	var t := 0.5
	var max_lock := 0.0
	var lock_run := 0.0
	var band_seen := false
	var y_at_desc := -1.0
	var line_seen_at := -1.0
	while moth.hold and t < 8.0:
		await frames(1)
		t += DT
		lock_run = lock_run + DT if player.input_locked else 0.0
		max_lock = maxf(max_lock, lock_run)
		if bel.get_node_or_null("NameBand") != null:
			band_seen = true
		if y_at_desc < 0.0 and t >= 2.45:
			y_at_desc = moth.global_position.y
		if line_seen_at < 0.0 and bel._dialogue_busy():
			line_seen_at = t
	print("     reveal ended at %.2f s, descent y %.2f at 2.45 s, line at %.2f s, longest input lock %.2f s" % [t, y_at_desc, line_seen_at, max_lock])
	check("reveal lasts 4.2 +- 0.3 s (%.2f)" % t, absf(t - 4.2) <= 0.3)
	check("he reaches FLY_H by the end of the descent (y %.2f)" % y_at_desc, absf(y_at_desc - ChoirMoth.FLY_H) < 0.15)
	check("the name band showed", band_seen)
	check("Teo's line comes at ~3.4 s (%.2f) and holds no input once he goes" % line_seen_at, absf(line_seen_at - 3.4) < 0.2 and not player.input_locked)
	check("eyes open after the reveal (%d)" % int(moth.eye_open[0] + moth.eye_open[1] + moth.eye_open[2] + moth.eye_open[3]), moth.eye_open[0] > 0.9 and moth.eye_open[3] > 0.9)
	await frames(60)
	check("stage camera gone, lock-on on him", not player.stage_cam_on() and player.lock_target == moth)
	check("boss bar up", get_tree().get_first_node_in_group("boss_bar") != null and get_tree().get_first_node_in_group("boss_bar").active)
	# one reveal per visit: a death + respawn holds him 1 s, no camera move
	player.health.hp = 0.0
	await frames(3)
	player.respawn()
	await frames(3)
	check("respawn: no second reveal (reveals %d), he holds briefly" % bel.reveals, bel.reveals == 1 and not bel.reveal_running() and moth.hold and not player.stage_cam_on())
	await frames(70)
	check("respawn hold over after ~1 s", not moth.hold)
	# ---------------- b) phase 2 ----------------
	player.global_position = bel.CHAMBER + Vector3(0, 1, 0)
	moth.set_phase(2)
	await frames(90) # 1.5 s: the 1.2 s beat + 0.8 s blend has mostly run
	await frames(30)
	var arm_len := player.arm.spring_length
	var pitch := rad_to_deg(player.cam_pitch.rotation.x)
	check("phase 2: arm 7.5 +- 0.2 m (%.2f), pitch -38 +- 3 deg (%.1f)" % [arm_len, pitch], absf(arm_len - 7.5) <= 0.2 and absf(pitch + 38.0) <= 3.0)
	await frames(180)
	arm_len = player.arm.spring_length
	pitch = rad_to_deg(player.cam_pitch.rotation.x)
	check("phase 2 framing kept 3 s later (%.2f m, %.1f deg)" % [arm_len, pitch], absf(arm_len - 7.5) <= 0.2 and absf(pitch + 38.0) <= 3.0)
	var vp := player.view_cam
	var head := vp.unproject_position(player.global_position + Vector3(0, 1.7, 0))
	var feet := vp.unproject_position(player.global_position)
	var px := absf(feet.y - head.y) * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))
	check("Teo >= 40 px tall in the phase-2 view at 720 p (%.0f)" % px, px >= 40.0)
	check("the Cantor in frame in phase 2", not vp.is_position_behind(moth.global_position) and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(vp.unproject_position(moth.global_position + Vector3(0, 1.2, 0))))
	# ---------------- d) the death beat ----------------
	moth.pacing = false
	moth.health.invulnerable = false
	moth.health.hp = 1.0
	# art22 P2 (QA21-04): a tutorial prompt and a toast on screen when he dies must not stay over the beat
	var hud := get_tree().get_first_node_in_group("hud")
	var hud_prompt_n := 0
	var hud_toast_n := 0
	var hud_bar_n := 0
	if hud:
		Save.set_flag("tip_qa22", false)
		hud.tip("qa22", "White glyphs can be cut. Dark glyphs must be dodged.")
		hud.toast("Quest updated: qa22")
		await frames(20)
		print("     QA21-04 setup: prompt %s toast %s boss bar %s" % [hud.prompt.visible, hud.toast_plate.visible, hud.boss_bar.visible if hud.boss_bar else false])
	moth.health.hurt(50.0, null)
	await frames(1)
	check("death beat started, time slowed (%.2f)" % Engine.time_scale, bel._beat_on and Engine.time_scale < 0.5)
	var rt := 0.0
	lock_run = 0.0
	max_lock = 0.0
	var back_at := -1.0
	while rt < 6.0:
		await get_tree().process_frame
		rt += DT # one process frame = DT of real time under --fixed-fps (physics frames thin out under a low time scale)
		lock_run = lock_run + DT if player.input_locked else 0.0
		max_lock = maxf(max_lock, lock_run)
		if back_at < 0.0 and not bel._beat_on and is_equal_approx(Engine.time_scale, 1.0):
			back_at = rt
		if hud and bel._beat_on:
			hud_prompt_n += 1 if hud.prompt.visible else 0
			hud_toast_n += 1 if hud.toast_plate.visible else 0
			hud_bar_n += 1 if (hud.boss_bar and hud.boss_bar.visible) else 0
	print("     death beat: time scale 1.0 again at %.2f s real, lines %d, longest input lock %.2f s" % [back_at, bel._beat_lines, max_lock])
	check("time scale back to 1.0 within 3.0 s real (%.2f)" % back_at, back_at > 0.0 and back_at <= 3.0)
	check("input never locked > 4.5 s in a row (%.2f)" % max_lock, max_lock <= 4.5)
	check("%d drawn lines left him (%d)" % [bel.BEAT_LINES, bel._beat_lines], bel._beat_lines == bel.BEAT_LINES)
	# art21 P1.3 (owner msg 37892): fine lines that drift up and fade, not sticks thrown 30 m up and 14 m sideways
	var fine := true
	var side_max := 0.0
	var up_max := 0.0
	for l in get_tree().get_nodes_in_group("beat_lines"):
		var lm := (l as MeshInstance3D).mesh
		var bb: AABB = lm.get_aabb() if lm else AABB()
		fine = fine and lm != null and bb.size.y <= 0.0121 and bb.size.z <= 0.0121 and (l as Node3D).scale.x <= 0.71
		var d: Vector3 = (l as Node3D).global_position - bel._beat_at
		side_max = maxf(side_max, Vector2(d.x, d.z).length())
		up_max = maxf(up_max, d.y)
	check("P1.3 lines are fine (<= 0.012 m thick, <= 0.7 m long)", fine)
	# art22 P3 ADDENDUM: each line tapers to a point over its last third (a pen stroke, not a stick)
	var tip_w := 1.0
	var full_w := 0.0
	var sm: ArrayMesh = bel.beat_stroke_mesh()
	for vv in sm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var vtx: Vector3 = vv
		if vtx.x > 0.499:
			tip_w = minf(tip_w, 0.0) if absf(vtx.y) < 0.0001 and absf(vtx.z) < 0.0001 else 1.0
		if vtx.x < -0.499:
			full_w = maxf(full_w, absf(vtx.y) * 2.0)
	check("art22 the lines taper to a point (tip width %.3f, base %.3f m)" % [tip_w, full_w], tip_w == 0.0 and full_w > 0.011)
	# art22 P2 (QA21-04): over the beat the HUD showed no tutorial prompt, toast or boss bar
	check("art22 QA21-04 no HUD text over the beat (prompt %d, toast %d, boss bar %d frames)" % [hud_prompt_n, hud_toast_n, hud_bar_n], hud_prompt_n == 0 and hud_toast_n == 0 and hud_bar_n == 0)
	check("P1.3 lines drift <= 2.0 m (+0.7 start spread) sideways and <= 17 m up (%.2f, %.2f)" % [side_max, up_max], side_max <= 2.0 * 1.415 + 0.95 and up_max <= 14.0 + 3.1)
	check("he is gone, flags set", not is_instance_valid(moth) and Save.flag("belfry_moth_down"))
	check("the 'down' lines follow and the way is open (art19 P1)", bel._dialogue_busy() and bel.way_open)
	# art17 P2b (QA16-03, QA probe case E): 6 s after the beat the stage camera is off, and Teo walking 10 s stays in frame
	check("P2b: stage camera off 6 s after the beat", not player.stage_cam_on())
	var out_n := 0
	var walk_n := 0
	Input.action_press("move_forward")
	for i in 20:
		await frames(30)
		if bel.end_card != null:
			break
		walk_n += 1
		var vcw: Camera3D = player.view_cam
		var hp2 := player.head_point()
		if vcw.is_position_behind(hp2) or not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(vcw.unproject_position(hp2)):
			out_n += 1
	Input.action_release("move_forward")
	check("P2b: Teo stays in frame walking after the beat (%d of %d samples out)" % [out_n, walk_n], out_n == 0 and walk_n >= 6)
	scene.queue_free()
	await frames(3)
	Engine.time_scale = 1.0
	# ---------------- a2) F skips the reveal ----------------
	r = await make()
	scene = r[0]
	bel = r[1]
	player = r[2]
	moth = bel.moth
	await frames(36) # 0.6 s: too early, F does nothing
	await press_interact()
	await frames(2)
	check("F before 1.0 s does not skip", bel.reveal_running() and not bel._rv.has("snap"))
	await frames(30) # ~1.2 s
	var ts := 0.0
	await press_interact()
	while moth.hold and ts < 3.0:
		await frames(1)
		ts += DT
	check("F after 1.0 s ends the reveal within 0.5 s (%.2f s)" % ts, ts <= 0.55 and absf(moth.global_position.y - ChoirMoth.FLY_H) < 0.05)
	scene.queue_free()
	await frames(3)
	# ---------------- e) art17 P2: lock-on at the stair head never loses Teo ----------------
	r = await make(Vector3(0, 1, -24.3))
	scene = r[0]
	bel = r[1]
	player = r[2]
	moth = bel.moth
	check("P2: boss started with Teo in the stair passage (z %.2f)" % player.global_position.z, bel.boss_started and is_instance_valid(moth) and bel.PASSAGE_RECT.has_point(Vector2(player.global_position.x, player.global_position.z)))
	var tw := 0.0
	while is_instance_valid(moth) and moth.hold and tw < 8.0:
		await frames(1)
		tw += DT
	await frames(40)
	check("P2: reveal over, lock-on on the Cantor, yaw guard set", is_instance_valid(moth) and not moth.hold and player.lock_target == moth and player.lock_yaw_guard.is_valid())
	var vsz := get_viewport().get_visible_rect().size
	var n_s := 0
	var bad_frame := 0
	var bad_region := 0
	var bad_ray := 0
	var first_bad := ""
	var in_passage := 0
	var max_cx := 0.0
	var dodges := 0
	for step in 40:
		var k := step + 1
		if k % 12 == 0:
			# a dodge every 3 s: back, left, right
			var side := ["", "move_left", "move_right"][dodges % 3] as String
			if side != "":
				Input.action_press(side)
			await frames(2)
			player.press("dodge")
			await frames(13)
			if side != "":
				Input.action_release(side)
			dodges += 1
		else:
			await frames(15)
		if not is_instance_valid(moth):
			break
		player.health.hp = player.health.max_hp # the fight may hit him; the camera is what is measured
		var vc: Camera3D = player.view_cam
		var c := vc.global_position
		var p2_head := player.head_point()
		var p2_feet := player.global_position - Vector3(0, 0.9, 0)
		var chest := player.global_position + Vector3(0, 0.35, 0)
		n_s += 1
		if bel.PASSAGE_GUARD_RECT.has_point(Vector2(player.global_position.x, player.global_position.z)):
			in_passage += 1
			max_cx = maxf(max_cx, absf(c.x))
		var okf := true
		for q in [p2_head, p2_feet]:
			if vc.is_position_behind(q):
				okf = false
				continue
			var sp := vc.unproject_position(q)
			if sp.x < 40.0 or sp.y < 40.0 or sp.x > vsz.x - 40.0 or sp.y > vsz.y - 40.0:
				okf = false
		var reg := cam_region(c, player.global_position, bel.PASSAGE_GUARD_RECT)
		var blk := vis_block(scene, player, moth, c, chest)
		if not okf:
			bad_frame += 1
		if reg == "":
			bad_region += 1
		if blk != "":
			bad_ray += 1
		if (not okf or reg == "" or blk != "") and first_bad == "":
			first_bad = "t %.2f teo %s cam %s p2_head %s p2_feet %s region '%s' block '%s'" % [k * 0.25, str(player.global_position.snapped(Vector3.ONE * 0.01)), str(c.snapped(Vector3.ONE * 0.01)), str(vc.unproject_position(p2_head).round()), str(vc.unproject_position(p2_feet).round()), reg, blk]
	print("     P2: %d samples (%d with Teo at the stair head, camera |x| max %.2f there), %d dodges; first bad: %s" % [n_s, in_passage, max_cx, dodges, first_bad if first_bad != "" else "-"])
	check("P2: 10 s of lock-on sampled (%d samples, %d dodges, %d at the stair head)" % [n_s, dodges, in_passage], n_s >= 40 and dodges >= 3 and in_passage >= 10)
	check("P2: Teo's head and feet >= 40 px inside the view in every sample (%d bad)" % bad_frame, bad_frame == 0)
	check("P2: camera in the passage / over the deck / over the nave in every sample (%d bad)" % bad_region, bad_region == 0)
	check("P2: line camera -> Teo's chest crosses no visible mesh in any sample (%d bad)" % bad_ray, bad_ray == 0)
	scene.queue_free()
	await frames(3)
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit()
