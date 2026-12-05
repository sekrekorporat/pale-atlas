extends Node3D
# art16a (spec 16 PARALLEL A) look check: the bell deck as a stage + the nave water, BEFORE (BelfrySet.r16 = false: the
# set as round 15 built it) and AFTER in ONE run, same cameras, same times:
#   tools/assets/look.sh <out_dir> stage   -> st_{before,after}_{water,wake,naveeye,drained,deck,reveal,shaft}.png,
#                                             st_perf.json (draw calls / primitives per frame), st_end.png
# Cameras: water = the nave TOP zone's (Teo + (0, 8.5, 6), FOV 65); deck = a lock-on-like camera 4.9 m behind Teo,
# 2.5 m up, pitched down 12.3 deg toward the Cantor (player.gd LOCK_* at spring 5); reveal = MAIN's StageCam spot
# (7 m south of the Cantor's start, 0.7 m up, 24 deg up, looking north).
var out_dir := "/tmp"
var cam: Camera3D
var scene: Node
var bel: Node
var perf := {}
const TEO_W := Vector3(2.0, 0.05, -8.5)
const TEO_D := Vector3(1.5, 0.05, -26.0)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	cam = Camera3D.new()
	cam.fov = 65
	cam.far = 4000.0
	add_child(cam)
	if OS.get_environment("LOOK_STAGE_ONLY") != "after": # art17a: LOOK_STAGE_ONLY=after skips the round-15 pass (half the time)
		await _pass("before", false)
	await _pass("after", true)
	var f := FileAccess.open(out_dir + "/st_perf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(perf, "  "))
	f.close()
	get_viewport().get_texture().get_image().save_png(out_dir + "/st_end.png")
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n:
		cam.make_current()
		await get_tree().process_frame

func _player() -> Node3D:
	return bel.get("player") as Node3D

func _place(p: Vector3) -> void:
	var pl := _player()
	if pl:
		pl.global_position = p
		if "velocity" in pl:
			pl.set("velocity", Vector3.ZERO)

func _shot(tag: String, name: String, pos: Vector3, look: Vector3, up := Vector3.UP) -> void:
	cam.global_position = pos
	cam.look_at(look, up)
	for cl in scene.find_children("*", "CanvasLayer", true, false): # no HUD / name band over the crops
		(cl as CanvasLayer).visible = false
	await _wait(3)
	get_viewport().get_texture().get_image().save_png("%s/st_%s_%s.png" % [out_dir, tag, name])
	perf["%s_%s" % [tag, name]] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]

func _pass(tag: String, on: bool) -> void:
	BelfrySet.r16 = on
	Save.set_flag("belfry_water_low", false)
	Save.set_flag("belfry_moth_down", false)
	if scene:
		scene.queue_free()
		await _wait(3)
	scene = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	bel = scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	bel.set("travel_enabled", false)
	add_child(scene)
	await _wait(8)
	# --- the nave flood from the TOP camera, Teo standing (the standing ring), then walking (the wake)
	_place(TEO_W)
	await _wait(75)
	await _shot(tag, "water", TEO_W + Vector3(0, 8.5, 6.0), TEO_W, Vector3(0, 0, -1))
	for k in 24: # walk east at 1.8 m/s for 0.8 s
		_place(TEO_W + Vector3(0.06 * k, 0, 0))
		await _wait(1)
	await _shot(tag, "wake", TEO_W + Vector3(1.4, 8.5, 6.0), TEO_W + Vector3(1.4, 0, 0), Vector3(0, 0, -1))
	_place(TEO_W)
	await _shot(tag, "naveeye", Vector3(0, 2.2, 0.5), Vector3(0, 1.4, -14))
	bel.call("_drain", true)
	await _wait(20)
	await _shot(tag, "drained", TEO_W + Vector3(0, 8.5, 6.0), TEO_W, Vector3(0, 0, -1))
	# --- the bell deck once the Cantor wakes (boss_light's 1.5 s tween done)
	_place(TEO_D)
	await _wait(4)
	bel.call("start_boss")
	await _wait(60)
	var moth := bel.get("moth") as Node3D
	var mp: Vector3 = moth.global_position if moth else Vector3(7, 3.2, -33)
	var fwd := Vector3(mp.x - TEO_D.x, 0, mp.z - TEO_D.z).normalized()
	var cp := TEO_D - fwd * 4.9 + Vector3(0, 2.5, 0)
	await _shot(tag, "deck", cp, cp + fwd * 10.0 + Vector3(0, -10.0 * tan(deg_to_rad(12.3)), 0))
	if bel.has_method("stage_transform"): # MAIN's StageCam spot (art16 P2a)
		var stf: Transform3D = bel.call("stage_transform")
		await _shot(tag, "reveal", stf.origin, stf.origin - stf.basis.z * 10.0)
	else:
		var rp := Vector3(7.0, 0.7, -26.0)
		await _shot(tag, "reveal", rp, rp + Vector3(0, tan(deg_to_rad(24.0)) * 10.0, -10.0))
	await _shot(tag, "deckwide", Vector3(-14, 9.0, -17), Vector3(0, 2.0, -33))
	# --- phase 3: the chamber is gone; the shaft view must not change
	(bel.get("chamber") as Node3D).visible = false
	await _shot(tag, "shaft", Vector3(0, -12.0, -22), Vector3(0, -12.5, -33))
