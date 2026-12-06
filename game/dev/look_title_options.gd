extends Node
## art27a A0 (spec 27 PARALLEL A, iter_27/options/BRIEF.md): four title options for Parvez's pick, 1280x720, ONE process,
## from sets that exist. Nothing here ships into the game (title_screen.gd / title_backdrop.gd are only read).
##   1 the lamp       TitleBackdrop (the title's own Saltgrass waystone set: stone, lamp, ember plume, tree) at night
##   2 the white edge scenes/main.tscn, the Downs at dusk; the Pale (WorldKit pale_x, the kit shaders' `pale_x`) a few
##                    tens of metres ahead, Teo small from the back on the road
##   3 the map        MapScreen's own _draw() (a 2000x900 sheet, so the east is blank paper) on a dark table, one lamp
##                    from the upper left
##   4 the bell       scenes/belfry.tscn, the shaft with the way-out doorway lit, the still water below
## Run (from the repo root, through heavyq):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --fixed-fps 30 res://dev/look_title_options.tscn -- <out_dir>
## LOOK_OPTS="3,1" renders only those (in that order). LOOK_DRY=1 builds every option without saving (headless check).
## Writes <out>/opt_<n>.png (+ opt_<n>_bare.png: the same frame without the words) and prints per option
##   LOOKTITLE opt <n> mean_luma <x> bright_share <% px above 0.8> name_contrast <x> cap_px <n> exposure <x> tries <n>
## Luma = Rec.709 on the sRGB 0..1 values (look_title_measure.py). Name px = px of the name's box that the words change
## by > 0.12 luma; ring = 40 px round the tight box of those px. Each option is re-graded (exposure, or the paper's
## value for 3) up to 3 times inside the process until its mean luma is in its range and bright share <= 10 %.

const W := 1280
const H := 720
const CREAM := Color(0.97, 0.95, 0.88)
const INK := Color(0.07, 0.07, 0.09)
## mean luma range per option (BRIEF.md "The four pictures")
const RANGE := {1: Vector2(0.10, 0.20), 2: Vector2(0.25, 0.40), 3: Vector2(0.30, 0.40), 4: Vector2(0.15, 0.25)}
const BRIGHT_MAX := 0.10
const CAP_TARGET := 0.05 # of the frame height (brief: 4.5-5.5 %)
const LINE_CAP := 0.02   # "press any key" cap height (brief: about 2 %)

var out_dir := "/tmp/look_title_options"
var dry := false
var opts: Array = [3, 1, 4, 2]
var words_layer: CanvasLayer
var words: Control
var name_lbl: Label
var rule: ColorRect
var line_lbl: Label
var title_size := 46
var line_size := 18
var cap_ratio := 0.79 # cap px / font size, measured in _calibrate()
var spacing := 10     # title_screen.gd: fv.spacing_glyph = 10 at TITLE_SIZE (scaled with the size, see _make_words)
var scene_root: Node
var cam: Camera3D
var env: Environment
var paper_mod := 0.86 # option 3: the paper's value (the grade knob)
var paper_rect: TextureRect
var log_lines: PackedStringArray = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	dry = OS.get_environment("LOOK_DRY") == "1"
	var o := OS.get_environment("LOOK_OPTS")
	if o != "":
		opts = []
		for s in o.split(",", false):
			opts.append(int(s))
	await get_tree().process_frame
	Save.path = "user://look_title_options_save.json"
	Save.data = Save._fresh()
	for f in ["has_lantern", "saltgrass_lit", "belfry_water_low", "map_hint_seen", "tip_move"]:
		Save.data["flags"][f] = true
	_make_words()
	await _calibrate()
	for n in opts:
		var t0 := Time.get_ticks_msec()
		match n:
			1: await _opt1()
			2: await _opt2()
			3: await _opt3()
			4: await _opt4()
		_log("opt %d wall_s %.1f" % [n, (Time.get_ticks_msec() - t0) / 1000.0])
		await _clear()
	var fa := FileAccess.open(out_dir + "/look_title_options.log", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(log_lines) + "\n")
	print("LOOKTITLE done")
	get_tree().quit()

func _log(s: String) -> void:
	print(s)
	log_lines.append(s)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

# ---------------------------------------------------------------- words (the title's font, read from title_screen.gd)

func _title_font(size: int) -> FontVariation:
	var k: Dictionary = (load("res://scripts/ui/title_screen.gd") as GDScript).get_script_constant_map()
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = float(k.get("TITLE_EMBOLDEN", 0.8))
	fv.spacing_glyph = roundi(spacing * float(size) / float(k.get("TITLE_SIZE", 76)))
	return fv

func _make_words() -> void:
	words_layer = CanvasLayer.new()
	words_layer.layer = 50
	add_child(words_layer)
	words = Control.new()
	words.size = Vector2(W, H)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words_layer.add_child(words)
	name_lbl = Label.new()
	name_lbl.text = "PALE ATLAS"
	words.add_child(name_lbl)
	rule = ColorRect.new()
	rule.size = Vector2(220, 2)
	words.add_child(rule)
	line_lbl = Label.new()
	line_lbl.text = "press any key"
	words.add_child(line_lbl)
	_style_words(CREAM)

func _style_words(col: Color, line_alpha := 0.7) -> void:
	name_lbl.add_theme_font_override("font", _title_font(title_size))
	name_lbl.add_theme_font_size_override("font_size", title_size)
	name_lbl.add_theme_color_override("font_color", col)
	rule.color = Color(col, 0.6)
	var lf := FontVariation.new()
	lf.base_font = ThemeDB.fallback_font
	lf.spacing_glyph = 4
	line_lbl.add_theme_font_override("font", lf)
	line_lbl.add_theme_font_size_override("font_size", line_size)
	line_lbl.add_theme_color_override("font_color", Color(col, line_alpha))
	name_lbl.size = Vector2.ZERO
	line_lbl.size = Vector2.ZERO
	name_lbl.reset_size()
	line_lbl.reset_size()

## Name centred on (cx, cy) (cy = the middle of the caps), the rule 14 px under the caps, the line centred at line_y.
func _place_words(cx: float, cy: float, line_y: float) -> void:
	var ns := name_lbl.get_minimum_size()
	name_lbl.size = ns
	var fnt := name_lbl.get_theme_font("font")
	var asc := fnt.get_ascent(title_size)
	var cap := cap_ratio * title_size
	# the caps sit on the baseline (top + ascent); their middle is baseline - cap / 2
	name_lbl.position = Vector2(roundf(cx - ns.x * 0.5), roundf(cy + cap * 0.5 - asc))
	rule.position = Vector2(roundf(cx - rule.size.x * 0.5), roundf(cy + cap * 0.5 + 14.0))
	var ls := line_lbl.get_minimum_size()
	line_lbl.size = ls
	var lfnt := line_lbl.get_theme_font("font")
	var lcap := cap_ratio * line_size
	line_lbl.position = Vector2(roundf(cx - ls.x * 0.5), roundf(line_y + lcap * 0.5 - lfnt.get_ascent(line_size)))

## The name in white on black: the cap height of this font at this size, so the name lands at 5 % of the frame.
func _calibrate() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(W, H)
	var cl := CanvasLayer.new()
	cl.layer = 40
	add_child(cl)
	cl.add_child(bg)
	_style_words(Color.WHITE)
	_place_words(640, 300, 500)
	await _frames(3)
	var img := get_viewport().get_texture().get_image()
	var measured := -1
	if img != null and not img.is_empty():
		var top := -1
		var bot := -1
		var r := Rect2i(name_lbl.position, name_lbl.size).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		for y in range(r.position.y, r.end.y):
			var hit := false
			for x in range(r.position.x, r.end.x, 2):
				if img.get_pixel(x, y).r > 0.5:
					hit = true
					break
			if hit:
				if top < 0:
					top = y
				bot = y
		if top >= 0:
			measured = bot - top + 1
			cap_ratio = float(measured) / float(title_size)
	title_size = maxi(roundi(CAP_TARGET * H / cap_ratio), 12)
	line_size = maxi(roundi(LINE_CAP * H / cap_ratio), 10)
	_log("LOOKTITLE calibrate cap_px_at_46 %d cap_ratio %.3f -> title_size %d (cap %.1f px = %.1f %%) line_size %d" % [measured, cap_ratio, title_size, cap_ratio * title_size, 100.0 * cap_ratio * title_size / H, line_size])
	cl.queue_free()
	await _frames(1)

# ---------------------------------------------------------------- measuring + the grade loop

static func _luma_data(img: Image) -> PackedFloat32Array:
	var im := img.duplicate() as Image
	im.convert(Image.FORMAT_RGB8)
	var d := im.get_data()
	var n := im.get_width() * im.get_height()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = (0.2126 * d[i * 3] + 0.7152 * d[i * 3 + 1] + 0.0722 * d[i * 3 + 2]) / 255.0
	return out

func _name_hint(w: int, h: int) -> Rect2i:
	var fnt := name_lbl.get_theme_font("font")
	var base := name_lbl.position.y + fnt.get_ascent(title_size)
	var cap := cap_ratio * title_size
	var r := Rect2i(int(name_lbl.position.x) - 16, int(base - cap) - 8, int(name_lbl.size.x) + 32, int(cap) + 14)
	return r.intersection(Rect2i(0, 0, w, h))

func _measure(wimg: Image, bimg: Image) -> Dictionary:
	var w := wimg.get_width()
	var h := wimg.get_height()
	var lw := _luma_data(wimg)
	var s := 0.0
	var bright := 0
	for v in lw:
		s += v
		if v > 0.8:
			bright += 1
	var hint := _name_hint(w, h)
	var ns := 0.0
	var nn := 0
	var x0 := w
	var y0 := h
	var x1 := -1
	var y1 := -1
	for y in range(hint.position.y, hint.end.y):
		for x in range(hint.position.x, hint.end.x):
			var i := y * w + x
			var c := bimg.get_pixel(x, y)
			var lb := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			if absf(lw[i] - lb) > 0.12:
				ns += lw[i]
				nn += 1
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	var rs := 0.0
	var rn := 0
	if nn > 0:
		for y in range(maxi(y0 - 40, 0), mini(y1 + 41, h)):
			for x in range(maxi(x0 - 40, 0), mini(x1 + 41, w)):
				if x >= x0 and x <= x1 and y >= y0 and y <= y1:
					continue
				rs += lw[y * w + x]
				rn += 1
	var name_l := ns / maxf(nn, 1)
	var ring_l := rs / maxf(rn, 1)
	return {"mean": s / lw.size(), "bright": float(bright) / lw.size(), "name": name_l, "ring": ring_l,
		"contrast": absf(name_l - ring_l) if nn > 0 and rn > 0 else -1.0, "cap": y1 - y0 + 1 if nn > 0 else -1,
		"box": [x0, y0, x1, y1]}

## Render with and without the words, measure, re-grade (set_k(k) scales the option's light) up to 3 times.
func _shoot(n: int, set_k: Callable, k0: float, settle := 3) -> void:
	var rg: Vector2 = RANGE[n]
	var k := k0
	var m := {}
	var tries := 0
	var k_used := k0 # the exposure of the last frame shot (k itself is already re-graded for a next try)
	for t in 3:
		tries = t + 1
		set_k.call(k)
		k_used = k
		words.visible = false
		_hide_ui(get_tree().root)
		await _frames(settle)
		_hide_ui(get_tree().root)
		await _frames(1)
		if dry:
			_log("LOOKTITLE opt %d dry ok (scene built, k %.3f)" % [n, k])
			return
		var bare := get_viewport().get_texture().get_image()
		words.visible = true
		await _frames(2)
		var wimg := get_viewport().get_texture().get_image()
		m = _measure(wimg, bare)
		_log("LOOKTITLE try opt %d k %.3f mean_luma %.3f bright_share %.1f name_contrast %.3f" % [n, k, m["mean"], 100.0 * m["bright"], m["contrast"]])
		bare.save_png("%s/opt_%d_bare.png" % [out_dir, n])
		wimg.save_png("%s/opt_%d.png" % [out_dir, n])
		var mid := (rg.x + rg.y) * 0.5
		if m["bright"] > BRIGHT_MAX:
			k *= 0.8
		elif m["mean"] < rg.x or m["mean"] > rg.y:
			k *= clampf(pow(mid / maxf(m["mean"], 0.01), 1.4), 0.5, 2.2)
		else:
			break
	_log("LOOKTITLE opt %d mean_luma %.3f bright_share %.1f name_contrast %.3f cap_px %d exposure %.3f tries %d name_luma %.3f ring_luma %.3f name_box %s" % [n, m.get("mean", -1.0), 100.0 * m.get("bright", -1.0), m.get("contrast", -1.0), m.get("cap", -1), k_used, tries, m.get("name", -1.0), m.get("ring", -1.0), str(m.get("box", []))])

func _clear() -> void:
	if is_instance_valid(scene_root):
		scene_root.queue_free()
	scene_root = null
	cam = null
	env = null
	WorldKit.pale_x = -100000.0
	await _frames(3)

## Every ShaderMaterial under root that has a `pale_x` uniform (the world kit's terrain / surface / foliage / flower
## shaders): the Pale starts at x = px (-100000 = off). Shared materials change once.
func _set_pale(root: Node, px: float) -> int:
	var seen := {}
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = []
		var gi := g as GeometryInstance3D
		if gi.material_override:
			mats.append(gi.material_override)
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var mi := g as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(s))
				mats.append(mi.mesh.surface_get_material(s))
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh.mesh
			for s in mm.get_surface_count():
				mats.append(mm.surface_get_material(s))
		if g is CSGShape3D and g.get("material"):
			mats.append(g.get("material"))
		for m in mats:
			if m is ShaderMaterial and not seen.has(m) and (m as ShaderMaterial).shader:
				seen[m] = true
				for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
					if u["name"] == "pale_x":
						(m as ShaderMaterial).set_shader_parameter("pale_x", px)
	return seen.size()

func _hide_ui(root: Node) -> void:
	for r in [root, get_tree().root]:
		for c in r.find_children("*", "CanvasLayer", true, false):
			if c != words_layer and not is_ancestor_of(c):
				(c as CanvasLayer).visible = false
				# art27a A0 (hold 1 caught the hp bar + the area-name card in opts 2 and 4: the HUD shows itself again
				# after the hide): a hidden layer is also frozen, and _shoot hides again right before each capture
				c.process_mode = Node.PROCESS_MODE_DISABLED
	words_layer.visible = true

func _night_sky(top: Color, horizon: Color, curve := 0.15) -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = top
	sm.sky_horizon_color = horizon
	sm.ground_horizon_color = horizon
	sm.ground_bottom_color = top
	sm.sky_curve = curve
	sm.sun_angle_max = 1.0
	sm.sun_curve = 0.01
	var sk := Sky.new()
	sk.sky_material = sm
	sk.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sk
	env.sky_rotation = Vector3.ZERO
	env.background_energy_multiplier = 1.0

# ---------------------------------------------------------------- 1 the lamp

func _opt1() -> void:
	scene_root = Node3D.new()
	scene_root.name = "Opt1"
	add_child(scene_root)
	var bd: Node3D = TitleBackdrop.build(scene_root)
	bd.set_process(false) # no camera sway, no flicker: one still frame
	WorldKit.pale_x = -100000.0
	await _frames(2)
	var np := _set_pale(bd, -100000.0) # night: no drained ground (it would read as a pale floor)
	env = (bd.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := bd.get_node("Sun") as DirectionalLight3D
	_night_sky(Color(0.018, 0.022, 0.036), Color(0.075, 0.08, 0.095), 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.48)
	env.ambient_light_energy = 0.05
	env.fog_light_color = Color(0.05, 0.055, 0.07)
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 0.8
	sun.light_energy = 0.0
	sun.visible = false
	if bd.get("_hill_mat"):
		(bd.get("_hill_mat") as StandardMaterial3D).albedo_color = Color(0.03, 0.033, 0.04)
		(bd.get("_hill_mat") as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if bd.has_method("set_farland"):
		bd.call("set_farland", 22.0, 45.0, 0.0)
	var ll := bd.get("lamp_light") as OmniLight3D
	if ll:
		ll.light_energy = 2.2
	cam = bd.get("cam") as Camera3D
	cam.fov = 42.0
	cam.position = Vector3(0.6, 1.4, 15.0)
	# the lamp (0, 3.4, 0) at y 66 % of the frame: aim 7.0 deg above it
	var to_lamp := Vector3(0, 3.4, 0) - cam.position
	var el := atan2(to_lamp.y, Vector2(to_lamp.x, to_lamp.z).length())
	var aim_el := el + deg_to_rad(7.0)
	var d := Vector2(to_lamp.x, to_lamp.z).normalized()
	cam.look_at(cam.position + Vector3(d.x, tan(aim_el), d.y))
	cam.current = true
	var lamp_px := cam.unproject_position(Vector3(0, 3.4, 0))
	_log("opt1 pale mats %d lamp_px %d %d" % [np, roundi(lamp_px.x), roundi(lamp_px.y)])
	_style_words(CREAM)
	_place_words(640, 0.40 * H, 0.56 * H)
	var em = bd.get("embers")
	if em is CPUParticles3D:
		(em as CPUParticles3D).preprocess = 3.0 # the plume full in the first frame (it builds over seconds)
		(em as CPUParticles3D).restart()
	await _shoot(1, _set_exp, 1.0, 6)

# ---------------------------------------------------------------- 2 the white edge

func _opt2() -> void:
	WorldKit.pale_x = -100000.0
	scene_root = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(scene_root)
	await _frames(6)
	for nm in ["Arena", "Prologue"]:
		var a := scene_root.get_node_or_null(nm)
		if a:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Node3D).visible = false
		e.process_mode = Node.PROCESS_MODE_DISABLED
	_hide_ui(scene_root)
	var we := scene_root.get_node("WorldEnvironment") as WorldEnvironment
	env = we.environment
	var sun := scene_root.get_node("Sun") as DirectionalLight3D
	# dusk: the sun low behind the camera (light toward -x, 20 deg up), the sky ahead darkening upward
	_night_sky(Color(0.07, 0.085, 0.14), Color(0.46, 0.40, 0.40), 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.72)
	env.ambient_light_energy = 0.22
	env.fog_light_color = Color(0.46, 0.40, 0.40)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	sun.rotation_degrees = Vector3(-20.0, 95.0, 0.0)
	sun.light_color = Color(1.0, 0.70, 0.48)
	sun.light_energy = 1.5
	var np := _set_pale(scene_root, -8.0)
	var pl := scene_root.find_child("Player", true, false)
	if pl == null:
		pl = get_tree().get_first_node_in_group("player")
	if pl:
		pl.set("input_locked", true)
		(pl as Node3D).global_position = Vector3(0.9, 1.0, -21.0)
		var body = pl.get("body")
		if body:
			(body as Node3D).rotation.y = -PI * 0.5 # facing -x (west), into the Pale
	await _frames(4)
	cam = Camera3D.new()
	cam.fov = 50.0
	scene_root.add_child(cam)
	# Teo 17.6 m ahead (<= 12 % of the height), his feet near y 79 %, the horizon near y 60 % (pitch 5.5 deg up); the
	# view turned 6.5 deg north so the waystone and Mirela (x 0..2, z -8..-7) stay out of the frame
	cam.global_position = Vector3(18.5, 3.0, -21.0)
	cam.look_at(Vector3(-30.0, 7.7, -26.5))
	cam.current = true
	var teo_px := [cam.unproject_position(Vector3(0.9, 0.0, -21.0)), cam.unproject_position(Vector3(0.9, 1.75, -21.0))]
	_log("opt2 pale mats %d Teo feet %d %d head %d %d (h %.1f %%) player %s" % [np, roundi(teo_px[0].x), roundi(teo_px[0].y), roundi(teo_px[1].x), roundi(teo_px[1].y), 100.0 * (teo_px[0].y - teo_px[1].y) / H, str(pl.get("global_position")) if pl else "none"])
	_style_words(CREAM)
	_place_words(853, 0.20 * H, 0.20 * H + 62.0)
	await _shoot(2, _set_exp, 1.0, 4)

# ---------------------------------------------------------------- 3 the map

class MapSheet extends MapScreen:
	## MapScreen's drawing without its screen furniture (page title, tabs, quest line + legend): paper over them.
	func _draw() -> void:
		super()
		for r in [Rect2(84, 58, 760, 60), Rect2(TAB_POS - Vector2(12, 34), Vector2(300, 52)), Rect2(84, 578, 520, 80)]:
			draw_rect(r, PAPER)

func _opt3() -> void:
	Save.data["flags"]["saltgrass_lit"] = false # the Downs inked, the Belfry still a pencil outline: an atlas half drawn
	Save.data["flags"]["has_lantern"] = true
	scene_root = CanvasLayer.new()
	scene_root.name = "Opt3"
	(scene_root as CanvasLayer).layer = 10
	add_child(scene_root)
	var table := ColorRect.new()
	table.color = Color(0.040, 0.034, 0.030)
	table.size = Vector2(W, H)
	scene_root.add_child(table)
	var pool := TextureRect.new() # the lamp's warm pool on the table, upper left
	pool.texture = _radial(Color(0.30, 0.22, 0.13, 0.30), Color(0.30, 0.22, 0.13, 0.0), 512)
	pool.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pool.stretch_mode = TextureRect.STRETCH_SCALE
	pool.position = Vector2(-700, -760)
	pool.size = Vector2(1800, 1800)
	scene_root.add_child(pool)
	var sv := SubViewport.new()
	sv.size = Vector2i(2000, 900)
	sv.disable_3d = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_root.add_child(sv)
	var ms := MapSheet.new()
	ms.visible = true
	sv.add_child(ms)
	var sheet := Control.new() # paper + shadow + words turn together
	sheet.size = Vector2(1100, 495)
	sheet.position = Vector2(92, 120)
	sheet.pivot_offset = sheet.size * 0.5
	sheet.rotation = deg_to_rad(-1.5)
	scene_root.add_child(sheet)
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.55)
	shadow.position = Vector2(10, 16)
	shadow.size = sheet.size
	sheet.add_child(shadow)
	paper_rect = TextureRect.new()
	paper_rect.texture = sv.get_texture()
	paper_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper_rect.stretch_mode = TextureRect.STRETCH_SCALE
	paper_rect.size = sheet.size
	sheet.add_child(paper_rect)
	var lamp := TextureRect.new() # one lamp from the upper left: multiply, 1.0 at the lamp -> 0.5 at the far corner
	var lm := CanvasItemMaterial.new()
	lm.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	lamp.material = lm
	lamp.texture = _radial(Color(1, 0.97, 0.9), Color(0.48, 0.46, 0.44), 512)
	lamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lamp.stretch_mode = TextureRect.STRETCH_SCALE
	lamp.position = Vector2(-1100, -1150)
	lamp.size = Vector2(2700, 2700)
	scene_root.add_child(lamp)
	# the words on the blank east of the sheet: the cartouche centre = sheet x 0.795 (MapScreen ends at ~1180 of 2000)
	words.pivot_offset = Vector2.ZERO
	_style_words(INK, 0.6)
	rule.color = Color(INK, 0.6)
	var c_local := Vector2(1100 * 0.795, 495 * 0.43)
	var c := sheet.position + sheet.pivot_offset + (c_local - sheet.pivot_offset).rotated(sheet.rotation)
	_place_words(c.x, c.y, c.y + 64.0)
	for n in [name_lbl, rule, line_lbl]:
		(n as Control).pivot_offset = c - (n as Control).position
		(n as Control).rotation = sheet.rotation
	await _shoot(3, _set_paper, paper_mod, 4)
	for n in [name_lbl, rule, line_lbl]:
		(n as Control).rotation = 0.0
	Save.data["flags"]["saltgrass_lit"] = true

func _radial(c0: Color, c1: Color, sz: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([c0, c1])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = sz
	gt.height = sz
	return gt

# ---------------------------------------------------------------- 4 the bell

func _opt4() -> void:
	WorldKit.pale_x = -100000.0
	scene_root = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	var bel := scene_root.get_node("Belfry")
	bel.set("spawn_enemies", false)
	add_child(scene_root)
	await _frames(6)
	_hide_ui(scene_root)
	var pl := bel.get("player") as Node3D
	if pl:
		pl.set("input_locked", true)
		pl.visible = false
	bel.call("_open_way")
	bel.set("_door_t", 5.0) # past the fade: door_k 1 on the next step
	await _frames(3)
	bel.call("_set_door_k", 1.0)
	var we := scene_root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	env = we.environment if we else null
	if env == null:
		env = get_viewport().world_3d.environment
	# dark stone: the daylight fill down to a third, so the doorway is the one warm light
	if env:
		env.ambient_light_energy *= 0.3
	for dl in scene_root.find_children("*", "DirectionalLight3D", true, false):
		(dl as DirectionalLight3D).light_energy *= 0.25
	cam = Camera3D.new()
	cam.fov = 60.0
	scene_root.add_child(cam)
	cam.global_position = Vector3(-0.6, -12.3, -23.0)
	# yaw so the doorway's centre (6, -11.3, -35) lands at the right third (x 853), pitch level-ish
	var yaw := 0.0
	for i in 6:
		cam.global_rotation = Vector3(deg_to_rad(-2.0), yaw, 0.0)
		var px := cam.unproject_position(Vector3(6.0, -11.3, -35.0)).x
		yaw -= deg_to_rad((px - 853.0) / 1280.0 * 70.0) # +yaw turns left = the door moves right
	cam.current = true
	var door_px := cam.unproject_position(Vector3(6.0, -11.3, -35.0))
	var water_px := cam.unproject_position(Vector3(2.0, -15.6, -29.0))
	_log("opt4 door_k %.2f door_px %d %d water_px %d %d env %s" % [float(bel.get("door_k")), roundi(door_px.x), roundi(door_px.y), roundi(water_px.x), roundi(water_px.y), "yes" if env else "none"])
	_style_words(CREAM)
	_place_words(427, 0.40 * H, 0.40 * H + 62.0)
	await _shoot(4, _set_exp, 1.0, 4)

func _set_exp(k: float) -> void:
	if env:
		env.tonemap_exposure = k

func _set_paper(k: float) -> void:
	if paper_rect:
		paper_rect.modulate = Color(k, k, k)
