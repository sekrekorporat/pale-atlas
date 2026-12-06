extends Node3D
# art18 P1g look check (spec 18 MAIN): one frozen moment per view, taken with and without each feedback part, for
# loop/iter_18/visual/hit_measure.py. Frames (1280x720) -> <out_dir>:
#   lh_chase_base / lh_chase_lock      locked on the hare (camera settled), no hit, marks hidden / shown
#   lh_chase_hit2 (+ _nospark, _nonumber)   2 rendered frames after a light hit's contact, frozen
#   lh_chase_heavy2                    the same 2 frames after a heavy hit (no pair: for the eye)
#   lh_top_hit2 (+ _nospark, _nonumber)     the belfry's TOP camera (8.5 m up, 1.5 m back), unlocked, light hit
#   lh_boxes.json                      {"top": {"target", "contact"}, "chase": {"target", "contact", "teo"}}
# The freeze: Engine.time_scale 0 (+ the pending hit-stop's reset cancelled), Fx.freeze (spark tweens pause,
# CombatMarks stops ageing). Run (llvmpipe, through heavyq):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#     --resolution 1280x720 --fixed-fps 60 res://dev/look_hit.tscn -- <out_dir>
var out_dir := "/tmp"
var main: Node
var player: Player
var hare: Enemy
var marks: CombatMarks
var contact_frame := -1
var spark_pos := Vector3.ZERO
var boxes := {}
var top_cam: Camera3D

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(nm: String, hide: Array) -> void:
	Fx.debug_hide = hide.duplicate()
	for part in ["spark", "number", "marks"]:
		Fx.show_part(get_tree(), part, not hide.has(part))
	if is_instance_valid(top_cam) and top_cam.current == false and nm.begins_with("lh_top"):
		top_cam.make_current()
	await _wait(2)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im:
		im.save_png("%s/%s.png" % [out_dir, nm])
	print("LOOKHIT frame %s hide=%s" % [nm, str(hide)])

func _freeze(on: bool) -> void:
	if on:
		Fx._stop_token += 1 # the pending hit-stop must not put time back to 1.0
		Engine.time_scale = 0.0
		player.shake = 0.0 # the shake re-rolls the camera offset every frame: a pair must share one camera
	else:
		Engine.time_scale = 1.0
	# physics still ticks at time_scale 0 (delta 0) and the scarf's verlet keeps its momentum: hold it too
	if is_instance_valid(player.scarf):
		player.scarf.set_physics_process(not on)
	Fx.freeze(get_tree(), on)

func _on_damaged(_amount: float, _source: Node) -> void:
	if contact_frame < 0:
		contact_frame = Engine.get_process_frames()

func _box(r: Rect2) -> Array:
	return [int(round(r.position.x)), int(round(r.position.y)), int(round(r.end.x)), int(round(r.end.y))]

func _teo_box() -> Array:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var p := player.global_position
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sx in [-0.25, 0.25]:
		for y in [0.0, 1.75]:
			var s := cam.unproject_position(p + right * sx + Vector3(0, y, 0))
			lo = lo.min(s)
			hi = hi.max(s)
	return _box(Rect2(lo, hi - lo))

func _hit(kind: String) -> void:
	contact_frame = -1
	player.press(kind)
	var n := 0
	while contact_frame < 0 and n < 120:
		await get_tree().process_frame
		n += 1
	await _wait(2)
	_freeze(true)
	var sp := get_tree().get_nodes_in_group(Fx.SPARK_GROUP)
	if sp.size() > 0:
		spark_pos = (sp[sp.size() - 1] as Node3D).global_position
	print("LOOKHIT %s contact after %d frames, sparks %d, hp %.0f" % [kind, n, sp.size(), hare.health.hp])

func _place_hare(dist: float) -> void:
	var p := player.global_position
	hare.global_position = Vector3(p.x, 0.2, p.z) + player._facing() * dist
	hare.velocity = Vector3.ZERO

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	DirAccess.make_dir_recursive_absolute(out_dir)
	var motion := OS.get_environment("LOOK_HIT")
	if motion == "takes":
		await _takes()
		return
	if motion != "":
		await _motion(motion)
		return
	seed(18)
	Save.path = "user://look_hit_save.json"
	Save.delete()
	Save.data = Save._fresh()
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	add_child(main)
	player = main.get_node("Player") as Player
	await _wait(15)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	if not _spot_ok():
		return
	hare = ChalkHare.new()
	hare.max_hp = 200.0
	main.add_child(hare)
	_place_hare(2.0)
	hare.set_physics_process(false)
	hare.set_process(false)
	hare.health.damaged.connect(_on_damaged)
	marks = get_tree().get_first_node_in_group("combat_marks") as CombatMarks
	await _wait(3)
	# ---- chase: lock, settle 60 frames (ADDENDUM 2), base/lock pair
	player.toggle_lock()
	await _wait(60)
	_freeze(true)
	await _snap("lh_chase_base", ["marks"])
	await _snap("lh_chase_lock", [])
	_freeze(false)
	await _wait(1)
	# ---- chase: light hit
	await _hit("light")
	var cam := get_viewport().get_camera_3d()
	boxes["chase"] = {"target": _box(marks.screen_box(hare)), "contact": _box(Rect2(cam.unproject_position(spark_pos), Vector2.ZERO)).slice(0, 2), "teo": _teo_box()}
	await _snap("lh_chase_hit2", [])
	await _snap("lh_chase_hit2_nospark", ["spark"])
	await _snap("lh_chase_hit2_nonumber", ["number"])
	print("LOOKHIT chase numbers %s" % str(marks.number_rects()))
	_freeze(false)
	# ---- top: the belfry's top camera, unlocked (the chase number has faded before this hit: 0.9 s)
	player.toggle_lock()
	await _wait(5)
	_place_hare(2.0)
	top_cam = Camera3D.new()
	top_cam.fov = cam.fov
	add_child(top_cam)
	var focus := player.global_position
	top_cam.global_position = focus + Vector3(0, 8.5, 1.5)
	top_cam.look_at(focus, Vector3.UP)
	top_cam.make_current()
	await _wait(52)
	top_cam.make_current()
	await _hit("light")
	top_cam.make_current()
	boxes["top"] = {"target": _box(marks.screen_box(hare)), "contact": _box(Rect2(top_cam.unproject_position(spark_pos), Vector2.ZERO)).slice(0, 2)}
	await _snap("lh_top_hit2", [])
	await _snap("lh_top_hit2_nospark", ["spark"])
	await _snap("lh_top_hit2_nonumber", ["number"])
	print("LOOKHIT top numbers %s" % str(marks.number_rects()))
	var f := FileAccess.open(out_dir + "/lh_boxes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(boxes))
	f.close()
	print("LOOKHIT boxes %s" % JSON.stringify(boxes))
	_freeze(false)
	# ---- chase: heavy hit (for the eye, no pair; last so the ruler frames come first)
	cam.make_current()
	player.toggle_lock()
	await _wait(25)
	_place_hare(2.0)
	await _wait(5)
	await _hit("heavy")
	await _snap("lh_chase_heavy2", [])
	_freeze(false)
	Fx.debug_hide = []
	get_tree().quit()


# ---------------------------------------------------------------- art25 P1 (spec 25 MAIN): the raise and the turn SEEN
# LOOK_HIT=raise,turn  -> rs_00..rs_09.png (light 1, 2, then 10 frames at 30 fps from the third press) and
#                         tp_00..tp_09.png (run +x for 1 s, flip to -x, 10 frames at 30 fps from the flip);
#                         side-on camera 4.5 m from Teo, HUD off. Prints LOOKRAISE / LOOKTURN per frame.
# LOOK_HIT=clip        -> the same moves for a movie take (run with --write-movie, 640x360): three light cuts with the
#                         raise, then one run-and-turn; no PNGs. Physics 60 Hz, a frame = 2 physics steps at 30 fps.
var side_cam: Camera3D
var _top_off := 0.0
var _side_mode := "raise"

func _release_all() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _hide_hud() -> void:
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false

## The camera stands 4.5 m off Teo's side, perpendicular to `along` (his facing for the raise, the run line for the turn).
func _place_side(along: Vector3) -> void:
	var p := player.global_position
	var side := along.cross(Vector3.UP).normalized()
	side_cam.global_position = p + side * 4.5 + Vector3(0, 1.15, 0)
	side_cam.look_at(p + Vector3(0, 1.0, 0), Vector3.UP)
	side_cam.make_current()

func _head_top_off() -> float:
	var sk: Skeleton3D = player.model.skeleton
	var head_rest: Vector3 = sk.get_bone_global_rest(sk.find_bone("Head")).origin
	var top := -1e9
	for m in sk.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var ab := mi.mesh.get_aabb() if mi.mesh else AABB()
		top = maxf(top, (sk.global_transform.affine_inverse() * mi.global_transform * ab).end.y)
	var hs: float = sk.get_bone_pose_scale(sk.find_bone("Head")).x
	return maxf((top - head_rest.y) * hs, 0.05) * sk.global_transform.basis.get_scale().y

func _grab(nm: String, write: bool) -> void:
	if not write or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im:
		im.save_png("%s/%s.png" % [out_dir, nm])

func _raise_row(f: int, write: bool, pf: int) -> void:
	var sk: Skeleton3D = player.model.skeleton
	var tip: Vector3 = player.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
	var head: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin + Vector3(0, _top_off, 0)
	var ts := side_cam.unproject_position(tip)
	var hs := side_cam.unproject_position(head)
	var st := "%s/p%d/w%.2f" % [Player.State.keys()[player.state], player.phase, player.raise_weight()]
	print("LOOKRAISE %d tip_y %.0f head_y %.0f state %s clip %s pf %d tip_m %+.3f" % [f, ts.y, hs.y, st, player.anim_name(), pf, tip.y - head.y])
	await _grab("rs_%02d" % f, write)

func _turn_row(f: int, write: bool, pf: int) -> void:
	var yaw := rad_to_deg(player.body.rotation.y)
	var off := rad_to_deg(absf(angle_difference(player.body.rotation.y, atan2(-1.0, 0.0))))
	var sp := Vector2(player.velocity.x, player.velocity.z).length()
	print("LOOKTURN %d yaw %.1f off_negx %.1f speed %.2f clip %s plant %.3f pf %d" % [f, yaw, off, sp, player.anim_name(), player.plant_t, pf])
	await _grab("tp_%02d" % f, write)

func _light_until_idle() -> void:
	player.press("light")
	var n := 0
	await _phys(2)
	while player.state == Player.State.ATTACK and n < 90:
		await _phys(1)
		n += 1

## The three light cuts; with `strip` the 10 frames from the third press are logged (and saved when `write`).
func _raise_take(write: bool) -> void:
	_place_side(player._facing())
	await _light_until_idle()
	await _light_until_idle()
	if player.combo_step != 2:
		print("LOOKRAISE note combo_step %d before the third press: forced to 2" % player.combo_step)
		player.combo_step = 2
	player.combo_timer = 1.0
	player.press("light")
	# frame k (30 fps) = physics frame 1 + 2k after the press (the press is consumed on the next physics frame)
	var pf := 0
	for k in 10:
		var need := 1 + 2 * k
		while pf < need:
			await get_tree().process_frame
			pf += 1
		await _raise_row(k, write, pf)
	while player.state == Player.State.ATTACK and pf < 60:
		await get_tree().process_frame
		pf += 1

func _turn_take(write: bool) -> void:
	_release_all()
	player.global_position = Vector3(-7, 1, -26) # LEAD 25: (30, 1, 30) lies outside SaltgrassSet.FIELD (z > 22): the collider is flat at y 0 there but the drawn bank is 1.7 m+ higher, so Teo was buried to the neck in rs_* and out of sight in tp_*
	player.velocity = Vector3.ZERO
	await _phys(3)
	if not _spot_ok():
		return
	Input.action_press("move_right")
	for i in 60:
		await get_tree().process_frame
		var p := player.global_position
		side_cam.global_position = Vector3(p.x, p.y + 1.15, p.z + 4.5)
		side_cam.look_at(p + Vector3(0, 1.0, 0), Vector3.UP)
	var run := Vector3(player.velocity.x, 0, player.velocity.z)
	print("LOOKTURN run dir %s speed %.2f" % [str(run.normalized()), run.length()])
	_place_side(run.normalized() if run.length() > 0.1 else Vector3.RIGHT)
	Input.action_release("move_right")
	Input.action_press("move_left")
	var pf := 0
	for k in 10:
		var need := 1 + 2 * k
		while pf < need:
			await get_tree().process_frame
			pf += 1
		await _turn_row(k, write, pf)
	for i in 24:
		await get_tree().process_frame
	_release_all()

## art26 P1 (QA25-01): refuse a spot outside the fighting ground. Teo must stand inside SaltgrassSet.FIELD shrunk by
## 2 m (round 25 stood him at (30, 1, 30), in the drawn bank: buried to the neck on the strips). Prints
## "LOOKHIT spot ok <x> <z>", else "LOOKHIT spot BAD <x> <z>" and quits with code 3 before any frame is written.
func _spot_ok() -> bool:
	var p := player.global_position
	var f: Rect2 = SaltgrassSet.FIELD.grow(-2.0)
	if f.has_point(Vector2(p.x, p.z)):
		print("LOOKHIT spot ok %.2f %.2f" % [p.x, p.z])
		return true
	print("LOOKHIT spot BAD %.2f %.2f" % [p.x, p.z])
	get_tree().quit(3)
	return false

func _motion(mode: String) -> void:
	seed(25)
	Save.path = "user://look_hit_save.json"
	Save.delete()
	Save.data = Save._fresh()
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	player = main.get_node("Player") as Player
	await _wait(15)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	player.global_position = Vector3(0, 1, -26) # LEAD 25: the fighting ground's centre (flat, inside FIELD; the Arena node is disabled in this mode)
	await _wait(30)
	if not _spot_ok():
		return
	_hide_hud()
	side_cam = Camera3D.new()
	side_cam.fov = 50.0
	add_child(side_cam)
	_top_off = _head_top_off()
	print("LOOKRAISE head_top_off %.3f" % _top_off)
	_place_side(player._facing())
	await _wait(10)
	if mode.contains("clip"):
		await _raise_take(false)
		await _wait(20)
		await _turn_take(false)
		await _wait(15)
		get_tree().quit()
		return
	if mode.contains("raise"):
		await _raise_take(true)
	if mode.contains("turn"):
		await _wait(20)
		_hide_hud()
		await _turn_take(true)
	print("LOOKHIT motion done")
	get_tree().quit()


# ---------------------------------------------------------------- art27 M2.3 (spec 27 MAIN): five takes of ONE combo
# LOOK_HIT=takes LOOK_TAKES=T0,T1,T2  -> <out>/<take>_<nnn>.png every rendered frame (640x360, --fixed-fps 30) from
# 5 frames before the first press to 20 frames after the heavy's contact, and one line per frame:
#   LOOKTAKE <take> f <n> ms <ms since the last event> ts <time_scale> ev <light1|light2|finisher|heavy|kill|-> hare_m <m> lean <deg> sparks <n>
# Per take: Fx.apply_feel(take), Teo on (0, 1, -26), one fresh hare 2.0 m ahead, hp 74 (10+12+20+32: the heavy kills it),
# AI held in WANDER (Enemy.ai_hold), hit reaction live; lock on, settle 20 frames; light x3, each 0.15 s (wall) after
# the contact before it (a player mashing), the heavy 0.6 s after the finisher's contact. The game's own play camera.
#   LIBGL_ALWAYS_SOFTWARE=1 LOOK_HIT=takes LOOK_TAKES=T0,T1,T2 xvfb-run -a -s "-screen 0 640x360x24" godot --path game \
#     --rendering-driver opengl3 --resolution 640x360 --fixed-fps 30 res://dev/look_hit.tscn -- <out>
var _tk_ev := "-"
var _tk_ev_frame := -1
var _tk_contacts := 0

func _tk_on_damaged(_amount: float, _source: Node) -> void:
	var nm := "heavy"
	if player.attack_kind == "light":
		nm = "light%d" % player.combo_step if player.combo_step < Player.LIGHT.size() else "finisher"
	if hare.health.is_dead():
		nm = "kill"
	_tk_ev = nm
	_tk_ev_frame = Engine.get_process_frames()
	_tk_contacts += 1

func _tk_lean() -> float:
	if not is_instance_valid(hare) or hare.body_root == null:
		return 0.0
	return rad_to_deg(hare.body_root.transform.basis.y.normalized().angle_to(Vector3.UP))

func _takes() -> void:
	Save.path = "user://look_hit_save.json"
	Save.delete()
	Save.data = Save._fresh()
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	player = main.get_node("Player") as Player
	await _wait(15)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	var list := OS.get_environment("LOOK_TAKES")
	if list == "":
		list = "T0,T1,T2,T3,T4"
	for take in list.split(","):
		await _one_take(take.strip_edges())
	Fx.apply_feel("T0")
	print("LOOKHIT takes done")
	get_tree().quit()

func _one_take(take: String) -> void:
	seed(27)
	Fx.apply_feel(take)
	if is_instance_valid(player.lock_target):
		player.toggle_lock()
	player.global_position = Vector3(0, 1, -26)
	player.velocity = Vector3.ZERO
	player.body.rotation.y = PI # face -z
	player.health.hp = player.health.max_hp
	await _wait(20)
	if not _spot_ok():
		return
	hare = ChalkHare.new()
	hare.max_hp = 74.0
	hare.ai_hold = true
	main.add_child(hare)
	var hp := player.global_position + player._facing() * 2.0
	hare.global_position = Vector3(hp.x, SaltgrassSet.height(hp.x, hp.z) + 0.3, hp.z)
	hare.velocity = Vector3.ZERO
	hare.health.damaged.connect(_tk_on_damaged)
	await _wait(10)
	player.toggle_lock()
	await _wait(20)
	var start := Vector3(hare.global_position.x, 0, hare.global_position.z)
	_tk_ev = "-"
	_tk_ev_frame = -1
	_tk_contacts = 0
	var plan := ["light", "light", "light", "heavy"]
	var next_press := 5 # frame index of the first press
	var pressed := 0
	var last_contact_f := -1
	var heavy_contact_f := -1
	var f := 0
	var last_ev_ms := 0.0
	var seen := 0
	while f < 400:
		await get_tree().process_frame
		# a press on this frame (the scheduled frame index)
		if pressed < plan.size() and f == next_press:
			player.press(plan[pressed])
			pressed += 1
			next_press = -1
		var ev := "-"
		if _tk_contacts > seen:
			seen = _tk_contacts
			ev = _tk_ev
			last_ev_ms = 0.0
			last_contact_f = f
			if pressed < plan.size():
				# 0.15 s after a light contact (5 frames at 30 fps); 0.6 s after the finisher's (18 frames) for the heavy
				next_press = f + (18 if pressed == 3 else 5)
			else:
				heavy_contact_f = f
		var cur := Vector3(hare.global_position.x, 0, hare.global_position.z) if is_instance_valid(hare) else start
		var moved := cur.distance_to(start)
		print("LOOKTAKE %s f %d ms %.0f ts %.2f ev %s hare_m %.3f lean %.1f sparks %d" % [take, f, last_ev_ms, Engine.time_scale, ev, moved, _tk_lean(), Fx.live_sparks(get_tree())])
		await _grab("%s_%03d" % [take, f], true)
		last_ev_ms += 1000.0 / 30.0
		f += 1
		if heavy_contact_f >= 0 and f > heavy_contact_f + 20:
			break
		# a press scheduled after a contact that never came: give up after 2 s
		if last_contact_f >= 0 and f - last_contact_f > 60 and heavy_contact_f < 0:
			print("LOOKTAKE %s note no contact for 2 s after press %d: take ends" % [take, pressed])
			break
		if last_contact_f < 0 and f > 60:
			print("LOOKTAKE %s note light 1 never landed: take ends" % take)
			break
	print("LOOKTAKE %s end frames %d contacts %d" % [take, f, _tk_contacts])
	if is_instance_valid(player.lock_target):
		player.toggle_lock()
	if is_instance_valid(hare):
		hare.queue_free()
	await _wait(10)
