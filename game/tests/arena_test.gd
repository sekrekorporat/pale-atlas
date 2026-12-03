## Headless AI smoke test: walk the player into the arena, let wave 1 run for a few seconds and check that
## enemies spawned, smudges fired glyph-shots, hares moved, and nothing errored.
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
	print("PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
