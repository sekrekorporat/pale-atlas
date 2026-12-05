class_name BelfrySet
extends RefCounted
## The Drowned Belfry's set (parallel sprint, World B), on World A's kit. belfry.gd still builds the play space
## (CSG boxes = the colliders the puzzle, the gate and the collapse rely on); this class gives every box its
## stone / flagstone / timber surface (`surface()`), the flood its water shader (`water()`), casts the bells
## (`bell_mesh()`), and `dress()` adds what makes it a ruin: ragged wall tops, wall piers, rubble, the altar,
## the vestry's table and shelves, candles, the tower's broken corners, the wet ground outside, sky and haze.

const WATER := preload("res://shaders/world_water.gdshader")
const PUDDLE := preload("res://shaders/puddle.gdshader")

## kind: "wall", "floor" (flagstones), "deck" (the bell chamber's timber floor), "wood". `deep` = the shaft below.
static func surface(kind: String, deep := false) -> Material:
	WorldKit.pale_x = -100000.0
	match kind:
		"floor":
			if deep:
				return WorldKit.surface("cobble", 0.4, Color(0.42, 0.46, 0.5), {"grime": 0.0, "moss": 0.5, "macro": 0.35})
			# art15 P2.2: deeper relief + more macro variation, so the flagstones read through the clear water
			return WorldKit.surface("cobble", 0.4, Color(0.56, 0.59, 0.63), {"grime": 0.0, "moss": 0.3, "macro": 0.75, "normal": 3.0})
		"deck":
			return WorldKit.surface("planks", 0.3, Color(0.62, 0.6, 0.58), {"grime": 0.0, "macro": 0.35, "moss": 0.12})
		"wood":
			return WorldKit.surface("beam", 0.6, Color(0.98, 0.86, 0.72), {"grime": 0.0, "macro": 0.3})
	if deep:
		return WorldKit.surface("stone", 0.45, Color(0.5, 0.54, 0.6), {"grime": 0.0, "moss": 0.55, "macro": 0.35})
	# The tide mark: the walls are dark and green up to where the flood stood.
	return WorldKit.surface("stone", 0.5, Color(0.7, 0.72, 0.76), {"grime": 0.62, "grime_height": 1.5, "moss": 0.5, "macro": 0.3})

static func water(deep := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	if deep:
		m.set_shader_parameter("shallow", Vector3(0.2, 0.28, 0.3))
		m.set_shader_parameter("deep", Vector3(0.05, 0.08, 0.1))
		m.set_shader_parameter("clarity", 0.88)
		m.set_shader_parameter("ripple", 0.3)
	else:
		# art15 P2.2 (belfry_notes.png 2): clear shallow water over the nave's flagstones: straight-down alpha
		# 0.62 -> 0.40 and scum 0.5 -> 0.2, so the joints read through it from the top-down camera.
		m.set_shader_parameter("clarity", NAVE_CLARITY)
		m.set_shader_parameter("scum", NAVE_SCUM)
		m.set_shader_parameter("chop", NAVE_CHOP)
	return m

## art15 look3 (native hud_belfry): clarity 0.32 gave open-water luma sd 0.033/0.036 (want >= 0.045, mean 0.39/0.42):
## 0.25 + chop 0.32 -> sd 0.037/0.041; 0.18 + chop 0.45 (glints from the TOP fill's specular) -> sd 0.043/0.047, mean 0.41/0.45.
const NAVE_CHOP := 0.45
const NAVE_CLARITY := 0.18
const NAVE_SCUM := 0.15

static func bronze() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.4, 0.27)
	m.metallic = 0.75
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## A bell turned from a profile, mouth down, centred like the old placeholder (height 1.4 x radius).
static func bell_mesh(radius: float) -> ArrayMesh:
	var prof := [Vector2(1.0, -0.7), Vector2(0.98, -0.62), Vector2(0.84, -0.5), Vector2(0.7, -0.3), Vector2(0.61, -0.02),
		Vector2(0.57, 0.3), Vector2(0.52, 0.5), Vector2(0.4, 0.62), Vector2(0.2, 0.68), Vector2(0.0, 0.7)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	for i in prof.size() - 1:
		for j in segs:
			var a0 := j * TAU / segs
			var a1 := (j + 1) * TAU / segs
			var p00 := Vector3(cos(a0) * prof[i].x, prof[i].y, sin(a0) * prof[i].x) * radius
			var p01 := Vector3(cos(a1) * prof[i].x, prof[i].y, sin(a1) * prof[i].x) * radius
			var p10 := Vector3(cos(a0) * prof[i + 1].x, prof[i + 1].y, sin(a0) * prof[i + 1].x) * radius
			var p11 := Vector3(cos(a1) * prof[i + 1].x, prof[i + 1].y, sin(a1) * prof[i + 1].x) * radius
			for p in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()

static func _solid(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	body.position = center

static func _drum(st: SurfaceTool, t: Transform3D, radius: float, h: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.94
	cm.bottom_radius = radius
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	st.append_from(cm, 0, t)

static func dress(belfry: Node3D) -> void:
	WorldKit.pale_x = -100000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	var root := Node3D.new()
	root.name = "BelfrySet"
	belfry.add_child(root)
	var wall := surface("wall")
	var mossy := WorldKit.surface("stone", 0.8, Color(0.6, 0.62, 0.64), {"grime": 0.3, "grime_height": 1.5, "moss": 0.7})
	var wood := surface("wood")
	var st := SurfaceTool.new()   # masonry
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rb := SurfaceTool.new()   # rubble, mossy stones
	rb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wd := SurfaceTool.new()   # timber
	wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	# --- ragged tops on every standing wall (the roof is long gone); the south wall stays low so the
	#     top-down camera keeps its view of the door.
	for c in belfry.get_children():
		var b := c as CSGBox3D
		if b == null or b.size.y < 2.9 or b.size.y > 4.1 or minf(b.size.x, b.size.z) > 0.7:
			continue
		var along_x := b.size.x > b.size.z
		var length := maxf(b.size.x, b.size.z)
		var top := b.position + Vector3(0, b.size.y * 0.5, 0)
		var tall := 0.9 if b.position.z > 0.0 else (2.6 if b.position.z < -19.0 and b.size.y > 3.5 else 1.7)
		var at := -length * 0.5
		while at < length * 0.5 - 0.15:
			var cl := minf(rng.randf_range(0.6, 1.7), length * 0.5 - at)
			var hh := rng.randf_range(-0.5, tall)
			if hh > 0.15:
				var off := Vector3(at + cl * 0.5, hh * 0.5 - 0.02, 0) if along_x else Vector3(0, hh * 0.5 - 0.02, at + cl * 0.5)
				SaltgrassSet.add_box(st, SaltgrassSet.xf(top + off, rng.randf_range(-1.5, 1.5)), Vector3(cl if along_x else 0.58, hh, 0.58 if along_x else cl))
			at += cl
	# --- wall piers down both sides of the nave, broken at different heights (solid), drums fallen from them.
	# art13 (spec 13 P4 = QA11-11): each pier is its own mesh (NavePier0..8, group nave_pier) so belfry.gd can fade the
	# one hiding Teo from the top-down camera. Same rng calls in the same order as before: the layout is unchanged.
	var pier_st: Array[SurfaceTool] = []
	for p in [[-7.55, -0.6, 4.6], [-7.55, -5.2, 2.2], [-7.55, -9.6, 5.2], [-7.55, -14.0, 1.3], [-7.55, -18.6, 3.9],
			[7.55, -0.6, 3.2], [7.55, -4.6, 5.0], [7.55, -14.4, 2.6], [7.55, -18.6, 4.8]]:
		var ps := SurfaceTool.new()
		ps.begin(Mesh.PRIMITIVE_TRIANGLES)
		pier_st.append(ps)
		var base := Vector3(p[0], 0, p[1])
		SaltgrassSet.add_box(ps, SaltgrassSet.xf(base + Vector3(0, 0.2, 0)), Vector3(1.15, 0.4, 1.15))
		var y := 0.4
		while y < p[2]:
			var dh := minf(rng.randf_range(0.7, 1.1), p[2] - y)
			_drum(ps, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), base + Vector3(rng.randf_range(-0.02, 0.02), y + dh * 0.5, rng.randf_range(-0.02, 0.02))), 0.44, dh)
			y += dh
		_solid(root, base + Vector3(0, 2.0, 0), Vector3(1.0, 4.0, 1.0))
	for d in [[Vector3(-6.2, 0.4, -12.6), 0.3], [Vector3(6.3, 0.4, -12.4), 1.1], [Vector3(-6.4, 0.4, -7.0), 2.0], [Vector3(2.6, 0.4, -18.9), 0.7]]:
		_drum(rb, Transform3D(Basis.from_euler(Vector3(PI / 2.0 + rng.randf_range(-0.1, 0.1), d[1], 0)), d[0]), 0.42, rng.randf_range(0.7, 1.0))
	# --- rubble where the roof came down: corners and wall feet (low, under the flood until it drains).
	for r in [[Vector3(-7.0, 0, 1.2), 1.0], [Vector3(7.0, 0, 1.3), 0.8], [Vector3(-7.1, 0, -19.4), 0.9], [Vector3(7.0, 0, -19.3), 1.0],
			[Vector3(-7.2, 0, -11.6), 0.7], [Vector3(7.3, 0, -8.6), 0.5], [Vector3(13.4, 0, -11.4), 0.7], [Vector3(-3.4, 0, -19.3), 0.6],
			[Vector3(4.2, 0, 1.4), 0.6], [Vector3(0.0, 0, 5.2), 0.7], [Vector3(-9.6, 0, -3.0), 0.9], [Vector3(-9.8, 0, -15.0), 1.0], [Vector3(9.4, 0, 3.6), 0.8]]:
		for k in 5:
			var w: float = r[1] * rng.randf_range(0.35, 0.9)
			var q: Vector3 = r[0] + Vector3(rng.randf_range(-0.8, 0.8), w * 0.3, rng.randf_range(-0.8, 0.8))
			SaltgrassSet.add_box(rb if k % 2 == 0 else st, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 6.0, rng.randf_range(-0.3, 0.3))), q), Vector3(w * 1.5, w * 0.7, w))
	# --- fallen roof timbers lying across the east side, and one propped on the west wall.
	for tb in [[Vector3(6.4, 0.22, -9.6), 62.0, 4.4, Vector3(0, 0, 3)], [Vector3(5.2, 0.2, -5.6), -24.0, 3.6, Vector3(0, 0, -2)], [Vector3(-6.9, 1.6, -16.8), 90.0, 4.6, Vector3(0, 0, 38)]]:
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(tb[0], tb[1], tb[3]), Vector3(tb[2], 0.3, 0.34))
	# --- the altar in the north-west corner (solid), with its step.
	var altar := Vector3(-4.6, 0, -18.7)
	SaltgrassSet.add_box(st, SaltgrassSet.xf(altar + Vector3(0, 0.08, 0.2)), Vector3(3.2, 0.16, 1.9))
	SaltgrassSet.add_box(st, SaltgrassSet.xf(altar + Vector3(0, 0.6, 0)), Vector3(2.0, 0.9, 0.85))
	SaltgrassSet.add_box(rb, SaltgrassSet.xf(altar + Vector3(0, 1.1, 0)), Vector3(2.3, 0.12, 1.05))
	_solid(root, altar + Vector3(0, 0.6, 0), Vector3(2.2, 1.2, 1.0))
	# --- candle shelves let into the walls, the vestry's table and book press.
	var candle_spots: Array[Vector3] = []
	for sh in [[Vector3(-7.85, 1.3, -7.4), true], [Vector3(-7.85, 1.3, -11.8), true], [Vector3(7.85, 1.3, -2.6), true], [Vector3(7.85, 1.3, -16.6), true], [Vector3(11.0, 1.3, -11.85), false]]:
		var along_z: bool = sh[1]
		SaltgrassSet.add_box(rb, SaltgrassSet.xf(sh[0]), Vector3(0.34 if along_z else 1.3, 0.1, 1.3 if along_z else 0.34))
		for k in 4:
			var o := rng.randf_range(-0.55, 0.55)
			candle_spots.append(sh[0] + Vector3(0.0 if along_z else o, 0.05, o if along_z else 0.0))
	for k in 5:
		candle_spots.append(altar + Vector3(rng.randf_range(-0.95, 0.95), 1.16, rng.randf_range(-0.35, 0.35)))
	var table := Vector3(13.0, 0, -6.9)
	SaltgrassSet.add_box(wd, SaltgrassSet.xf(table + Vector3(0, 0.84, 0), 4.0), Vector3(1.9, 0.08, 0.85))
	for lx in [-0.8, 0.8]:
		for lz in [-0.32, 0.32]:
			SaltgrassSet.add_box(wd, SaltgrassSet.xf(table + Vector3(lx, 0.4, lz), 4.0), Vector3(0.1, 0.8, 0.1))
	_solid(root, table + Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 0.85))
	for k in 3:
		candle_spots.append(table + Vector3(rng.randf_range(-0.7, 0.7), 0.88, rng.randf_range(-0.25, 0.25)))
	var press := Vector3(13.75, 0, -10.6)
	SaltgrassSet.add_box(wd, SaltgrassSet.xf(press + Vector3(0, 1.0, 0)), Vector3(0.5, 2.0, 1.7))
	for sy in [0.5, 1.0, 1.5]:
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(press + Vector3(-0.27, sy, 0)), Vector3(0.06, 0.05, 1.6))
	_solid(root, press + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 1.7))
	# --- outside: a paved threshold and two gate stumps on the way in, buttresses on the outer faces.
	for bz in [-2.0, -9.0, -16.0]:
		SaltgrassSet.add_box(st, SaltgrassSet.xf(Vector3(-9.1, 1.5, bz), 0.0, Vector3(0, 0, -8)), Vector3(1.2, 3.2, 1.1))
	for bx in [-5.0, 5.0]:
		SaltgrassSet.add_box(st, SaltgrassSet.xf(Vector3(bx, 1.4, -21.2), 0.0, Vector3(-8, 0, 0)), Vector3(1.1, 3.0, 1.2))
	for sx in [-1.0, 1.0]:
		SaltgrassSet.add_box(st, SaltgrassSet.xf(Vector3(sx * 2.7, 0.7, 6.4), rng.randf_range(-5, 5)), Vector3(0.9, 1.4 + sx * 0.3, 0.9))
	var mesh_wall := SaltgrassSet.commit(root, st, wall, "Masonry")
	for i in pier_st.size():
		var pm_i := SaltgrassSet.commit(root, pier_st[i], wall, "NavePier%d" % i)
		pm_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		pm_i.add_to_group("nave_pier")
	var mesh_rb := SaltgrassSet.commit(root, rb, mossy, "Rubble")
	SaltgrassSet.commit(root, wd, wood, "Timber")
	mesh_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mesh_rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pave := WorldKit.box(root, Vector3(4.6, 0.1, 9.0), surface("floor"), Vector3(0, -0.04, 7.0))
	pave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Wet ground round the church (not under the tower: its top stands in the open sky).
	var pm := PlaneMesh.new()
	pm.size = Vector2(150, 56)
	var mud := WorldKit._mesh(root, pm, WorldKit.surface("dirt", 0.22, Color(0.42, 0.44, 0.4), {"grime": 0.0, "moss": 0.75, "macro": 0.45, "rough": 0.8}), Vector3(3, -0.08, 6.6))
	mud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for r in [[Vector3(-11.5, 0, 4.0), 1.6], [Vector3(11.0, 0, 5.5), 2.2], [Vector3(-12.0, 0, -12.0), 1.4], [Vector3(17.5, 0, -3.0), 2.0], [Vector3(-4.5, 0, 9.5), 1.0]]:
		WorldKit.spawn(root, "rock_moss_2" if int(r[0].x) % 2 == 0 else "rock_4", r[0] - Vector3(0, 0.15 * float(r[1]), 0), r[0].x * 37.0, r[1], {"collide": false})
	_reeds(root, rng)
	_candles(root, candle_spots, rng)
	_tower(belfry, rng)
	_shaft(belfry, root, rng)
	_light(belfry)

## Sedge in the wet ground outside the walls. The camera here looks almost straight down, where upright crossed cards
## turn into thin "X" marks (eval 07): so the plants are low clumps that lie outward (SaltgrassSet._rosette_mesh), big and
## small, in drifts along the walls and thin in the open, each drift its own green.
static func _reeds(root: Node3D, rng: RandomNumberGenerator) -> void:
	var tf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var tries := 0
	while tf.size() < 2600 and tries < 30000:
		tries += 1
		var p := Vector3(rng.randf_range(-24, 30), -0.07, rng.randf_range(-23, 18))
		if p.x > -9.4 and p.x < 15.4 and p.z < 3.2:
			continue # inside the church
		if absf(p.x) < 2.7 and p.z > 2.0:
			continue # the way in
		var drift := SaltgrassSet._n(p.x * 1.7 + 12.0, p.z * 1.7 - 5.0) * 0.5 + 0.5
		if rng.randf() > 0.2 + drift * 0.8:
			continue
		var s := rng.randf_range(0.7, 1.5) * (0.75 + drift * 0.7)
		tf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.6), s)), p))
		var c := SaltgrassSet.cover_tint(p.x, p.z, rng)
		cols.append(Color(c.r * 0.9, c.g, c.b * 0.92, 1.0))
	var mat := WorldKit.foliage("grass_card", Color(0.44, 0.5, 0.36), 0.03, {"root_dark": 0.55, "cutoff": 0.3})
	SaltgrassSet._cover(root, "Reeds", SaltgrassSet._rosette_mesh(8, 0.5, 0.12, 0.4), tf, cols, mat, AABB(Vector3(-26, -1, -25), Vector3(58, 4, 45)))

## Candles: wax stubs and their flames as two MultiMeshes, three small warm lights for all of them.
static func _candles(root: Node3D, spots: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var wax := CylinderMesh.new()
	wax.top_radius = 0.028
	wax.bottom_radius = 0.034
	wax.height = 1.0
	wax.radial_segments = 6
	wax.rings = 1
	var flame := SphereMesh.new()
	flame.radius = 0.03
	flame.height = 0.11
	flame.radial_segments = 6
	flame.rings = 3
	var wm := MultiMesh.new()
	wm.transform_format = MultiMesh.TRANSFORM_3D
	wm.mesh = wax
	wm.instance_count = spots.size()
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = flame
	fm.instance_count = spots.size()
	for i in spots.size():
		var h := rng.randf_range(0.08, 0.3)
		wm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, h, 1)), spots[i] + Vector3(0, h * 0.5, 0)))
		fm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i] + Vector3(0, h + 0.07, 0)))
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.86, 0.82, 0.7)
	wmat.roughness = 0.6
	wmat.emission_enabled = true
	wmat.emission = Color(0.9, 0.6, 0.3)
	wmat.emission_energy_multiplier = 0.25
	var wi := MultiMeshInstance3D.new()
	wi.name = "Candles"
	wi.multimesh = wm
	wi.material_override = wmat
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wi)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.86, 0.55)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.7, 0.3)
	fmat.emission_energy_multiplier = 3.5
	fmat.disable_fog = true
	var fi := MultiMeshInstance3D.new()
	fi.name = "CandleFlames"
	fi.multimesh = fm
	fi.material_override = fmat
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fi)
	for lp in [Vector3(-4.6, 1.7, -18.3), Vector3(13.0, 1.5, -7.2), Vector3(-7.3, 1.8, -9.6), Vector3(7.3, 1.8, -2.6)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 0.9
		l.omni_range = 4.5
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		root.add_child(l)
		l.position = lp

## The tower top round the bell chamber: broken corner piers and stretches of the belfry openings between them,
## headstocks and iron on the bells. Children of the chamber, so they go when the floor does.
static func _tower(belfry: Node3D, rng: RandomNumberGenerator) -> void:
	var chamber := belfry.get("chamber") as Node3D
	if chamber == null:
		return
	var c: Vector3 = belfry.get("CHAMBER")
	var wd := SurfaceTool.new()
	wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	# art12 (spec 12 P2, QA11-02): one mesh per broken corner under chamber/TowerStone, so the camera fade
	# (CamFade, group cam_fade) can thin the one corner between the camera and the Cantor instead of all four.
	var stones := Node3D.new()
	stones.name = "TowerStone"
	chamber.add_child(stones)
	var corners := [[-11.3, -10.3, 7.5], [11.3, -10.3, 5.2], [-11.3, 10.3, 3.4], [11.3, 10.3, 6.4]]
	var corner_st: Array[SurfaceTool] = []
	for corner in corners:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		corner_st.append(st)
		var y := 0.0
		while y < corner[2]:
			var dh := minf(rng.randf_range(0.9, 1.6), corner[2] - y)
			SaltgrassSet.add_box(st, SaltgrassSet.xf(c + Vector3(corner[0] + rng.randf_range(-0.05, 0.05), y + dh * 0.5, corner[1] + rng.randf_range(-0.05, 0.05)), rng.randf_range(-3, 3)), Vector3(1.5, dh, 1.5))
			y += dh
	# art10 (LEAD 09 brief boss_notes 1-2): the belfry openings' posts are stone piers, each its own mesh under
	# chamber/Piers (one level down, like Deck, so worldb_test's bell count holds): a base block, an octagonal shaft of
	# drums turned a little so the joints show; the tall ones (h > 4) carry a capital, an abacus and a broken arch
	# springer, the short ones end in a tilted drum (broken off) with the fallen drum on the deck beside them.
	_piers(chamber, c, rng)
	var wall := surface("wall")
	for k in corner_st.size():
		var mi := SaltgrassSet.commit(stones, corner_st[k], wall, "TowerStone%d" % k)
		mi.add_to_group("cam_fade")
	# Headstocks over the three bells, braces on the frame.
	for b in [[Vector3(0, 6.6, 0), 1.6], [Vector3(-3.6, 7.4, 0), 0.6], [Vector3(3.6, 7.4, 0), 0.6]]:
		var r: float = b[1]
		var topy: float = b[0].y + r * 0.7
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(c + Vector3(b[0].x, topy + r * 0.16, 0)), Vector3(r * 1.5, r * 0.3, r * 0.45))
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(c + Vector3(b[0].x, (topy + r * 0.3 + 8.55) * 0.5, 0)), Vector3(0.14, maxf(8.55 - topy - r * 0.3, 0.1), 0.14))
	for sx in [-1.0, 1.0]:
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(c + Vector3(sx * 5.0, 7.6, 0), 0.0, Vector3(0, 0, sx * 45.0)), Vector3(3.0, 0.3, 0.3))
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(c + Vector3(sx * 6.0, 0.25, 0)), Vector3(1.3, 0.5, 1.3))
	SaltgrassSet.commit(chamber, wd, surface("wood"), "BellFrame")
	_chamber_deck(chamber, c, rng)

const PIERS := [[-11.2, -5.0, 3.6], [-11.2, 0.5, 5.0], [-11.2, 5.5, 2.2], [11.2, -4.5, 4.4], [11.2, 1.0, 2.6], [11.2, 6.0, 5.2],
		[-6.0, -10.2, 5.6], [-0.5, -10.2, 3.0], [5.0, -10.2, 4.6]] # [x, z, h] relative to CHAMBER, standing on the 1.0 m parapet

static func _piers(chamber: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "Piers"
	chamber.add_child(holder)
	var mat := surface("wall")
	for i in PIERS.size():
		var m: Array = PIERS[i]
		var h: float = m[2]
		var base := c + Vector3(m[0], 1.0, m[1])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		SaltgrassSet.add_box(st, SaltgrassSet.xf(base + Vector3(0, 0.15, 0), rng.randf_range(-3, 3)), Vector3(0.95, 0.30, 0.95))
		var tall := h > 4.0
		var top := 1.0 + h - (0.40 if tall else 0.0)
		var y := 1.3
		while y < top - 0.05:
			var dh := minf(rng.randf_range(0.9, 1.4), top - y)
			if top - (y + dh) < 0.35: # no sliver of a drum at the top
				dh = top - y
			var r := 0.36 + rng.randf_range(-0.015, 0.015)
			var last := y + dh >= top - 0.001
			var tilt := Transform3D.IDENTITY
			if last and not tall: # broken off: the top drum sits askew
				var ax := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				var pivot := Vector3(base.x, c.y + y, base.z)
				tilt = Transform3D(Basis(ax, deg_to_rad(rng.randf_range(6.0, 10.0))), Vector3.ZERO)
				tilt = Transform3D.IDENTITY.translated(pivot) * tilt * Transform3D.IDENTITY.translated(-pivot)
			_add_prism(st, Vector3(base.x, c.y, base.z), r, y, y + dh, 8, rng.randf_range(-6.0, 6.0), tilt)
			y += dh
		if tall:
			SaltgrassSet.add_box(st, SaltgrassSet.xf(Vector3(base.x, c.y + top + 0.14, base.z), rng.randf_range(-2, 2)), Vector3(0.90, 0.28, 0.90))
			SaltgrassSet.add_box(st, SaltgrassSet.xf(Vector3(base.x, c.y + top + 0.34, base.z)), Vector3(1.05, 0.12, 1.05))
			_springer(st, Vector3(base.x, c.y + 1.0 + h, base.z), Vector3(0, 0, 1) if absf(m[0]) > 11.0 else Vector3(1, 0, 0))
		else:
			# the fallen drum: on its side on the deck, 1.2 m inside the pier (toward the centre), random yaw
			var inward := -Vector3(m[0], 0, m[1]).normalized()
			var at := c + Vector3(m[0], 0, m[1]) + inward * 1.2
			var lie := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
			var t := Transform3D(lie, at + Vector3(0, 0.33, 0)) * Transform3D.IDENTITY.translated(Vector3(0, -0.3, 0))
			_add_prism(st, Vector3.ZERO, 0.36, 0.0, 0.6, 8, rng.randf() * 45.0, t)
		var mi := SaltgrassSet.commit(holder, st, mat, "Pier%d" % i)
		mi.add_to_group("cam_fade") # art12: faded by belfry.gd through CamFade
		mi.set_meta("axis", Vector3(base.x, c.y, base.z))
		mi.set_meta("top", c.y + 1.0 + h)

## An upright prism (octagon by default) round `centre` (x, z; its y is the zero for y0/y1): side quads + top cap,
## flat normals. `xform` is applied to every vertex afterwards (tilts, lying drums).
static func _add_prism(st: SurfaceTool, centre: Vector3, r: float, y0: float, y1: float, sides := 8, yaw_deg := 0.0, xform := Transform3D.IDENTITY) -> void:
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for k in sides:
		var a := deg_to_rad(yaw_deg) + TAU * k / sides
		var o := Vector3(cos(a) * r, 0, sin(a) * r)
		ring0.append(xform * (centre + o + Vector3(0, y0, 0)))
		ring1.append(xform * (centre + o + Vector3(0, y1, 0)))
	for k in sides:
		var k2 := (k + 1) % sides
		var n := (ring1[k] - ring0[k]).cross(ring0[k2] - ring0[k]).normalized()
		for v in [ring0[k], ring1[k], ring1[k2], ring0[k], ring1[k2], ring0[k2]]:
			st.set_normal(n)
			st.add_vertex(v)
	var top := Vector3.ZERO
	for v in ring1:
		top += v
	top /= float(sides)
	var bot := Vector3.ZERO
	for v in ring0:
		bot += v
	bot /= float(sides)
	var up := (top - bot).normalized()
	for k in sides:
		var k2 := (k + 1) % sides
		for v in [top, ring1[k2], ring1[k]]:
			st.set_normal(up)
			st.add_vertex(v)

## art10 (brief boss_notes 2): the broken start of an arch on a tall pier: 4 voussoirs on a circle of r 2.4 m whose
## centre is `side` x 2.4 from the pier at the abacus top, at 10/28/46/62 deg from the pier going up and over; the last
## one turned a further 8 deg and dropped 0.05 m (broken end).
static func _springer(st: SurfaceTool, abacus_top: Vector3, side: Vector3) -> void:
	var ctr := abacus_top + side * 2.4
	var k := 0
	for deg in [10.0, 28.0, 46.0, 62.0]:
		var th := deg_to_rad(deg + (8.0 if k == 3 else 0.0))
		var radial := (-side * cos(th) + Vector3.UP * sin(th)).normalized()
		var tangent := (side * sin(th) + Vector3.UP * cos(th)).normalized()
		var thick := tangent.cross(radial).normalized()
		var p := ctr + radial * 2.4 + Vector3(0, -0.05 if k == 3 else 0.0, 0)
		SaltgrassSet.add_box(st, Transform3D(Basis(tangent, radial, thick), p), Vector3(0.62, 0.50, 0.60))
		k += 1

## art09 (LEAD 08 brief moth_notes 4-5): a stage for the Cantor. Rain puddles, roof slates and two fallen rafters on
## the deck (no colliders; nothing taller than 0.3 m inside r < 8 m, so the fight floor stays clear), and a rope
## from each bell down to 1.2 m above the deck, frayed, swaying a little. Children of the chamber: they fall with it.
static func _chamber_deck(chamber: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var deck := Node3D.new() # one level down, so worldb_test's count of the chamber's own big meshes (the bells) holds
	deck.name = "Deck"
	chamber.add_child(deck)
	var pud := SurfaceTool.new()
	pud.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pp in [[-4.0, 3.0, 1.3], [3.0, 5.0, 0.9], [6.0, -2.0, 1.6], [-6.0, -4.0, 1.1], [0.5, -6.0, 0.8]]:
		# art11 (spec 11 P4a): a fan with a feathered rim. Centre and an inner ring at 70 % of the radius are fully
		# wet (COLOR.a 1), the 12-point wobbly rim is dry (COLOR.a 0), so only the outer 30 % fades: no hard polygon edge.
		# 14 draws from the shared rng as before (only the first 12 used), so the slates and ropes keep their places.
		var ctr := c + Vector3(pp[0], 0.012, pp[1])
		var n := 12
		var rad: Array[float] = []
		for k in 14:
			rad.append(float(pp[2]) * rng.randf_range(0.72, 1.15))
		var rim: Array[Vector3] = []
		var inner: Array[Vector3] = []
		for k in n:
			var a := TAU * k / n
			var d := Vector3(cos(a) * rad[k], 0, sin(a) * rad[k] * 0.75)
			rim.append(ctr + d)
			inner.append(ctr + d * 0.7)
		for k in n:
			var k1 := (k + 1) % n
			for v in [[ctr, 1.0], [inner[k1], 1.0], [inner[k], 1.0],
					[inner[k], 1.0], [inner[k1], 1.0], [rim[k1], 0.0],
					[inner[k], 1.0], [rim[k1], 0.0], [rim[k], 0.0]]:
				pud.set_normal(Vector3.UP)
				pud.set_color(Color(1, 1, 1, v[1]))
				pud.add_vertex(v[0])
	var pm := ShaderMaterial.new()
	pm.shader = PUDDLE
	var pmi := MeshInstance3D.new()
	pmi.name = "Puddles"
	pmi.mesh = pud.commit()
	pmi.material_override = pm
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(pmi)
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(7.0, 10.0)
		SaltgrassSet.add_box(sl, SaltgrassSet.xf(c + Vector3(cos(a) * r, 0.011, sin(a) * r), rng.randf() * 360.0), Vector3(0.25, 0.02, 0.18))
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color8(0x3a, 0x3f, 0x45)
	smat.roughness = 0.7
	SaltgrassSet.commit(deck, sl, smat, "Slates")
	var rf := SurfaceTool.new()
	rf.begin(Mesh.PRIMITIVE_TRIANGLES)
	SaltgrassSet.add_box(rf, SaltgrassSet.xf(c + Vector3(-7.5, 0.15, 5.0), 25.0), Vector3(0.3, 0.3, 4.5))
	SaltgrassSet.add_box(rf, SaltgrassSet.xf(c + Vector3(7.0, 0.15, -6.0), -60.0), Vector3(0.3, 0.3, 4.5))
	SaltgrassSet.commit(deck, rf, surface("wood"), "Rafters")
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color8(0x6b, 0x5a, 0x45)
	rmat.roughness = 0.9
	var strand := CylinderMesh.new()
	strand.top_radius = 0.012
	strand.bottom_radius = 0.006
	strand.height = 0.22
	strand.radial_segments = 4
	strand.rings = 1
	var i := 0
	for b in [[Vector3(0, 6.6, 0), 1.6], [Vector3(-3.6, 7.4, 0), 0.6], [Vector3(3.6, 7.4, 0), 0.6]]:
		var top := c + (b[0] as Vector3) - Vector3(0, float(b[1]) * 0.75, 0)
		var length := top.y - (c.y + 1.2)
		var pivot := Node3D.new()
		pivot.name = "BellRope%d" % i
		pivot.position = top
		deck.add_child(pivot)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = length
		cm.radial_segments = 6
		cm.rings = 2
		var line := MeshInstance3D.new()
		line.mesh = cm
		line.material_override = rmat
		line.position = Vector3(0, -length * 0.5, 0)
		pivot.add_child(line)
		for k in 3: # frayed end
			var f := MeshInstance3D.new()
			f.mesh = strand
			f.material_override = rmat
			var a := TAU * k / 3.0
			f.position = Vector3(cos(a) * 0.03, -length - 0.09, sin(a) * 0.03)
			f.rotation = Vector3(sin(a) * 0.35, 0, cos(a) * 0.35)
			pivot.add_child(f)
		# sway +-3 deg at 0.25 Hz (4 s period), each rope a little out of step
		if pivot.is_inside_tree():
			var tw := pivot.create_tween().set_loops()
			pivot.rotation.z = deg_to_rad(-3.0)
			tw.tween_interval(0.6 * i)
			tw.tween_property(pivot, "rotation:z", deg_to_rad(3.0), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(pivot, "rotation:z", deg_to_rad(-3.0), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		i += 1

## art09 (LEAD 08 brief moth_notes 3 + 6): the bell chamber's own light, switched on (1.5 s) when the Cantor wakes so
## the nave's top camera keeps its look: dimmer sky turned so the horizon behind the bell frame is the bright part,
## lighter fog, and a low cold sun from the north-east behind the boss (rim light, pier shadows toward the camera).
static func boss_light(belfry: Node3D) -> void:
	var scene := belfry.get_parent()
	if scene == null:
		return
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var tw := belfry.create_tween().set_parallel(true)
	if we and we.environment:
		var env := we.environment
		if env.sky and env.sky.sky_material is PanoramaSkyMaterial:
			tw.tween_property(env.sky.sky_material, "energy_multiplier", 0.55, 1.5)
		tw.tween_property(env, "sky_rotation", Vector3(0, deg_to_rad(BOSS_SKY_YAW), 0), 1.5)
		tw.tween_property(env, "fog_light_color", Color(0.46, 0.5, 0.54), 1.5)
		tw.tween_property(env, "fog_sky_affect", 0.15, 1.5) # art10 (brief boss_notes 3): the sky's horizon shows through
	var glow := _horizon_glow(belfry)
	tw.tween_property(glow.material_override, "albedo_color:a", 1.0, 1.5)
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		var dir := Vector3(-0.55, -0.53, 0.65).normalized()
		var q := Basis.looking_at(dir, Vector3.UP).get_rotation_quaternion()
		tw.tween_property(sun, "quaternion", q, 1.5)
		tw.tween_property(sun, "light_energy", 0.75, 1.5)

## art10 (brief boss_notes 3): a lit horizon band round the bell chamber: an open cylinder (r 180 m, or 0.8 x the camera's
## far plane if that is smaller), rings at y -10 / +8 / +45 with alpha 0.55 / 0.50 / 0, colour #c4ccd2, unshaded, no fog,
## no depth write, drawn first. Child of the belfry root; created transparent when the Cantor wakes, freed on the collapse.
static func _horizon_glow(belfry: Node3D) -> MeshInstance3D:
	var old := belfry.get_node_or_null("HorizonGlow") as MeshInstance3D
	if old:
		return old
	var c: Vector3 = belfry.get("CHAMBER")
	var rad := 180.0
	var cam := belfry.get_viewport().get_camera_3d() if belfry.is_inside_tree() else null
	if cam:
		rad = minf(rad, cam.far * 0.8)
	var rings := [[-10.0, 0.55], [8.0, 0.50], [45.0, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 48
	for ri in 2:
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var q := [[a0, ri], [a1, ri], [a1, ri + 1], [a0, ri], [a1, ri + 1], [a0, ri + 1]]
			for e in q:
				var r: Array = rings[e[1]]
				st.set_color(Color(1, 1, 1, r[1]))
				st.add_vertex(c + Vector3(cos(e[0]) * rad, r[0], sin(e[0]) * rad))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(Color("#c4ccd2"), 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.render_priority = -10
	var mi := MeshInstance3D.new()
	mi.name = "HorizonGlow"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	belfry.add_child(mi)
	return mi

const BOSS_SKY_YAW := 130.0
## Height of the deck's tear of light, degrees above the horizon (round 16; MAIN's rim light on Teo reads it).
const BOSS_SKY_PITCH := 42.0

## The shaft under the tower: pilasters and a string course on the back wall, hanging timbers, rubble.
static func _shaft(belfry: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var lane: Vector3 = belfry.get("LANE")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wd := SurfaceTool.new()
	wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-13.0, -9.0, -3.0, 3.0, 9.0, 13.0]:
		SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(x, 3.0, -1.85)), Vector3(0.9, 8.0, 0.34))
	SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(0, 3.4, -1.9)), Vector3(30.0, 0.3, 0.26))
	SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(0, 0.25, -1.8)), Vector3(30.0, 0.5, 0.4))
	for k in 16:
		var w := rng.randf_range(0.25, 0.6)
		SaltgrassSet.add_box(st, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 6.0, rng.randf_range(-0.3, 0.3))), lane + Vector3(rng.randf_range(-14.5, 14.5), w * 0.3, rng.randf_range(-1.7, -1.1))), Vector3(w * 1.5, w * 0.7, w))
	for tb in [[-11.0, 22.0], [-5.5, -14.0], [0.5, 31.0], [7.0, -25.0], [12.0, 12.0]]:
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(lane + Vector3(tb[0], 4.6, -1.7), 0.0, Vector3(0, 0, tb[1])), Vector3(0.3, 5.5, 0.3))
	SaltgrassSet.commit(root, st, surface("wall", true), "ShaftStone")
	SaltgrassSet.commit(root, wd, surface("wood"), "ShaftTimber")

## A low, cold overcast and thick wet haze; the candles and braziers are the only warm things in it.
static func _light(belfry: Node3D) -> void:
	var scene := belfry.get_parent()
	if scene == null:
		return
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we:
		var env := Environment.new()
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = WorldKit.tex("sky_overcast")
		sky_mat.energy_multiplier = 0.62
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.sky_rotation = Vector3(0, deg_to_rad(40), 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.0
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.tonemap_white = 5.0
		env.glow_enabled = true
		env.glow_intensity = 0.6
		env.glow_strength = 0.95
		env.glow_bloom = 0.03
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.05
		env.fog_enabled = true
		env.fog_light_color = Color(0.4, 0.45, 0.49)
		env.fog_density = 0.012
		env.fog_sky_affect = 0.5
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 0.86
		we.environment = env
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-52, -28, 0)
		sun.light_color = Color(0.8, 0.87, 0.95)
		sun.light_energy = 0.55
		sun.shadow_enabled = true
		sun.shadow_blur = 2.4
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 40.0
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 1.5
