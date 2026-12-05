## check-frames: 6000
## art20 P2/P3 (spec 20 "Thistlecombe by day"): the hub has its townsfolk. >= 9 people (Npc), each with its idle and
## talk clips in the library and its idle playing, recoloured townsfolk (tint), shadows on, nobody standing inside a
## collider (own body and the bench a sitter sits on excepted) or within 0.8 m of another person, each townsperson
## barks one line on F. The gate watcher's own line fires once on arrival from the Belfry and never on a normal start.
## The new props block no walk: a 0.35 m wide Teo still gets from the spawn to Mirela and on to the west gate.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _load_hub() -> Node:
	var hs: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hs)
	(hs.get_node("Hub")).travel_enabled = false
	await _wait(4)
	return hs

func _unload(hs: Node) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box:
		box.queue_free()
	hs.queue_free()
	await _wait(3)

## Bodies overlapping an upright cylinder at `pos` (from 0.4 m to 1.6 m above the ground: kerbs and steps ignored).
func _hits(space: PhysicsDirectSpaceState3D, pos: Vector3, radius: float) -> Array:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis(), Vector3(pos.x, 1.0, pos.z))
	q.collision_mask = Layers.bit(Layers.WORLD)
	q.collide_with_areas = false
	var out := []
	for r in space.intersect_shape(q, 32):
		out.append(r["collider"])
	return out

func _ready() -> void:
	Save.path = "user://hub_people_test_save.json"
	Save.delete()
	Save.data = Save._fresh()

	# --- normal start ---
	var hs := await _load_hub()
	var hub := hs.get_node("Hub")
	var all: Array[Npc] = []
	for n in hub.find_children("*", "Npc", true, false):
		all.append(n as Npc)
	print("     people: ", all.map(func(h): return h.who))
	check(">= 9 people in the hub", all.size() >= 9)
	check("5 townsfolk", hub.FOLK.size() == 5 and get_tree().get_nodes_in_group("townsfolk").size() == 5)
	check("quest cast unchanged (3 npc spots)", get_tree().get_nodes_in_group("npcs").size() == 3)
	for h in all:
		var c: Dictionary = Npc.CAST[h.who]
		check("%s: idle clip %s exists" % [h.who, c["idle"]], h.human.has_clip(c["idle"]))
		check("%s: talk clip %s exists" % [h.who, c["talk"]], h.human.has_clip(c["talk"]))
		check("%s: in its idle (no T-pose)" % h.who, h.human.current == c["idle"])
		if hub.FOLK.has(h.who):
			check("%s: recoloured (tint)" % h.who, h.tinted >= 2)
			var shadow := true
			for mi: MeshInstance3D in h.human.find_children("*", "MeshInstance3D", true, false):
				shadow = shadow and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			check("%s: casts a shadow" % h.who, shadow)
			check("%s: has a name tag" % h.who, hub.tags.has(h.who))
	await _wait(2)
	var space := (hub as Node3D).get_world_3d().direct_space_state
	for h in all:
		var own := h.get_node("Body")
		var bad := []
		for b in _hits(space, h.global_position, 0.18):
			if b == own or (b as Node).name == "SitBenchBody":
				continue
			bad.append((b as Node).name)
		check("%s is not inside a collider %s" % [h.who, bad], bad.is_empty())
	for i in all.size():
		for j in range(i + 1, all.size()):
			var d := Vector2(all[i].global_position.x - all[j].global_position.x, all[i].global_position.z - all[j].global_position.z).length()
			check("%s and %s >= 0.8 m apart (%.2f)" % [all[i].who, all[j].who, d], d >= 0.8)
	check("no gate line on a normal start", hub.gate_lines == 0)
	# each townsperson barks one line on F
	var box: DialogueBox = null
	for f in hub.FOLK:
		hub.talk(f)
		await _wait(2)
		box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		check("%s barks a line" % f, box != null and box.panel.visible and box.current_speaker == f)
		var guard := 0
		while box and box.panel.visible and guard < 20:
			box._next()
			guard += 1
			await _wait(2)

	# --- the walk: spawn -> Mirela -> west gate, on a 0.5 m grid, for a 0.35 m Teo ---
	var step := 0.5
	var x0 := -30.0
	var z0 := -14.0
	var nx := 94
	var nz := 62
	var free := PackedByteArray()
	free.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var p := Vector3(x0 + ix * step, 0, z0 + iz * step)
			var hits := _hits(space, p, 0.35)
			free[iz * nx + ix] = 1 if hits.is_empty() else 0
	var start := Vector2i(roundi((0.0 - x0) / step), roundi((4.0 - z0) / step))
	var mir: Vector3 = (hub.npcs["Mirela"] as Node3D).global_position
	var reach := func(from: Vector2i, goal: Callable) -> bool:
		var seen := {from: true}
		var q: Array[Vector2i] = [from]
		while not q.is_empty():
			var c: Vector2i = q.pop_front()
			if goal.call(Vector3(x0 + c.x * step, 0, z0 + c.y * step)):
				return true
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n2: Vector2i = c + dd
				if n2.x < 0 or n2.y < 0 or n2.x >= nx or n2.y >= nz or seen.has(n2) or free[n2.y * nx + n2.x] == 0:
					continue
				seen[n2] = true
				q.append(n2)
		return false
	check("the spawn is free", free[start.y * nx + start.x] == 1)
	check("spawn -> within talk range of Mirela", reach.call(start, func(p: Vector3): return Vector2(p.x - mir.x, p.z - mir.z).length() < 2.2))
	var at_mir := Vector2i(roundi((mir.x - x0) / step), roundi((mir.z + 1.8 - z0) / step))
	check("Mirela -> the west gate", reach.call(at_mir, func(p: Vector3): return p.x <= -27.0 and absf(p.z) < 3.0) or reach.call(start, func(p: Vector3): return p.x <= -27.0 and absf(p.z) < 3.0))
	await _unload(hs)

	# --- back from the Belfry: the gate watcher says his line, once ---
	Save.set_flag("arrive_from", "belfry")
	hs = await _load_hub()
	hub = hs.get_node("Hub")
	await _wait(4)
	box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	check("gate line on arrival from the Belfry", hub.gate_lines == 1 and box != null and box.current_speaker == "Garrow")
	check("Teo still free (a strip line, no talk camera)", hub.player.talk_focus == null)
	await _unload(hs)
	Save.set_flag("arrive_from", "belfry")
	hs = await _load_hub()
	hub = hs.get_node("Hub")
	await _wait(4)
	check("only once: not on the second arrival", hub.gate_lines == 0)
	await _unload(hs)
	Save.delete()
	if fails.is_empty():
		print("PASS hub_people_test")
	else:
		print("FAILED hub_people_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
