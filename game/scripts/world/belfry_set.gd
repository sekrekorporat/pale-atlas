class_name BelfrySet
extends RefCounted
## The Drowned Belfry's set (parallel sprint, World B), on World A's kit. belfry.gd still builds the play space
## (CSG boxes = the colliders the puzzle, the gate and the collapse rely on); this class gives every box its
## stone / flagstone / timber surface (`surface()`), the flood its water shader (`water()`), casts the bells
## (`bell_mesh()`), and `dress()` adds what makes it a ruin: ragged wall tops, wall piers, rubble, the altar,
## the vestry's table and shelves, candles, the tower's broken corners, the wet ground outside, sky and haze.

const WATER := preload("res://shaders/world_water.gdshader")
const PUDDLE := preload("res://shaders/puddle.gdshader")
const PALE_SEA := preload("res://shaders/pale_sea.gdshader")
const SKY_TEAR := preload("res://shaders/sky_tear.gdshader")
const ROPE_SWAY := preload("res://shaders/rope_sway.gdshader")

## art16a (spec 16 PARALLEL A): false = build the Belfry as round 15 did. Only dev/look_stage.gd sets it (its "before"
## frames come from the same run as its "after" frames); the game always runs with true.
static var r16 := true

## kind: "wall", "floor" (flagstones), "deck" (the bell chamber's timber floor), "wood". `deep` = the shaft below.
static func surface(kind: String, deep := false) -> Material:
	WorldKit.pale_x = -100000.0
	match kind:
		"floor":
			if deep:
				return WorldKit.surface("cobble", 0.4, Color(0.42, 0.46, 0.5), {"grime": 0.0, "moss": 0.5, "macro": 0.35})
			# art15 P2.2: deeper relief + more macro variation, so the flagstones read through the clear water
			var fm := WorldKit.surface("cobble", 0.4, Color(0.56, 0.59, 0.63), {"grime": 0.0, "moss": 0.3, "macro": 0.75, "normal": 3.0})
			# art17a A3 (spec 17, belfry_top_target.png): 2 m flagstone tiles (8 across the nave), thin dark joints,
			# per-tile tone, light wear; the cobble texture evened out to its mean so the small stones stop reading
			# from the top-down camera (from the entrance orbit the relief and macro tone keep it old stone).
			if r16:
				fm.set_shader_parameter("tile_m", TILE_M)
				fm.set_shader_parameter("tile_flat", TILE_FLAT)
				fm.set_shader_parameter("tile_joint", TILE_JOINT)
				fm.set_shader_parameter("tile_jw", TILE_JW)
				fm.set_shader_parameter("tile_var", TILE_VAR)
			return fm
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
		if r16:
			m.set_shader_parameter("glint", NAVE_GLINT)
			m.set_shader_parameter("glint_lo", NAVE_GLINT_LO)
	return m

## art15 look3 (native hud_belfry): clarity 0.32 gave open-water luma sd 0.033/0.036 (want >= 0.045, mean 0.39/0.42):
## 0.25 + chop 0.32 -> sd 0.037/0.041; 0.18 + chop 0.45 (glints from the TOP fill's specular) -> sd 0.043/0.047, mean 0.41/0.45.
const NAVE_CHOP := 0.45
const NAVE_CLARITY := 0.18
const NAVE_SCUM := 0.15
## art16a A2.2: the glint net's strength and ridge threshold (tuned on the native TOP look frame, dev/look_stage.gd).
const NAVE_GLINT := 0.42 # look 09:59: 0.6 / lo 0.9 = a white web (5.3 % px above +0.16); 10:10: 0.28 / 0.93 = no glint px; between
const NAVE_GLINT_LO := 0.89
## art17a A3: the nave's tile floor (world_surface tile_* uniforms; look_toproom frames)
const TILE_M := 2.0
const TILE_FLAT := 0.85
const TILE_JOINT := 0.8 # art18a A2d: 0.55 -> 0.8, the ruler counts the joints (7 +- 1; round 17: 2)
const TILE_JW := 0.04
const TILE_VAR := 0.07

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

## art21 P1.2: one piece of fallen stone, never a clean cube. `base` = the old box size, `tilt` = the old (x, yaw, z)
## angles: x/z tilt scaled to +-25 deg, each side 0.6-1.4 of its base, sunk 5-15 cm into the ground, and a smaller
## block (or a chipped corner) on its top face.
const RUBBLE_MOSS := 0.12
static func rubble_piece(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, base: Vector3, tilt: Vector3) -> void:
	var size := Vector3(base.x * r.randf_range(0.6, 1.4), base.y * r.randf_range(0.6, 1.4), base.z * r.randf_range(0.6, 1.4))
	var b := Basis.from_euler(Vector3(tilt.x * deg_to_rad(25.0) / 0.3, tilt.y, tilt.z * deg_to_rad(25.0) / 0.3))
	var pos := Vector3(at.x, size.y * 0.5 - r.randf_range(0.05, 0.15), at.z)
	var xf := Transform3D(b, pos)
	SaltgrassSet.add_box(st, xf, size)
	# the cap: a smaller block resting off-centre on the top face, turned against the piece
	var cap := Vector3(size.x * r.randf_range(0.4, 0.7), size.y * r.randf_range(0.25, 0.45), size.z * r.randf_range(0.4, 0.7))
	var off := Vector3(r.randf_range(-0.2, 0.2) * size.x, size.y * 0.5 + cap.y * 0.5 - 0.03, r.randf_range(-0.2, 0.2) * size.z)
	SaltgrassSet.add_box(st, xf * Transform3D(Basis(Vector3.UP, r.randf_range(-0.6, 0.6)).rotated(Vector3.RIGHT, r.randf_range(-0.25, 0.25)), off), cap)

static func dress(belfry: Node3D) -> void:
	WorldKit.pale_x = -100000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	# art21 P1.2: the rubble's new shape draws from its own generator, so `rng` makes the same calls as before and every
	# later layout (candles, tower, shaft) stays where it was
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 2121
	var root := Node3D.new()
	root.name = "BelfrySet"
	belfry.add_child(root)
	var wall := surface("wall")
	# art21 P1.2 (owner msg 37892: the rubble round the south door read as green-grey cubes, hue 74-79, sat 0.09-0.10):
	# stone that is dirtier, not greener (moss 0.7 -> RUBBLE_MOSS, grime 0.3 -> 0.45)
	var mossy := WorldKit.surface("stone", 0.8, Color(0.6, 0.62, 0.64), {"grime": 0.45, "grime_height": 1.5, "moss": RUBBLE_MOSS})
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
		# QA16-01: the gate drops into the floor when the water drains (belfry.gd _drain) and the stair-side walls hide
		# for the fight (_fight_camera); their ragged tops lived on in this merged mesh, floating 3.0-4.7 m over the
		# stair head with no collider and no fade (the lock-on camera behind Teo sat right on them: web fight2/dodge).
		# Same rng calls as before, so every other wall top is unchanged; only these boxes are not added.
		var side = belfry.get("_stair_side")
		var skip_top: bool = b == belfry.get("gate") or (side != null and (side as Array).has(b))
		var along_x := b.size.x > b.size.z
		var length := maxf(b.size.x, b.size.z)
		var top := b.position + Vector3(0, b.size.y * 0.5, 0)
		var tall := 0.9 if b.position.z > 0.0 else (2.6 if b.position.z < -19.0 and b.size.y > 3.5 else 1.7)
		var at := -length * 0.5
		while at < length * 0.5 - 0.15:
			var cl := minf(rng.randf_range(0.6, 1.7), length * 0.5 - at)
			var hh := rng.randf_range(-0.5, tall)
			if hh > 0.15 and not skip_top:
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
	# art17a A3 (spec 17: a clean floor, the room's puzzle and nothing else): the fallen drums are gone. The rng calls
	# stay, so every later layout (rubble, candles, tower, shaft) is unchanged.
	for d in [[Vector3(-6.2, 0.4, -12.6), 0.3], [Vector3(6.3, 0.4, -12.4), 1.1], [Vector3(-6.4, 0.4, -7.0), 2.0], [Vector3(2.6, 0.4, -18.9), 0.7]]:
		var drum_xf := Transform3D(Basis.from_euler(Vector3(PI / 2.0 + rng.randf_range(-0.1, 0.1), d[1], 0)), d[0])
		var drum_len := rng.randf_range(0.7, 1.0)
		if not r16:
			_drum(rb, drum_xf, 0.42, drum_len)
	# --- rubble where the roof came down: corners and wall feet (low, under the flood until it drains).
	for r in [[Vector3(-7.0, 0, 1.2), 1.0], [Vector3(7.0, 0, 1.3), 0.8], [Vector3(-7.1, 0, -19.4), 0.9], [Vector3(7.0, 0, -19.3), 1.0],
			[Vector3(-7.2, 0, -11.6), 0.7], [Vector3(7.3, 0, -8.6), 0.5], [Vector3(13.4, 0, -11.4), 0.7], [Vector3(-3.4, 0, -19.3), 0.6],
			[Vector3(4.2, 0, 1.4), 0.6], [Vector3(0.0, 0, 5.2), 0.7], [Vector3(-9.6, 0, -3.0), 0.9], [Vector3(-9.8, 0, -15.0), 1.0], [Vector3(9.4, 0, 3.6), 0.8]]:
		for k in 5:
			var w: float = r[1] * rng.randf_range(0.35, 0.9)
			var q: Vector3 = r[0] + Vector3(rng.randf_range(-0.8, 0.8), w * 0.3, rng.randf_range(-0.8, 0.8))
			var ax := rng.randf_range(-0.3, 0.3)
			var ay := rng.randf() * 6.0
			var az := rng.randf_range(-0.3, 0.3)
			rubble_piece(rb if k % 2 == 0 else st, rng2, q, Vector3(w * 1.5, w * 0.7, w), Vector3(ax, ay, az))
	# --- fallen roof timbers lying across the east side, and one propped on the west wall.
	# art17a A3: gone from the open floor (two lay across the east side, one leaned on the west wall over the water).
	if not r16:
		for tb in [[Vector3(6.4, 0.22, -9.6), 62.0, 4.4, Vector3(0, 0, 3)], [Vector3(5.2, 0.2, -5.6), -24.0, 3.6, Vector3(0, 0, -2)], [Vector3(-6.9, 1.6, -16.8), 90.0, 4.6, Vector3(0, 0, 38)]]:
			SaltgrassSet.add_box(wd, SaltgrassSet.xf(tb[0], tb[1], tb[3]), Vector3(tb[2], 0.3, 0.34))
	# --- the altar in the north-west corner (solid), with its step.
	var altar := Vector3(-4.6, 0, -18.7)
	# art17a A1: the altar is its own mesh, so it stays an object in the top-down room while Masonry takes the frame tone.
	var alt := SurfaceTool.new()
	alt.begin(Mesh.PRIMITIVE_TRIANGLES)
	SaltgrassSet.add_box(alt if r16 else st, SaltgrassSet.xf(altar + Vector3(0, 0.08, 0.2)), Vector3(3.2, 0.16, 1.9))
	SaltgrassSet.add_box(alt if r16 else st, SaltgrassSet.xf(altar + Vector3(0, 0.6, 0)), Vector3(2.0, 0.9, 0.85))
	SaltgrassSet.add_box(rb, SaltgrassSet.xf(altar + Vector3(0, 1.1, 0)), Vector3(2.3, 0.12, 1.05))
	_solid(root, altar + Vector3(0, 0.6, 0), Vector3(2.2, 1.2, 1.0))
	# --- candle shelves let into the walls, the vestry's table and book press.
	var candle_spots: Array[Vector3] = []
	for sh in [[Vector3(-7.85, 1.3, -7.4), true], [Vector3(-7.85, 1.3, -11.8), true], [Vector3(7.85, 1.3, -2.6), true], [Vector3(7.85, 1.3, -16.6), true], [Vector3(11.0, 1.3, -11.85), false]]:
		var along_z: bool = sh[1]
		# art17a: wall stone (Masonry), not mossy rubble: in TOP it takes the frame tone, so only the candles on it read
		SaltgrassSet.add_box(st, SaltgrassSet.xf(sh[0]), Vector3(0.34 if along_z else 1.3, 0.1, 1.3 if along_z else 0.34))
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
	if r16:
		SaltgrassSet.commit(root, alt, wall, "Altar").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
	# art17a A1: rocks and sedge outside live under one node, which TopRoom hides while the room is in TOP.
	var outside := Node3D.new()
	outside.name = "Outside"
	root.add_child(outside)
	for r in [[Vector3(-11.5, 0, 4.0), 1.6], [Vector3(11.0, 0, 5.5), 2.2], [Vector3(-12.0, 0, -12.0), 1.4], [Vector3(17.5, 0, -3.0), 2.0], [Vector3(-4.5, 0, 9.5), 1.0]]:
		WorldKit.spawn(outside, "rock_moss_2" if int(r[0].x) % 2 == 0 else "rock_4", r[0] - Vector3(0, 0.15 * float(r[1]), 0), r[0].x * 37.0, r[1], {"collide": false})
	_reeds(outside, rng)
	_candles(root, candle_spots, rng)
	_tower(belfry, rng)
	_shaft(belfry, root, rng)
	_light(belfry)
	if r16:
		_waterline(belfry)
		# art17a (spec 17 PARALLEL A): the top-down room's frame, light pool and floor marks (scripts/world/top_room.gd).
		var room := TopRoom.new()
		belfry.add_child(room)
		var outs: Array[Node3D] = [outside]
		room.setup(belfry, outs)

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
		# art16a A1.4: headstocks read as timbers, not a slab (<= 0.3 m)
		var hs := Vector3(r * 1.5, minf(r * 0.3, 0.28), minf(r * 0.45, 0.3)) if r16 else Vector3(r * 1.5, r * 0.3, r * 0.45)
		SaltgrassSet.add_box(wd, SaltgrassSet.xf(c + Vector3(b[0].x, topy + r * 0.16, 0)), hs)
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
	if r16:
		_stage(chamber, deck, c)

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
	# art16a A1.1/A1.2: the white below the tower and the tear of light come up with the glow
	var chamber := belfry.get("chamber") as Node3D
	if r16 and chamber != null:
		var pale := chamber.get_node_or_null("PaleBelow") as Node3D
		if pale:
			pale.visible = true
			var sea_m := (pale.get_node("PaleSea") as MeshInstance3D).material_override as ShaderMaterial
			sea_m.set_shader_parameter("fade", 0.0)
			tw.tween_property(sea_m, "shader_parameter/fade", 1.0, 1.5)
		var tear := _sky_tear(chamber, belfry.get("CHAMBER"))
		tw.tween_property(tear.material_override, "shader_parameter/fade", 1.0, 1.5)
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		var dir := Vector3(-0.55, -0.53, 0.65).normalized()
		var q := Basis.looking_at(dir, Vector3.UP).get_rotation_quaternion()
		tw.tween_property(sun, "quaternion", q, 1.5)
		tw.tween_property(sun, "light_energy", 0.75, 1.5)
		if r16: # art18a A1: set-piece shadows soften with the stage light (Teo's and the Cantor's stay)
			tw.tween_property(sun, "shadow_opacity", DECK_SHADOW, 1.5)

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
## art17a A4: 36 -> 18 so the fight cameras (lock-on frame pitched 12 deg down, StageCam) see the tear, not only the sky above them.
const BOSS_SKY_PITCH := 18.0

## The shaft under the tower: pilasters and a string course on the back wall, hanging timbers, rubble.
static func _shaft(belfry: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var lane: Vector3 = belfry.get("LANE")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wd := SurfaceTool.new()
	wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-13.0, -9.0, -3.0, 3.0, 9.0, 13.0]:
		SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(x, 3.0, -1.85)), Vector3(0.9, 8.0, 0.34))
	# art21 P1.4: the string course ran at lane + 3.4 (y -10.6), straight across the doorway (sill -12.8, head -9.8):
	# raised to lane + 4.95, its underside 0.6 m above the door head
	SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(0, 4.95, -1.9)), Vector3(30.0, 0.3, 0.26))
	SaltgrassSet.add_box(st, SaltgrassSet.xf(lane + Vector3(0, 0.25, -1.8)), Vector3(30.0, 0.5, 0.4))
	for k in 16:
		var w := rng.randf_range(0.25, 0.6)
		SaltgrassSet.add_box(st, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 6.0, rng.randf_range(-0.3, 0.3))), lane + Vector3(rng.randf_range(-14.5, 14.5), w * 0.3, rng.randf_range(-1.7, -1.1))), Vector3(w * 1.5, w * 0.7, w))
	# art20 P6: the brace at x 7 crossed the lit doorway (x 5..7.25, eval 19); it leans on the x 9 post now.
	for tb in [[-11.0, 22.0], [-5.5, -14.0], [0.5, 31.0], [8.8, -25.0], [12.0, 12.0]]:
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

# ---------------------------------------------------------------------------------------------------------------------
# art16a (spec 16 PARALLEL A1, boss_stage_notes.png / boss_stage_target.png): the bell deck as a stage.
# Everything here is a child of the chamber (or its Deck), so it goes when the floor does in phase 3. No colliders, no
# shadows onto the fight floor, own rng (the shared one keeps the shaft's layout), one mesh per kind (draw calls).

## Unit vector from the deck toward the tear of light: Vector3(cos(p) sin(y), sin(p), cos(p) cos(y)) with
## y = BOSS_SKY_YAW, p = BOSS_SKY_PITCH (130 / 42 -> north-east, 42 deg up: the side boss_light's low sun comes from).
static func boss_sky_dir() -> Vector3:
	var y := deg_to_rad(BOSS_SKY_YAW)
	var p := deg_to_rad(BOSS_SKY_PITCH)
	return Vector3(cos(p) * sin(y), sin(p), cos(p) * cos(y))

const STAFF_R := [3.0, 4.5, 6.0, 7.5, 9.0]
const STAFF_W := 0.07
const SEA_DROP := 5.5        # the white's surface, metres under the deck
const SEA_R0 := 18.0         # inner rim: >= 2 m outside the tower's corners (15.9 m from the centre)
const SEA_R1 := 900.0        # outer rim (feathered from 0.62 x)
## Drowned roofs and spires in the white: [bearing deg (0 = north = -Z, 90 = east = +X), distance m, kind, width m].
## Heights stay <= ~2.2 deg above the white (4 % of a 70 deg frame), so none stands up out of the band.
# look 09:59 (st_after_deck): 4 shapes in the fight frame (bearings ~ -10..+87 there); the spire at 33 hid behind the
# frame post and -9 sat at the edge: moved to 24 / 2, spires wider.
const ROOFS := [[-58.0, 96.0, "roof", 9.0], [-31.0, 150.0, "spire", 4.5], [2.0, 205.0, "roof", 16.0],
		[14.0, 128.0, "roof", 11.0], [24.0, 176.0, "spire", 5.0], [58.0, 112.0, "roof", 10.0], [84.0, 84.0, "roof", 7.0]]

# art18a (spec 18 PARALLEL A1, deck_notes.png -> deck_target.png): ONE round pool of light on the bell deck at fight
# time. The deck floor (belfry.gd's 22 x 1 x 20 box under the chamber) gets its OWN copy of surface("deck") (the cached
# one is shared by every flat stone box in the Belfry, QA 17 (d)) with world_surface's round pool: x DECK_POOL_HI inside
# DECK_R_IN of the seal's centre, falling to x DECK_POOL_LO from DECK_R_OUT on. Static vars, not consts, so
# dev/look_stage_deck.gd can try variants in one render (deck_pool_apply); the game never changes them.
static var DECK_POOL_HI := 1.50 # art19a A1 look_stage_deck 18:18 (r2_150_028_30_50_st035): pool 0.580, rims 0.304 / 0.236, pool/rim 1.91, darkest 5 % 0.446, jacket 0.354 on 0.546 (7 of 7; round 18 1.45/0.45/3.0-6.5: 5 of 7)
static var DECK_POOL_LO := 0.28
static var DECK_R_IN := 3.0
static var DECK_R_OUT := 5.0
## The fight sun's shadow strength (Light3D.shadow_opacity) once the Cantor wakes: the long shadows of bells and
## piers stop cutting the fight floor into stripes (darkest 5 % in the pool >= 0.36); Teo's and the Cantor's own stay.
static var DECK_SHADOW := 0.45 # look_stage_deck 14:25: darkest 5 % in the pool 0.405 at 1.0 -> 0.446 at 0.45 (Compatibility honours it)
static var deck_floor_mat: ShaderMaterial = null
static var deck_puddle_mat: ShaderMaterial = null # art19a A1: the puddles share the pool's fall (no white sky at the rim)
## art19a A1: the pool stretched toward the fight sun (world_surface / puddle `pool_st`): DECK_POOL_DIR = unit XZ toward
## the light (boss_light's sun travels (-0.55, -0.53, 0.65): it comes from +x / -z), DECK_POOL_ST = factor on the
## distance along it (1 = round).
const DECK_POOL_DIR := Vector2(0.6459, -0.7634)
static var DECK_POOL_ST := 0.35 # art19a A1: round (1.0) at 1.50/0.30/3.0-5.2 = 6 of 7 (jacket 0.355 on 0.485); 0.35 keeps the floor behind Teo lit (0.546)

static func _deck_pool(chamber: Node3D, c: Vector3) -> void:
	for n in chamber.get_children():
		var b := n as CSGBox3D
		if b == null or not b.size.is_equal_approx(Vector3(22, 1, 20)):
			continue
		var m := (b.material as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_meta("deck_c", Vector2(c.x, c.z))
		b.material = m
		deck_floor_mat = m
		var pud := chamber.find_child("Puddles", true, false) as MeshInstance3D
		deck_puddle_mat = pud.material_override as ShaderMaterial if pud else null
		deck_pool_apply()
		return

## (Re)send the deck pool's values (also used by dev/look_stage_deck.gd after changing a DECK_* static).
static func deck_pool_apply() -> void:
	var m := deck_floor_mat
	if m == null or not is_instance_valid(m):
		return
	var cc: Vector2 = m.get_meta("deck_c", Vector2(0, -33))
	m.set_shader_parameter("pool_k", 1.0)
	m.set_shader_parameter("pool_c", Vector4(cc.x, cc.y, DECK_R_IN, DECK_R_OUT))
	m.set_shader_parameter("pool_hi", DECK_POOL_HI)
	m.set_shader_parameter("pool_lo", DECK_POOL_LO)
	m.set_shader_parameter("pool_st", Vector3(DECK_POOL_DIR.x, DECK_POOL_DIR.y, DECK_POOL_ST))
	var pm := deck_puddle_mat
	if pm and is_instance_valid(pm):
		pm.set_shader_parameter("pool_c", Vector4(cc.x, cc.y, DECK_R_IN, DECK_R_OUT))
		pm.set_shader_parameter("pool_lo", DECK_POOL_LO)
		pm.set_shader_parameter("pool_st", Vector3(DECK_POOL_DIR.x, DECK_POOL_DIR.y, DECK_POOL_ST))

static func _stage(chamber: Node3D, deck: Node3D, c: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1616
	_deck_pool(chamber, c)
	_staff_rings(deck, c)
	_ropes(deck, c, rng)
	_parapet_candles(deck, c, rng)
	_hymn_sheets(deck, c, rng)
	_pale_below(chamber, c, rng)
	_beam(chamber, c, rng)

## A1.4: the roof beam over the frame (a 12.5 x 0.5 x 0.5 box made by belfry.gd) read as a textured slab across the top
## of the fight frame. Thinned to 0.26 x 0.28 m and given splintered ends past the posts; it stays in group cam_fade
## (CamFade registers after dress()), and the splinters join it.
static func _beam(chamber: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	for n in chamber.get_children():
		var b := n as CSGBox3D
		if b == null or not is_equal_approx(b.size.x, 12.5) or not is_equal_approx(b.size.y, 0.5):
			continue
		b.size = Vector3(11.6, 0.28, 0.26)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-1.0, 1.0]:
			for k in 4:
				var ln := rng.randf_range(0.25, 0.75)
				var off := Vector3(sx * (5.8 + ln * 0.5), rng.randf_range(-0.09, 0.09), rng.randf_range(-0.08, 0.08))
				SaltgrassSet.add_box(st, SaltgrassSet.xf(b.position + off, rng.randf_range(-6.0, 6.0), Vector3(0, 0, sx * rng.randf_range(-8.0, 8.0))), Vector3(ln, 0.07, 0.07))
		var mi := SaltgrassSet.commit(chamber, st, surface("wood"), "BeamEnds")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_to_group("cam_fade")
		return

## A1.3: five inlaid bronze staff rings (r 3 / 4.5 / 6 / 7.5 / 9 m, 0.07 m wide, 4 mm proud) and 8 bar strokes across
## them: a stave bent into a circle. The Cantor's circle (r 7) runs between rings 3 and 4.
static func _staff_rings(deck: Node3D, c: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := c.y + 0.004
	for r in STAFF_R:
		var n := int(clampf(r * 16.0, 48.0, 160.0))
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var i0 := Vector3(cos(a0) * (r - STAFF_W * 0.5), y, sin(a0) * (r - STAFF_W * 0.5)) + Vector3(c.x, 0, c.z)
			var o0 := Vector3(cos(a0) * (r + STAFF_W * 0.5), y, sin(a0) * (r + STAFF_W * 0.5)) + Vector3(c.x, 0, c.z)
			var i1 := Vector3(cos(a1) * (r - STAFF_W * 0.5), y, sin(a1) * (r - STAFF_W * 0.5)) + Vector3(c.x, 0, c.z)
			var o1 := Vector3(cos(a1) * (r + STAFF_W * 0.5), y, sin(a1) * (r + STAFF_W * 0.5)) + Vector3(c.x, 0, c.z)
			for v in [i0, o1, o0, i0, i1, o1]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	for k in 8: # bar strokes, a little irregular like a hand-cut stave (22.5 deg off the axes: clear of the stair line)
		var a := TAU * (k + 0.5) / 8.0 + (0.05 if k % 2 == 0 else -0.04)
		var d := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-d.z, 0, d.x) * 0.03
		var p0 := Vector3(c.x, y + 0.0005, c.z) + d * (STAFF_R[0] - 0.12)
		var p1 := Vector3(c.x, y + 0.0005, c.z) + d * (STAFF_R[4] + 0.12)
		for v in [p0 - t, p1 + t, p1 - t, p0 - t, p0 + t, p1 + t]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	# looks 09:59 / 10:10: with metallic 0.55 the rings rendered ~0.18 whatever the albedo (deck 0.35-0.45: - 0.17..0.27);
	# target deck - 0.10: metallic 0.15 lets the albedo through (x ~1.85 linear), a little sheen kept.
	# art17a A4 (side a 16's own fix): at metallic 0.15 the albedo shows, so lift it (x ~4 linear): target deck - 0.10.
	m.albedo_color = Color(0.62, 0.53, 0.37)
	m.metallic = 0.15
	m.roughness = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "StaffRings"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(mi)

## A1.4: 14 bell ropes from out of frame (the broken roof) down to the deck's edge, frayed 0.5-1.6 m above it, one mesh,
## swaying in rope_sway.gdshader. None in the wedge the fight camera looks through at Teo: south of z -28 only |x| > 3.
const ROPE_SPOTS := [[-10.0, -7.0], [-10.1, -2.4], [-9.9, 2.0], [-10.0, 6.0], [10.0, -6.0], [9.9, -1.0], [10.1, 3.5],
		[10.0, 7.5], [-6.5, -9.0], [-2.0, -9.1], [3.0, -9.0], [7.5, -9.1], [-7.0, 8.6], [6.5, 8.6]] # [x, z] from CHAMBER

static func _ropes(deck: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 0.018
	for spot in ROPE_SPOTS:
		var x: float = c.x + float(spot[0]) + rng.randf_range(-0.25, 0.25)
		var z: float = c.z + float(spot[1]) + rng.randf_range(-0.25, 0.25)
		if z > -28.0 and absf(x - c.x) < 3.0:
			continue
		var top := c.y + 11.0
		var foot := c.y + rng.randf_range(0.5, 1.6)
		var ph := rng.randf()
		var corners := [Vector3(-hw, 0, -hw), Vector3(hw, 0, -hw), Vector3(hw, 0, hw), Vector3(-hw, 0, hw)]
		var segs := 6
		for sgi in segs:
			var y0 := lerpf(top, foot, float(sgi) / segs)
			var y1 := lerpf(top, foot, float(sgi + 1) / segs)
			var k0 := float(sgi) / segs
			var k1 := float(sgi + 1) / segs
			for e in 4:
				var a: Vector3 = corners[e]
				var b: Vector3 = corners[(e + 1) % 4]
				var n := ((a + b) * 0.5).normalized()
				for v in [[a, y0, k0], [b, y1, k1], [b, y0, k0], [a, y0, k0], [a, y1, k1], [b, y1, k1]]:
					st.set_color(Color(v[2], ph, 0.0))
					st.set_normal(n)
					st.add_vertex(Vector3(x, 0, z) + v[0] + Vector3(0, v[1], 0))
		for f in 3: # frayed end: three short strands spreading out
			var a := TAU * f / 3.0 + ph
			var d := Vector3(cos(a), 0, sin(a)) * 0.05
			var p0 := Vector3(x, foot, z)
			var p1 := p0 + d + Vector3(0, -0.18, 0)
			var t := Vector3(-d.z, 0, d.x).normalized() * 0.008
			for v in [p0 - t, p1 + t, p1 - t, p0 - t, p0 + t, p1 + t]:
				st.set_color(Color(1.0, ph, 0.0))
				st.set_normal(d.normalized())
				st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = ROPE_SWAY
	var mi := MeshInstance3D.new()
	mi.name = "StageRopes"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	deck.add_child(mi)

## A1.5: eight candle stands on the parapet (iron foot + stem, a thick candle, its flame: two meshes) and a 0.35 m
## warm halo round each flame (one MultiMesh of billboards, slow flicker, additive, no light: cheap at 2 fps).
const CANDLE_SPOTS := [[-11.2, -5.0], [-11.2, 3.0], [11.2, -3.5], [11.2, 4.5], [-8.0, -10.2], [-2.5, -10.2], [4.0, -10.2], [9.0, -10.2]]

static var _halo_shader: Shader

static func _parapet_candles(deck: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wax := SurfaceTool.new()
	wax.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flame := SphereMesh.new()
	flame.radius = 0.035
	flame.height = 0.13
	flame.radial_segments = 6
	flame.rings = 3
	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	hm.mesh = q
	hm.instance_count = CANDLE_SPOTS.size()
	var i := 0
	for sp in CANDLE_SPOTS:
		var base := c + Vector3(float(sp[0]) + rng.randf_range(-0.15, 0.15), 1.0, float(sp[1]) + rng.randf_range(-0.15, 0.15))
		var stem := rng.randf_range(0.22, 0.42)
		SaltgrassSet.add_box(iron, SaltgrassSet.xf(base + Vector3(0, 0.02, 0), rng.randf() * 90.0), Vector3(0.2, 0.04, 0.2))
		SaltgrassSet.add_box(iron, SaltgrassSet.xf(base + Vector3(0, 0.04 + stem * 0.5, 0)), Vector3(0.035, stem, 0.035))
		SaltgrassSet.add_box(iron, SaltgrassSet.xf(base + Vector3(0, 0.05 + stem, 0)), Vector3(0.13, 0.02, 0.13))
		var ch := rng.randf_range(0.12, 0.26)
		var cy := base.y + 0.06 + stem
		_add_prism(wax, Vector3(base.x, cy, base.z), 0.045, 0.0, ch, 8)
		var fp := Vector3(base.x, cy + ch + 0.07, base.z)
		fl.append_from(flame, 0, Transform3D(Basis.IDENTITY, fp))
		hm.set_instance_transform(i, Transform3D(Basis.IDENTITY, fp + Vector3(0, 0.02, 0)))
		hm.set_instance_color(i, Color(rng.randf(), 0, 0, 1))
		i += 1
	var im := StandardMaterial3D.new()
	im.albedo_color = Color(0.12, 0.11, 0.1)
	im.metallic = 0.6
	im.roughness = 0.55
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.86, 0.82, 0.7)
	wm.roughness = 0.6
	wm.emission_enabled = true
	wm.emission = Color(0.9, 0.6, 0.3)
	wm.emission_energy_multiplier = 0.3
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.93, 0.75)
	fm.disable_fog = true
	for e in [[iron, im, "CandleStands"], [wax, wm, "StageCandles"], [fl, fm, "StageFlames"]]:
		var mi := MeshInstance3D.new()
		mi.name = e[2]
		mi.mesh = (e[0] as SurfaceTool).commit()
		mi.material_override = e[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		deck.add_child(mi)
	if _halo_shader == null:
		_halo_shader = Shader.new()
		_halo_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.66, 0.32);
uniform float strength = 0.5;
varying float ph;
void vertex() {
	ph = COLOR.r * 6.2831;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float fall = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	float flick = 0.86 + 0.08 * sin(TIME * 2.3 + ph) + 0.06 * sin(TIME * 5.9 + ph * 1.7);
	ALBEDO = col * fall * strength * flick;
}
"""
	var hmat := ShaderMaterial.new()
	hmat.shader = _halo_shader
	hmat.render_priority = 3
	var hi := MultiMeshInstance3D.new()
	hi.name = "CandleHalos"
	hi.multimesh = hm
	hi.material_override = hmat
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(hi)

## A1.5: ~40 loose hymn sheets along the deck's edge (flat 0.2 x 0.3 m quads, one MultiMesh, a few tilted up a little).
static func _hymn_sheets(deck: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.3)
	q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	var tf: Array[Transform3D] = []
	var tries := 0
	while tf.size() < 40 and tries < 400:
		tries += 1
		var p := Vector3(rng.randf_range(-10.6, 10.6), 0, rng.randf_range(-9.6, 9.6))
		if absf(p.x) < 9.2 and absf(p.z) < 8.2:
			continue # only the outer band, clear of the fight floor
		if p.z > 8.0 and absf(p.x) < 2.2:
			continue # the stair head
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		tf.append(Transform3D(b, c + p + Vector3(0, 0.006 + rng.randf() * 0.01, 0)))
	mm.instance_count = tf.size()
	for k in tf.size():
		mm.set_instance_transform(k, tf[k])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.74, 0.71, 0.63)
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MultiMeshInstance3D.new()
	mi.name = "HymnSheets"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(mi)

## A1.1: the white below the tower: a feathered ring of pale mist SEA_DROP m under the deck from SEA_R0 to SEA_R1, and
## the drowned roofs and spires of the sunken town standing up out of it (dark near, paler with distance, mist round
## their feet). Hidden until boss_light (the Cantor wakes): from the nave's TOP camera it could otherwise show past the
## north wall; boss_light fades it in with the horizon glow.
static func _pale_below(chamber: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "PaleBelow"
	root.visible = false
	chamber.add_child(root)
	var y := c.y - SEA_DROP
	var radii := [SEA_R0, SEA_R0 + 4.0, 40.0, 80.0, 160.0, 320.0, SEA_R1 * 0.62, SEA_R1]
	var alphas := [0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	for ri in radii.size() - 1:
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			for e in [[a0, ri], [a1, ri + 1], [a1, ri], [a0, ri], [a0, ri + 1], [a1, ri + 1]]:
				var r: float = radii[e[1]]
				st.set_color(Color(1, 1, 1, alphas[e[1]]))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(c.x + cos(e[0]) * r, y, c.z + sin(e[0]) * r))
	var sm := ShaderMaterial.new()
	sm.shader = PALE_SEA
	sm.render_priority = -6 # after the horizon glow (-10), before the tear (-5) and everything else
	var sea := MeshInstance3D.new()
	sea.name = "PaleSea"
	sea.mesh = st.commit()
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.extra_cull_margin = 16384.0
	root.add_child(sea)
	# drowned roofs: gables (a prism along a random axis) and spires (a square pyramid on a short tower), vertex colours
	var rf := SurfaceTool.new()
	rf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mist := Color(0.8, 0.82, 0.83)
	for r in ROOFS:
		var a := deg_to_rad(float(r[0]))
		var dist: float = r[1]
		var at := Vector3(c.x + sin(a) * dist, y, c.z - cos(a) * dist)
		var far := clampf((dist - 80.0) / 140.0, 0.0, 1.0)
		var top_col := Color(0.36, 0.38, 0.41).lerp(mist, far * 0.32)
		var foot_col := top_col.lerp(mist, 0.85)
		var w: float = r[3]
		var hmax := dist * 0.036 # ~2.1 deg above the white
		var yaw := rng.randf() * TAU
		var bs := Basis(Vector3.UP, yaw)
		if r[2] == "spire":
			var tw := w * 0.5
			var body := hmax * 0.38
			var pts := [Vector3(-tw, 0, -tw), Vector3(tw, 0, -tw), Vector3(tw, 0, tw), Vector3(-tw, 0, tw)]
			for e in 4:
				var p0: Vector3 = bs * pts[e]
				var p1: Vector3 = bs * pts[(e + 1) % 4]
				var fn := ((p0 + p1) * 0.5).normalized()
				for v in [[p0, -1.5, foot_col], [p1, body, top_col], [p1, -1.5, foot_col], [p0, -1.5, foot_col], [p0, body, top_col], [p1, body, top_col]]:
					rf.set_color(v[2])
					rf.set_normal(fn)
					rf.add_vertex(at + v[0] + Vector3(0, v[1], 0))
				var apex := Vector3(0, hmax, 0)
				for v in [[p0, body], [apex, hmax], [p1, body]]:
					rf.set_color(top_col.darkened(0.08))
					rf.set_normal(fn)
					rf.add_vertex(at + Vector3(v[0].x, v[1], v[0].z))
		else:
			var d := w * rng.randf_range(0.45, 0.7)
			var eave := hmax * 0.42
			var hx := w * 0.5
			var hz := d * 0.5
			# two roof slopes + two gable ends; the walls below the eave stand in the mist
			var e0 := [Vector3(-hx, eave, -hz), Vector3(hx, eave, -hz), Vector3(hx, eave, hz), Vector3(-hx, eave, hz)]
			var rid := [Vector3(-hx * 0.96, hmax, 0), Vector3(hx * 0.96, hmax, 0)]
			var quads := [[e0[0], e0[1], rid[1], rid[0]], [e0[2], e0[3], rid[0], rid[1]]]
			var shade := [1.0, 0.86]
			for qi in 2:
				var qd: Array = quads[qi]
				var col := top_col.darkened(1.0 - shade[qi])
				for v in [qd[0], qd[1], qd[2], qd[0], qd[2], qd[3]]:
					rf.set_color(col)
					rf.set_normal(Vector3.UP)
					rf.add_vertex(at + bs * v)
			for gx in [-1.0, 1.0]:
				var g0 := Vector3(gx * hx, eave, -hz)
				var g1 := Vector3(gx * hx, eave, hz)
				var gt := Vector3(gx * hx * 0.96, hmax, 0)
				for v in [g0, g1, gt]:
					rf.set_color(top_col.darkened(0.12))
					rf.set_normal(Vector3.UP)
					rf.add_vertex(at + bs * v)
			var walls := [[e0[0], e0[1]], [e0[1], e0[2]], [e0[2], e0[3]], [e0[3], e0[0]]]
			for wl in walls:
				var w0: Vector3 = wl[0]
				var w1: Vector3 = wl[1]
				for v in [[w0, -1.5, foot_col], [w1, eave, top_col], [w1, -1.5, foot_col], [w0, -1.5, foot_col], [w0, eave, top_col], [w1, eave, top_col]]:
					rf.set_color(v[2])
					rf.set_normal(Vector3.UP)
					rf.add_vertex(at + bs * Vector3(v[0].x, v[1], v[0].z))
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.vertex_color_use_as_albedo = true
	rm.disable_fog = true
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roofs := MeshInstance3D.new()
	roofs.name = "DrownedRoofs"
	roofs.mesh = rf.commit()
	roofs.material_override = rm
	roofs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roofs.extra_cull_margin = 16384.0
	root.add_child(roofs)

## A1.2: the tear of light, a far quad (300 m) toward boss_sky_dir() facing the deck; child of the chamber.
static func _sky_tear(chamber: Node3D, c: Vector3) -> MeshInstance3D:
	var old := chamber.get_node_or_null("SkyTear") as MeshInstance3D
	if old:
		return old
	var dir := boss_sky_dir()
	var dist := 300.0
	var q := QuadMesh.new()
	q.size = Vector2(dist * 0.55, dist * 0.26) # ~30 x 15 deg (look 09:59: the 23 x 11 deg tear only reached the StageCam corner)
	var sm := ShaderMaterial.new()
	sm.shader = SKY_TEAR
	sm.render_priority = -5
	sm.set_shader_parameter("fade", 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "SkyTear"
	mi.mesh = q
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	chamber.add_child(mi)
	var eye := c + Vector3(0, 2.0, 0)
	var at := eye + dir * dist
	# QuadMesh faces +Z: look_at points -Z at the target, so aim it away from the deck; tilt the tear 12 deg
	mi.global_transform = Transform3D(Basis.looking_at(at - eye, Vector3.UP).rotated(dir, deg_to_rad(-12.0)), at)
	return mi

## art16a A2.3 (spec 16, belfry_water_notes.png 2): where the flood meets something standing in it, a thin pale line
## (~0.08 m; the meniscus catching the sky) round the four inner walls, the nave piers, the brazier bases and the floating
## pews. One mesh, a child of the water plane, so it drains with it. Pale, not white: about water luma + 0.12.
const WATERLINE_W := 0.08
const NAVE_PIERS := [[-7.55, -0.6], [-7.55, -5.2], [-7.55, -9.6], [-7.55, -14.0], [-7.55, -18.6],
		[7.55, -0.6], [7.55, -4.6], [7.55, -14.4], [7.55, -18.6]]
static func _waterline(belfry: Node3D) -> void:
	var water := belfry.get("water") as MeshInstance3D
	if water == null:
		return
	var o := water.position
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := WATERLINE_W
	var y := 0.012
	# a closed loop of points (water-local xz), drawn as a band just outside it
	var loop := func(pts: Array, out: bool) -> void:
		var n := pts.size()
		for i in n:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			var d := (b - a).normalized()
			var nrm := Vector2(d.y, -d.x)
			var e := 1.0 if out else -1.0
			# extend each edge by w at both ends so the corners close
			var a0 := a - d * w * 0.5
			var b0 := b + d * w * 0.5
			var a1 := a0 + nrm * w * e
			var b1 := b0 + nrm * w * e
			for v in [a0, b0, b1, a0, b1, a1]:
				st.add_vertex(Vector3(v.x, y, v.y))
	var rect := func(cx: float, cz: float, hx: float, hz: float, yaw_deg: float) -> Array:
		var pts := []
		for q in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			var r: Vector2 = q.rotated(-deg_to_rad(yaw_deg))
			pts.append(Vector2(cx, cz) + r)
		return pts
	# inner wall faces (belfry.gd _build_world): open runs, the band on the inner side; gaps at the south entrance
	# (x -2..2) and the vestry door (x 8, z -7..-12); the stair gate fills the north gap.
	for sg in [[Vector2(-8, 2), Vector2(-8, -20), Vector2(1, 0)], [Vector2(8, 2), Vector2(8, -7), Vector2(-1, 0)],
			[Vector2(8, -12), Vector2(8, -20), Vector2(-1, 0)], [Vector2(-8, 2), Vector2(-2, 2), Vector2(0, -1)],
			[Vector2(2, 2), Vector2(8, 2), Vector2(0, -1)], [Vector2(-8, -20), Vector2(8, -20), Vector2(0, 1)],
			[Vector2(8, -6), Vector2(14, -6), Vector2(0, -1)], [Vector2(8, -12), Vector2(14, -12), Vector2(0, 1)],
			[Vector2(14, -6), Vector2(14, -12), Vector2(-1, 0)]]:
		var a: Vector2 = sg[0] - Vector2(o.x, o.z)
		var b: Vector2 = sg[1] - Vector2(o.x, o.z)
		var nn: Vector2 = sg[2]
		for v in [a, b, b + nn * w, a, b + nn * w, a + nn * w]:
			st.add_vertex(Vector3(v.x, y, v.y))
	# nave piers: drums r 0.44 meet the water
	for pp in NAVE_PIERS:
		var pts := []
		for k in 14:
			var ang := TAU * k / 14.0
			pts.append(Vector2(pp[0] - o.x, pp[1] - o.z) + Vector2(cos(ang), sin(ang)) * 0.45)
		loop.call(pts, true)
	# brazier bases 0.8 m
	var braziers = belfry.get("BRAZIERS")
	if braziers == null:
		braziers = [Vector3(5.5, 0, -15), Vector3(-5.5, 0, -4), Vector3(-5.5, 0, -15)]
	for bz in braziers:
		loop.call(rect.call(bz.x - o.x, bz.z - o.z, 0.4, 0.4, 0.0), true)
	# floating pews (CSG boxes 3.2 x 0.25 x 0.7, children of the water)
	for c in water.get_children():
		var b := c as CSGBox3D
		if b == null or not is_equal_approx(b.size.x, 3.2):
			continue
		loop.call(rect.call(b.position.x, b.position.z, b.size.x * 0.5, b.size.z * 0.5, b.rotation_degrees.y), true)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.8, 0.84, 0.84, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.name = "Waterline"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_child(mi)
