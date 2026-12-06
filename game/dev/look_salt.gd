extends Node
## art26 P0 look check (spec 26 MAIN P0, rendered acceptance): the stone-salt drop of a cleared Downs pack, the game's
## own follow camera and the real HUD, 1280x720 -> <out_dir>:
##   salt_wait.png  pack w1 cleared, Teo 7 m short of the drop, camera behind him looking at it (prints LOOKSALT item <x> <y>)
##   salt_got.png   0.5 s after he walks over it (the "Obtained" line, the first pip filled)
## Measure: python3 /work/pale-atlas-ops/loop/iter_25/visual/reward_seen.py wait salt_wait.png <x> <y>; ... got salt_got.png
## Run (xvfb + llvmpipe, through heavyq):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --fixed-fps 30 res://dev/look_salt.tscn -- <out_dir>
var out_dir := "/tmp"
var scene: Node
var player: Player
var lines: PackedStringArray = []

func _log(s: String) -> void:
	print("LOOKSALT " + s)
	lines.append(s)

func _secs(t: float) -> void:
	var w := 0.0
	while w < t:
		await get_tree().process_frame
		w += 1.0 / 30.0
		if is_instance_valid(player):
			player.iframes = 1.0

func _shot(nm: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im:
		im.save_png("%s/%s.png" % [out_dir, nm])
	_log("frame %s" % nm)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out_dir = args[0]
	await get_tree().process_frame
	Save.path = "user://look_salt_save.json"
	Save.data = Save._fresh()
	for f in ["has_lantern", "saltgrass_lit", "downs_cleared", "intro_seen", "map_hint_seen", "tip_move"]:
		Save.data["flags"][f] = true
	scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	player = scene.get_node("Player") as Player
	var pro := scene.get_node("Prologue")
	pro.done["waystone"] = true
	player.global_position = Vector3(0, 1, -2)
	await _secs(4.6) # past FieldPacks.ARRIVAL_CALM and the area card
	var w1: Array = []
	for e in get_tree().get_nodes_in_group("field_pack"):
		if str(e.get_meta("pack", "")) == "w1":
			w1.append(e)
	_log("w1 members %d" % w1.size())
	for e in w1:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
		(e as Enemy).health.hurt(9999.0)
	await _secs(2.0) # the burn-away runs out; the drop shows from 0.5 s
	var drops := get_tree().get_nodes_in_group("salt_drop")
	if drops.is_empty():
		_log("no drop")
		get_tree().quit(2)
		return
	var d := drops[0] as Node3D
	var dp := d.global_position
	var fc := SaltgrassSet.FIELD.get_center()
	var dir := (Vector2(fc.x, fc.y) - Vector2(dp.x, dp.z)).normalized()
	var tp := Vector2(dp.x, dp.z) + dir * 7.0
	player.global_position = Vector3(tp.x, SaltgrassSet.height(tp.x, tp.y) + 0.05, tp.y)
	player.velocity = Vector3.ZERO
	player.cam_yaw.rotation.y = atan2(dir.x, dir.y)
	if player.arm: # spec 26 P0: the field camera 9 m behind Teo
		player.arm.spring_length = 9.0
	player.model.rotation.y = atan2(-dir.x, -dir.y) if player.model else 0.0
	await _secs(1.2)
	var cam := get_viewport().get_camera_3d()
	var sc := 720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var s := cam.unproject_position(dp + Vector3(0, 0.05, 0)) * sc
	var g := cam.unproject_position(dp + Vector3(0, Pickup.SALT_GLINT_UP, 0)) * sc
	_log("item %d %d" % [roundi(s.x), roundi(s.y)])
	_log("glint %d %d, drop (%.2f, %.2f), Teo (%.2f, %.2f) %.2f m from it, camera %.2f m behind Teo" % [roundi(g.x), roundi(g.y), dp.x, dp.z, tp.x, tp.y, Vector2(tp.x - dp.x, tp.y - dp.z).length(), cam.global_position.distance_to(player.global_position)])
	await _shot("salt_wait")
	player.global_position = Vector3(dp.x + dir.x * 0.5, SaltgrassSet.height(dp.x, dp.z) + 0.05, dp.z + dir.y * 0.5)
	var w := 0.0
	while is_instance_valid(d) and not (d as Pickup).taken and w < 2.0:
		await get_tree().process_frame
		w += 1.0 / 30.0
	_log("taken %s after %.2f s, salt %d" % [str(not is_instance_valid(d) or (d as Pickup).taken), w, Save.salt()])
	await _secs(0.5)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.salt_pips:
		var r: Rect2 = hud.salt_pips.get_global_rect()
		_log("pips %d %d %d %d count %d visible %s" % [roundi(r.position.x * sc), roundi(r.position.y * sc), roundi(r.end.x * sc), roundi(r.end.y * sc), hud.salt_pips.count, hud.salt_pips.visible])
	await _shot("salt_got")
	var f := FileAccess.open("%s/salt_log.txt" % out_dir, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
