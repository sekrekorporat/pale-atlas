extends Node
# Title look check without the web export (art12 side a): one native frame of the title scene (backdrop + menu).
#   godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 res://dev/look_title.tscn -- <out_dir> [name] [variants.json]
#   -> <out_dir>/<name>.png (default title_native.png), after the fade-in has finished and the scene has run ~2 s.
# Optional variants.json = a list of dicts; each is applied to the live scene in turn (on top of the code's values)
# and saved as <name>_v<i>.png, so several candidate values cost one render run. Keys (all optional):
#   tree [x, z], tree_size, sky (background_energy_multiplier), ambient, sat (adjustment_saturation), exposure,
#   sun (energy), lamp (energy), glow (intensity), bloom, grass_k (extra pull of every cover colour toward grey, 1 = none),
#   grass_v (extra value scale of the cover colours), credits (true: Credits open, rolled to the last line; put it last),
#   fog_sky (fog_sky_affect), fog_d (x the code's fog density), fog_col "#rrggbb", glow_levels [7 floats], threshold,
#   flame (emission energy of LampFlame), glass_a (alpha of the lantern glass), ground_k (pull of the terrain tints toward
#   grey, 1 = none), sun_col "#rrggbb", stone_v (TitleBackdrop.lift_stone factor), hide [node names], glass_e (emission
#   energy of the lantern glass), strength (glow_strength).
#   art13b: flame_col "#rrggbb" + flame (energy) through TitleBackdrop.set_flame, hill_col "#rrggbb", crown_tint "#rrggbb",
#   crown_nofog (bool), ground_size (m), ember_col "#rrggbb".
#   art15a: halo (peak alpha of the lantern halo), farland [r0, r1, alpha] (far-ground overlay, colour = hill_col),
#   ember_q (ember quad size, m), crown_fog [amount, "#rrggbb"] (the crown's own fog instead of the scene's).
const VSTEP := 4
var out_dir := "/tmp"
var out_name := "title_native"
var variants: Array = []
var f := 0
var vi := -1
var title: Control
var base := {}
var hidden: Array[Node3D] = []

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
	if f > 60 and (f - 60) % VSTEP == 2 and vi >= 0 and vi < variants.size():
		_save("%s_v%d" % [out_name, vi])
	if f >= 61 + VSTEP * (variants.size() + 1):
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
		"tree_scale": t.scale if t else Vector3.ONE, "cols": {}, "fog_sky": env.fog_sky_affect, "fog_d": env.fog_density,
		"fog_col": env.fog_light_color, "threshold": env.glow_hdr_threshold, "strength": env.glow_strength, "levels": [], "terrain": {},
		"sun_col": (_bd().get_node("Sun") as DirectionalLight3D).light_color, "lamp": _bd().get("lamp_energy")}
	for i in 7:
		base["levels"].append(env.get_glow_level(i))
	base["stone_v"] = _bd().get_script().get_script_constant_map().get("STONE_LIFT", 1.0)
	var fl := _bd().find_child("LampFlame", true, false) as MeshInstance3D
	if fl:
		base["flame"] = _flame_mat(fl).get("emission_energy_multiplier")
	var gl := _bd().find_child("WaystoneLamp", true, false) as CSGSphere3D
	if gl and gl.material:
		base["glass_a"] = (gl.material.get("albedo_color") as Color).a
		base["glass_e"] = gl.material.get("emission_energy_multiplier")
	var gr := _bd().get_node_or_null("Ground") as MeshInstance3D
	if gr:
		for k in ["grass_tint", "grass_tint2", "dirt_tint", "cobble_tint"]:
			base["terrain"][k] = gr.material_override.get_shader_parameter(k)
	for mm: MultiMeshInstance3D in _bd().find_children("*", "MultiMeshInstance3D", true, false):
		var arr := PackedColorArray()
		for i in mm.multimesh.instance_count:
			arr.append(mm.multimesh.get_instance_color(i))
		base["cols"][mm.get_path()] = arr

func _flame_mat(fl: MeshInstance3D) -> Material:
	if fl.material_override:
		return fl.material_override
	return fl.get_surface_override_material(0) if fl.get_surface_override_material(0) else fl.mesh.surface_get_material(0)

func _apply(v: Dictionary) -> void:
	var env := _env()
	env.background_energy_multiplier = v.get("sky", base["sky"])
	env.ambient_light_energy = v.get("ambient", base["ambient"])
	env.adjustment_saturation = v.get("sat", base["sat"])
	env.tonemap_exposure = v.get("exposure", base["exposure"])
	env.glow_intensity = v.get("glow", base["glow"])
	env.glow_bloom = v.get("bloom", base["bloom"])
	(_bd().get_node("Sun") as DirectionalLight3D).light_energy = v.get("sun", base["sun"])
	if base.get("lamp") != null:
		_bd().set("lamp_energy", v.get("lamp", base["lamp"]))
	var t := _tree()
	if t:
		var tp: Array = v.get("tree", [base["tree_pos"].x, base["tree_pos"].z])
		t.position = Vector3(tp[0], 0, tp[1])
		t.scale = base["tree_scale"] * float(v.get("tree_size", 1.0))
	if v.get("credits", false) and title.has_method("_on_credits"):
		if not title.call("_credits_open"):
			title.call("_on_credits")
		title.set("_roll_t", 1000.0) # the roll at its end: the last line shows
	env.fog_sky_affect = v.get("fog_sky", base["fog_sky"])
	env.fog_density = base["fog_d"] * float(v.get("fog_d", 1.0))
	env.fog_light_color = Color(v["fog_col"]) if v.has("fog_col") else base["fog_col"]
	env.glow_hdr_threshold = v.get("threshold", base["threshold"])
	env.glow_strength = v.get("strength", base["strength"])
	var lv: Array = v.get("glow_levels", base["levels"])
	for i in 7:
		env.set_glow_level(i, float(lv[i]))
	(_bd().get_node("Sun") as DirectionalLight3D).light_color = Color(v["sun_col"]) if v.has("sun_col") else base["sun_col"]
	var fl := _bd().find_child("LampFlame", true, false) as MeshInstance3D
	if fl and base.has("flame"):
		_flame_mat(fl).set("emission_energy_multiplier", v.get("flame", base["flame"]))
	if _bd().has_method("set_flame"):
		var fc: Color = Color(v["flame_col"]) if v.has("flame_col") else _bd().get_script().get_script_constant_map().get("FLAME_COL", Color.WHITE)
		_bd().call("set_flame", fc, float(v.get("flame", base.get("flame", 1.0))))
	if _bd().has_method("set_hill_color"):
		_bd().call("set_hill_color", Color(v["hill_col"]) if v.has("hill_col") else _bd().get_script().get_script_constant_map().get("HILL_COL", Color.GRAY))
	if _bd().has_method("set_ground_size"):
		_bd().call("set_ground_size", float(v.get("ground_size", _bd().get_script().get_script_constant_map().get("GROUND_SIZE", 320.0))))
	if _bd().has_method("set_crown_fog"):
		_bd().call("set_crown_fog", not bool(v.get("crown_nofog", _bd().get_script().get_script_constant_map().get("CROWN_NO_FOG", false))))
	if _bd().has_method("set_ember_color"):
		_bd().call("set_ember_color", Color(v["ember_col"]) if v.has("ember_col") else _bd().get_script().get_script_constant_map().get("EMBER_COL", Color.ORANGE))
	if _bd().has_method("set_crown_tint"):
		var ct = v.get("crown_tint", _bd().get_script().get_script_constant_map().get("CROWN_TINT", Color.WHITE))
		# art15a: "#rrggbb" or [r, g, b] (values over 1 for a fog-free crown under the dusk light)
		_bd().call("set_crown_tint", Color(ct) if ct is String else (Color(ct[0], ct[1], ct[2]) if ct is Array else ct))
	# art15a: halo strength, far-land overlay [r0, r1, alpha, "#col"?], ember quad size
	if _bd().has_method("set_halo"):
		_bd().call("set_halo", float(v.get("halo", _bd().get_script().get_script_constant_map().get("HALO_ALPHA", 0.0))))
	if _bd().has_method("set_farland"):
		var cm: Dictionary = _bd().get_script().get_script_constant_map()
		var fa: Array = v.get("farland", [cm.get("FARLAND_R0", 38.0), cm.get("FARLAND_R1", 85.0), cm.get("FARLAND_A", 0.0)])
		var fcol: Color = Color(v["hill_col"]) if v.has("hill_col") else cm.get("HILL_COL", Color.GRAY)
		_bd().call("set_farland", float(fa[0]), float(fa[1]), float(fa[2]), fcol)
	if _bd().has_method("set_crown_own_fog") and v.has("crown_fog"):
		var cf: Array = v["crown_fog"] # [amount, "#rrggbb"]
		_bd().call("set_crown_own_fog", float(cf[0]), Color(cf[1]) if cf.size() > 1 else Color("#6b706e"))
	if _bd().has_method("set_ember_size"):
		_bd().call("set_ember_size", float(v.get("ember_q", _bd().get_script().get_script_constant_map().get("EMBER_Q", 0.08))))
	var gl := _bd().find_child("WaystoneLamp", true, false) as CSGSphere3D
	if gl and base.has("glass_a"):
		var gc: Color = gl.material.get("albedo_color")
		gc.a = v.get("glass_a", base["glass_a"])
		gl.material.set("albedo_color", gc)
		gl.material.set("emission_energy_multiplier", v.get("glass_e", base["glass_e"]))
	var gr := _bd().get_node_or_null("Ground") as MeshInstance3D
	var gk: float = v.get("ground_k", 1.0)
	if gr:
		for key in base["terrain"]:
			var c: Vector3 = base["terrain"][key]
			var l := c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722
			gr.material_override.set_shader_parameter(key, Vector3(lerpf(l, c.x, gk), lerpf(l, c.y, gk), lerpf(l, c.z, gk)))
	if _bd().has_method("lift_stone"):
		_bd().call("lift_stone", v.get("stone_v", base["stone_v"]))
	for n in hidden:
		n.visible = true
	hidden.clear()
	for nm in v.get("hide", []):
		var hn := _bd().find_child(nm, true, false)
		if hn is Node3D:
			hn.visible = false
			hidden.append(hn)
	var k: float = v.get("grass_k", 1.0)
	var gv: float = v.get("grass_v", 1.0)
	for mm: MultiMeshInstance3D in _bd().find_children("*", "MultiMeshInstance3D", true, false):
		var arr: PackedColorArray = base["cols"].get(mm.get_path(), PackedColorArray())
		for i in arr.size():
			var c := arr[i]
			var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			mm.multimesh.set_instance_color(i, Color(lerpf(l, c.r, k) * gv, lerpf(l, c.g, k) * gv, lerpf(l, c.b, k) * gv, c.a))
