## Art pass iteration 4: the Pale-born are real models (PaleMesh + pale_* shaders), not primitives. Checks the parts,
## triangle budgets, that hitboxes kept their size, the telegraph glow, the death dissolve and the moth's eyes.
extends Node3D

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _shape_of(e: Enemy) -> Shape3D:
	for c in e.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).shape
	return null

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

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
	dummy.global_position = Vector3(0, 0.9, 40)

	# ---- chalk hare
	var hare := ChalkHare.new()
	add_child(hare)
	hare.global_position = Vector3(0, 0.1, 0)
	await _wait(3)
	var tris := hare.triangle_count()
	check("hare is a model (%d tris, 1.5k..15k)" % tris, tris > 1500 and tris <= 15000)
	check("hare parts on joints", hare.torso != null and hare.head != null and hare.ears.size() == 2 and hare.head.get_parent() == hare.torso)
	check("hare has exactly three legs + the unfinished one", hare.forelegs.size() + 1 == 3 and hare.hindleg != null and hare.scribble != null)
	var hm := hare.torso.material_override as ShaderMaterial
	check("hare chalk shader + ink outline pass", hm != null and hm.shader == Enemy.CHALK_SHADER and hm.next_pass is ShaderMaterial)
	var hs := _shape_of(hare) as CapsuleShape3D
	check("hare hitbox unchanged", hs != null and is_equal_approx(hs.radius, 0.35) and is_equal_approx(hs.height, 0.9))
	check("no telegraph at rest", float(hm.get_shader_parameter("tell")) == 0.0)
	# wind-up: pink tell on every material, ears laid back, body crouched
	dummy.global_position = hare.global_position + Vector3(0, 0.8, 2.0)
	hare.state = ChalkHare.CHASE
	var saw_tell := false
	var ears_back := false
	var crouched := false
	for i in 40:
		await get_tree().physics_frame
		await get_tree().process_frame
		if hare.state == ChalkHare.WINDUP:
			if float(hm.get_shader_parameter("tell")) > 0.5 and float((hm.next_pass as ShaderMaterial).get_shader_parameter("tell")) > 0.5:
				saw_tell = true
			if hare.ears[0].rotation.x < -0.7:
				ears_back = true
			if hare.torso.position.y < ChalkHare.TORSO_Y - 0.05:
				crouched = true
	check("wind-up glows (tell uniform)", saw_tell)
	check("wind-up pose: ears back", ears_back)
	check("wind-up pose: crouch", crouched)
	dummy.global_position = Vector3(0, 0.9, 40)
	await _wait(80)
	check("tell off after the lunge", float(hm.get_shader_parameter("tell")) == 0.0)
	# death: dissolve runs 0 -> 1 on the shader, then the node goes
	hare.health.hurt(999.0, null)
	await _wait(int(Enemy.DISSOLVE_TIME * 60.0 * 0.5))
	check("death dissolve running (%.2f)" % hare.dissolve, is_instance_valid(hare) and hare.dissolve > 0.15 and hare.dissolve < 0.95
		and is_equal_approx(float(hm.get_shader_parameter("dissolve")), hare.dissolve))
	await _wait(int(Enemy.DISSOLVE_TIME * 60.0 * 0.5) + 12)
	check("gone after the dissolve", not is_instance_valid(hare))

	# ---- smudge
	var sm := Smudge.new()
	add_child(sm)
	sm.global_position = Vector3(8, 0.1, 0)
	await _wait(3)
	tris = sm.triangle_count()
	check("smudge is a model (%d tris)" % tris, tris > 1500 and tris <= 15000)
	check("smudge core + 9 strokes + drips", sm.core != null and sm.strokes.size() == 9 and sm.drips.size() == 3)
	var ss := _shape_of(sm) as SphereShape3D
	check("smudge hitbox unchanged", ss != null and is_equal_approx(ss.radius, 0.7))
	var y0 := sm.drips[0].position.y
	await _wait(10)
	await get_tree().process_frame
	check("ink drips fall", not is_equal_approx(sm.drips[0].position.y, y0))
	sm.queue_free()

	# ---- choir moth
	var moth := ChoirMoth.new()
	add_child(moth)
	moth.global_position = Vector3(-12, 3, 0)
	moth.hold = true
	await _wait(3)
	tris = moth.triangle_count()
	check("moth is a model (%d tris)" % tris, tris > 2500 and tris <= 15000)
	check("moth: 2 wing joints, 4 wings, 8 eyes", moth.wings.size() == 2 and moth.wing_mats.size() == 4 and moth.eye_open.size() == ChoirMoth.EYES)
	check("moth wing shader", moth.wing_mats[0].shader == ChoirMoth.WING_SHADER)
	# art09: the boss is the Cantor, a hooded figure on ropes: taller than wide at rest, nothing wing-shaped
	var box := AABB()
	var first := true
	for mi in moth.body_root.find_children("*", "MeshInstance3D", true, false):
		var gb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = gb if first else box.merge(gb)
		first = false
	var wide := maxf(box.size.x, box.size.z)
	check("Cantor stands tall, not wing-shaped (h %.2f vs w %.2f)" % [box.size.y, wide], box.size.y >= 1.6 * wide)
	check("Cantor name", moth.display_name == "Cantor")
	var msh := _shape_of(moth) as SphereShape3D
	check("moth hitbox unchanged", msh != null and is_equal_approx(msh.radius, 1.2) and moth.is_in_group("boss"))
	var blinked := false
	for i in 150:
		await get_tree().process_frame
		for v in moth.eye_open:
			if v < 0.5:
				blinked = true
	check("eyes blink", blinked)
	moth.telegraph(0.5)
	await _wait(3)
	check("moth tell reaches the wings", float(moth.wing_mats[0].get_shader_parameter("tell")) > 0.5)
	moth.pacing = false # art13: the per-window caps would refuse this direct push (boss_pace_test covers pacing)
	moth.health.invulnerable = false
	moth.health.hurt(moth.health.max_hp * 0.6, null)
	check("eyes shut with damage (%d open)" % moth.open_eye_count(), moth.eyes_shut == 4 and moth.open_eye_count() == 4)
	for i in 90:
		await get_tree().process_frame
	var still_shut := true
	for k in moth.eyes_shut:
		if moth.eye_open[moth.eye_order[k]] > 0.0:
			still_shut = false
	check("shut eyes stay shut", still_shut)
	var wm_open: Vector3 = moth.wing_mats[0].get_shader_parameter("eye_open")
	check("wing shader gets the eye state", is_equal_approx(wm_open.z, moth.eye_open[2]))
	print("PASS" if fails.is_empty() else "FAIL " + str(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
