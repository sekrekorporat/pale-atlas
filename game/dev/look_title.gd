extends Node
# Title look check without the web export (art12 side a): one native frame of the title scene (backdrop + menu).
#   godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 res://dev/look_title.tscn -- <out_dir> [name] [variants.json]
#   -> <out_dir>/<name>.png (default title_native.png), after the fade-in has finished and the scene has run ~2 s.
# Optional variants.json = a list of dicts; each is applied to the live scene in turn (on top of the code's values)
# and saved as <name>_v<i>.png, so several candidate values cost one render run. Keys (all optional):
#   tree [x, z], tree_size, sky (background_energy_multiplier), ambient, sat (adjustment_saturation), exposure,
#   sun (energy), lamp (energy), glow (intensity), bloom, grass_k (extra pull of every cover colour toward grey, 1 = none),
#   grass_v (extra value scale of the cover colours), credits (true: Credits open, rolled to the last line; put it last).
const VSTEP := 5
var out_dir := "/tmp"
var out_name := "title_native"
var variants: Array = []
var f := 0
var vi := -1
var title: Control
var base := {}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		out_name = args[1]
	if args.size() > 2:
		var j = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		if j is Array:
			variants = j
	title = load("res://scenes/title.tscn").instantiate()
	add_child(title)

func _save(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
	print("look_title: saved %s/%s.png %dx%d" % [out_dir, n, img.get_width(), img.get_height()])

func _process(_d: float) -> void:
	f += 1
	if f == 2 and title.has_method("_skip_fade"):
		title.call("_skip_fade") # the menu at its end state (the fade is wall-clock driven)
	if f == 60:
		_save(out_name)
		_remember()
	# variants: apply at 60 + VSTEP k, save 3 frames later
	if f > 60 and (f - 60) % VSTEP == 0:
		vi = (f - 60) / VSTEP - 1
		if vi < variants.size():
			_apply(variants[vi])
	if f > 60 and (f - 60) % VSTEP == 3 and vi >= 0 and vi < variants.size():
		_save("%s_v%d" % [out_name, vi])
	if f >= 62 + VSTEP * variants.size():
		get_tree().quit()

func _bd() -> Node:
	return title.get_node_or_null("TitleBackdrop")

func _env() -> Environment:
	var we := _bd().get_node_or_null("WorldEnvironment") as WorldEnvironment if _bd() else null
	return we.environment if we else null

func _tree() -> Node3D:
	if _bd() == null:
		return null
	for c in _bd().get_children():
		if c.has_meta("kit") and c.get_meta("kit") == "commontree_3":
			return c
	return null

## The code's own values, so each variant starts from them (variants do not stack).
func _remember() -> void:
	var env := _env()
	var t := _tree()
	base = {"sky": env.background_energy_multiplier, "ambient": env.ambient_light_energy, "sat": env.adjustment_saturation,
		"exposure": env.tonemap_exposure, "glow": env.glow_intensity, "bloom": env.glow_bloom,
		"sun": (_bd().get_node("Sun") as DirectionalLight3D).light_energy, "tree_pos": t.position if t else Vector3.ZERO,
		"tree_scale": t.scale if t else Vector3.ONE, "cols": {}}
	for mm: MultiMeshInstance3D in _bd().find_children("*", "MultiMeshInstance3D", true, false):
		var arr := PackedColorArray()
		for i in mm.multimesh.instance_count:
			arr.append(mm.multimesh.get_instance_color(i))
		base["cols"][mm.get_path()] = arr

func _apply(v: Dictionary) -> void:
	var env := _env()
	env.background_energy_multiplier = v.get("sky", base["sky"])
	env.ambient_light_energy = v.get("ambient", base["ambient"])
	env.adjustment_saturation = v.get("sat", base["sat"])
	env.tonemap_exposure = v.get("exposure", base["exposure"])
	env.glow_intensity = v.get("glow", base["glow"])
	env.glow_bloom = v.get("bloom", base["bloom"])
	(_bd().get_node("Sun") as DirectionalLight3D).light_energy = v.get("sun", base["sun"])
	_bd().set("lamp_energy", v.get("lamp", TitleBackdrop.LAMP_ENERGY))
	var t := _tree()
	if t:
		var tp: Array = v.get("tree", [base["tree_pos"].x, base["tree_pos"].z])
		t.position = Vector3(tp[0], 0, tp[1])
		t.scale = base["tree_scale"] * float(v.get("tree_size", 1.0))
	if v.get("credits", false) and title.has_method("_on_credits"):
		if not title.call("_credits_open"):
			title.call("_on_credits")
		title.set("_roll_t", 1000.0) # the roll at its end: the last line shows
	var k: float = v.get("grass_k", 1.0)
	var gv: float = v.get("grass_v", 1.0)
	for mm: MultiMeshInstance3D in _bd().find_children("*", "MultiMeshInstance3D", true, false):
		var arr: PackedColorArray = base["cols"].get(mm.get_path(), PackedColorArray())
		for i in arr.size():
			var c := arr[i]
			var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			mm.multimesh.set_instance_color(i, Color(lerpf(l, c.r, k) * gv, lerpf(l, c.g, k) * gv, lerpf(l, c.b, k) * gv, c.a))
