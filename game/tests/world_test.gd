## Art pass iteration 5 ("World A"): the Thistlecombe set. No greybox block left in the hub, the kit pieces are
## there and re-surfaced, the ground / grass / sky are the real ones, and the set did not break the play space:
## Teo stands on the ground, the talk spots are free and the walks start -> Mirela -> west road are unobstructed.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _count(n: Node, pred: Callable) -> int:
	var t := 1 if pred.call(n) else 0
	for c in n.get_children():
		t += _count(c, pred)
	return t

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _ready() -> void:
	Save.path = "user://world_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	for t in ["plaster_ar", "plaster_n", "stone_ar", "cobble_ar", "cobble_n", "slate_ar", "thatch_ar", "beam_ar", "planks_ar", "grass_ar", "dirt_ar", "bark_ar", "linen_ar", "leaf_card", "grass_card", "sky_overcast"]:
		check("texture %s loads" % t, WorldKit.tex(t) != null)
	var scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(scene)
	var hub := scene.get_node("Hub")
	hub.travel_enabled = false
	var player := scene.get_node("Player") as Player
	await _wait(30)
	var village := hub.get_node_or_null("Village")
	check("village set built", village != null)
	check("no CSG greybox left in the hub", _count(scene, func(n): return n is CSGShape3D) == 0)
	var houses := get_tree().get_nodes_in_group("houses")
	check("at least 8 houses (%d)" % houses.size(), houses.size() >= 8)
	# The set is batched (WorldBatch): house meshes are merged into "Batch" meshes per material, so a house node
	# either still has re-surfaced meshes of its own or has handed them over (meta "batched_surfaces").
	var flat := 0
	var lit := 0
	for h in houses:
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				if int(mi.get_meta("batched_surfaces", 0)) == 0:
					flat += 1
				continue
			for s in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(s) == null:
					flat += 1
	var drawn := 0
	var batches := 0
	for mi: MeshInstance3D in village.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		drawn += mi.mesh.get_surface_count()
		if mi.name.begins_with("Batch"):
			batches += 1
			var m := mi.material_override
			if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled and (m as StandardMaterial3D).emission.g > 0.64:
				lit += 1
	check("every house surface is re-surfaced (flat left: %d)" % flat, flat == 0)
	check("some windows are lit (%d batches of lit glass)" % lit, lit >= 2)
	check("the set is batched (%d batches)" % batches, batches >= 10)
	check("draw budget: at most 220 mesh surfaces in the whole set (%d)" % drawn, drawn <= 220)
	for piece in ["inn", "blacksmith", "stable", "mill", "well", "marketstand_1", "cart", "barrel", "crate", "fence", "bench_1", "hay", "commontree_1", "bush_1"]:
		check("set has a %s" % piece, _count(village, func(n): return n.has_meta("kit") and n.get_meta("kit") == piece) > 0)
	var sails := village.find_child("Mill_Blades", true, false) as Node3D
	var sails_before := sails.quaternion if sails else Quaternion()
	await _wait(20)
	check("the windmill's sails turn", sails != null and not sails.quaternion.is_equal_approx(sails_before))
	check("lantern posts with lights", _count(village, func(n): return n is OmniLight3D) >= 4)
	check("washing lines", _count(village, func(n): return n.name.begins_with("WashingLine")) >= 2)
	var grass := village.get_node_or_null("Grass") as MultiMeshInstance3D
	check("grass field (%d tufts)" % (grass.multimesh.instance_count if grass else 0), grass != null and grass.multimesh.instance_count > 4000)
	var flowers := village.get_node_or_null("Flowers") as MultiMeshInstance3D
	check("wildflowers (%d)" % (flowers.multimesh.instance_count if flowers else 0), flowers != null and flowers.multimesh.instance_count > 200)
	var g0 := ThistlecombeSet.ground_at(0.0, 3.0)
	var g1 := ThistlecombeSet.ground_at(-20.0, 0.0)
	var g2 := ThistlecombeSet.ground_at(-22.0, 22.0)
	check("cobbles round the well, dirt on the west road, grass beyond", g0.x > 0.8 and g1.y > 0.8 and g2.x < 0.1 and g2.y < 0.1)
	check("no grass on the cobbles or the road", _grass_near(grass, Vector3(0, 0, 4), 3.0) == 0 and _grass_near(grass, Vector3(-18, 0, 0), 1.0) == 0)
	var env := (scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	check("real sky (panorama)", env.sky != null and env.sky.sky_material is PanoramaSkyMaterial)
	check("haze + glow + grade on", env.fog_enabled and env.glow_enabled and env.adjustment_enabled)
	var sun := scene.get_node("Sun") as DirectionalLight3D
	check("sun casts shadows", sun.shadow_enabled and sun.light_energy > 1.0)
	check("Pale fade set west of the village", WorldKit.pale_x < -15.0 and WorldKit.pale_x > -30.0)

	# --- the play space still works ---
	await _wait(40)
	check("Teo stands on the ground (y %.2f)" % player.global_position.y, absf(player.global_position.y - 0.9) < 0.25 and player.is_on_floor())
	var space := player.get_world_3d().direct_space_state
	var probe := SphereShape3D.new()
	probe.radius = 0.6
	for spot in hub.NPCS:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.transform = Transform3D(Basis(), hub.NPCS[spot]["pos"] + Vector3(0, 1.0, 0))
		q.collision_mask = Layers.bit(Layers.WORLD)
		var hits := space.intersect_shape(q, 8).filter(func(h): return village.is_ancestor_of(h["collider"]))
		check("talk spot %s is free of scenery" % spot, hits.is_empty())
	# Eval 07 SHOULD 1: nothing gets closer to the well's stone ring than a blade's width, from any side.
	var ring := Vector3(ThistlecombeSet.WELL_RING.x, 0, ThistlecombeSet.WELL_RING.y)
	var nearest := 99.0
	for k in 16:
		var dir := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
		for y in [0.3, 1.0]:
			var rq := PhysicsRayQueryParameters3D.create(ring + dir * 5.0 + Vector3(0, y, 0), ring + Vector3(0, y, 0), Layers.bit(Layers.WORLD))
			rq.exclude = [player.get_rid()]
			var rh := space.intersect_ray(rq)
			nearest = minf(nearest, (Vector3(rh["position"].x, 0, rh["position"].z) - ring).length() if rh.has("position") else 0.0)
	check("the well keeps Teo off its ring from every side (nearest %.2f m, ring %.2f m)" % [nearest, ThistlecombeSet.WELL_RING_R], nearest >= ThistlecombeSet.WELL_RING_R + 0.2)
	var npc_bodies: Array[RID] = []
	for co in scene.find_children("*", "CollisionObject3D", true, false):
		if not village.is_ancestor_of(co) and co != player:
			npc_bodies.append((co as CollisionObject3D).get_rid())
	npc_bodies.append(player.get_rid())
	var route := [Vector3(0, 1.0, 4), Vector3(5.2, 1.0, -5.4), Vector3(-9.0, 1.0, 0.0), Vector3(-31.5, 1.0, 0.0)]
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	for i in route.size() - 1:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), route[i])
		q.motion = route[i + 1] - route[i]
		q.collision_mask = Layers.bit(Layers.WORLD)
		q.exclude = npc_bodies
		var r := space.cast_motion(q)
		check("walk leg %d is clear (%.2f)" % [i, r[0]], r[0] >= 0.999)
	var q2 := PhysicsShapeQueryParameters3D.new()
	q2.shape = cap
	q2.transform = Transform3D(Basis(), Vector3(0, 1.0, 20))
	q2.motion = Vector3(0, 0, 20)
	q2.collision_mask = Layers.bit(Layers.WORLD)
	check("houses and the south wall are solid", space.cast_motion(q2)[0] < 0.9)
	q2.transform = Transform3D(Basis(), Vector3(30, 1.0, 26))
	q2.motion = Vector3(20, 0, 0)
	check("east wall keeps Teo on the hill", space.cast_motion(q2)[0] < 0.9)

	# --- in-game credits name the sources of the set ---
	scene.queue_free()
	await _wait(3)
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await _wait(3)
	title.credits_btn.pressed.emit()
	check("title has a Credits page", title.credits.visible)
	for who in ["Quaternius", "Poly Haven", "Rob Tuytel", "Dimitrios Savva", "Jarod Guest", "CC0"]:
		check("credits name %s" % who, title.credits.text.contains(who))

	print("WORLD TEST: " + ("PASS" if fails.is_empty() else "FAIL " + str(fails)))
	get_tree().quit(0 if fails.is_empty() else 1)

func _grass_near(grass: MultiMeshInstance3D, p: Vector3, r: float) -> int:
	if grass == null:
		return -1
	var n := 0
	for i in grass.multimesh.instance_count:
		if grass.multimesh.get_instance_transform(i).origin.distance_to(p) < r:
			n += 1
	return n
