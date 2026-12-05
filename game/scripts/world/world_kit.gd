## World kit (art pass iteration 5, "World A"). Turns the CC0 kit models in res://assets/world/kit (Quaternius
## Medieval Village + Nature packs, flat-colour low poly) into set pieces with real surfaces: every material slot is
## replaced by a Poly Haven CC0 PBR set through shaders/world_surface.gdshader (no UVs needed), windows glow, trees get
## bark and a crown of swaying leaf cards. Also the small things we build ourselves: lantern posts, washing lines,
## dry-stone walls. Everything west of `pale_x` drains to white (the Pale).
##   WorldKit.spawn(parent, "house_1", pos, yaw_deg, scale, {"roof": "thatch", "lit": true})
##   WorldKit.tree(parent, "commontree_1", pos, yaw_deg, scale)
class_name WorldKit
extends RefCounted

const TEX := "res://assets/world/tex/"
const KIT := "res://assets/world/kit/"
const SURFACE := preload("res://shaders/world_surface.gdshader")
const FOLIAGE := preload("res://shaders/world_foliage.gdshader")
const CLOTH := preload("res://shaders/world_cloth.gdshader")

## World x west of which surfaces turn paper white (set before building a scene; -1e5 = nowhere).
static var pale_x := -100000.0
static var pale_w := 14.0
static var _mats := {}
static var _crowns := {}

static func tex(tex_name: String) -> Texture2D:
	return load(TEX + tex_name + ".webp") as Texture2D

## A surface material from one texture set ("plaster", "stone", "cobble", "slate", "thatch", "beam", "planks",
## "bark", "linen", "grass", "dirt"). `tile` = repeats per metre. opts: grime, grime_height, macro, moss, turn,
## rough, normal.
static func surface(set_name: String, tile: float, tint := Color.WHITE, opts := {}) -> ShaderMaterial:
	var key := "%s|%.3f|%s|%s|%.1f" % [set_name, tile, str(tint), str(opts), pale_x]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("albedo_tex", tex(set_name + "_ar"))
	m.set_shader_parameter("normal_tex", tex(set_name + "_n"))
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("grime", opts.get("grime", 0.3))
	m.set_shader_parameter("grime_height", opts.get("grime_height", 1.2))
	m.set_shader_parameter("macro", opts.get("macro", 0.2))
	m.set_shader_parameter("moss", opts.get("moss", 0.0))
	m.set_shader_parameter("turn", 1.0 if opts.get("turn", false) else 0.0)
	m.set_shader_parameter("rough_mul", opts.get("rough", 1.0))
	m.set_shader_parameter("normal_depth", opts.get("normal", 1.0))
	m.set_shader_parameter("pale_x", pale_x)
	m.set_shader_parameter("pale_w", pale_w)
	_mats[key] = m
	return m

## Window panes: warm light behind old glass when `lit`, dark and a little shiny otherwise.
static func glass(lit: bool) -> StandardMaterial3D:
	var key := "glass|%s" % lit
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if lit:
		m.albedo_color = Color(0.3, 0.22, 0.12)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.66, 0.3)
		m.emission_energy_multiplier = 2.2
		m.roughness = 0.5
	else:
		m.albedo_color = Color(0.07, 0.08, 0.09)
		m.roughness = 0.18
		m.metallic = 0.2
	_mats[key] = m
	return m

static func metal(c: Color) -> StandardMaterial3D:
	var key := "metal|" + str(c)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.85
	m.roughness = 0.45
	_mats[key] = m
	return m

## The kit's material slots by name -> our surfaces. `style`: roof ("slate" | "thatch" | "cloth"), plaster (Color),
## lit (bool), wood (Color), cloth (Color).
static func kit_material(slot: String, style: Dictionary) -> Material:
	var wood: Color = style.get("wood", Color(1.02, 0.9, 0.78))
	match slot:
		"Plaster", "Beige":
			return surface("plaster", 0.36, style.get("plaster", Color(1.3, 1.24, 1.12)), {"grime": 0.5, "grime_height": 1.7, "macro": 0.16, "moss": 0.12})
		"Wood", "Wood_Side", "WoodSide", "DarkWood":
			return surface("beam", 0.55, wood, {"grime": 0.25, "macro": 0.25})
		"Wood_Light":
			return surface("planks", 0.6, Color(0.95, 0.9, 0.84), {"grime": 0.3, "macro": 0.2, "turn": true})
		"RoofTiles", "RoofTiles_Red":
			if style.get("roof", "slate") == "thatch":
				return surface("thatch", 0.4, Color(1.05, 1.0, 0.9), {"grime": 0.0, "macro": 0.3, "moss": 0.35})
			if style.get("roof", "slate") == "cloth":
				return surface("linen", 1.4, style.get("cloth", Color(0.62, 0.3, 0.2)), {"grime": 0.0, "macro": 0.3})
			return surface("slate", 0.42, Color(0.9, 0.92, 0.96), {"grime": 0.0, "macro": 0.28, "moss": 0.22})
		"Stone":
			return surface("stone", 0.5, Color(0.9, 0.9, 0.9), {"grime": 0.45, "moss": 0.3})
		"Stone_Light":
			return surface("stone", 0.5, Color(1.08, 1.06, 1.02), {"grime": 0.45, "moss": 0.25})
		"Stone_Dark":
			return surface("stone", 0.5, Color(0.68, 0.68, 0.7), {"grime": 0.45, "moss": 0.3})
		"Rock":
			return surface("stone", 0.33, Color(0.8, 0.82, 0.84), {"grime": 0.3, "moss": 0.55, "macro": 0.35})
		"Windows":
			return glass(style.get("lit", false))
		"Red":
			return surface("linen", 1.4, style.get("cloth", Color(0.62, 0.3, 0.2)), {"grime": 0.1, "macro": 0.3})
		"Bag":
			return surface("linen", 1.6, Color(0.8, 0.74, 0.6), {"grime": 0.2, "macro": 0.3})
		"Hay":
			return surface("thatch", 0.9, Color(1.5, 1.3, 0.8), {"grime": 0.2, "macro": 0.3})
		"Bell":
			return metal(Color(0.55, 0.42, 0.2))
		"Green": # ivy on the mill
			return surface("grass", 0.5, Color(0.45, 0.7, 0.28), {"grime": 0.0, "macro": 0.4, "rough": 4.0})
	return surface("planks", 0.6, wood, {})

static func _rel_xform(node: Node3D, root: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent() as Node3D
	while p != null and p != root:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t

## Bounding box of all meshes under `root`, in root's own space (before root's transform).
static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var b := _rel_xform(mi, root) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## One kit piece, re-surfaced, with a box collider (style "collide": false to skip, "shrink": 0..1 share of the
## footprint the collider keeps, default 1; houses use ~0.8 because of the roof overhang).
static func spawn(parent: Node3D, piece: String, pos: Vector3, yaw_deg := 0.0, size := 1.0, style := {}) -> Node3D:
	var ps := load(KIT + piece + ".glb") as PackedScene
	if ps == null:
		push_warning("WorldKit: missing kit piece " + piece)
		return null
	var n := ps.instantiate() as Node3D
	n.name = piece.capitalize().replace(" ", "")
	parent.add_child(n, true)
	n.position = pos
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * size
	n.set_meta("kit", piece)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, kit_material(src.resource_name if src else "", style))
	if style.get("collide", true):
		var b := bounds(n)
		var shrink: float = style.get("shrink", 1.0)
		var body := StaticBody3D.new()
		body.name = String(n.name) + "Body"
		body.collision_layer = Layers.bit(Layers.WORLD)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(b.size.x * shrink, b.size.y, b.size.z * shrink) * size
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body, true)
		body.position = pos + (Basis(Vector3.UP, deg_to_rad(yaw_deg)) * (b.get_center() * size))
		body.rotation.y = deg_to_rad(yaw_deg)
	return n

## A round collider (a well ring, a waystone shaft): box colliders leave Teo's arms and blade inside round props.
static func round_collider(parent: Node3D, pos: Vector3, radius: float, height: float, body_name := "RoundBody") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body, true)
	body.position = pos + Vector3(0, height * 0.5, 0)
	return body

# ---------------------------------------------------------------- trees

static func foliage(card: String, tint: Color, sway: float, opts := {}) -> ShaderMaterial:
	var key := "fol|%s|%s|%.2f|%s|%.1f" % [card, str(tint), sway, str(opts), pale_x]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE
	m.set_shader_parameter("card", tex(card))
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("root_dark", opts.get("root_dark", 0.0))
	m.set_shader_parameter("cutoff", opts.get("cutoff", 0.42))
	m.set_shader_parameter("far_solid", opts.get("far_solid", 0.0))
	m.set_shader_parameter("solid", opts.get("solid", 0.0))
	m.set_shader_parameter("crown_under", opts.get("under", 1.0))
	m.set_shader_parameter("pale_x", pale_x)
	m.set_shader_parameter("pale_w", pale_w)
	_mats[key] = m
	return m

## art15a (spec 15 A1) crown look numbers: up-bias of the rounded normals, depth colour, hue jitter, near-crown card count
## and size (far crowns keep 70 cards at 3.7 m), underside darkening in world_foliage.gdshader (`crown_under`).
const CROWN_UP_MIX := 0.3
const CROWN_CORE_R := 0.55
const CROWN_CORE_SHADE := 0.72
const CROWN_OUTER_SHADE := Vector2(1.0, 1.12)
const CROWN_HUE := 0.04
const CROWN_NEAR_CARDS := 220
const CROWN_NEAR_SIZE := 2.9 * 0.85
const CROWN_LIFT := Vector2(-0.1, 0.25)
const CROWN_HEIGHT_SHADE := Vector2(0.78, 1.1)
const CROWN_UNDER := 0.62 # art15a: spec 0.78 measured too weak on the render (crown top/bot 1.12 on commontree_1)
## art15a: the kit blob inside the crown, much darker than before (0.2, 0.34, 0.1): with smaller cards its sunlit grey
## facets showed through as flat polygons; dark, it reads as the shade inside the crown.
const CROWN_BLOB := Color(0.09, 0.15, 0.045)

## Leaf cards scattered over the kit tree's crown surfaces (the green blobs): `count` quads of `card_size` (in the
## mesh's own units), each facing roughly outward with a random lean, normals rounded over the crown.
## art15a (spec 15 A1, "crowns as soft volumes"): every VERTEX of a card gets the crown's rounded normal
## normalize(mix(normalize(v - centre), up, CROWN_UP_MIX)), so a crown shades as ONE mass (sky-lit top, shaded underside)
## instead of a pile of flat cards; cards deep inside the crown (< CROWN_CORE_R of its radius) are darker in their vertex
## colour (CROWN_CORE_SHADE), outer cards CROWN_OUTER_SHADE, hue jitter CROWN_HUE per channel. `up` = world up in the
## mesh's own space: the kit glbs are Z-up (mesh +Z = world up, mesh +Y = world north), so Vector3.UP would tip every
## crown's light toward the north.
static func _crown_mesh(src: Mesh, leaf_slots: Array, count: int, card_size: float, seed_n: int, up := Vector3.UP) -> ArrayMesh:
	var tris: Array[PackedVector3Array] = []
	var areas := PackedFloat32Array()
	var total := 0.0
	var centre := Vector3.ZERO
	var nv := 0
	for s in src.get_surface_count():
		var mat := src.surface_get_material(s)
		if mat == null or not leaf_slots.has(mat.resource_name):
			continue
		var arr := src.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		var n := idx.size() if idx.size() > 0 else vs.size()
		for i in range(0, n - 2, 3):
			var a := vs[idx[i]] if idx.size() > 0 else vs[i]
			var b := vs[idx[i + 1]] if idx.size() > 0 else vs[i + 1]
			var c := vs[idx[i + 2]] if idx.size() > 0 else vs[i + 2]
			var ar := (b - a).cross(c - a).length() * 0.5
			if ar <= 0.0:
				continue
			tris.append(PackedVector3Array([a, b, c]))
			total += ar
			areas.append(total)
			centre += a + b + c
			nv += 3
	if tris.is_empty():
		return null
	centre /= float(nv)
	# crown radius: the farthest blob vertex from the centre (the cards sit on the blob surface, +-25 % of a card)
	var radius := 0.0
	for t3 in tris:
		for q in t3:
			radius = maxf(radius, q.distance_to(centre))
	up = up.normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in count:
		var pick := rng.randf() * total
		var lo := 0
		var hi := areas.size() - 1
		while lo < hi:
			var mid := (lo + hi) / 2
			if areas[mid] < pick:
				lo = mid + 1
			else:
				hi = mid
		var t := tris[lo]
		var u := rng.randf()
		var v := rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var p := t[0] + (t[1] - t[0]) * u + (t[2] - t[0]) * v
		var out := (p - centre).normalized()
		# art15a: -0.1..+0.25 of a card off the blob surface (was -0.25..+0.12): the smaller near cards (A1.3) sunk into
		# the opaque blob left its flat facets showing in the middle of the crown (85 px straight edges at 8 m).
		p += out * card_size * rng.randf_range(CROWN_LIFT.x, CROWN_LIFT.y)
		# Card plane: faces outward, tipped by a random lean so crowns are not a shell of parallel cards.
		var face := (out + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8).normalized()
		var ax := face.cross(Vector3(0.3, 0.2, 1.0).normalized())
		if ax.length() < 0.2:
			ax = face.cross(Vector3.RIGHT)
		ax = ax.normalized().rotated(face, rng.randf() * TAU)
		var ay := face.cross(ax).normalized()
		var h := card_size * rng.randf_range(0.75, 1.25) * 0.5
		# art15a A1.2: depth colour (inner cards darker, outer cards a little lighter) + hue jitter per card.
		var rf := p.distance_to(centre) / maxf(radius, 1e-6)
		var shade := CROWN_CORE_SHADE if rf < CROWN_CORE_R else rng.randf_range(CROWN_OUTER_SHADE.x, CROWN_OUTER_SHADE.y)
		# art15a: plus a height ramp (bottom of the crown x CROWN_HEIGHT_SHADE.x .. top x .y): sky-lit top, shaded belly
		var hk := clampf((p - centre).dot(up) / maxf(radius, 1e-6) * 0.5 + 0.5, 0.0, 1.0)
		shade *= lerpf(CROWN_HEIGHT_SHADE.x, CROWN_HEIGHT_SHADE.y, hk)
		var col := Color(shade * (1.0 + rng.randf_range(-CROWN_HUE, CROWN_HUE)), shade * (1.0 + rng.randf_range(-CROWN_HUE, CROWN_HUE)),
				shade * 0.95 * (1.0 + rng.randf_range(-CROWN_HUE, CROWN_HUE)), 1.0)
		var corners := [p - ax * h - ay * h, p + ax * h - ay * h, p + ax * h + ay * h, p - ax * h + ay * h]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			# art15a A1.1: one rounded normal field per crown, per vertex.
			var cv: Vector3 = corners[i]
			st.set_normal(((cv - centre).normalized().lerp(up, CROWN_UP_MIX)).normalized())
			st.set_uv(uvs[i])
			st.set_color(col)
			st.add_vertex(cv)
	return st.commit()

## art15a: world up in a kit mesh's own space (the kit glbs are Z-up), from the transforms between `mi` and the kit
## root `root` (the root itself only turns about Y and scales evenly, so it keeps "up").
static func _up_in(mi: Node3D, root: Node3D) -> Vector3:
	var b := Basis.IDENTITY
	var x: Node = mi
	while x != null and x != root:
		if x is Node3D:
			b = (x as Node3D).transform.basis * b
		x = x.get_parent()
	return (b.inverse() * Vector3.UP).normalized()

## A kit tree with bark and a leafy crown. kinds: commontree_1, commontree_3, birchtree_1, willow_2.
## `far`: a cheaper crown (fewer, bigger cards) for trees Teo never walks up to.
static func tree(parent: Node3D, kind: String, pos: Vector3, yaw_deg := 0.0, size := 3.0, tint := Color(0.78, 0.84, 0.62), far := false) -> Node3D:
	var ps := load(KIT + kind + ".glb") as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.name = "Tree"
	parent.add_child(n, true)
	n.position = pos
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * size
	n.set_meta("kit", kind)
	var birch := kind.begins_with("birch")
	var leaf_slots := ["Green", "DarkGreen"]
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var slot: String = src.resource_name if src else ""
			if leaf_slots.has(slot):
				# The kit's crown blob stays as the dark inside of the crown; the leaf cards sit on and around it.
				mi.set_surface_override_material(s, surface("grass", 0.5, CROWN_BLOB, {"grime": 0.0, "macro": 0.4, "rough": 4.0}))
			elif birch and slot == "White":
				mi.set_surface_override_material(s, surface("bark", 0.7, Color(1.7, 1.7, 1.66), {"grime": 0.2, "turn": true}))
			else:
				mi.set_surface_override_material(s, surface("bark", 0.55, Color(0.8, 0.76, 0.72), {"grime": 0.3, "moss": 0.3, "turn": true}))
		var ckey := kind + ("|far" if far else "")
		if not _crowns.has(ckey):
			var unit := 0.01 / 3.0 # mesh units per metre at the usual tree size
			# par-hub (4 Dec): fewer, larger clumps (the card is a solid clump of leaves now), so crowns read as masses
			# instead of a dither of thin leaves, at about half the triangles.
			# art15a A1.3: near crowns 170 -> 220 cards at 0.85x size (more, smaller clumps: no long flat card edge up
			# close); far crowns unchanged (70 cards at 3.7 m).
			_crowns[ckey] = _crown_mesh(mi.mesh, leaf_slots, 70 if far else CROWN_NEAR_CARDS, (3.7 if far else CROWN_NEAR_SIZE) * unit, hash(kind), _up_in(mi, n))
		if _crowns[ckey] != null:
			var crown := MeshInstance3D.new()
			crown.name = "Crown"
			crown.mesh = _crowns[ckey]
			crown.material_override = foliage("leaf_card", tint, 0.1, {"far_solid": 1.0, "under": CROWN_UNDER})
			# For WorldBatch: all crowns share one white leaf material, the tint goes into the vertex colours.
			crown.set_meta("batch_as", [foliage("leaf_card", Color.WHITE, 0.1, {"far_solid": 1.0, "under": CROWN_UNDER}), Color(tint.r, tint.g, tint.b, 1.0)])
			# The kit's crown blob under the cards throws the tree's shadow; the cards themselves stay out of the
			# shadow pass (hundreds of alpha-tested quads per tree, drawn again per shadow split).
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(crown)
	# Trunk collider.
	var body := StaticBody3D.new()
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.1 * size
	cyl.height = 3.0
	cs.shape = cyl
	body.add_child(cs)
	parent.add_child(body, true)
	body.position = pos + Vector3(0, 1.5, 0)
	return n

## A bush: the kit blob dark inside, leaf cards on it (no collider: Teo brushes through).
static func bush(parent: Node3D, kind: String, pos: Vector3, yaw_deg := 0.0, size := 1.2, tint := Color(0.7, 0.8, 0.55)) -> Node3D:
	var ps := load(KIT + kind + ".glb") as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.name = "Bush"
	parent.add_child(n, true)
	n.position = pos
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * size
	n.set_meta("kit", kind)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = surface("grass", 0.5, CROWN_BLOB, {"grime": 0.0, "macro": 0.4, "rough": 4.0})
		var key := "bush|" + kind
		if not _crowns.has(key):
			_crowns[key] = _crown_mesh(mi.mesh, ["Green", "DarkGreen"], 46, 1.25 * 0.01 / 1.2, hash(key), _up_in(mi, n))
		if _crowns[key] != null:
			var crown := MeshInstance3D.new()
			crown.name = "Crown"
			crown.mesh = _crowns[key]
			crown.material_override = foliage("leaf_card", tint, 0.05, {"far_solid": 1.0, "under": CROWN_UNDER})
			crown.set_meta("batch_as", [foliage("leaf_card", Color.WHITE, 0.1, {"far_solid": 1.0, "under": CROWN_UNDER}), Color(tint.r, tint.g, tint.b, 0.5)])
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(crown)
	return n

# ---------------------------------------------------------------- our own small pieces

static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi, true)
	mi.position = pos
	mi.rotation = rot
	return mi

static func box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO, collide := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := _mesh(parent, bm, mat, pos, rot)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.bit(Layers.WORLD)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

static func post(parent: Node3D, radius: float, height: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.85
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	cm.rings = 1
	return _mesh(parent, cm, mat, pos + Vector3(0, height / 2.0, 0))

## A lantern on a timber post with an arm: warm glass + a small light (no shadow). Returns the root.
static func lantern_post(parent: Node3D, pos: Vector3, yaw_deg := 0.0, lit := true) -> Node3D:
	var root := Node3D.new()
	root.name = "LanternPost"
	parent.add_child(root, true)
	root.position = pos
	root.rotation.y = deg_to_rad(yaw_deg)
	var wood := surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	post(root, 0.09, 3.1, wood, Vector3.ZERO)
	box(root, Vector3(0.9, 0.08, 0.08), wood, Vector3(0.38, 2.95, 0))
	box(root, Vector3(0.5, 0.06, 0.06), wood, Vector3(0.2, 2.72, 0), Vector3(0, 0, deg_to_rad(42)))
	var iron := metal(Color(0.12, 0.12, 0.13))
	box(root, Vector3(0.02, 0.22, 0.02), iron, Vector3(0.74, 2.82, 0))
	box(root, Vector3(0.24, 0.03, 0.24), iron, Vector3(0.74, 2.71, 0))
	box(root, Vector3(0.2, 0.03, 0.2), iron, Vector3(0.74, 2.41, 0))
	var gkey := "lantern_glow|%s" % lit
	if not _mats.has(gkey):
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(1.0, 0.8, 0.5)
		gm.emission_enabled = lit
		gm.emission = Color(1.0, 0.62, 0.26)
		gm.emission_energy_multiplier = 3.2
		_mats[gkey] = gm
	var glow: StandardMaterial3D = _mats[gkey]
	box(root, Vector3(0.16, 0.26, 0.16), glow, Vector3(0.74, 2.56, 0))
	if lit:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 1.6
		l.omni_range = 7.5
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		root.add_child(l)
		l.position = Vector3(0.74, 2.5, 0)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.bit(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.14
	cyl.height = 3.0
	cs.shape = cyl
	body.add_child(cs)
	root.add_child(body)
	body.position = Vector3(0, 1.5, 0)
	return root

## A dry-stone wall run from a to b (y = ground), `height` high, with a cap course; collides.
static func stone_wall(parent: Node3D, a: Vector3, b: Vector3, height := 1.0, thick := 0.7) -> Node3D:
	var root := Node3D.new()
	root.name = "StoneWall"
	parent.add_child(root, true)
	var d := b - a
	root.position = (a + b) * 0.5
	root.rotation.y = atan2(-d.z, d.x)
	var stone := surface("stone", 0.6, Color(0.82, 0.82, 0.8), {"grime": 0.5, "grime_height": 0.8, "moss": 0.5, "macro": 0.3})
	box(root, Vector3(d.length(), height, thick), stone, Vector3(0, height / 2.0, 0), Vector3.ZERO, true)
	box(root, Vector3(d.length(), 0.14, thick + 0.16), surface("stone", 0.9, Color(0.7, 0.7, 0.7), {"grime": 0.0, "moss": 0.6}), Vector3(0, height + 0.07, 0))
	return root

## A washing line between two posts with `sheets` linen sheets on it. The rope sags, the sheets hang from it in
## soft folds (one mesh for all sheets of a line: colour per vertex, the hem swings in the cloth shader).
## art20 P3.3: `top` = rope height at the posts (a cloth strip over a walk: >= 3.2), `colors` = sheet tints (default
## washed linen).
static func washing_line(parent: Node3D, a: Vector3, b: Vector3, sheets := 4, top := 2.22, colors: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "WashingLine"
	parent.add_child(root, true)
	var d := b - a
	root.position = (a + b) * 0.5
	root.rotation.y = atan2(-d.z, d.x)
	var half := d.length() / 2.0
	var sag := 0.07 * half + 0.06
	var wood := surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	post(root, 0.06, top + 0.13, wood, Vector3(-half, 0, 0))
	post(root, 0.06, top + 0.13, wood, Vector3(half, 0, 0))
	if not _mats.has("rope"):
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.3, 0.26, 0.2)
		_mats["rope"] = rm
	# Rope: short straight pieces along a shallow curve.
	var parts := 10
	for k in parts:
		var x0 := lerpf(-half, half, k / float(parts))
		var x1 := lerpf(-half, half, (k + 1) / float(parts))
		var y0 := top - sag * (1.0 - pow(x0 / half, 2.0))
		var y1 := top - sag * (1.0 - pow(x1 / half, 2.0))
		var seg := Vector2(x1 - x0, y1 - y0)
		box(root, Vector3(seg.length() + 0.01, 0.025, 0.025), _mats["rope"], Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0), Vector3(0, 0, seg.angle())).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mats.has("cloth|line"):
		var cm := ShaderMaterial.new()
		cm.shader = CLOTH
		cm.set_shader_parameter("albedo_tex", tex("linen_ar"))
		cm.set_shader_parameter("tint", Vector3(1.0, 0.98, 0.93))
		cm.set_shader_parameter("weave", 1.0)
		_mats["cloth|line"] = cm
	# Washed-out linen: undyed, grey-white, faded woad, oat, faded madder. (Vertex colours, so at most 1.)
	var tints := [Color(1.0, 0.98, 0.92), Color(0.86, 0.85, 0.82), Color(0.6, 0.67, 0.8), Color(0.95, 0.92, 0.84), Color(0.78, 0.6, 0.53)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var ny := 6
	for k in sheets:
		var cx := lerpf(-half + 0.8, half - 0.8, (k + 0.5) / float(sheets))
		var w := 1.0 + 0.25 * sin(k * 2.3)
		var h := 0.95 + 0.2 * cos(k * 1.7)
		var tint: Color = colors[k % colors.size()] if not colors.is_empty() else tints[k % tints.size()]
		var grid := []
		for iy in ny + 1:
			for ix in nx + 1:
				var u := ix / float(nx)
				var v := iy / float(ny)
				var x := cx + (u - 0.5) * w * (1.0 - 0.06 * v * sin(k * 1.3 + 1.0))
				# Pegged at three points: the top edge follows the rope and dips a little between the pegs.
				var y_top := top - sag * (1.0 - pow(x / half, 2.0)) - 0.035 * absf(sin(u * TAU)) - 0.012
				var fold := sin(u * 11.0 + k * 2.1) * 0.6 + sin(u * 23.0 + k) * 0.4
				var z := fold * 0.055 * (0.2 + v)
				var shade := 0.74 + 0.26 * (fold * 0.5 + 0.5)
				grid.append([Vector3(x, y_top - v * h, z), Vector2(u * w, v * h), Color(tint.r * shade, tint.g * shade, tint.b * shade), Vector3(-cos(u * 11.0 + k * 2.1) * 0.35 * (0.25 + v), 0.0, 1.0).normalized()])
		for iy in ny:
			for ix in nx:
				var i0 := iy * (nx + 1) + ix
				for i in [i0, i0 + 1, i0 + nx + 2, i0, i0 + nx + 2, i0 + nx + 1]:
					st.set_normal(grid[i][3])
					# UV.y = 0..1 down the sheet for the swing; UV2 = metres for the weave.
					st.set_uv(Vector2(grid[i][1].x, grid[i][1].y / h))
					st.set_uv2(grid[i][1])
					st.set_color(grid[i][2])
					st.add_vertex(grid[i][0])
	st.index()
	var mi := _mesh(root, st.commit(), _mats["cloth|line"], Vector3.ZERO)
	mi.name = "Sheets"
	mi.set_meta("no_batch", true) # the cloth shader swings in the line's own space
	return root

## A worn cart track over any ground: soft broken edges, wheel ruts (shader world_track). `size` = width x length
## along Z, centred on `center`.
static func track(parent: Node3D, center: Vector3, size: Vector2, strength := 0.62) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_depth = 8
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world_track.gdshader")
	m.set_shader_parameter("dirt", tex("dirt_ar"))
	m.set_shader_parameter("strength", strength)
	var mi := MeshInstance3D.new()
	mi.name = "Track"
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi, true)
	mi.position = center
	return mi

## A wooden finger post with a painted board, text on both faces (the board faces +Z / -Z at yaw 0).
static func signpost(parent: Node3D, pos: Vector3, yaw_deg: float, text: String) -> Node3D:
	var s := Node3D.new()
	s.name = "SignPost"
	parent.add_child(s, true)
	s.position = pos
	s.rotation.y = deg_to_rad(yaw_deg)
	var w := 0.35 + 0.118 * text.length()
	var wood := surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	post(s, 0.08, 2.5, wood, Vector3.ZERO)
	box(s, Vector3(w, 0.46, 0.05), surface("planks", 0.9, Color(1.15, 1.08, 0.92), {"grime": 0.1}), Vector3(w * 0.5 - 0.15, 2.1, 0))
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 44
		l.pixel_size = 0.005
		l.modulate = Color(0.2, 0.14, 0.1)
		l.outline_size = 0
		l.position = Vector3(w * 0.5 - 0.15, 2.1, 0.03 * side)
		l.rotation.y = 0.0 if side > 0.0 else PI
		s.add_child(l)
	return s
