## art12 (spec 12 P2 acceptance), after QA 11's qa_probe.gd: every frame of demo "moth" between T0 and T1, a 7 x 11
## grid of points on the Cantor (QA's box incl. the ropes = "full", and the body without the ropes = "body") is
## segment-tested from the camera against every visible solid (exact triangles). A solid counts as "faded" while its
## CamFade strength is >= 0.5 (it is then drawn as a screen-door). Prints per frame:
##   [cover t] full all=X% solid=Y% | body all=X% solid=Y% | <occluder>=n%(f 0.80) ...
## Use: register as a temporary autoload (never committed), run HEADLESS=1 tools/record_clip.sh moth, read the log.
extends Node

var T0 := 12.0
var T1 := 14.0
var faces_cache := {}

func _ready() -> void:
	process_priority = 1000 # after the player's camera update and the belfry's fade update
	for a in OS.get_cmdline_user_args():
		if a.begins_with("probe_t0="):
			T0 = float(a.substr(9))
		if a.begins_with("probe_t1="):
			T1 = float(a.substr(9))

func _faces(gi: GeometryInstance3D) -> PackedVector3Array:
	var id := gi.get_instance_id()
	if faces_cache.has(id):
		return faces_cache[id]
	var f := PackedVector3Array()
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
		f = (gi as MeshInstance3D).mesh.get_faces()
	elif gi is CSGShape3D:
		var ms: Array = (gi as CSGShape3D).get_meshes()
		if ms.size() >= 2 and ms[1]:
			f = (ms[1] as Mesh).get_faces()
	faces_cache[id] = f
	return f

func _blocks(gi: GeometryInstance3D, a: Vector3, b: Vector3) -> bool:
	var box: AABB = gi.global_transform * gi.get_aabb()
	if box.intersects_segment(a, b) == null and not box.has_point(a):
		return false
	var f := _faces(gi)
	if f.is_empty():
		return true
	var inv := gi.global_transform.affine_inverse()
	var la := inv * a
	var lb := inv * b
	for i in range(0, f.size(), 3):
		if Geometry3D.segment_intersects_triangle(la, lb, f[i], f[i + 1], f[i + 2]) != null:
			return true
	return false

func _all_geo(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and (c as Node3D).is_visible_in_tree():
			out.append(c)
		_all_geo(c, out)

func _vis_aabb(n: Node, acc: Array, ropes: bool) -> void:
	if not ropes and String(n.name) == "Line":
		return
	if n is VisualInstance3D and (n as Node3D).is_visible_in_tree() and not (n is Label3D):
		var b: AABB = (n as VisualInstance3D).global_transform * (n as VisualInstance3D).get_aabb()
		if acc.is_empty():
			acc.append(b)
		else:
			acc[0] = (acc[0] as AABB).merge(b)
	for c in n.get_children():
		_vis_aabb(c, acc, ropes)

func _process(_delta: float) -> void:
	var demo := get_node_or_null("/root/Demo")
	if demo == null or not demo.active:
		return
	var lt: float = demo.log_t
	if lt < T0 or lt > T1:
		return
	var player: Player = demo.player
	if not is_instance_valid(player):
		return
	var bel := get_tree().current_scene.get_node_or_null("Belfry")
	if bel == null or not is_instance_valid(bel.moth):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var m: Node3D = bel.moth
	var geos: Array = []
	_all_geo(get_tree().current_scene, geos)
	var cand := []
	for g in geos:
		var gi := g as GeometryInstance3D
		if gi is Label3D or gi is GPUParticles3D or gi is CPUParticles3D:
			continue
		if gi == m or m.is_ancestor_of(gi) or gi == player or player.is_ancestor_of(gi):
			continue
		cand.append(gi)
	var cp := cam.global_position
	var full := _grid(cp, m, cand, true)
	var body := _grid(cp, m, cand, false)
	var parts := []
	for k in body[2]:
		parts.append("%s=%d%%(f %.2f)" % [k, body[2][k][0], body[2][k][1]])
	print("[cover %6.3f] cam=%s full all=%d%% solid=%d%% | body all=%d%% solid=%d%% | %s" % [lt, str(cp), full[0], full[1], body[0], body[1], "  ".join(parts)])

func _grid(cp: Vector3, m: Node3D, cand: Array, ropes: bool) -> Array:
	var acc := []
	_vis_aabb(m, acc, ropes)
	if acc.is_empty():
		return [0, 0, {}]
	var box: AABB = acc[0]
	var ctr := box.get_center()
	var fwd := (ctr - cp).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var w := maxf(box.size.x, box.size.z) * 0.6
	var h := box.size.y
	var cnt := {}
	var total := 0
	var blocked := 0
	var solid := 0
	for iu in 7:
		for iv in 11:
			var p := ctr + right * w * (iu / 6.0 - 0.5) + Vector3.UP * h * (iv / 10.0 - 0.5)
			total += 1
			var any := false
			var any_solid := false
			for gi in cand:
				if _blocks(gi, cp, p):
					var f := CamFade.current(gi)
					var k := String((gi as Node).name) if gi.is_in_group("cam_fade") else str((gi as Node).get_path()).replace("/root/DrownedBelfry/", "")
					if not cnt.has(k):
						cnt[k] = [0, f]
					cnt[k][0] += 1
					any = true
					if f < 0.5:
						any_solid = true
			if any:
				blocked += 1
			if any_solid:
				solid += 1
	for k in cnt:
		cnt[k][0] = int(100.0 * cnt[k][0] / total)
	return [int(100.0 * blocked / total), int(100.0 * solid / total), cnt]
