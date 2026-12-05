class_name TopRoom
extends Node3D
## art17a (spec 17 PARALLEL A, belfry_top_target.png): the Belfry nave + vestry as a real top-down room while the
## camera is in TOP mode. Made by BelfrySet.dress() (no edit of belfry.gd); reads `player.cam_mode` every frame and
## blends everything below in and out with the camera's 0.6 s blend (`k` 0 -> 1 while the mode is TOP):
## - A1 the dark, quiet frame: every wall, pier and the merged ragged tops get the flat frame tone (top_frame overlay),
##   one unshaded mask at wall-top height hides everything outside the walls, a floor-level apron closes the south
##   side (MAIN does not draw the near wall in TOP), the outside dressing near the south door is hidden; pale
##   thresholds mark the two doors.
## - A2 one pool of light: sun and sky ambient drop, shadowless warm lights down the nave's centre line (+ one in the
##   vestry), the pool painted into floor and water (world-anchored falloff), a small light that keeps Teo readable.
## - A3 calm water from above (glint net and chop eased off) and inlay marks round the braziers and under the satchel.
## Real game: replicant_full/GUIDE.md §7 @ 0:46:30-0:51:00, automata_full/GUIDE.md §1 @ 0:13:30.

const FADE := 0.6
static var FRAME_TONE := Color(0.185, 0.185, 0.195) # art18a A2b: +0.02 (web frame 0.111 -> want 0.12-0.14). Before: looks 11:40/11:46: 0.16 + EDGE 0.45 -> margins 0.107; 0.19 + EDGE 0.25 -> 0.151 but the floor's edge step fell to +0.047
## A2 (tuned on look_toproom frames, see iter_17/side_a.md). Static vars, not consts, so dev/look_toproom.gd can try
## variants in one render; the game never changes them.
static var SUN_TOP := 0.2 # look 12:10 (no top_fill since MAIN P1): 0.35 + gain 1.5 -> centre 0.474; 0.2 + gain 1.8 -> PASS (tr_var_sun20hi18)
static var AMBIENT_TOP := 0.5
const POOL_LIGHTS := [Vector3(0, 6.0, -3.0), Vector3(0, 6.0, -9.0), Vector3(0, 6.0, -15.0), Vector3(11.0, 5.0, -9.0)]
static var POOL_ENERGY := 1.6
const POOL_RANGE := 9.0
const POOL_COLOR := Color(1.0, 0.94, 0.84)
static var POOL_LO := 0.70 # art18a: look 14:50 tr_var_hi22lo70 north edge steps +0.062/+0.066 PASS (0.55: +0.047/+0.051). A2b: 0.45 -> 0.55, the floor at the walls steps >= +0.06 over the frame
static var POOL_HI := 2.3 # art18a look 14:50 (shadow cut): 1.8 -> centre line 0.404/0.495/0.455 (S/M/N); 2.2 -> 0.484/0.570/0.545; 2.5 -> 0.538/0.633/0.604. Was 1.8: painted gain on the centre line (look 12:10 with sun 0.2, tr_var_sun20hi18; 1.5 at sun 0.35 gave 0.474 once MAIN dropped top_fill)
static var POOL_HI_DRY := 1.1 # art19a A2a (with POOL_ENERGY_DRY 1.4: look 18:53) look 18:36 (top2/tr_var_d110lo13wz5_*): drained floor median 0.518/0.522/0.482 (S/M/N), centre line 0.411/0.554/0.531; was 1.0 (0.482/0.490/0.447 at 18:20, top1). Round 18 note: the stone's own gain over POOL_HI (look 11:46 at 1.8: drained centre 0.564, flooded - drained +0.056)
## art19a A2a (spec 19): applied ONLY once the nave has drained (water below the floor): the walk out is 22 m of drained
## nave and its floor read 0.33-0.37 (round-18 frames) against 0.52-0.58 for the same floor band flooded (the clear
## water adds its own light). 1.0 = round 18. Faded in with the water going down (belfry.gd: y 0 -> -0.35 in 2.5 s).
const DRY_Y := -0.35
## art21 P1.5: BelfrySet.surface("floor")'s macro / moss, and the factor on both once the nave has drained.
const FLOOR_MACRO := 0.75
const FLOOR_MOSS := 0.3
static var FLOOR_DRY_K := 0.2 # art22 P3.3 (spec 22 lever): 0.5 -> 0.2, the drained floor keeps 20 % of its macro tone and moss (round 21: 0.5 still read as blotches)
static var POOL_LO_DRY := 1.3 # look 18:36: wedge_ref 0.172 -> 0.219 (with POOL_WZ_DRY), centre / wall S 1.81 M 2.31 N 1.94; art19a A2a: drained factor on POOL_LO (the floor at the walls and the end-wall corners, where MAIN's wedge_ref box lies)
static var POOL_WZ_DRY := 0.3 # = 0.75 m drained (2.5 x 0.3; the same frame as 1.5 x 0.5, top2 d110wz25 == d110lo13wz5): the door corners keep their light; art19a A2a: drained factor on POOL_WZ (the end walls' fall length)
static var AMBIENT_DRY := 1.0 # art19a A2a: drained factor on AMBIENT_TOP (the shadow bands and the door corners are lit by the sky alone)
static var POOL_ENERGY_DRY := 1.4 # look 18:53 (side_a_work/top3/tr_var_e_pe140_*): drained centre line S/M/N 0.479/0.597/0.565 (1.0: 0.411/0.554/0.531), floor median 0.541/0.553/0.514; AMBIENT_DRY 1.25 gave S 0.467 and does not reach the door corners (wedge_ref 0.219 either way). art19a A2a: drained factor on POOL_ENERGY (the lamps over the centre line; the water no longer adds its own light)
static var POOL_WZ := 2.5 # art19a A2b look 18:36 (top2/tr_var_fl_wz25_thrN, flooded): north threshold 0.574 over floor beside 0.412 = +0.162 PASS (1.5: 0.578 over 0.580; 2.0: +0.091); south stays PASS 0.487 over 0.253. Was 1.5: the end walls darken only their last metres, the pool runs down the hall
static var FOLLOW_ENERGY := 1.2
const FOLLOW_UP := 2.6 # over Teo's origin: lights his head and shoulders (what the top camera sees), not only the floor
const FOLLOW_RANGE := 4.5
## A3 calm water at k = 1 (round 16: glint 0.42 / lo 0.89, chop 0.45)
static var THRESHOLD_A := 0.40 # art18a A2c: lit slab, median 0.42-0.60 and >= floor beside + 0.12. Round 17: 0.16 # the south door threshold's alpha at k = 1 (look 11:46: ~0 over the floor inside it: the end walls' pool falloff)
static var THRESHOLD_N := 0.50 # art18a A2c (round 17: 0.16) # the north gate's (look 11:46: -0.30 under the floor inside it)
static var WATERLINE_TOP := 0.07 # the pale waterline's alpha in TOP (0.3 outside): it drew > 0.32 in the frame band (look 11:46)
static var WATER_GLINT_TOP := 0.12
static var WATER_CHOP_TOP := 0.2
static var WATER_SPEC_TOP := 0.35
## A1: the hole in the outside mask = nave + vestry + stair passage (outer wall faces), x0, z0, x1, z1
const HOLES := [[-8.6, -20.6, 8.6, 2.6], [8.0, -12.6, 14.6, -5.4], [-2.1, -24.6, 2.1, -20.0]]
const MASK_Y := 3.95
const MASK_R := 60.0
const APRON := [-9.0, 2.0, 15.0, 9.0] # x0, z0, x1, z1 at floor level, south of the nave
const APRON_Y := 0.57
## doors: centre x, z, half x, half z
const THRESHOLDS := [[0.0, 1.6, 2.0, 0.4], [0.0, -19.6, 1.5, 0.4]]

## tests / look renders: >= 0 pins k
static var forced := -1.0

var belfry: Node3D
var k := 0.0
var frame_mat: ShaderMaterial
var walls: Array[GeometryInstance3D] = []
var mask: MeshInstance3D
var apron: MeshInstance3D
var marks: Array[MeshInstance3D] = []
var _thr: Array[MeshInstance3D] = []
var hide_outside: Array[Node3D] = []
var pools: Array[OmniLight3D] = []
var follow: OmniLight3D
var _sun: DirectionalLight3D
var _env: Environment
var _sun_base := -1.0
var _amb_base := -1.0
var _sun_set := -1.0
var _amb_set := -1.0
var _applied := -1.0
var _dry := -1.0 # art19a A2a: 0 flooded .. 1 drained (from the water's height), last value sent
var _wl_base := -1.0
var _floor_mat: ShaderMaterial
## art18a A2a: what stops casting while the room is in TOP (walls, piers, wall tops in Masonry, the faded south wall)
## -> its own cast_shadow setting, handed back when the room ends. Teo, enemies, braziers and the altar keep theirs.
var _shadow_off := {}
var _shadows_cut := false

static var _frame_shader: Shader = preload("res://shaders/top_frame.gdshader")
static var _mark_shader: Shader = preload("res://shaders/top_mark.gdshader")
static var _solid_shader: Shader = preload("res://shaders/top_frame_solid.gdshader")
var solid_mat: ShaderMaterial # k == 1: the walls' material_override (one draw each), see _apply
var _orig_override := {} # wall -> its own material_override (null for the CSG boxes)

func setup(b: Node3D, outside: Array[Node3D]) -> void:
	belfry = b
	hide_outside = outside
	name = "TopRoom"
	frame_mat = ShaderMaterial.new()
	frame_mat.shader = _frame_shader
	frame_mat.set_shader_parameter("tone", Vector3(FRAME_TONE.r, FRAME_TONE.g, FRAME_TONE.b))
	frame_mat.render_priority = 2
	solid_mat = ShaderMaterial.new()
	solid_mat.shader = _solid_shader
	solid_mat.set_shader_parameter("tone", Vector3(FRAME_TONE.r, FRAME_TONE.g, FRAME_TONE.b))
	_floor_mat = BelfrySet.surface("floor") as ShaderMaterial
	_collect_walls()
	_collect_shadow_off()
	mask = _mesh("OutsideMask", _mask_mesh(), frame_mat)
	apron = _mesh("SouthApron", _quad(APRON[0], APRON[1], APRON[2], APRON[3], APRON_Y), frame_mat)
	for t in THRESHOLDS:
		var mi := _mark(Vector3(t[0], APRON_Y - 0.005, t[1]), Vector2(t[2], t[3]), 0, Color(0.93, 0.9, 0.82), THRESHOLD_A if _thr.is_empty() else THRESHOLD_N, 0.3)
		mi.name = "Threshold"
		_thr.append(mi)
	for p in belfry.get("BRAZIERS"):
		var bp: Vector3 = p
		_mark(Vector3(bp.x, APRON_Y - 0.004, bp.z), Vector2(1.6, 1.6), 1, Color(0.05, 0.06, 0.07), 0.45, 0.0).name = "BrazierRing"
	var sp: Vector3 = belfry.get("SATCHEL_POS")
	_mark(Vector3(sp.x, APRON_Y - 0.004, sp.z), Vector2(0.6, 0.6), 0, Color(0.05, 0.06, 0.07), 0.3, 0.06).name = "SatchelInlay"
	for i in POOL_LIGHTS.size():
		var l := OmniLight3D.new()
		l.name = "Pool%d" % i
		l.position = POOL_LIGHTS[i]
		l.omni_range = POOL_RANGE if i < 3 else 6.0
		l.omni_attenuation = 1.2
		l.light_color = POOL_COLOR
		l.light_energy = 0.0
		l.light_specular = 0.15 # a soft sheen on the water, not a white web
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		pools.append(l)
	follow = OmniLight3D.new()
	follow.name = "TeoLight"
	follow.omni_range = FOLLOW_RANGE
	follow.light_color = Color(0.95, 0.93, 0.9)
	follow.light_energy = 0.0
	follow.light_specular = 0.0
	follow.shadow_enabled = false
	follow.visible = false
	add_child(follow)
	_apply(0.0)

func _collect_walls() -> void:
	for c in belfry.get_children():
		var b := c as CSGBox3D
		if b == null or b.size.y < 2.9 or minf(b.size.x, b.size.z) > 0.7:
			continue
		if String(b.name).begins_with("SouthWall"): # MAIN draws no near wall in TOP (P1c): no frame on it either
			continue
		walls.append(b)
		_orig_override[b] = b.material_override
	var set_root := belfry.get_node_or_null("BelfrySet")
	if set_root:
		for c in set_root.get_children():
			if c is MeshInstance3D and (c.name == &"Masonry" or String(c.name).begins_with("NavePier")):
				walls.append(c)

func _collect_shadow_off() -> void:
	for w in walls:
		_shadow_off[w] = w.cast_shadow
	for c in belfry.get_children():
		var b := c as CSGBox3D
		if b != null and String(b.name).begins_with("SouthWall"):
			_shadow_off[b] = b.cast_shadow

## A2a: shadows of the hidden walls off from half way into the blend, back at the same point on the way out.
func _cut_shadows(on: bool) -> void:
	if on == _shadows_cut:
		return
	_shadows_cut = on
	for g in _shadow_off.keys():
		if is_instance_valid(g):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else _shadow_off[g]

func _mesh(n: String, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _mark(pos: Vector3, half: Vector2, shape: int, c: Color, strength: float, soft: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = _mark_shader
	m.set_shader_parameter("col", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("half_size", half)
	m.set_shader_parameter("soft", soft)
	m.set_shader_parameter("ring_w", 0.12)
	m.render_priority = 1
	var e := half.x + soft + 0.05
	var f := half.y + soft + 0.05
	var mi := _mesh("Mark", _quad(-e, -f, e, f, 0.0), m)
	mi.position = pos
	marks.append(mi)
	return mi

static func _quad(x0: float, z0: float, x1: float, z1: float, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		st.add_vertex(v)
	return st.commit()

## Everything from -MASK_R to +MASK_R on x and z at wall-top height, minus the union of HOLES: split the plane at
## every hole edge and keep the cells whose centre lies in no hole (exact, a few dozen quads).
static func _mask_mesh() -> ArrayMesh:
	var xs := [-MASK_R, MASK_R]
	var zs := [-MASK_R, MASK_R]
	for h in HOLES:
		xs.append_array([h[0], h[2]])
		zs.append_array([h[1], h[3]])
	xs.sort()
	zs.sort()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0: float = xs[i]
			var x1: float = xs[i + 1]
			var z0: float = zs[j]
			var z1: float = zs[j + 1]
			if x1 - x0 < 0.001 or z1 - z0 < 0.001:
				continue
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			var inside := false
			for h in HOLES:
				if cx > h[0] and cx < h[2] and cz > h[1] and cz < h[3]:
					inside = true
			if inside:
				continue
			for v in [Vector3(x0, MASK_Y, z0), Vector3(x1, MASK_Y, z0), Vector3(x1, MASK_Y, z1), Vector3(x0, MASK_Y, z0), Vector3(x1, MASK_Y, z1), Vector3(x0, MASK_Y, z1)]:
				st.add_vertex(v)
	return st.commit()

func _process(delta: float) -> void:
	if belfry == null:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var want := 0.0
	if p != null and int(p.get("cam_mode")) == CameraZone.Mode.TOP:
		want = 1.0
	if forced >= 0.0:
		k = forced
	else:
		k = move_toward(k, want, delta / FADE)
	if follow and p:
		follow.global_position = p.global_position + Vector3(0, FOLLOW_UP, 0)
	var water := belfry.get("water") as Node3D
	if water: # the marks lie on the surface: on the flood, on the stone once it has drained
		var my := maxf(water.position.y, 0.0) + 0.015
		for m in marks:
			m.position.y = my
	var d := dry_k()
	if absf(d - _dry) > 0.001: # art19a A2a: the drained floor's own gain follows the water down
		_dry = d
		_applied = -1.0
	_apply(k)
	# belfry.gd fades a pier that hides Teo from the TOP camera (CamFade, through the pier's own material): the frame
	# tone would draw it opaque again, so a pier loses the overlay while it is faded.
	if k > 0.001:
		for w in walls:
			if w is MeshInstance3D and is_instance_valid(w) and w.is_in_group("nave_pier"):
				var ov: Material = null if CamFade.current(w) >= 0.02 else frame_mat
				if w.material_overlay != ov:
					w.material_overlay = ov

## art19a A2a: 0 while the nave is flooded, 1 once the water is down (DRY_Y), in between during the 2.5 s drain.
func dry_k() -> float:
	var water := belfry.get("water") as Node3D if belfry else null
	return clampf(water.position.y / DRY_Y, 0.0, 1.0) if water else 0.0

## Re-send every value on the next frame (dev/look_toproom.gd after changing a tuning static).
func retune() -> void:
	_applied = -1.0

func _apply(v: float) -> void:
	_lights(v)
	if absf(v - _applied) < 0.0005:
		return
	_applied = v
	var on := v > 0.001
	_cut_shadows(v >= 0.5)
	frame_mat.set_shader_parameter("k", v)
	frame_mat.set_shader_parameter("tone", Vector3(FRAME_TONE.r, FRAME_TONE.g, FRAME_TONE.b))
	solid_mat.set_shader_parameter("tone", Vector3(FRAME_TONE.r, FRAME_TONE.g, FRAME_TONE.b))
	# Blend done: on the CSG wall boxes the opaque tone replaces the material (one draw, no second pass). cam_fade
	# fades CSG boxes through their `material`, never their override, so the two do not fight. Masonry and the piers
	# keep the overlay (cam_fade swaps THEIR material_override).
	var full := v >= 0.999
	for w in walls:
		if is_instance_valid(w):
			var csg := w is CSGShape3D
			w.material_overlay = frame_mat if on and not (full and csg) else null
			if csg:
				w.material_override = solid_mat if full else _orig_override.get(w)
	mask.visible = on
	apron.visible = on
	for m in marks:
		m.visible = on
		(m.material_override as ShaderMaterial).set_shader_parameter("k", v)
	for i in _thr.size():
		(_thr[i].material_override as ShaderMaterial).set_shader_parameter("strength", THRESHOLD_A if i == 0 else THRESHOLD_N)
	for n in hide_outside:
		if is_instance_valid(n):
			n.visible = v < 0.5
	for l in pools:
		l.visible = on
		l.light_energy = POOL_ENERGY * lerpf(1.0, POOL_ENERGY_DRY, maxf(_dry, 0.0)) * v
	follow.visible = on
	follow.light_energy = FOLLOW_ENERGY * v
	if _floor_mat:
		_floor_mat.set_shader_parameter("pool_k", v)
		_floor_mat.set_shader_parameter("pool_lo", POOL_LO * lerpf(1.0, POOL_LO_DRY, maxf(_dry, 0.0)))
		_floor_mat.set_shader_parameter("pool_hi", lerpf(1.0, POOL_HI * lerpf(1.0, POOL_HI_DRY, maxf(_dry, 0.0)), v))
		_floor_mat.set_shader_parameter("pool_wz", POOL_WZ * lerpf(1.0, POOL_WZ_DRY, maxf(_dry, 0.0)))
		# art21 P1.5: the big dark blotches on the drained nave floor are the flagstones' macro tone (0.75: x0.25..1.75
		# at ~3 m) and moss (0.3), set in round 15 so the stones read through the water: halved once it has drained.
		_floor_mat.set_shader_parameter("macro", FLOOR_MACRO * lerpf(1.0, FLOOR_DRY_K, maxf(_dry, 0.0)))
		_floor_mat.set_shader_parameter("moss", FLOOR_MOSS * lerpf(1.0, FLOOR_DRY_K, maxf(_dry, 0.0)))
	var water := belfry.get("water") as MeshInstance3D
	if water and water.material_override is ShaderMaterial:
		var wm := water.material_override as ShaderMaterial
		wm.set_shader_parameter("pool_k", v)
		wm.set_shader_parameter("pool_lo", POOL_LO)
		wm.set_shader_parameter("pool_hi", lerpf(1.0, POOL_HI, v))
		wm.set_shader_parameter("pool_wz", POOL_WZ)
		wm.set_shader_parameter("pool_spec", WATER_SPEC_TOP)
		wm.set_shader_parameter("glint", lerpf(BelfrySet.NAVE_GLINT, WATER_GLINT_TOP, v))
		wm.set_shader_parameter("chop", lerpf(BelfrySet.NAVE_CHOP, WATER_CHOP_TOP, v))
		var wl := water.get_node_or_null("Waterline") as MeshInstance3D
		if wl and wl.material_override is StandardMaterial3D:
			var lm := wl.material_override as StandardMaterial3D
			if _wl_base < 0.0:
				_wl_base = lm.albedo_color.a
			lm.albedo_color.a = lerpf(_wl_base, WATERLINE_TOP, v)

## The sun and the sky ambient belong to belfry.gd / BelfrySet._light / boss_light: while the room is off (k == 0)
## their current values are the base; in TOP they are scaled from that base, and handed back unchanged at k == 0.
func _lights(v: float) -> void:
	var scene := belfry.get_parent()
	if _sun == null and scene:
		_sun = scene.get_node_or_null("Sun") as DirectionalLight3D
	if _env == null and scene:
		var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we:
			_env = we.environment
	if _sun:
		if _sun_base < 0.0 or absf(_sun.light_energy - _sun_set) > 0.0001: # set by someone else: that is the base now
			_sun_base = _sun.light_energy
		_sun.light_energy = _sun_base * lerpf(1.0, SUN_TOP, v)
		_sun_set = _sun.light_energy
	if _env:
		if _amb_base < 0.0 or absf(_env.ambient_light_energy - _amb_set) > 0.0001:
			_amb_base = _env.ambient_light_energy
		_env.ambient_light_energy = _amb_base * lerpf(1.0, AMBIENT_TOP * lerpf(1.0, AMBIENT_DRY, maxf(_dry, 0.0)), v)
		_amb_set = _env.ambient_light_energy
