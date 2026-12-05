extends Node3D
# art19b B1 look check (spec 19 PARALLEL B1): the Cantor's wind-ups, rendered in the real Belfry on the bell deck.
# Writes to <out_dir>:
#   fan/NN.png   every frame from a phase-1 fan's tell start to +0.1 s after the shots leave (30 fps)
#   ring/NN.png  the same for a phase-2 bell ring
#   clip/NNNN.png  ~9 s at 30 fps, 640x360: two fans, then (after the phase-2 line) a ring
#   times.txt    per strip: frame -> seconds relative to the shot / wave
# Contact sheets + clip: /work/pale-atlas-ops/loop/iter_19/side_b_work/look_cantor_post.sh <out_dir>
# Run (llvmpipe, through heavyq):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#     --resolution 1280x720 --fixed-fps 30 res://dev/look_cantor.tscn -- <out_dir>
var out_dir := "/tmp/look_cantor"
var moth: ChoirMoth
var clip_n := 0
var clip_on := false
var times: PackedStringArray = []

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _grab() -> Image:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return null
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _clip_frame(im: Image) -> void:
	if not clip_on or im == null:
		return
	var c := im.duplicate() as Image
	c.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	c.save_png("%s/clip/%04d.png" % [out_dir, clip_n])
	clip_n += 1

## Waits for the next wind-up of `kind` ("fan" / "ring"), then saves every frame until 0.1 s after it fires.
func _strip(kind: String, max_frames: int) -> void:
	var w := 0
	# wait until no wind-up is running, then until one starts
	while w < max_frames and _winding(kind):
		_clip_frame(await _grab())
		w += 1
	var prev: Image = null
	while w < max_frames and not _winding(kind):
		prev = await _grab()
		_clip_frame(prev)
		w += 1
	var n := 0
	var fired_at := -1
	var rings0 := moth.rings
	var shots0 := get_tree().get_nodes_in_group("glyph_shots").size()
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out_dir, kind])
	if prev: # the last frame before the wind-up: the strip starts at the tell's start
		prev.save_png("%s/%s/%02d.png" % [out_dir, kind, n])
	times.append("%s %02d wind -1 (frame before the tell)" % [kind, n])
	n += 1
	while n < 41:
		var im := await _grab()
		_clip_frame(im)
		if im:
			im.save_png("%s/%s/%02d.png" % [out_dir, kind, n])
		var fired := (moth.rings > rings0) if kind == "ring" else (get_tree().get_nodes_in_group("glyph_shots").size() > shots0 and not _winding(kind))
		if fired and fired_at < 0:
			fired_at = n
		times.append("%s %02d wind %.3f fired %s" % [kind, n, float(moth.wind_pose()[kind]), str(fired_at >= 0)])
		print("LOOKCANTOR %s frame %02d wind %.3f pose %s" % [kind, n, float(moth.wind_pose()[kind]), str(moth.wind_pose())])
		n += 1
		if fired_at >= 0 and n - fired_at >= 4:
			break
	times.append("%s fired_frame %d" % [kind, fired_at])

func _winding(kind: String) -> bool:
	return float(moth.wind_pose()[kind]) >= 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir + "/clip")
	Save.path = "user://look_cantor_save.json"
	Save.delete()
	Save.data = Save._fresh()
	Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true}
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
	await _wait(10)
	player.global_position = Vector3(0, 1, -26)
	await _wait(3)
	moth = bel.moth
	var w := 0
	while is_instance_valid(moth) and moth.hold and w < 400:
		if box and box.visible:
			box.queue.clear()
			box._next()
		await _wait(1)
		w += 1
	player.health.invulnerable = true
	player.global_position = Vector3(1.5, 1, -27.0)
	moth.dive_cd = 99.0 # the strips and the clip show the volleys, not the dive
	await _wait(6)
	clip_on = true
	await _strip("fan", 120)
	await _strip("fan", 120)
	clip_on = false
	# phase 2: the bell. The Belfry plays its phase-2 beat (a line, a hold); skip the line, then catch a ring.
	moth.set_phase(2)
	w = 0
	while moth.hold and w < 300:
		if box and box.visible:
			box.queue.clear()
			box._next()
		await _wait(1)
		w += 1
	await _wait(4)
	clip_on = true
	await _strip("ring", 160)
	for i in 12:
		_clip_frame(await _grab())
	clip_on = false
	var f := FileAccess.open(out_dir + "/times.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(times) + "\n")
	print("LOOKCANTOR done, clip frames %d" % clip_n)
	get_tree().quit()
