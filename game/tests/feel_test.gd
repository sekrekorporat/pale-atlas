## G1 feel checks: hare lunge lane shows during the wind-up and points at the player; a heavy-strength hit
## breaks the wind-up; the pause menu opens/closes, pauses the tree and "return to waystone" respawns.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main: Node = load("res://scenes/main.tscn").instantiate()
	var arena := main.get_node("Arena")
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	var player := main.get_node("Player") as Player
	var hud := main.get_node("HUD")
	await get_tree().physics_frame
	player.global_position = Vector3(30, 1, 30)
	await get_tree().physics_frame
	var hare := ChalkHare.new()
	main.add_child(hare)
	hare.global_position = player.global_position + Vector3(2.0, 0, 0)
	var saw_lane := false
	var lane_dir_ok := false
	for i in 60:
		await get_tree().physics_frame
		player.iframes = 1.0
		if hare.state == ChalkHare.WINDUP and hare.lane.visible:
			saw_lane = true
			var to_p := (player.global_position - hare.global_position)
			to_p.y = 0
			var lane_off := hare.lane.position
			lane_off.y = 0
			lane_dir_ok = lane_off.normalized().dot(to_p.normalized()) > 0.8
			break
	check("lane visible in wind-up", saw_lane)
	check("lane points at player", lane_dir_ok)
	hare.health.max_hp = 999.0
	hare.health.reset()
	hare.hurtbox.take_hit(5.0, Vector3(12, 0, 0), player, 1)
	check("strong hit breaks wind-up", hare.state == ChalkHare.RECOVER)
	await get_tree().physics_frame
	check("lane hidden after break", not hare.lane.visible)
	# Smudge warning ring: appears in the last 0.45 s, colour = upcoming pattern (2 = dark spiral)
	var sm := Smudge.new()
	main.add_child(sm)
	sm.global_position = player.global_position + Vector3(-6, 0, 0)
	await get_tree().physics_frame
	sm.pattern = 2
	sm.cooldown = 0.3
	await get_tree().physics_frame
	check("smudge ring shows before pattern", sm.warn_ring.visible)
	check("ring colour = dark spiral", sm._ring_mat.albedo_color.is_equal_approx(Smudge.RING_COLORS[2]))
	for i in 30:
		await get_tree().physics_frame
	check("ring hidden after firing", not sm.warn_ring.visible)
	# art14 P4 (QA12-10): the Smudge stands ON the floor (it settled 0.6 m inside it), so its warning ring is seen
	for i in 30:
		await get_tree().physics_frame
	var q := PhysicsRayQueryParameters3D.create(sm.global_position + Vector3(0, 3, 0), sm.global_position + Vector3(0, -5, 0), 1)
	q.exclude = [sm.get_rid()]
	var hit := sm.get_world_3d().direct_space_state.intersect_ray(q)
	var floor_y: float = hit["position"].y if hit else 0.0
	var ring_y: float = sm.warn_ring.global_position.y
	check("smudge origin on the floor (%.2f vs floor %.2f), ring above it (%.2f)" % [sm.global_position.y, floor_y, ring_y], absf(sm.global_position.y - floor_y) < 0.15 and ring_y >= floor_y)
	# Pause menu. art15 P1g (QA14-06): the rest-point button is off while a fight is on (a living enemy within 20 m),
	# so the hare and the Smudge go first; it moves Teo and does NOT heal.
	hare.queue_free()
	sm.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.spawn_point = Vector3(0, 0, 0)
	player.global_position = Vector3(20, 1, 20)
	hud.open_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	check("menu opens + pauses", hud.is_menu_open() and get_tree().paused)
	hud.return_to_waystone()
	await get_tree().process_frame
	check("return to waystone", player.global_position.distance_to(Vector3(0, 0.5, 0)) < 1.0)
	check("resumed", not get_tree().paused and not hud.is_menu_open())
	print("PASS" if fails.is_empty() else "FAIL " + str(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
