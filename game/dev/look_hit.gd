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
	# physics still ticks at time_scale 0 (delta 0) and the scarf's verlet keeps its momentum: hold it too
	if is_instance_valid(player.scarf):
		player.scarf.set_physics_process(not on)
	else:
		Engine.time_scale = 1.0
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
