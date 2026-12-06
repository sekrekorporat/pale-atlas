## art24 P1.2 (NieR gap 6.2): the turn plant. Teo runs +x for 1 s and the stick flips: (a) for the first 0.12 s his yaw
## moves <= 25 deg and his speed is <= 0.45 x run_speed by its end; (b) he faces within 20 deg of the new way no later
## than 0.26 s after the flip; (c) <= 2 clip switches in the 19 physics frames after it; (d) a dodge pressed 0.05 s after
## the flip starts within one frame; (e) a 90 deg turn does not plant.
## check-frames: 1200
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _release() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)

func _run(p: Player, action: String, n: int) -> void:
	_release()
	p.global_position = Vector3(30, 1, 30)
	p.velocity = Vector3.ZERO
	await frames(2)
	Input.action_press(action)
	await frames(n)

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	var p := main.get_node("Player") as Player
	await frames(2)
	p.global_position = Vector3(30, 1, 30)
	await frames(30)
	# --- the flip at run speed
	await _run(p, "move_right", 60)
	var v0 := Vector2(p.velocity.x, p.velocity.z).length()
	check("running before the flip (%.2f m/s > 4)" % v0, v0 > 4.0)
	var yaw0 := p.body.rotation.y
	var count0 := p.plant_count
	Input.action_release("move_right")
	Input.action_press("move_left")
	var max_yaw_a := 0.0
	var speed_a := 99.0
	var faced_at := -1
	var clips: Array[String] = [p.anim_name()]
	var lean_min := 0.0
	var trace := ""
	for i in 19:
		await frames(1)
		var fr := i + 1
		var want := p._input_dir()
		var yaw := p.body.rotation.y
		var sp := Vector2(p.velocity.x, p.velocity.z).length()
		if fr <= 7: # the first 0.12 s (7 physics frames = 0.117 s)
			max_yaw_a = maxf(max_yaw_a, absf(rad_to_deg(angle_difference(yaw0, yaw))))
		if fr == 7:
			speed_a = sp
		lean_min = minf(lean_min, p.body.rotation.x)
		if faced_at < 0 and want.length() > 0.1 and absf(rad_to_deg(angle_difference(yaw, atan2(want.x, want.z)))) <= 20.0:
			faced_at = fr
		if p.anim_name() != clips[clips.size() - 1]:
			clips.append(p.anim_name())
		trace += "%d:%.0f/%.2f/%s " % [fr, rad_to_deg(angle_difference(yaw0, yaw)), sp, p.anim_name().left(6)]
	print("TURN %s" % trace)
	check("the flip planted (%d)" % (p.plant_count - count0), p.plant_count - count0 == 1)
	check("(a) first 0.12 s: yaw moved %.1f deg (<= 25)" % max_yaw_a, max_yaw_a <= 25.0)
	check("(a) speed %.2f m/s by the end of the plant (<= 0.45 x %.1f = %.2f)" % [speed_a, p.run_speed, 0.45 * p.run_speed], speed_a <= 0.45 * p.run_speed)
	check("(a) he leans back on the planted foot (%.2f rad)" % lean_min, lean_min <= -0.08)
	check("(b) facing within 20 deg of the new way at %.3f s (<= 0.26)" % (faced_at / 60.0), faced_at > 0 and faced_at / 60.0 <= 0.26 + 0.001)
	check("(c) %d clip switches in 19 frames (<= 2): %s" % [clips.size() - 1, str(clips)], clips.size() - 1 <= 2)
	await frames(30)
	# --- (d) a dodge 0.05 s after the flip cancels the plant at once
	await _run(p, "move_right", 60)
	Input.action_release("move_right")
	Input.action_press("move_left")
	await frames(3)
	var planting := p.plant_t > 0.0
	p.press("dodge")
	await frames(1)
	check("(d) a dodge pressed 0.05 s into the plant (planting %s) starts within one frame (state %d)" % [planting, p.state], planting and p.state == Player.State.DODGE and p.plant_t <= 0.0)
	await frames(40)
	# --- (e) a 90 deg turn does not plant
	await _run(p, "move_right", 60)
	var count1 := p.plant_count
	Input.action_release("move_right")
	Input.action_press("move_forward")
	await frames(20)
	check("(e) a 90 deg turn does not plant (%d)" % (p.plant_count - count1), p.plant_count == count1)
	# --- (f) art25 P3.1 (QA24-01): a fast double reversal just after the push-off: <= 2 clip switches in the 15 physics
	# frames after the plant, never Idle. f1 = right -> left -> right (QA 24's case, the second flick 0.15 s later);
	# f2 = right -> left -> right -> left inside 0.25 s.
	for case in [["f1", [[0, "move_left"], [9, "move_right"]]], ["f2", [[0, "move_left"], [8, "move_right"], [14, "move_left"]]]]:
		await _run(p, "move_right", 60)
		var flips: Array = case[1]
		var cl: Array[String] = []
		var idle := false
		var tr := ""
		var plant_end := -1
		for fr in 31:
			for fl in flips:
				if fl[0] == fr:
					_release()
					Input.action_press(fl[1])
			await frames(1)
			var an := p.anim_name()
			if plant_end < 0 and fr > 0 and p.plant_t <= 0.0:
				plant_end = fr
			if plant_end >= 0 and fr < plant_end + 15 and (cl.is_empty() or an != cl[cl.size() - 1]):
				cl.append(an)
			if an.contains("Idle"):
				idle = true
			tr += "%d:%.2f/%s " % [fr, Vector2(p.velocity.x, p.velocity.z).length(), an.left(6)]
		print("     (%s) %s" % [case[0], tr])
		check("(%s) double reversal: %d clip switches in the 15 frames after the plant (<= 2) %s, never Idle (%s)" % [case[0], cl.size() - 1, str(cl), idle], cl.size() - 1 <= 2 and not idle)
		_release()
		await frames(30)
	_release()
	print("PASS" if fails.is_empty() else "FAIL %s" % [fails])
	get_tree().quit(0 if fails.is_empty() else 1)
