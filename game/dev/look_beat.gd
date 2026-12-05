extends Node3D
# art17 P2b look check (spec 17 ADDENDUM 2): the Cantor's death beat where the game plays it (phase 3, the side-view
# shaft). Frames at beat + 1.0 / 2.0 / 2.8 / 3.0 / 4.0 / 7.0 s REAL time -> lb_<t>.png, plus lb_end.png; prints
# "LOOKBEAT t <s> lines_in_frame <n> stage <w> cam <pos>" per frame. Run (llvmpipe, through heavyq):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#     --resolution 1280x720 --fixed-fps 30 res://dev/look_beat.tscn -- <out_dir>
var out_dir := "/tmp"
const FPS := 30.0

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	Save.path = "user://look_beat_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel = scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	await _wait(3)
	bel._drain(true)
	bel.say("enter")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	await _wait(20)
	player.global_position = Vector3(0, 1, -26)
	await _wait(3)
	var moth: ChoirMoth = bel.moth
	var w := 0
	while is_instance_valid(moth) and moth.hold and w < 300:
		await _wait(1)
		w += 1
	await _wait(20)
	# art17 P4: the fight frame on the deck, camera-side fill off then on (same pose; Teo locked on, standing)
	player.global_position = Vector3(1.5, 1, -27.0)
	moth.hold = true
	await _wait(45)
	for pass_i in 2:
		var fill: OmniLight3D = bel.get("_teo_fill")
		var e0 := 0.0
		if is_instance_valid(fill):
			e0 = fill.light_energy
			if pass_i == 0:
				fill.light_energy = 0.0
		await _wait(4)
		var cam0 := get_viewport().get_camera_3d()
		var nm := "lb_deck_nofill" if pass_i == 0 else "lb_deck_fill"
		var im0 := get_viewport().get_texture().get_image()
		if im0:
			im0.save_png("%s/%s.png" % [out_dir, nm])
		var pts := {}
		for k in {"head": 0.7, "chest": 0.35, "waist": 0.0, "feet": -0.9}.keys():
			var off: float = {"head": 0.7, "chest": 0.35, "waist": 0.0, "feet": -0.9}[k]
			pts[k] = cam0.unproject_position(player.global_position + Vector3(0, off, 0)).round() if cam0 else Vector2.ZERO
		print("LOOKBEAT %s fill %.2f teo %s screen %s" % [nm, fill.light_energy if is_instance_valid(fill) else -1.0, str(player.global_position.snapped(Vector3.ONE * 0.1)), str(pts)])
		if is_instance_valid(fill):
			fill.light_energy = e0
	moth.hold = false
	moth.set_phase(3)
	await _wait(90)
	print("LOOKBEAT phase 3: collapsed %s teo %s mode %s moth %s" % [bel.collapsed, str(player.global_position.snapped(Vector3.ONE * 0.1)), player.camera_mode_name(), str(moth.global_position.snapped(Vector3.ONE * 0.1))])
	if box and box.panel.visible:
		box.queue.clear()
		box._next()
	moth.pacing = false
	moth.health.invulnerable = false
	moth.health.hp = 1.0
	moth.health.hurt(50.0, null)
	await _wait(1)
	print("LOOKBEAT beat on %s" % bel._beat_on)
	var marks := [1.0, 2.0, 2.5, 2.8, 3.0, 4.0, 7.0] # art21: 1.0 + 2.5 are also saved as wo_death_1/2.png (spec 21 P1 step 0)
	var rt := 0.0
	var mi := 0
	while mi < marks.size():
		await _wait(1)
		rt += 1.0 / FPS
		if rt + 0.001 >= marks[mi]:
			var cam := get_viewport().get_camera_3d()
			var sz := get_viewport().get_visible_rect().size
			var n := 0
			var wmax := 0.0 # art21 P1.3: the widest line on screen, px at 1280x720 (thickness / depth x focal length)
			var sc := 720.0 / maxf(sz.y, 1.0)
			for c in get_tree().get_nodes_in_group("beat_lines"):
				var p: Vector3 = (c as Node3D).global_position
				if cam and not cam.is_position_behind(p) and Rect2(Vector2.ZERO, sz).has_point(cam.unproject_position(p)):
					n += 1
					var th: float = (c as MeshInstance3D).mesh.get_aabb().size.y
					var depth := maxf(-(cam.global_transform.affine_inverse() * p).z, 0.05)
					var px := th / depth * (sz.y * 0.5) / tan(deg_to_rad(cam.fov) * 0.5) * sc
					wmax = maxf(wmax, px)
			var tag := ("%.1f" % marks[mi]).replace(".", "_")
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png("%s/lb_%s.png" % [out_dir, tag])
				if is_equal_approx(marks[mi], 1.0) or is_equal_approx(marks[mi], 2.5):
					img.save_png("%s/wo_death_%d.png" % [out_dir, 1 if marks[mi] < 2.0 else 2])
			print("LOOKBEAT t %.1f widest_line_px %.2f" % [marks[mi], wmax])
			var hud := get_tree().get_first_node_in_group("hud")
			if hud:
				# art22 P2 (QA21-04): no HUD text over the beat
				print("LOOKBEAT t %.1f hud prompt %s toast %s boss_bar %s" % [marks[mi], hud.prompt.visible if hud.prompt else false, hud.toast_plate.visible if hud.toast_plate else false, hud.boss_bar.visible if hud.boss_bar else false])
			print("LOOKBEAT t %.1f lines_in_frame %d stage_on %s input_locked %s cam %s teo %s" % [marks[mi], n, player.stage_cam_on(), player.input_locked, str(cam.global_position.snapped(Vector3.ONE * 0.1)) if cam else "-", str(player.global_position.snapped(Vector3.ONE * 0.1))])
			mi += 1
	var last := get_viewport().get_texture().get_image()
	if last:
		last.save_png(out_dir + "/lb_end.png")
	get_tree().quit()
