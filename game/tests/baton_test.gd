## check-frames: 9000
## art25 P0 (spec 25 MAIN P0, headless acceptance): the Cantor's baton. After _end_beat exactly one baton node, on the
## lane, >= 2 m from Teo, at +0.6 s; a use press in the sky hold does nothing; in range nearest_use() = "baton"; one
## press -> flag, "Obtained" once, Teo's line once, node gone <= 1.6 s later, input_locked <= 0.4 s; the card has 3
## lines + hint with the flag and 2 + hint without; the east-wall hint is skipped with the flag on the east step; the
## reload cases of item 5 (saved x back, gone with the flag).
## art26 P1b (QA 25): the prompt shows in the first frame the baton is in range, strip line or not (sampled every 0.25 s
## from the beat: 0 samples in range with the prompt hidden); deaths at x -6 / 0 / +6 with Teo at 0 -> the rod 2-5 m
## from Teo and its screen x inside 160-1120 at 1280 wide; walking into the cut without F -> exactly one rod in the
## nave, >= 2 m from Teo, >= 1.5 m from any collider, on the line to the south door, and the take works there; a load
## in the nave without the flag -> the rod in the nave; with the flag -> none anywhere.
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

func batons() -> Array:
	var out := []
	for n in get_tree().get_nodes_in_group("cantor_baton"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			out.append(n)
	return out

func baton_lines(box: DialogueBox) -> int:
	var c := 0
	if box == null:
		return 0
	for q in box.queue:
		if q is Array and q.size() >= 2 and str(q[1]).begins_with("His baton"):
			c += 1
	if box.panel.visible and box.text_label.text.begins_with("His baton"):
		c += 1
	return c

func _ready() -> void:
	Save.path = "user://baton_test_save.json"
	await get_tree().process_frame
	await _take_run()
	await _prompt_run()
	await _spot_runs()
	await _nave_run()
	await _card_runs()
	await _hint_run()
	await _reload_runs()
	Engine.time_scale = 1.0
	Save.delete()
	Save.path = "user://pale_atlas_save.json"
	if fails.is_empty():
		print("PASS baton_test")
	else:
		print("FAILED: %s" % [fails])
	get_tree().quit(0 if fails.is_empty() else 1)

func _take_run() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	var hud := get_tree().get_first_node_in_group("hud")
	bel._qa_wayout_start(false) # _end_beat now
	await frames(30)
	check("no baton before +0.6 s (%d at +0.5 s)" % batons().size(), batons().size() == 0)
	await frames(8)
	var bs := batons()
	check("exactly one baton at +0.63 s (%d)" % bs.size(), bs.size() == 1)
	if bs.size() != 1:
		await close(scene)
		return
	var b: Node3D = bs[0]
	var bp := b.global_position
	var teo := player.global_position
	check("on the lane floor: (%.2f, %.3f, %.2f), lane y %.1f z %.1f" % [bp.x, bp.y, bp.z, bel.LANE.y, bel.LANE.z], absf(bp.y - bel.LANE.y) < 0.05 and absf(bp.z - bel.LANE.z) < 0.05)
	check(">= 2 m from Teo (%.2f m) and from his drop (%.2f m), on a flat stretch" % [absf(bp.x - teo.x), absf(bp.x - bel._drop_px)], absf(bp.x - teo.x) >= 2.0 and absf(bp.x - bel._drop_px) >= 2.0 and (absf(bp.x) <= 2.06 or absf(bp.x) >= 9.94))
	check("saved x = %.2f" % float(Save.data.get("baton_x", -99.0)), absf(float(Save.data.get("baton_x", -99.0)) - bp.x) < 0.01)
	# the sky hold (0.8 s from _end_beat): a press beside it does nothing
	player.global_position = Vector3(bp.x - 1.0, player.global_position.y, bel.LANE.z)
	player.velocity = Vector3.ZERO
	await frames(1)
	var held: bool = bel._beat_cam_hold >= 0.0
	await press_interact()
	await frames(2)
	check("a press in the sky hold (hold on: %s) does nothing: no flag, rod still there, prompt %s" % [held, bel.nearest_use()], held and not Save.flag("cantor_baton") and batons().size() == 1)
	await frames(20)
	player.global_position = Vector3(bp.x - 1.0, player.global_position.y, bel.LANE.z)
	await frames(2)
	check("in range nearest_use() = baton (%s)" % bel.nearest_use(), bel.nearest_use() == "baton")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var strip_on: bool = box != null and box.panel.visible
	var shown0: int = hud.obtained_shown
	await press_interact()
	var t := 0.0
	var locked_s := 0.0
	var gone_at := -1.0
	var lines_after := baton_lines(box)
	var plate_a := 0.0
	while t < 2.5:
		await get_tree().physics_frame
		t += DT
		if player.input_locked:
			locked_s += DT
		if gone_at < 0.0 and not is_instance_valid(bel.baton) and batons().is_empty():
			gone_at = t
		lines_after = maxi(lines_after, baton_lines(box))
		if t > 0.3 and t < 0.9 and hud.obtained_rows.size() > 0:
			plate_a = maxf(plate_a, (hud.obtained_rows[0]["plate"] as Control).modulate.a)
	check("one press (strip line on screen: %s) -> flag cantor_baton" % strip_on, Save.flag("cantor_baton"))
	check("obtained shown once (%d), text '%s', on screen over the strip line (alpha %.2f)" % [hud.obtained_shown - shown0, hud.obtained_rows[0]["text"] if hud.obtained_rows.size() > 0 else "", plate_a], hud.obtained_shown - shown0 == 1 and plate_a > 0.95)
	check("Teo's line queued once (%d)" % lines_after, lines_after == 1)
	check("node gone %.2f s after the press (<= 1.6)" % gone_at, gone_at > 0.0 and gone_at <= 1.6)
	check("input_locked %.2f s (<= 0.4)" % locked_s, locked_s <= 0.4 and not player.input_locked)
	await press_interact()
	await frames(5)
	check("a second press: nothing more (%d obtained)" % (hud.obtained_shown - shown0), hud.obtained_shown - shown0 == 1 and batons().is_empty())
	await close(scene)

func _prompt_run() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	bel._qa_wayout_start(false)
	var t := 0.0
	var samples := 0
	var in_range := 0
	var bad := 0
	var strip_samples := 0
	var first_in := -1.0
	var first_shown := -1.0
	var placed := false
	var k := 0
	while t < 12.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if not placed and is_instance_valid(bel.baton):
			placed = true
			player.global_position = Vector3(bel.baton.global_position.x - 1.0, player.global_position.y, bel.LANE.z)
			player.velocity = Vector3.ZERO
		k += 1
		if k % 15 != 0:
			continue
		samples += 1
		if bel.nearest_use() == "baton":
			in_range += 1
			if first_in < 0.0:
				first_in = t
			var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
			if box != null and box.panel.visible and box.strip:
				strip_samples += 1
			if bel.prompt.visible and first_shown < 0.0:
				first_shown = t
			if not bel.prompt.visible:
				bad += 1
	check("prompt every 0.25 s from the beat: %d samples, %d with the baton in range (%d of them under a strip line), %d with the prompt hidden (first in range %.2f s, first shown %.2f s)" % [samples, in_range, strip_samples, bad, first_in, first_shown], in_range > 10 and strip_samples > 0 and bad == 0)
	await close(scene)

func _spot_runs() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	bel._qa_wayout_start(false)
	player.global_position = Vector3(0, bel.LANE.y + 1.0, bel.LANE.z)
	await frames(45)
	var cam := get_viewport().get_camera_3d()
	var vw := float(get_viewport().get_visible_rect().size.x)
	for dx in [-6.0, 0.0, 6.0]:
		bel._beat_at = Vector3(dx, bel.LANE.y, bel.LANE.z)
		bel._drop_px = 0.0
		player.global_position = Vector3(0, bel.LANE.y + 1.0, bel.LANE.z)
		var x: float = bel.baton_spot()
		var sx := -1.0
		if cam:
			sx = cam.unproject_position(Vector3(x, bel.LANE.y + bel.GLINT_UP, bel.LANE.z)).x / vw * 1280.0
		check("death at x %+.0f, Teo at 0: the rod at x %.2f = %.2f m from Teo (2-5), screen x %.0f of 1280 (160-1120)" % [dx, x, absf(x), sx], absf(x) >= 2.0 and absf(x) <= 5.0 and sx >= 160.0 and sx <= 1120.0)
	await close(scene)

func _collider_clear(scene: Node, pos: Vector3, r: float, exclude: Array) -> float:
	# smallest horizontal clearance to any collider between 0.2 and 2.2 m above the floor (cylinder query, r = radius)
	var space := (scene as Node).get_viewport().world_3d.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = 2.0
	q.shape = cyl
	q.transform = Transform3D(Basis(), pos + Vector3(0, 1.2, 0))
	q.exclude = exclude
	q.collide_with_areas = false
	var hits := space.intersect_shape(q, 16)
	return -1.0 if hits.size() > 0 else r

func _nave_run() -> void:
	fresh_flags()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	var hud := get_tree().get_first_node_in_group("hud")
	bel._qa_wayout_start(false)
	await frames(45)
	check("nave run: the rod lies in the shaft first (%d, in nave %s)" % [batons().size(), bel.baton_in_nave], batons().size() == 1 and not bel.baton_in_nave)
	# walk on without F: straight into the cut
	bel._start_cut()
	var t := 0.0
	while t < 2.0:
		await get_tree().physics_frame
		t += DT
	var bs := batons()
	var ok_one: bool = bs.size() == 1 and bel.baton_in_nave
	var bp: Vector3 = bs[0].global_position if bs.size() > 0 else Vector3.ZERO
	var teo := player.global_position
	var d_teo := Vector2(bp.x - teo.x, bp.z - teo.z).length()
	var clear := _collider_clear(scene, bp, 1.5, [player.get_rid()])
	var door: Vector3 = bel.SOUTH_DOOR
	var ns: Vector3 = bel.NAVE_SPOT
	var on_line := absf(bp.x - ns.x) < 0.3 and bp.z > ns.z and bp.z < door.z
	check("after the cut without F: exactly one rod in the nave (%d, in nave %s) at (%.2f, %.2f, %.2f)" % [bs.size(), bel.baton_in_nave, bp.x, bp.y, bp.z], ok_one)
	check("it lies %.2f m from Teo (>= 2), no collider within 1.5 m (%s), on the line NAVE_SPOT -> south door (%s)" % [d_teo, "clear" if clear > 0.0 else "HIT", on_line], d_teo >= 2.0 and clear > 0.0 and on_line)
	# the floor under it
	var space := player.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(bp + Vector3(0, 2.0, 0), bp + Vector3(0, -2.0, 0))
	rq.exclude = [player.get_rid()]
	var hit := space.intersect_ray(rq)
	check("on the nave floor (rod y %.3f, floor y %s)" % [bp.y, str(snappedf(float(hit["position"].y), 0.001)) if hit.size() > 0 else "-"], hit.size() > 0 and absf(float(hit["position"].y) - bp.y) < 0.06)
	# take it there
	player.global_position = Vector3(bp.x, teo.y, bp.z - 1.0)
	player.velocity = Vector3.ZERO
	await frames(3)
	check("in the nave nearest_use() = baton (%s), prompt shown %s" % [bel.nearest_use(), bel.prompt.visible], bel.nearest_use() == "baton" and bel.prompt.visible)
	var shown0: int = hud.obtained_shown
	await press_interact()
	t = 0.0
	var gone := false
	while t < 2.0:
		await get_tree().physics_frame
		t += DT
		if batons().is_empty():
			gone = true
	check("taken in the nave: flag %s, obtained %d, node gone %s" % [Save.flag("cantor_baton"), hud.obtained_shown - shown0, gone], Save.flag("cantor_baton") and hud.obtained_shown - shown0 == 1 and gone)
	await close(scene)

func _card_runs() -> void:
	for with_flag in [true, false]:
		fresh_flags(["cantor_baton"] if with_flag else [])
		var scene := await open_belfry()
		var bel := scene.get_node("Belfry")
		bel._wayout_qa = true
		bel.chapter_end()
		await frames(2)
		var tx: Array = bel.card_texts
		var body := tx.size() - 2 # minus the title and the hint
		var third := tx.has("Carried out: the Cantor's baton.")
		check("card %s the flag: %d lines + hint (%s)" % ["with" if with_flag else "without", body, tx], body == (3 if with_flag else 2) and str(tx[tx.size() - 1]).begins_with("[F]") and third == with_flag)
		await close(scene)

func _hint_run() -> void:
	fresh_flags(["cantor_baton"])
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	var player := scene.get_node("Player") as Player
	var hud := get_tree().get_first_node_in_group("hud")
	bel._qa_wayout_start(false)
	await frames(2)
	player.global_position = Vector3(4.35, bel.LANE.y + 2.6, bel.LANE.z)
	player.velocity = Vector3.ZERO
	var t := 0.0
	var toasted := false
	var on_step := true
	while t < 13.0:
		await get_tree().physics_frame
		t += DT
		player.velocity.x = 0.0
		if t > 1.0 and not bel.on_east_step():
			on_step = false
		if hud != null and (hud.toast_queue.has(bel.HINT_TEXT) or str(hud.toast_text) == bel.HINT_TEXT):
			toasted = true
	check("flag + Teo on the east step (%s, on step all along %s): the +12 s hint skipped (counted %d, toast %s), no cut" % [player.global_position, on_step, bel.hint_shown, toasted], on_step and bel.hint_shown == 1 and not toasted and bel.cut_t < 0.0)
	await close(scene)

func _reload_runs() -> void:
	fresh_flags(["belfry_moth_down", "mirela_joined", "chapter1_done", "belfry_way_out"])
	Save.data["baton_x"] = -11.5
	Save.write()
	var scene := await open_belfry()
	var bel := scene.get_node("Belfry")
	await frames(10)
	var bs := batons()
	var np: Vector3 = bel.baton_nave_pos()
	check("load after the card without the flag (saved shaft x -11.5): the rod in the nave, not in the plugged shaft (%d, at %s, nave spot %s)" % [bs.size(), str(bs[0].global_position) if bs.size() > 0 else "-", str(np)], bs.size() == 1 and bs[0].global_position.distance_to(np) < 0.01)
	await close(scene)
	fresh_flags(["belfry_moth_down", "mirela_joined", "belfry_way_out"])
	scene = await open_belfry()
	bel = scene.get_node("Belfry")
	var pl := scene.get_node("Player") as Player
	await frames(10)
	bs = batons()
	np = bel.baton_nave_pos()
	check("load in the nave before the card without the flag: the rod in the nave (%d, at %s), Teo in the nave %s, %.2f m away" % [bs.size(), str(bs[0].global_position) if bs.size() > 0 else "-", str(pl.global_position), Vector2(np.x - pl.global_position.x, np.z - pl.global_position.z).length()], bs.size() == 1 and bs[0].global_position.distance_to(np) < 0.01 and pl.global_position.y > -5.0)
	await close(scene)
	fresh_flags(["belfry_moth_down", "mirela_joined", "chapter1_done", "belfry_way_out", "cantor_baton"])
	scene = await open_belfry()
	bel = scene.get_node("Belfry")
	await frames(10)
	check("load with the flag: gone (%d)" % batons().size(), batons().is_empty())
	await close(scene)
