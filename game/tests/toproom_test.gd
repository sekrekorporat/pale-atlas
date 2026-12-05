## art17a (spec 17 PARALLEL A): the Belfry's top-down room (scripts/world/top_room.gd). In the nave (camera TOP) the
## walls, piers and ragged tops wear the frame overlay, the outside mask + south apron show, the outside dressing is
## hidden, the sun and the sky ambient drop to 0.35 / 0.5, the pool lights and the painted pool come up and the water
## calms down; outside the zone everything is handed back exactly (round 16's look). The south wall halves never get
## the frame (MAIN hides them in TOP), the altar is its own mesh, and the open floor carries no timbers or drums.
## The LOOK is judged on rendered frames (tools/assets/look.sh <out> toproom + iter_17/visual/top_room_measure.py).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Save.path = "user://toproom_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel := scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	await frames(3)
	var room := bel.get_node_or_null("TopRoom") as TopRoom
	check("TopRoom is built by BelfrySet.dress", room != null)
	if room == null:
		_end()
		return
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	var env := (scene.get_node_or_null("WorldEnvironment") as WorldEnvironment).environment
	# outside the zone first (the entrance is south of the door): nothing of the room shows
	player.global_position = Vector3(0, 1, 6)
	await frames(60)
	var sun0 := sun.light_energy
	var amb0 := env.ambient_light_energy
	check("outside: k = 0 (%.2f)" % room.k, room.k == 0.0)
	check("outside: no wall overlay, mask hidden", _overlays(room) == 0 and not room.mask.visible and not room.apron.visible)
	var walls := room.walls.size()
	var names: Array[String] = []
	for w in room.walls:
		names.append(String(w.name))
	check("frame covers the 11 nave/vestry/north/gate/stair walls + Masonry + 9 piers (%d)" % walls, walls >= 11 + 1 + 9 and names.has("Masonry") and names.has("NavePier8"))
	check("no south wall half in the frame (MAIN hides them in TOP)", not names.has("SouthWallW") and not names.has("SouthWallE"))
	check("the altar is its own mesh, not frame", bel.find_child("Altar", true, false) != null and not names.has("Altar"))
	var timber := bel.find_child("Timber", true, false) as MeshInstance3D
	var taabb := timber.global_transform * timber.get_aabb() if timber else AABB()
	check("no fallen timber on the open floor (Timber = vestry table + press only: x %.1f..%.1f)" % [taabb.position.x, taabb.end.x], timber != null and taabb.position.x > 11.0)
	var rub := bel.find_child("Rubble", true, false) as MeshInstance3D
	check("rubble stays merged (one mesh)", rub != null)
	# into the nave: TOP camera, the room blends in over the camera's 0.6 s
	player.global_position = Vector3(0, 1, -8)
	await frames(10)
	check("blend is gradual (k %.2f after 10 frames)" % room.k, room.k > 0.0 and room.k < 0.6)
	await frames(50)
	check("top-down camera in the nave", player.camera_mode_name() == "top")
	check("in TOP: k = 1 (%.2f)" % room.k, room.k >= 0.999)
	check("in TOP: every frame wall has the overlay (%d/%d)" % [_overlays(room), walls], _overlays(room) == walls)
	check("in TOP: outside mask + south apron shown", room.mask.visible and room.apron.visible)
	var outside := bel.find_child("Outside", true, false) as Node3D
	check("in TOP: rocks and sedge outside hidden", outside != null and not outside.visible)
	check("in TOP: sun x0.35 (%.3f of %.3f)" % [sun.light_energy, sun0], absf(sun.light_energy - sun0 * TopRoom.SUN_TOP) < 0.002)
	check("in TOP: sky ambient x0.5 (%.3f of %.3f)" % [env.ambient_light_energy, amb0], absf(env.ambient_light_energy - amb0 * TopRoom.AMBIENT_TOP) < 0.002)
	var lit := 0
	for l in room.pools:
		if l.visible and l.light_energy > 0.5 and not l.shadow_enabled:
			lit += 1
	check("in TOP: shadowless pool lights on (%d)" % lit, lit == TopRoom.POOL_LIGHTS.size())
	check("in TOP: the pool lights belong to the room, not Teo", room.pools[0].global_position.distance_to(TopRoom.POOL_LIGHTS[0]) < 0.01)
	check("in TOP: a small light on Teo", room.follow.visible and room.follow.global_position.distance_to(player.global_position + Vector3(0, TopRoom.FOLLOW_UP, 0)) < 0.2)
	# art18a A2a: hidden walls cast no shadow in TOP (round 17: the south wall and the wall tops darkened the south third)
	var sw := bel.find_child("SouthWallW", false, false) as GeometryInstance3D
	var cut := 0
	for w in room.walls:
		if w.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			cut += 1
	check("in TOP: walls, piers and Masonry cast no shadow (%d/%d)" % [cut, walls], cut == walls)
	check("in TOP: the faded south wall casts no shadow", sw != null and sw.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var altar := bel.find_child("Altar", true, false) as GeometryInstance3D
	check("in TOP: the altar keeps its shadow", altar != null and altar.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	# art18a A1: the bell deck has its own copy of the deck material with a round pool; the shared one stays plain
	var dm := BelfrySet.deck_floor_mat
	var shared := BelfrySet.surface("deck") as ShaderMaterial
	var pc: Vector4 = dm.get_shader_parameter("pool_c") if dm else Vector4.ZERO
	check("deck: own material with a round pool (r %.1f-%.1f, hi %.2f)" % [pc.z, pc.w, float(dm.get_shader_parameter("pool_hi")) if dm else 0.0], dm != null and dm != shared and float(dm.get_shader_parameter("pool_k")) >= 0.999 and is_equal_approx(pc.z, BelfrySet.DECK_R_IN))
	check("deck: the shared deck material lights nothing (pool_k %.2f)" % float(shared.get_shader_parameter("pool_k") if shared.get_shader_parameter("pool_k") != null else 0.0), shared.get_shader_parameter("pool_k") == null or float(shared.get_shader_parameter("pool_k")) == 0.0)
	var fm := BelfrySet.surface("floor") as ShaderMaterial
	check("in TOP: painted pool on the floor (pool_k %.2f) and 2 m tiles" % float(fm.get_shader_parameter("pool_k")), float(fm.get_shader_parameter("pool_k")) >= 0.999 and is_equal_approx(float(fm.get_shader_parameter("tile_m")), 2.0))
	var wm := (bel.water as MeshInstance3D).material_override as ShaderMaterial
	check("in TOP: calm water (glint %.2f, chop %.2f)" % [float(wm.get_shader_parameter("glint")), float(wm.get_shader_parameter("chop"))], float(wm.get_shader_parameter("glint")) <= TopRoom.WATER_GLINT_TOP + 0.001 and float(wm.get_shader_parameter("chop")) <= TopRoom.WATER_CHOP_TOP + 0.001)
	check("in TOP: 3 brazier rings + 1 satchel inlay + 2 thresholds", room.marks.size() == 6 and room.marks.all(func(m): return m.visible))
	var pier: MeshInstance3D = null
	for w in room.walls:
		if w is MeshInstance3D and w.is_in_group("nave_pier"):
			pier = w
			break
	CamFade.ease_to(pier, 0.8, 1.0)
	await frames(1)
	check("in TOP: a faded pier drops the frame tone (fade %.2f)" % CamFade.current(pier), pier.material_overlay == null)
	await frames(40)
	check("in TOP: the pier takes the frame tone back once unfaded (fade %.2f)" % CamFade.current(pier), CamFade.current(pier) >= 0.02 or pier.material_overlay == room.frame_mat)
	# a pinned look (tests / look renders)
	TopRoom.forced = 0.5
	await frames(2)
	check("forced k pins the blend (%.2f)" % room.k, is_equal_approx(room.k, 0.5))
	TopRoom.forced = -1.0
	# back out: everything handed back exactly
	player.global_position = Vector3(0, 1, 6)
	await frames(70)
	check("back outside: k = 0 (%.2f)" % room.k, room.k == 0.0)
	check("back outside: overlays off, mask hidden, outside shown", _overlays(room) == 0 and not room.mask.visible and outside.visible)
	check("back outside: sun %.3f and ambient %.3f restored" % [sun.light_energy, env.ambient_light_energy], absf(sun.light_energy - sun0) < 0.0005 and absf(env.ambient_light_energy - amb0) < 0.0005)
	var back := 0
	for w in room.walls:
		if w.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			back += 1
	check("back outside: wall shadows handed back (%d/%d, south wall %d)" % [back, walls, sw.cast_shadow if sw else -1], back >= walls - 1 and sw != null and sw.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check("back outside: water glint back to round 16 (%.2f)" % float(wm.get_shader_parameter("glint")), is_equal_approx(float(wm.get_shader_parameter("glint")), BelfrySet.NAVE_GLINT))
	_end()

func _overlays(room: TopRoom) -> int:
	var n := 0
	for w in room.walls: # framed = the overlay, or (CSG boxes, blend complete) the opaque tone as override
		if w.material_overlay != null or (w is CSGShape3D and w.material_override == room.solid_mat) or CamFade.current(w) >= 0.02:
			n += 1
	return n

func _end() -> void:
	Save.delete()
	print("TOPROOM TEST: " + ("PASS" if fails.is_empty() else "FAIL " + ", ".join(fails)))
	get_tree().quit()
