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
	m.set_shader_parameter("pale_x", pale_x)
	m.set_shader_parameter("pale_w", pale_w)
	_mats[key] = m
	return m

## Leaf cards scattered over the kit tree's crown surfaces (the green blobs): `count` quads of `card_size` (in the
## mesh's own units), each facing roughly outward with a random lean, normals rounded over the crown.
static func _crown_mesh(src: Mesh, leaf_slots: Array, count: int, card_size: float, seed_n: int) -> ArrayMesh:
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
		p += out * card_size * rng.randf_range(-0.25, 0.12)
		# Card plane: faces outward, tipped by a random lean so crowns are not a shell of parallel cards.
		var face := (out + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8).normalized()
		var ax := face.cross(Vector3(0.3, 0.2, 1.0).normalized())
		if ax.length() < 0.2:
			ax = face.cross(Vector3.RIGHT)
		ax = ax.normalized().rotated(face, rng.randf() * TAU)
		var ay := face.cross(ax).normalized()
		var h := card_size * rng.randf_range(0.75, 1.25) * 0.5
		var shade := rng.randf_range(0.72, 1.12)
		var col := Color(shade, shade * rng.randf_range(0.94, 1.05), shade * 0.95, 1.0)
		var nrm := (out * 0.85 + face * 0.15).normalized()
		var corners := [p - ax * h - ay * h, p + ax * h - ay * h, p + ax * h + ay * h, p - ax * h + ay * h]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(uvs[i])
			st.set_color(col)
			st.add_vertex(corners[i])
	return st.commit()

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
				mi.set_surface_override_material(s, surface("grass", 0.5, Color(0.2, 0.34, 0.1), {"grime": 0.0, "macro": 0.4, "rough": 4.0}))
			elif birch and slot == "White":
				mi.set_surface_override_material(s, surface("bark", 0.7, Color(1.7, 1.7, 1.66), {"grime": 0.2, "turn": true}))
			else:
				mi.set_surface_override_material(s, surface("bark", 0.55, Color(0.8, 0.76, 0.72), {"grime": 0.3, "moss": 0.3, "turn": true}))
		var ckey := kind + ("|far" if far else "")
		if not _crowns.has(ckey):
			var unit := 0.01 / 3.0 # mesh units per metre at the usual tree size
			_crowns[ckey] = _crown_mesh(mi.mesh, leaf_slots, 130 if far else 340, (2.5 if far else 1.9) * unit, hash(kind))
		if _crowns[ckey] != null:
			var crown := MeshInstance3D.new()
			crown.name = "Crown"
			crown.mesh = _crowns[ckey]
			crown.material_override = foliage("leaf_card", tint, 0.1)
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
		mi.material_override = surface("grass", 0.5, Color(0.2, 0.34, 0.1), {"grime": 0.0, "macro": 0.4, "rough": 4.0})
		var key := "bush|" + kind
		if not _crowns.has(key):
			_crowns[key] = _crown_mesh(mi.mesh, ["Green", "DarkGreen"], 90, 0.85 * 0.01 / 1.2, hash(key))
		if _crowns[key] != null:
			var crown := MeshInstance3D.new()
			crown.name = "Crown"
			crown.mesh = _crowns[key]
			crown.material_override = foliage("leaf_card", tint, 0.05)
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
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.5)
	glow.emission_enabled = lit
	glow.emission = Color(1.0, 0.62, 0.26)
	glow.emission_energy_multiplier = 3.2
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

## A washing line between two posts with `sheets` linen sheets on it.
static func washing_line(parent: Node3D, a: Vector3, b: Vector3, sheets := 4) -> Node3D:
	var root := Node3D.new()
	root.name = "WashingLine"
	parent.add_child(root, true)
	var d := b - a
	root.position = (a + b) * 0.5
	root.rotation.y = atan2(-d.z, d.x)
	var half := d.length() / 2.0
	var wood := surface("beam", 0.7, Color(0.8, 0.74, 0.68), {"grime": 0.3})
	post(root, 0.06, 2.35, wood, Vector3(-half, 0, 0))
	post(root, 0.06, 2.35, wood, Vector3(half, 0, 0))
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.3, 0.26, 0.2)
	box(root, Vector3(half * 2.0, 0.025, 0.025), rope, Vector3(0, 2.22, 0))
	var tints := [Color(1.25, 1.22, 1.12), Color(1.1, 1.06, 0.95), Color(0.75, 0.82, 0.95), Color(1.2, 1.15, 1.0), Color(0.95, 0.72, 0.6)]
	for k in sheets:
		var x := lerpf(-half + 0.8, half - 0.8, (k + 0.5) / float(sheets))
		var w := 1.0 + 0.25 * sin(k * 2.3)
		var h := 0.95 + 0.2 * cos(k * 1.7)
		var q := QuadMesh.new()
		q.size = Vector2(w, h)
		q.subdivide_width = 6
		q.subdivide_depth = 6
		var tint: Color = tints[k % tints.size()]
		var key := "cloth|" + str(tint)
		if not _mats.has(key):
			var cm := ShaderMaterial.new()
			cm.shader = CLOTH
			cm.set_shader_parameter("albedo_tex", tex("linen_ar"))
			cm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
			_mats[key] = cm
		_mesh(root, q, _mats[key], Vector3(x, 2.22 - h / 2.0, 0)).name = "Sheet"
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
