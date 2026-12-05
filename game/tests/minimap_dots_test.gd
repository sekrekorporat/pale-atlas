## art19a (spec 19 PARALLEL A3, NieR gap 4.1): enemies on the minimap. Every living enemy inside the square (inset 6 px)
## is one rust dot r 3 px, the boss r 4.5 px (drawn first), at most 12; a dead one is gone at once; none in the hub
## without enemies; one far outside the square is not drawn. Reads Minimap.enemy_marks() (what _draw_enemies draws).
## art23 P1.2: + the Downs: one hollow ring per waiting field pack, 3 rings + the woken pack's dots after one wakes,
## 0 rings once cleared and after a reload. Headless, run with --fixed-fps 60 (tools/check.sh does).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _hare(parent: Node, pos: Vector3) -> ChalkHare:
	var h := ChalkHare.new()
	parent.add_child(h)
	h.global_position = pos
	h.process_mode = Node.PROCESS_MODE_DISABLED # stand still: the test is about the map, not the hare
	return h

func _ready() -> void:
	Save.path = "user://minimap_dots_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	Save.set_flag("intro_seen")
	Save.set_flag("tip_move")
	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	var hud := hub_scene.get_node("HUD")
	await frames(5)
	var wf: Wayfinder = hud.wayfinder
	var mm: Minimap = wf.minimap
	player.global_position = Vector3(0, player.global_position.y, 4)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(3)
	var y := player.global_position.y
	var me := Vector3(0, y, 4)
	check("hub without enemies: no dot (%d)" % mm.enemy_marks().size(), mm.enemy_marks().is_empty())
	# five hares inside 20 m (2 px/m in the hub: <= 40 px from the centre, the square's half is 66 - 6)
	var hares: Array[ChalkHare] = []
	var offs := [Vector3(6, 0, 0), Vector3(-9, 0, 5), Vector3(0, 0, -14), Vector3(12, 0, 12), Vector3(-18, 0, -6)]
	for o in offs:
		hares.append(_hare(hub_scene, me + o))
	await frames(3)
	var marks := mm.enemy_marks()
	check("5 hares inside 20 m -> 5 dots (%d)" % marks.size(), marks.size() == 5)
	var r_ok := true
	var inside := true
	for m in marks:
		r_ok = r_ok and is_equal_approx(float(m[1]), Minimap.ENEMY_R)
		var p: Vector2 = m[0]
		inside = inside and p.x >= Minimap.ENEMY_INSET and p.y >= Minimap.ENEMY_INSET and p.x <= Minimap.SIZE - Minimap.ENEMY_INSET and p.y <= Minimap.SIZE - Minimap.ENEMY_INSET
	check("every dot r 3 px, inside the square inset 6 px", r_ok and inside)
	var near: Vector2 = marks[0][0] if marks.size() > 0 else Vector2.ZERO
	var want := Vector2(Minimap.SIZE, Minimap.SIZE) * 0.5 + Minimap.to_map(Vector2(6, 0), mm.heading, mm.ppm())
	check("the nearest dot sits where the hare is (%.1f px off)" % near.distance_to(want), near.distance_to(want) < 1.5)
	# a dead one goes at once (it is still in the tree while it dissolves)
	hares[1].health.hurt(9999.0)
	await frames(1)
	check("a dead hare -> 4 dots (%d; still in the tree: %s)" % [mm.enemy_marks().size(), is_instance_valid(hares[1]) and hares[1].is_inside_tree()], mm.enemy_marks().size() == 4)
	# one far away (40 m = 80 px) is outside the square: not drawn
	var far := _hare(hub_scene, me + Vector3(40, 0, 0))
	await frames(2)
	check("a hare 40 m away (off the square) -> no dot (%d)" % mm.enemy_marks().size(), mm.enemy_marks().size() == 4)
	# 14 living inside 20 m -> 12 dots
	var extra := 0
	var k := 0
	while extra < 10:
		var a := TAU * k / 10.0
		hares.append(_hare(hub_scene, me + Vector3(cos(a) * (5.0 + k), 0, sin(a) * (5.0 + k))))
		extra += 1
		k += 1
	await frames(3)
	check("14 living hares inside 20 m -> at most 12 dots (%d)" % mm.enemy_marks().size(), mm.enemy_marks().size() == Minimap.ENEMY_MAX)
	# a boss is bigger and always among the drawn
	var boss_h := hares[hares.size() - 1]
	boss_h.add_to_group("boss") # read in the same frame, then out again: the Wayfinder treats group "boss" as a real boss
	var bm := mm.enemy_marks()
	boss_h.remove_from_group("boss")
	check("a node in group boss: drawn first at r 4.5 (%s)" % [bm[0][1] if bm.size() > 0 else "none"], bm.size() == Minimap.ENEMY_MAX and is_equal_approx(float(bm[0][1]), Minimap.BOSS_R))
	# (the look of the dots is judged on a rendered frame: iter_19/shots/side_a/minimap_dots.png)
	far.queue_free()
	hub_scene.queue_free()
	await frames(2)
	await _packs()
	_end()

## art23 P1.2: the field packs on the Downs minimap: one ring per waiting pack, rings go when a pack wakes, none for
## a cleared pack after a reload.
func _downs() -> Array:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	await frames(6)
	var player := main.get_node("Player") as Player
	player.global_position = Vector3(-5, 1.0, -2)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var mm: Minimap = main.get_node("HUD").wayfinder.minimap
	var fp: FieldPacks = main.get_node("Prologue").field_packs
	await frames(3)
	return [main, mm, fp]

func _packs() -> void:
	Save.set_flag("saltgrass_lit")
	Save.set_flag("downs_cleared")
	var d: Array = await _downs()
	var main: Node = d[0]
	var mm: Minimap = d[1]
	var fp: FieldPacks = d[2]
	var rings := mm.pack_marks()
	var n0 := FieldPacks.PACKS.size()
	check("after the arena: %d rings for %d waiting packs, %d dots" % [rings.size(), n0, mm.enemy_marks().size()], rings.size() == n0 and mm.enemy_marks().is_empty())
	var edge_ok := true
	for c in rings:
		var p: Vector2 = c
		edge_ok = edge_ok and p.x >= Minimap.PACK_INSET - 0.01 and p.y >= Minimap.PACK_INSET - 0.01 and p.x <= Minimap.SIZE - Minimap.PACK_INSET + 0.01 and p.y <= Minimap.SIZE - Minimap.PACK_INSET + 0.01
	check("every ring inside the square inset 6 px (clamped like the goal)", edge_ok)
	fp._age = FieldPacks.ARRIVAL_CALM + 1.0
	fp.wake_pack("w1")
	for e in fp.state["w1"]["members"]:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED # parked: the map is the subject
	await frames(2)
	var nw: int = (fp.state["w1"]["members"] as Array).size()
	check("w1 woken: %d rings + %d rust dots (want %d + %d)" % [mm.pack_marks().size(), mm.enemy_marks().size(), n0 - 1, nw], mm.pack_marks().size() == n0 - 1 and mm.enemy_marks().size() == nw)
	for id in fp.state:
		for e in fp.state[id]["members"]:
			if is_instance_valid(e):
				(e as Enemy).health.hurt(9999.0)
	await frames(3)
	check("every pack cleared: %d rings (0)" % mm.pack_marks().size(), mm.pack_marks().is_empty())
	main.queue_free()
	await frames(2)
	d = await _downs()
	check("reload with the packs cleared: %d rings (0), %d dots (0)" % [(d[1] as Minimap).pack_marks().size(), (d[1] as Minimap).enemy_marks().size()], (d[1] as Minimap).pack_marks().is_empty() and (d[1] as Minimap).enemy_marks().is_empty())
	(d[0] as Node).queue_free()
	await frames(2)

func _end() -> void:
	if fails.is_empty():
		print("PASS minimap_dots_test")
	else:
		print("FAIL minimap_dots_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
