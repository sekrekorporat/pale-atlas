## art18b B1 (QA17-02 MAJOR): a landed hit stops a small enemy. Normal chalk-hare AI against a stand-in Teo (group
## "player" + a Hurtbox named "Hurtbox"): a light hit in the wind-up drops it into RECOVER on the hit frame, its pink
## tell goes out, it flinches in a way both cameras read (squash y, XZ punch, lean away), and Teo loses no HP for
## 40 frames; a strong hit gives the longer recovery; a lunge cut before contact does not land; an unhit hare
## still lunges and hurts.
extends Node3D

var fails: Array[String] = []
var teo: Node3D
var teo_hp: Health

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _frame() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame

func _wait(frames: int) -> void:
	for i in frames:
		await _frame()

func _make_teo() -> void:
	teo = Node3D.new()
	teo.add_to_group("player")
	add_child(teo)
	teo_hp = Health.new()
	teo_hp.max_hp = 100.0
	teo.add_child(teo_hp)
	var hb := Hurtbox.new()
	hb.name = "Hurtbox"
	teo.add_child(hb)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	hb.setup(teo_hp, 1, cap, Vector3(0, 0.85, 0))

func _new_hare(pos: Vector3) -> ChalkHare:
	var h := ChalkHare.new()
	add_child(h)
	h.global_position = pos
	await _wait(3)
	return h

## Puts the hare into CHASE with Teo `dist` m away and waits for `want` state (or gives up after `limit` frames).
func _drive_to(h: ChalkHare, dist: float, want: int, limit := 90) -> bool:
	teo.global_position = h.global_position + Vector3(0, 0.8, dist)
	h.state = ChalkHare.CHASE
	for i in limit:
		await _frame()
		if h.state == want:
			return true
	return false

func _hit(h: Enemy, damage: float, kb_len: float) -> bool:
	var kb := h.global_position - teo.global_position
	kb.y = 0.0
	kb = kb.normalized() * kb_len
	return h.hurtbox.take_hit(damage, kb, teo, 1)

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	floor_body.collision_layer = Layers.bit(Layers.WORLD)
	add_child(floor_body)
	_make_teo()
	teo.global_position = Vector3(0, 0.9, 40)

	# ---- 1. light hit (LIGHT[0]: 10 dmg, kb 3) in the wind-up
	var hare := await _new_hare(Vector3(0, 0.1, 0))
	hare.max_hp = 200.0
	hare.health.max_hp = 200.0
	hare.health.reset()
	var in_windup := await _drive_to(hare, 2.0, ChalkHare.WINDUP)
	check("hare reaches its wind-up", in_windup)
	await _wait(6)
	var hm := hare.torso.material_override as ShaderMaterial
	check("tell glows in the wind-up", float(hm.get_shader_parameter("tell")) > 0.5)
	var hp0 := teo_hp.hp
	check("light hit lands", _hit(hare, 10.0, 3.0))
	check("tell off on the hit frame", float(hm.get_shader_parameter("tell")) == 0.0 and hare.tell_amount() == 0.0)
	check("lane off on the hit frame", not hare.lane.visible)
	await get_tree().physics_frame
	check("RECOVER within 1 frame (state %d)" % hare.state, hare.state == ChalkHare.RECOVER)
	check("light recovery 0.35 s (t %.2f)" % hare.t, absf(hare.t - ChalkHare.RECOVER_LIGHT) < 0.02)
	var min_y := 9.0
	var max_x := 0.0
	var max_lean := 0.0
	for i in 6:
		await get_tree().process_frame
		min_y = minf(min_y, hare.body_root.scale.y)
		max_x = maxf(max_x, hare.body_root.scale.x)
		max_lean = maxf(max_lean, Vector2(hare.body_root.rotation.x, hare.body_root.rotation.z).length())
		await get_tree().physics_frame
	check("squash in y within 6 frames (min %.3f <= 0.88)" % min_y, min_y <= 0.88)
	check("XZ punch within 6 frames (max %.3f >= 1.10)" % max_x, max_x >= 1.10)
	check("lean away from the hit (%.3f rad >= 0.15)" % max_lean, max_lean >= 0.15)
	var hurt_teo := false
	var rested := false
	# art27 M2 pick T4: the flinch lasts Enemy.flinch_time (0.30 s; round 26 0.12 s): at rest 0.08 s after it, still in RECOVER
	var rest_i := ceili((Enemy.flinch_time + 0.08) * 60.0) - 6
	for i in 40:
		await _frame()
		if teo_hp.hp < hp0:
			hurt_teo = true
		if i == rest_i:
			rested = hare.state == ChalkHare.RECOVER and hare.body_root.scale.is_equal_approx(Vector3.ONE) \
				and absf(hare.body_root.rotation.x) < 0.01 and absf(hare.body_root.rotation.z) < 0.01
	check("Teo loses no HP for 40 frames after the hit (%.0f -> %.0f)" % [hp0, teo_hp.hp], not hurt_teo)
	check("flinch back to rest by flinch_time + 0.08 s (%.2f s)" % (Enemy.flinch_time + 0.08), rested)

	# ---- 2. strong hit (finisher: kb 9) in the wind-up: the longer recovery
	in_windup = await _drive_to(hare, 2.0, ChalkHare.WINDUP)
	await _wait(4)
	check("strong hit lands", in_windup and _hit(hare, 20.0, 9.0))
	await get_tree().physics_frame
	check("strong hit: RECOVER 0.6 s (state %d, t %.2f)" % [hare.state, hare.t], hare.state == ChalkHare.RECOVER and absf(hare.t - ChalkHare.RECOVER_STRONG) < 0.02)
	await _wait(60)

	# ---- 3. a lunge cut before contact does not land
	teo_hp.reset()
	var in_lunge := await _drive_to(hare, 2.55, ChalkHare.LUNGE)
	check("hare lunges", in_lunge)
	hp0 = teo_hp.hp
	var cut := in_lunge and not hare._hit_done and _hit(hare, 10.0, 3.0)
	check("hit lands mid-lunge before contact", cut)
	await get_tree().physics_frame
	check("lunge cancelled -> RECOVER", hare.state == ChalkHare.RECOVER)
	hurt_teo = false
	for i in 40:
		await _frame()
		if teo_hp.hp < hp0:
			hurt_teo = true
	check("the cut lunge does not hurt Teo", not hurt_teo)
	await _wait(40)

	# ---- 4. an unhit hare still lunges and hurts
	teo_hp.reset()
	hp0 = teo_hp.hp
	teo.global_position = hare.global_position + Vector3(0, 0.8, 2.0)
	hare.state = ChalkHare.CHASE
	var landed := false
	for i in 120:
		await _frame()
		if teo_hp.hp < hp0:
			landed = true
			break
	check("an unhit hare still lunges and hurts Teo", landed)

	# ---- 5. a hit during RECOVER tops the recovery up (a combo keeps it down)
	await _wait(5)
	hare.state = ChalkHare.RECOVER
	hare.t = 0.05
	_hit(hare, 10.0, 3.0)
	check("hit in RECOVER tops it up (t %.2f)" % hare.t, hare.t >= ChalkHare.RECOVER_LIGHT - 0.02)

	# ---- 6. a killing hit: no flinch tween left running, dissolve starts
	hare.health.hp = 5.0
	_hit(hare, 10.0, 3.0)
	await _wait(3)
	check("killing hit: dissolve runs", is_instance_valid(hare) and hare.dissolve > 0.0)

	# ---- 7. Smudge: a hit inside its 0.45 s ring tell cancels the pattern (no volley), the tell restarts
	var sm := Smudge.new()
	add_child(sm)
	sm.global_position = Vector3(6, 0.1, 0)
	await _wait(3)
	teo.global_position = sm.global_position + Vector3(0, 0.8, 4.0)
	sm.cooldown = 0.3
	await _wait(2)
	check("smudge is telling", sm.tell_amount() > 0.0)
	var pat := sm.pattern
	check("hit on the telling smudge lands", _hit(sm, 10.0, 3.0))
	check("smudge: tell off, countdown restarted (cooldown %.2f)" % sm.cooldown, sm.tell_amount() == 0.0 and absf(sm.cooldown - Smudge.TELL_RESTART) < 0.02)
	await _wait(20)
	check("smudge: no volley fired by the cut tell (pattern %d -> %d)" % [pat, sm.pattern], sm.pattern == pat)
	# QA18-05 guard: one cancel per pattern, so a second blow in the restarted tell does not mute it again
	var w7 := 0
	while sm.cooldown >= 0.40 and w7 < 60:
		await _wait(1)
		w7 += 1
	check("smudge: telling again after the restart", sm.tell_amount() > 0.0)
	_hit(sm, 10.0, 3.0)
	check("smudge: second blow in the same pattern does not cancel (cooldown %.2f)" % sm.cooldown, sm.cooldown < 0.45)
	await _wait(40)
	check("smudge: the pattern fires after the second blow (pattern %d -> %d)" % [pat, sm.pattern], sm.pattern == pat + 1)
	sm.queue_free()

	# ---- 8. QA18-05: an ember every 0.55 s from 8 m never cancels the tell; the Smudge still fires within 2.5 s
	var sm2 := Smudge.new()
	add_child(sm2)
	sm2.global_position = Vector3(-6, 0.1, -6)
	await _wait(3)
	sm2.health.max_hp = 1000.0
	sm2.health.hp = 1000.0
	teo.global_position = sm2.global_position + Vector3(0, 0.0, 8.0)
	sm2.cooldown = 1.2
	var pat2 := sm2.pattern
	var fired_at := -1
	var tell_hits := 0
	var hits := 0
	var e_hp0 := sm2.health.hp
	for f in 150: # 2.5 s at 60 fps
		if f % 33 == 0: # an ember every 0.55 s
			EmberShot.spawn(self, teo.global_position + Vector3(0, 0.9, 0), sm2.global_position - teo.global_position, sm2)
		var telling := sm2.cooldown > 0.0 and sm2.cooldown < 0.45 and sm2.spiral_time <= 0.0
		await _wait(1)
		if not is_instance_valid(sm2):
			break
		if sm2.health.hp < e_hp0:
			hits += 1
			if telling:
				tell_hits += 1
			e_hp0 = sm2.health.hp
		if fired_at < 0 and sm2.pattern != pat2:
			fired_at = f + 1
	print("SMUDGE EMBERS hits %d (in the tell %d), fired at %.2f s" % [hits, tell_hits, fired_at / 60.0])
	check("embers land on the smudge (%d hits, %d inside the tell)" % [hits, tell_hits], hits >= 3 and tell_hits >= 1)
	check("an ember every 0.55 s from 8 m: the Smudge still fires within 2.5 s (%.2f s)" % (fired_at / 60.0), fired_at > 0 and fired_at <= 150)
	if is_instance_valid(sm2):
		sm2.queue_free()

	if fails.is_empty():
		print("PASS hare_hit_test")
	else:
		print("FAIL hare_hit_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
