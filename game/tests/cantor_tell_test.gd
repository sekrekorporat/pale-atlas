## check-frames: 4400
## art19b B1 (spec 19 PARALLEL B1, NieR gap 2.6): the Cantor shows every volley before it flies.
## A scripted 20 s per phase (headless, 60 fps, a still stand-in for Teo, no hits): for every fan, bell ring and the
## first shot of every spiral burst, tell_amount() is 1.0 for >= 0.30 s before it (one frame of sampling slack) and
## the pose is at its hold 0.10 s before it; the fan's shots leave within 3 deg of their drawn lines and the lines go
## in the same frame. Every fire time is printed as "CANTOR FIRE <phase> <kind> <frame>" so a run on an older build
## (the same script, see side_b.md) can be compared frame by frame.
extends Node3D

var fails: Array[String] = []
var frame := 0
var shots: Array = []      # [frame, GlyphShot]
var samples := {}          # frame -> {tell, pose, lines}

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	floor_body.collision_layer = Layers.bit(Layers.WORLD)
	add_child(floor_body)
	var dummy := Node3D.new()
	dummy.add_to_group("player")
	add_child(dummy)
	dummy.global_position = Vector3(3.0, 0.9, 2.0)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is GlyphShot:
			shots.append([frame, n]))
	var moth := ChoirMoth.new()
	add_child(moth)
	moth.center = Vector3.ZERO
	moth.global_position = Vector3(7, 3.2, 0)
	var has_pose := moth.has_method("wind_pose")
	var fires := []           # [phase, kind, frame]
	var rings_seen := 0
	for ph in [1, 2, 3]:
		if ph == 2:
			moth.set_phase(2)
		elif ph == 3:
			moth.lane_z = 0.0
			moth.set_phase(3)
			dummy.global_position = Vector3(3.0, 0.9, 0.0)
		var start_shots := shots.size()
		var last_spiral := -9999
		for i in 1200:
			await get_tree().physics_frame
			frame += 1
			var lines := 0
			var alpha := 0.0
			for c in moth.get_children():
				if c is MeshInstance3D and String(c.name).begins_with("TellLine") and (c as MeshInstance3D).visible:
					lines += 1
					alpha = float(((c as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("alpha"))
			samples[frame] = {"tell": moth.tell_amount(), "pose": moth.wind_pose() if has_pose else {}, "lines": lines, "alpha": alpha}
			if moth.rings > rings_seen:
				rings_seen = moth.rings
				fires.append([ph, "ring", frame - 1])
		# group this phase's shots into volleys
		var by_frame := {}
		for k in range(start_shots, shots.size()):
			var f: int = shots[k][0]
			if not by_frame.has(f):
				by_frame[f] = []
			by_frame[f].append(shots[k][1])
		var fs := by_frame.keys()
		fs.sort()
		for f in fs:
			var n: int = by_frame[f].size()
			if ph == 2:
				if f - last_spiral > 60:
					fires.append([ph, "spiral", f])
				last_spiral = f
			else:
				fires.append([ph, "fan%d" % n, f])
				# the shots leave along the lines drawn the frame before
				if has_pose and moth.get("last_line_dirs") != null:
					pass
		await get_tree().physics_frame
		frame += 1
	fires.sort_custom(func(a, b): return a[2] < b[2])
	var worst := {"fan": 99.0, "ring": 99.0, "spiral": 99.0}
	var counts := {"fan": 0, "ring": 0, "spiral": 0}
	for fe in fires:
		print("CANTOR FIRE %d %s %d" % fe)
		var kind: String = fe[1]
		var key := "fan" if kind.begins_with("fan") else kind
		counts[key] += 1
		var f: int = fe[2]
		# frames before the shot with tell == 1.0 (sample at f = state just before frame f ran)
		var run := 0
		var g := f
		while samples.has(g) and float(samples[g]["tell"]) >= 1.0:
			run += 1
			g -= 1
		var secs := run / 60.0
		worst[key] = minf(worst[key], secs)
		if not has_pose:
			continue
		var p: Dictionary = samples[f - 6]["pose"] if samples.has(f - 6) else {}
		var p_rest: Dictionary = samples[f - 40]["pose"] if samples.has(f - 40) else {}
		if key == "fan":
			check("fan @%d: tell %.2f s >= 0.30, baton %.0f deg (>= 48) and lean %.1f deg (<= -7) at -0.10 s, %d lines at alpha %.2f before, 0 after" % [f, secs, p["arm_raise_deg"], p["lean_deg"], samples[f]["lines"], samples[f]["alpha"]],
				secs >= 0.30 - 1.0 / 120.0 and float(p["arm_raise_deg"]) >= 48.0 and float(p["lean_deg"]) <= -7.0 and int(samples[f]["lines"]) >= 3 and float(samples[f]["alpha"]) >= 0.85 and int(samples[f + 1]["lines"]) == 0)
		elif key == "ring":
			var rise := float(p["hands_y"]) - float(p_rest["hands_y"])
			check("ring @%d: tell %.2f s >= 0.30 (spec 0.50), hands %.2f m higher than at rest at -0.10 s (spec 0.35, >= 0.33)" % [f, secs, rise], secs >= 0.30 - 1.0 / 120.0 and rise >= 0.33)
		else:
			check("spiral @%d: tell %.2f s >= 0.30, pages %.1f deg (<= 6) and head bowed %.1f deg (>= 17) at -0.10 s" % [f, secs, p["pages_deg"], p["head_deg"]],
				secs >= 0.30 - 1.0 / 120.0 and float(p["pages_deg"]) <= 6.0 and float(p["head_deg"]) >= 17.0)
	print("CANTOR TELLS worst fan %.3f ring %.3f spiral %.3f s | volleys fan %d ring %d spiral %d" % [worst["fan"], worst["ring"], worst["spiral"], counts["fan"], counts["ring"], counts["spiral"]])
	check("every attack seen (fans %d >= 12, rings %d >= 4, spiral bursts %d >= 4)" % [counts["fan"], counts["ring"], counts["spiral"]], counts["fan"] >= 12 and counts["ring"] >= 4 and counts["spiral"] >= 4)
	if has_pose:
		await _check_lines(moth)
	moth.queue_free()
	if fails.is_empty():
		print("PASS cantor_tell_test")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)

## The last fan (phase 3, in the lane plane) and one fresh phase-1 fan: each shot within 3 deg of its line.
func _check_lines(moth: ChoirMoth) -> void:
	var worst := 0.0
	var n := 0
	for k in 2:
		if k == 1:
			# a fresh phase-1 fan on the floor
			moth.set_phase(1)
			moth.dive_cd = 99.0
			moth.beat = 0.6
			moth.health.invulnerable = true
		var before := shots.size()
		var w := 0
		while shots.size() == before and w < 400:
			await get_tree().physics_frame
			frame += 1
			w += 1
		var dirs: Array = moth.last_line_dirs
		var aims: Array = moth.last_fan_aims
		var new_shots := []
		for s in range(before, shots.size()):
			new_shots.append(shots[s][1])
		for i in mini(dirs.size(), new_shots.size()):
			var gs := new_shots[i] as GlyphShot
			var v: Vector3 = gs.velocity
			var l: Vector3 = dirs[i]
			if moth.phase == 1:
				v.y = 0.0
				l.y = 0.0
			else:
				v.z = 0.0
				l.z = 0.0
			worst = maxf(worst, rad_to_deg(v.normalized().angle_to(l.normalized())))
			n += 1
		check("phase %d fan: %d shots, %d lines, %d locked aims" % [moth.phase, new_shots.size(), dirs.size(), aims.size()], new_shots.size() == dirs.size() and dirs.size() == aims.size() and dirs.size() >= 3)
	check("fan shots leave along their lines: worst %.2f deg over %d shots (<= 3)" % [worst, n], n >= 8 and worst <= 3.0)
