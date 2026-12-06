## art21 P2 (spec 21 MAIN P2, gap 4.2): the Saltgrass Downs' grass covers the ground. Builds the Downs set into a bare
## scene and checks the instance data: Turf >= 30000 (the extra only within TURF_NEAR m of a road), the long saltgrass
## stands 0.45-0.75 m on average (knee to mid-thigh on Teo), no long tuft within 7 m of the fighting ground, no turf or
## long tuft on a road cell (paving / trodden dirt), and the ground takes the blade detail (<= 0.25, spec cap).
## art22a A1 (spec 22 PARALLEL A1 + ADDENDUM 1 QA21-05): no long tuft within LONG_KEEP = 12 m of the fighting ground (the
## hares' spawn ring is 5.5-11 m); the near blades ("near"): <= NEAR_MAX tufts, tops 0.25-0.45 m, none on a road cell,
## within 8 m of the fighting ground, within 2.5 m of the stone or within PACK_CLEAR m of a pack clearing; the Near*
## chunk MultiMeshes hold exactly the layout and are range-culled (<= 40 m); the ground mask carries the dark gaps (B)
## on grass only and solid dirt on the trodden line (QA21-02 road note).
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
	# art23a A1.2: the fighting ground's extra ring tufts are short blade tufts now ("graze"): turf + graze >= 30000.
	var gzl: Array[Transform3D] = lay["graze"]
	check("Turf + grazed blade tufts >= 30000 (%d + %d)" % [tl.size(), gzl.size()], tl.size() + gzl.size() >= 30000)
	var gzmin := 9.0
	var gzmax := 0.0
	var gzfar := 0
	var gz_base := SaltgrassSet.ARENA_RING - SaltgrassSet.ARENA_RING_CARDS # art26a A1: graze blades past this index are the extra ones
	var gx_max := 0.0
	for gi in gzl.size():
		var x := gzl[gi]
		var gh := x.basis.get_scale().y * SaltgrassSet.GRAZE_H.y
		if gi >= gz_base:
			gx_max = maxf(gx_max, gh)
			if Vector2(x.origin.x, x.origin.z).distance_to(SaltgrassSet.ARENA) > 8.01:
				gzfar += 1
			continue
		gzmin = minf(gzmin, gh)
		gzmax = maxf(gzmax, gh)
		if Vector2(x.origin.x, x.origin.z).distance_to(SaltgrassSet.ARENA) > 8.01:
			gzfar += 1
	var gzn := root.get_node_or_null("GrazeBlades") as MultiMeshInstance3D
	check("grazed blade tufts: %d, %.3f-%.3f m tall (0.06-0.09), %d beyond 8 m of the fighting ground (0), MultiMesh holds them" % [gzl.size(), gzmin, gzmax, gzfar], gzl.size() >= 2000 and gzmin >= 0.0599 and gzmax <= 0.0901 and gzfar == 0 and gzn != null and gzn.multimesh.instance_count == gzl.size())
	check("art26a: %d extra graze blades (ARENA_RING_EXTRA %d), tallest %.3f m (<= 0.09 x GRAZE_H_MUL %.2f), all inside 8 m" % [maxi(gzl.size() - gz_base, 0), SaltgrassSet.ARENA_RING_EXTRA, gx_max, SaltgrassSet.GRAZE_H_MUL], gzl.size() - gz_base <= SaltgrassSet.ARENA_RING_EXTRA and gx_max <= 0.0901 * SaltgrassSet.GRAZE_H_MUL and gx_max <= 0.13)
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
		if Vector2(p.x, p.z).distance_to(SaltgrassSet.ARENA) < SaltgrassSet.LONG_KEEP:
			near_arena += 1
		if SaltgrassSet.road_cell(p.x, p.z):
			on_road += 1
	var mean := hsum / maxf(gl.size(), 1)
	check("long saltgrass: %d tufts, mean height %.3f m (0.45-0.75), range %.2f-%.2f" % [gl.size(), mean, hmin, hmax], gl.size() > 3000 and mean >= 0.45 and mean <= 0.75 and hmin >= 0.449 and hmax <= 0.751)
	check("no long tuft within %.0f m of the fighting ground (%d)" % [SaltgrassSet.LONG_KEEP, near_arena], near_arena == 0 and SaltgrassSet.LONG_KEEP >= 12.0)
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
	# art22a A1: the near blades.
	var nl: Array[Transform3D] = lay["near"]
	var ncl: Array[Color] = lay["ncols"]
	var n_sum := 0
	var n_chunks := 0
	var n_cull := true
	for c in root.get_children():
		if c is MultiMeshInstance3D and String(c.name).begins_with("Near"):
			n_chunks += 1
			n_sum += (c as MultiMeshInstance3D).multimesh.instance_count
			n_cull = n_cull and c.visibility_range_end > 0.0 and c.visibility_range_end <= 40.0
	check("Near chunks hold the near layout (%d chunks, %d of %d)" % [n_chunks, n_sum, nl.size()], n_chunks >= 1 and n_chunks <= 16 and n_sum == nl.size() and ncl.size() == nl.size())
	check("Near chunks range-culled within 40 m", n_cull)
	var n_sh: int = lay["n_shoulder"] # art26a A1: the road-shoulder grid, the last n_sh of the near layout
	var n_first := nl.size() - n_sh
	check("near blades: 3000 <= %d < NEAR_MAX %d (no cut-off by the cap), + %d shoulder tufts (< SHOULDER_MAX %d)" % [n_first, SaltgrassSet.NEAR_MAX, n_sh, SaltgrassSet.SHOULDER_MAX], n_first >= 3000 and n_first < SaltgrassSet.NEAR_MAX and n_sh < SaltgrassSet.SHOULDER_MAX)
	var smin := 99.0
	var smax := 0.0
	var s_band := 0
	var nmin := 99.0
	var nmax := 0.0
	var n_road := 0
	var n_ar := 0
	var n_st := 0
	var n_pk := 0
	for ni in nl.size():
		var t := nl[ni]
		var h := t.basis.y.length() * SaltgrassSet.NEAR_H.y
		var q := Vector2(t.origin.x, t.origin.z)
		if ni >= n_first:
			smin = minf(smin, h)
			smax = maxf(smax, h)
			if absf(q.x) > SaltgrassSet.SHOULDER_BAND + 0.01 or SaltgrassSet.outside(q.x, q.y) > 0.0:
				s_band += 1
		else:
			nmin = minf(nmin, h)
			nmax = maxf(nmax, h)
		if SaltgrassSet.road_cell(q.x, q.y):
			n_road += 1
		if q.distance_to(SaltgrassSet.ARENA) < 8.0:
			n_ar += 1
		if q.distance_to(SaltgrassSet.STONE_POS) < 2.5:
			n_st += 1
		for c in SaltgrassSet.PACK_CLEARINGS:
			if q.distance_to(c) < SaltgrassSet.PACK_CLEAR:
				n_pk += 1
	check("near blade tops %.3f-%.3f m (0.25-0.45)" % [nmin, nmax], nmin >= 0.249 and nmax <= 0.451)
	if n_sh > 0:
		check("shoulder tufts: tops %.3f-%.3f m (SHOULDER_H %s), %d outside the %.1f m band / the field (0)" % [smin, smax, str(SaltgrassSet.SHOULDER_H), s_band, SaltgrassSet.SHOULDER_BAND], smin >= SaltgrassSet.SHOULDER_H.x - 0.001 and smax <= SaltgrassSet.SHOULDER_H.y + 0.001 and s_band == 0)
	check("no near blade on a road cell (%d), within 8 m of the fighting ground (%d), within 2.5 m of the stone (%d), in a pack clearing (%d)" % [n_road, n_ar, n_st, n_pk], n_road == 0 and n_ar == 0 and n_st == 0 and n_pk == 0)
	# art23a (ADDENDUM 1, QA22-05): the sight lanes stone -> W1 / E1 and the pack clearings hold no long tuft (or flower);
	# near blades in a lane stand <= SIGHT_NEAR_H. Lanes measured independently of in_sight_lane() (sampled segment).
	var lane_long := 0
	var clear_long := 0
	var lane_n := 0
	var lane_hi := 0.0
	var seg_pts: Array[Vector2] = []
	for t in SaltgrassSet.SIGHT_LANES:
		var tv: Vector2 = t
		var ln := tv.distance_to(SaltgrassSet.STONE_POS)
		var k := SaltgrassSet.SIGHT_FROM + SaltgrassSet.SIGHT_R # no round cap behind the lane's start
		while k <= ln:
			seg_pts.append(SaltgrassSet.STONE_POS + (tv - SaltgrassSet.STONE_POS) / ln * k)
			k += 0.25
	var fll: Array[Transform3D] = lay["fl"]
	for x in gl + fll:
		var q := Vector2(x.origin.x, x.origin.z)
		for sp in seg_pts:
			if q.distance_to(sp) <= SaltgrassSet.SIGHT_R - 0.15:
				lane_long += 1
				break
		for c in SaltgrassSet.PACK_CLEARINGS:
			if q.distance_to(c) < SaltgrassSet.PACK_CLEAR:
				clear_long += 1
	for x in nl:
		var q := Vector2(x.origin.x, x.origin.z)
		for sp in seg_pts:
			if q.distance_to(sp) <= SaltgrassSet.SIGHT_R - 0.15:
				lane_n += 1
				lane_hi = maxf(lane_hi, x.basis.get_scale().y * SaltgrassSet.NEAR_H.y)
				break
	check("sight lanes stone -> W1 / E1: %d long tufts / flowers in them (0), %d near blades, tallest %.3f m (<= %.2f)" % [lane_long, lane_n, lane_hi, SaltgrassSet.SIGHT_NEAR_H], lane_long == 0 and lane_hi <= SaltgrassSet.SIGHT_NEAR_H + 0.001)
	check("pack clearings %s: %d long tufts / flowers inside (0)" % [str(SaltgrassSet.PACK_CLEARINGS), clear_long], clear_long == 0 and SaltgrassSet.PACK_CLEARINGS[0] == Vector2(-20, 0) and SaltgrassSet.PACK_CLEARINGS[2] == Vector2(-9, 18))
	# art23a A0: one sun for the walk hub -> Downs. Build the Downs light into a scene with a Sun + WorldEnvironment.
	var ls := Node3D.new()
	add_child(ls)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	ls.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	ls.add_child(sun)
	SaltgrassSet._light(ls)
	var dd := Basis.from_euler(sun.rotation_degrees * PI / 180.0) * Vector3.FORWARD
	var hd := Basis.from_euler(ThistlecombeSet.HUB_SUN_ROT * PI / 180.0) * Vector3.FORWARD
	var ang := rad_to_deg(dd.angle_to(hd))
	check("Downs sun %s vs hub sun %s: %.2f deg apart (<= 6)" % [str(sun.rotation_degrees), str(ThistlecombeSet.HUB_SUN_ROT), ang], ang <= 6.0)
	var env := we.environment
	check("Downs light: energy %.2f (1.3-1.6), ambient %.2f (0.60-0.70), lit saturation %.2f, fog %.4f / sky affect %.2f" % [sun.light_energy, env.ambient_light_energy if env else -1.0, env.adjustment_saturation if env else -1.0, env.fog_density if env else -1.0, env.fog_sky_affect if env else -1.0], env != null and sun.light_energy >= 1.3 and sun.light_energy <= 1.6 and env.ambient_light_energy >= 0.6 and env.ambient_light_energy <= 0.7)
	# art24a A0: the Downs' own air, lighter than the hub's 0.012 (its far shapes stand 40-100 m off, the hub's 20-40 m)
	var fogd := env.fog_density if env else -1.0
	check("Downs air: fog %.4f / sky affect %.2f = DOWNS_FOG %s, density 0.005-0.011 (lighter than the hub's 0.012)" % [fogd, env.fog_sky_affect if env else -1.0, str(SaltgrassSet.DOWNS_FOG)], env != null and absf(fogd - SaltgrassSet.DOWNS_FOG.x) < 0.00001 and absf(env.fog_sky_affect - SaltgrassSet.DOWNS_FOG.y) < 0.0001 and fogd >= 0.005 and fogd <= 0.011)
	# art23a A1.3: three tints on the near tufts (olive / drift x 0.9 / straw), each 20-50 % of them
	var nclr: Array[Color] = lay["ncols"]
	var n_ol := 0
	var n_st2 := 0
	for c in nclr:
		var rb := c.r / maxf(c.b, 0.001)
		if rb > 1.36:
			n_st2 += 1   # straw 1.12 / 0.78 = 1.44
		elif absf(rb - 0.86 / 0.74) < 0.01 and absf(c.g / maxf(c.b, 0.001) - 0.9 / 0.74) < 0.01:
			n_ol += 1    # olive 0.86 / 0.74 = 1.16 (exact ratio)
	var fo := float(n_ol) / maxf(nclr.size(), 1)
	var fs := float(n_st2) / maxf(nclr.size(), 1)
	check("near tufts in three tints (by colour; drift tints that sit on olive / straw count there): olive %.0f %%, straw %.0f %%, other %.0f %% (olive, straw 20-50 %%, other >= 10 %%)" % [fo * 100.0, fs * 100.0, (1.0 - fo - fs) * 100.0], fo >= 0.2 and fo <= 0.5 and fs >= 0.2 and fs <= 0.5 and 1.0 - fo - fs >= 0.1)
	# the ground mask: dark gaps on grass only, solid dirt on the trodden line
	var gq := SaltgrassSet.gap_shade(-8.0, 0.0, SaltgrassSet.ground_at(-8.0, 0.0))
	var gr := SaltgrassSet.gap_shade(0.0, -3.0, SaltgrassSet.ground_at(0.0, -3.0))
	check("dark gaps: near grass B %.2f (1 - B*0.55 = %.2f), trodden line B %.2f" % [gq, 1.0 - gq * 0.55, gr], absf((1.0 - gq * 0.55) - SaltgrassSet.GAP_NEAR) < 0.02 and gr < 0.05)
	var ter := root.get_node_or_null("Terrain") as MeshInstance3D
	var bd: float = (ter.material_override as ShaderMaterial).get_shader_parameter("blade_detail") if ter else -1.0
	check("ground blade detail on, within the spec cap (%.2f)" % bd, bd > 0.0 and bd <= 0.25)
	if fails.is_empty():
		print("PASS downs_cover_test")
	else:
		print("FAIL downs_cover_test: " + ", ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
