## check-frames: 4000
## QA 20 (shipped by MAIN 21, spec 21 ADDENDUM 2): QA20-03 guard. Hares with a CombatMarks bar up are killed (several timings) while the
## marks layer keeps drawing; check.sh fails on any SCRIPT ERROR line (8 of 8 kills threw one on 3e8dc87).
extends Node

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	add_child(main)
	var player := main.get_node("Player") as Player
	for i in 30:
		await get_tree().physics_frame
	var marks := get_tree().get_first_node_in_group("combat_marks") as CombatMarks
	print("marks ", marks != null)
	for k in 8:
		var hare: Enemy = ChalkHare.new()
		hare.max_hp = 30.0
		main.add_child(hare)
		var p := player.global_position
		hare.global_position = Vector3(p.x, 0.2, p.z) + player._facing() * 2.0
		hare.set_physics_process(false)
		for i in 3:
			await get_tree().physics_frame
		marks._touch_bar(hare)
		hare.health.hurt(10.0, player)
		for i in 2 + k:
			await get_tree().physics_frame
		hare.health.hurt(100.0, player)
		marks._touch_bar(hare)
		for i in 60:
			await get_tree().process_frame
			marks.queue_redraw()
		print("kill ", k, " bars ", marks.bars.size())
	print("PASS qa20_kill_marks_test (check.sh greps this log for script errors)")
	get_tree().quit(0)
