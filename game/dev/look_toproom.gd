extends Node3D
## art17a (spec 17 PARALLEL A): native look frames of the Belfry as a top-down room, from MAIN 17's new TOP camera
## (focus + (0, 8.5, 1.5), looking at the focus, FOV 65): nave south / middle / north and the vestry, flooded and
## drained, no enemies, HUD hidden (the TopVignette layer stays: it is part of the look). Measure each frame with
## python3 /work/pale-atlas-ops/loop/iter_17/visual/top_room_measure.py <png> --focus-z <z>.
## Also tr_entrance.png = the entrance orbit view (must still read as old stone) and tr_perf.json (draw calls, tris).
## Run: tools/assets/look.sh <out_dir> toproom
var out_dir := "/tmp"
var cam: Camera3D
var scene: Node
var bel: Node
var perf := {}
const FOCI := {"south": Vector3(0, 0.9, -1.35), "mid": Vector3(0, 0.9, -5.0), "north": Vector3(0, 0.9, -14.0), "vestry": Vector3(8.0, 0.9, -9.0)}
## every key of the first entry must be a TopRoom tuning static; later entries change some of them
const VARIANTS := [
	{"name": "base", "SUN_TOP": 0.35, "POOL_HI": 1.5, "POOL_LO": 0.45, "FRAME_TONE": Color(0.165, 0.165, 0.175), "WATERLINE_TOP": 0.07, "THRESHOLD_A": 0.16, "THRESHOLD_N": 0.16},
	{"name": "sun20hi18", "SUN_TOP": 0.2, "POOL_HI": 1.8},
	{"name": "sun25hi17", "SUN_TOP": 0.25, "POOL_HI": 1.7},
	{"name": "lo38", "POOL_LO": 0.38},
	{"name": "tone15", "FRAME_TONE": Color(0.15, 0.15, 0.16)},
	{"name": "wl12", "WATERLINE_TOP": 0.12},
	{"name": "thr30", "THRESHOLD_A": 0.3, "THRESHOLD_N": 0.75, "views": ["south", "north"]},
	{"name": "thr40", "THRESHOLD_A": 0.4, "THRESHOLD_N": 0.9, "views": ["south", "north"]},
]
const TEO := {"south": Vector3(0.0, 0.05, -1.35), "mid": Vector3(1.0, 0.05, -5.0), "north": Vector3(-2.0, 0.05, -14.0), "vestry": Vector3(11.0, 0.05, -8.0)}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	cam = Camera3D.new()
	cam.fov = 65
	cam.far = 4000.0
	add_child(cam)
	Save.set_flag("belfry_water_low", false)
	Save.set_flag("belfry_moth_down", false)
	scene = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	bel = scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	bel.set("travel_enabled", false)
	add_child(scene)
	await _wait(8)
	_vignette(0.0)
	TopRoom.forced = 0.0 # first the room OFF from the same camera: today's look + draw calls without TopRoom
	_place(TEO["mid"])
	await _wait(40)
	await _view("off", "mid")
	TopRoom.forced = 1.0 # the room look, whatever camera zone MAIN's build puts Teo in
	_vignette(1.0)
	await _wait(4)
	for v in ["mid", "south", "north", "vestry"]:
		await _view("flood", v)
	# tuning variants on the middle view (tr_var_<name>.png): each is the default plus the listed changes
	var room := bel.get_node_or_null("TopRoom")
	var trs: Script = load("res://scripts/world/top_room.gd") # Script.get/set reach the tuning statics
	var base := {}
	for key in VARIANTS[0].keys():
		if key != "name" and key != "views":
			base[key] = trs.get(key)
	for vr in VARIANTS:
		for key in base.keys():
			trs.set(key, vr.get(key, base[key]))
		if room:
			room.call("retune")
		for vw in vr.get("views", ["mid"]):
			_place(TEO[vw])
			await _wait(8)
			var fo: Vector3 = FOCI[vw]
			await _shot("var_" + String(vr["name"]) + ("" if vw == "mid" else "_" + vw), fo + Vector3(0, 8.5, 1.5), fo)
	for key in base.keys():
		trs.set(key, base[key])
	if room:
		room.call("retune")
	# entrance orbit (the old stone must still read from here): Teo just inside the south door, room off
	TopRoom.forced = 0.0
	_vignette(0.0)
	_place(Vector3(0, 0.05, 0.8))
	await _wait(30)
	await _shot("entrance", Vector3(0, 2.6, 6.5), Vector3(0, 0.8, -4.0))
	TopRoom.forced = 1.0
	_vignette(1.0)
	bel.call("_drain", true)
	await _wait(10)
	for v in ["mid", "north", "vestry"]:
		await _view("drained", v)
	var f := FileAccess.open(out_dir + "/tr_perf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(perf, "  "))
	f.close()
	get_viewport().get_texture().get_image().save_png(out_dir + "/tr_end.png")
	get_tree().quit()

## The TOP vignette follows the player's camera zone; pin it with the room so every frame is deterministic.
func _vignette(f: float) -> void:
	for v in scene.find_children("*", "CanvasLayer", true, false):
		if v is TopVignette:
			(v as TopVignette).forced = f

func _wait(n: int) -> void:
	for i in n:
		cam.make_current()
		await get_tree().process_frame

func _place(p: Vector3) -> void:
	var pl := bel.get("player") as Node3D
	if pl:
		pl.global_position = p
		if "velocity" in pl:
			pl.set("velocity", Vector3.ZERO)

func _view(tag: String, v: String) -> void:
	_place(TEO[v])
	await _wait(16)
	var fo: Vector3 = FOCI[v]
	await _shot("%s_%s" % [tag, v], fo + Vector3(0, 8.5, 1.5), fo)

func _shot(name: String, pos: Vector3, look: Vector3) -> void:
	cam.global_position = pos
	cam.look_at(look, Vector3(0, 0, -1) if absf(pos.z - look.z) < 3.0 else Vector3.UP)
	for cl in scene.find_children("*", "CanvasLayer", true, false): # no HUD over the crops; the vignette stays
		(cl as CanvasLayer).visible = cl is TopVignette
	await _wait(4)
	get_viewport().get_texture().get_image().save_png("%s/tr_%s.png" % [out_dir, name])
	var room := bel.get_node_or_null("TopRoom")
	perf[name] = {"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"k": room.get("k") if room else -1.0}
