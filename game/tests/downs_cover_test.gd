## art21 P2 (spec 21 MAIN P2, gap 4.2): the Saltgrass Downs' grass covers the ground. Builds the Downs set into a bare
## scene and checks the instance data: Turf >= 30000 (the extra only within TURF_NEAR m of a road), the long saltgrass
## stands 0.45-0.75 m on average (knee to mid-thigh on Teo), no long tuft within 7 m of the fighting ground, no turf or
## long tuft on a road cell (paving / trodden dirt), and the ground takes the blade detail (<= 0.25, spec cap).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _ready() -> void:
	var scene := Node3D.new()
	add_child(scene)
	var root := SaltgrassSet.build(scene)
	await get_tree().process_frame
	var turf := root.get_node_or_null("Turf") as MultiMeshInstance3D
	var grass := root.get_node_or_null("Grass") as MultiMeshInstance3D
	check("Turf and Grass are built", turf != null and grass != null)
	if turf == null or grass == null:
		print("FAIL downs_cover_test")
		get_tree().quit(1)
		return
	var lay := SaltgrassSet.cover_layout() # headless runs keep no MultiMesh buffers: the placement data itself
	var tl: Array[Transform3D] = lay["turf"]
	var gl: Array[Transform3D] = lay["tf"]
	check("MultiMeshes hold the layout (%d turf, %d long)" % [turf.multimesh.instance_count, grass.multimesh.instance_count], turf.multimesh.instance_count == tl.size() and grass.multimesh.instance_count == gl.size())
	check("Turf instances >= 30000 (%d)" % tl.size(), tl.size() >= 30000)
	check("Turf instances <= TURF_MAX + the fighting ground's ring (%d)" % tl.size(), tl.size() <= SaltgrassSet.TURF_MAX + 3000)
	var hsum := 0.0
	var hmin := 99.0
	var hmax := 0.0
	var near_arena := 0
	var on_road := 0
	for i in gl.size():
		var t := gl[i]
		var h := t.basis.y.length() * SaltgrassSet.BLADE_TALL
		hsum += h
		hmin = minf(hmin, h)
		hmax = maxf(hmax, h)
		var p := t.origin
		if Vector2(p.x, p.z).distance_to(SaltgrassSet.ARENA) < 7.0:
			near_arena += 1
		if SaltgrassSet.road_cell(p.x, p.z):
			on_road += 1
	var mean := hsum / maxf(gl.size(), 1)
	check("long saltgrass: %d tufts, mean height %.3f m (0.45-0.75), range %.2f-%.2f" % [gl.size(), mean, hmin, hmax], gl.size() > 3000 and mean >= 0.45 and mean <= 0.75 and hmin >= 0.449 and hmax <= 0.751)
	check("no long tuft within 7 m of the fighting ground (%d)" % near_arena, near_arena == 0)
	check("no long tuft on a road cell (%d)" % on_road, on_road == 0)
	var t_road := 0
	var t_far := 0
	for i in tl.size():
		var p := tl[i].origin
		if SaltgrassSet.road_cell(p.x, p.z):
			t_road += 1
		if i >= SaltgrassSet.TURF_BASE and SaltgrassSet.path_dist(p.x, p.z) > SaltgrassSet.TURF_NEAR + 0.5 and Vector2(p.x, p.z).distance_to(SaltgrassSet.ARENA) > 8.5:
			t_far += 1
	check("no turf on a road cell (%d of %d)" % [t_road, tl.size()], t_road == 0)
	check("turf past the old cap lies within %.0f m of a road or the fighting ground (%d outside)" % [SaltgrassSet.TURF_NEAR, t_far], t_far == 0)
	var ter := root.get_node_or_null("Terrain") as MeshInstance3D
	var bd: float = (ter.material_override as ShaderMaterial).get_shader_parameter("blade_detail") if ter else -1.0
	check("ground blade detail on, within the spec cap (%.2f)" % bd, bd > 0.0 and bd <= 0.25)
	if fails.is_empty():
		print("PASS downs_cover_test")
	else:
		print("FAIL downs_cover_test: " + ", ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
