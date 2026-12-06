## check-frames: 9000
## art25 P0 (spec 25 MAIN P0, headless acceptance): the Cantor's baton. After _end_beat exactly one baton node, on the
## lane, >= 2 m from Teo, at +0.6 s; a use press in the sky hold does nothing; in range nearest_use() = "baton"; one
## press -> flag, "Obtained" once, Teo's line once, node gone <= 1.6 s later, input_locked <= 0.4 s; the card has 3
## lines + hint with the flag and 2 + hint without; the east-wall hint is skipped with the flag on the east step; the
## reload cases of item 5 (saved x back, gone with the flag).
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
	check("load after the card without the flag: the rod back at its saved x (%d, x %s)" % [bs.size(), str(bs[0].global_position.x) if bs.size() > 0 else "-"], bs.size() == 1 and absf(bs[0].global_position.x + 11.5) < 0.01)
	await close(scene)
	fresh_flags(["belfry_moth_down", "mirela_joined", "chapter1_done", "belfry_way_out"])
	scene = await open_belfry()
	bel = scene.get_node("Belfry")
	await frames(10)
	bs = batons()
	check("no saved x: at the default x 2.0 (%s)" % (str(bs[0].global_position.x) if bs.size() > 0 else "-"), bs.size() == 1 and absf(bs[0].global_position.x - 2.0) < 0.01)
	await close(scene)
	fresh_flags(["belfry_moth_down", "mirela_joined", "chapter1_done", "belfry_way_out", "cantor_baton"])
	scene = await open_belfry()
	bel = scene.get_node("Belfry")
	await frames(10)
	check("load with the flag: gone (%d)" % batons().size(), batons().is_empty())
	await close(scene)
