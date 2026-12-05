extends Node3D
## art17a (spec 17 PARALLEL A): native look frames of the Belfry as a top-down room, from MAIN 17's new TOP camera
## (focus + (0, 8.5, 1.5), looking at the focus, FOV 65): nave south / middle / north and the vestry, flooded and
## drained, no enemies, HUD hidden (the TopVignette layer stays: it is part of the look). Measure each frame with
## python3 /work/pale-atlas-ops/loop/iter_17/visual/top_room_measure.py <png> --focus-z <z>.
## Also tr_entrance.png = the entrance orbit view (must still read as old stone) and tr_perf.json (draw calls, tris).
## Run: tools/assets/look.sh <out_dir> toproom (three foci, HUD frames, tuning variants) | toproom2 (art18a A2f:
## drained room, vestry, entrance, threshold variants), so one try fits 240 s.
var out_dir := "/tmp"
var kind := "toproom" # art18a A2f: "toproom" = the three foci (+ HUD frames, variants), "toproom2" = drained, vestry, entrance, thresholds
var cam: Camera3D
var scene: Node
var bel: Node
var perf := {}
var _hud := false
## art18a: the three foci of spec 18 A2 (z -1.35 / -9 / -17); "mid5" = round 17's middle view for comparison
const FOCI := {"south": Vector3(0, 0.9, -1.35), "mid": Vector3(0, 0.9, -9.0), "north": Vector3(0, 0.9, -17.0), "mid5": Vector3(0, 0.9, -5.0), "vestry": Vector3(8.0, 0.9, -9.0), "thrN": Vector3(0, 0.9, -16.5)}
## every key of the first entry must be a TopRoom tuning static; later entries change some of them ("views" default ["south"])
const VARIANTS := [
	{"name": "base", "SUN_TOP": 0.2, "POOL_HI": 1.8, "POOL_LO": 0.55, "FRAME_TONE": Color(0.185, 0.185, 0.195), "WATERLINE_TOP": 0.07, "THRESHOLD_A": 0.40, "THRESHOLD_N": 0.50},
	{"name": "tone175", "FRAME_TONE": Color(0.175, 0.175, 0.185)},
	{"name": "tone20", "FRAME_TONE": Color(0.2, 0.2, 0.21)},
	{"name": "lo50", "POOL_LO": 0.50},
	{"name": "lo62", "POOL_LO": 0.62},
]
const VARIANTS2 := [
	{"name": "base", "POOL_HI": 1.8, "POOL_LO": 0.55, "THRESHOLD_A": 0.40, "THRESHOLD_N": 0.50, "views": ["south", "north"]},
	{"name": "hi22", "POOL_HI": 2.2, "THRESHOLD_N": 0.58, "views": ["south", "mid", "north"]},
	{"name": "hi25", "POOL_HI": 2.5, "THRESHOLD_N": 0.58, "views": ["south", "mid", "north"]},
	{"name": "hi22lo70", "POOL_HI": 2.2, "POOL_LO": 0.70, "THRESHOLD_N": 0.62, "views": ["south", "north"]},
]
const TEO := {"south": Vector3(0.0, 0.05, -1.35), "mid": Vector3(1.0, 0.05, -9.0), "north": Vector3(-2.0, 0.05, -17.0), "mid5": Vector3(1.0, 0.05, -5.0), "vestry": Vector3(11.0, 0.05, -8.0), "thrN": Vector3(-2.0, 0.05, -16.5)}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out_dir = args[0]
	if args.size() >= 2:
		kind = args[1]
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
	if kind == "toproom2":
		await _part2()
	elif kind == "toproom3":
		await _part3()
	else:
		await _part1()
	var f := FileAccess.open(out_dir + "/tr_perf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(perf, "  "))
	f.close()
	get_viewport().get_texture().get_image().save_png(out_dir + "/tr_end.png") # look.sh's "done" marker
	get_tree().quit()

func _part1() -> void:
	_vignette(0.0)
	TopRoom.forced = 0.0 # first the room OFF from the same camera: today's look + draw calls without TopRoom
	_place(TEO["mid"])
	await _wait(40)
	await _view("off", "mid")
	TopRoom.forced = 1.0 # the room look, whatever camera zone MAIN's build puts Teo in
	_vignette(1.0)
	await _wait(4)
	for v in ["south", "mid", "north"]:
		await _view("flood", v)
	_hud = true # the same frames with the HUD (the ruler's HUD lines need it)
	for v in ["south", "mid", "north"]:
		await _view("hud", v)
	_hud = false
	await _variants(VARIANTS)

func _part2() -> void:
	TopRoom.forced = 1.0
	_vignette(1.0)
	await _wait(10)
	await _variants(VARIANTS2)
	TopRoom.forced = 0.0
	_vignette(0.0)
	_place(Vector3(0, 0.05, 0.8))
	await _wait(30)
	await _shot("entrance", Vector3(0, 2.6, 6.5), Vector3(0, 0.8, -4.0))
	TopRoom.forced = 1.0
	_vignette(1.0)
	bel.call("_drain", true)
	await _wait(10)
	for v in ["south", "mid", "north", "vestry"]:
		await _view("drained", v)

## art19a A2a (spec 19): the DRAINED nave at the three foci for POOL_HI_DRY variants (tr_var_dry<..>_<view>.png),
## plus the flooded middle before the drain (tr_flood_mid.png: the dry gain must not touch it). Variants: user arg 3
## = JSON list like VARIANTS (keys = TopRoom statics); default VARIANTS3.
var VARIANTS3 := [
	{"name": "dry100", "POOL_HI_DRY": 1.0, "views": ["south", "mid", "north"]},
	{"name": "dry140", "POOL_HI_DRY": 1.4, "views": ["south", "mid", "north"]},
	{"name": "dry160", "POOL_HI_DRY": 1.6, "views": ["south", "mid", "north"]},
]
func _part3() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3:
		var v = JSON.parse_string(args[2])
		if v is Array:
			VARIANTS3 = v
	TopRoom.forced = 1.0
	_vignette(1.0)
	await _wait(10)
	await _view("flood", "mid")
	if args.size() >= 4: # art19a A2b: variants rendered while still FLOODED (tr_var_<name>_<view>.png)
		var fv = JSON.parse_string(args[3])
		if fv is Array:
			await _variants(fv)
	bel.call("_drain", true)
	await _wait(10)
	await _variants(VARIANTS3)
	# art19a A3: five hares around Teo in the drained nave, HUD on: the minimap's rust dots (tr_dots_mid.png;
	# crop x 1128-1260, y 568-700). They stand still (process off): the frame is about the map.
	_place(TEO["mid"])
	for o in [Vector3(3, 0, 1), Vector3(-4, 0, -2), Vector3(2, 0, -6), Vector3(-5, 0, 4), Vector3(5, 0, -3)]:
		var h := ChalkHare.new()
		scene.add_child(h)
		h.global_position = TEO["mid"] + o + Vector3(0, 0.5, 0)
		h.process_mode = Node.PROCESS_MODE_DISABLED
	_hud = true
	await _view("dots", "mid")
	_hud = false

## tuning variants (tr_var_<name>_<view>.png): each is the first entry plus the listed changes
func _variants(list: Array) -> void:
	var room := bel.get_node_or_null("TopRoom")
	var trs: Script = load("res://scripts/world/top_room.gd") # Script.get/set reach the tuning statics
	var base := {}
	for key in list[0].keys():
		if key != "name" and key != "views":
			base[key] = trs.get(key)
	for vr in list:
		for key in base.keys():
			trs.set(key, vr.get(key, base[key]))
		if room:
			room.call("retune")
		for vw in vr.get("views", ["south"]):
			_place(TEO[vw])
			await _wait(8)
			var fo: Vector3 = FOCI[vw]
			await _shot("var_%s_%s" % [vr["name"], vw], fo + Vector3(0, 8.5, 1.5), fo)
	for key in base.keys():
		trs.set(key, base[key])
	if room:
		room.call("retune")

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
	for cl in scene.find_children("*", "CanvasLayer", true, false): # no HUD over the crops (unless _hud); the vignette stays
		(cl as CanvasLayer).visible = _hud or cl is TopVignette
	await _wait(4)
	get_viewport().get_texture().get_image().save_png("%s/tr_%s.png" % [out_dir, name])
	var room := bel.get_node_or_null("TopRoom")
	perf[name] = {"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"k": room.get("k") if room else -1.0}
