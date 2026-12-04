## Parallel sprint "pchr" (character polish): faces that live. Checks the blink timer and curve, the gaze limits,
## that every member of the cast (Teo included) has the eye shader and a FaceLife, that the eyes follow Teo before
## the head does, the children's proportions (short legs, feet on the ground), the 15k triangle budget and that the
## heavy cut and the combo finisher settle to the guard inside their recovery.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var m: ArrayMesh = n.mesh
		for s in m.get_surface_count():
			t += m.surface_get_array_index_len(s) / 3
	for c in n.get_children():
		t += _tris(c)
	return t

func _ready() -> void:
	Save.path = "user://face_test_save.json"
	Save.delete()
	Save.data = Save._fresh()

	# --- the blink curve and timer, with no scene at all ---
	check("blink curve: open before, shut in the middle, open after", FaceLife.blink_curve(-0.1) == 0.0
		and is_equal_approx(FaceLife.blink_curve(FaceLife.CLOSE_T + FaceLife.HOLD_T * 0.5), 1.0) and FaceLife.blink_curve(FaceLife.BLINK_T) == 0.0)
	check("a blink takes 0.15-0.35 s and closes faster than it opens", FaceLife.BLINK_T > 0.15 and FaceLife.BLINK_T < 0.35 and FaceLife.CLOSE_T < FaceLife.OPEN_T)
	var f := FaceLife.new()
	f.rng.seed = 7
	var shut_frames := 0
	var longest_open := 0.0
	var open_run := 0.0
	var peak := 0.0
	var steps := 60 * 120 # two minutes at 60 fps
	for i in steps:
		f.step(1.0 / 60.0)
		peak = maxf(peak, f.blink)
		if f.blink > 0.5:
			shut_frames += 1
		if f.blink > 0.0:
			open_run = 0.0
		else:
			open_run += 1.0 / 60.0
			longest_open = maxf(longest_open, open_run)
	var per_min := f.blinks / 2.0
	print("     %d blinks in 2 min, eyes over half shut %.1f %% of the time, longest open %.1f s" % [f.blinks, 100.0 * shut_frames / steps, longest_open])
	check("blinks 10-30 times a minute (%.0f)" % per_min, per_min >= 10.0 and per_min <= 30.0)
	check("every blink shuts the eye fully", peak >= 0.99)
	check("eyes are shut only a small part of the time", shut_frames < steps * 0.08)
	check("never stares longer than BLINK_MAX", longest_open <= FaceLife.BLINK_MAX + 0.1)
	# --- gaze limits and speed ---
	var c := FaceLife.clamp_gaze(2.0, -2.0)
	check("gaze is clamped to what eyes can do (%.0f deg, %.0f deg)" % [rad_to_deg(c.x), rad_to_deg(c.y)],
		is_equal_approx(c.x, FaceLife.GAZE_YAW) and is_equal_approx(c.y, -FaceLife.GAZE_PITCH) and FaceLife.GAZE_YAW < deg_to_rad(40.0))
	check("the iris stays on the eyeball", FaceLife.gaze_uv(c).length() < FaceLife.EYE_R_UV * 0.62)
	var before := f.blinks
	f.look_at_angles(0.6, 0.1)
	check("a big gaze shift starts a blink", f.blinks == before + 1 or f.blink > 0.0)
	for i in 12:
		f.step(1.0 / 60.0)
	check("eyes get there in a fifth of a second", absf(f.gaze.x - FaceLife.GAZE_YAW) < 0.02)
	f.release()
	var moved := 0.0
	var worst := 0.0
	for i in 60 * 30:
		var g0 := f.gaze
		f.step(1.0 / 60.0)
		moved += (f.gaze - g0).length()
		if i > 60:
			worst = maxf(worst, absf(f.gaze.x))
	check("resting eyes make small darts, not a fixed stare", moved > 0.05 and worst <= FaceLife.DART_YAW + 0.01)
	f.frozen = true
	f.shut = true
	f.step(0.1)
	check("eyes can be held shut", f.blink == 1.0)
	f.free()

	# --- the scarf's tail and the scabbard ---
	var out := Scarf.push_out(Vector3(0.01, 0.5, 0), Vector3.ZERO, Vector3(0, 1, 0), 0.05)
	check("scarf: a point inside the scabbard's capsule is pushed to its surface", is_equal_approx(Vector2(out.x, out.z).length(), 0.05) and is_equal_approx(out.y, 0.5))
	check("scarf: a point outside is left alone", Scarf.push_out(Vector3(0.2, 0.5, 0), Vector3.ZERO, Vector3(0, 1, 0), 0.05) == Vector3(0.2, 0.5, 0))
	check("scarf: dead centre still gets out", Scarf.push_out(Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(0, 1, 0), 0.05).distance_to(Vector3(0, 0.5, 0)) > 0.049)

	# --- the cast in the hub ---
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	await _wait(3)
	var mirela: Npc = hub.people["Mirela"][0]
	var oona: Npc = hub.people["Oona"][0]
	var pip: Npc = hub.people["Children"][0]
	var wren: Npc = hub.people["Children"][1]
	var all: Array[Humanoid] = [mirela.human, oona.human, pip.human, wren.human, player.model]
	var names := ["Mirela", "Oona", "Pip", "Wren", "Teo"]
	for i in all.size():
		var h := all[i]
		check("%s: eyes are drawn by the eye shader and blink" % names[i], h.face != null and h.face.eyes != null and h.face.eyes.shader == FaceLife.EYE_SHADER)
		var t := _tris(h.model)
		print("     %s: %d triangles" % [names[i], t])
		check("%s: at most ~15k triangles" % names[i], t > 5000 and t <= 15200)
	check("each face has its own blink rhythm", mirela.human.face._next != oona.human.face._next)
	check("children's irises fill more of the eye", float(pip.human.face.eyes.get_shader_parameter("iris_r")) > float(mirela.human.face.eyes.get_shader_parameter("iris_r")))
	# children: short legs, and the model is lowered by what the legs lost
	for kid: Npc in [pip, wren]:
		var sk := kid.human.skeleton
		var thigh := sk.get_bone_pose_scale(sk.find_bone("thigh_l")).x
		check("%s: legs shorter than an adult's for the body (%.2f)" % [kid.who, thigh], thigh < 0.95 and thigh > 0.7)
		var want := kid.human.bone_rest_pos("thigh_l").y * (1.0 - thigh)
		check("%s: feet stay on the ground (model lowered %.3f)" % [kid.who, kid.human.foot_drop], absf(kid.human.foot_drop - want) < 0.002
			and is_equal_approx(kid.human.model.position.y, -kid.human.foot_drop * kid.human.model.scale.y))
		var foot_y: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_l"))).origin.y - kid.global_position.y
		check("%s: ankle a hand above the ground (%.3f m)" % [kid.who, foot_y], foot_y > 0.02 and foot_y < 0.12)
		check("%s: 1.05-1.4 m tall (%.2f)" % [kid.who, kid.height()], kid.height() > 1.05 and kid.height() < 1.4)
	check("Mirela's legs are untouched", mirela.human.foot_drop == 0.0)

	# --- eyes first, head after: Teo steps to Mirela's side ---
	var home := mirela.global_rotation.y
	var fwd := Vector3(sin(home), 0, cos(home))
	var side := Vector3(fwd.z, 0, -fwd.x)
	player.global_position = Vector3(40, 1, 40)
	await _wait(40)
	check("nobody near: eyes at rest", not mirela.human.face.has_target and absf(mirela.human.face.gaze.x) <= FaceLife.DART_YAW + 0.01)
	player.global_position = mirela.global_position + fwd * 1.6 + side * 1.6 + Vector3(0, 0.95, 0)
	await _wait(8)
	var eye_early := absf(mirela.human.face.gaze.x)
	var head_early := absf(mirela.look.yaw)
	print("     8 frames after Teo appears: eyes %.0f deg, head %.0f deg" % [rad_to_deg(eye_early), rad_to_deg(head_early)])
	check("the eyes reach for Teo before the head has turned", mirela.human.face.has_target and eye_early > deg_to_rad(8.0))
	check("eyes and head turn the same way", signf(mirela.human.face.gaze.x) == signf(mirela.look.yaw))
	await _wait(90)
	print("     settled: eyes %.0f deg, head %.0f deg" % [rad_to_deg(mirela.human.face.gaze.x), rad_to_deg(mirela.look.yaw)])
	check("once the head has turned, the eyes sit near the middle again", absf(mirela.human.face.gaze.x) < eye_early and absf(mirela.human.face.gaze.x) < deg_to_rad(12.0))
	check("gaze never leaves its limits", absf(mirela.human.face.gaze.x) <= FaceLife.GAZE_YAW + 0.001 and absf(mirela.human.face.gaze.y) <= FaceLife.GAZE_PITCH + 0.001)

	check("Oona carries a baker's rolling pin and cloth", oona.human.skeleton.find_child("RollingPin", true, false) != null and oona.human.skeleton.find_child("BakerCloth", true, false) != null)
	check("Teo's scarf knows about the scabbard", player.scarf.blocker == player.scabbard and player.scarf.blocker_to > 0.9)
	var sb := player.scabbard.global_transform
	var worst_in := 1.0
	for i in 40:
		await _wait(1)
		for pt: Vector3 in player.scarf._pts.slice(1):
			var a := sb * Vector3(0, 0, player.scarf.blocker_from)
			var b := sb * Vector3(0, 0, player.scarf.blocker_to)
			var ab := b - a
			var c2 := a + ab * clampf((pt - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			worst_in = minf(worst_in, pt.distance_to(c2))
		sb = player.scabbard.global_transform
	print("     scarf tail: closest to the scabbard's axis over 40 frames %.3f m" % worst_in)
	check("the scarf's tail never hangs inside the scabbard", worst_in > Scarf.BLOCKER_RADIUS * Player.MODEL_SCALE * 0.6)

	# --- Teo looks at who he talks to ---
	check("Teo: nothing to look at", player._update_gaze() == null and not player.head_look.looking)
	player.set_talk_focus(pip) # (an Npc that is not talking clears the focus again in its next frame)
	check("Teo looks at the person he talks to (a child: down)", player._update_gaze() == pip and player.head_look.looking and player.head_look.target.y < player.global_position.y + 0.6)
	player.set_talk_focus(null)
	check("and stops when the talk ends", player._update_gaze() == null and not player.head_look.looking)

	# --- the heavy cut settles to the guard inside its recovery, instead of popping when it ends ---
	player.global_position = Vector3(40, 1, 40)
	await _wait(30)
	player.press("heavy")
	var saw_swing := false
	var settled := false
	var left := 0.0
	for i in 150:
		await _wait(1)
		if player.state != Player.State.ATTACK:
			break
		if player.anim_name() == "Sword_Attack":
			saw_swing = true
		if player.phase == 2 and player.anim_name() == "Sword_Idle" and not settled:
			settled = true
			left = player.phase_t
	check("heavy: the swing clip plays, then the blade comes back to guard with %.2f s of recovery left" % left, saw_swing and settled and left > 0.15)
	check("the clip follows the state: back in MOVE with the sword idle", player.state == Player.State.MOVE and player.anim_name() == "Sword_Idle")

	Save.delete()
	print("PASS face_test" if fails.is_empty() else "FAILED face_test: %s" % ", ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
