## check-frames: 20000
## art19 P1 (spec 19 MAIN P1, acceptance 1): the way out after the Cantor. From _on_moth_down: input free at
## 2.8 +- 0.2 s (the beat's end), door light > 0 by +3.2 s, goal = the lit doorway, the minimap's fight frame off by
## +2.6 s; a bot holding RIGHT from x 0 starts the white cut in <= 3.5 s without jumping (from x -11 <= 7.0 s, LEFT
## from x +11 <= 2.5 s); after the cut Teo at z -19.5 +- 0.3 facing south, belfry_way_out, goal = the south door, no
## enemy, input locked <= 0.9 s, the plug holds him south of z -20.6; holding south he is out past z 3.6 in <= 4.5 s,
## the card comes and only then chapter1_done; F -> Thistlecombe at the west gate (-27, 1, 0) facing east. Standing
## still 35 s in the shaft: the hint toast once at 12 s, no card. The two reload cases of (i).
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

func pframes(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func release_all() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		Input.action_release(a)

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

func fresh_flags(extra: Array = []) -> void:
	Save.delete()
	Save.data = Save._fresh()
	for f in ["has_lantern", "saltgrass_lit", "belfry_water_low"] + extra:
		Save.data["flags"][f] = true
	Save.write()

## The Belfry as the current scene (so F on the card can change scene without freeing this test).
func open_belfry() -> Node:
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	scene.get_node("Belfry").spawn_enemies = false
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	await frames(3)
	await pframes(2)
	return scene

func close(scene: Node) -> void:
	release_all()
	Engine.time_scale = 1.0
	if is_instance_valid(scene):
		scene.queue_free()
	await pframes(3)

func target_id() -> String:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or hud.get("wayfinder") == null:
		return "?"
	return str((hud.wayfinder as Wayfinder).target.get("id", ""))

func minimap_locked() -> bool:
	var hud := get_tree().get_first_node_in_group("hud")
	return hud != null and hud.wayfinder != null and hud.wayfinder.minimap != null and hud.wayfinder.minimap.locked

## Hold `action` until the cut starts (or `limit` s of game time); returns the seconds, -1 if it never started.
func walk_to_cut(bel: Node, player: Player, action: String, limit: float) -> Array:
	var t := 0.0
	var jumped := false
	Input.action_press(action)
	while t < limit and bel.cut_t < 0.0 and not bel._cut_swapped:
		await get_tree().physics_frame
		t += DT
		if player.velocity.y > 3.0:
			jumped = true
	release_all()
	return [t if (bel.cut_t >= 0.0 or bel._cut_swapped) else -1.0, jumped]

func _ready() -> void:
	Save.path = "user://wayout_test_save.json"
	await get_tree().process_frame # the root is busy while this node is set up
	await _main_run()
	for c in [["from x -11, RIGHT", -11.0, "move_right", 7.0], ["from x +11, LEFT", 11.0, "move_left", 2.5]]:
		await _side_run(c[0], c[1], c[2], c[3])
	await _hint_run()
	await _reload_runs()
	Engine.time_scale = 1.0
	Save.delete()
	Save.path = "user://pale_atlas_save.json"
	if fails.is_empty():
		print("PASS wayout_test")
	else:
		print("FAILED: %s" % [fails])
	get_tree().quit(0 if fails.is_empty() else 1)

# ---------------- the whole way: fight -> beat -> doorway -> cut -> south door -> card -> F -> hub ----------------
func _main_run() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	player.global_position = Vector3(0, 1, -26)
	var w := 0
	while not is_instance_valid(bel.moth) and w < 300:
		await frames(1)
		w += 1
	var moth = bel.moth
	check("the Cantor wakes at the stair head", is_instance_valid(moth))
	if not is_instance_valid(moth):
		await close(scene)
		return
	w = 0
	while bel.reveal_running() and w < 600:
		await frames(1)
		w += 1
	moth.pacing = false
	moth.health.invulnerable = false
	moth.health.hurt(moth.health.hp - moth.health.max_hp * 0.6, player)
	await frames(10)
	player.global_position = bel.CHAMBER + Vector3(0, 1, 3)
	player.velocity = Vector3.ZERO
	moth.health.invulnerable = false
	moth.health.hurt(moth.health.hp - moth.health.max_hp * 0.3, player)
	w = 0
	while player.global_position.y > bel.LANE.y + 3.0 and w < 400:
		await frames(1)
		player.health.reset()
		w += 1
	await frames(10)
	check("in the shaft (phase 3), x %.2f y %.2f cam %s" % [player.global_position.x, player.global_position.y, player.camera_mode_name()], player.global_position.y < bel.LANE.y + 3.0 and player.camera_mode_name() == "side")
	player.global_position = Vector3(0, bel.LANE.y + 1.0, bel.LANE.z)
	player.velocity = Vector3.ZERO
	await frames(20)
	check("before the kill: the wall is whole (plug in, no ramps, door hidden)", bel._door_plug.visible and bel._ramps.is_empty() and not bel._door_root.visible)
	# the kill
	moth.pacing = false
	moth.health.invulnerable = false
	moth.health.hp = 1.0
	moth.health.hurt(50.0, null)
	var rt := 0.0
	var free_at := -1.0
	var light_at := -1.0
	var mm_off_at := -1.0
	var ramps_at := -1.0
	var toast_early := false
	var ink_hi := 0.0
	var white_lo := 1.0
	var door_dark_seen := false
	var hud := get_tree().get_first_node_in_group("hud")
	while rt < 3.4:
		await get_tree().process_frame
		rt += DT # one process frame = DT of real time under --fixed-fps (the beat's clock is real time)
		if free_at < 0.0 and not player.input_locked and not bel._beat_on:
			free_at = rt
		if light_at < 0.0 and bel.door_k > 0.0:
			light_at = rt
		if mm_off_at < 0.0 and not minimap_locked():
			mm_off_at = rt
		if ramps_at < 0.0 and bel._ramps.size() == 4:
			ramps_at = rt
		if bel._beat_on and hud != null and str(hud.toast_text).begins_with("Quest updated: Leave"):
			toast_early = true
		for ln in get_tree().get_nodes_in_group("beat_lines"): # art24 P2.4: white low, ink up in the sky
			var lm := (ln as MeshInstance3D).material_override as StandardMaterial3D
			var rise: float = (ln as Node3D).global_position.y - float(ln.get_meta("y0", (ln as Node3D).global_position.y))
			if rise >= 5.0:
				ink_hi = maxf(ink_hi, lm.albedo_color.get_luminance())
			elif rise < 0.5:
				white_lo = minf(white_lo, lm.albedo_color.get_luminance())
		if bel._door_root.visible and bel.door_k <= 0.0:
			door_dark_seen = true
	print("     kill -> free %.2f s, ramps %.2f s, door light %.2f s, minimap frame off %.2f s" % [free_at, ramps_at, light_at, mm_off_at])
	check("input free at 2.8 +- 0.2 s (%.2f)" % free_at, absf(free_at - 2.8) <= 0.2)
	check("the 4 ramps are built while the camera is on the sky (1.5..2.8 s: %.2f)" % ramps_at, ramps_at >= 1.4 and ramps_at <= 2.85)
	check("door light > 0 by +3.2 s (%.2f)" % light_at, light_at > 0.0 and light_at <= 3.2)
	check("minimap fight frame off by +2.6 s (%.2f)" % mm_off_at, mm_off_at >= 0.0 and mm_off_at <= 2.6)
	check("goal = the lit doorway (%s)" % target_id(), target_id() == "shaft_door")
	check("no 'Quest updated' toast during the locked beat", not toast_early)
	# art24 P2.3 (QA22-02): the opened doorway before its light is dark stone, not pure black (sRGB luma >= 0.06)
	var dd: Color = bel._door_mat.get_shader_parameter("base")
	check("the unlit doorway reads as dark stone (seen %s, luma %.3f, jambs %.3f; >= 0.06)" % [door_dark_seen, dd.get_luminance() * 0.8, bel.BEAT_INK.get_luminance()], dd.get_luminance() * 0.8 >= 0.06 and bel.BEAT_INK.get_luminance() >= 0.06)
	check("death lines: white near him (min luma %.2f >= 0.8), ink once 5 m up in the sky (max luma %.2f <= 0.12)" % [white_lo, ink_hi], white_lo >= 0.8 and ink_hi > 0.0 and ink_hi <= 0.12)
	var qa_seen := false
	for i in 120:
		await get_tree().process_frame
		if hud != null and (str(hud.toast_text) == "Quest updated: Leave the Belfry (south door)" or hud.toast_queue.has("Quest updated: Leave the Belfry (south door)")):
			qa_seen = true
	check("'Quest updated: Leave the Belfry (south door)' toast after the beat", qa_seen)
	check("door light full 0.6 s after _end_beat (%.2f)" % bel.door_k, bel.door_k >= 1.0)
	check("ramp heights: 1.2 m rise over 2.4 m on both faces of both steps", is_equal_approx(bel.ramp_height(4.75), bel.LANE.y + 1.2) and is_equal_approx(bel.ramp_height(2.35), bel.LANE.y) and is_equal_approx(bel.ramp_height(-7.25), bel.LANE.y + 1.2))
	# the bot: hold RIGHT from x 0
	var x0 := player.global_position.x
	var r := await walk_to_cut(bel, player, "move_right", 6.0)
	check("holding RIGHT from x %.1f starts the cut in <= 3.5 s without jumping (%.2f s, jumped %s)" % [x0, r[0], r[1]], r[0] > 0.0 and r[0] <= 3.5 and not r[1])
	w = 0
	while (bel.cut_t >= 0.0 or not bel._cut_swapped) and w < 200:
		await get_tree().process_frame
		w += 1
	await frames(2)
	var p := player.global_position
	var face := wrapf(player.body.rotation.y, -PI, PI)
	check("after the cut: Teo at z -19.5 +- 0.3 (%.2f), x 0 (%.2f), facing south (yaw %.2f)" % [p.z, p.x, face], absf(p.z + 19.5) <= 0.3 and absf(p.x) <= 0.3 and absf(face) <= 0.2)
	check("belfry_way_out set, goal = the south door (%s)" % target_id(), Save.flag("belfry_way_out") and target_id() == "south_door")
	var alive := 0
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			alive += 1
	check("no enemy alive (%d)" % alive, alive == 0)
	check("input locked <= 0.9 s by the cut (%.2f)" % bel.cut_locked_s, bel.cut_locked_s > 0.0 and bel.cut_locked_s <= 0.9 and not player.input_locked)
	check("TOP camera on the nave after the cut", player.camera_mode_name() == "top" and player.cam_zone == bel._top_zone)
	check("the stair is plugged, the chamber gone, daylight at the south door", bel.get_node_or_null("StairPlug") != null and not bel.chamber.visible and bel.get_node_or_null("Daylight") != null)
	check("no card yet, chapter not done", bel.end_card == null and not Save.flag("chapter1_done"))
	# north: the plug holds
	var min_z := 0.0
	Input.action_press("move_forward")
	for i in 150:
		await frames(1)
		min_z = minf(min_z, player.global_position.z)
	release_all()
	check("holding north: never past z -20.6 (min %.2f)" % min_z, min_z > -20.6)
	await frames(5)
	# south: out of the door
	var t := 0.0
	var done_early := false
	Input.action_press("move_back")
	var sill_y := 1e9 # art27a A2.1: Teo's y on the nave floor at the door (z 0.5..2.0), the reference for QA26-02
	while t < 6.0 and player.global_position.z <= bel.EXIT_Z:
		await frames(1)
		t += DT
		if Save.flag("chapter1_done") and bel.end_card == null:
			done_early = true
		if player.global_position.z > 0.5 and player.global_position.z < 2.0 and player.is_on_floor():
			sill_y = player.global_position.y
	release_all()
	check("holding south: past z 3.6 in <= 4.5 s (%.2f s)" % t, player.global_position.z > bel.EXIT_Z and t <= 4.5)
	check("chapter1_done only with the card", not done_early)
	await pframes(3)
	check("the card comes one step outside; chapter1_done now", bel.end_card != null and Save.flag("chapter1_done"))
	# art27a A2.1 (QA26-02, ADDENDUM 1): from the card's first frames to 3.0 s after it Teo stays on the paving outside the
	# south door (y within 0.1 m of the sill's), the camera >= 1.0 m above him, and he is on the floor at +3.0 s.
	var dy_max := 0.0
	var cam_min := 1e9
	var y_end := 0.0
	for i in 180:
		await frames(1)
		dy_max = maxf(dy_max, absf(player.global_position.y - sill_y))
		var cam3 := get_viewport().get_camera_3d()
		if cam3:
			cam_min = minf(cam_min, cam3.global_position.y - player.global_position.y)
		y_end = player.global_position.y
	check("QA26-02: card +0..3.0 s Teo stays on the paving outside the south door (sill y %.2f, max |dy| %.3f, y at +3 s %.2f, on_floor %s), camera >= 1.0 m above him (min %.2f)" % [sill_y, dy_max, y_end, player.is_on_floor(), cam_min], sill_y < 1e8 and dy_max <= 0.1 and player.is_on_floor() and cam_min >= 1.0)
	check("QA19-02: the save on the card Continues at the hub (scene %s, arrive_from %s)" % [Save.data["scene"], Save.flag("arrive_from")], String(Save.data["scene"]) == Save.HUB and Save.flag("arrive_from") == "belfry")
	w = 0
	while not bel._card_ready and w < 400:
		await pframes(1)
		w += 1
	var lines_over: bool = bel._dialogue_busy()
	if lines_over:
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		check("closing lines still playing finish over the card (box layer %d > card %d)" % [box.layer, bel.end_card.layer], box.layer > bel.end_card.layer)
		await press_interact()
		await pframes(3)
		check("F while a line plays reads it, does not leave (Belfry still in the tree, card up; valid %s, in tree %s, card %s)" % [is_instance_valid(bel), is_instance_valid(bel) and bel.is_inside_tree(), is_instance_valid(bel) and bel.end_card != null], is_instance_valid(bel) and bel.is_inside_tree() and bel.end_card != null)
		w = 0
		while bel._dialogue_busy() and w < 1800:
			await pframes(1)
			w += 1
		await pframes(4)
	await press_interact()
	check("F sets arrive_from = belfry", str(Save.flag("arrive_from", "")) == "belfry")
	w = 0
	while (get_tree().current_scene == null or not str(get_tree().current_scene.scene_file_path).ends_with("thistlecombe.tscn")) and w < 600:
		await pframes(1)
		w += 1
	var hub := get_tree().current_scene
	check("F -> Thistlecombe", hub != null and str(hub.scene_file_path).ends_with("thistlecombe.tscn"))
	if hub != null and hub.has_node("Player"):
		await frames(6)
		await pframes(4)
		var hp := hub.get_node("Player") as Player
		var hy := wrapf(hp.body.rotation.y, -PI, PI)
		var fwd := -hp.cam_yaw.global_basis.z
		check("at the west gate: within 1.5 m of (-27, 1, 0) (%s), facing east (yaw %.2f), camera looking east (%s)" % [hp.global_position, hy, fwd], hp.global_position.distance_to(Vector3(-27, 1, 0)) <= 1.5 and absf(hy - PI * 0.5) <= 0.2 and fwd.x > 0.9)
		check("arrive_from cleared", str(Save.flag("arrive_from", "")) == "")
		hub.queue_free()
		await pframes(3)

# ---------------- the bot from the lane's ends (post-beat state, no fight) ----------------
func _side_run(label: String, x: float, action: String, limit: float) -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	bel._qa_wayout_start(false)
	await frames(2)
	player.global_position = Vector3(x, bel.LANE.y + 1.0, bel.LANE.z)
	player.velocity = Vector3.ZERO
	await frames(20)
	var r := await walk_to_cut(bel, player, action, limit + 2.0)
	check("%s: the cut starts in <= %.1f s without jumping (%.2f s, jumped %s)" % [label, limit, r[0], r[1]], r[0] > 0.0 and r[0] <= limit and not r[1])
	await close(scene)

# ---------------- standing still: one hint at 12 s, no card ----------------
func _hint_run() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	bel._qa_wayout_start(false)
	var hud := get_tree().get_first_node_in_group("hud")
	var t := 0.0
	var hint_at := -1.0
	var hints := 0
	while t < 35.0:
		await get_tree().process_frame
		t += DT
		player.velocity.x = 0.0
		if hud != null and (hud.toast_queue.has(bel.HINT_TEXT) or str(hud.toast_text) == bel.HINT_TEXT) and hint_at < 0.0:
			hint_at = t
	hints = bel.hint_shown
	check("standing still 35 s: the hint once at 12 s (%.2f s, %d) and no card" % [hint_at, hints], hints == 1 and absf(hint_at - 12.0) <= 0.3 and bel.end_card == null and not Save.flag("chapter1_done"))
	await close(scene)

# ---------------- reloads (P1 i) ----------------
func _reload_runs() -> void:
	fresh_flags(["belfry_moth_down", "mirela_joined"])
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	await frames(20)
	var p := player.global_position
	check("reload between the kill and the card: no card, Teo at (0, floor, -19.5) (%s), way out, goal south door (%s)" % [p, target_id()], bel.end_card == null and absf(p.z + 19.5) <= 0.3 and absf(p.x) <= 0.3 and Save.flag("belfry_way_out") and target_id() == "south_door" and bel.get_node_or_null("StairPlug") != null)
	await close(scene)
	fresh_flags(["belfry_moth_down", "mirela_joined", "chapter1_done", "belfry_way_out"])
	scene = await open_belfry()
	bel = scene.get_node("Belfry")
	player = scene.get_node("Player") as Player
	await frames(20)
	p = player.global_position
	check("reload after the card: chamber fallen (plug in), Teo at the entrance (%s), no goal (%s), no card" % [p, target_id()], bel.get_node_or_null("StairPlug") != null and p.distance_to(bel.ENTRANCE) < 1.5 and target_id() == "" and bel.end_card == null)
	await close(scene)
