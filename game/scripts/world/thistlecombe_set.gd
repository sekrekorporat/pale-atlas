## The Thistlecombe set (art pass iteration 5, "World A"): everything you see in the hub that is not a person.
## Rolling ground with a painted cobble / dirt / grass blend, timber houses round the well (lit windows), market
## stalls, cart, barrels, lanterns, washing lines, fences down the west road that drain into the Pale, dry-stone
## boundary walls, trees, bushes, swaying grass and wildflowers, an overcast sky with a low warm sun and haze.
## All in code from the CC0 kit (WorldKit). Gameplay footprint is the same as the greybox: flat ground, a well at
## the origin, walls at z = +-34 and x = 44, the west road open along z = 0.
class_name ThistlecombeSet
extends RefCounted

const TERRAIN := preload("res://shaders/world_terrain.gdshader")
const FLOWER := preload("res://shaders/world_flower.gdshader")
const VEIL := preload("res://shaders/world_veil.gdshader")
const PALE_X := -22.0
const PALE_W := 12.0
const MASK_RECT := Rect2(-56, -48, 112, 96)
const MASK_PX := Vector2i(224, 192)
## The windmill on the down north of the village (its sails turn).
const MILL_POS := Vector3(14.0, 0, -64.0)
const BATCH_CELL := 32.0
# art20 P1: the hub's daylight (spec 20 start values, tuned on look renders against loop/iter_20/visual/hub_measure.py).
# Dev only: PA_HUB_LIGHT="pitch,yaw,energy,ambient,sky" overrides them for a look render (empty on the web).
const HUB_SUN_ROT := Vector3(-50, 35, 0)
const HUB_SUN_ENERGY := 1.9
const HUB_AMBIENT := 0.5
const HUB_SKY_ENERGY := 1.05
## art23 P2.2: fog density, fog sky affect, grade saturation. Dev only: PA_HUB_AIR="fog,sky_affect,saturation".
const HUB_FOG := 0.012
const HUB_FOG_SKY := 0.40
const HUB_SAT := 0.92

## piece, position, extra yaw (deg; 0 = door towards the well), size, style
const HOUSES := [
	["house_1", Vector3(11.5, 0, -13.5), 0.0, 2.6, {"roof": "slate", "lit": true}], # Mirela's map shop
	["house_2", Vector3(-2.5, 0, -19.5), 0.0, 2.6, {"roof": "thatch", "lit": true, "plaster": Color(1.16, 1.08, 0.94)}],
	["house_3", Vector3(-15.5, 0, -13.0), 0.0, 2.6, {}],
	["inn", Vector3(-17.5, 0, 16.0), 0.0, 2.2, {"roof": "thatch", "lit": true, "plaster": Color(1.2, 1.1, 0.98)}],
	["house_2", Vector3(0.5, 0, 20.0), 0.0, 2.6, {"roof": "slate", "lit": true}],
	["blacksmith", Vector3(16.5, 0, 17.0), 0.0, 2.2, {"roof": "slate", "lit": true}],
	["bell_tower", Vector3(21.0, 0, 1.5), 0.0, 2.4, {"roof": "slate", "lit": true}],
	["house_2", Vector3(27.0, 0, -14.0), 20.0, 2.6, {"roof": "thatch", "lit": false, "plaster": Color(1.1, 1.05, 0.96)}],
	["stable", Vector3(31.0, 0, 13.0), -15.0, 2.2, {"roof": "thatch", "lit": false, "plaster": Color(1.14, 1.1, 1.0)}],
	["house_4", Vector3(-27.0, 0, -9.5), 0.0, 2.6, {}],
	["house_1", Vector3(-9.0, 0, 30.0), 10.0, 2.4, {"roof": "thatch", "lit": false}],
]

static var _noise: FastNoiseLite

static func _n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 41
		_noise.frequency = 0.05
	return _noise.get_noise_2d(x, z)

static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## What the ground is at a spot: x = cobbles, y = trodden dirt, z = shade (under eaves and walls). 0..1 each.
static func ground_at(x: float, z: float) -> Vector3:
	var p := Vector2(x, z)
	var wob := _n(x * 3.0, z * 3.0) * 1.2
	var d := p.length() + wob
	var cobble := 1.0 - smoothstep(9.3, 10.6, d)
	cobble = maxf(cobble, 1.0 - smoothstep(2.2, 3.4, _seg(p, Vector2(5, -7), Vector2(9.5, -11.5)) + wob * 0.5))
	var dirt := 1.0 - smoothstep(11.6, 13.8, d)
	dirt = maxf(dirt, 1.0 - smoothstep(1.5, 2.6, _seg(p, Vector2(-9, 0), Vector2(-70, 0)) + wob * 0.6))
	var shade := 0.0
	for h in HOUSES:
		var c := Vector2(h[1].x, h[1].z)
		var door := c * (1.0 - 4.2 / c.length())
		dirt = maxf(dirt, 1.0 - smoothstep(0.7, 1.5, _seg(p, c.normalized() * 11.0, door) + wob * 0.4))
		shade = maxf(shade, 1.0 - smoothstep(3.6, 5.6, p.distance_to(c)))
	return Vector3(cobble, dirt, shade)

static func _height(x: float, z: float) -> float:
	# Flat where Teo walks; beyond the walls the downs roll away and rise. West (the Pale) stays low and blank.
	var out := maxf(maxf(absf(z) - 36.0, x - 46.0), maxf(-x - 50.0, 0.0) * 0.4)
	if out <= 0.0:
		return 0.0
	var k := smoothstep(0.0, 70.0, out)
	var roll := _n(x * 0.35, z * 0.35) * 0.5 + 0.5
	var west := smoothstep(-30.0, -70.0, x)
	return k * (3.0 + roll * 26.0 * k) * (1.0 - west * 0.85) - smoothstep(0.0, 12.0, out) * 1.2 * (1.0 - k)

static func build(root: Node3D) -> Node3D:
	WorldKit.pale_x = PALE_X
	WorldKit.pale_w = PALE_W
	var set_root := Node3D.new()
	set_root.name = "Village"
	root.add_child(set_root)
	_ground(set_root)
	_houses(set_root)
	_props(set_root)
	WorldKit.signpost(set_root, Vector3(-11, 0, 3.5), 90.0, "Saltgrass Downs") # art13 wayfinding: names the west road mouth
	_green(set_root)
	_grass(set_root)
	_light(root)
	# par-hub (4 Dec): one mesh per material and 32 m cell instead of one draw call per kit surface (WorldBatch).
	if not OS.has_environment("PALE_NO_BATCH"): # debug: compare draw calls with and without
		WorldBatch.bake(set_root, BATCH_CELL)
	return set_root

static func _ground(root: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 168.0
	var cells := 84
	var step := half * 2.0 / cells
	for iz in cells:
		for ix in cells:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var c := [Vector3(x0, 0, z0), Vector3(x0 + step, 0, z0), Vector3(x0 + step, 0, z0 + step), Vector3(x0, 0, z0 + step)]
			for k in 4:
				c[k].y = _height(c[k].x, c[k].z)
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(c[k])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var img := Image.create(MASK_PX.x, MASK_PX.y, false, Image.FORMAT_RGB8)
	for py in MASK_PX.y:
		for px in MASK_PX.x:
			var g := ground_at(MASK_RECT.position.x + (px + 0.5) * MASK_RECT.size.x / MASK_PX.x, MASK_RECT.position.y + (py + 0.5) * MASK_RECT.size.y / MASK_PX.y)
			img.set_pixel(px, py, Color(g.x, g.y, g.z))
	var m := ShaderMaterial.new()
	m.shader = TERRAIN
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("mask_rect", Vector4(MASK_RECT.position.x, MASK_RECT.position.y, MASK_RECT.size.x, MASK_RECT.size.y))
	for s in ["grass", "dirt", "cobble"]:
		m.set_shader_parameter(s + "_tex", WorldKit.tex(s + "_ar"))
		m.set_shader_parameter(s + "_n", WorldKit.tex(s + "_n"))
	m.set_shader_parameter("grass_tint", Vector3(0.66, 0.7, 0.53)) # ochre-olive, not lawn green (ART.md: muted earth)
	m.set_shader_parameter("dirt_tint", Vector3(0.95, 0.88, 0.76))
	m.set_shader_parameter("cobble_tint", Vector3(0.8, 0.79, 0.78))
	m.set_shader_parameter("pale_x", PALE_X)
	m.set_shader_parameter("pale_w", PALE_W)
	m.set_shader_parameter("cobble_scale", 0.92) # half-size setts (eval 05: the cobbles read too big)
	mi.material_override = m
	mi.set_meta("no_batch", true)
	# Flat where shadows reach: the ground only receives them.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	body.position = Vector3(0, -0.5, 0)
	# Boundary: dry-stone walls north, south and east (same lines as the greybox walls).
	WorldKit.stone_wall(root, Vector3(-45, 0, -34), Vector3(44.5, 0, -34), 1.05)
	WorldKit.stone_wall(root, Vector3(-45, 0, 34), Vector3(44.5, 0, 34), 1.05)
	WorldKit.stone_wall(root, Vector3(44, 0, -34), Vector3(44, 0, 34), 1.05)
	# The blank beyond the west road: a soft white curtain, so the road ends in nothing.
	var veil := ShaderMaterial.new()
	veil.shader = VEIL
	for k in 3:
		var q := QuadMesh.new()
		q.size = Vector2(260, 36)
		var mi2 := MeshInstance3D.new()
		mi2.name = "PaleVeil"
		mi2.set_meta("no_batch", true)
		mi2.mesh = q
		mi2.material_override = veil
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi2)
		mi2.position = Vector3(-36.0 - k * 5.0, 17.5, 0)
		mi2.rotation.y = PI / 2

static func _houses(root: Node3D) -> void:
	for h in HOUSES:
		var p: Vector3 = h[1]
		var style: Dictionary = h[4].duplicate()
		style["shrink"] = 0.84
		var yaw := rad_to_deg(atan2(-p.x, -p.z)) + float(h[2])
		var n := WorldKit.spawn(root, h[0], p, yaw, h[3], style)
		if n:
			n.add_to_group("houses")

static func _mill(root: Node3D) -> void:
	var p := MILL_POS + Vector3(0, _height(MILL_POS.x, MILL_POS.z) - 0.3, 0)
	var mill := WorldKit.spawn(root, "mill", p, 8.0, 3.0, {"roof": "slate", "lit": true, "collide": false})
	if mill == null:
		return
	var blades := mill.find_child("Mill_Blades", true, false) as Node3D
	if blades:
		blades.set_meta("no_batch", true) # they turn
		var spin := Spinner.new()
		spin.name = "MillSails"
		spin.target = blades
		mill.add_child(spin)

static func _sign(root: Node3D, pos: Vector3, yaw_deg: float, text: String) -> void:
	var s := Node3D.new()
	s.name = "ShopSign"
	root.add_child(s)
	s.position = pos
	s.rotation.y = deg_to_rad(yaw_deg)
	var wood := WorldKit.surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	WorldKit.post(s, 0.08, 2.9, wood, Vector3.ZERO)
	WorldKit.box(s, Vector3(1.3, 0.07, 0.07), wood, Vector3(0.6, 2.8, 0))
	WorldKit.box(s, Vector3(1.0, 0.62, 0.05), WorldKit.surface("planks", 0.9, Color(1.15, 1.08, 0.92), {"grime": 0.1}), Vector3(0.7, 2.4, 0))
	for side in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.pixel_size = 0.005
		l.modulate = Color(0.2, 0.14, 0.1)
		l.outline_size = 0
		l.position = Vector3(0.7, 2.4, 0.03 * side)
		l.rotation.y = 0.0 if side > 0 else PI
		s.add_child(l)

## Centre of the well's stone ring on the ground (the kit mesh is off-centre: crank and roof posts on one side) and
## the radius Teo's capsule is kept out of (ring 0.79 m + 0.25 m for arms, scabbard and blade).
const WELL_RING := Vector2(-0.105, -0.053)
const WELL_RING_R := 0.79
const WELL_KEEP_OUT := 1.04

static func _props(root: Node3D) -> void:
	WorldKit.spawn(root, "well", Vector3.ZERO, -110.0, 2.4, {"cloth": Color(0.5, 0.26, 0.2)})
	# Eval 07 SHOULD 1: the box alone (shrunk to 0.85) let Teo stand with his capsule on the ring, blade through the
	# roof. The stone ring is 0.79 m round WELL_RING; this keeps his body a blade's width off it from every side.
	WorldKit.round_collider(root, Vector3(WELL_RING.x, 0, WELL_RING.y), WELL_KEEP_OUT, 3.0, "WellRingBody")
	# art20 P3 (spec 20): four stands with goods. Stands 1 and 3 have a keeper BEHIND the counter, so they only collide
	# on the counter (the box of the whole stand had the keeper inside it); stands 2 and 4 keep the whole box.
	for st in STANDS:
		var keeper: bool = st[5]
		WorldKit.spawn(root, st[0], st[1], st[2], 2.6, {"roof": "cloth", "cloth": st[3], "collide": not keeper})
		if keeper:
			_counter_collider(root, st[1], st[2], 2.6)
		_goods(root, st[0], st[1], st[2], 2.6, st[4])
	# art20 P3: the village tree that gives the square its shade, with a bench in it (the sitter's place).
	WorldKit.tree(root, "commontree_1", VILLAGE_TREE, 40.0, 4.4, Color(0.74, 0.65, 0.56))
	var bench := WorldKit.spawn(root, "bench_1", TREE_BENCH, TREE_BENCH_YAW, 3.0, {})
	if bench:
		var bb := root.get_node_or_null(String(bench.name) + "Body")
		if bb:
			bb.name = "SitBenchBody" # the sitter sits inside this box (hub_people_test skips it for her)
	WorldKit.spawn(root, "cart", Vector3(-11.0, 0, 7.0), 70.0, 3.0, {})
	WorldKit.spawn(root, "bench_1", Vector3(9.8, 0, -5.6), -62.0, 3.0, {})
	for b in [Vector3(9.6, 0, -10.6), Vector3(10.4, 0, -10.0), Vector3(12.9, 0, 2.6), Vector3(-10.9, 0, -6.2), Vector3(-1.8, 0, 14.2)]:
		WorldKit.spawn(root, "barrel", b, b.x * 37.0, 3.6, {})
	for c in [Vector3(13.6, 0, 3.4), Vector3(13.2, 0, 4.3), Vector3(-10.2, 0, -5.4), Vector3(-2.7, 0, 14.6), Vector3(12.2, 0, 10.2)]:
		WorldKit.spawn(root, "crate", c, c.z * 23.0, 4.2, {})
	WorldKit.spawn(root, "crate", Vector3(13.4, 0.67, 3.8), 31.0, 3.6, {"collide": false})
	for h in [Vector3(-12.6, 0, 8.6), Vector3(-13.3, 0, 7.8), Vector3(-12.9, 0.62, 8.2), Vector3(15.5, 0, 10.4)]:
		WorldKit.spawn(root, "hay", h, h.x * 19.0, 5.0, {"collide": h.y < 0.1})
	for l in [[Vector3(3.0, 0, -11.0), -70.0], [Vector3(-9.6, 0, -3.5), 20.0], [Vector3(-9.6, 0, 3.5), -20.0], [Vector3(5.5, 0, 10.8), 110.0], [Vector3(12.6, 0, -1.6), 190.0]]:
		WorldKit.lantern_post(root, l[0], l[1])
	_sign(root, Vector3(8.4, 0, -11.6), 140.0, "MAPS")
	_mill(root)
	WorldKit.spawn(root, "bonfire", Vector3(-4.2, 0, 11.6), 0.0, 3.2, {})
	for b in [[Vector3(9.3, 0, 6.9), 30.0], [Vector3(-7.0, 0, -9.9), 200.0], [Vector3(12.9, 0, -9.2), 100.0]]:
		WorldKit.spawn(root, "bags", b[0], b[1], 3.4, {})
	WorldKit.washing_line(root, Vector3(-10.5, 0, -10.0), Vector3(-5.5, 0, -13.6), 4)
	WorldKit.washing_line(root, Vector3(5.0, 0, 14.0), Vector3(10.5, 0, 11.5), 4)
	# art20 P3.3: a cloth strip in the stands' colours over the square's east side, high enough to walk under.
	WorldKit.washing_line(root, Vector3(12.0, 0, -2.7), Vector3(12.0, 0, 2.5), 3, 3.25, [STANDS[0][3], STANDS[2][3], STANDS[3][3]])
	_shade_sail(root)
	# The west road: fences both sides, running out into the Pale (their wood drains to white with the ground).
	var x := -11.5
	while x > -42.0:
		for z in [-2.8, 2.8]:
			WorldKit.spawn(root, "fence", Vector3(x, 0, z + 0.12 * sin(x * 1.7)), 2.0 * sin(x * 2.3), 3.0, {"collide": false})
		x -= 2.37
	for r in [[Vector3(-13.5, 0, -4.6), 1.6], [Vector3(16.5, 0, -6.5), 1.2], [Vector3(6.5, 0, 26.0), 2.2], [Vector3(-24.0, 0, -22.0), 2.6], [Vector3(33.0, 0, 3.0), 2.0], [Vector3(-20.0, 0, 24.0), 1.8]]:
		WorldKit.spawn(root, "rock_moss_2" if int(r[0].x) % 2 == 0 else "rock_1", r[0], r[0].z * 31.0, r[1], {})

## art20 P3: [piece, position, yaw, cloth, goods seed, has a keeper]. Stand 3 sits 1.2 m south of the spec's spot so it
## clears the west road's fence (z 2.8); stand 1 and 2 are the old ones.
## art23 P2.1 (spec 23, ADDENDUM 2): shade you can stand in on the START street. A sail in a stand colour strung
## between two poles east of Teo's line; the sun (-50, 35) drops a point at height h 0.48 h west and 0.69 h north of
## itself, so the sail's shade lies on x ~1..5, z ~3..5 (the lower right of the START view) and Teo at x 0 stays lit.
## Dev only: PA_HUB_SAIL="ax,az,bx,bz,height,width" moves it for a look render, "off" leaves it out (empty on the web).
const SAIL_A := Vector2(3.4, 5.2)
const SAIL_B := Vector2(7.9, 7.7)
const SAIL_TOP := 3.8
const SAIL_W := 3.2
const SAIL_DYE := Color(0.72, 0.6, 0.3) # stand 3's ochre

static func _shade_sail(root: Node3D) -> Node3D:
	var a := SAIL_A
	var b := SAIL_B
	var top := SAIL_TOP
	var w := SAIL_W
	if OS.get_environment("PA_HUB_SAIL") == "off": # dev: the hub as it was, for a before / after perf count
		return null
	var ov := OS.get_environment("PA_HUB_SAIL").split(",", false)
	if ov.size() == 6:
		a = Vector2(float(ov[0]), float(ov[1]))
		b = Vector2(float(ov[2]), float(ov[3]))
		top = float(ov[4])
		w = float(ov[5])
	var sail := Node3D.new()
	sail.name = "ShadeSail"
	root.add_child(sail, true)
	var d := b - a
	sail.position = Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
	sail.rotation.y = atan2(-d.y, d.x)
	var half := d.length() * 0.5
	var wood := WorldKit.surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	for s in [-1.0, 1.0]:
		WorldKit.post(sail, 0.07, top + 0.12, wood, Vector3(s * half, 0, 0))
	# The poles get the thin post collider (the cloth has none: Teo walks under it).
	for p in [a, b]:
		WorldKit.round_collider(root, Vector3(p.x, 0, p.y), 0.14, 3.0, "SailPoleBody")
	var cm := ShaderMaterial.new()
	cm.shader = WorldKit.CLOTH
	cm.set_shader_parameter("albedo_tex", WorldKit.tex("linen_ar"))
	cm.set_shader_parameter("tint", Vector3(1.0, 0.98, 0.93))
	cm.set_shader_parameter("weave", 1.0)
	cm.set_shader_parameter("sway", 0.05)
	# One quad, 12 x 6 cells: the ridge runs pole to pole and sags a little between them, the free edges hang 0.2 m
	# lower (UV.y = 0 on the ridge, 1 on the edges, so only the edges lift in the wind).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 12
	var ny := 6
	var run := 2.0 * half - 0.1
	var grid := []
	for iy in ny + 1:
		for ix in nx + 1:
			var u := ix / float(nx)
			var v := iy / float(ny)
			var x := (u - 0.5) * run
			var z := (v - 0.5) * w
			var e := absf(v - 0.5) * 2.0
			var y := top - 0.12 * (1.0 - pow(x / half, 2.0)) - 0.2 * e * e
			var shade := 0.86 + 0.14 * sin(u * 9.0 + v * 2.0)
			grid.append([Vector3(x, y, z), Vector2(u * run, v * w), Color(SAIL_DYE.r * shade, SAIL_DYE.g * shade, SAIL_DYE.b * shade), e])
	for iy in ny:
		for ix in nx:
			var i0 := iy * (nx + 1) + ix
			for i in [i0, i0 + 1, i0 + nx + 2, i0, i0 + nx + 2, i0 + nx + 1]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(grid[i][1].x / run, grid[i][3]))
				st.set_uv2(grid[i][1])
				st.set_color(grid[i][2])
				st.add_vertex(grid[i][0])
	st.index()
	var mi := MeshInstance3D.new()
	mi.name = "Sail"
	mi.mesh = st.commit()
	mi.material_override = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mi.set_meta("no_batch", true) # the cloth shader swings in the sail's own space
	sail.add_child(mi)
	return sail

const STANDS := [
	["marketstand_1", Vector3(11.0, 0, 5.0), -65.0, Color(0.6, 0.27, 0.2), 1, true],
	["marketstand_2", Vector3(-8.8, 0, -8.2), 47.0, Color(0.3, 0.38, 0.5), 2, false],
	["marketstand_1", Vector3(-14.0, 0, 4.8), 100.0, Color(0.72, 0.6, 0.3), 3, true],
	["marketstand_2", Vector3(5.5, 0, 6.8), 200.0, Color(0.42, 0.5, 0.36), 4, false],
]
const VILLAGE_TREE := Vector3(-6.5, 0, -3.5)
## spec 20 said (-5.2, 0, -1.6) yaw 150: that bench lay across the Mirela -> west road walk line (world_test leg 1
## blocked at 0.64). Turned along the walk (yaw 200, the sitter faces the square) and 0.65 m north, still under the tree.
const TREE_BENCH := Vector3(-5.43, 0, -2.21)
const TREE_BENCH_YAW := 200.0
## Counter top of each stand in kit units (x 2.6 = metres), measured from the meshes' flat faces (art20):
## marketstand_1: y 0.26, x -0.23..0.23, z -0.60..0.59 (the counter's body x -0.26..0.30);
## marketstand_2: y 0.26, x -0.08..0.13, z -0.57..0.57.
const COUNTER := {"marketstand_1": [0.26, 0.0, 0.42], "marketstand_2": [0.26, 0.025, 0.08]}

## Box over the counter only (kit units x -0.26..0.30, full depth, up to the counter top) so the keeper can stand
## behind it.
static func _counter_collider(root: Node3D, pos: Vector3, yaw: float, size: float) -> void:
	var body := StaticBody3D.new()
	body.name = "CounterBody"
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.56, 0.27, 1.2) * size
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body, true)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	body.position = pos + b * (Vector3(0.02, 0.135, 0.0) * size)
	body.rotation.y = deg_to_rad(yaw)

## art20 P3.2: goods from the kit we ship: three on the counter (no collider) + two on the ground at the stand's
## ends (with colliders). Sizes are 0.45-0.7 of the pieces' usual ground size.
static func _goods(root: Node3D, piece: String, pos: Vector3, yaw: float, size: float, seed: int) -> void:
	var c: Array = COUNTER[piece]
	var top: float = float(c[0]) * size + 0.005
	var cx: float = float(c[1]) * size
	var half: float = float(c[2]) * size # how far a counter good may sit off the middle across the counter
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var kinds := [["crate", 2.1], ["bags", 2.0], ["barrel", 1.8], ["hay", 2.5], ["crate", 2.4]]
	var zs := [-0.95, -0.05, 0.85]
	for i in 3:
		var k: Array = kinds[(seed + i) % kinds.size()]
		var off := Vector3(cx + half * 0.3 * sin(float(seed * 3 + i)), top, zs[i])
		WorldKit.spawn(root, k[0], pos + b * off, yaw + float(seed * 41 + i * 67), k[1], {"collide": false})
	if seed == 1:
		return # stand 1 already has its pile on the ground (3 crates, a barrel, bags: see _props)
	var ground := [["barrel", 3.0], ["crate", 3.6], ["hay", 4.2], ["bags", 3.0]]
	for i in 2:
		var k: Array = ground[(seed + i) % ground.size()]
		var off := Vector3(0.1 - 0.2 * float(i), 0, (1.95 if i == 0 else -1.95))
		WorldKit.spawn(root, k[0], pos + b * off, yaw + float(seed * 29 + i * 53), k[1], {})

static func _free_spot(p: Vector3, margin: float) -> bool:
	if p.x < -8.0 and absf(p.z) < 6.5:
		return false
	for h in HOUSES:
		if Vector2(p.x - h[1].x, p.z - h[1].z).length() < 5.2 + margin:
			return false
	return true

static func _green(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var kinds := ["commontree_1", "commontree_3", "commontree_3"]
	# Late-season, washed greens: olive, grey-green, a turning ochre, a cool sage.
	var tints := [Color(0.82, 0.68, 0.58), Color(0.74, 0.65, 0.56), Color(0.9, 0.7, 0.54), Color(0.7, 0.64, 0.62)] # art08: greyer greens, nearer the Downs
	var placed: Array[Vector3] = []
	var tries := 0
	while placed.size() < 46 and tries < 900:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(21.0, 78.0) if placed.size() >= 22 else rng.randf_range(20.0, 33.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.85)
		if p.x < -40.0 or not _free_spot(p, 2.0) or p.distance_to(MILL_POS) < 11.0:
			continue
		if absf(absf(p.z) - 34.0) < 1.6 or absf(p.x - 44.0) < 1.6:
			continue
		if p.z < -22.0 and absf(p.x - lerpf(4.5, MILL_POS.x, (-p.z - 16.0) / 48.0)) < 5.0:
			continue # keep the sight line from the square to the windmill open
		var ok := true
		for q in placed:
			if q.distance_to(p) < 4.5:
				ok = false
				break
		if not ok:
			continue
		p.y = _height(p.x, p.z) - 0.1
		placed.append(p)
		var far := placed.size() > 22
		var t := WorldKit.tree(root, kinds[rng.randi() % kinds.size()], p, rng.randf() * 360.0, rng.randf_range(2.6, 4.2), tints[rng.randi() % tints.size()], far)
		if t and far and p.length() > 40.0:
			# Out on the downs: their shadows fall where nobody walks, so they stay out of the shadow pass.
			for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := 0
	tries = 0
	while n < 34 and tries < 600:
		tries += 1
		var p := Vector3(rng.randf_range(-34, 42), 0, rng.randf_range(-33, 33))
		var g := ground_at(p.x, p.z)
		if g.x > 0.05 or g.y > 0.2 or p.length() < 13.0:
			continue
		# Bushes hug walls and house corners: keep the ones near a house or the boundary.
		var near := absf(absf(p.z) - 34.0) < 3.0 or absf(p.x - 44.0) < 3.0
		for h in HOUSES:
			var d := Vector2(p.x - h[1].x, p.z - h[1].z).length()
			if d < 4.6:
				near = false
				break
			if d < 7.5:
				near = true
		if not near or (p.x < -8.0 and absf(p.z) < 4.0):
			continue
		n += 1
		WorldKit.bush(root, "bush_1" if n % 2 == 0 else "bush_2", p, rng.randf() * 360.0, rng.randf_range(1.0, 1.7), tints[rng.randi() % tints.size()])

static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var a := k * PI / 2.0 + 0.2
		var ax := Vector3(cos(a), 0, sin(a)) * 0.5
		var c := [-ax, ax, ax + Vector3(0, 0.55, 0), -ax + Vector3(0, 0.55, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.set_color(Color(1, 1, 1, 1.0 - uv[i].y))
			st.add_vertex(c[i])
	return st.commit()

## art26a A0.2: [x, z, radius] of the townsfolk standing spots on grass (thistlecombe.gd FOLK, copied, not read):
## Ilse under the south washing line, Garrow on the west road's edge. Only hub tufts / flowers within the radius go.
const TRODDEN := [[7.6, 12.2, 1.8], [-19.5, 0.9, 1.6]]

static func trodden(x: float, z: float) -> bool:
	for t in TRODDEN:
		if Vector2(x - float(t[0]), z - float(t[1])).length() < float(t[2]):
			return true
	return false

static func _grass(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var fl: Array[Transform3D] = []
	var fcols: Array[Color] = []
	var heads := [Color(0.96, 0.95, 0.9), Color(0.95, 0.82, 0.3), Color(0.62, 0.55, 0.9), Color(0.92, 0.6, 0.7), Color(0.96, 0.95, 0.9)]
	var tries := 0
	while xf.size() < 9000 and tries < 60000:
		tries += 1
		var p := Vector3(rng.randf_range(-38, 46), 0, rng.randf_range(-36, 36))
		var g := ground_at(p.x, p.z)
		if g.x > 0.25 or g.y > 0.3 or g.z > 0.75:
			continue
		p.y = _height(p.x, p.z)
		var patch := _n(p.x * 2.2 + 90.0, p.z * 2.2) * 0.5 + 0.5
		if rng.randf() > 0.35 + patch * 0.65:
			continue
		var s := rng.randf_range(0.7, 1.5) * (0.75 + patch * 0.5)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p))
		var v := rng.randf_range(0.8, 1.15)
		cols.append(Color(v * (0.95 + patch * 0.2), v, v * 0.9, 1.0))
		if patch > 0.55 and rng.randf() < 0.16 and fl.size() < 1300:
			var fs := rng.randf_range(0.8, 1.3)
			fl.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fs, fs, fs)), p + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))))
			fcols.append(heads[int(patch * 37.0 + rng.randf() * 1.3) % heads.size()])
	# art26a A0.2: trodden ground where a townsperson stands (TRODDEN): no tuft and no flower head there, so feet and
	# shins show. A filter after the loop: the random stream and every other tuft stay exactly where they were.
	var xf2: Array[Transform3D] = []
	var cols2: Array[Color] = []
	for i in xf.size():
		if not trodden(xf[i].origin.x, xf[i].origin.z):
			xf2.append(xf[i])
			cols2.append(cols[i])
	xf = xf2
	cols = cols2
	var fl2: Array[Transform3D] = []
	var fcols2: Array[Color] = []
	for i in fl.size():
		if not trodden(fl[i].origin.x, fl[i].origin.z):
			fl2.append(fl[i])
			fcols2.append(fcols[i])
	fl = fl2
	fcols = fcols2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tuft_mesh()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var grass := MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.multimesh = mm
	grass.material_override = WorldKit.foliage("grass_card", Color(0.68, 0.7, 0.5), 0.07, {"root_dark": 0.42, "cutoff": 0.35})
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(130, 12, 120))
	root.add_child(grass)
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
	fmat.set_shader_parameter("pale_x", PALE_X)
	fmat.set_shader_parameter("pale_w", PALE_W)
	flowers.material_override = fmat
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.custom_aabb = grass.custom_aabb
	root.add_child(flowers)

## Sky, sun, haze and grade. Changes the scene's own WorldEnvironment and Sun (siblings of the hub node).
static func _light(root: Node3D) -> void:
	var scene := root.get_parent()
	if scene == null:
		return
	var l := [HUB_SUN_ROT.x, HUB_SUN_ROT.y, HUB_SUN_ENERGY, HUB_AMBIENT, HUB_SKY_ENERGY]
	var ov := OS.get_environment("PA_HUB_LIGHT").split(",", false)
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
		env.sky_rotation = Vector3(0, deg_to_rad(120), 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = l[3]
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.tonemap_white = 5.0
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_strength = 0.95
		env.glow_bloom = 0.04
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.1
		env.fog_enabled = true
		# par-hub (4 Dec): washed, melancholy, soft. Cooler and thicker haze, a weaker and less golden sun, more
		# sky fill in the shadows, colour pulled back (before: saturation 1.12, contrast 1.14, sun 1.35).
		# art08 (eval 07 SHOULD 3): one grade with the Saltgrass Downs next door: greyer haze and a little more of it,
		# a weaker sun with lighter, softer shadows, greens pulled further back (before: fog 0.0072 blue, sun 1.08,
		# saturation 0.8, shadows at full depth).
		env.fog_light_color = Color(0.7, 0.745, 0.79)
		# art23 P2.2 (spec 23, gate G2/G3): more air between you and the far houses, the Downs' haze next door
		# (before: 0.0084 / 0.25 / saturation 0.74; far-dark p05 0.372); saturation up only as far as hub ruler line 6 needs (spec 23 ADDENDUM 1: Parvez's washed hub wins).
		var air := [HUB_FOG, HUB_FOG_SKY, HUB_SAT]
		var aov := OS.get_environment("PA_HUB_AIR").split(",", false)
		if aov.size() == 3:
			for i in 3:
				air[i] = float(aov[i])
		env.fog_density = air[0]
		env.fog_sky_affect = air[1]
		env.fog_height = -4.0
		env.fog_height_density = 0.02
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.04
		env.adjustment_saturation = air[2]
		env.adjustment_brightness = 1.0
		we.environment = env
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		# art20 P1 (spec 20, gap 3.2): Thistlecombe BY DAY. Both real hubs are first seen by day with a HIGH sun and
		# hard shade you can stand in (lit / shade ~3). Before: (-37, 12) / 1.02 / opacity 0.8 / ambient 1.0 / sky 1.12
		# = one tone over the square (lit / shade 1.66). The colour, blur, fog and grade stay Parvez's ("washed").
		sun.rotation_degrees = Vector3(l[0], l[1], 0)
		# A touch warmer than before (0.95, 0.88): the lit cobbles keep the ruler's saturation line off its floor
		# (0.120 on the first renders); ambient 0.55 -> 0.50 by the spec's own step.
		sun.light_color = Color(1.0, 0.935, 0.84)
		sun.light_energy = l[2]
		sun.shadow_enabled = true
		sun.shadow_opacity = 1.0
		sun.shadow_blur = 3.0
		# One shadow map over the square instead of two splits: every caster is drawn once less per frame, and
		# with the softer blur the difference does not show.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 44.0
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 1.5
