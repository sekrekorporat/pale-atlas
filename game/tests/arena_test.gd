## Headless AI smoke test: walk the player into the arena, let wave 1 run for a few seconds and check that
## enemies spawned, smudges fired glyph-shots, hares moved, and nothing errored.
## check-frames: 2400
extends Node

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var player := main.get_node("Player") as Player
	var arena := main.get_node("Arena") as Arena
	player.global_position = arena.global_position + Vector3(0, 1, 8)
	var saw_shots := false
	var hare_start := {}
	var moved := false
	for i in 60 * 9:
		await get_tree().physics_frame
		player.iframes = 1.0 # keep the player alive; this test is about the enemies
		if get_tree().get_nodes_in_group("glyph_shots").size() > 0:
			saw_shots = true
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is ChalkHare:
				var id: int = e.get_instance_id()
				if not hare_start.has(id):
					hare_start[id] = e.global_position
				elif e.global_position.distance_to(hare_start[id]) > 1.5:
					moved = true
	var ok := arena.wave >= 1 and saw_shots and moved
	print("wave=", arena.wave, " shots=", saw_shots, " hares_moved=", moved)
	# art24 P2.2 (QA23-04): leave after wave 2 and come back: wave 3 is next, Mirela's wave lines do not replay
	main.queue_free()
	await get_tree().process_frame
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Node).queue_free()
	Save.set_flag("saltgrass_lit")
	Save.set_flag("downs_cleared", false)
	Save.set_flag("belfry_reached", false)
	Save.set_flag("arena_wave", 2)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	player = main.get_node("Player") as Player
	arena = main.get_node("Arena") as Arena
	var pro: Node = main.get_node("Prologue")
	for i in 5:
		await get_tree().physics_frame
	var w_load := arena.wave
	var lines_done: bool = pro.done.has("wave_1") and pro.done.has("wave_2")
	player.global_position = arena.global_position + Vector3(0, 1, 8)
	for i in 60 * 6:
		await get_tree().physics_frame
		player.iframes = 1.0
	var ok2 := w_load == 2 and lines_done and arena.wave == 3
	print("%s a reload after wave 2: wave %d on load, %d after 6 s near the arena (3), wave 1-2 lines marked done %s" % ["ok  " if ok2 else "FAIL", w_load, arena.wave, lines_done])
	# art24 P2.1 (QA23-03): skipped the arena and reached the Belfry: the arena never starts behind him
	main.queue_free()
	await get_tree().process_frame
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Node).queue_free()
	Save.set_flag("arena_wave", 0)
	Save.set_flag("belfry_reached")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	player = main.get_node("Player") as Player
	arena = main.get_node("Arena") as Arena
	for i in 5:
		await get_tree().physics_frame
	player.global_position = arena.global_position + Vector3(0, 1, 4)
	for i in 60 * 4:
		await get_tree().physics_frame
		player.iframes = 1.0
	var ok3 := not arena.autostart and arena.wave == 0 and FieldPacks.arena_done()
	print("%s after the Belfry with the arena skipped: autostart %s, wave %d after 4 s at the centre (0), packs stand %s" % ["ok  " if ok3 else "FAIL", arena.autostart, arena.wave, FieldPacks.arena_done()])
	ok = ok and ok2 and ok3
	print("PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
