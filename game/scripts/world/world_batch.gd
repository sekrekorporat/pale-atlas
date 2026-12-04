## Static batching for a finished set (par-hub, 4 Dec). The Compatibility / WebGL2 renderer draws every mesh surface
## of every node as its own draw call, once for the view and again for each shadow split, so a village of kit pieces
## costs hundreds of calls. `WorldBatch.bake(root)` walks a built set, gathers every static MeshInstance3D surface
## that shares a material (same Material object) and a ground cell, bakes the transforms and replaces them with one
## merged mesh per material + cell ("Batch*" nodes under `root`). The kit nodes stay (metas, groups, colliders, lights);
## only their meshes are taken away.
##   - skip a node and everything under it:  node.set_meta("no_batch", true)   (moving parts, object-space shaders)
##   - draw a mesh with another material and bake a colour into its vertices:
##       node.set_meta("batch_as", [material, Color])   (tree crowns: one white-tint leaf material, tint per vertex)
##   - hide a small thing beyond a distance:  node.set_meta("batch_range", 70.0)  (inherited by the nodes under it)
## Shadows: the shadow pass does not care about materials, so with `merge_shadows` every caster of a cell also goes
## into ONE positions-only "Shadow" mesh (shadows only) and the visible batches stop casting.
## Safe for our world shaders: world_surface and world_foliage work from world positions, not from the node.
class_name WorldBatch
extends RefCounted

## Returns {"meshes": merged away, "surfaces": surfaces merged, "batches": draw items made, "verts": n}.
static func bake(root: Node3D, cell := 32.0, merge_shadows := true) -> Dictionary:
	var buckets := {}
	var taken: Array[MeshInstance3D] = []
	var stats := {"meshes": 0, "surfaces": 0, "batches": 0, "verts": 0}
	_walk(root, root, Transform3D.IDENTITY, cell, 0.0, buckets, taken, stats)
	for mi in taken:
		mi.set_meta("batched_surfaces", mi.mesh.get_surface_count())
		mi.mesh = null
	var shadows := {}
	var holder := Node3D.new()
	holder.name = "Batches"
	holder.set_meta("no_batch", true)
	root.add_child(holder)
	for key in buckets:
		var b: Dictionary = buckets[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b["v"]
		arr[Mesh.ARRAY_NORMAL] = b["n"]
		if b["has_uv"]:
			arr[Mesh.ARRAY_TEX_UV] = b["uv"]
		if b["has_col"]:
			arr[Mesh.ARRAY_COLOR] = b["col"]
		arr[Mesh.ARRAY_INDEX] = b["idx"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out := MeshInstance3D.new()
		out.name = "Batch"
		out.mesh = am
		out.material_override = b["mat"]
		out.cast_shadow = b["shadow"]
		if merge_shadows and b["shadow"] == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sk := "%d|%d" % [b["cx"], b["cz"]]
			if not shadows.has(sk):
				shadows[sk] = {"v": PackedVector3Array(), "idx": PackedInt32Array()}
			var sv: PackedVector3Array = shadows[sk]["v"]
			var si: PackedInt32Array = shadows[sk]["idx"]
			var sbase := sv.size()
			sv.append_array(b["v"])
			var bi: PackedInt32Array = b["idx"]
			var sat := si.size()
			si.resize(sat + bi.size())
			for i in bi.size():
				si[sat + i] = bi[i] + sbase
			shadows[sk]["v"] = sv
			shadows[sk]["idx"] = si
		if b["range"] > 0.0:
			out.visibility_range_end = b["range"]
		holder.add_child(out, true)
		stats["batches"] += 1
		stats["verts"] += (b["v"] as PackedVector3Array).size()
	var shadow_mat := StandardMaterial3D.new()
	for sk in shadows:
		var sarr := []
		sarr.resize(Mesh.ARRAY_MAX)
		sarr[Mesh.ARRAY_VERTEX] = shadows[sk]["v"]
		sarr[Mesh.ARRAY_INDEX] = shadows[sk]["idx"]
		var sm := ArrayMesh.new()
		sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sarr)
		var smi := MeshInstance3D.new()
		smi.name = "Shadow"
		smi.mesh = sm
		smi.material_override = shadow_mat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		holder.add_child(smi, true)
		stats["shadow_meshes"] = int(stats.get("shadow_meshes", 0)) + 1
	root.set_meta("batch_stats", stats)
	return stats

static func _walk(n: Node, root: Node3D, xf: Transform3D, cell: float, rng: float, buckets: Dictionary, taken: Array[MeshInstance3D], stats: Dictionary) -> void:
	if n != root:
		if n.has_meta("no_batch") or not (n is Node3D) or not (n as Node3D).visible:
			return
		xf = xf * (n as Node3D).transform
	if n.has_meta("batch_range"):
		rng = float(n.get_meta("batch_range"))
	if n is MeshInstance3D:
		_take(n as MeshInstance3D, xf, cell, rng, buckets, taken, stats)
	for c in n.get_children():
		_walk(c, root, xf, cell, rng, buckets, taken, stats)

static func _take(mi: MeshInstance3D, xf: Transform3D, cell: float, rng: float, buckets: Dictionary, taken: Array[MeshInstance3D], stats: Dictionary) -> void:
	var mesh := mi.mesh
	if mesh == null or mi.skin != null or mesh.get_surface_count() == 0:
		return
	var alt: Array = mi.get_meta("batch_as", [])
	var mats: Array[Material] = []
	for s in mesh.get_surface_count():
		var m: Material = alt[0] if alt.size() > 0 else mi.material_override
		if m == null:
			m = mi.get_surface_override_material(s)
		if m == null:
			m = mesh.surface_get_material(s)
		if m == null or (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES):
			return # leave the whole instance as it is
		mats.append(m)
	var centre := xf * mi.get_aabb().get_center()
	var cx := int(floor(centre.x / cell + 0.5))
	var cz := int(floor(centre.z / cell + 0.5))
	var nx := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	var flip := xf.basis.determinant() < 0.0
	var tint: Color = alt[1] if alt.size() > 1 else Color.WHITE
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if vs.is_empty():
			continue
		var key := "%d|%d|%d|%d|%d" % [mats[s].get_instance_id(), mi.cast_shadow, cx, cz, int(rng)]
		if not buckets.has(key):
			buckets[key] = {"mat": mats[s], "shadow": mi.cast_shadow, "range": rng, "has_uv": false, "has_col": false, "cx": cx, "cz": cz,
				"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "col": PackedColorArray(), "idx": PackedInt32Array()}
		var b: Dictionary = buckets[key]
		var bv: PackedVector3Array = b["v"]
		var bn: PackedVector3Array = b["n"]
		var buv: PackedVector2Array = b["uv"]
		var bcol: PackedColorArray = b["col"]
		var base := bv.size()
		var count := vs.size()
		bv.append_array(xf * vs)
		if arr[Mesh.ARRAY_NORMAL] != null:
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			bn.append_array(nx * ns)
		else:
			var up := PackedVector3Array()
			up.resize(count)
			up.fill(Vector3.UP)
			bn.append_array(up)
		var uvs := PackedVector2Array()
		if arr[Mesh.ARRAY_TEX_UV] != null:
			uvs = arr[Mesh.ARRAY_TEX_UV]
			b["has_uv"] = true
		else:
			uvs.resize(count)
		buv.append_array(uvs)
		var cols := PackedColorArray()
		if arr[Mesh.ARRAY_COLOR] != null:
			cols = arr[Mesh.ARRAY_COLOR]
			b["has_col"] = true
			if tint != Color.WHITE:
				cols = cols.duplicate()
				for i in count:
					cols[i] = cols[i] * tint
		else:
			cols.resize(count)
			cols.fill(tint)
			if tint != Color.WHITE:
				b["has_col"] = true
		bcol.append_array(cols)
		b["v"] = bv
		b["n"] = bn
		b["uv"] = buv
		b["col"] = bcol
		var out: PackedInt32Array = b["idx"]
		var at := out.size()
		if arr[Mesh.ARRAY_INDEX] != null:
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			out.resize(at + idx.size())
			if flip:
				for i in range(0, idx.size(), 3):
					out[at + i] = idx[i] + base
					out[at + i + 1] = idx[i + 2] + base
					out[at + i + 2] = idx[i + 1] + base
			else:
				for i in idx.size():
					out[at + i] = idx[i] + base
		else:
			out.resize(at + count)
			if flip:
				for i in range(0, count, 3):
					out[at + i] = base + i
					out[at + i + 1] = base + i + 2
					out[at + i + 2] = base + i + 1
			else:
				for i in count:
					out[at + i] = base + i
		b["idx"] = out
		stats["surfaces"] += 1
	taken.append(mi)
	stats["meshes"] += 1
