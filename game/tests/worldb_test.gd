## Parallel sprint, "World B": the Saltgrass Downs set and the Drowned Belfry set. No flat grey greybox block is
## left on show in either scene, the sets are built (terrain, walls, grass, water, candles, bells), and they did
## not break the play space: Teo stands on the ground, the walks to the waystone, the fighting ground and both
## lanes are free, the pasture is closed off, and the Belfry's start and stair are free.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

## Visible CSG shapes that still wear a plain flat material (the greybox look). Lamps (emissive) do not count.
func _grey(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for c in scene.find_children("*", "CSGShape3D", true, false):
		var s := c as CSGShape3D
		if not s.is_visible_in_tree():
			continue
		var m: Material = s.get("material")
		if m is ShaderMaterial:
			continue
		if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
			continue
		out.append(String(s.name))
	return out

func _blocked(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.bit(Layers.WORLD))
	return not space.intersect_ray(q).is_empty()

func _ready() -> void:
	Save.path = "user://worldb_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	# ---------------- Saltgrass Downs
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var player := main.get_node("Player") as Player
	await _wait(40)
	var st := main.get_node_or_null("SaltgrassSet")
	check("field: set built", st != null)
	var grey := _grey(main)
	check("field: no grey greybox block on show (%s)" % ", ".join(grey), grey.is_empty())
	check("field: terrain mesh", st != null and st.get_node_or_null("Terrain") is MeshInstance3D)
	var grass := st.get_node_or_null("Grass") as MultiMeshInstance3D if st else null
	check("field: grass is one MultiMesh (%d tufts)" % (grass.multimesh.instance_count if grass else 0), grass != null and grass.multimesh.instance_count > 3000)
	var turf := st.get_node_or_null("Turf") as MultiMeshInstance3D if st else null
	var ros := st.get_node_or_null("Rosettes") as MultiMeshInstance3D if st else null
	check("field: short turf (%d) and flat clumps (%d) cover the ground between the long tufts" % [turf.multimesh.instance_count if turf else 0, ros.multimesh.instance_count if ros else 0], turf != null and ros != null and turf.multimesh.instance_count > 9000 and ros.multimesh.instance_count > 600)
	check("field: walls, caps and ruin are merged meshes", st != null and st.get_node_or_null("Walls") != null and st.get_node_or_null("WallCaps") != null and st.get_node_or_null("Ruin") != null)
	var kit := 0
	for n in st.get_children():
		if n.has_meta("kit"):
			kit += 1
	check("field: rocks, trees and hedges from the kit (%d)" % kit, kit >= 40)
	var env := (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	check("field: overcast sky + haze", env.sky != null and env.sky.sky_material is PanoramaSkyMaterial and env.fog_enabled)
	check("field: Teo stands on the ground (y %.2f)" % player.global_position.y, player.global_position.y > 0.5 and player.global_position.y < 1.4)
	var space := main.get_world_3d().direct_space_state
	var eye := Vector3(0, 1.0, 0)
	# Eval 07 SHOULD 1: the collider round the waystone lies outside its dressed shaft (bands), from every side.
	var stone := Vector3(SaltgrassSet.STONE_POS.x, 0, SaltgrassSet.STONE_POS.y)
	var nearest := 99.0
	for k in 16:
		var dir := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
		for y in [0.5, 1.2, 2.2]:
			var rq := PhysicsRayQueryParameters3D.create(stone + dir * 5.0 + Vector3(0, y, 0), stone + Vector3(0, y, 0), Layers.bit(Layers.WORLD))
			rq.exclude = [player.get_rid()]
			var rh := space.intersect_ray(rq)
			nearest = minf(nearest, (Vector3(rh["position"].x, 0, rh["position"].z) - stone).length() if rh.has("position") else 0.0)
	check("field: the waystone keeps Teo off its dressed shaft (nearest %.2f m, bands %.2f m)" % [nearest, SaltgrassSet.WAYSTONE_BAND_R], nearest >= SaltgrassSet.WAYSTONE_BAND_R + 0.15)
	check("field: start -> waystone side is free", not _blocked(space, Vector3(0, 1, 4) , Vector3(1.6, 1, -5.5)))
	check("field: waystone -> fighting ground is free", not _blocked(space, Vector3(1.6, 1, -8), Vector3(0, 1, -26)))
	check("field: south lane is free", not _blocked(space, Vector3(0, 1, 6), Vector3(0, 1, 58)))
	check("field: north lane is free", not _blocked(space, Vector3(0, 1, -28), Vector3(0, 1, -60)))
	check("field: the pasture is closed (west, east, banks of the lane)", _blocked(space, eye + Vector3(-20, 0, 0), eye + Vector3(-40, 0, 0)) and _blocked(space, eye + Vector3(40, 0, -20), eye + Vector3(75, 0, -20)) and _blocked(space, Vector3(0, 1, 40), Vector3(12, 1, 40)))
	check("field: terrain is level where people walk", absf(SaltgrassSet.height(0, 30)) < 0.01 and absf(SaltgrassSet.height(0, -26)) < 0.01 and absf(SaltgrassSet.height(1.5, -8)) < 0.01)
	check("field: the downs rise beyond the walls", SaltgrassSet.height(-60, 0) > 1.5 and SaltgrassSet.height(12, 44) > 1.0)
	main.queue_free()
	await _wait(5)
	# ---------------- the Drowned Belfry
	var scene: Node3D = load("res://scenes/belfry.tscn").instantiate()
	add_child(scene)
	var bel := scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	bel.set("travel_enabled", false)
	var p2 := scene.get_node("Player") as Player
	await _wait(40)
	grey = _grey(scene)
	check("belfry: no grey greybox block on show (%s)" % ", ".join(grey), grey.is_empty())
	var bs := bel.get_node_or_null("BelfrySet")
	check("belfry: set built", bs != null)
	var water := bel.get("water") as MeshInstance3D
	check("belfry: the flood has the water shader", water != null and water.material_override is ShaderMaterial)
	var candles := bs.get_node_or_null("Candles") as MultiMeshInstance3D if bs else null
	check("belfry: candles (%d) with flames" % (candles.multimesh.instance_count if candles else 0), candles != null and candles.multimesh.instance_count >= 20 and bs.get_node_or_null("CandleFlames") != null)
	check("belfry: masonry, rubble and timber are merged meshes", bs != null and bs.get_node_or_null("Masonry") != null and bs.get_node_or_null("Rubble") != null and bs.get_node_or_null("Timber") != null)
	var chamber := bel.get("chamber") as Node3D
	var bells := 0
	for c in chamber.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh and (c as MeshInstance3D).mesh.get_faces().size() > 300 and not String(c.name).begins_with("Tower") and not String(c.name).begins_with("BellFrame"):
			bells += 1
	check("belfry: three cast bells in the tower (%d)" % bells, bells == 3)
	check("belfry: tower stonework goes with the chamber floor", chamber.get_node_or_null("TowerStone") != null)
	var env2 := (scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	check("belfry: overcast sky + haze", env2.sky != null and env2.sky.sky_material is PanoramaSkyMaterial and env2.fog_enabled)
	check("belfry: Teo stands at the door (y %.2f)" % p2.global_position.y, p2.global_position.y > 0.5 and p2.global_position.y < 1.4)
	var sp2 := scene.get_world_3d().direct_space_state
	check("belfry: door -> nave is free", not _blocked(sp2, Vector3(0, 1, 1.5), Vector3(0, 1, -18)))
	check("belfry: the braziers and the vestry can be reached", not _blocked(sp2, Vector3(0, 1, -9), Vector3(4.6, 1, -14.6)) and not _blocked(sp2, Vector3(0, 1, -9), Vector3(-4.6, 1, -4.2)) and not _blocked(sp2, Vector3(0, 1, -9.5), Vector3(10.2, 1, -9.2)))
	bel.call("_drain", true)
	await _wait(10)
	check("belfry: the stair is free once drained", not _blocked(sp2, Vector3(0, 1, -18), Vector3(0, 1, -23.5)))
	print("WORLDB TEST: " + ("PASS" if fails.is_empty() else "FAILED %d: %s" % [fails.size(), ", ".join(fails)]))
	get_tree().quit(0 if fails.is_empty() else 1)
