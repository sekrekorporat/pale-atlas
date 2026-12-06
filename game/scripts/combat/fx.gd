## Small shared game-feel helpers: hit-stop, floating damage numbers, puffs.
class_name Fx
extends RefCounted

static var _stop_token := 0

## art24 P-1: game-time gates (Teo's "one hurt hit-stop per 0.5 s") count PHYSICS FRAMES instead of wall milliseconds
## when the game runs on a fixed frame step: headless runs (--fixed-fps 60, every test) or a test that sets this true.
## A wall-clock gate made boss_pace_test give 18/18/27 and 24/38/38 on the same commit minutes apart (a loaded machine
## does 60 simulated frames in more or less than a real second, so a second hurt did or did not get its stop). The
## browser and the native game keep real time. (hit_stop's own timer is unscaled process time, which --fixed-fps
## already advances by exactly 1/60 per frame: it was never the noise.)
static var frame_clock := false

static func uses_frame_clock() -> bool:
	return frame_clock or DisplayServer.get_name() == "headless"

## Milliseconds for game-time gates: physics frames x 1000 / ticks per second on the frame clock, else wall time.
static func game_ms() -> int:
	if uses_frame_clock():
		return int(Engine.get_physics_frames() * 1000 / maxi(1, Engine.physics_ticks_per_second))
	return Time.get_ticks_msec()

## Freeze the game for `ms` unscaled milliseconds (hit-stop). A newer call takes over from an older one.
## Uses a token, not the wall clock, so it also behaves under --fixed-fps (headless tests).
static func hit_stop(tree: SceneTree, ms := 60, scale := 0.05) -> void:
	_stop_token += 1
	var mine := _stop_token
	Engine.time_scale = scale
	await tree.create_timer(ms / 1000.0, true, false, true).timeout
	if mine == _stop_token:
		Engine.time_scale = 1.0

## art18 P1g: names of feedback parts that are made but hidden ("spark", "number", "trail", "marks"), so a look scene
## can take with/without pairs at the same moment (timing and RNG stay the same).
static var debug_hide: Array = []
## art18 P1g: true = sparks hold their pose (their real-time tweens pause) and the combat marks stop ageing.
static var frozen := false
const SPARK_GROUP := "fx_spark"
const LAMP := Color(1.0, 0.72, 0.36)
const CHALK := Color(0.97, 0.95, 0.88)
const INK := Color(0.07, 0.07, 0.09)

## Damage number. art18 P1b: handed to the HUD's CombatMarks layer (2D, beside the target, the same pixels from every
## camera); without a HUD (tests) it falls back to the old floating Label3D.
static func number(parent: Node, pos: Vector3, amount: float, color := Color(1, 1, 1)) -> void:
	if parent != null and parent.is_inside_tree():
		var layer := parent.get_tree().get_first_node_in_group("combat_marks")
		if layer != null and layer.has_method("add_number"):
			layer.add_number(pos, amount, color)
			return
	text(parent, pos, str(int(round(amount))), color)

static var _spark_mat: ShaderMaterial
static var _disc_mat: StandardMaterial3D

## art27 M2.1 (spec 27 MAIN, "a hit that lands"): the burst's timing is tunable; defaults = the shipped take.
## spark_life = how long the streaks travel (s), spark_fade_from = alpha 1 until then, 0 at spark_life; spark_fall =
## metres the streak ends drop over the life; spark_count multiplies the 8 / 14 streaks and 5 / 8 flecks; disc_life =
## how long the white disc shows.
## art27 M2 pick T4 (round 26 = FEEL_T0: life 8/60, fade from 5/60, no fall, count 1.0, disc 2/60)
static var spark_life := 18.0 / 60.0
static var spark_fade_from := 10.0 / 60.0
static var spark_fall := 0.5
static var spark_count := 1.5
static var disc_life := 3.0 / 60.0

## The takes of spec 27 M2.2 (T0 = the game before round 27). Keys not named in a take keep T0's value.
const FEEL_T0 := {"stop": {"light": 55, "finisher": 80, "heavy": 100, "kill": 35}, "knock_scale": 1.0,
	"shake": {"light": 0.18, "strong": 0.35}, "flinch_time": 0.12, "flinch_lean": 0.25,
	"spark_life": 8.0 / 60.0, "spark_fade_from": 5.0 / 60.0, "spark_fall": 0.0, "spark_count": 1.0, "disc_life": 2.0 / 60.0}
const FEEL_T1 := {"stop": {"light": 30, "finisher": 50, "heavy": 65, "kill": 20}}
const FEEL_T2 := {"flinch_time": 0.30, "flinch_lean": 0.50, "knock_scale": 1.5}
const FEEL_T3 := {"spark_life": 18.0 / 60.0, "spark_fade_from": 10.0 / 60.0, "spark_fall": 0.5, "spark_count": 1.5, "disc_life": 3.0 / 60.0}
const FEEL_T4_EXTRA := {"shake": {"light": 0.10, "strong": 0.35}}

## Every take as one Dictionary (T4 = T1 + T2 + T3 + a lighter shake on a light cut; T5 from PA_FEEL_T5 JSON, dev only).
static func feel_table(take: String) -> Dictionary:
	var t := FEEL_T0.duplicate(true)
	var parts: Array = []
	match take:
		"T1": parts = [FEEL_T1]
		"T2": parts = [FEEL_T2]
		"T3": parts = [FEEL_T3]
		"T4": parts = [FEEL_T1, FEEL_T2, FEEL_T3, FEEL_T4_EXTRA]
		"T5":
			var j = JSON.parse_string(OS.get_environment("PA_FEEL_T5"))
			parts = [FEEL_T1, FEEL_T2, FEEL_T3, FEEL_T4_EXTRA, j if j is Dictionary else {}]
	for part in parts:
		for k in part:
			t[k] = part[k]
	return t

## Set a whole take on Player, Enemy and Fx (the look script, the feel rig and the game share it).
static func apply_feel(take: String) -> void:
	var t := feel_table(take)
	Player.hit_stop_table = (t["stop"] as Dictionary).duplicate()
	Player.knock_scale = float(t["knock_scale"])
	Player.hit_shake = (t["shake"] as Dictionary).duplicate()
	Enemy.flinch_time = float(t["flinch_time"])
	Enemy.flinch_lean = float(t["flinch_lean"])
	spark_life = float(t["spark_life"])
	spark_fade_from = float(t["spark_fade_from"])
	spark_fall = float(t["spark_fall"])
	spark_count = float(t["spark_count"])
	disc_life = float(t["disc_life"])

## Live bursts whose streaks still show (alpha > 0.02), for the look takes and the rig.
static func live_sparks(tree: SceneTree) -> int:
	var n := 0
	for b in tree.get_nodes_in_group(SPARK_GROUP):
		var mi := (b as Node).get_node_or_null("Spark") as MeshInstance3D
		if mi and (b as Node3D).visible and mi.material_override:
			var a = mi.material_override.get_shader_parameter("alpha")
			if a == null or float(a) > 0.02: # null = not tweened yet: the shader's default 1.0
				n += 1
	return n

## art18 P1a: the burst where blade meets body. pos = contact point, dir = Teo -> enemy (flat). kind 0 = light
## (8 cream streaks 0.5-0.75 m, 5 ink flecks, white disc 0.45 m; sized on look_hit 14:57), kind 1 = finisher / heavy (14 amber streaks x1.25,
## 8 flecks, disc 0.45 m). Full length in the first frame, 0.15 m out from the contact; they travel 0.9-1.3 m in 8
## frames (0.13 s), alpha 1 for 5 frames then 0; the disc shows for 2 frames. Plays in REAL time, so the hit-stop
## frame shows the burst. Unshaded, no fog, no shadows; 2 draw calls (streaks + flecks in one mesh, the disc).
static func spark(parent: Node, pos: Vector3, dir: Vector3, kind: int = 0) -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var heavy := kind == 1
	var d := Vector3(dir.x, 0.0, dir.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	var axis := (-d * 0.6 + Vector3.UP * 0.5).normalized()
	var side := axis.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up2 := side.cross(axis).normalized()
	var n_streak := int(round((14 if heavy else 8) * spark_count))
	var n_fleck := int(round((8 if heavy else 5) * spark_count))
	var col := LAMP if heavy else CHALK
	var lscale := 1.25 if heavy else 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n_streak + n_fleck:
		var fleck := i >= n_streak
		# a direction inside +-55 deg round the axis
		var a := randf() * TAU
		var off := deg_to_rad(randf_range(12.0, 65.0))
		var v := (axis * cos(off) + (side * cos(a) + up2 * sin(a)) * sin(off)).normalized()
		var travel := randf_range(0.9, 1.3) * (1.2 if fleck else 1.0)
		var r0 := 0.15
		var c := INK if fleck else col
		if fleck:
			var sz := 0.07
			var p0 := v * (r0 + 0.05)
			_spark_cube(st, p0, sz, v, travel, c)
		else:
			var ln := randf_range(0.5, 0.75) * lscale
			_spark_ribbon(st, v * r0, v * (r0 + ln), 0.05 * lscale, v, travel, c)
	var mi := MeshInstance3D.new()
	mi.name = "Spark"
	mi.mesh = st.commit()
	if _spark_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
uniform float travel_t = 0.0;
uniform float alpha = 1.0;
uniform float fall = 0.0;
void vertex() { VERTEX += NORMAL * UV.x * travel_t; VERTEX.y -= fall * travel_t * travel_t; }
void fragment() { ALBEDO = COLOR.rgb; ALPHA = alpha; }
"""
		_spark_mat = ShaderMaterial.new()
		_spark_mat.shader = sh
	var mat := _spark_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter("fall", spark_fall)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	var root := Node3D.new()
	root.name = "SparkBurst"
	root.add_to_group(SPARK_GROUP)
	root.top_level = true
	parent.add_child(root)
	root.global_position = pos
	root.add_child(mi)
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.6 if heavy else 0.45)
	if _disc_mat == null:
		_disc_mat = StandardMaterial3D.new()
		_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_disc_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_disc_mat.disable_fog = true
		_disc_mat.albedo_texture = _disc_tex()
		_disc_mat.albedo_color = Color(1, 1, 0.97)
	q.material = _disc_mat
	disc.mesh = q
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	root.visible = not debug_hide.has("spark")
	var t := root.create_tween()
	t.set_ignore_time_scale(true)
	t.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	var life := maxf(spark_life, 1.0 / 60.0)
	var fade_from := clampf(spark_fade_from, 0.0, life - 0.5 / 60.0)
	t.tween_method(func(x: float): mat.set_shader_parameter("travel_t", x), 0.0, 1.0, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_method(func(x: float): mat.set_shader_parameter("alpha", x), 1.0, 0.0, life - fade_from).set_delay(fade_from)
	t.parallel().tween_callback(func(): disc.visible = false).set_delay(disc_life)
	t.tween_interval(0.07)
	t.tween_callback(root.queue_free)
	root.set_meta("tween", t)
	return root

## Pause or resume every live burst (look scenes take several frames of one moment).
static func freeze(tree: SceneTree, on: bool) -> void:
	frozen = on
	for n in tree.get_nodes_in_group(SPARK_GROUP):
		var t = n.get_meta("tween", null)
		if t is Tween and t.is_valid():
			if on:
				t.pause()
			else:
				t.play()

static func show_part(tree: SceneTree, part: String, on: bool) -> void:
	if on:
		debug_hide.erase(part)
	elif not debug_hide.has(part):
		debug_hide.append(part)
	if part == "spark":
		for n in tree.get_nodes_in_group(SPARK_GROUP):
			(n as Node3D).visible = on

static var _disc_texture: ImageTexture
static func _disc_tex() -> ImageTexture:
	if _disc_texture == null:
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
				im.set_pixel(x, y, Color(1, 1, 1, 1.0 if r <= 1.0 else 0.0))
		_disc_texture = ImageTexture.create_from_image(im)
	return _disc_texture

## Two crossed quads from a to b (width w); every vertex carries the travel direction in NORMAL and the distance in UV.x.
static func _spark_ribbon(st: SurfaceTool, a: Vector3, b: Vector3, w: float, v: Vector3, travel: float, c: Color) -> void:
	var ax := (b - a).normalized()
	var p1 := ax.cross(Vector3.UP)
	if p1.length() < 0.01:
		p1 = ax.cross(Vector3.RIGHT)
	p1 = p1.normalized() * w * 0.5
	var p2 := ax.cross(p1).normalized() * w * 0.5
	for p in [p1, p2]:
		var q := [a - p, a + p, b + p, b - p]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(v)
			st.set_uv(Vector2(travel, 0))
			st.add_vertex(q[idx])

static func _spark_cube(st: SurfaceTool, ctr: Vector3, sz: float, v: Vector3, travel: float, c: Color) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h)],
		[Vector3(h, -h, -h), Vector3(-h, -h, -h), Vector3(-h, h, -h), Vector3(h, h, -h)],
		[Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, h, -h), Vector3(-h, h, -h)],
		[Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, -h, h), Vector3(-h, -h, h)],
		[Vector3(h, -h, h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(h, h, h)],
		[Vector3(-h, -h, -h), Vector3(-h, -h, h), Vector3(-h, h, h), Vector3(-h, h, -h)],
	]
	for f in faces:
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(v)
			st.set_uv(Vector2(travel, 0))
			st.add_vertex(ctr + f[idx])

## Floating word or number that rises and fades.
static func text(parent: Node, pos: Vector3, s: String, color := Color(1, 1, 1)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.process_mode = Node.PROCESS_MODE_ALWAYS # QA17-01: keeps its own tween honest; CombatMarks hides numbers in pause
	l.text = s
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.1, 0.12, 0.9)
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
	var t := l.create_tween()
	t.tween_property(l, "global_position", l.global_position + Vector3(0, 1.2, 0), 0.7)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	t.tween_callback(l.queue_free)

## A quick expanding sphere flash (hit sparks / cuts / deaths) without particles.
static func puff(parent: Node, pos: Vector3, color: Color, size := 0.6, time := 0.25) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 12
	s.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	s.material = mat
	m.mesh = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = pos
	m.scale = Vector3.ONE * size * 0.3
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * size, time)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, time)
	t.tween_callback(m.queue_free)

static func unshaded(color: Color, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	mat.roughness = 0.9
	return mat


## Chalk shards: small flat boxes thrown outward that tumble and fade (enemy deaths).
static func shards(parent: Node, pos: Vector3, color: Color, count := 7) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	for i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.08, 0.2), 0.03, randf_range(0.12, 0.3))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.material = mat
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.global_position = pos
		var a := randf() * TAU
		var dest := pos + Vector3(cos(a), randf_range(0.3, 1.2), sin(a)) * randf_range(0.8, 1.8)
		dest.y = maxf(dest.y, 0.05)
		var t := mi.create_tween().set_parallel(true)
		t.tween_property(mi, "global_position", dest, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(mi, "rotation", Vector3(randf() * 6, randf() * 6, randf() * 6), 0.45)
		t.tween_property(mat, "albedo_color:a", 0.0, 0.4).set_delay(0.35)
		t.chain().tween_callback(mi.queue_free)
