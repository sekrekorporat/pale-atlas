## check-frames: 4000
## art16 P2 (spec 16 MAIN P2, boss_staging_board.png): the Cantor's fight is staged.
## a) reveal 4.2 +- 0.3 s then moth.hold == false; Teo held, the stage camera in and back; eyes shut then open; the
##    name band; F from 1.0 s ends it within 0.5 s; one reveal per visit (a respawn only holds him 1 s).
## b) phase 2: lock-on arm 7.5 +- 0.2 m and pitch -38 +- 3 deg, kept through phase 2; Teo in frame >= 40 px.
## d) death beat: time scale back to 1.0 within 3.0 s of REAL time, input never locked > 4.5 s in a row, 48 lines,
##    he dissolves and is freed, the "down" lines and the chapter card follow.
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

func make() -> Array:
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
	player.global_position = Vector3(0, 1, -26)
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
	print("     death beat: time scale 1.0 again at %.2f s real, lines %d, longest input lock %.2f s" % [back_at, bel._beat_lines, max_lock])
	check("time scale back to 1.0 within 3.0 s real (%.2f)" % back_at, back_at > 0.0 and back_at <= 3.0)
	check("input never locked > 4.5 s in a row (%.2f)" % max_lock, max_lock <= 4.5)
	check("48 drawn lines left him (%d)" % bel._beat_lines, bel._beat_lines == 48)
	check("he is gone, flags set", not is_instance_valid(moth) and Save.flag("belfry_moth_down"))
	check("the 'down' lines or the chapter card follow", bel._dialogue_busy() or bel.end_card != null or bel._end_wait >= 0.0)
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
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit()
