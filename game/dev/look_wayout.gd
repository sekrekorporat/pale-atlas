extends Node
## art19 P1 (spec 19 MAIN P1 acceptance 2): native frames of the way out, the game's own camera and the REAL HUD
## (minimap with the goal, strip, toast), 1280x720:
##   wo_shaft.png  the shaft with the door light full (the post-beat state of ?qa=wayout, Teo at x 0)
##   wo_nave.png   0.5 s after the white cut's fade-in: Teo + the stair plug, the toast top-left
##   wo_south.png  the drained nave, TOP camera, Teo at z -3 facing south (daylight wedge)
##   wo_out.png    art21: Teo just outside the south door, before the card's white wash (player camera)
##   wo_card.png   the chapter card one step outside the south door
##   wo_hub.png    F -> Thistlecombe at the west gate, facing in
##   rw_wait.png   art25 P0: the baton on the lane at beat + 4.3 s (prints LOOKREWARD item <x> <y>); rw_got.png 0.8 s
##                 after the one F (the "Obtained" line above the minimap). The card then has its third line.
## + boxes.json (pixel rects = Camera3D.unproject_position of the world corners, min/max, rounded; BRIEF.md §1) and
## wo_log.txt. Measure: python3 /work/pale-atlas-ops/loop/iter_19/visual/wayout_measure.py <out_dir>
## Run: tools/look_wayout.sh <out_dir> (xvfb + llvmpipe, ~2 min; through heavyq).
var out_dir := "/tmp"
var scene: Node
var bel: Node
var player: Player
var boxes := {}
var log_lines: PackedStringArray = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out_dir = args[0]
	await get_tree().process_frame
	Save.path = "user://look_wayout_save.json"
	Save.data = Save._fresh()
	for f in ["has_lantern", "saltgrass_lit", "belfry_water_low", "map_hint_seen", "tip_move"]:
		Save.data["flags"][f] = true
	scene = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	bel = scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene # F on the card changes scene; this node stays
	await _secs(0.3)
	player = bel.get("player") as Player
	if OS.get_environment("LOOK_WAYOUT") == "card":
		await _card_only()
		return
	bel._qa_wayout_start(true)
	# the beat's end state: wait for the door light (QA_WAYOUT_WAIT + 0.6 s fade), then the toast at full
	var w := 0.0
	while bel.door_k < 1.0 and w < 12.0:
		await _secs(0.1)
		w += 0.1
	await _secs(0.35)
	_log("shaft: door_k %.2f, Teo %s, cam %s" % [bel.door_k, player.global_position, player.camera_mode_name()])
	await _shot("wo_shaft")
	var cam := get_viewport().get_camera_3d()
	var dz: float = bel.DOOR_Z - bel.DOOR_RECESS + 0.01
	boxes["door"] = _rect(cam, [Vector3(5, -12.8, dz), Vector3(7, -12.8, dz), Vector3(5, -9.8, dz), Vector3(7, -9.8, dz)])
	boxes["wall"] = _rect(cam, [Vector3(0, -12.8, -35), Vector3(2, -12.8, -35), Vector3(0, -9.8, -35), Vector3(2, -9.8, -35)])
	boxes["spill"] = _rect(cam, [Vector3(5.2, -12.8, -34), Vector3(6.8, -12.8, -34), Vector3(5.2, -12.8, -32), Vector3(6.8, -12.8, -32)])
	boxes["floor_ref"] = _rect(cam, [Vector3(-2, -14, -34), Vector3(-0.6, -14, -34), Vector3(-2, -14, -32), Vector3(-0.6, -14, -32)])
	var hud := get_tree().get_first_node_in_group("hud")
	var mm_rect := [1128, 568, 1260, 700]
	if hud and hud.get("wayfinder") and hud.wayfinder.minimap:
		var r: Rect2 = (hud.wayfinder.minimap as Control).get_global_rect()
		mm_rect = [roundi(r.position.x), roundi(r.position.y), roundi(r.end.x), roundi(r.end.y)]
	boxes["minimap"] = mm_rect
	# the field = wall + lane between the sky line (the wall's top edge) and the water line (the lane's front edge)
	var sky_y := cam.unproject_position(Vector3(player.global_position.x, -7.0, -35.0)).y
	var water_y := cam.unproject_position(Vector3(player.global_position.x, -14.0, -31.0)).y
	boxes["field"] = [0, clampi(roundi(sky_y) + 2, 0, 720), 1280, clampi(roundi(water_y), 0, 720)]
	_log("goal %s, minimap locked %s" % [hud.wayfinder.target.get("id", "") if hud else "?", hud.wayfinder.minimap.locked if hud else "?"])
	# art25 P0: the Cantor's baton. rw_wait = the follow camera back, beat + 4.3 s (the door's clock starts at
	# _end_beat), LOOKREWARD item <x> <y> = the rod's centre on screen; one F; rw_got 0.8 s after the press.
	w = 0.0
	while bel._door_t < 4.3 and w < 8.0:
		await _secs(1.0 / 60.0)
		w += 1.0 / 60.0
	var rod: Node3D = bel.get("baton")
	await _shot("rw_wait")
	if is_instance_valid(rod):
		var rs := cam.unproject_position(rod.global_position + Vector3(0, 0.02, 0)) * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))
		var gs := cam.unproject_position(rod.global_position + Vector3(0, bel.GLINT_UP, 0)) * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))
		var px_m := absf(cam.unproject_position(rod.global_position + Vector3(0.5, 0, 0)).x - cam.unproject_position(rod.global_position - Vector3(0.5, 0, 0)).x) * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))
		print("LOOKREWARD item %d %d" % [roundi(rs.x), roundi(rs.y)])
		_log("LOOKREWARD item %d %d glint %d %d px_per_m %.1f rod x %.2f Teo x %.2f door_t %.2f hold %.2f prompt '%s'" % [roundi(rs.x), roundi(rs.y), roundi(gs.x), roundi(gs.y), px_m, rod.global_position.x, player.global_position.x, bel._door_t, bel._beat_cam_hold, bel.nearest_use()])
		boxes["reward_item"] = [roundi(rs.x), roundi(rs.y)]
	else:
		_log("LOOKREWARD none: no baton at beat + %.2f s" % bel._door_t)
	# walk up to it if it is out of reach, then one F
	var dir := "move_right" if is_instance_valid(rod) and rod.global_position.x > player.global_position.x else "move_left"
	w = 0.0
	while is_instance_valid(rod) and bel.nearest_use() != "baton" and w < 4.0:
		Input.action_press(dir)
		await _secs(1.0 / 60.0)
		w += 1.0 / 60.0
	Input.action_release(dir)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _secs(1.0 / 60.0)
	ev = InputEventAction.new()
	ev.action = "interact"
	ev.pressed = false
	Input.parse_input_event(ev)
	await _secs(0.8)
	_log("rw_got: flag %s, obtained rows %d, locked %s, prompt '%s'" % [Save.flag("cantor_baton"), hud.obtained_rows.size() if hud else -1, player.input_locked, bel.nearest_use()])
	if hud and hud.obtained_rows.size() > 0:
		var orr: Rect2 = hud.obtained_rects()[0]
		var sc2 := 720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0)
		boxes["obtained"] = [roundi(orr.position.x * sc2), roundi(orr.position.y * sc2), roundi(orr.end.x * sc2), roundi(orr.end.y * sc2)]
	await _shot("rw_got")
	# walk right into the doorway: the white cut
	Input.action_press("move_right")
	w = 0.0
	while bel.cut_t < 0.0 and not bel._cut_swapped and w < 8.0:
		await _secs(1.0 / 30.0)
		w += 1.0 / 30.0
	Input.action_release("move_right")
	_log("cut started after %.2f s of walking at x %.2f" % [w, player.global_position.x])
	w = 0.0
	while (bel.cut_t >= 0.0 or not bel._cut_swapped) and w < 4.0:
		await _secs(1.0 / 30.0)
		w += 1.0 / 30.0
	await _secs(0.5)
	_log("nave: Teo %s, cam %s, locked %.2f s, toast '%s'" % [player.global_position, player.camera_mode_name(), bel.cut_locked_s, hud.toast_text if hud else ""])
	await _shot("wo_nave")
	# art21 P1.5: the same frame with the drained floor's macro / moss NOT halved (today's look) -> wo_nave_k1.png
	var trs := scene.find_children("*", "", true, false).filter(func(n): return n is TopRoom)
	if not trs.is_empty():
		var tr: TopRoom = trs[0]
		var k0 := TopRoom.FLOOR_DRY_K
		TopRoom.FLOOR_DRY_K = 1.0
		tr._applied = -1.0
		await _shot("wo_nave_k1")
		TopRoom.FLOOR_DRY_K = k0
		tr._applied = -1.0
		_log("wo_nave_k1: floor macro/moss at today's values (FLOOR_DRY_K 1.0), wo_nave at %.2f" % k0)
	# south to z -3
	Input.action_press("move_back")
	w = 0.0
	while player.global_position.z < -3.2 and w < 6.0:
		await _secs(1.0 / 30.0)
		w += 1.0 / 30.0
	Input.action_release("move_back")
	await _secs(0.4)
	player.velocity = Vector3.ZERO
	_log("south: Teo %s facing %.2f, goal %s" % [player.global_position, player.body.rotation.y, hud.wayfinder.target.get("id", "") if hud else "?"])
	await _shot("wo_south")
	cam = get_viewport().get_camera_3d()
	boxes["wedge"] = _rect(cam, [Vector3(-1, 0.02, 0.8), Vector3(1, 0.02, 0.8), Vector3(-1, 0.02, 2.0), Vector3(1, 0.02, 2.0)])
	boxes["wedge_ref"] = _rect(cam, [Vector3(-6, 0.0, 0.8), Vector3(-4, 0.0, 0.8), Vector3(-6, 0.0, 2.0), Vector3(-4, 0.0, 2.0)])
	_save_boxes() # early: the ruler only needs shaft + south
	# out of the door: the card
	Input.action_press("move_back")
	w = 0.0
	while bel.end_card == null and w < 6.0:
		await _secs(1.0 / 30.0)
		w += 1.0 / 30.0
	Input.action_release("move_back")
	# art21 P1 step 0: wo_out.png = the card camera with Teo outside the south door, without the card's white wash.
	# At the card's first frame the TOP camera is still blending out (Teo below the frame), so as in the round-19 clip
	# frame the owner saw (/work/.tmp/lead20/wo_card.png, wash ~20 %) the shot waits 0.6 s for the orbit camera and
	# hides the card layer for that one frame.
	_log("out: Teo %s at the card, cam %s" % [player.global_position, player.camera_mode_name()])
	await _secs(0.6)
	if bel.end_card:
		bel.end_card.visible = false
	_log("out: Teo %s, cam %s at %s, outside_day %s" % [player.global_position, player.camera_mode_name(), get_viewport().get_camera_3d().global_position, bel.outside_day_info() if bel.has_method("outside_day_info") else "?"])
	await _shot("wo_out")
	if bel.end_card:
		bel.end_card.visible = true
	w = 0.0
	while not bel._card_ready and w < 6.0:
		await _secs(0.1)
		w += 0.1
	await _secs(0.8)
	_log("card: up %s, ready %s, chapter1_done %s, lines playing %s" % [bel.end_card != null, bel._card_ready, Save.flag("chapter1_done"), bel._dialogue_busy()])
	await _shot("wo_card")
	w = 0.0
	while bel._dialogue_busy() and w < 30.0: # the closing lines finish over the card; F leaves after them
		await _secs(0.2)
		w += 0.2
	await _secs(0.3)
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	Input.parse_input_event(e)
	await _secs(0.05)
	e = InputEventAction.new()
	e.action = "interact"
	e.pressed = false
	Input.parse_input_event(e)
	w = 0.0
	while (get_tree().current_scene == null or not str(get_tree().current_scene.scene_file_path).ends_with("thistlecombe.tscn")) and w < 20.0:
		await _secs(0.1)
		w += 0.1
	await _secs(2.5)
	var hub := get_tree().current_scene
	var hp := hub.get_node_or_null("Player") as Player if hub else null
	if hp:
		_log("hub: Teo %s facing %.2f, cam forward %s" % [hp.global_position, hp.body.rotation.y, -hp.cam_yaw.global_basis.z])
	await _shot("wo_hub")
	_save_boxes()
	var f := FileAccess.open(out_dir + "/wo_log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_viewport().get_texture().get_image().save_png(out_dir + "/wo_end.png") # done marker
	get_tree().quit()

func _save_boxes() -> void:
	var f := FileAccess.open(out_dir + "/boxes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(boxes, "  "))
	f.close()


func _log(s: String) -> void:
	print("look_wayout: " + s)
	log_lines.append(s)

func _secs(t: float) -> void:
	var acc := 0.0
	while acc < t - 0.0001:
		await get_tree().process_frame
		acc += maxf(get_process_delta_time(), 0.001)

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])

func _rect(cam: Camera3D, pts: Array) -> Array:
	var x0 := 1e9
	var y0 := 1e9
	var x1 := -1e9
	var y1 := -1e9
	var sc := 720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	for p in pts:
		var s := cam.unproject_position(p) * sc
		x0 = minf(x0, s.x)
		y0 = minf(y0, s.y)
		x1 = maxf(x1, s.x)
		y1 = maxf(y1, s.y)
	return [roundi(x0), roundi(y0), roundi(x1), roundi(y1)]

## art25: LOOK_WAYOUT=card -> only wo_card.png with the baton taken (the card's third line), cheap: the 3D is off (the
## card's paper veil is opaque by the time the frame is taken, so the frame is the same as in the full run).
func _card_only() -> void:
	Save.data["flags"]["cantor_baton"] = true
	bel._wayout_qa = true
	get_viewport().disable_3d = true
	bel.chapter_end()
	var w := 0.0
	while not bel._card_ready and w < 8.0:
		await _secs(0.1)
		w += 0.1
	await _secs(0.8)
	_log("card only: ready %s after %.1f s, lines %s" % [bel._card_ready, w, bel.card_texts])
	await _shot("wo_card")
	var f := FileAccess.open(out_dir + "/wo_card_log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit()
