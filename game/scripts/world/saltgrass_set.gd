class_name SaltgrassSet
extends RefCounted
## Saltgrass Downs (parallel sprint, World B): the field around the first waystone, dressed with World A's kit.
## An old walled pasture on the downs: uneven blended ground (grass / trodden dirt / old paving), dry-stone walls
## with fallen stretches, the ruin of a chapel (the greybox pillars, ramp, ledge, lane and room keep their
## colliders and get stone), rocks, wind-bent trees, hedges on the banks of the two sunken lanes, grass and pale
## flowers as MultiMesh, a soft overcast sky with haze. `build(scene)` is called by prologue.gd on main.tscn.

const TERRAIN := preload("res://shaders/world_terrain.gdshader")
const FLOWER := preload("res://shaders/world_flower.gdshader")
const FIELD := Rect2(-26, -40, 86, 62) # x -26..60, z -40..22: the walled pasture (flat, walkable)
const LANE_HALF := 4.0                  # half width of the sunken lanes north and south of it
const MASK_RECT := Rect2(-90, -90, 180, 180)
const MASK_PX := Vector2i(288, 288)
const ARENA := Vector2(0, -26)
## Scuffed patches on the fighting ground: arena-local (x, z) + radius (art09).
const SCUFFS := [Vector3(-3, 1, 2.0), Vector3(2.5, -2, 1.6), Vector3(4, 3, 2.3), Vector3(-1, -4.5, 1.8)]
const STONE_POS := Vector2(0, -8)
const WAYSTONE_BAND_R := 0.86   # corner of the bands round the shaft
const WAYSTONE_KEEP_OUT := 1.06 # round collider: bands + 0.2 m

static var _noise: FastNoiseLite

static func _n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 4107
		_noise.frequency = 0.02
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

## How far outside the walkable ground a point is (0 inside the pasture and the two lanes).
static func outside(x: float, z: float) -> float:
	var dx := maxf(maxf(FIELD.position.x - x, x - FIELD.end.x), 0.0)
	var dz := maxf(maxf(FIELD.position.y - z, z - FIELD.end.y), 0.0)
	var d := Vector2(dx, dz).length()
	d = minf(d, maxf(absf(x) - LANE_HALF, 0.0)) # the lanes run on between their banks, out of sight
	return d

## x = old paving, y = trodden dirt, z = shade (the mask of the terrain shader).
static func ground_at(x: float, z: float, foot := 0.35) -> Vector3:
	var p := Vector2(x, z)
	var wob := _n(x * 3.0 + 40.0, z * 3.0) * 0.9
	var dirt := 0.0
	# The two lanes and the trodden line from the south gate past the stone to the fighting ground.
	var lane := 1.0 - smoothstep(1.7, 3.1, absf(x + wob * 0.6))
	if z > 6.0 or z < -30.0:
		dirt = maxf(dirt, lane * (0.85 if absf(z) > 21.0 else 0.7))
	else:
		dirt = maxf(dirt, (1.0 - smoothstep(0.5, 1.6, absf(x + wob))) * 0.55)
	# The fighting ground (art09, LEAD 08 brief arena_notes 1-4): short grazed turf with four scuffed patches, not bare
	# blotchy earth.
	var ar := p.distance_to(ARENA)
	dirt = maxf(dirt, (1.0 - smoothstep(8.0, 12.5, ar + wob * 1.5)) * (0.12 + 0.2 * _n(x * 5.0, z * 5.0 + 9.0)))
	for sc in SCUFFS:
		var d := p.distance_to(ARENA + Vector2(sc.x, sc.y)) + wob * 0.35
		dirt = maxf(dirt, 0.35 * (1.0 - smoothstep(sc.z - 1.2, sc.z, d))) # art10: trodden turf, not scorch marks
	# Bare ground at the foot of the walls and banks.
	var out := outside(x, z)
	if out > 0.0:
		dirt = maxf(dirt, (1.0 - smoothstep(0.0, 2.2, out)) * foot) # art23a: the mask asks BANK_FOOT_MASK (0.15)
	var pave := 0.0
	pave = maxf(pave, 1.0 - smoothstep(2.3, 3.4, p.distance_to(STONE_POS) + wob * 0.5))
	# The chapel ruin: paved floors of the side aisle (the lane) and the round room.
	if x > 19.0 and x < 41.5 and z > 5.6 and z < 10.4:
		pave = maxf(pave, 0.9)
	if x > 42.6 and x < 57.2 and z > 0.6 and z < 15.4:
		pave = maxf(pave, 0.95)
	if x > 8.5 and x < 15.5 and z > 3.0 and z < 18.5:
		pave = maxf(pave, 0.55 + wob * 0.3)
	return Vector3(clampf(pave, 0, 1), clampf(dirt, 0, 1), 0.0)

static func height(x: float, z: float) -> float:
	var out := outside(x, z)
	if out <= 0.0:
		# Inside: gentle swells only where nothing needs a level floor (the collider stays flat).
		var g := ground_at(x, z)
		var free := (1.0 - clampf(g.x * 2.0 + g.y * 1.6, 0.0, 1.0))
		var edge := minf(minf(x - FIELD.position.x, FIELD.end.x - x), minf(z - FIELD.position.y, FIELD.end.y - z))
		if absf(x) < LANE_HALF + 1.0:
			edge = 0.0 if (z > FIELD.end.y - 1.0 or z < FIELD.position.y + 1.0) else edge
		return (_n(x * 4.0, z * 4.0) - 0.25) * 0.09 * free * clampf(edge / 3.0, 0.0, 1.0)
	# Outside: a bank straight away (the lanes are sunk between them), then the open downs rolling off.
	var bank := smoothstep(0.0, 4.5, out) * (1.7 + _n(x * 2.0 + 300.0, z * 2.0) * 0.8)
	var roll := smoothstep(3.0, 60.0, out)
	var hills := (_n(x * 0.55, z * 0.55 + 77.0) * 0.5 + 0.5) * 15.0 + _n(x * 1.6 + 500.0, z * 1.6) * 3.0
	return bank + roll * hills

static func build(scene: Node3D) -> Node3D:
	WorldKit.pale_x = -100000.0
	var root := Node3D.new()
	root.name = "SaltgrassSet"
	scene.add_child(root)
	_ground(scene, root)
	_stonework(scene, root)
	_waystone(scene, root)
	_green(root)
	_grass(root)
	_light(scene)
	return root

# ---------------------------------------------------------------- ground
static func _ground(scene: Node3D, root: Node3D) -> void:
	var lines: Array[float] = []
	var v := -72.0
	while v <= 72.01:
		lines.append(v)
		v += 2.0
	for far in [82.0, 95.0, 112.0, 135.0, 165.0, 205.0, 260.0]:
		lines.push_front(-far)
		lines.append(far)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := lines.size()
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = height(lines[ix], lines[iz])
	for iz in n - 1:
		for ix in n - 1:
			var c := [Vector3(lines[ix], hs[iz * n + ix], lines[iz]), Vector3(lines[ix + 1], hs[iz * n + ix + 1], lines[iz]),
				Vector3(lines[ix + 1], hs[(iz + 1) * n + ix + 1], lines[iz + 1]), Vector3(lines[ix], hs[(iz + 1) * n + ix], lines[iz + 1])]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(c[k])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	var img := Image.create(MASK_PX.x, MASK_PX.y, false, Image.FORMAT_RGB8)
	for py in MASK_PX.y:
		for px in MASK_PX.x:
			var wx := MASK_RECT.position.x + (px + 0.5) * MASK_RECT.size.x / MASK_PX.x
			var wz := MASK_RECT.position.y + (py + 0.5) * MASK_RECT.size.y / MASK_PX.y
			var g := ground_at(wx, wz, BANK_FOOT_MASK) # art23a A1.1: the pale bank-foot strip 0.35 -> 0.15, mask only
			# art22a A1 (ADDENDUM 1, QA21-02 road note): the trodden line from the south gate to the fight is 0.55 dirt
			# at its middle, right inside the shader's blend window (0.35-0.65 with +-0.25 noise), so it broke into brown
			# blotches; every road cell (dirt > 0.4) now shows as solid dirt (x2.7 past 0.4), the data (road_cell) is as before.
			var gv := g.y if g.y <= 0.4 else minf(1.0, 0.4 + (g.y - 0.4) * 2.7)
			img.set_pixel(px, py, Color(g.x, gv, gap_shade(wx, wz, g)))
	var m := ShaderMaterial.new()
	m.shader = TERRAIN
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("mask_rect", Vector4(MASK_RECT.position.x, MASK_RECT.position.y, MASK_RECT.size.x, MASK_RECT.size.y))
	for s in ["grass", "dirt", "cobble"]:
		m.set_shader_parameter(s + "_tex", WorldKit.tex(s + "_ar"))
		m.set_shader_parameter(s + "_n", WorldKit.tex(s + "_n"))
	# Salt-bleached: grey-green grass, pale chalky earth, old grey paving.
	# art21 P2.1 (spec 21, gap 4.2: the ground between the tufts read as olive soil): the grass ground takes the turf's own
	# mean colour, read from the field look frames (GROUND_TINT), and a fine blade streak (BLADE_DETAIL), so tuft and
	# ground read as one cover; mottle 0.5 -> 0.35. Was grass_tint (0.43, 0.5, 0.33).
	m.set_shader_parameter("grass_tint", GROUND_TINT)
	m.set_shader_parameter("grass_tint2", Vector3(0.56, 0.54, 0.37)) # straw drifts in the turf
	m.set_shader_parameter("mottle", 0.35) # art09 (arena_notes 2-3): 0.8 left dark blotches on the fighting ground
	m.set_shader_parameter("blade_detail", BLADE_DETAIL)
	m.set_shader_parameter("dirt_tint", Vector3(0.8, 0.76, 0.68))
	m.set_shader_parameter("cobble_tint", Vector3(0.74, 0.75, 0.76))
	m.set_shader_parameter("pale_x", -100000.0)
	mi.material_override = m
	root.add_child(mi)
	# The greybox slab goes; a wide level floor carries everything (the ground above only swells by centimetres).
	var old := scene.get_node_or_null("Level/Ground") as CSGBox3D
	if old:
		old.visible = false
	_solid(root, Vector3(0, -0.5, 0), Vector3(400, 1, 400), 0.0, "GroundBody")
	# Nobody climbs the banks: unseen walls along the pasture walls and the lane banks.
	var f := FIELD
	var t := 0.6
	_solid(root, Vector3(f.position.x - t, 3, f.get_center().y), Vector3(1.2, 6, f.size.y + 2), 0.0, "EdgeW")
	_solid(root, Vector3(f.end.x + t, 3, f.get_center().y), Vector3(1.2, 6, f.size.y + 2), 0.0, "EdgeE")
	for zz in [f.position.y - t, f.end.y + t]:
		_solid(root, Vector3((f.position.x - LANE_HALF) * 0.5, 3, zz), Vector3(-LANE_HALF - f.position.x, 6, 1.2), 0.0, "EdgeA")
		_solid(root, Vector3((f.end.x + LANE_HALF) * 0.5, 3, zz), Vector3(f.end.x - LANE_HALF, 6, 1.2), 0.0, "EdgeB")
	for sx in [-1.0, 1.0]:
		_solid(root, Vector3(sx * (LANE_HALF + t), 3, 44), Vector3(1.2, 6, 44), 0.0, "LaneS")
		_solid(root, Vector3(sx * (LANE_HALF + t), 3, -53), Vector3(1.2, 6, 26), 0.0, "LaneN")
	_solid(root, Vector3(0, 3, 66.6), Vector3(10, 6, 1.2), 0.0, "LaneEndS")
	_solid(root, Vector3(0, 3, -66.6), Vector3(10, 6, 1.2), 0.0, "LaneEndN")

static func _solid(parent: Node3D, center: Vector3, size: Vector3, yaw_deg := 0.0, body_name := "Solid") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body, true)
	body.position = center
	body.rotation.y = deg_to_rad(yaw_deg)
	return body

# ---------------------------------------------------------------- masonry (merged: one mesh per material)
## Adds a box to a SurfaceTool (flat normals, no UVs: world_surface needs none).
static func add_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var w := Vector3.ZERO
			w[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := nn * h[axis]
			var q := [c - u - w, c + u - w, c + u + w, c - u + w]
			var order := [0, 2, 1, 0, 3, 2] if sgn > 0.0 else [0, 1, 2, 0, 2, 3]
			for i in order:
				st.set_normal((xf.basis * nn).normalized())
				st.add_vertex(xf * q[i])

static func xf(pos: Vector3, yaw_deg := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw_deg), deg_to_rad(tilt.z))), pos)

static func commit(parent: Node3D, st: SurfaceTool, mat: Material, mesh_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi

## A dry-stone wall from a to b in uneven stretches, some fallen (rubble only). Blocks go into `st`, cap stones into `cap`.
static func _wall_run(st: SurfaceTool, cap: SurfaceTool, rng: RandomNumberGenerator, a: Vector3, b: Vector3, base_h := 1.1) -> void:
	var d := b - a
	var length := d.length()
	var dir := d / length
	var yaw := rad_to_deg(atan2(-dir.z, dir.x))
	var at := 0.0
	while at < length - 0.2:
		var seg := minf(rng.randf_range(3.0, 7.0), length - at)
		var mid := a + dir * (at + seg * 0.5)
		if rng.randf() < 0.14 and seg > 2.0:
			# A fallen stretch: a low stump and stones spilled either side.
			add_box(st, xf(mid + Vector3(0, 0.2, 0), yaw), Vector3(seg, 0.4, 0.75))
			for k in 6:
				var o := Vector3(rng.randf_range(-seg * 0.45, seg * 0.45), 0, rng.randf_range(-1.3, 1.3))
				var s := rng.randf_range(0.25, 0.5)
				add_box(cap, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * 6.0, rng.randf())), mid + Basis(Vector3.UP, deg_to_rad(yaw)) * o + Vector3(0, s * 0.3, 0)), Vector3(s * 1.4, s, s))
		else:
			var hh := base_h + rng.randf_range(-0.18, 0.2)
			add_box(st, xf(mid + Vector3(0, hh * 0.5 - 0.1, 0), yaw + rng.randf_range(-1.2, 1.2)), Vector3(seg + 0.05, hh + 0.2, 0.7 + rng.randf_range(-0.05, 0.08)))
			# Cap stones on edge, in short runs so the top line is ragged.
			var c := 0.0
			while c < seg - 0.3:
				var cl := minf(rng.randf_range(0.5, 1.4), seg - c)
				if rng.randf() < 0.85:
					add_box(cap, xf(a + dir * (at + c + cl * 0.5) + Vector3(0, hh + rng.randf_range(0.04, 0.1), 0), yaw, Vector3(0, 0, rng.randf_range(-6, 6))), Vector3(cl - 0.04, rng.randf_range(0.14, 0.26), 0.82))
				c += cl
		at += seg

static func _stonework(scene: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2204
	var wall := WorldKit.surface("stone", 0.6, Color(0.8, 0.8, 0.78), {"grime": 0.5, "grime_height": 0.8, "moss": 0.5, "macro": 0.3})
	var capm := WorldKit.surface("stone", 0.9, Color(0.68, 0.68, 0.68), {"grime": 0.0, "moss": 0.62})
	var ruin := WorldKit.surface("stone", 0.42, Color(0.86, 0.85, 0.82), {"grime": 0.55, "grime_height": 1.6, "moss": 0.4, "macro": 0.32})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ru := SurfaceTool.new()
	ru.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The pasture walls (gaps where the two lanes come in) and the lane mouths.
	var f := FIELD
	_wall_run(st, cap, rng, Vector3(f.position.x, 0, f.position.y), Vector3(f.position.x, 0, f.end.y))
	_wall_run(st, cap, rng, Vector3(f.end.x, 0, f.position.y), Vector3(f.end.x, 0, f.end.y))
	for zz in [f.position.y, f.end.y]:
		_wall_run(st, cap, rng, Vector3(f.position.x, 0, zz), Vector3(-LANE_HALF - 0.4, 0, zz))
		_wall_run(st, cap, rng, Vector3(LANE_HALF + 0.4, 0, zz), Vector3(f.end.x, 0, zz))
		for sx in [-1.0, 1.0]: # gate piers
			add_box(ru, xf(Vector3(sx * (LANE_HALF + 0.3), 0.85, zz), rng.randf_range(-4, 4)), Vector3(0.9, 1.9, 0.9))
			add_box(cap, xf(Vector3(sx * (LANE_HALF + 0.3), 1.88, zz), rng.randf_range(-8, 8)), Vector3(1.1, 0.18, 1.1))
	# The greybox blocks of the chapel ruin: same colliders, real stone, broken tops, fallen blocks around.
	for path in ["Level/Pillar1", "Level/Pillar2", "Level/Pillar3", "Level/Ramp", "Level/Ledge", "CameraZones/LaneBackWall",
			"CameraZones/LaneStep1", "CameraZones/LaneStep2", "CameraZones/RoomWallN", "CameraZones/RoomWallS",
			"CameraZones/RoomWallE", "CameraZones/RoomPillar"]:
		var b := scene.get_node_or_null(path) as CSGBox3D
		if b == null:
			continue
		b.material = WorldKit.surface("cobble", 0.4, Color(0.7, 0.71, 0.72), {"grime": 0.2, "moss": 0.35}) if path.ends_with("Ramp") else ruin
		var t := b.global_transform
		var s := b.size
		var top := t * Vector3(0, s.y * 0.5, 0)
		var yaw := rad_to_deg(t.basis.get_euler().y)
		if path.ends_with("Ramp"):
			# The fallen stair: stepped footings under the slab so it does not hang in the air.
			for dz in [-0.6, 0.6, 1.8, 3.0]:
				var hh0: float = (t * Vector3(0, -s.y * 0.5, dz)).y
				if hh0 > 0.2:
					add_box(ru, xf(Vector3(t.origin.x + rng.randf_range(-0.1, 0.1), hh0 * 0.5 - 0.03, t.origin.z + dz * 0.94), rng.randf_range(-2, 2)), Vector3(s.x - 0.5 + rng.randf_range(-0.2, 0.2), hh0, 1.25))
		elif path.contains("Pillar"):
			# A pier: plinth, a string course, a broken crown, fallen blocks at its foot.
			add_box(ru, xf(Vector3(top.x, 0.2, top.z), yaw), Vector3(s.x + 0.5, 0.4, s.z + 0.5))
			add_box(cap, xf(Vector3(top.x, minf(2.2, top.y - 0.6), top.z), yaw), Vector3(s.x + 0.16, 0.16, s.z + 0.16))
			for k in 3:
				var w := rng.randf_range(0.5, 0.95)
				add_box(ru, xf(top + Vector3(rng.randf_range(-0.35, 0.35), w * 0.4 - 0.05, rng.randf_range(-0.35, 0.35)), yaw + rng.randf_range(-12, 12), Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))), Vector3(w, w * 0.8, w * rng.randf_range(0.7, 1.1)))
			for k in 5:
				var a := rng.randf() * TAU
				var r := rng.randf_range(1.5, 2.6)
				var w := rng.randf_range(0.35, 0.7)
				add_box(ru if k % 2 == 0 else cap, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 6.0, rng.randf_range(-0.3, 0.3))), Vector3(top.x + cos(a) * r, w * 0.3, top.z + sin(a) * r)), Vector3(w * 1.5, w * 0.75, w))
		elif s.x > 8.0 or s.z > 8.0:
			# A wall: ragged courses along its top.
			var along := Vector3(1, 0, 0) if s.x > s.z else Vector3(0, 0, 1)
			var length := maxf(s.x, s.z)
			var thick := minf(s.x, s.z)
			var c := -length * 0.5
			while c < length * 0.5 - 0.2:
				var cl := minf(rng.randf_range(0.7, 1.9), length * 0.5 - c)
				var hh := rng.randf_range(0.0, 0.55) if s.y < 1.5 else rng.randf_range(0.0, 1.2)
				if hh > 0.12:
					add_box(ru, t * xf(along * (c + cl * 0.5) + Vector3(0, s.y * 0.5 + hh * 0.5 - 0.02, 0), rng.randf_range(-2, 2)), Vector3(cl if s.x > s.z else thick * 0.96, hh, thick * 0.96 if s.x > s.z else cl))
				c += cl
		elif path.ends_with("Ledge"):
			# The tower stump: a plinth course, broken parapet on three sides.
			add_box(ru, xf(Vector3(top.x, 0.25, top.z)), Vector3(s.x + 0.5, 0.5, s.z + 0.5))
			add_box(cap, xf(Vector3(top.x, top.y - 0.35, top.z)), Vector3(s.x + 0.14, 0.18, s.z + 0.14))
			for side in [[Vector3(-1, 0, 0), s.z], [Vector3(1, 0, 0), s.z], [Vector3(0, 0, 1), s.x]]:
				var nrm: Vector3 = side[0]
				var run: float = side[1]
				var c2 := -run * 0.5
				while c2 < run * 0.5 - 0.2:
					var cl2 := minf(rng.randf_range(0.6, 1.4), run * 0.5 - c2)
					var hh2 := rng.randf_range(-0.3, 0.7)
					if hh2 > 0.12:
						var tang := Vector3(nrm.z, 0, nrm.x)
						add_box(ru, xf(top + nrm * (s.x * 0.5 - 0.2) + tang * (c2 + cl2 * 0.5) + Vector3(0, hh2 * 0.5, 0)), Vector3(0.4 if nrm.x != 0.0 else cl2, hh2, cl2 if nrm.x != 0.0 else 0.4))
					c2 += cl2
	# Fallen stones and a broken arch foot between the piers; all low, none in the way of the paths.
	for r in [[Vector3(6.5, 0, -1.5), 0.8], [Vector3(11.8, 0, -6.2), 0.6], [Vector3(-12.5, 0, -9.5), 0.7], [Vector3(-8.2, 0, 11.5), 0.9],
			[Vector3(17.0, 0, 4.5), 0.7], [Vector3(41.5, 0, 12.0), 0.8], [Vector3(22.5, 0, 11.6), 0.6], [Vector3(36.0, 0, 4.2), 0.7]]:
		for k in 3:
			var w: float = r[1] * rng.randf_range(0.6, 1.1)
			var p: Vector3 = r[0] + Vector3(rng.randf_range(-0.9, 0.9), w * 0.3, rng.randf_range(-0.9, 0.9))
			add_box(ru if k != 1 else cap, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * 6.0, rng.randf_range(-0.25, 0.25))), p), Vector3(w * 1.5, w * 0.7, w))
	commit(root, st, wall, "Walls")
	commit(root, cap, capm, "WallCaps")
	commit(root, ru, ruin, "Ruin")
	# Boulders and outcrops (kit rocks): big ones are solid, kept off the paths and the fighting ground.
	for r in [[Vector3(-17.0, 0, 3.0), 2.6, true], [Vector3(-19.5, 0, -22.0), 3.2, true], [Vector3(18.5, 0, -17.0), 2.4, true],
			[Vector3(30.0, 0, -30.0), 3.6, true], [Vector3(46.0, 0, -18.0), 2.8, true], [Vector3(-14.0, 0, 17.0), 2.0, true],
			[Vector3(24.0, 0, 17.5), 1.8, true], [Vector3(6.0, 0, 16.5), 1.1, false], [Vector3(-4.5, 0, -15.5), 0.9, false],
			[Vector3(15.5, 0, -30.5), 1.3, false], [Vector3(-15.5, 0, -33.0), 1.6, false], [Vector3(-34.0, 0, -8.0), 4.5, false],
			[Vector3(70.0, 0, 6.0), 5.0, false], [Vector3(-9.5, 0, 46.0), 3.0, false], [Vector3(10.5, 0, -52.0), 3.4, false],
			[Vector3(38.0, 0, 30.0), 4.0, false], [Vector3(-10.0, 0, -50.0), 2.6, false]]:
		var p: Vector3 = r[0]
		p.y = height(p.x, p.z) - 0.12 * float(r[1])
		var kind: String = ["rock_moss_2", "rock_1", "rock_4"][int(absf(p.x) * 3.0 + absf(p.z)) % 3]
		WorldKit.spawn(root, kind, p, p.x * 41.0 + p.z * 13.0, r[1], {"collide": r[2], "shrink": 0.7})

# ---------------------------------------------------------------- the waystone
static func _waystone(scene: Node3D, root: Node3D) -> void:
	var w := scene.get_node_or_null("Level/Waystone") as CSGCylinder3D
	if w == null:
		return
	w.material = WorldKit.surface("stone", 0.55, Color(0.74, 0.76, 0.8), {"grime": 0.5, "grime_height": 1.4, "moss": 0.45, "macro": 0.35})
	var base := Vector3(w.global_position.x, 0, w.global_position.z)
	var n := Node3D.new()
	n.name = "WaystoneDressing"
	root.add_child(n)
	n.position = base
	var step := WorldKit.surface("stone", 0.7, Color(0.7, 0.7, 0.7), {"grime": 0.2, "moss": 0.55})
	# Eval 07 SHOULD 1: the CSG shaft's own collider is a 0.7 m hexagon (flats at 0.61 m), but the bands cut round
	# it reach 0.86 m at their corners and Teo's jump put a knee and an arm into the stone. A round body 0.2 m
	# outside the bands keeps his capsule off the dressed shaft; the upper step lies inside it, the lower step is a
	# low paving ring he stands on (top at 5 cm, so no feet sunk in stone).
	WorldKit.round_collider(root, base, WAYSTONE_KEEP_OUT, 3.2, "WaystoneBody")
	for d in [[1.75, 0.05, 0.025], [1.12, 0.2, 0.15]]:
		var cm := CylinderMesh.new()
		cm.top_radius = d[0] - 0.06
		cm.bottom_radius = d[0]
		cm.height = d[1]
		cm.radial_segments = 6
		cm.rings = 1
		var mi := WorldKit._mesh(n, cm, step, Vector3(0, d[2], 0), Vector3(0, deg_to_rad(30.0 if d[0] > 1.5 else 0.0), 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bands cut round the shaft and a cap stone; an iron cradle holds the lamp.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in [0.62, 2.35]:
		add_box(st, xf(Vector3(0, y, 0)), Vector3(1.3, 0.12, 1.12))
		add_box(st, xf(Vector3(0, y, 0), 60.0), Vector3(1.3, 0.12, 1.12))
		add_box(st, xf(Vector3(0, y, 0), 120.0), Vector3(1.3, 0.12, 1.12))
	add_box(st, xf(Vector3(0, 3.02, 0)), Vector3(1.0, 0.1, 1.0))
	add_box(st, xf(Vector3(0, 3.02, 0), 45.0), Vector3(1.0, 0.1, 1.0))
	commit(n, st, step, "Bands")
	var iron := WorldKit.metal(Color(0.16, 0.15, 0.15))
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		var rod := CylinderMesh.new()
		rod.top_radius = 0.02
		rod.bottom_radius = 0.025
		rod.height = 0.86
		rod.radial_segments = 5
		WorldKit._mesh(n, rod, iron, Vector3(cos(a) * 0.4, 3.45, sin(a) * 0.4), Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.33
	ring.outer_radius = 0.39
	ring.rings = 14
	ring.ring_segments = 6
	WorldKit._mesh(n, ring, iron, Vector3(0, 3.86, 0))
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.2
	tip.height = 0.32
	tip.radial_segments = 6
	WorldKit._mesh(n, tip, iron, Vector3(0, 4.03, 0))
	# Smaller marker stones leaning round it (visual only, well clear of where people stand and talk).
	var lean := SurfaceTool.new()
	lean.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in [[205.0, 4.4, 0.95], [250.0, 4.0, 0.6], [300.0, 4.6, 1.2], [345.0, 4.1, 0.5], [150.0, 4.7, 0.8], [100.0, 4.3, 0.45]]:
		var a := deg_to_rad(m[0])
		var hh: float = m[2]
		add_box(lean, Transform3D(Basis.from_euler(Vector3(sin(a * 3.0) * 0.18, a, cos(a * 5.0) * 0.14)), Vector3(cos(a) * m[1], hh * 0.45, sin(a) * m[1])), Vector3(0.5, hh, 0.36))
	commit(n, lean, w.material, "MarkerStones")

# ---------------------------------------------------------------- trees, hedges
static func _green(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 918
	var tints := [Color(0.62, 0.66, 0.52), Color(0.58, 0.63, 0.52), Color(0.7, 0.69, 0.52), Color(0.56, 0.61, 0.54)]
	# A few old trees inside the walls, in the corners, off every path.
	for t in [[Vector3(-21.0, 0, 16.5), 4.2], [Vector3(-22.0, 0, -35.0), 3.6], [Vector3(55.0, 0, -34.0), 4.4], [Vector3(40.5, 0, -8.0), 3.4],
			[Vector3(21.0, 0, -36.0), 3.0], [Vector3(-20.0, 0, -6.0), 3.2]]:
		WorldKit.tree(root, "commontree_3" if int(t[0].x) % 2 == 0 else "commontree_1", t[0], rng.randf() * 360.0, t[1], tints[rng.randi() % 4], false)
	# The downs beyond: lone trees and small stands, fewer and cheaper with distance.
	var placed: Array[Vector3] = []
	var tries := 0
	while placed.size() < 22 and tries < 600:
		tries += 1
		var p := Vector3(rng.randf_range(-70, 100), 0, rng.randf_range(-90, 75))
		var out := outside(p.x, p.z)
		if out < 5.0 or out > 55.0:
			continue
		var ok := true
		for q in placed:
			if q.distance_to(p) < 9.0:
				ok = false
				break
		if not ok:
			continue
		p.y = height(p.x, p.z) - 0.15
		placed.append(p)
		WorldKit.tree(root, "commontree_1" if placed.size() % 3 == 0 else "commontree_3", p, rng.randf() * 360.0, rng.randf_range(3.0, 4.8), tints[rng.randi() % 4], true)
	# Hedges on the lane banks (the lanes are hollow ways) and bushes along the foot of the walls.
	var n := 0
	for zz in [26.0, 31.5, 37.0, 43.0, 48.5, 54.0, 60.0, -44.0, -49.5, -55.0, -61.0]:
		for sx in [-1.0, 1.0]:
			n += 1
			var p := Vector3(sx * (LANE_HALF + rng.randf_range(2.6, 3.8)), 0, zz + rng.randf_range(-1.2, 1.2))
			p.y = height(p.x, p.z) - 0.1
			WorldKit.bush(root, "bush_1" if n % 2 == 0 else "bush_2", p, rng.randf() * 360.0, rng.randf_range(1.5, 2.3), tints[n % 4])
	for b in [Vector3(-24.6, 0, 8.0), Vector3(-24.4, 0, -14.0), Vector3(-24.5, 0, -28.5), Vector3(58.6, 0, -24.0), Vector3(58.5, 0, 19.0),
			Vector3(14.0, 0, 20.6), Vector3(31.0, 0, 20.7), Vector3(-13.0, 0, 20.5), Vector3(-12.0, 0, -38.6), Vector3(27.0, 0, -38.5),
			Vector3(44.0, 0, -38.7), Vector3(19.4, 0, 4.2), Vector3(42.0, 0, 16.6)]:
		n += 1
		WorldKit.bush(root, "bush_1" if n % 2 == 0 else "bush_2", b, rng.randf() * 360.0, rng.randf_range(1.2, 1.9), tints[n % 4])

## `planes` cards crossed through one root. Two for long grass (seen from the side); three narrow ones for short turf,
## which the orbit camera looks down on: two short crossed cards read as an "X" from above, three as a clump.
static func _tuft_mesh(planes := 2, width := 1.0, tall := 0.55) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in planes:
		var a := k * PI / planes + 0.2
		var ax := Vector3(cos(a), 0, sin(a)) * width * 0.5
		var lean := Vector3(-sin(a), 0, cos(a)) * (0.12 * tall if planes > 2 else 0.0) * (1.0 if k % 2 == 0 else -1.0)
		var c := [-ax, ax, ax + Vector3(0, tall, 0) + lean, -ax + Vector3(0, tall, 0) + lean]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.set_color(Color(1, 1, 1, 1.0 - uv[i].y))
			st.add_vertex(c[i])
	return st.commit()

## art10: long saltgrass as real geometry, not alpha cards: `blades` thin pointed blades rooted on a small disc, each
## leaning outward 8-28 deg and curving (the middle row is pushed out by 35 % of the tip's offset). Same footprint as
## `_tuft_mesh()` at scale 1 (<= 1.0 m wide, 0.55 m tall), so the instance transforms stay as they are. 3 tris a blade.
## COLOR.a = height fraction (0 root, 1 tip) for the sway; UV.y 1 at the root -> 0 at the tip (root_dark uses it).
static func _blade_tuft_mesh(blades := 20, width := 1.0, tall := 0.55, thick := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := width * 0.5
	for k in blades:
		var a := deg_to_rad(k * 360.0 / blades + rng.randf_range(-12.0, 12.0))
		var dir := Vector3(cos(a), 0, sin(a))
		var r0 := rng.randf_range(0.06, 0.40) * width
		var root := dir * r0
		var h := tall * rng.randf_range(0.55, 1.0)
		var lean := deg_to_rad(rng.randf_range(8.0, 28.0))
		var out := minf(h * tan(lean), maxf(0.02, reach - r0))
		var tip := root + dir * out + Vector3(0, h, 0)
		var mid := root + dir * (out * (0.55 + 0.35)) + Vector3(0, h * 0.55, 0) # bowed: pushed out by 35 % of the tip's offset
		var tw := deg_to_rad(rng.randf_range(-30.0, 30.0))
		var tan_ := Vector3(-dir.z, 0, dir.x).rotated(Vector3.UP, tw)
		var r_l := root - tan_ * 0.018 * thick # art11: thinner (0.030 / 0.021 in art10), 20 blades a tuft
		var r_r := root + tan_ * 0.018 * thick
		var m_l := mid - tan_ * 0.013 * thick
		var m_r := mid + tan_ * 0.013 * thick
		var vs := [r_l, r_r, m_r, r_l, m_r, m_l, m_l, m_r, tip]
		var fy := [0.0, 0.0, 0.55, 0.0, 0.55, 0.55, 0.55, 0.55, 1.0]
		var fx := [0.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.5]
		for i in vs.size():
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(fx[i], 1.0 - fy[i]))
			st.set_color(Color(1, 1, 1, fy[i] * h / tall))
			st.add_vertex(vs[i])
	return st.commit()

## A low clump that lies outward from its middle (sedge, plantain, trodden turf): blades fan out a hand above the
## ground, so it reads as a plant from above as well (upright crossed cards turn into thin "X" marks from a high camera).
static func _rosette_mesh(blades := 7, reach := 0.46, lift := 0.15, width := 0.36) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in blades:
		var a := TAU * k / blades + (0.31 if k % 2 == 0 else 0.0)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * width * 0.5
		var r := reach * (1.0 if k % 2 == 0 else 0.7)
		var up := Vector3(0, lift * (1.0 if k % 2 == 0 else 1.7), 0)
		var c := [-side * 0.45 - dir * 0.03, side * 0.45 - dir * 0.03, dir * r + side + up, dir * r - side + up]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.set_color(Color(1, 1, 1, (1.0 - uv[i].y) * 0.35))
			st.add_vertex(c[i])
	return st.commit()

static func _cover(root: Node3D, node_name: String, mesh: Mesh, tf: Array[Transform3D], cols: Array[Color], mat: Material, box: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = tf.size()
	for i in tf.size():
		mm.set_instance_transform(i, tf[i])
		mm.set_instance_color(i, cols[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = box
	root.add_child(inst)
	return inst

## The colour of a plant at a spot: drifts of olive, straw and grey-green a few metres across (the same noise the
## terrain shader's `mottle` uses is not needed: any slow change breaks the single flat green).
static func cover_tint(x: float, z: float, rng: RandomNumberGenerator) -> Color:
	var d := _n(x * 0.9 + 40.0, z * 0.9 - 17.0) * 0.5 + 0.5
	var w := _n(x * 0.33 - 9.0, z * 0.33 + 71.0) * 0.5 + 0.5
	var c := Color(0.86, 0.9, 0.74).lerp(Color(1.12, 1.02, 0.78), smoothstep(0.42, 0.72, d)) # olive -> straw
	c = c.lerp(Color(0.8, 0.92, 0.86), smoothstep(0.55, 0.85, w) * 0.6) # grey-green hollows
	var v := rng.randf_range(0.86, 1.1)
	return Color(c.r * v, c.g * v, c.b * v, 1.0)

## art21 P2 (spec 21 MAIN P2, gap 4.2; BRIEF notes 1-3). Ground: GROUND_TINT, BLADE_DETAIL (spec cap 0.25).
## Read from today's lit field frame (iter_21/visual/today/fight.png, downs_measure boxes, main_work/turf_vs_ground.py):
## turf blades (g - r > 0.05) mean rgb (0.348, 0.426, 0.161) = hue 78 deg; the bare ground (0.469, 0.431, 0.312) = hue
## 46 deg (brown soil). The ground takes the turf's hue (75 deg) at the ground's own value and saturation (0.35: the
## ruler's guard is 0.15-0.40 and LEAD 20 says not to push the colour up): on-screen x (0.876, 1.044, 0.939) on (0.43, 0.5, 0.33).
const GROUND_TINT := Vector3(0.377, 0.522, 0.31)
const BLADE_DETAIL := 0.2
## Turf: the first TURF_BASE tufts are placed over the whole pasture as before; the extra up to TURF_MAX only within
## TURF_NEAR m of the roads, the lanes and the fighting ground's edge, where the chase camera looks.
const TURF_BASE := 24000
const TURF_MAX := 40000
const TURF_NEAR := 18.0
const PARTNER_CHANCE := 0.7    # was 0.45: clumps that touch
const PARTNER_OFF := 0.25      # was 0.38 m
## Long saltgrass: a drift wherever the patch noise is >= LONG_PATCH (was 0.4: ~ +30 % area); each tuft's top stands
## LONG_H m (knee to mid-thigh on Teo, 1.7 m; was ~0.3-0.45 m beside him), never on a road cell, never within
## LONG_KEEP m of the fighting ground (readability, as before). _blade_tuft_mesh() stands 0.55 m at y scale 1.
const LONG_PATCH := 0.3
const LONG_H := Vector2(0.45, 0.75)
## art22a A1 (ADDENDUM 1, QA21-05: hares spawned inside long saltgrass; arena spawn ring 5.5-11 m): 7 -> 12 m. Applied as
## a filter AFTER the placement loop, which still rejects at LONG_KEEP_LOOP: the random stream stays the same, so every
## long tuft outside 12 m (and all turf) stands exactly where it stood in round 21 (MAIN's pack spots are checked
## against cover_layout()["tf"]).
const LONG_KEEP := 12.0
const LONG_KEEP_LOOP := 7.0
const BLADE_TALL := 0.55
## art22a A1 (spec 22 PARALLEL A1, gap 4.2, third round): NEAR blades, a new cover layer (cover_layout()["near"]) of
## knee-high blade tufts on the ground the chase camera looks at: path_dist() <= NEAR_BAND, the walled pasture west of
## NEAR_WEST_X (downs_west's ruler boxes are 61 % beyond the band) and within NEAR_STONE_R of the stone (the first view
## after the kindle). Never on a road cell, never within NEAR_ARENA_KEEP m of the fighting ground (it keeps its grazed
## turf), never within NEAR_STONE_KEEP m of the stone, never within PACK_CLEAR m of a field pack's indicative spot (the
## Pale graze it short: packs stand on short ground, BRIEF note 5). Jittered grid at NEAR_DENSITY per m2, top of a tuft
## NEAR_H m (never above 0.45: the hares stand 0.9 m), LIGHT blades (value x NEAR_LIFT of the cover tint) with dark
## roots, over the dark gaps of the ground (GAP_NEAR below). Split into NEAR_CHUNK-m bands along z, each drawn only within
## NEAR_RANGE m (visibility_range_end).
const NEAR_BAND := 12.0
const NEAR_WEST_X := -14.0
const NEAR_STONE_R := 22.0
const NEAR_ARENA_KEEP := 8.0
const NEAR_STONE_KEEP := 2.5
const PACK_CLEAR := 3.5
## The field-pack centres (field_packs.gd PACKS "c"): copied, not read, so neither file needs the other; a moved pack
## only means its clearing stays where the pack was (the blades never block a member's spot).
## art23a (spec 23 contract + ADDENDUM 1, QA22-01 / QA22-05): W1 (-25, 2) -> (-20, 0), S1 (-16, 20) -> (-9, 18); E1, S2 stay.
## Inside a clearing no near blade and (art23a) no long tuft either: the Pale graze it short.
const PACK_CLEARINGS := [Vector2(-20, 0), Vector2(20, -16), Vector2(-9, 18), Vector2(0, 42)]
## art23a (ADDENDUM 1, QA22-05: E1 sat under the long grass seen from the stone): two sight lanes from the stone to the
## W1 and E1 clearings. From SIGHT_FROM m out to the clearing, no LONG tuft (and no flower of its drift) within SIGHT_R m
## of the segment, and the near blades there stand <= SIGHT_NEAR_H m. Nothing else about the drifts changes.
const SIGHT_LANES := [Vector2(-20, 0), Vector2(20, -16)]
const SIGHT_R := 1.5
const SIGHT_FROM := 6.0
const SIGHT_NEAR_H := 0.30
const NEAR_DENSITY := 2.2
const NEAR_H := Vector2(0.25, 0.45)
const NEAR_BLADES := 12
const NEAR_WIDE := 0.62
const NEAR_THICK := 1.6         # blade width x the long tufts' (0.036 m -> 0.058 m at the root)
const NEAR_LIFT := 1.17         # x (0.94-1.06) per tuft = value x 1.10-1.24 of the cover tint (spec 1.10-1.25)
const NEAR_MAX := 11000 # art23a: 9000 -> 11000 (the bank / far-west extra; the first grid never reaches it)
const NEAR_CHUNK := 20.0
const NEAR_RANGE := 36.0
const NEAR_SPLIT_X := -2.0     # chunks: NEAR_CHUNK-m bands along z, each split in two at this x (a view along x culls the far half)
const NEAR_TURF_DROP := 0.55    # share of the short turf dropped under the near blades (it adds nothing there; prims)
## Dark gaps (spec 22 A1.2): the terrain mask's B ("shade") channel, col *= 1 - B * 0.55 in world_terrain.gdshader. On
## grass inside the near zone the ground value goes x GAP_NEAR, elsewhere on the pasture's grass x GAP_FAR (linear
## albedo); roads (paving / trodden dirt) keep their value. A slow mask (0.6 m a pixel, linear filter): no ground noise.
const GAP_NEAR := 0.72
const GAP_FAR := 0.85
## The fighting ground (r < 8 m) keeps grazed turf only (spec 22 A1.1), but 70 % of fd_road_north's ruler blocks lie on
## it: its ring of grazed tufts goes 2900 -> ARENA_RING (same 5-9 cm tufts, the extra ones placed after all the others),
## lighter (x ARENA_TURF_LIFT) over ground with the dark gaps (inside ARENA_GAP_R m the light trodden turf (dirt < 0.36)
## counts as grass for the gaps; the trodden line itself (dirt >= 0.42) keeps its value).
const ARENA_RING := 5800
## art23a A1.2 (spec 23 A1.2, side_a 22 "Next"): the x1.25 lift made the ring read as lime dots over dark ground. Lift
## 1.25 -> 1.05; the extra ring tufts (index >= ARENA_RING_CARDS, the ones round 22 added last) are short BLADE tufts
## (GRAZE_H m, "GrazeBlades", own MultiMesh) instead of cards: grazed short grass, not a grid of dots.
const ARENA_TURF_LIFT := 1.05
const ARENA_RING_CARDS := 2900
const GRAZE_H := Vector2(0.06, 0.09)
const GRAZE_BLADES := 5  # 15 tris a tuft: +26 k tris on arena views (2900 cards x 6 tris go)
## art23a A1.1 (spec 23 A1.1, granted): the bank-foot dirt written into the terrain MASK only (ground_at() keeps 0.35).
const BANK_FOOT_MASK := 0.15
## art23a A1.1 / A1.4: banks and the far west. Near blades on a bank (outside() > 0) stand BANK_H; an extra jittered grid
## (own seed: no other layer moves) adds EXTRA_DENSITY per m2 on the bank faces (0 < outside() <= BANK_OUT) and
## EXTRA_DENSITY * FAR_WEST_SHARE in the walled pasture west of FAR_WEST_X (downs_west's far rows: blades 1-2 px wide there),
## where the tufts stand FAR_H.
const BANK_H := Vector2(0.38, 0.45)
const BANK_OUT := 5.0
const EXTRA_DENSITY := 1.4
const FAR_WEST_X := -18.0
const FAR_WEST_SHARE := 0.47
const FAR_H := Vector2(0.36, 0.45)
const ARENA_GAP_R := 12.5

## A road cell: paving or trodden dirt (the turf's own rule since art05).
static func road_cell(x: float, z: float) -> bool:
	var g := ground_at(x, z)
	return g.x > 0.25 or g.y > 0.4

## Distance to the nearest road / lane / the fighting ground's edge, for TURF_NEAR (cheap: the lanes run along x = 0,
## the trodden line from the south gate to the fight too; the fighting ground is a disc of ~10 m round ARENA).
static func path_dist(x: float, z: float) -> float:
	var d := absf(x) - 2.4
	var ar := absf(Vector2(x, z).distance_to(ARENA) - 10.0)
	return maxf(minf(d, ar), 0.0)

## art21: the placement of every cover instance, as data (the Downs' MultiMeshes are built from it; tests read it here,
## since a headless run keeps no MultiMesh buffers). Deterministic: the same seeds every call.
static func cover_layout() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var tf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var turf: Array[Transform3D] = []
	var tcols: Array[Color] = []
	var ros: Array[Transform3D] = []
	var rcols: Array[Color] = []
	var fl: Array[Transform3D] = []
	var fcols: Array[Color] = []
	var heads := [Color(0.95, 0.94, 0.9), Color(0.9, 0.86, 0.6), Color(0.72, 0.68, 0.86), Color(0.95, 0.94, 0.9)]
	var tries := 0
	# (1) Turf: short, dense, everywhere the ground is grass. (2) Rosettes: flat clumps that break the ground up.
	# (3) Saltgrass: the long pale tufts, now in drifts instead of evenly spread.
	var near_rng := RandomNumberGenerator.new()
	near_rng.seed = 2104
	while turf.size() < TURF_MAX and tries < 190000:
		tries += 1
		var p := Vector3(rng.randf_range(-34, 68), 0, rng.randf_range(-66, 66))
		var near_phase := turf.size() >= TURF_BASE
		if near_phase:
			# art21 P2.2: past the old cap, only where the camera looks (near the roads and the fighting ground); turf only
			p = Vector3(near_rng.randf_range(-24, 24), 0, near_rng.randf_range(-66, 66))
			if path_dist(p.x, p.z) > TURF_NEAR:
				continue
		if outside(p.x, p.z) > 7.0:
			continue
		var g := ground_at(p.x, p.z)
		if g.x > 0.25 or g.y > 0.4:
			continue
		if Vector2(p.x, p.z).distance_to(ARENA) < 7.0:
			continue # the fighting ground gets its own short turf below; no long grass on it (readability)
		var patch := _n(p.x * 2.4 + 90.0, p.z * 2.4) * 0.5 + 0.5
		p.y = height(p.x, p.z) - 0.02
		var kind := rng.randf()
		if kind < 0.07:
			var rs := rng.randf_range(0.55, 1.25)
			ros.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rs, rs * rng.randf_range(0.7, 1.4), rs)), p + Vector3(0, 0.02, 0)))
			var rc := cover_tint(p.x, p.z, rng)
			rcols.append(Color(rc.r * 0.92, rc.g * 0.96, rc.b * 0.9, 1.0))
		else:
			# Short where it is trodden (near dirt and paving), a little longer in the open.
			var worn := clampf(maxf(g.x / 0.25, g.y / 0.4), 0.0, 1.0)
			var s := rng.randf_range(0.55, 0.95) * (1.0 - worn * 0.4) * (0.8 + patch * 0.4)
			turf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), p))
			tcols.append(cover_tint(p.x, p.z, rng))
			if rng.randf() < PARTNER_CHANCE: # a smaller one against it: clumps that touch, not a grid of single tufts
				var o := p + Vector3(rng.randf_range(-PARTNER_OFF, PARTNER_OFF), 0, rng.randf_range(-PARTNER_OFF, PARTNER_OFF))
				o.y = height(o.x, o.z) - 0.02
				var s3 := s * rng.randf_range(0.55, 0.85)
				if not road_cell(o.x, o.z):
					turf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s3, s3, s3)), o))
					tcols.append(cover_tint(o.x, o.z, rng))
		if near_phase or g.x > 0.2 or g.y > 0.32 or patch < LONG_PATCH or rng.randf() > (patch - LONG_PATCH) * 2.6:
			continue
		var q := p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		q.y = height(q.x, q.z) - 0.02
		var s2 := rng.randf_range(0.6, 1.2) * (0.7 + patch * 0.6)
		var lh := rng.randf_range(LONG_H.x, LONG_H.y) * (0.9 + patch * 0.2)
		lh = clampf(lh, LONG_H.x, LONG_H.y)
		var qg := ground_at(q.x, q.z)
		if qg.x > 0.2 or qg.y > 0.32 or Vector2(q.x, q.z).distance_to(ARENA) < LONG_KEEP_LOOP:
			continue
		tf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, lh / BLADE_TALL, s2)), q))
		var c2 := cover_tint(q.x, q.z, rng)
		cols.append(Color(c2.r * (1.0 + patch * 0.14), c2.g, c2.b * (0.94 + patch * 0.08), 1.0))
		if patch > 0.6 and rng.randf() < 0.14 and fl.size() < 420:
			var fs := rng.randf_range(0.8, 1.3)
			fl.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fs, fs, fs)), q + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))))
			fcols.append(heads[int(patch * 37.0 + rng.randf() * 1.3) % heads.size()])
	# (4) art09: the fighting ground is grazed turf: >= 9 tufts per m2, 5-9 cm tall, wherever it is not scuffed.
	var ring := 0
	var rtries := 0
	var graze: Array[Transform3D] = []
	var gcols: Array[Color] = []
	# art24a A0.3 (dev only, a look variant): PA_DOWNS_RING=22 places every ring tuft as a card, round 22's count.
	var ring_cards := ARENA_RING if OS.get_environment("PA_DOWNS_RING") == "22" else ARENA_RING_CARDS
	var ring_n := ARENA_RING + cover_knob(1, ARENA_RING_EXTRA) # art26a A1: extra graze blades come last (nothing before moves)
	var graze_mul := cover_knob(2, GRAZE_H_MUL)
	while ring < ring_n and rtries < ring_n * 3: # art22a: 2900 -> ARENA_RING (the extra ones come last: nothing before moves)
		rtries += 1
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 8.0
		var p := Vector3(ARENA.x + cos(a) * rr, 0, ARENA.y + sin(a) * rr)
		var g := ground_at(p.x, p.z)
		if g.y >= 0.35 or g.x > 0.25:
			continue
		p.y = height(p.x, p.z) - 0.015
		var s := rng.randf_range(0.05, 0.09) / 0.5 # _tuft_mesh(3, 0.62, 0.5) stands 0.5 m at scale 1
		var rb := Basis(Vector3.UP, rng.randf() * TAU)
		var rc := cover_tint(p.x, p.z, rng)
		if ring < ring_cards:
			turf.append(Transform3D(rb.scaled(Vector3(s * 1.6, s, s * 1.6)), p))
			tcols.append(rc)
		else:
			# art23a A1.2: the same draw, as a short blade tuft (0.05-0.09 m card height -> GRAZE_H)
			var gh := lerpf(GRAZE_H.x, GRAZE_H.y, (s * 0.5 - 0.05) / 0.04)
			if ring >= ARENA_RING:
				gh *= graze_mul # art26a A1: the extra ring blades (index >= ARENA_RING) stand a little taller
			graze.append(Transform3D(rb.scaled(Vector3(1.0, gh / GRAZE_H.y, 1.0)), p))
			gcols.append(Color(rc.r * ARENA_TURF_LIFT, rc.g * ARENA_TURF_LIFT, rc.b * ARENA_TURF_LIFT, 1.0))
		ring += 1
	# art22a A1: everything below only filters / recolours what the loops above placed (same random stream as round 21).
	# (a) LONG_KEEP 12 m round the fighting ground (QA21-05), the flowers of those drifts with them.
	var tf2: Array[Transform3D] = []
	var cols2: Array[Color] = []
	# art23a: and none in a sight lane (stone -> W1 / E1) or inside a pack clearing (post-filter: same random stream).
	for i in tf.size():
		var to := Vector2(tf[i].origin.x, tf[i].origin.z)
		if to.distance_to(ARENA) >= LONG_KEEP and not in_sight_lane(to.x, to.y) and not in_clearing(to.x, to.y):
			tf2.append(tf[i])
			cols2.append(cols[i])
	var fl2: Array[Transform3D] = []
	var fcols2: Array[Color] = []
	for i in fl.size():
		var fo := Vector2(fl[i].origin.x, fl[i].origin.z)
		if fo.distance_to(ARENA) >= LONG_KEEP - 0.5 and not in_sight_lane(fo.x, fo.y) and not in_clearing(fo.x, fo.y):
			fl2.append(fl[i])
			fcols2.append(fcols[i])
	# (b) the short turf under the near blades thinned (NEAR_TURF_DROP; never the fighting ground's ring), (c) the ring
	# lighter over its darker ground.
	var turf2: Array[Transform3D] = []
	var tcols2: Array[Color] = []
	var ring0 := turf.size() - mini(ring, ring_cards)
	for i in turf.size():
		var o := turf[i].origin
		if i < ring0:
			if near_zone(o.x, o.z) and _hash2(o.x, o.z) < NEAR_TURF_DROP:
				continue
			turf2.append(turf[i])
			tcols2.append(tcols[i])
		else:
			var c := tcols[i]
			turf2.append(turf[i])
			tcols2.append(Color(c.r * ARENA_TURF_LIFT, c.g * ARENA_TURF_LIFT, c.b * ARENA_TURF_LIFT, 1.0))
	var nl := near_layout()
	return {"tf": tf2, "cols": cols2, "turf": turf2, "tcols": tcols2, "ros": ros, "rcols": rcols, "fl": fl2, "fcols": fcols2,
		"near": nl["near"], "ncols": nl["ncols"], "n_shoulder": nl["n_shoulder"], "graze": graze, "gcols": gcols}

## art23a: true within SIGHT_R m of a sight lane (stone -> W1 / E1), from SIGHT_FROM m out from the stone to the clearing.
static func in_sight_lane(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for t in SIGHT_LANES:
		var seg: Vector2 = t - STONE_POS
		var ln := seg.length()
		var u := clampf((p - STONE_POS).dot(seg) / (ln * ln), 0.0, 1.0)
		if u * ln < SIGHT_FROM:
			continue
		if p.distance_to(STONE_POS + seg * u) <= SIGHT_R:
			return true
	return false

## art23a: true inside a field-pack clearing (PACK_CLEAR m round a PACK_CLEARINGS centre).
static func in_clearing(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for c in PACK_CLEARINGS:
		if p.distance_to(c) < PACK_CLEAR:
			return true
	return false

## art22a A1: a cheap deterministic 0..1 hash of a spot (thinning without touching any random stream).
static func _hash2(x: float, z: float) -> float:
	var h := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return h - floorf(h)

## art22a A1: true where the near blades grow (before the keep-outs): path_dist() <= NEAR_BAND, the west pasture strip,
## or within NEAR_STONE_R of the stone; only on ground the turf may take (outside() <= 7: the lane banks too).
static func near_zone(x: float, z: float) -> bool:
	if outside(x, z) > 7.0:
		return false
	if path_dist(x, z) <= NEAR_BAND or Vector2(x, z).distance_to(STONE_POS) <= NEAR_STONE_R:
		return true
	return x < NEAR_WEST_X and outside(x, z) <= 0.0

## art22a A1: the near-blade placement (own seed: no other layer moves). Jittered grid, NEAR_DENSITY per m2.
static func near_layout() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var out: Array[Transform3D] = []
	var cols: Array[Color] = []
	var step := sqrt(1.0 / NEAR_DENSITY)
	var z := -66.0
	while z < 66.0:
		var x := -30.0
		while x < 26.0:
			var px := x + rng.randf() * step
			var pz := z + rng.randf() * step
			var rot := rng.randf() * TAU
			var hs := rng.randf()
			var ws := rng.randf_range(0.8, 1.15)
			var tv := rng.randf()
			x += step
			if not near_zone(px, pz) or road_cell(px, pz):
				continue
			var p2 := Vector2(px, pz)
			if p2.distance_to(ARENA) < NEAR_ARENA_KEEP or p2.distance_to(STONE_POS) < NEAR_STONE_KEEP:
				continue
			var clear := false
			for c in PACK_CLEARINGS:
				if p2.distance_to(c) < PACK_CLEAR:
					clear = true
					break
			if clear or out.size() >= NEAR_MAX:
				continue
			var top := lerpf(NEAR_H.x, NEAR_H.y, hs)
			if outside(px, pz) > 0.0:
				top = lerpf(BANK_H.x, BANK_H.y, hs) # art23a A1.1: bank blades to 0.45 m
			if in_sight_lane(px, pz):
				top = minf(top, SIGHT_NEAR_H) # art23a: the sight lanes stay low (<= 0.30 m)
			var ys := top / NEAR_H.y
			out.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(ws, ys, ws)), Vector3(px, height(px, pz) - 0.02, pz)))
			var ct := _near_tint(px, pz, cover_tint(px, pz, rng))
			var v := NEAR_LIFT * (0.94 + tv * 0.12)
			cols.append(Color(ct.r * v, ct.g * v, ct.b * v, 1.0))
		z += step
	# art23a A1.1 / A1.4: the extra grid on the bank faces and in the far west pasture (own seed 2311).
	var erng := RandomNumberGenerator.new()
	erng.seed = 2311
	var estep := sqrt(1.0 / EXTRA_DENSITY)
	z = -66.0
	while z < 66.0:
		var x := -30.0
		while x < 26.0:
			var px := x + erng.randf() * estep
			var pz := z + erng.randf() * estep
			var rot := erng.randf() * TAU
			var hs := erng.randf()
			var ws := erng.randf_range(0.8, 1.15)
			var tv := erng.randf()
			var keep := erng.randf()
			x += estep
			if not near_zone(px, pz) or road_cell(px, pz) or out.size() >= NEAR_MAX:
				continue
			var o := outside(px, pz)
			var h2 := BANK_H
			if o > 0.0 and o <= BANK_OUT:
				pass
			elif o <= 0.0 and px < FAR_WEST_X and keep < FAR_WEST_SHARE:
				h2 = FAR_H
			else:
				continue
			var p2 := Vector2(px, pz)
			if p2.distance_to(ARENA) < NEAR_ARENA_KEEP or p2.distance_to(STONE_POS) < NEAR_STONE_KEEP or in_clearing(px, pz):
				continue
			var top := lerpf(h2.x, h2.y, hs)
			if in_sight_lane(px, pz):
				top = minf(top, SIGHT_NEAR_H)
			out.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(ws, top / NEAR_H.y, ws)), Vector3(px, height(px, pz) - 0.02, pz)))
			var ct := _near_tint(px, pz, cover_tint(px, pz, erng))
			var v := NEAR_LIFT * (0.94 + tv * 0.12)
			cols.append(Color(ct.r * v, ct.g * v, ct.b * v, 1.0))
		z += estep
	# art26a A1 (spec 26 A1, LEAD 25's table: road_north / road_south / lane_south bare 10-16 %): the road SHOULDERS.
	# A third jittered grid (own seed 2611: no other layer moves) of short blade tufts (SHOULDER_H) on the grass within
	# SHOULDER_BAND m of the north-south road / lane axis (the road edge sits at |x| ~ 2.4, so 0-6 m of verge), up to the
	# road cell itself, never on it, never on the fighting ground (NEAR_ARENA_KEEP), by the stone, or in a pack clearing.
	var sd := cover_knob(0, SHOULDER_DENSITY)
	var nsh := 0
	if sd > 0.0:
		var srng := RandomNumberGenerator.new()
		srng.seed = 2611
		var sstep := sqrt(1.0 / sd)
		z = -66.0
		while z < 66.0:
			var x := -SHOULDER_BAND
			while x < SHOULDER_BAND:
				var px := x + srng.randf() * sstep
				var pz := z + srng.randf() * sstep
				var rot := srng.randf() * TAU
				var hs := srng.randf()
				var ws := srng.randf_range(0.8, 1.15)
				var tv := srng.randf()
				x += sstep
				if absf(px) > SHOULDER_BAND or road_cell(px, pz) or outside(px, pz) > 0.0 or nsh >= SHOULDER_MAX:
					continue
				var p2 := Vector2(px, pz)
				if p2.distance_to(ARENA) < NEAR_ARENA_KEEP or p2.distance_to(STONE_POS) < NEAR_STONE_KEEP + 1.0 or in_clearing(px, pz):
					continue
				var top := lerpf(SHOULDER_H.x, SHOULDER_H.y, hs)
				if in_sight_lane(px, pz):
					top = minf(top, SIGHT_NEAR_H)
				out.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(ws, top / NEAR_H.y, ws)), Vector3(px, height(px, pz) - 0.02, pz)))
				var ct := _near_tint(px, pz, cover_tint(px, pz, srng))
				var v := NEAR_LIFT * (0.94 + tv * 0.12)
				cols.append(Color(ct.r * v, ct.g * v, ct.b * v, 1.0))
				nsh += 1
			z += sstep
	return {"near": out, "ncols": cols, "n_shoulder": nsh} # the shoulder tufts are the last n_shoulder of "near"

## art26a A1: the shoulder grid and the fighting ground's extra graze. Shipped values below; for a look render only,
## PA_DOWNS_COVER="shoulder_density,ring_extra,graze_h_mul" overrides them (dev/look_field.gd LOOK_VARIANTS 4th field;
## empty on the web). "-" in a field keeps the shipped value.
const SHOULDER_DENSITY := 2.0
const SHOULDER_BAND := 8.4
const SHOULDER_H := Vector2(0.16, 0.30)
const SHOULDER_MAX := 9000
const ARENA_RING_EXTRA := 3000
const GRAZE_H_MUL := 1.0

static func cover_knob(i: int, shipped: float) -> float:
	var ov := OS.get_environment("PA_DOWNS_COVER").split(",", false)
	if i < ov.size() and ov[i] != "-" and ov[i].is_valid_float():
		return float(ov[i])
	return shipped

## art23a A1.3 (spec 23 A1.3, "tuft grid"): each near tuft takes one of three tints by a position hash (no random stream
## touched): olive NEAR_OLIVE, the drift tint it had (the "lime") x NEAR_LIME_V, or dry straw NEAR_STRAW; a second hash
## gives the olive / straw ones a value spread like cover_tint()'s (0.88-1.08). The grid's jitter is already a whole
## cell (x + randf() * step), >= the spec's 0.35 x the cell.
const NEAR_OLIVE := Color(0.86, 0.9, 0.74)
const NEAR_STRAW := Color(1.12, 1.02, 0.78)
const NEAR_LIME_V := 0.9
const NEAR_TINT_SPLIT := Vector2(0.34, 0.67)

static func _near_tint(x: float, z: float, drift: Color) -> Color:
	var h := _hash2(x * 1.31 + 7.0, z * 0.77 - 3.0)
	var v := 0.88 + 0.2 * _hash2(x * 0.53 - 11.0, z * 1.91 + 5.0)
	if h < NEAR_TINT_SPLIT.x:
		return Color(NEAR_OLIVE.r * v, NEAR_OLIVE.g * v, NEAR_OLIVE.b * v, 1.0)
	if h < NEAR_TINT_SPLIT.y:
		return Color(drift.r * NEAR_LIME_V, drift.g * NEAR_LIME_V, drift.b * NEAR_LIME_V, 1.0)
	return Color(NEAR_STRAW.r * v, NEAR_STRAW.g * v, NEAR_STRAW.b * v, 1.0)

## art22a A1.2: the dark-gap factor of the terrain mask's B channel at a spot (0 = untouched; col *= 1 - B * 0.55).
static func gap_shade(x: float, z: float, g: Vector3) -> float:
	var grass := 1.0 - clampf(maxf(g.x / 0.25, g.y / 0.4), 0.0, 1.0)
	if Vector2(x, z).distance_to(ARENA) < ARENA_GAP_R:
		grass = 1.0 - clampf(maxf(g.x / 0.25, smoothstep(0.36, 0.42, g.y)), 0.0, 1.0)
	if grass <= 0.0 or outside(x, z) > 7.0:
		return 0.0
	var k := GAP_FAR
	if near_zone(x, z):
		k = GAP_NEAR
	return (1.0 - k) / 0.55 * grass

static func _grass(root: Node3D) -> void:
	var lay := cover_layout()
	var tf: Array[Transform3D] = lay["tf"]
	var cols: Array[Color] = lay["cols"]
	var turf: Array[Transform3D] = lay["turf"]
	var tcols: Array[Color] = lay["tcols"]
	var ros: Array[Transform3D] = lay["ros"]
	var rcols: Array[Color] = lay["rcols"]
	var fl: Array[Transform3D] = lay["fl"]
	var fcols: Array[Color] = lay["fcols"]
	var box := AABB(Vector3(-50, -2, -80), Vector3(130, 14, 160))
	var blade := WorldKit.foliage("grass_card", Color(0.7, 0.72, 0.52), 0.1, {"root_dark": 0.0, "solid": 1.0})
	var low := WorldKit.foliage("grass_card", Color(0.68, 0.72, 0.53), 0.05, {"root_dark": 0.3, "cutoff": 0.32}) # close to the ground's own green: one cover, not lime dots
	var grass := _cover(root, "Grass", _blade_tuft_mesh(20, 1.0, BLADE_TALL), tf, cols, blade, box)
	_cover(root, "Turf", _tuft_mesh(3, 0.62, 0.5), turf, tcols, low, box)
	_cover(root, "Rosettes", _rosette_mesh(), ros, rcols, low, box)
	_near_chunks(root, lay["near"], lay["ncols"])
	# art23a A1.2: the grazed ring's short blade tufts (one MultiMesh round the fighting ground)
	var gz: Array[Transform3D] = lay["graze"]
	var gmat := WorldKit.foliage("grass_card", Color(0.68, 0.72, 0.53), 0.03, {"root_dark": 0.35, "solid": 1.0})
	var gbox := AABB(Vector3(ARENA.x - 9.0, -1.0, ARENA.y - 9.0), Vector3(18.0, 2.0, 18.0))
	_cover(root, "GrazeBlades", _blade_tuft_mesh(GRAZE_BLADES, 0.34, GRAZE_H.y, 1.1), gz, lay["gcols"], gmat, gbox)
	var quad := SurfaceTool.new()
	quad.begin(Mesh.PRIMITIVE_TRIANGLES)
	var qc := [Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), Vector3(0.09, 0.52, 0), Vector3(-0.09, 0.52, 0)]
	var quv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		quad.set_normal(Vector3.UP)
		quad.set_uv(quv[i])
		quad.add_vertex(qc[i])
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.mesh = quad.commit()
	fm.instance_count = fl.size()
	for i in fl.size():
		fm.set_instance_transform(i, fl[i])
		fm.set_instance_color(i, fcols[i])
	var flowers := MultiMeshInstance3D.new()
	flowers.name = "Flowers"
	flowers.multimesh = fm
	var fmat := ShaderMaterial.new()
	fmat.shader = FLOWER
	fmat.set_shader_parameter("pale_x", -100000.0)
	flowers.material_override = fmat
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.custom_aabb = grass.custom_aabb
	root.add_child(flowers)

## art22a A1: the near blades, one MultiMesh per NEAR_CHUNK-m band along z and side of NEAR_SPLIT_X ("Near<2 band + side>"), each with its own AABB
## and visibility_range_end NEAR_RANGE, so the far bands cost nothing. Light blades, dark roots (root_dark 0.55).
static func _near_chunks(root: Node3D, near: Array[Transform3D], ncols: Array[Color]) -> void:
	var mat := WorldKit.foliage("grass_card", Color(0.72, 0.75, 0.54), 0.08, {"root_dark": 0.55, "solid": 1.0})
	var mesh := _blade_tuft_mesh(NEAR_BLADES, NEAR_WIDE, NEAR_H.y, NEAR_THICK)
	var bands := {}
	for i in near.size():
		var b := int(floorf((near[i].origin.z + 66.0) / NEAR_CHUNK)) * 2 + (0 if near[i].origin.x < NEAR_SPLIT_X else 1)
		if not bands.has(b):
			bands[b] = []
		bands[b].append(i)
	var keys := bands.keys()
	keys.sort()
	for b in keys:
		var idx: Array = bands[b]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i in idx:
			lo = lo.min(near[i].origin)
			hi = hi.max(near[i].origin)
		var c := (lo + hi) * 0.5
		c.y = 0.0
		var tl: Array[Transform3D] = []
		var cl: Array[Color] = []
		for i in idx:
			tl.append(Transform3D(near[i].basis, near[i].origin - c))
			cl.append(ncols[i])
		var aabb := AABB(lo - c - Vector3(0.5, 0.5, 0.5), hi - lo + Vector3(1.0, 1.5, 1.0))
		var inst := _cover(root, "Near%d" % int(b), mesh, tl, cl, mat, aabb)
		inst.position = c
		inst.visibility_range_end = NEAR_RANGE
		inst.visibility_range_end_margin = 4.0

# ---------------------------------------------------------------- sky, haze, grade
## A high thin overcast, the sun a pale disc behind it; long soft haze so the downs fade out in layers.
## (prologue.gd copies this environment afterwards and drives its saturation: drained until the stone is lit.)
## art23a A0 (spec 23 A0 + ADDENDUM 1, gaps 4.3 / 3.5 / 3.6): ONE sun for the walk hub -> Downs. Before: (-34, 38) / 0.95 /
## ambient 0.85: the shadows vanished as you passed the gate. Now the hub's direction and colour (ThistlecombeSet
## HUB_SUN_ROT (-50, 35)), a weaker energy than the hub's 1.9 (the open down has no walls to shade it), the hub's haze.
## Dev only: PA_DOWNS_LIGHT="pitch,yaw,energy,ambient,sky" overrides them for a look render (empty on the web).
const DOWNS_SUN_ROT := Vector3(-50, 35, 0)
const DOWNS_SUN_ENERGY := 1.45
const DOWNS_AMBIENT := 0.65
const DOWNS_SKY_ENERGY := 1.10

## art24a A0 (spec 24 A0): the Downs' own air. Round 23 gave the Downs the hub's fog (0.012 / 0.40) and the far shapes
## went milky (Downs far-dark p05 0.566 vs the hub's 0.428, gate G3 0.76): the hub's far houses are 20-40 m off, the
## Downs' far shapes 40-100 m, so the same density lifts them much more. Sun, colour, haze colour stay the hub's.
## Dev only: PA_DOWNS_AIR="density,sky_affect" overrides both for a look render (dev/look_field.gd LOOK_VARIANTS).
## art25a A0 (spec 25 A0.2): picked on numbers from LEAD 24's re-queued hold (iter_24/side_a_work/r2_field, render of
## 9b06b82, 12:07-12:10): of 0.0065/0.45, 0.0085/0.45, 0.0095/0.40, 0.0105/0.40 and the round-22-ring 0.0085/0.45 only
## 0.0065/0.45 reaches gate 3 of 3 (G3 0.87, Downs far-dark 0.492; 0.0095/0.40 gave G3 0.79) and keeps every Downs view's
## luma in 0.28-0.58 (0.0095 put downs_west at 0.587). Lightest air = the most cover read: road_north bare 10.7 % (14.4 %
## at 0.0095, 20.0 % with the round-22 ring: the ring is not the cause), still over the 8 % floor (iter_25/side_a.md).
const DOWNS_FOG := Vector2(0.0065, 0.45)

static func downs_air() -> Vector2:
	var ov := OS.get_environment("PA_DOWNS_AIR").split(",", false)
	if ov.size() == 2:
		return Vector2(float(ov[0]), float(ov[1]))
	return DOWNS_FOG

static func _light(scene: Node3D) -> void:
	var l := [DOWNS_SUN_ROT.x, DOWNS_SUN_ROT.y, DOWNS_SUN_ENERGY, DOWNS_AMBIENT, DOWNS_SKY_ENERGY]
	var ov := OS.get_environment("PA_DOWNS_LIGHT").split(",", false)
	if ov.size() == 5:
		for i in 5:
			l[i] = float(ov[i])
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we:
		var env := Environment.new()
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = WorldKit.tex("sky_overcast")
		sky_mat.energy_multiplier = l[4]
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.sky_rotation = Vector3(0, deg_to_rad(120), 0) # art23a A0: the hub's clouds (was 200)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = l[3]
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0 # art23a A0: the hub's (was 0.95 / white 6.0)
		env.tonemap_white = 5.0
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_strength = 0.9
		env.glow_bloom = 0.03
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.15
		env.fog_enabled = true
		env.fog_light_color = Color(0.7, 0.745, 0.79) # art23a A0: the hub's haze colour, density, sky affect
		var air := downs_air()
		env.fog_density = air.x
		env.fog_sky_affect = air.y
		env.fog_height = -2.0
		env.fog_height_density = 0.03
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.04
		env.adjustment_saturation = 0.85 # art23a A0: lit saturation 1.0 -> 0.85 (prologue's kindle targets 0.85 too: MAIN)
		env.adjustment_brightness = 1.0
		we.environment = env
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(l[0], l[1], 0) # art23a A0: the hub's sun (was (-34, 38) / 0.95 / blur 2.2)
		sun.light_color = Color(1.0, 0.935, 0.84)
		sun.light_energy = l[2]
		sun.shadow_enabled = true
		sun.shadow_blur = 2.6
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 44.0
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 1.5
