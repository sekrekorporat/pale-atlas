## P2 camera checks (SPEC K1–K4): main.tscn has three zones in a row (open orbit field → SideLane → TopRoom).
## Walks Teo across the zone edges and checks camera mode, blend time and smoothness, input remap per mode,
## the side-scroll lane lock and that lock-on is off in fixed modes and back in orbit.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	var player := main.get_node("Player") as Player
	var lane := main.get_node("CameraZones/SideLane") as CameraZone
	var room := main.get_node("CameraZones/TopRoom") as CameraZone
	await get_tree().physics_frame
	check("starts in orbit", player.cam_mode == CameraZone.Mode.ORBIT)
	check("view cam is current", get_viewport().get_camera_3d() == player.view_cam)

	# Orbit: lock-on works.
	var hare := ChalkHare.new()
	main.add_child(hare)
	hare.process_mode = Node.PROCESS_MODE_DISABLED
	hare.global_position = Vector3(14, 0.5, 8)
	player.global_position = Vector3(15.5, 1, 8)
	player.cam_yaw.rotation.y = 0.0
	for i in 20:
		await get_tree().physics_frame
	player.toggle_lock()
	check("orbit: lock-on works", is_instance_valid(player.lock_target))

	player.toggle_lock() # off again so "right" stays +X for the walk
	# Walk right (+X) into the side lane: mode switches, blend is smooth and ~0.6 s.
	player.global_position = Vector3(18.8, 1, 8)
	player.cam_yaw.rotation.y = 0.0
	for i in 10:
		await get_tree().physics_frame
	Input.action_press("move_right")
	var switched_at := -1
	var done_at := -1
	var max_step := 0.0
	var last := player.view_cam.global_position
	for i in 90:
		await get_tree().physics_frame
		var step := player.view_cam.global_position.distance_to(last)
		last = player.view_cam.global_position
		if switched_at >= 0 and done_at < 0:
			max_step = maxf(max_step, step)
		if switched_at < 0 and player.cam_mode == CameraZone.Mode.SIDE:
			switched_at = i
		if switched_at >= 0 and done_at < 0 and player.cam_blend >= 1.0:
			done_at = i
	Input.action_release("move_right")
	check("side: mode switches on entry", player.cam_mode == CameraZone.Mode.SIDE and player.camera_mode_name() == "side")
	var frames := done_at - switched_at
	check("side: blend takes ~0.6 s (%d frames)" % frames, frames >= 30 and frames <= 42)
	check("side: no pop during blend (max %.2f m/frame)" % max_step, max_step < 0.6)
	player.toggle_lock()
	check("side: lock-on disabled", not is_instance_valid(player.lock_target))
	# Camera sits on the lane normal side, level-ish with the player, looking at them.
	var to_cam := player.view_cam.global_position - player.global_position
	check("side: camera beside the lane", to_cam.dot(lane.lane_normal()) > 7.0 and absf(to_cam.dot(lane.lane_axis())) < 0.5)
	# K2: forward/back do nothing, left/right go along the lane.
	Input.action_press("move_forward")
	check("side: forward ignored", player._input_dir().length() < 0.01)
	Input.action_release("move_forward")
	Input.action_press("move_left")
	var d := player._input_dir()
	Input.action_release("move_left")
	check("side: left = -lane axis", d.dot(-lane.lane_axis()) > 0.99)
	# Lane lock: pushed off the lane, Teo is pulled back onto it.
	player.global_position = Vector3(28, 1, 9.2)
	player.velocity = Vector3(0, 0, 6)
	for i in 40:
		await get_tree().physics_frame
	var off := absf((player.global_position - lane.global_position).dot(lane.lane_normal()))
	check("side: lane lock (%.2f m off)" % off, off < 0.15)
	# Jump still works.
	player.press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("side: jump", player.velocity.y > 1.0)
	for i in 80:
		await get_tree().physics_frame

	# Entering a fixed zone while locked drops the lock.
	player.global_position = Vector3(15.5, 1, 8)
	for i in 50:
		await get_tree().physics_frame
	player.toggle_lock()
	var had := is_instance_valid(player.lock_target)
	player.global_position = Vector3(25, 1, 8)
	for i in 10:
		await get_tree().physics_frame
	check("side: lock dropped on entry", had and player.cam_mode == CameraZone.Mode.SIDE and not is_instance_valid(player.lock_target))

	# Walk out of the lane end (+X) back into orbit, then into the top room.
	player.global_position = Vector3(39.2, 1, 8)
	Input.action_press("move_right")
	var saw_orbit := false
	for i in 50:
		await get_tree().physics_frame
		if player.cam_mode == CameraZone.Mode.ORBIT:
			saw_orbit = true
			break
	Input.action_release("move_right")
	check("lane exit -> orbit", saw_orbit)
	for i in 40:
		await get_tree().physics_frame
	player.global_position = Vector3(42.0, 1, 8)
	player.cam_yaw.rotation.y = 0.0
	Input.action_press("move_right")
	for i in 40:
		await get_tree().physics_frame
		if player.cam_mode == CameraZone.Mode.TOP:
			break
	Input.action_release("move_right")
	check("top: mode switches on entry", player.cam_mode == CameraZone.Mode.TOP and player.camera_mode_name() == "top")
	for i in 45:
		await get_tree().physics_frame
	check("top: blend finished", player.cam_blend >= 1.0)
	var up := player.view_cam.global_position.y - player.global_position.y
	check("top: camera high above (%.1f m)" % up, up > 10.0)
	Input.action_press("move_forward")
	var df := player._input_dir()
	Input.action_release("move_forward")
	check("top: forward = screen up (-Z)", df.dot(room.top_basis() * Vector3(0, 0, -1)) > 0.99)
	Input.action_press("move_forward")
	Input.action_press("move_right")
	var dd := player._input_dir()
	Input.action_release("move_forward")
	Input.action_release("move_right")
	check("top: 8-way diagonal", absf(dd.length() - 1.0) < 0.05 and dd.x > 0.6 and dd.z < -0.6)
	player.toggle_lock()
	check("top: lock-on disabled", not is_instance_valid(player.lock_target))

	# Teleporting out (respawn) leaves the zone and returns to orbit; lock works again.
	player.global_position = Vector3(15.5, 1, 8)
	for i in 50:
		await get_tree().physics_frame
	check("back to orbit", player.cam_mode == CameraZone.Mode.ORBIT)
	player.toggle_lock()
	check("orbit again: lock-on works", is_instance_valid(player.lock_target))

	# art09 (eval 08 SHOULD 5b): a camera inside Teo's head fades him out instead of filling the frame with hair.
	player.set_physics_process(false)
	await get_tree().physics_frame
	player.view_cam.global_position = player.head_point() + Vector3(0.4, 0, 0)
	for i in 18: # 0.3 s
		player._update_near_fade(1.0 / 60.0)
	# art14 P4 (QA12-12): every mesh the Player owns (scarf strip, afterimages, carried things), not only the model
	var gis := player.find_children("*", "GeometryInstance3D", true, false)
	var on_layer := gis.size() > 0
	for g in gis:
		on_layer = on_layer and (g as GeometryInstance3D).layers == Player.TEO_VIS_LAYER
	# art12 (QA11-10): transparency is not drawn by the Compatibility renderer; the view camera drops Teo's layer instead.
	check("near fade: camera 0.4 m from the head -> Teo out of the view camera (layer 20 off its cull mask)", on_layer and player.near_hidden and player.view_cam.cull_mask & Player.TEO_VIS_LAYER == 0 and player.near_fade >= 0.7)
	player.view_cam.global_position = player.head_point() + Vector3(1.5, 0, 0)
	for i in 18:
		player._update_near_fade(1.0 / 60.0)
	check("near fade: at 1.5 m Teo is in view again", not player.near_hidden and player.view_cam.cull_mask & Player.TEO_VIS_LAYER != 0 and player.near_fade == 0.0)
	var psrc := (load("res://scripts/player.gd") as GDScript).source_code
	check("no near fade through GeometryInstance3D.transparency left in player.gd", not psrc.contains("gi.transparency"))
	player.set_physics_process(true)

	print("PASS" if fails.is_empty() else "FAILED: " + ", ".join(fails))
	get_tree().quit()
