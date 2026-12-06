## Art iterations 1-2: Teo is a rigged model, his animation follows the Player state, the swing clips land inside the
## combat windows, a dodge leaves afterimages of the real mesh, jumps have a start and a landing.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	var p := main.get_node("Player") as Player
	await frames(2)
	p.global_position = Vector3(30, 1, 30)
	await frames(30)
	check("player has a Humanoid model", p.model != null and p.model.skeleton != null)
	if p.model == null:
		print("FAIL no model")
		get_tree().quit(1)
		return
	check("65-bone rig", p.model.skeleton.get_bone_count() == 65)
	check("greybox capsule hidden", not (p.get_node("Body/Mesh") as Node3D).visible and not (p.get_node("Body/Nose") as Node3D).visible)
	check("old box blade hidden", not p.sword_pivot.visible)
	check("wickblade slung on the back at rest", p.sword != null and p.sword.get_parent() is BoneAttachment3D
		and (p.sword.get_parent() as BoneAttachment3D).bone_name == "spine_03" and not p.sword_in_hand())
	for clip in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Roll", "Hit_Chest", "Death01",
			"Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Attack", "Idle_Talking", "Sitting_Idle"]:
		check("clip " + clip, p.model.has_clip(clip))
	check("idle when standing", p.state == Player.State.MOVE and p.anim_name() == "Idle")
	# the pose really changes: the right hand moves between two moments of the idle
	var hand := p.model.skeleton.find_bone("hand_r")
	var a := p.model.skeleton.get_bone_global_pose(hand).origin
	await frames(40)
	var b := p.model.skeleton.get_bone_global_pose(hand).origin
	check("skeleton is animated", a.distance_to(b) > 0.0005)
	check("feet near the ground", absf(p.model.global_position.y - (p.global_position.y - 0.9)) < 0.05)
	# run
	Input.action_press("move_forward")
	await frames(50)
	check("run clip when moving fast", p.anim_name() == "Sprint" or p.anim_name() == "Jog_Fwd")
	# the scarf tail is a little chain: it trails behind him at a run and hangs down again at rest
	var knot: Vector3 = p.scarf._anchor.global_position
	var lag: float = (knot - p.scarf.tail_end()).dot(p.velocity.normalized())
	check("scarf tail trails behind at a run (%.2f m)" % lag, lag > 0.08)
	Input.action_release("move_forward")
	await frames(40)
	check("back to idle", p.anim_name() == "Idle")
	await frames(50)
	knot = p.scarf._anchor.global_position
	var hang: float = knot.y - p.scarf.tail_end().y
	check("scarf tail hangs down at rest (%.2f m)" % hang, hang > 0.22)
	# air
	p.press("jump")
	await frames(6)
	check("push-off clip on take-off", p.state == Player.State.AIR and p.anim_name() == "Jump_Start")
	await frames(12)
	check("air loop after the push-off", p.state == Player.State.AIR and p.anim_name() == "Jump")
	# The jump loop is rebuilt with running arms (hands 0.9 m apart; the library pose spreads them to 1.35 m).
	# This fails if Godot still serves a stale import of the clips (it once did: only the .bin had changed).
	await frames(14)
	var sk := p.model.skeleton
	var span := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin.distance_to(sk.get_bone_global_pose(hand).origin)
	check("jump keeps the arms in (span %.2f m)" % span, p.state == Player.State.AIR and span < 1.1)
	var landed := false
	for i in 70:
		await frames(1)
		if p.state == Player.State.MOVE:
			landed = true
			break
	await frames(2)
	check("landing clip on touch-down", landed and p.anim_name() == "Jump_Land")
	await frames(40)
	check("idle again after the landing", p.anim_name() == "Idle")
	# scabbard + arms
	check("scabbard stays on the back", p.scabbard != null and (p.scabbard.get_parent() as BoneAttachment3D).bone_name == "spine_03")
	var tip_y: float = p.model.to_local(p.sword.global_transform * Vector3(0, 0, Wickblade.TIP)).y
	var knee_y: float = sk.get_bone_global_pose(sk.find_bone("calf_r")).origin.y
	check("sheathed tip above the knees (tip %.2f m, knee %.2f m)" % [tip_y, knee_y], tip_y > knee_y + 0.05)
	var worst := 0.0
	for side in ["l", "r"]:
		var d: Vector3 = (sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin - sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin).normalized()
		worst = maxf(worst, rad_to_deg(asin(clampf(absf(d.x), 0.0, 1.0))))
	check("idle arms hang close to the body (%.0f deg out)" % worst, worst < 12.0)
	# Each swing clip's contact moment (fastest blade tip) lies inside the attack's active window, speed <= 1.5.
	var probe := Humanoid.create(Player.MODEL, 1.0)
	add_child(probe)
	probe.position = Vector3(60, 0, 60)
	await frames(1)
	for key in ["light1", "light2", "light3", "heavy"]:
		var c: Array = Player.ATTACK_CLIPS[key]
		var win: Array = Player.HEAVY if key == "heavy" else Player.LIGHT[int(key.right(1)) - 1]
		var r := Humanoid.blade_contact(probe, c[0], Wickblade.hand_xf(probe))
		var game_t: float = (float(r[0]) - Player.attack_clip_start(key)) / float(c[1]) # seconds after the attack starts
		check("%s contact %.3f s in the active window %.2f-%.2f (clip speed %.2f)" % [key, game_t, win[1], float(win[1]) + float(win[2]), c[1]],
			game_t >= float(win[1]) and game_t <= float(win[1]) + float(win[2]) and float(c[1]) <= 1.5)
		check("%s table contact matches the measured one (%.3f vs %.3f)" % [key, c[2], r[0]], absf(float(c[2]) - float(r[0])) < 0.02)
	probe.queue_free()
	# light combo
	p.press("light")
	await frames(3)
	check("light 1 clip", p.state == Player.State.ATTACK and p.anim_name() == "Sword_Regular_A")
	check("wickblade drawn into the right hand", p.sword_in_hand() and (p.sword.get_parent() as BoneAttachment3D).bone_name == "hand_r")
	check("scabbard still on the back when drawn", (p.scabbard.get_parent() as BoneAttachment3D).bone_name == "spine_03")
	var seg := 0
	var best_v := 0.0
	var best_phase := -1
	var prev_tip: Vector3 = p.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
	for i in 10:
		await frames(1)
		seg = maxi(seg, p.trail.segment_count())
		var tip_now: Vector3 = p.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
		if p.state == Player.State.ATTACK and tip_now.distance_to(prev_tip) > best_v:
			best_v = tip_now.distance_to(prev_tip)
			best_phase = p.phase
		prev_tip = tip_now
	check("blade trail follows the swing (%d segments)" % seg, seg >= 3)
	check("in play, light 1's fastest blade frame is in the active phase (phase %d, %.2f m/frame)" % [best_phase, best_v], best_phase == 1)
	await frames(4)
	p.press("light")
	await frames(14)
	check("light 2 clip", p.anim_name() == "Sword_Regular_B")
	await frames(60)
	p.press("heavy")
	await frames(3)
	check("heavy clip", p.anim_name() == "Sword_Attack")
	await frames(80)
	check("sword idle after the swing", p.state == Player.State.MOVE and p.anim_name() == "Sword_Idle")
	# art24 P1.1: light 3 raises the blade over Teo's head before it falls (2B holds the raise 2 frames at 30 fps,
	# lands 0.20 s after it). In play: tip above the top of the head >= 6 physics frames before contact, press -> contact
	# 0.24-0.27 s, contact (fastest tip) in the active phase.
	p.combo_step = 2
	p.combo_timer = 1.0
	p.press("light")
	var head_i := sk.find_bone("Head")
	var top_off := _head_top_off(p)
	var rows := []
	var prev3: Vector3 = p.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
	for i in 30:
		await frames(1)
		var tip3: Vector3 = p.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
		var head_y: float = (sk.global_transform * sk.get_bone_global_pose(head_i)).origin.y + top_off
		rows.append([i + 1, tip3.y - head_y, tip3.distance_to(prev3) * 60.0, p.state == Player.State.ATTACK, p.phase, p.anim_name()])
		prev3 = tip3
	var ci := -1
	for i in rows.size():
		# the fastest tip after the 0.06 s blend into the clip (frames 1-4 carry the blend from the idle pose)
		if i >= 4 and rows[i][5] == "Sword_Regular_C" and rows[i][3] and (ci < 0 or float(rows[i][2]) > float(rows[ci][2])):
			ci = i
	var run := 0
	var best_run := 0
	for i in maxi(ci, 0):
		run = run + 1 if float(rows[i][1]) > 0.0 else 0
		best_run = maxi(best_run, run)
	var trace := ""
	for i in rows.size():
		trace += "%d:%+.2f/%.1f/p%d " % [rows[i][0], rows[i][1], rows[i][2], rows[i][4]]
	print("RAISE head_top_off %.2f contact frame %d  %s" % [top_off, rows[ci][0] if ci >= 0 else -1, trace])
	var t_contact: float = float(rows[ci][0]) / 60.0 if ci >= 0 else -1.0
	check("light 3: blade tip above the top of the head for %d frames (%.2f s) before contact (>= 6)" % [best_run, best_run / 60.0], best_run >= 6)
	check("light 3: press -> contact %.3f s (0.24-0.27)" % t_contact, t_contact >= 0.24 - 0.001 and t_contact <= 0.27 + 0.001)
	check("light 3: contact inside the active phase (phase %d)" % (rows[ci][4] if ci >= 0 else -1), ci >= 0 and int(rows[ci][4]) == 1)
	check("light 3: the raise was applied on top of the clip (%d frames)" % p.blade_raise.applied_frames, p.blade_raise.applied_frames >= 6)
	await frames(40)
	p.sword_out_t = 0.05
	await frames(20)
	check("sheathed again after a quiet moment", not p.sword_in_hand() and p.anim_name() == "Idle")
	# a lone light attack: nothing buffered, so the arm settles while the recovery is still running
	p.press("light")
	var settled_early := false
	var recover_frames := 0
	for i in 90:
		await frames(1)
		if p.state != Player.State.ATTACK:
			break
		if p.phase == 2:
			recover_frames += 1
			if p.anim_name() == "Sword_Idle":
				settled_early = true
	check("a lone light attack settles to the sword idle inside its recovery (%d recovery frames)" % recover_frames, settled_early and recover_frames > 2)
	p.sword_out_t = 0.05
	await frames(20)
	# dodge
	p.press("dodge")
	await frames(3)
	check("roll clip when dodging", p.state == Player.State.DODGE and p.anim_name() == "Roll")
	await frames(6)
	# upside down in the roll, "below the head" means nothing: measure how far the tail end strays from the back
	var pelvis_at: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin
	var stray: float = Geometry3D.get_closest_point_to_segment(p.scarf.tail_end(), p.scarf._anchor.global_position, pelvis_at).distance_to(p.scarf.tail_end())
	check("scarf tail lies along the back during the roll (tuck %.2f, %.2f m off the spine)" % [p.scarf.tuck, stray], p.scarf.tuck > 0.5 and stray < 0.22)
	await frames(60)
	check("afterimages fade out", p.afterimages.visible_count() == 0)
	check("scarf hangs free again after the roll (tuck %.2f)" % p.scarf.tuck, p.scarf.tuck < 0.05)
	# ember cast gesture when standing
	p.press("magic")
	await frames(2)
	check("cast clip when standing", p.anim_name() == "Spell_Simple_Shoot")
	await frames(40)
	# hurt
	p.iframes = 0.0
	p.health.invulnerable = false
	p.hurtbox.take_hit(5.0, Vector3(2, 0, 0), self, 2)
	await frames(2)
	check("hit clip when hurt", p.state == Player.State.HURT and p.anim_name() == "Hit_Chest")
	await frames(60)
	p.iframes = 0.0
	p.health.invulnerable = false
	p.hurtbox.take_hit(5.0, Vector3(7, 0, 0), self, 2)
	await frames(2)
	check("a hard knock (7) uses the head-snap clip (|kb| >= 9 = Hit_Knockback since art18 P2a)", p.state == Player.State.HURT and p.anim_name() == "Hit_Head")
	await frames(60)
	# death
	p.iframes = 0.0
	p.health.invulnerable = false
	p.hurtbox.take_hit(9999.0, Vector3.ZERO, self, 2)
	await frames(3)
	check("death clip when dead", p.state == Player.State.DEAD and p.anim_name() == "Death01" and absf(p.body.rotation.x) < 0.01)
	var head_scale: float = sk.get_bone_pose_scale(sk.find_bone("Head")).x
	check("Teo's proportions survive every clip (head scale %.2f)" % head_scale, absf(head_scale - float(Player.PROPORTIONS["Head"])) < 0.001)
	print("PASS" if fails.is_empty() else "FAIL %s" % [fails])
	get_tree().quit(0 if fails.is_empty() else 1)

## How far the top of Teo's head sits above his Head bone (rest pose, his own head scale).
func _head_top_off(p: Player) -> float:
	var sk: Skeleton3D = p.model.skeleton
	var head_rest: Vector3 = sk.get_bone_global_rest(sk.find_bone("Head")).origin
	var top := -1e9
	for m in sk.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var ab := mi.mesh.get_aabb() if mi.mesh else AABB()
		top = maxf(top, (sk.global_transform.affine_inverse() * mi.global_transform * ab).end.y)
	var hs: float = sk.get_bone_pose_scale(sk.find_bone("Head")).x
	return maxf((top - head_rest.y) * hs, 0.05) * sk.global_transform.basis.get_scale().y

